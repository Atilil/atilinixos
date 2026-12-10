# NixOS fleet configuration

Declarative configuration for a small fleet of personal machines and the people who use them, built from composable aspects.

## Building blocks

**Aspect**:
A named unit of configuration that takes effect only when something includes it.
_Avoid_: module, profile, role

**Feature**:
An aspect that brings one capability to a machine or a person, such as a login screen, audio or an editor.
_Avoid_: service, component

**Bundle**:
A category-wide aspect made of one contribution per tool, always taken whole.
_Avoid_: pack, suite

**Group**:
An aspect that only includes other aspects and configures nothing itself.
_Avoid_: meta-aspect, collection

**Class**:
What a piece of an aspect's configuration targets: the system (`os`) or a person's home (`homeManager`).
_Avoid_: layer, scope

## Fleet

**Fleet**:
The set of all hosts this configuration builds.

**Host**:
One physical machine of the fleet; its aspect carries every host-specific setting.
_Avoid_: machine, computer, node

**Machine facts**:
Hardware facts a host declares (screens, outputs) so that features can adapt without knowing which host they run on.
_Avoid_: hardware config

**Specialisation**:
An alternative boot entry of a host that runs a different system on the same hardware.
_Avoid_: mode, profile

**User**:
A person with an account on one or more hosts; their aspect carries their own choices and preferences.
_Avoid_: account, home
