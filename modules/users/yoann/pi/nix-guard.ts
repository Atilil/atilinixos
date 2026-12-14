import { isToolCallEventType, type ExtensionAPI } from "@earendil-works/pi-coding-agent"
import { guarded } from "/home/yoann/Projets/nixos/modules/users/yoann/agent-layer/nix-guard.ts"

export default function (pi: ExtensionAPI) {
  pi.on("tool_call", async (event, ctx) => {
    if (!isToolCallEventType("bash", event)) return
    try {
      const command = guarded(event.input.command)
      if (!command) return
      if (ctx.hasUI && await ctx.ui.confirm("Confirmer cette opération Nix lourde ?", event.input.command)) {
        event.input.command = command
        return
      }
    } catch {
      return { block: true, reason: "Run one Nix operation at a time as a standalone foreground command." }
    }
    return { block: true, reason: "Nix operation not confirmed." }
  })
}
