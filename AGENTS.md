# AGENTS.md — nixos

NixOS configuration for `laptop`, `bigtop` (desktop) and `ideapad` (maria's laptop).
Yoann uses Umbriel; audrey and maria use Plasma. Home Manager is
integrated into NixOS. The framework is **denful/den** (Dendritic pattern:
flake-parts + import-tree).

## Commands

Ask for confirmation before each `nix build`, `nix eval`, `nix flake check`,
`nh os switch` or `nh os boot`, even with `--dry`. Run one operation at a time
in the foreground. Prefer CI or the builder for expensive checks.

For critical changes (secrets, systemd, users, kernel, bootloader), suggest
that yoann run a dry run before activation.

```bash
nh os switch            # Cold rebuild: ~10 min. Use --dry to validate without activation, --update to bump inputs.
nh os boot              # Apply D-Bus and systemd changes at the next boot.
nix run $NH_OS_FLAKE#write-flake             # Regenerate flake.nix after adding or removing inputs.
alejandra --exclude $NH_OS_FLAKE/flake.nix $NH_OS_FLAKE   # In the devshell, --exclude silently ignores relative paths.
```

## Branches

`main` is protected on Forgejo: a direct push is refused. Work on a branch in
its own worktree under `.claude/worktrees/<name>` (git-ignored), keep the main
checkout on `main`, and land changes through a PR merged by fast-forward.

## Structure

import-tree loads `modules/`. Paths below are relative to that directory.

- `nix/den/den.nix`: stateVersion, hosts (fleet) and universal includes.
  `nix/den/machine.nix`: machine facts (`machine.screen`, `machine.outputs`),
  read through `osConfig`. `nix/den/user-info.nix`: the `user-info` schema for user identity.
- `hosts/<host>/`: one host aspect. `<host>.nix` and one file per topic
  (`file-system.nix`, `greeter.nix`, etc.) contribute to it.
- `aspects/<category>/`: one aspect per file, named after the file (except bundles, see below).
  `wm/umbriel/` includes desktop-theme, luciole and noctalia.
- `users/<user>/<user>.nix`: includes, account and user-info, with sibling files
  for individual topics. Keep only user-specific choices here. Shared aspects
  belong in `aspects/` or `nix/den/`.
- `users/yoann/agent-layer/`: the shared agent layer (ADR 0004). Harnesses read
  it as-is. **No `.nix` files.** `AGENTS.md` provides global instructions
  (language, style, safeguards), `workspace/AGENTS.md` covers `~/Projets`
  (profile, repositories, agents), `subagent-models.md` is the grid pi uses to
  pick subagent models, and `skills/` holds personal skills.
  Use neutral wording ("the agent") and label harness-specific instructions
  ("Claude Code: ..."). Edits take effect without a rebuild.
- `users/yoann/agent-files.nix` links `~/Projets/AGENTS.md` and personal skills
  out of store, independently of the adapters. OpenCode and Claude Code share
  `~/.claude/skills`. Keep it a real directory for the Home Manager plugin.
  Adding a skill requires a rebuild because Home Manager links each one separately.
- `aspects/ai/<harness>.nix` installs each harness for any user of the `ai` bundle
  (package, MCP integration). `users/yoann/` holds one adapter per harness with
  yoann's choices only: out-of-store links to the agent layer and native configuration.
  - OpenCode: `opencode/` links the global context to `~/.config/opencode/AGENTS.md`.
  - Pi: `pi/` links the global context, skills, `extensions/` and `web-search.json`
    under `~/.pi/agent/`. Pi installs third-party packages itself from the pinned
    `npm:` (version) and `git:` (commit) entries in `settings.packages`, merged
    through `mutableSettings` and tracked by Renovate.
  - Claude Code: `claude/` uses Nix only for the package (tokens), LSP, statusline
    and `files.nix`. The latter links the layer out of store (`~/.claude/CLAUDE.md`,
    `~/Projets/CLAUDE.md`). It also links
    `settings.json`, `agents/` and `hooks/` for live editing. Claude Code installs
    third-party plugins via `enabledPlugins`.

## den conventions

Terminology: `GLOSSARY.md` (aspect, feature, bundle, group, host, machine facts).
Decisions: `docs/adr/`.

- `den.aspects.<name>` is a functional unit activated through a user or host's `includes`.
- `den.aspects.<user>.homeManager` configures Home Manager for that user.
  `.provides.to-hosts.os` injects system configuration into their hosts.
- `den.default.homeManager.*` applies to all users.
  `den.hosts.x86_64-linux.<host>.users` produces the `nixosConfigurations`.
- Classes: `os` and `homeManager`. Write `os`, never `nixos`.
- Use kebab-case aspect names matching the filename. Exceptions: the **bundles**
  `shell`, `dev` and `ai` have one file per tool and are included as a whole.
  Files in multi-file aspects (`umbriel/`, `nvf/`, `noctalia/`, `kitty/`)
  contribute to the same aspect, not sub-aspects.
- **Where to include**: include an aspect in one place. Include `os`-only
  aspects on the host. Include aspects with `homeManager` on the user;
  `user-aspects` propagates their `os` configuration to the host. Host inclusion
  silently drops `homeManager` (ADR 0003). The `no-hm-in-host` check in
  `nix flake check` flags this.
- **Host-specific values** (ADR 0001): hosts declare hardware facts through
  `machine.*` and features read them. Keep all other host-specific settings in
  `hosts/<host>/`. Feature files never define `den.aspects.<host>`.
- **Categories** follow domains, not classes. `system/` works without a graphical
  session. `wm/` provides session requirements (greeter, keyboard, theme, file
  manager). `apps/` contains user-launched programs. `shell/`, `dev/` and `ai/`
  are bundles.
- `nix/` contains flake and den plumbing, including framework integrations
  (`sops`, `home-manager`) and option schemas (`machine.nix`).
- Declare `flake-file.inputs.<x>` in the aspect that consumes `<x>`, not centrally.
- import-tree ignores `_underscore.nix` files. Reserve them for non-aspect Nix
  files such as the generated `_hardware.nix`, which must not be edited.
  Never use the prefix to disable an aspect. Remove it instead; Git keeps its history.
- To add an aspect, create `modules/aspects/<category>/<name>.nix` with
  `den.aspects.<name> = { homeManager = …; os = …; }`, run `git add`, then include it.

## Gotchas

- **import-tree only sees Git-tracked files**. Run `git add` before rebuilding
  or the module will be silently omitted.
- **flake.nix is generated** by flake-file. Do not edit it.
- Keep external references to dynamic or manually maintained configurations
  rather than embedding their contents in Nix.
- **stateVersion is pinned to `"25.11"`** in `den.nix`. Never change it.
- **Home Manager** follows the nixpkgs branch (`release-26.11`,
  `nix/home-manager/flake-parts.nix`). There is no standalone Home Manager deployment.
- **mutableUsers = false**: passwords are managed only through sops. `passwd` has no lasting effect.
- **SOPS**: system secrets (`neededForUsers`, including `yoann_password`) belong
  in `nix/sops/`; personal API tokens belong in `users/<user>/sops/`.
  Third-party CLI wrappers use `symlinkJoin` and `wrapProgram --run` to load
  credentials at runtime (see `aspects/dev/rbw.nix` and `users/yoann/claude/package.nix`).
- **Keyboard**: the host's `services.xserver.xkb` sets the greeter layout and
  session defaults, primary user first (laptop `us,fr`, bigtop `us`, ideapad `fr`).
  Users can override them: yoann in Umbriel (`users/yoann/keyboard.nix`),
  audrey in Plasma (`audrey.nix`).
- **Displays**: Umbriel reads `machine.outputs` (inspect with `umbriel outputs`).
- **Umbriel tracks the `cachix` branch** rather than a release. Lock updates can
  change the interface. For example, a bare number denotes a *named* workspace;
  use `--index N` for positions.
- **DisplayLink D6000** requires the `evdi` module, package and
  `systemd.services.dlm.wantedBy`. Keep the CPU profile on `balanced`.
  A `fetchurl` overlay downloads the ZIP using the nixpkgs hash. Update the URL
  when upgrading.
- **CI**: `build.yml` and `deploy.yml` skip evaluation for PRs and pushes to main
  that touch none of `modules/`, `flake.nix`, `flake.lock` or `.forgejo/`.
  If a module reads a file outside `modules/`, add it to `nix_paths` in
  `.forgejo/scripts/nix-changed.sh`. Deploy reuses the PR evaluation cache;
  merge by fast-forward.
- **SSH**: disabled on laptop, enabled on ideapad (`remote-access`).
- **Greeter**: the `greeter` aspect sets defaults (Umbriel session, user yoann,
  KWallet) with `mkDefault`. Hosts only declare overrides. Extra patches in
  `greeter.extraPatches` (ideapad) apply after `layout-user-session`.
  A host that selects a cursor installs its package in `systemPackages`.
- **Plasma sessions**: an overlay in `wm/plasma.nix` strips the X11 session
  from `plasma-workspace.sessions`. Never `mkForce`
  `services.displayManager.sessionPackages`: it drops the other aspects' sessions.
- **Kitty sessions**: `kitty/sessions/*.kitty-session` are only starting points.
  `kitty/scripts/autosave.py` saves the open state to `~/.local/state/kitty/sessions/`,
  which F8 opens first; Ctrl+R in F8 opens the starting point again. So does
  closing the last window of a session by hand, which deletes its save, unlike
  `close_session` (F12, `d` in F7). A bare `pi` or
  `claude` runs in shpool through `agent-session` and survives Kitty. Only the close
  shortcuts of `kitty/scripts/close_pane.py` stop an agent: when in doubt, keep it running.
  Shift+F12 is the explicit one: it closes the session, deletes its save and stops
  all its agents.
- **Claude Code**: leave `programs.claude-code.settings` and `context` unset
  because Home Manager would make them read-only. Settings invoke commands
  from PATH (`claude-hud`) or `~/.claude/hooks/<script>`, never `/nix/store`.

## Sources

Home Manager options: `home-manager-options.extranix.com` or the `mcp-nixos`
server (`source: "home-manager"`). They are not listed on search.nixos.org.
For den sources, run `nix flake prefetch github:denful/den/<rev from flake.lock>`
and read the returned store path.

## Agent skills

### Issue tracker

Use the `forgejo` MCP server for `yoann/NixOS` on forge.macopla.com.
See `docs/agents/issue-tracker.md`.

### Triage labels

The five canonical labels are `needs-triage`, `needs-info`, `ready-for-agent`,
`ready-for-human` and `wontfix`. See `docs/agents/triage-labels.md`.

### Domain docs

Single context: `GLOSSARY.md` and `docs/adr/` at the repository root.
See `docs/agents/domain.md`.
