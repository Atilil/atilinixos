import { mkdirSync, readdirSync, readFileSync, rmSync, watch, writeFileSync, type FSWatcher } from "node:fs"
import { tmpdir } from "node:os"
import { basename, join } from "node:path"
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent"
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui"

// Each pi process publishes what it works on in a shared runtime directory,
// so every session can show the work of the sessions in the other Kitty panes.
const REGISTRY = join(process.env.XDG_RUNTIME_DIR ?? tmpdir(), "pi-ticket-sessions")
const OWN_FILE = join(REGISTRY, `${process.pid}.json`)
const ENTRY_TYPE = "ticket-tracker"

// pi-background-tasks answers status requests on its EventBus API v1.
const BG_REQUEST = "pi-background-tasks:request:v1"
const BG_RESPONSE = "pi-background-tasks:response:v1"
const BG_TERMINAL = "pi-background-tasks:terminal:v1"
type BgResponse = { request_id?: string; ok?: boolean; result?: { tasks?: { status: string; triggerOnCompletion: boolean }[] } }

type Source = "implement" | "worktree" | "forgejo"
// `source` tells where the ticket comes from; the branch always follows the last worktree touched.
type Work = { ticket?: number; branch?: string; source: Source }
type State = "idle" | "working" | "waiting" | "done" | "question" | "blocked" | "error"
// `agent` is the name agent-session gives the Kitty window, so tab_bar.py can match both.
type Published = Partial<Work> & {
  pid: number
  agent?: string
  repo: string
  session?: string
  state: State
  updated: number
}
type Worktree = { path: string; branch: string }

// Lower rank wins. A session handles one ticket, which /implement names
// explicitly; the worktree and Forgejo heuristics only fill in when it is absent.
const RANK: Record<Source, number> = { implement: 0, worktree: 1, forgejo: 2 }

