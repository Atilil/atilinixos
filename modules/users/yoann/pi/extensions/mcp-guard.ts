import type { ExtensionAPI } from "@earendil-works/pi-coding-agent"

// Publishing work for review, which the maintainer reads before anything is merged.
// Merges, deletions, state changes and repository settings still prompt.
const PUBLISH = new Set(
  [
    "create_issue",
    "update_issue",
    "create_issue_comment",
    "edit_issue_comment",
    "add_issue_dependency",
    "add_issue_labels",
    "create_pull_request",
    "update_pull_request",
  ].map(name => `mcp__forgejo__${name}`),
)

// Server annotations are unverified hints and a missing hint counts as "may write":
// a call skips the prompt only when its server declares the tool read-only,
// or both non-destructive and closed-world.
export default function (pi: ExtensionAPI) {
  pi.on("tool_call", async (event, ctx) => {
    if (!event.toolName.startsWith("mcp__") || PUBLISH.has(event.toolName)) return
    const hints = pi.getAllTools().find(tool => tool.name === event.toolName)?.annotations
    const needsApproval =
      hints?.destructiveHint === true ||
      (!hints?.readOnlyHint && ((hints?.destructiveHint ?? true) || (hints?.openWorldHint ?? true)))
    if (!needsApproval) return
    if (ctx.hasUI && await ctx.ui.confirm("Autoriser cet appel MCP ?", `${event.toolName} ${JSON.stringify(event.input)}`)) return
    return { block: true, reason: `${event.toolName} was not approved.` }
  })
}
