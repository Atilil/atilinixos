import assert from "node:assert/strict"
import test from "node:test"
import { openCode, pi } from "./guard-harness.mjs"

test("OpenCode requests approval for a Git push from this checkout", async () => {
  assert.deepEqual(await openCode("gh-guard", "git push origin example"), ["gh-guard"])
})

test("Pi blocks an unconfirmed Git push", async () => {
  assert.equal((await pi("gh-guard", "git push origin example")).block, true)
  assert.equal(await pi("gh-guard", "git status"), undefined)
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
