# Issue tracker: Forgejo

Issues and specs for this repo live as Forgejo issues of `yoann/NixOS` on
`forge.macopla.com`. Use the `forgejo` MCP server (owner `yoann`, repo `NixOS`)
for every operation, never `gh` or `glab`. It runs as the `claude` account,
which has write access to this repo. The server is declared user-wide in
home-manager (`modules/users/yoann/claude/package.nix`) and needs the OpenBao
session opened by `use openbao` in `.envrc`.

For what the MCP server does not cover, fall back to the REST API with `curl`
and `jq`. The token is read inline from OpenBao's HTTP API (`bao` is not
installed on PATH), so it is never exported to the shell environment:

```bash
tok() { curl -fsS -H "X-Vault-Token: $(cat ~/.vault-token)" "$BAO_ADDR/v1/secret/data/claude/forgejo" | jq -r .data.data.token; }
curl -fsS -H "Authorization: token $(tok)" https://forge.macopla.com/api/v1/repos/yoann/NixOS/<endpoint> | jq
```

## Conventions

- **Create**: `create_issue` (labels and assignees can be set in the same call).
- **Check after create**: read the issue back (`get_issue_by_index`) and confirm title and body match before creating the next one. A batch once shifted every body one slot.
- **Read**: `get_issue_by_index`, then `list_issue_comments`.
- **List**: `list_repo_issues`, filtered by `state` and `labels`; `search_issues` for text queries.
- **Parent/child**: Forgejo has no sub-issues. Put `Part of #<parent>` at the top of the child body and add the child to a task list in the parent body (`update_issue` with `body`).
- **Comment**: `create_issue_comment`.
- **Labels**: `add_issue_labels` / `remove_issue_labels`. A label must exist first (`list_repo_labels`).
- **Close**: `create_issue_comment` with the result, then `issue_state_change` to `closed`.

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
- **Claim**: `update_issue` with `assignee: claude` (the MCP account), the session's first write.
- **Resolve**: `create_issue_comment` with the answer, `issue_state_change` to `closed`, then append a gist + link to the map's Decisions-so-far.

## Pull requests

Branches are pushed with yoann's SSH key; claude opens the PR, yoann reviews and merges it (fast-forward).

- **Open**: `create_pull_request`.
- **Read**: `get_pull_request_by_index`, `get_pull_request_diff`.
- **Edit body**: `update_pull_request` with `body`.
- **Read review comments**: `list_pull_reviews`, then `list_pull_review_comments` for each review.
