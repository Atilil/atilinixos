import assert from "node:assert/strict"
import { registerHooks } from "node:module"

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

export async function openCode(name, command) {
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

export async function pi(name, command) {
  const { default: extension } = await import(new URL(`pi/extensions/${name}.ts`, adapters))
  let call
  extension({ on(event, handler) { if (event === "tool_call") call = handler } })
  return call({ type: "tool_call", toolName: "bash", input: { command } }, { hasUI: false })
}
