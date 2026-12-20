import { mkdirSync, readdirSync, readFileSync, rmSync, watch, writeFileSync, type FSWatcher } from "node:fs"
import { tmpdir } from "node:os"
import { basename, join } from "node:path"
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent"

// Each pi process publishes what it works on in a shared runtime directory,
// so every session can show the work of the sessions in the other Kitty panes.
const REGISTRY = join(process.env.XDG_RUNTIME_DIR ?? tmpdir(), "pi-ticket-sessions")
const OWN_FILE = join(REGISTRY, `${process.pid}.json`)
const ENTRY_TYPE = "ticket-tracker"

type Source = "manual" | "worktree" | "forgejo"
type Work = { ticket?: number; branch?: string; source: Source }
type Published = Work & { pid: number; repo: string; session?: string; busy: boolean; updated: number }
type Worktree = { path: string; branch: string }

// Lower rank wins: a manual choice beats the worktree the agent touches,
// which beats an issue the agent only reads on Forgejo.
const RANK: Record<Source, number> = { manual: 0, worktree: 1, forgejo: 2 }

const ticketInBranch = (branch: string) => {
  const match = branch.match(/(?:^|\/)(\d+)-/)
  return match ? Number(match[1]) : undefined
}

const isAlive = (pid: number) => {
  try {
    process.kill(pid, 0)
    return true
  } catch (error) {
    return (error as NodeJS.ErrnoException).code === "EPERM"
  }
}

