import { Plugin } from "@opencode/plugin"
import { guarded } from "/home/yoann/Projets/nixos/modules/users/yoann/agent-layer/nix-guard.ts"

export default Plugin.define({
  id: "yoann.nix-guard",
  async setup(ctx) {
    await ctx.permission.hook("evaluate", event => {
      if (event.action === "nix-guard" && event.effect === "allow") event.effect = "ask"
    })
    await ctx.tool.hook("execute.before", async ({ tool, input, sessionID, agent, messageID, id }) => {
      if (tool !== "shell") return
      const args = input as { command: string; background?: boolean }
      const command = guarded(args.command, args.background)
      if (!command) return
      await ctx.permission.assert({
        sessionID, agent, source: { type: "tool", messageID, id },
        action: "nix-guard", resources: [args.command], metadata: { command: args.command },
      })
      args.command = command
    })
  },
})
