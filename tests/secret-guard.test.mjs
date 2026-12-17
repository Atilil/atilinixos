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

decision('[ -e "$d/.envrc" ]', false)
decision("git -C fixtures ls-files .envrc", false)
decision("git check-ignore -v .envrc", false)
decision("git log --oneline -- .envrc", false)
decision("ls -ld fixtures/.envrc 2>/dev/null", false)
decision("stat fixtures/.envrc", false)
decision("find fixtures -name .envrc", false)
decision("ls -la fixtures/.envrc", true)
decision("ls ~/.password-store", true)
decision("find ~/.password-store -name '*.gpg'", true)
decision("grep -rln 'openbao' modules/", false)
decision("cat .envrc", true)
decision("grep x .envrc", true)
decision("grep -rn sops fixtures/.envrc", true)
decision("grep -rn 'FIXTURE_TOKEN=' fixtures", true)
decision("find fixtures -name .envrc -exec cat {} +", true)
decision("git show HEAD:.envrc", true)
decision("git diff -- .envrc", true)
decision("git log -p -- .envrc", true)
decision("git ls-files .envrc | xargs cat", true)
decision("[ -e .envrc ] && cat .envrc", true)
decision('ls "$(cat .envrc)"', true)
decision("git check-ignore --stdin < .envrc", true)
decision("ls .envrc; cat $_", true)
decision('test -f .envrc && cat "${_}"', true)
decision("grep --regexp=. .envrc", true)
decision("grep -e. .envrc", true)
decision("grep -T '' .envrc", true)
decision("rg -E utf-8 x .envrc", true)
decision("git ls-files -s .envrc", true)
decision("git ls-files -X .envrc -i -o", true)
decision("grep -rn -e openbao -A 2 modules/", false)
