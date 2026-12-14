# AGENTS.md

Instructions for any agent working under the `~/Projets` workspace root.

---

## User profile

Former helpdesk technician, 40, retraining into DevOps. Wants to build skills
across DevOps in general. Enjoys automation, learning new concepts, exploring
new tools, and homelabbing.

Long-term goal: become an engineer.

---

## Language

- **Talk to the user in French.** All exchanges, explanations and summaries.
- **Repository documentation and code comments follow each repo's own
  convention**. Most are French; the NixOS config uses English code comments.
- **Model-facing instruction files are written in English** — agent definitions
  (see *Agents*) and workspace context files like this one. They are prompts,
  not documentation: English tokenises more compactly and keeps them portable
  across assistants.

This is not a contradiction: the language a file is *written in* follows who
reads it. A human reads the docs, a model reads the agents.

---

## Git

Commit normally using repository conventions, without session links or AI attribution.
Ask before each push and each PR or MR creation. Never force-push.

## Code quality

- Prefer readability over minor DRY gains. Extract abstractions only when they
  remove substantial duplication or isolate meaningful logic.
- Fix lint violations rather than disabling rules. Reserve exclusions for generated code.
- Split files by responsibility. Avoid creating tiny files without a distinct purpose.
- Before a structural refactor, present the target file layout and obtain approval.
  Offer alternatives when a meaningful design choice exists.

## Repository layout

This directory is the local root of a multi-repo workspace. `nixos/`, `corne/`,
`jellyfin/` and `homelab/ops/` carry their own context file (`AGENTS.md`, or
`CLAUDE.md` until migrated); the other `homelab/` repos have none — their facts
live in `README.md`, `docs/` and the code (see *Where facts live*).

The `homelab/` infrastructure repos are listed in `homelab/ops/mani.yaml`, the
source of truth for their paths and remotes.

| Repo | Remote | Contents |
|---|---|---|
| `homelab/.github/` | `github.com:atilili-homelab/.github` | GitHub organisation profile README |
| `nixos/` | `forge.macopla.com:yoann/NixOS` | Laptop config: NixOS, Hyprland, home-manager; also hosts the agent layer (this file, global context, skills) and the agents |
| `notes/` | `gitlab.com:atilili/notes` | Obsidian vault (working notes) |
| `wiki/` | `gitlab.com:atilili/wiki` | BookStack documentation export |
| `quickdata/` | local | NocoDB infrastructure project |
| `corne/` | local | Corne keyboard QMK firmware + userspace |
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

**Last updated:** 2026-12-14
