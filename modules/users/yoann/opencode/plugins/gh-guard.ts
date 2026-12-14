import { Plugin } from "@opencode/plugin"

const readTop = new Set(["search", "status", "browse", "help", "version", "--version", "completion"])
const readVerbs = new Set([
  "list", "view", "status", "diff", "checks", "download", "watch", "search",
  "item-list", "field-list", "clone", "checkout", "verify", "check", "get",
])
const confirmVerbs = new Map([
  ["issue", ["create", "comment", "edit", "close", "reopen", "delete", "transfer", "pin", "unpin", "lock", "unlock"]],
  ["label", ["create", "edit", "delete", "clone"]],
  ["pr", ["create"]],
])
const bodyFlags = new Set(["-f", "-F", "--field", "--raw-field", "--input"])
const valueFlags = new Set([
  ...bodyFlags, "-X", "--method", "-H", "--header", "-q", "--jq", "-t",
  "--template", "--cache", "--hostname", "-p", "--preview",
])
const gitOptions = new Set([
  "-C", "-c", "--git-dir", "--work-tree", "--namespace", "--exec-path",
  "--config-env", "--super-prefix", "--list-cmds",
])
const unsafePush = new Set([
  "--force", "--force-with-lease", "--force-if-includes", "--delete", "--mirror", "--prune",
])

function block(reason: string): never {
  throw new Error(`Blocked by gh-guard: ${reason}. Give the user the command instead.`)
}

function api(args: string[]) {
  let method = ""
  let body = false
  let endpoint: string | undefined
  for (let i = 0; i < args.length; i++) {
    const arg = args[i]
    const flag = arg.split("=", 1)[0]
    if (valueFlags.has(flag)) {
      const value = arg === flag ? args[++i] : arg.slice(flag.length + 1)
      if (flag === "-X" || flag === "--method") method = value
      if (bodyFlags.has(flag)) body = true
    } else if (arg.startsWith("-X")) method = arg.slice(2)
    else if (/^-[fF]/.test(arg)) body = true
    else if (!arg.startsWith("-")) endpoint ??= arg
  }
  if (endpoint === "graphql") {
    if (args.join(" ").includes("mutation")) block("GraphQL mutation")
    return
  }
  method = (method || (body ? "POST" : "GET")).toUpperCase()
  if (method === "GET") return
  const reason = `gh api ${method} ${endpoint}`
  if (endpoint && /^\/?repos\/[^/]+\/[^/]+\/(issues|labels)(\/|$)/.test(endpoint)) return reason
  block(reason)
}

function gh(args: string[]) {
  const [group = "help", ...rest] = args.filter(arg => arg !== "--help" && arg !== "-h")
  if (readTop.has(group)) return
  if (group === "api") return api(rest)
  const verb = rest.find(arg => !arg.startsWith("-")) ?? ""
  const reason = `gh ${group} ${verb}`.trim()
  if (confirmVerbs.get(group)?.includes(verb)) return reason
  if (group === "auth" ? verb !== "status" : !readVerbs.has(verb)) block(reason)
}

function git(args: string[]) {
  for (let i = 0; i < args.length; i++) {
    if (gitOptions.has(args[i])) {
      i++
      continue
    }
    if (args[i].startsWith("-")) continue
    if (args[i] !== "push") return
    const push = args.slice(i + 1)
    for (const arg of push) {
      if (unsafePush.has(arg.split("=", 1)[0]) || /^-(?!-).*?[fd]/.test(arg) || /^[+:]/.test(arg)) {
        block(`git push ${arg}`)
      }
    }
    return ["git push", ...push].join(" ")
  }
}

function stripHeredocs(command: string) {
  let delimiter: string | undefined
  return command.split("\n").filter(line => {
    if (delimiter) {
      if (line.trim() === delimiter) delimiter = undefined
      return false
    }
    delimiter = /<<-?\s*(['"]?)(\w+)\1/.exec(line)?.[2]
    return true
  }).join("\n")
}

function inspect(words: string[], asks: string[], depth: number) {
  for (const [i, word] of words.entries()) {
    if (/^(GH_TOKEN|GITHUB_TOKEN)=/.test(word) ||
        (/^(GH_TOKEN|GITHUB_TOKEN)$/.test(word) && ["-u", "--unset", "unset"].includes(words[i - 1]))) {
      block("GH_TOKEN override")
    }
    const nested = ["-c", "--command", "eval"].includes(words[i - 1]) || /\$\(|`/.test(word)
    if (nested && depth < 3 && /\b(gh|git)\s/.test(word)) scan(word, asks, depth + 1)
  }
  const i = words.findIndex(word => /^(?:.*\/)?(?:git|gh)$/.test(word))
  if (i < 0) return
  const check = words[i].endsWith("gh") ? gh : git
  const reason = check(words.slice(i + 1))
  if (reason) asks.push(reason)
}

function scan(command: string, asks: string[], depth = 0) {
  // Keep quoted arguments together without evaluating any shell expansion.
  const token = /[ \t\r]+|[\n;&|()<>`]+|(?:[^ \t\r\n;&|()<>`'"\\]|\\[\s\S]|'[^']*'|"(?:[^"\\]|\\[\s\S])*")+/y
  let words: string[] = []
  while (token.lastIndex < command.length) {
    const raw = token.exec(command)?.[0]
    if (!raw) {
      if (/\b(gh|git)\b/.test(command)) block("unparsable command")
      return
    }
    if (/^[ \t\r]/.test(raw)) continue
    if (/^[\n;&|()<>`]/.test(raw)) {
      inspect(words, asks, depth)
      words = []
    } else {
      words.push(raw.replace(/'([^']*)'|"((?:[^"\\]|\\[\s\S])*)"|\\([\s\S])/g,
        (_, single, double, escaped) => single ?? double?.replace(/\\(["\\])/g, "$1") ?? escaped))
    }
  }
  inspect(words, asks, depth)
}

export default Plugin.define({
  id: "yoann.gh-guard",
  async setup(ctx) {
    await ctx.permission.hook("evaluate", event => {
      if (event.action === "gh-guard" && event.effect === "allow") event.effect = "ask"
    })
    await ctx.tool.hook("execute.before", async ({ tool, input, sessionID, agent, messageID, id }) => {
      if (tool !== "shell") return
      const command = (input as { command?: unknown } | undefined)?.command
      if (typeof command !== "string") return
      const asks: string[] = []
      // Check the whole command before prompting: a later denial takes precedence.
      scan(stripHeredocs(command), asks)
      if (!asks.length) return
      await ctx.permission.assert({
        sessionID, agent, source: { type: "tool", messageID, id },
        action: "gh-guard", resources: asks, metadata: { command },
      })
    })
  },
})
