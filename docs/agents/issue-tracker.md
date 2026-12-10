# Issue tracker: Forgejo

Issues and specs for this repo live as Forgejo issues on `forge.macopla.com`
(repo `yoann/NixOS`). Use the `tea` CLI; run it inside the clone so it infers
the repo from `git remote`.

## Conventions

- **Create**: `tea issues create --title "..." --description "..." [--labels a,b]`. Heredoc for multi-line bodies.
- **Check after create**: read the issue back (`tea issues <n>`) and confirm title and body match before creating the next one. A batch once shifted every body one slot.
- **Read**: `tea issues <n> --comments` (`--output json` for parsing).
- **List**: `tea issues list --state open --fields index,title,labels,assignees --output json`, filter with `--labels`.
- **Parent/child**: Forgejo has no sub-issues. Put `Part of #<parent>` at the top of the child body and add the child to a task list in the parent body.
- **Comment**: `tea comment <n> "..."`
- **Labels**: `tea issues edit <n> --add-labels "..."` / `--remove-labels "..."`
- **Close**: `tea comment <n> "..."` then `tea issues close <n>`.

## Pull requests as a triage surface

**PRs as a request surface: no.** _(Set to `yes` if this repo treats external PRs as feature requests; `/triage` reads this flag.)_

## When a skill says "publish to the issue tracker"

Create a Forgejo issue.

## When a skill says "fetch the relevant ticket"

Read it as in **Read** above.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a single issue with **child** issues as tickets.

- **Map**: an issue labelled `wayfinder:map`, holding the Notes / Decisions-so-far / Fog body.
- **Child ticket**: `Part of #<map>` at the top of the body, listed in the map's task list. Label `wayfinder:<type>` (`research`/`prototype`/`grilling`/`task`).
- **Blocking**: Forgejo native issue dependencies.
  Add: `tea api -X POST '/repos/{owner}/{repo}/issues/<child>/dependencies' -F index=<blocker> -f owner=yoann -f repo=NixOS`.
  Read: `tea api '/repos/{owner}/{repo}/issues/<child>/dependencies'`. Unblocked when every listed blocker is closed.
- **Frontier**: open children of the map, minus those with an open blocker or an assignee; first in map order wins.
- **Claim**: `tea issues edit <n> --add-assignees yoann`, the session's first write.
- **Resolve**: `tea comment <n> "<answer>"`, `tea issues close <n>`, then append a gist + link to the map's Decisions-so-far.

## Pull requests

- **Edit body**: `tea pulls edit <n> --description "$(cat body.md)"`.
- **Read review comments**: `tea api /repos/yoann/NixOS/pulls/<n>/reviews`, then `tea api /repos/yoann/NixOS/pulls/<n>/reviews/<id>/comments` for each review.
