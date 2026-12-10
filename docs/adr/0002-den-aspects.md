# Configuration is organised as den aspects on top of the dendritic pattern

The repo first used the plain dendritic pattern: flake-parts, import-tree, and `flake.modules.nixos.*` / `flake.modules.homeManager.*` declared per file. It then moved to den. A den aspect holds every class of one feature in one place: system, home-manager, and later other platforms such as Darwin. The same aspect can be included by a host or by a user, without splitting the feature across per-class module trees. Composition (includes, excludes, groups, user-to-host provides) is handled by den, so hosts and users only list the aspects they need.

## Consequences

Every `.nix` file under `modules/` is a den aspect or flake/den plumbing. The `flake.modules.*` pattern is no longer used. The config is tied to den's API and its batteries, and a den upgrade can change how aspects compose.