export default function (pi: ExtensionAPI) {
  let work: Work | undefined
  let busy = false
  let repo = ""
  let worktrees: Worktree[] = []
  let showBoard = true
  let ui: ExtensionContext["ui"] | undefined
  let watcher: FSWatcher | undefined

  const label = (w: Partial<Work>) =>
    [w.ticket ? `#${w.ticket}` : undefined, w.branch].filter(Boolean).join(" ") || "aucun ticket"

  const readRegistry = (): Published[] => {
    let names: string[] = []
    try {
      names = readdirSync(REGISTRY)
    } catch {
      return []
    }
    const sessions: Published[] = []
    for (const name of names) {
      const pid = Number(name.replace(/\.json$/, ""))
      if (!isAlive(pid)) {
        rmSync(join(REGISTRY, name), { force: true })
        continue
      }
      try {
        sessions.push(JSON.parse(readFileSync(join(REGISTRY, name), "utf8")))
      } catch {
        // A file being rewritten by its owner reads as invalid JSON; the next change event retries.
      }
    }
    return sessions.sort((a, b) => a.pid - b.pid)
  }

  const renderBoard = () => {
    if (!ui) return
    const sessions = readRegistry()
    if (!showBoard || sessions.length < 2) {
      ui.setWidget(ENTRY_TYPE, undefined)
      return
    }
    const theme = ui.theme
    ui.setWidget(
      ENTRY_TYPE,
      sessions.map(s => {
        const self = s.pid === process.pid
        const marker = self ? theme.fg("accent", "▶") : " "
        const state = s.busy ? theme.fg("warning", "●") : theme.fg("dim", "○")
        const text = `${s.repo} ${label(s)}${s.session ? theme.fg("dim", ` · ${s.session}`) : ""}`
        return `${marker} ${state} ${self ? theme.bold(text) : text}`
      }),
    )
  }

  const publish = () => {
    if (!ui) return
    ui.setStatus(ENTRY_TYPE, `🎫 ${label(work ?? {})}`)
    ui.setTitle(`π ${work?.ticket ? `#${work.ticket} ` : ""}· ${repo}`)
    const entry: Published = {
      ...(work ?? { source: "manual" }),
      pid: process.pid,
      repo,
      session: pi.getSessionName(),
      busy,
      updated: Date.now(),
    }
    mkdirSync(REGISTRY, { recursive: true })
    writeFileSync(OWN_FILE, JSON.stringify(entry))
    renderBoard()
  }

  const assign = (next: Work) => {
    if (work && RANK[next.source] > RANK[work.source]) return
    if (work?.ticket === next.ticket && work?.branch === next.branch && work?.source === next.source) return
    work = next
    pi.appendEntry(ENTRY_TYPE, work)
    publish()
  }

  const loadWorktrees = async (cwd: string) => {
    const result = await pi.exec("git", ["worktree", "list", "--porcelain"], { cwd, timeout: 5000 })
    if (result.code !== 0) return []
    return result.stdout.split("\n\n").flatMap(block => {
      const path = block.match(/^worktree (.+)$/m)?.[1]
      const branch = block.match(/^branch refs\/heads\/(.+)$/m)?.[1]
      return path && branch ? [{ path, branch }] : []
    })
  }

  // The session cwd stays on the main checkout while the agent works in a
  // worktree through absolute paths or `cd`, so the tool inputs reveal the work.
  const worktreeIn = (text: string) =>
    worktrees
      .filter(w => w.branch !== "main" && text.includes(w.path))
      .sort((a, b) => b.path.length - a.path.length)[0]

  pi.on("session_start", async (_event, ctx) => {
    ui = ctx.hasUI ? ctx.ui : undefined
    repo = basename(ctx.cwd)
    worktrees = await loadWorktrees(ctx.cwd)
    work = undefined
    for (const entry of ctx.sessionManager.getBranch()) {
      if (entry.type === "custom" && entry.customType === ENTRY_TYPE) work = entry.data as Work | undefined
    }
    const current = worktrees.find(w => w.path === ctx.cwd)
    if (!work && current && current.branch !== "main") {
      work = { ticket: ticketInBranch(current.branch), branch: current.branch, source: "worktree" }
    }
    if (!ui) return
    mkdirSync(REGISTRY, { recursive: true })
    watcher?.close()
    watcher = watch(REGISTRY, () => renderBoard())
    publish()
  })

  pi.on("session_shutdown", async () => {
    watcher?.close()
    watcher = undefined
    rmSync(OWN_FILE, { force: true })
  })

  pi.on("session_info_changed", async () => publish())

  pi.on("agent_start", async () => {
    busy = true
    publish()
  })

  pi.on("agent_settled", async () => {
    busy = false
    publish()
  })

  pi.on("tool_call", async event => {
    const input = event.input as Record<string, unknown>
    if (event.toolName.startsWith("mcp__forgejo__") && typeof input.index === "number") {
      assign({ ticket: input.index, branch: work?.branch, source: "forgejo" })
      return
    }
    const found = worktreeIn(JSON.stringify(input))
    if (found) assign({ ticket: ticketInBranch(found.branch), branch: found.branch, source: "worktree" })
  })

  pi.on("tool_result", async event => {
    if (event.toolName === "bash" && /git worktree add/.test(String((event.input as { command?: unknown }).command))) {
      worktrees = await loadWorktrees(process.cwd())
    }
  })

  pi.registerCommand("ticket", {
    description: "Fixer le ticket de la session : /ticket 106 [branche], /ticket auto, /ticket off",
    handler: async (args, ctx) => {
      const [first, branch] = args.trim().split(/\s+/)
      if (first === "auto") {
        work = undefined
        pi.appendEntry(ENTRY_TYPE, undefined)
      } else if (first === "off") {
        work = { source: "manual" }
        pi.appendEntry(ENTRY_TYPE, work)
      } else if (/^#?\d+$/.test(first ?? "")) {
        work = { ticket: Number(first.replace("#", "")), branch, source: "manual" }
        pi.appendEntry(ENTRY_TYPE, work)
      } else {
        ctx.ui.notify(`Ticket actuel : ${label(work ?? {})} (${work?.source ?? "auto"})`, "info")
        return
      }
      publish()
    },
  })

  pi.registerCommand("tickets", {
    description: "Afficher ou masquer le tableau des sessions pi et de leurs tickets",
    handler: async () => {
      showBoard = !showBoard
      renderBoard()
    },
  })
}
