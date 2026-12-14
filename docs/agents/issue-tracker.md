# Issue tracker: Forgejo

Issues and specs for this repo live as Forgejo issues of `yoann/NixOS` on
`forge.macopla.com`. Use the `forgejo` MCP server (owner `yoann`, repo `NixOS`)
for every operation, never `gh` or `glab`. Use `get_my_user_info` to identify
the authenticated account. Forgejo needs the OpenBao
session opened by `use openbao` in `.envrc`.

`modules/users/yoann/mcp.nix` declares the authenticated Forgejo and GitHub
servers for yoann. The Claude Code and OpenCode adapters each add this group
once. Pi uses only the generic servers from `modules/aspects/ai/mcp.nix`.

If MCP does not cover an operation, leave it to yoann. Never retrieve the
underlying credentials.

## Conventions

- **Language**: write Forgejo issues, PRs, comments and reviews in French. Use Conventional Commits in English.
- **Create**: `create_issue` (labels and assignees can be set in the same call).
- **Check after create**: read the issue back (`get_issue_by_index`) and confirm title and body match before creating the next one. A batch once shifted every body one slot.
- **Read**: `get_issue_by_index`, then `list_issue_comments`.
- **List**: `list_repo_issues`, filtered by `state` and `labels`; `search_issues` for text queries.
- **Parent/child**: Forgejo has no sub-issues. Put `Part of #<parent>` at the top of the child body and add the child to a task list in the parent body (`update_issue` with `body`).
- **Comment**: `create_issue_comment`.
- **Labels**: `add_issue_labels` / `remove_issue_labels`. A label must exist first (`list_repo_labels`).
- **Close**: the agent closes tickets it implements. Verify all acceptance criteria, post the result with `create_issue_comment`, then use `issue_state_change` to set the state to `closed`.

## Pull requests as a triage surface

**PRs as a request surface: no.** _(Set to `yes` if this repo treats external PRs as feature requests; `/triage` reads this flag.)_

## When a skill says "publish to the issue tracker"

Create a Forgejo issue on `yoann/NixOS`.

## When a skill says "fetch the relevant ticket"

Read it as in **Read** above.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a single issue with **child** issues as tickets.

- **Map**: an issue labelled `wayfinder:map`, holding the Notes / Decisions-so-far / Fog body.
- **Child ticket**: `Part of #<map>` at the top of the body, listed in the map's task list. Label `wayfinder:<type>` (`research`/`prototype`/`grilling`/`task`).
- **Blocking**: Forgejo native issue dependencies. Add with `add_issue_dependency` (`index` = child, `depends_on_index` = blocker); read with `list_issue_dependencies`. Unblocked when every listed blocker is closed.
- **Frontier**: open children of the map, minus those with an open blocker or an assignee; first in map order wins.
- **Claim**: set `assignee` to the `login` returned by `get_my_user_info`. Make this `update_issue` call the session's first write.
- **Resolve**: `create_issue_comment` with the answer, `issue_state_change` to `closed`, then append a gist + link to the map's Decisions-so-far.

## Pull requests

For multi-ticket work, review and fix the integration branch before opening a
single PR. Include one `Closes #<number>` line per completed ticket. Follow the
workspace Git approval rules for each push and PR creation.

The agent pushes with yoann's SSH key, opens the PR and addresses yoann's
review comments on the same branch. Yoann reviews in Forgejo, merges by
fast-forward and deletes the branch.

- **Open**: `create_pull_request`.
- **Read**: `get_pull_request_by_index`, `get_pull_request_diff`.
- **Edit body**: `update_pull_request` with `body`.
- **Read review comments**: `list_pull_reviews`, then `list_pull_review_comments` for each review.
