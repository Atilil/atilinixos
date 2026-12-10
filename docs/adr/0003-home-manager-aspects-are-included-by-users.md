# Aspects carrying home-manager are included by users, not hosts

den drops the `homeManager` part of an aspect included by a host, without error. Its `host-aspects` battery would project it onto the host's users, but it is opt-in per user and we leave it out: on a shared machine, one user's home-manager must not be pushed to the others, and an aspect is included in one place only. An aspect with only `os` is included by the host; one that carries `homeManager` is included by the user, and its `os` part reaches the user's hosts through `batteries.user-aspects`.

## Consequences

The flake check `no-hm-in-host` walks each host's includes transitively and fails, naming the aspect, when one carries `homeManager`. It does not see inside parametric includes, which are opaque without a context.
