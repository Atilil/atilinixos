import assert from "node:assert/strict"
import { mkdirSync, mkdtempSync, writeFileSync } from "node:fs"
import { tmpdir } from "node:os"
import { registerHooks } from "node:module"
import { join } from "node:path"
import { test } from "node:test"

registerHooks({
  resolve(specifier, context, next) {
    if (specifier !== "typebox") return next(specifier, context)
    return { shortCircuit: true, url: "data:text/javascript,export const Type = { Object: properties => properties }" }
  },
})

const state = mkdtempSync(join(tmpdir(), "quota-notice-"))
process.env.XDG_STATE_HOME = state
const directory = join(state, "noctalia/plugins/data/ayagmar/headroom")
mkdirSync(directory, { recursive: true })
const { default: extension } = await import("../modules/users/yoann/pi/extensions/quota-notice.ts")

function cache(claude, codex, age = 0) {
  const now = Date.now() / 1000
  const account = usedPercent => ({ snapshot: { fetchedAt: now - age - 1, windows: [
    { kind: "session", periodSeconds: 18000, usedPercent, resetsAt: now + 3600 },
    { kind: "weekly", periodSeconds: 604800, usedPercent: 10, resetsAt: now + 86400 },
  ] } })
  writeFileSync(join(directory, "cache.json"), JSON.stringify({ version: 2, accounts: { claude: account(claude), codex: account(codex) } }))
}

function session(branch = [], hasUI = true) {
  const handlers = {}
  const sent = []
  let tool
  const ctx = { hasUI, sessionManager: { getBranch: () => branch } }
  extension({ on: (name, handler) => { handlers[name] = handler }, sendMessage: message => sent.push(message), registerTool: definition => { tool = definition } })
  const emit = (name, event = {}) => handlers[name](event, ctx)
  emit("session_start")
  return { emit, sent, read: async () => (await tool.execute()).content[0].text, start: () => emit("before_agent_start")?.message }
}

test("announces each level change once", () => {
  cache(79, 5)
  const { start } = session()
  assert.equal(start(), undefined)
  cache(82, 5)
  assert.match(start().content, /^Claude quota: 82% of the 5h window used, resets .+ Prefer the other provider/)
  cache(90, 5)
  assert.equal(start(), undefined)
  cache(95, 5)
  assert.match(start().content, /Launch no new subagent/)
  cache(0, 5)
  assert.equal(start().content, "Claude quota: available again.")
})

test("announces a stale cache once", () => {
  cache(10, 10, 1000)
  const { start } = session()
  assert.match(start().content, /Claude quota: unknown.*\nOpenAI quota: unknown/)
  assert.equal(start(), undefined)
})

test("steers after subagent launches only", () => {
  cache(85, 5)
  const { emit, sent } = session()
  emit("tool_result", { toolName: "bash" })
  assert.equal(sent.length, 0)
  emit("tool_result", { toolName: "Agent" })
  emit("tool_result", { toolName: "Agent" })
  assert.equal(sent.length, 1)
})

test("restores the announced levels, except across a compaction", () => {
  cache(85, 5)
  const entry = { type: "custom_message", customType: "quota-notice", details: { claude: "low", codex: "ok" } }
  assert.equal(session([entry]).start(), undefined)
  assert.ok(session([entry, { type: "compaction" }]).start())
  const { emit, start } = session([entry])
  emit("session_compact")
  assert.ok(start())
})

test("stays silent in subagents", () => {
  cache(99, 99)
  assert.equal(session([], false).start(), undefined)
})

test("reports both quotas on demand", async () => {
  cache(42, 7)
  assert.match(await session().read(), /^Claude: 42% of the 5h window used, .+; 10% of the weekly window used, .+\nOpenAI: 7% of the 5h/)
  cache(42, 7, 1000)
  assert.equal(await session().read(), "Claude: unknown\nOpenAI: unknown")
})
