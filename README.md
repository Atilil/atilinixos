# NixOS fleet configuration

Declarative configuration for a small fleet of personal machines and the people who use them, built with [den](https://github.com/denful/den) on top of the dendritic pattern (flake-parts + import-tree). Home-manager is integrated into NixOS.

This is a personal setup published as a showcase, not a reusable framework.

## Fleet

Hosts and their users are declared in `modules/nix/den/den.nix`; each host's own settings live in `modules/hosts/<host>/`.

| Host | Users | Desktop |
|---|---|---|
| `laptop` | yoann, audrey | Hyprland / Umbriel (yoann), Plasma (audrey) |
| `bigtop` | yoann | Hyprland / Umbriel |
| `ideapad` | maria | Plasma |

Each user's choices (aspects included, account settings) live in `modules/users/<user>/`.

## Layout

Every `.nix` file under `modules/` is loaded by import-tree and is either a den aspect or flake plumbing. Aspects are grouped by domain:

- `aspects/system/`: useful without a graphical session
- `aspects/wm/`: what the graphical session needs (greeter, keyboard, theme, file manager)
- `aspects/apps/`: programs launched by the user
- `aspects/shell/`, `aspects/dev/`, `aspects/ai/`: bundles, one contribution per tool
- `hosts/` and `users/`: what is particular to one host or one person
- `nix/`: flake and den plumbing, secrets wiring

An aspect holds every class of one feature (`os` for the system, `homeManager` for a person's home) and takes effect only when a host or a user includes it. Hardware facts (screens, outputs) are declared per host as `machine.*` options, so features adapt without knowing which host they run on. Secrets are managed with SOPS and never stored in clear.

## Further reading

- [`GLOSSARY.md`](GLOSSARY.md): vocabulary (aspect, feature, bundle, group, class, host, machine facts...)
- [`docs/adr/`](docs/adr/): design decisions
