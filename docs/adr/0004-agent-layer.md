# Agent configuration is an agent layer in open formats, wired into each harness by an adapter

Several harnesses run side by side (Claude Code, opencode, a test harness) and must share the same context, skills and MCP servers without copies that drift apart. Three decisions shape this configuration; each is costly to undo, because it fixes the file names of every repo or the shape of every adapter.

## `AGENTS.md` is the source of context

Every context (global, workspace, repo) is written in an `AGENTS.md` with neutral wording: "the agent", and any harness-specific mention is labelled. In each repo, a versioned `CLAUDE.md → AGENTS.md` link makes Claude Code read it, since Claude Code ignores `AGENTS.md` as soon as a `CLAUDE.md` exists higher up. A future harness reads `AGENTS.md` for sure, whereas falling back to `CLAUDE.md` is only guaranteed for opencode and pi. Rejected: keeping `CLAUDE.md` as the source, which ties the context to each harness's fallback; the builtin plugin `cc-plugin-agents-md` (`instructionFiles`), poorly documented; `@` imports, read by Claude Code only. See [#202](https://forge.macopla.com/yoann/NixOS/issues/202).

## The agent layer is separate from the adapters

`modules/users/yoann/agent-layer/` holds only files read as-is, no `.nix`: global context, workspace context, skills. It is linked out of store, so it can be edited without a rebuild. Next to it, one adapter directory per harness (`claude/`, `opencode/`, `pi/`) carries the package, the configuration, the links to the layer and whatever stays native; it never copies the layer. The layer stays in the `nixos` repo so it deploys to any Nix machine. Removing a harness means deleting its adapter, without touching the layer. Rejected: a dedicated repo for the layer, and layer files mixed into one harness's modules, which would tie it to Claude Code's paths. See [#200](https://forge.macopla.com/yoann/NixOS/issues/200).

## No pivot format: agents, hooks and memory stay native

Each harness keeps its native agents and hooks in its adapter (Claude Code: `agents/`, hooks as scripts; opencode: `agents/`, TS plugins). An agent or hook is written and tested on one harness, then an agent ports it by hand to the others. They are very few, and their formats differ too much (model, `tools` versus `permissions`, shell scripts versus TS plugins): a pivot format or a scripted translation would be over-engineering, and would produce files less readable than the native ones. Memory also stays specific to each harness; durable preferences that must follow every harness are promoted to the context. Rejected: a home-made format translated by script, an opencode plugin calling Claude Code's hooks with Claude-formatted JSON, and a shared `memory` MCP server, which would duplicate Claude Code's auto memory. See [#203](https://forge.macopla.com/yoann/NixOS/issues/203), [#204](https://forge.macopla.com/yoann/NixOS/issues/204) and [#205](https://forge.macopla.com/yoann/NixOS/issues/205).

## Consequences

A new harness gets context, skills and MCP through an adapter made of links and configuration, without touching the layer. Every workspace repo carries an `AGENTS.md` and a versioned `CLAUDE.md` link. An agent or hook added on one harness does not exist on the others until it has been ported.
