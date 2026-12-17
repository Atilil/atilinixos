# Agent configuration is an agent layer in open formats, wired into each harness by an adapter

Several harnesses run side by side (Claude Code, opencode, a test harness) and must share the same context, skills and MCP servers without copies that drift apart. Five decisions shape this configuration; each is costly to undo, because it fixes the file names of every repo, the shape of every adapter or where every resource lives.

## `AGENTS.md` is the source of context

Every context (global, workspace, repo) is written in an `AGENTS.md` with neutral wording: "the agent", and any harness-specific mention is labelled. In each repo, a versioned `CLAUDE.md → AGENTS.md` link makes Claude Code read it, since Claude Code ignores `AGENTS.md` as soon as a `CLAUDE.md` exists higher up. A future harness reads `AGENTS.md` for sure, whereas falling back to `CLAUDE.md` is only guaranteed for opencode and pi. Rejected: keeping `CLAUDE.md` as the source, which ties the context to each harness's fallback; the builtin plugin `cc-plugin-agents-md` (`instructionFiles`), poorly documented; `@` imports, read by Claude Code only. See [#202](https://forge.macopla.com/yoann/NixOS/issues/202).

## The agent layer is separate from the adapters

`modules/users/yoann/agent-layer/` holds only files read as-is, no `.nix`: global context, workspace context, skills. It is linked out of store, so it can be edited without a rebuild. Next to it, one adapter directory per harness (`claude/`, `opencode/`, `pi/`) carries the package, the configuration, the links to the layer and whatever stays native; it never copies the layer. The layer stays in the `nixos` repo so it deploys to any Nix machine. Removing a harness means deleting its adapter, without touching the layer. Rejected: a dedicated repo for the layer, and layer files mixed into one harness's modules, which would tie it to Claude Code's paths. See [#200](https://forge.macopla.com/yoann/NixOS/issues/200).

## No pivot format: agents, hooks and memory stay native

Each harness keeps its native agents and hooks in its adapter (Claude Code: `agents/`, hooks as scripts; opencode: `agents/`, TS plugins). An agent or hook is written and tested on one harness, then an agent ports it by hand to the others. They are very few, and their formats differ too much (model, `tools` versus `permissions`, shell scripts versus TS plugins): a pivot format or a scripted translation would be over-engineering, and would produce files less readable than the native ones. Memory also stays specific to each harness; durable preferences that must follow every harness are promoted to the context. Rejected: a home-made format translated by script, an opencode plugin calling Claude Code's hooks with Claude-formatted JSON, and a shared `memory` MCP server, which would duplicate Claude Code's auto memory. See [#203](https://forge.macopla.com/yoann/NixOS/issues/203), [#204](https://forge.macopla.com/yoann/NixOS/issues/204) and [#205](https://forge.macopla.com/yoann/NixOS/issues/205).

## Resources live in their repo; guards are always global

A resource that serves one repo (context, skills, MCP servers, agents, permission settings) lives in that repo. Promoting it to the global layer is decided case by case, when its reuse across repos justifies it: no fixed threshold, since two repos out of a dozen may not be enough. The workspace context holds only facts about the workspace (profile, repo map, Git rules), never resources. Repo skills live in `.agents/skills/`, read by pi, with a versioned `.claude/skills → .agents/skills` link for Claude Code, which reads only `.claude/skills/`. Rejected: a global layer holding every reusable resource by default, which drifts away from the repos that use it. See [#283](https://forge.macopla.com/yoann/NixOS/issues/283).

## Guards are one rule, shared in the layer and enforced in every session

Guards are the exception to the previous section: the safety rules (secrets, heavy Nix operations, publications) apply everywhere, so their logic lives once in the agent layer (`nix_guard.py`, `secret_guard.py`, …), and each adapter keeps only a thin native hook or extension that calls it. A guard applies to every session, sub-sessions and subagents included: a harness extension that starts sessions without loading the guards is refused, as pi-btw was ([#282](https://forge.macopla.com/yoann/NixOS/pulls/282)). Rejected: one guard implementation per harness, whose rules drift apart. See [#283](https://forge.macopla.com/yoann/NixOS/issues/283).

## Consequences

A new harness gets context, skills and MCP through an adapter made of links and configuration, without touching the layer. Every workspace repo carries an `AGENTS.md` and a versioned `CLAUDE.md` link. An agent or hook added on one harness does not exist on the others until it has been ported; a guard exists on every harness as soon as its adapters call it. A repo that needs a skill carries it in `.agents/skills/`.
