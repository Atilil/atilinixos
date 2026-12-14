import { Plugin } from "@opencode/plugin"
import { execFile } from "node:child_process"
import { readFile, stat } from "node:fs/promises"
import { basename, resolve } from "node:path"
import { promisify } from "node:util"

const run = promisify(execFile)
const hashComments = /(?:\.(?:nix|sh|bash|zsh|py|ya?ml|tf|tfvars|hcl|toml|conf|cfg)|Dockerfile)$/
const wall = /(?:^[ \t]*#(?!!).*\r?\n){4}/m

type Change = { path: string; text: string }

function changes(tool: string, input: unknown): Change[] {
  const args = input as Record<string, unknown> | undefined
  if (tool === "edit" || tool === "write") {
    const text = tool === "edit" ? args?.newString : args?.content
    if (typeof args?.path !== "string" || typeof text !== "string") return []
    return [{ path: args.path, text }]
  }
  if (tool !== "patch") return []
  const patch = typeof input === "string" ? input : args?.patchText
  if (typeof patch !== "string") return []

  const files: Change[] = []
  let current: Change | undefined
  for (const line of patch.split(/\r?\n/)) {
    const header = /^\*\*\* (?:(?:Add|Update|Delete) File|Move to): (.+)$/.exec(line.trim())
    if (header) {
      current = { path: header[1].trim(), text: "" }
      files.push(current)
    } else if (current) {
      // Context and separate hunks must not join unrelated comment blocks.
      current.text += (line.startsWith("+") ? line.slice(1) : "") + "\n"
    }
  }
  return files
}

async function guardFlake(path: string) {
  if (basename(path) !== "flake.nix") return
  const content = await readFile(path, "utf8").catch(() => "")
  if (/DO-NOT-EDIT.*flake-file/.test(content.split("\n", 1)[0])) {
    throw new Error("flake.nix est généré par flake-file. Pour le régénérer : nix run .#write-flake à la racine du flake.")
  }
}

function guardComments({ path, text }: Change) {
  if (hashComments.test(path) && wall.test(text + "\n")) {
    throw new Error("Comment block of 4+ lines: one short English line per comment (3 max for a real trap); details go in the commit message.")
  }
}

async function format(path: string) {
  if (!path.endsWith(".nix") || basename(path) === "flake.nix") return
  if (!(await stat(path).catch(() => null))?.isFile()) return
  // A missing formatter or incomplete expression must not fail the edit.
  await run("alejandra", ["--quiet", path]).catch(() => {})
}

export default Plugin.define({
  id: "yoann.file-edits",
  async setup(ctx) {
    await ctx.tool.hook("execute.before", async ({ tool, input }) => {
      for (const change of changes(tool, input)) {
        await guardFlake(resolve(ctx.location.directory, change.path))
        guardComments(change)
      }
    })
    await ctx.tool.hook("execute.after", async (event) => {
      if (event.status !== "completed") return
      for (const { path } of changes(event.tool, event.input)) {
        await format(resolve(ctx.location.directory, path))
      }
    })
  },
})
