import type { ExtensionAPI } from "@earendil-works/pi-coding-agent"
import { blocked, message } from "../../agent-layer/secret-guard.ts"

export default function (pi: ExtensionAPI) {
  pi.on("tool_call", async event => {
    const reason = await blocked(event.toolName, event.input)
    if (reason) {
      return { block: true, reason: message(reason) }
    }
  })
}
