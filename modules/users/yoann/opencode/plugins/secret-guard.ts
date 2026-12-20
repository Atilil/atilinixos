import { Plugin } from "@opencode/plugin"
import { blocked, message } from "../../agent-layer/secret-guard.ts"

export default Plugin.define({
  id: "yoann.secret-guard",
  async setup(ctx) {
    await ctx.tool.hook("execute.before", async ({ tool, input }) => {
      const reason = await blocked(tool, input)
      if (reason) {
        throw new Error(message(reason))
      }
    })
  },
})
