# Host-specific values live in the host, not in the feature

Dendritic style lets a feature file inject settings into each host it applies to (`den.aspects.laptop.includes` from `greeter.nix`). We do not: a feature only carries generic behaviour, hardware facts go through `machine.*` options that the host declares and the feature reads, and any other host-specific setting of a feature lives in `hosts/<host>/`. The deciding asymmetry is how dead code surfaces. When a host is removed, settings injected from feature files keep defining an orphan host aspect and nothing fails. When a feature is removed, a host that still sets its options fails evaluation and points at the file to clean up.

## Consequences

A feature file never defines `den.aspects.<host>`. Reading `hosts/<host>/` gives the full picture of what is particular to that host.
