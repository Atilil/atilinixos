import { readFileSync } from "node:fs"
import { homedir } from "node:os"
import { join } from "node:path"
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent"
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui"

// The Headroom plugin of Noctalia already polls both providers and caches the
// numbers without credentials, so every pi session reads them from there.
const cachePath = join(process.env.XDG_STATE_HOME || join(homedir(), ".local/state"), "noctalia/plugins/data/ayagmar/headroom/cache.json")
// Where yoann compacts by hand, well before the automatic compaction.
const marker = 120_000
const paint = (color: number, text: string) => `\x1b[38;5;${color}m${text}\x1b[39m`
const dim = (text: string) => paint(244, text)
const tokens = (n: number) => n >= 1e6 ? `${+(n / 1e6).toFixed(1)}M` : n >= 1000 ? `${+(n / 1000).toFixed(1)}k` : String(n)
const days = ["dim.", "lun.", "mar.", "mer.", "jeu.", "ven.", "sam."]

type Quota = { usedPercent: number; resetsAt: number }
type Account = { snapshot?: { fetchedAt: number; windows: (Quota & { kind: string; periodSeconds: number })[] } }

function readAccounts(): Record<string, Account> {
  try {
    const cache = JSON.parse(readFileSync(cachePath, "utf8"))
    return cache?.version === 2 ? cache.accounts ?? {} : {}
  } catch {
    return {}
  }
}

function quota(account: Account | undefined, weekly: boolean, now: number): Quota | undefined {
  const data = account?.snapshot
  if (!data || !Number.isFinite(data.fetchedAt) || data.fetchedAt > now || now - data.fetchedAt > 900) return
  if (!Array.isArray(data.windows)) return
  return data.windows.find(w => w?.kind === (weekly ? "weekly" : "session") &&
    w.periodSeconds === (weekly ? 604800 : 18000) && Number.isFinite(w.usedPercent) &&
    w.usedPercent >= 0 && w.usedPercent <= 100 && Number.isFinite(w.resetsAt) && w.resetsAt > now)
}

function bar(size: number, percent?: number, context?: { used: number | null; limit: number }) {
  const used = context ? context.used ?? 0 : percent ?? 0
  const [yellow, orange, red] = context ? [80_000, 100_000, marker] : [60, 80, 95]
  const color = used >= red ? 196 : used >= orange ? 208 : used >= yellow ? 220 : 40
  const filled = Math.max(0, Math.min(size, Math.round(size * (percent ?? 0) / 100)))
  const mark = context && context.limit >= marker ? Math.round((size - 1) * marker / context.limit) : -1
  const segment = (start: number, end: number) =>
    paint(color, "█".repeat(Math.max(0, Math.min(end, filled) - start))) + dim("░".repeat(Math.max(0, end - Math.max(start, filled))))
  const body = mark < 0 ? segment(0, size) : segment(0, mark) + paint(15, "│") + segment(mark + 1, size)
  return `[${body}]`
}

function reset(q: Quota | undefined, weekly: boolean) {
  if (!q) return "—".padStart(weekly ? 10 : 5)
  const date = new Date(q.resetsAt * 1000)
  const time = date.toTimeString().slice(0, 5)
  return weekly ? `${days[date.getDay()]} ${time}` : time
}

type ContextUsage = ReturnType<ExtensionContext["getContextUsage"]>

