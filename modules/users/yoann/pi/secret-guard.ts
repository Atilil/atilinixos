import type { ExtensionAPI } from "@earendil-works/pi-coding-agent"
import { blocked } from "/home/yoann/Projets/nixos/modules/users/yoann/agent-layer/secret-guard.ts"

export default function (pi: ExtensionAPI) {
  pi.on("tool_call", async event => {
    if (await blocked(event.toolName, event.input)) {
      return { block: true, reason: "Direct secret access blocked. Leave this operation to yoann." }
    }
  })
}
