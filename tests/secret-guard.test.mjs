import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import { registerHooks } from "node:module"
import test from "node:test"
import { fileURLToPath } from "node:url"

const root = new URL("../modules/users/yoann/", import.meta.url)
const claude = fileURLToPath(new URL("claude/hooks/secret-guard.py", root))
registerHooks({
  resolve(specifier, context, next) {
    if (specifier === "@opencode/plugin") {
      return { shortCircuit: true, url: "data:text/javascript,export const Plugin={define:x=>x}" }
    }
    if (specifier.endsWith("/secret-guard.ts") && context.parentURL?.endsWith("/secret-guard.ts")) {
      return next(new URL("agent-layer/secret-guard.ts", root).href, context)
    }
    return next(specifier, context)
  },
})

const { default: plugin } = await import(new URL("opencode/plugins/secret-guard.ts", root))
const { default: extension } = await import(new URL("pi/secret-guard.ts", root))
let before, call
await plugin.setup({ tool: { hook(name, fn) {
  assert.equal(name, "execute.before")
  before = fn
} } })
extension({ on(name, fn) {
  assert.equal(name, "tool_call")
  call = fn
} })

function decision(command, block) {
  const input = { command }
  test(`Claude: ${command}`, () => {
    const result = spawnSync("python3", ["-I", claude], {
      input: JSON.stringify({ tool_name: "Bash", tool_input: input }),
    })
    assert.equal(result.status, block ? 2 : 0, result.stderr.toString())
  })
  test(`OpenCode: ${command}`, async () => {
    const run = before({ tool: "shell", input })
    if (block) await assert.rejects(run, /Direct secret access blocked/)
    else await run
  })
  test(`Pi: ${command}`, async () => {
    const result = await call({ toolName: "bash", input })
    assert.equal(result?.block, block ? true : undefined)
  })
}

decision("git log --grep='pass arguments' --oneline", false)
decision("git status && git log --grep='pass arguments'", false)
decision('git commit -m "fix(cli): pass arguments to the child"', false)
decision('git commit -m "fix" -m "pass arguments"', false)
decision("git log --all --grep 'pass arguments'", false)
decision('git -C fixtures log --grep="pass arguments"', false)
decision("cat fixtures/secrets.nix", false)
decision("pass show fixture", true)
decision("pass show fixture && git log --grep='pass arguments'", true)
decision("git status && git log --grep='pass arguments' && pass show fixture", true)
decision('git commit -m "fix" -m "$(pass show fixture)"', true)
decision('git commit -m "fix" -m "pass arguments"; rbw get fixture', true)
decision('git commit -m "fix" -m "pass arguments fixtures/.env"', true)
decision("git log --grep='pass arguments' && pass show fixture", true)
decision("git commit -m 'pass arguments'; rbw get fixture", true)
decision('git commit -m "$(pass show fixture)"', true)
decision("git log --grep='fixture' | sh -c 'pass show fixture'", true)
decision("git commit -m 'pass arguments' && cat fixtures/.env", true)
decision('git commit -m "pass arguments $FIXTURE_TOKEN"', true)
