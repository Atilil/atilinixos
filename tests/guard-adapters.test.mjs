import assert from "node:assert/strict"
import test from "node:test"
import { openCode, pi } from "./guard-harness.mjs"

test("both adapters let an explicit topic branch push through without approval", async () => {
  for (const command of [
    "git push origin example",
    "git push -u origin feat/automatic-draft",
    "git -C ../repo push --set-upstream origin fix/x:fix/x",
  ]) {
    assert.deepEqual(await openCode("gh-guard", command), [], command)
    assert.equal(await pi("gh-guard", command), undefined, command)
  }
})

test("both adapters still request approval when the pushed branch is implicit or main", async () => {
  for (const command of [
    "git push",
    "git push origin",
    "git push origin main",
    "git push origin feat/x main",
    "git push origin HEAD",
    "git push origin feat/x:refs/heads/master",
    "git push --all origin",
    "git push --tags origin",
  ]) {
    assert.deepEqual(await openCode("gh-guard", command), ["gh-guard"], command)
    assert.equal((await pi("gh-guard", command)).block, true, command)
  }
  assert.equal(await pi("gh-guard", "git status"), undefined)
})

test("both adapters still block a forced push to a topic branch", async () => {
  await assert.rejects(openCode("gh-guard", "git push --force origin feat/x"), /Blocked by gh-guard/)
  assert.match((await pi("gh-guard", "git push -f origin feat/x")).reason, /Blocked by gh-guard/)
})

test("both adapters require confirmation for a Nix build", async () => {
  const command = "nix build .#example"
  assert.deepEqual(await openCode("nix-guard", command), ["nix-guard"])
  assert.equal((await pi("nix-guard", command)).reason, "Nix operation not confirmed.")
})

test("both adapters block a fictitious secret path and allow a normal file", async () => {
  await assert.rejects(openCode("secret-guard", "cat example/.env"), /Direct secret access blocked/)
  assert.equal((await pi("secret-guard", "cat example/.env")).block, true)
  assert.deepEqual(await openCode("secret-guard", "cat example/README.md"), [])
  assert.equal(await pi("secret-guard", "cat example/README.md"), undefined)
})

test("both adapters name the rule that blocked the call", async () => {
  const reason = /\(protected path: \/\.env\)/
  await assert.rejects(openCode("secret-guard", "cat example/.env"), reason)
  assert.match((await pi("secret-guard", "cat example/.env")).reason, reason)
  assert.match((await pi("secret-guard", "env | grep CME")).reason, /secret manager or environment read: env/)
})
