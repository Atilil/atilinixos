import { isToolCallEventType, type ExtensionAPI } from "@earendil-works/pi-coding-agent"
import { publications } from "/home/yoann/Projets/nixos/modules/users/yoann/agent-layer/gh-guard.ts"

export default function (pi: ExtensionAPI) {
  pi.on("tool_call", async (event, ctx) => {
    if (!isToolCallEventType("bash", event)) return
    try {
      const asks = publications(event.input.command)
      if (!asks.length) return
      if (ctx.hasUI && await ctx.ui.confirm("Confirmer la publication ?", event.input.command)) return
      return { block: true, reason: "Publication not confirmed." }
    } catch (error) {
      return { block: true, reason: String(error) }
    }
  })
}
