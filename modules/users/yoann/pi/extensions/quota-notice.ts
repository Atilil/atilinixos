import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent"
import { type Account, isFresh, quota, readAccounts } from "../provider-quotas.ts"

const customType = "quota-notice"
const providers = { claude: "Claude", codex: "OpenAI" }
const launchers = new Set(["Agent", "SubagentWorkflow"])

type Key = keyof typeof providers
type Level = "ok" | "low" | "exhausted" | "unknown"
type Levels = Record<Key, Level>

const advice = {
  low: "Prefer the other provider for new subagents.",
  exhausted: "Launch no new subagent on it.",
}

function assess(name: string, account: Account | undefined, now: number): { level: Level; text: string } {
  if (!isFresh(account, now)) return { level: "unknown", text: `${name} quota: unknown, do not assume it is available.` }
  const windows = [{ label: "5h", data: quota(account, false, now) }, { label: "weekly", data: quota(account, true, now) }]
  // A window without data is unused or already reset.
  const [worst] = windows.flatMap(({ label, data }) => data ? [{ label, ...data }] : [])
    .sort((a, b) => b.usedPercent - a.usedPercent || b.resetsAt - a.resetsAt)
  if (!worst || worst.usedPercent < 80) return { level: "ok", text: `${name} quota: available again.` }
  const level = worst.usedPercent >= 95 ? "exhausted" : "low"
  const reset = new Date(worst.resetsAt * 1000)
    .toLocaleString("en-GB", { weekday: "short", hour: "2-digit", minute: "2-digit" })
  return {
    level,
    text: `${name} quota: ${Math.floor(worst.usedPercent)}% of the ${worst.label} window used, resets ${reset}. ${advice[level]}`,
  }
}

export default function (pi: ExtensionAPI) {
  const silent = (): Levels => ({ claude: "ok", codex: "ok" })
  let announced = silent()

  // Only level changes reach the context; silence means the last notice still holds.
  const notice = () => {
    const accounts = readAccounts()
    const now = Date.now() / 1000
    const lines: string[] = []
    const levels = { ...announced }
    for (const key of Object.keys(providers) as Key[]) {
      const { level, text } = assess(providers[key], accounts[key], now)
      if (level === announced[key]) continue
      levels[key] = level
      lines.push(text)
    }
    if (!lines.length) return
    announced = levels
    return { customType, content: lines.join("\n"), display: true, details: levels }
  }

  const restore = (_event: unknown, ctx: ExtensionContext) => {
    announced = silent()
    for (const entry of ctx.sessionManager.getBranch().toReversed()) {
      // The summary may have dropped older notices.
      if (entry.type === "compaction") return
      if (entry.type !== "custom_message" || entry.customType !== customType) continue
      announced = { ...announced, ...entry.details as Levels }
      return
    }
  }
  pi.on("session_start", restore)
  pi.on("session_tree", restore)
  pi.on("session_compact", () => { announced = silent() })

  // Subagents have no UI and do not choose models.
  pi.on("before_agent_start", (_event, ctx) => {
    if (!ctx.hasUI) return
    const message = notice()
    if (message) return { message }
  })
  pi.on("tool_result", (event, ctx) => {
    if (!ctx.hasUI || !launchers.has(event.toolName)) return
    const message = notice()
    if (message) pi.sendMessage(message, { deliverAs: "steer" })
  })
}
