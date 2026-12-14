import assert from "node:assert/strict"
import { registerHooks } from "node:module"
import test from "node:test"

const checkout = new URL("../", import.meta.url)
const adapters = new URL("modules/users/yoann/", checkout)

registerHooks({
  resolve(specifier, context, next) {
    if (specifier === "@earendil-works/pi-coding-agent") {
      return { shortCircuit: true, url: "data:text/javascript,export const isToolCallEventType = (name, event) => name === event.toolName" }
    }
    if (specifier === "@opencode/plugin") {
      return { shortCircuit: true, url: "data:text/javascript,export const Plugin = { define: plugin => plugin }" }
    }
    const result = next(specifier, context)
    if (result.url.startsWith("file:")) {
      assert.ok(result.url.startsWith(checkout.href), `Import outside checkout: ${result.url}`)
    }
    return result
  },
})

async function openCode(name, command) {
  const { default: plugin } = await import(new URL(`opencode/plugins/${name}.ts`, adapters))
  const requests = []
  let before
  await plugin.setup({
    permission: { hook() {}, assert: request => requests.push(request.action) },
    tool: { hook(event, handler) { if (event === "execute.before") before = handler } },
  })
  await before({ tool: "shell", input: { command } })
  return requests
}

test("OpenCode requests approval for a Git push from this checkout", async () => {
  assert.deepEqual(await openCode("gh-guard", "git push origin example"), ["gh-guard"])
})

async function pi(name, command) {
  const { default: extension } = await import(new URL(`pi/${name}.ts`, adapters))
  let call
  extension({ on(event, handler) { if (event === "tool_call") call = handler } })
  return call({ type: "tool_call", toolName: "bash", input: { command } }, { hasUI: false })
}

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
