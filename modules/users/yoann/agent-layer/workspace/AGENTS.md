# AGENTS.md

Instructions for any agent working under the `~/Projets` workspace root.

---

## User profile

Former helpdesk technician, 40, retraining into DevOps. Wants to build skills
across DevOps in general. Enjoys automation, learning new concepts, exploring
new tools, and homelabbing.

Long-term goal: become an engineer.

---

## Git

For requested changes, create a dedicated worktree and topic branch without
asking. Commit without confirmation using repository conventions, without
session links or AI attribution.

`main` is protected in every repository. Push the topic branch and open a
PR/MR to `main` without asking, and push review updates the same way. Share
the link and stop for human review.

When PRs or deploy steps depend on each other, across repos too, open the
message with a numbered list in application order. State the prerequisite in
the dependent PR's body and open it as a draft until the prerequisite lands.

When asked to address review feedback, read the review on the forge, test
the fixes and commit them on the same branch. Update the existing PR/MR.
Leave approval and merge to the user. Never push directly to `main`,
force-push or change branch protections.

## Repo resources

- A resource that serves one repo lives in that repo; it moves to the global
  agent layer only when its reuse justifies it, decided case by case.
- Repo skills go in `.agents/skills/`, with a versioned link
  `.claude/skills → .agents/skills` for Claude Code.
- In a worktree, the session keeps the devShell it started with. When the
  branch changes the devShell or `flake.nix`, or the work happens in another
  repo than the session's, run commands through `nix develop -c <command>`
  from that repo, `git commit` included: its pre-commit hooks need that
  devShell's tools. Push only after the commit itself succeeded; a pipe such
  as `| tail` hides its exit status.

## Code quality

- Prefer readability over minor DRY gains. Extract abstractions only when they
  remove substantial duplication or isolate meaningful logic.
- Fix lint violations rather than disabling rules. Reserve exclusions for generated code.
- Split files by responsibility. Avoid creating tiny files without a distinct purpose.
- Before a structural refactor, present the target file layout and obtain approval.
  Offer alternatives when a meaningful design choice exists.

## Repository layout

This directory is the local root of a multi-repo workspace. `nixos/`, `keyboards/`,
`jellyfin/` and `homelab/ops/` carry their own `AGENTS.md`; the other `homelab/`
repos have none — their facts live in `README.md`, `docs/` and the code (see
*Where facts live*).

The `homelab/` infrastructure repos are listed in `homelab/ops/mani.yaml`, the
source of truth for their paths and remotes.

| Repo | Remote | Contents |
|---|---|---|
| `homelab/.github/` | `github.com:atilili-homelab/.github` | GitHub organisation profile README |
| `nixos/` | `forge.macopla.com:yoann/NixOS` | Laptop config: NixOS, Umbriel, home-manager; also hosts the agent layer (this file, global context, skills) and the agents |
| `notes/` | `gitlab.com:atilili/notes` | Obsidian vault (working notes) |
| `wiki/` | `gitlab.com:atilili/wiki` | BookStack documentation export |
| `quickdata/` | local | NocoDB infrastructure project |
| `keyboards/` | `forge.macopla.com:yoann/keyboards` | DIY keyboard firmware monorepo: Corne (QMK), Totem (ZMK, USB dongle) |
| `jellyfin/` | local dir; repos `github.com:Atilil/{jellyfin-plugins,jellytag,watchsync}` | User's own Jellyfin plugins |
| `forks/` | local dir; e.g. `github.com:Atilil/noctalia-greeter` | Forks of upstream projects |
| `learning/` | local | Course material and exercises |

`homelab/` is a plain directory, not a repo: it groups the infrastructure repos,
which form one chain (Packer → OpenTofu → Ansible → Docker). The Forgejo repos are
push-mirrored to GitHub `atilili-homelab/<repo>` (public showcase for recruiters,
not meant for reuse), and some to GitLab as a private backup. The former
`gitlab.com:atilili/homelab` monorepo is retired.

**Operational documentation** — incident runbooks, project kanban,
troubleshooting notes — lives in `notes/` (Obsidian vault).

---

## Where facts live

A repository's facts live in that repository: its `AGENTS.md` (or `CLAUDE.md`),
`README.md` and `docs/`, then the code itself (machines in `homelab/opentofu/proxmox/*.tfvars`,
groups in `homelab/ansible/inventory/`, services in
`homelab/docker/komodo/stacks.toml`). There is no central facts file.

The reason is drift: duplicated facts diverge, and an answer drawn from a stale
copy is worse than looking the fact up.

---

## Agents

Agents are native to each harness, with no shared format: an agent written for
one harness is ported to the others by hand (`nixos/docs/adr/0004-agent-layer.md`).
Edit an agent in its harness adapter under `nixos/modules/users/yoann/`:

- Claude Code: `claude/agents/`, linked out of store to `~/.claude/agents/` —
  no rebuild needed.
- opencode: `opencode/agents/`, linked out of store to `~/.config/opencode/agents/`.

Agents available in both:

| Agent | Scope |
|---|---|
| **factcheck** | One precise verifiable value, against its primary source |
| **research** | Multi-source research when no single source settles the question |

**factcheck vs research:** one exact value with a primary source → factcheck.
An open question needing several sources reconciled → research.

---

**Last updated:** 2026-12-22