// The prompt arrives raw, but the session history stores the skill expanded.
const IMPLEMENT = /^(?:\/(?:skill:)?implement(?:-spec)?(?=\s)|<skill name="implement(?:-spec)?"[^>]*>[\s\S]*?<\/skill>)\s*([\s\S]*)$/
// A bare number only counts right after the command; inside a sentence, the
// ticket needs a # or an issue URL. The first one named is the ticket to handle.
const TICKET_ARGUMENT = /^(\d+)\b|(?:#|\/issues\/)(\d+)\b/

// Fixed 256-color codes rather than theme tokens, because themes have no orange.
const paint = (color: number, text: string) => `\x1b[38;5;${color}m${text}\x1b[39m`
const BULLET: Record<State, string> = {
  idle: paint(244, "○"),
  working: paint(220, "●"),
  waiting: paint(75, "◷"),
  done: paint(40, "●"),
  question: paint(208, "?"),
  blocked: paint(196, "●"),
  error: paint(196, "✕"),
}

// States in which the agent stays stuck until the user acts.
const ATTENTION: Partial<Record<State, string>> = {
  question: "pose une question",
  blocked: "attend une réponse",
  error: "s'est arrêté sur une erreur",
}

// Kitty forwards OSC 99 to the desktop notifications. It stays silent when the
// window has the focus, and a click on the notification brings the window up.
const osc99 = (metadata: string, payload = "") => {
  if (!process.stdout.isTTY) return
  process.stdout.write(`\x1b]99;i=pi-${process.pid}:${metadata};${Buffer.from(payload).toString("base64")}\x1b\\`)
}
const closeNotification = () => osc99("p=close")
const notify = (title: string, body: string) => {
  osc99("d=0:e=1:o=unfocused:p=title", title)
  osc99("d=1:e=1:o=unfocused:p=body", body)
}

const ticketInBranch = (branch: string) => {
  const match = branch.match(/(?:^|\/)(\d+)-/)
  return match ? Number(match[1]) : undefined
}

// A branch without a number, like fix/punctuation, keeps the ticket found before.
const merge = (current: Work | undefined, next: Work): Work => {
  if (!current) return next
  const branch = next.branch ?? current.branch
  const replaces =
    next.ticket !== undefined && (current.ticket === undefined || RANK[next.source] <= RANK[current.source])
  return replaces ? { ticket: next.ticket, branch, source: next.source } : { ...current, branch }
}

const implementTicket = (text: string) => {
  const match = text.trim().match(IMPLEMENT)?.[1].match(TICKET_ARGUMENT)
  return match ? Number(match[1] ?? match[2]) : undefined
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
  let state: State = "idle"
  let running = false
  let outcome: State = "done"
  let lastLine = ""
  let repo = ""
  let worktrees: Worktree[] = []
  let showBoard = true
  let ui: ExtensionContext["ui"] | undefined
  let watcher: FSWatcher | undefined
  let requests = 0
  const subagents = new Set<string>()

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
    const entries = sessions.map(s => {
      const self = s.pid === process.pid
      const marker = self ? theme.fg("accent", " ◀") : ""
      const text = `${s.session ? theme.fg("dim", `${s.session} · `) : ""}${s.repo} ${label(s)}`
      return { title: self ? theme.bold(text) : text, suffix: ` ${BULLET[s.state] ?? BULLET.idle}${marker}` }
    })
    ui.setWidget(
      ENTRY_TYPE,
      () => ({
        render(width: number) {
          const lines: string[] = []
          let row = ""
          for (const { title, suffix } of entries) {
            const room = width - visibleWidth(suffix)
            const item = room > 0 ? truncateToWidth(title, room) + suffix : truncateToWidth(suffix.trim(), width)
            const next = row ? row + "   " + item : item
            if (row && visibleWidth(next) > width) {
              lines.push(row)
              row = item
            } else {
              row = next
            }
          }
          lines.push(row)
          return lines.map(line => " ".repeat(Math.max(0, width - visibleWidth(line))) + line)
        },
        invalidate: () => {},
      }),
      { placement: "belowEditor" },
    )
  }

  const publish = () => {
    if (!ui) return
    ui.setTitle(`π ${work?.ticket ? `#${work.ticket} ` : ""}· ${repo}`)
    const entry: Published = {
      ...work,
      pid: process.pid,
      agent: process.env.SHPOOL_SESSION_NAME,
      repo,
      session: pi.getSessionName(),
      state,
      updated: Date.now(),
    }
    mkdirSync(REGISTRY, { recursive: true })
    writeFileSync(OWN_FILE, JSON.stringify(entry))
    renderBoard()
  }

  const assign = (found: Work) => {
    const next = merge(work, found)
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

  // codemode scripts call Forgejo as tools.mcp__forgejo__<name>({ ..., index: 106 }).
  const forgejoTicket = (toolName: string, input: Record<string, unknown>) => {
    if (toolName.startsWith("mcp__forgejo__") && typeof input.index === "number") return input.index
    const match = String(input.code ?? "").match(/mcp__forgejo__\w+\(\{[^}]*\bindex:\s*(\d+)/)
    return match ? Number(match[1]) : undefined
  }

  const detect = (toolName: string, input: Record<string, unknown>): Work | undefined => {
    const found = worktreeIn(JSON.stringify(input))
    if (found) return { ticket: ticketInBranch(found.branch), branch: found.branch, source: "worktree" }
    const ticket = forgejoTicket(toolName, input)
    if (ticket !== undefined) return { ticket, source: "forgejo" }
  }

  const isWork = (data: unknown): data is Work =>
    typeof data === "object" && data !== null && (data as Work).source in RANK

  // Replays the tool calls of the session so that a session which worked
  // before the extension loaded still shows its ticket after /reload.
  const replay = (entries: ReturnType<ExtensionContext["sessionManager"]["getBranch"]>) => {
    for (const entry of entries) {
      if (entry.type === "custom" && entry.customType === ENTRY_TYPE && isWork(entry.data)) {
        work = merge(work, entry.data)
      }
      if (entry.type !== "message") continue
      if (entry.message.role === "user") {
        const content = entry.message.content
        const text = typeof content === "string" ? content : content.flatMap(p => (p.type === "text" ? [p.text] : [])).join("")
        const ticket = implementTicket(text)
        if (ticket !== undefined) work = merge(work, { ticket, source: "implement" })
      }
      if (entry.message.role !== "assistant") continue
      for (const part of entry.message.content) {
        if (part.type !== "toolCall") continue
        const next = detect(part.name, part.arguments as Record<string, unknown>)
        if (next) work = merge(work, next)
      }
    }
  }

  pi.on("session_start", async (_event, ctx) => {
    ui = ctx.hasUI ? ctx.ui : undefined
    repo = basename(ctx.cwd)
    worktrees = await loadWorktrees(ctx.cwd)
    work = undefined
    replay(ctx.sessionManager.getBranch())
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
    if (!ui) return
    if (ATTENTION[state]) closeNotification()
    ui = undefined
    watcher?.close()
    watcher = undefined
    rmSync(OWN_FILE, { force: true })
  })

  pi.on("session_info_changed", async () => publish())

  const setState = (next: State, detail = "") => {
    const previous = state
    state = next
    publish()
    if (!ui || next === previous) return
    const reason = ATTENTION[next]
    if (reason) notify(`${repo}${work?.ticket ? ` #${work.ticket}` : ""} · pi ${reason}`, detail.slice(0, 200))
    else if (ATTENTION[previous]) closeNotification()
  }

  // Counts the background tasks whose completion will wake this session up;
  // without pi-background-tasks the request times out and counts none.
  const backgroundTasks = () =>
    new Promise<number>(resolve => {
      const id = `${ENTRY_TYPE}-${process.pid}-${++requests}`
      const finish = (count: number) => {
        clearTimeout(timer)
        off()
        resolve(count)
      }
      const timer = setTimeout(() => finish(0), 1000)
      const off = pi.events.on(BG_RESPONSE, data => {
        const response = data as BgResponse
        if (response.request_id !== id) return
        const tasks = response.ok ? (response.result?.tasks ?? []) : []
        finish(tasks.filter(t => t.status === "running" && t.triggerOnCompletion).length)
      })
      pi.events.emit(BG_REQUEST, {
        schema_version: "pi-background-tasks.extension-request.v1",
        request_id: id,
        operation: "status",
        payload: {},
      })
    })

  // A run that ends while a background task or subagent still runs only
  // pauses: their completion starts the next run.
  const settle = async () => {
    const pending = subagents.size + (await backgroundTasks())
    if (!running) setState(pending > 0 ? "waiting" : "done")
  }

  const resettle = () => {
    if (state === "waiting") void settle()
  }

  pi.events.on(BG_TERMINAL, resettle)
  pi.events.on("subagents:started", data => {
    subagents.add((data as { id: string }).id)
  })
  for (const channel of ["subagents:completed", "subagents:failed"]) {
    pi.events.on(channel, data => {
      subagents.delete((data as { id: string }).id)
      resettle()
    })
  }

  pi.on("agent_start", async () => {
    running = true
    setState("working")
  })

  // A question asked in plain text ends the run like any answer, so only the
  // final "?" tells it apart from finished work.
  pi.on("agent_end", async event => {
    const last = event.messages.findLast(m => m.role === "assistant")
    if (last?.role !== "assistant") return
    const text = last.content.flatMap(part => (part.type === "text" ? [part.text] : [])).join("").trim()
    lastLine = text.split("\n").at(-1) ?? ""
    outcome = last.stopReason === "error" ? "error" : text.endsWith("?") ? "question" : "done"
  })

  pi.on("agent_settled", async event => {
    running = false
    if (!event.aborted && outcome === "done") await settle()
    else setState(event.aborted ? "idle" : outcome, lastLine)
  })

  pi.on("ui_prompt_start", async event => setState("blocked", event.title))

  pi.on("ui_prompt_end", async () => setState(running ? "working" : "idle"))

  pi.on("input", async event => {
    const ticket = implementTicket(event.text)
    if (ticket !== undefined) assign({ ticket, source: "implement" })
  })

  pi.on("tool_call", async event => {
    const next = detect(event.toolName, event.input as Record<string, unknown>)
    if (next) assign(next)
  })

  pi.on("tool_result", async event => {
    if (event.toolName === "bash" && /git worktree add/.test(String((event.input as { command?: unknown }).command))) {
      worktrees = await loadWorktrees(process.cwd())
    }
  })

  pi.registerCommand("tickets", {
    description: "Afficher ou masquer le tableau des sessions pi et de leurs tickets",
    handler: async () => {
      showBoard = !showBoard
      renderBoard()
    },
  })
}
