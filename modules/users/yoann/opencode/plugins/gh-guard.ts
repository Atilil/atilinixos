import { Plugin } from "@opencode/plugin"
import { publications } from "/home/yoann/Projets/nixos/modules/users/yoann/agent-layer/gh-guard.ts"

const confirm = new Set([
  "gh-guard", "forgejo_create_pull_request", "github_create_pull_request", "github_push_files",
])

export default Plugin.define({
  id: "yoann.gh-guard",
  async setup(ctx) {
    await ctx.permission.hook("evaluate", event => {
      if (confirm.has(event.action) && event.effect === "allow") event.effect = "ask"
    })
    await ctx.tool.hook("execute.before", async ({ tool, input, sessionID, agent, messageID, id }) => {
      if (tool !== "shell") return
      const command = (input as { command?: unknown } | undefined)?.command
      if (typeof command !== "string") return
      const asks = publications(command)
      if (!asks.length) return
      await ctx.permission.assert({
        sessionID, agent, source: { type: "tool", messageID, id },
        action: "gh-guard", resources: asks, metadata: { command },
      })
    })
  },
})