function gauges(width: number, ctx: ExtensionContext, usage: ContextUsage, accounts: Record<string, Account>) {
  const limit = usage?.contextWindow ?? ctx.model?.contextWindow ?? 0
  const used = usage?.tokens ?? null
  const percent = used != null && limit > 0 ? used / limit * 100 : undefined
  const gap = "   "
  const minProvider = 55
  const pairWidth = 2 * minProvider + gap.length
  const minContext = 44
  const inlineWidth = minContext + gap.length + pairWidth
  const inline = width >= inlineWidth
  const paired = width >= pairWidth
  const maxColumn = 64
  const contextWidth = Math.min(maxColumn, inline ? minContext + Math.floor((width - inlineWidth) / 3) : width)
  const available = inline ? width - contextWidth - gap.length : width
  const column = Math.min(maxColumn, paired ? Math.floor((available - gap.length) / 2) : width)
  const narrow = column < minProvider
  const tiny = column < 44
  const labelWidth = narrow ? 4 : 9
  const count = `${used == null ? "—" : tokens(used)}/${limit ? tokens(limit) : "—"}`
  const detail = narrow ? count : `${percent == null ? "—" : percent.toFixed(1) + "%"} ${count}`
  const barSpace = column - labelWidth - "[] 100% 00:00   [] 100% lun. 00:00".length
  const left = Math.floor(barSpace / 2)
  const right = barSpace - left
  const label = (name: string) => (narrow ? name.slice(0, 3) : name).padEnd(labelWidth)
  const now = Date.now() / 1000
  const row = (name: string, account: Account | undefined, active: boolean) => {
    const short = quota(account, false, now)
    const week = quota(account, true, now)
    const pct = (q?: Quota) => (q ? `${Math.round(q.usedPercent)}%` : "—").padStart(4)
    const title = active ? `\x1b[1m${paint(81, label(name))}\x1b[22m` : label(name)
    const first = `${pct(short)} ${reset(short, false)}`
    const last = `${pct(week)} ${reset(week, true)}`
    if (tiny) return `${title}${first}  ${last}`
    return `${title}${bar(left, short?.usedPercent)} ${first}   ${bar(right, week?.usedPercent)} ${last}`
  }
  const provider = ctx.model?.provider
  const openai = row("OpenAI", accounts.codex, provider === "openai" || provider === "openai-codex")
  const claude = row("Claude", accounts.claude, provider === "claude-code" || provider === "anthropic")
  const size = contextWidth - labelWidth - detail.length - 3
  const context = label("Contexte") + (tiny ? detail : `${bar(size, percent, { used, limit })} ${detail}`)
  if (inline) return [[context, openai, claude].join(gap)]
  if (paired) return [context, openai + gap + claude]
  return [context, openai, claude]
}

function statistics(ctx: ExtensionContext) {
  let input = 0, output = 0, read = 0, write = 0, cost = 0
  let hit: number | undefined
  for (const entry of ctx.sessionManager.getEntries()) {
    const message = entry.type === "message" ? entry.message : undefined
    const usage = message?.role === "assistant" || message?.role === "toolResult" ? message.usage :
      entry.type === "usage" || entry.type === "compaction" || entry.type === "branch_summary" ? entry.usage : undefined
    if (!usage) continue
    input += usage.input
    output += usage.output
    read += usage.cacheRead
    write += usage.cacheWrite
    cost += usage.cost.total
    if (message?.role === "assistant") {
      const prompt = usage.input + usage.cacheRead + usage.cacheWrite
      hit = prompt ? 100 * usage.cacheRead / prompt : undefined
    }
  }
  return [`↑ ${tokens(input)}`, `↓ ${tokens(output)}`, read && `Cache ${tokens(read)}`, write && `W ${tokens(write)}`,
    read && hit != null && `Hit ${hit.toFixed(1)}%`, `$${cost.toFixed(3)}`].filter(Boolean).join("  ")
}

export default function (pi: ExtensionAPI) {
  pi.on("session_start", (_event, ctx) => {
    if (!ctx.hasUI) return
    ctx.ui.setFooter((tui, theme, footer) => {
      let accounts = readAccounts()
      let leaf: string | null | undefined
      let stats = ""
      let usage: ContextUsage
      let usageModel: string | undefined
      const refresh = setInterval(() => {
        accounts = readAccounts()
        tui.requestRender()
      }, 15_000)
      refresh.unref()
      const unsubscribe = footer.onBranchChange(() => tui.requestRender())
      return {
        dispose() {
          clearInterval(refresh)
          unsubscribe()
        },
        invalidate() { leaf = undefined },
        render(width) {
          const manager = ctx.sessionManager
          const model = ctx.model
          if (leaf !== manager.getLeafId() || usageModel !== model?.id) {
            leaf = manager.getLeafId()
            usageModel = model?.id
            stats = statistics(ctx)
            usage = ctx.getContextUsage()
          }
          const sub = model && (model.provider === "claude-code" || ctx.modelRegistry.isUsingOAuth(model)) ? " (sub)" : ""
          const right = [model?.id, model?.reasoning && pi.getThinkingLevel()].filter(Boolean).join(" • ")
          const left = stats + sub
          const branch = footer.getGitBranch()
          const path = [manager.getCwd().replace(homedir(), "~"), branch && `(${branch})`, manager.getSessionName()].filter(Boolean).join(" ")
          const status = [...footer.getExtensionStatuses().values()].join("  ")
          const lines = [theme.fg("dim", path)]
          const space = width - visibleWidth(path) - visibleWidth(status)
          if (status && space >= 2) lines[0] += " ".repeat(space) + status
          lines.push(...gauges(width, ctx, usage, accounts),
            left + " ".repeat(Math.max(2, width - visibleWidth(left + right))) + right)
          if (status && space < 2) lines.push(status)
          return lines.map(line => truncateToWidth(line, width))
        },
      }
    })
  })
}
