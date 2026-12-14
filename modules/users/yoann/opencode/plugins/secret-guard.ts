import { Plugin } from "@opencode/plugin"
import { blocked } from "/home/yoann/Projets/nixos/modules/users/yoann/agent-layer/secret-guard.ts"

export default Plugin.define({
  id: "yoann.secret-guard",
  async setup(ctx) {
    await ctx.tool.hook("execute.before", async ({ tool, input }) => {
      if (await blocked(tool, input)) {
        throw new Error("Direct secret access blocked. Leave this operation to yoann.")
      }
    })
  },
})
