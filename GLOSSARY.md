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

**User**:
A person with an account on one or more hosts; their aspect carries their own choices and preferences.
_Avoid_: account, home

## Desktop

**Output**:
A screen the compositor drives as part of the desktop, identified by its make, model and serial rather than by the port it is plugged into.
_Avoid_: display, monitor, screen

**Primary output**:
The output a host's desk is organised around: named workspaces live there whenever it is present, and fall back to another output otherwise.
_Avoid_: main screen, main monitor

**On-demand output**:
An output the user switches on and off by hand, the only one the compositor's toggle shortcut acts on.
_Avoid_: secondary screen, optional monitor

**Named workspace**:
A workspace that always exists under a fixed name and is dedicated to one use, with a home output it returns to when that output is present.
_Avoid_: special workspace, fixed workspace

## Delivery

**Toplevel**:
The complete built system of one host: the unit the CI builds, compares and hands to the host.
_Avoid_: system build, closure

**Nix-free change**:
A change that touches no file the flake reads, so no host can be affected.
_Avoid_: docs-only change, trivial change

**Toplevel-neutral change**:
A change the flake reads that leaves every host's toplevel identical.
_Avoid_: no-op change, useless build

## AI tooling

**Harness**:
A program that drives an LLM as an agent: it runs the loop, the tools and the session for one or more models.
_Avoid_: client, CLI, agent

**Agent layer**:
The single, hot-editable source of what every harness reads as is (global context, shared skills, tool servers, guard logic), written in open formats. Resources that serve a single repo live in that repo instead. Agents and hooks stay outside it: each harness keeps its own, ported by hand from one harness to another.
_Avoid_: AI config, Claude config

**Adapter**:
What plugs one harness into the agent layer without copying it.
_Avoid_: shim, wrapper, bridge

**Context**:
The standing instructions a harness loads into every session, layered by scope: *global* (any directory, kept to language, style and guardrails), *workspace* (`~/Projets`: profile, repo layout), *repo*.
_Avoid_: memory, prompt, CLAUDE.md

**Guard**:
A safety rule that applies to every repo, every harness and every session, sub-sessions and subagents included, written once and enforced by each harness through its own hook mechanism.
_Avoid_: hook, policy, filter

**Memory**:
What a harness learns and writes on its own from one session to the next, as opposed to context, which a human writes. Each harness keeps its own; it is not part of the agent layer.
_Avoid_: context, knowledge base
