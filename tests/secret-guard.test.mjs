import assert from "node:assert/strict"
import { spawnSync } from "node:child_process"
import test from "node:test"
import { fileURLToPath } from "node:url"
import { openCode, pi } from "./guard-harness.mjs"

const root = new URL("../modules/users/yoann/", import.meta.url)
const claude = fileURLToPath(new URL("claude/hooks/secret-guard.py", root))

function decision(command, block) {
  const input = { command }
  test(`Claude: ${command}`, () => {
    const result = spawnSync("python3", ["-I", claude], {
      input: JSON.stringify({ tool_name: "Bash", tool_input: input }),
    })
    assert.equal(result.status, block ? 2 : 0, result.stderr.toString())
  })
  test(`OpenCode: ${command}`, async () => {
    const run = openCode("secret-guard", command)
    if (block) await assert.rejects(run, /Direct secret access blocked/)
    else assert.deepEqual(await run, [])
  })
  test(`Pi: ${command}`, async () => {
    const result = await pi("secret-guard", command)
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
