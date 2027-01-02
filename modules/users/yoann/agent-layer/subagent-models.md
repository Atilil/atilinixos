# Choosing subagent models

Goal: the least quota-hungry model that succeeds the first time. A small model
retried twice costs more than a medium one that succeeds. Only models covered by
yoann's Claude and ChatGPT subscriptions are allowed: nothing billed on top.

## Grid

Read the ticket before picking its row. Classify it by its hardest part; if
several rows fit, take the highest number.

| Row | Work | Claude | OpenAI |
|---|---|---|---|
| 1 | Mechanical edit with an obvious result | Haiku `low` | Luna `low` |
| 2 | Searching code or documentation | Haiku `low` | Luna `medium` |
| 3 | Reading screenshots, visual check | Sonnet `low` | Terra `medium` |
| 4 | Well-scoped bug | Sonnet `low` | Sol `low` |
| 5 | Regular feature, tests | Sonnet `medium` | Sol `medium` |
| 6 | Interface faithful to a mockup | Opus `medium` | Astra `medium` |
| 7 | Diffuse bug, migration, concurrency, security | Opus `medium` | Astra `high` |
| 8 | Final review | Opus `high` | Astra `high` |

Work without a ticket uses the same rows:

- Merging a branch: row 1, or row 5 once it has conflicts.
- Fixing review findings: the row of the hardest finding.

| Name | `model` |
|---|---|
| Haiku | `claude-code/claude-haiku-5-5` |
| Sonnet | `claude-code/claude-sonnet-5-6` |
| Opus | `claude-code/claude-opus-5-6` |
| Luna | `openai/gpt-6-luna` |
| Terra | `openai/gpt-6.1-terra` |
| Sol | `openai/gpt-6.2-sol` |
| Astra | `openai/gpt-6.3-astra` |

## Provider

- Row 6, and row 7 in an existing repository: Claude.
- Every other row: the provider with the most quota left, from `provider_quotas`.
  Compare the most used window of each provider. On a tie, alternate.
- Unknown quota: use the other provider. If both are unknown, ask yoann.
- The model you run on yourself is not a reason to pick its provider.
- A quota notice overrides the rules above: at 80% prefer the other provider, unless
  its own quota is worse; at 95% launch nothing on it. If both are at 95%, stop
  launching and tell yoann when the first one resets.

## Launching

- Three tickets or more: read them all, call `provider_quotas`, then show one
  table (ticket, model, effort, reason) and wait for approval. Once approved,
  proceed alone and report only the changes. Only a quota notice or a failure
  changes an approved row.
- Fewer: launch directly and state the model, effort and reason in one line.

Always pass both `model` and `thinking`.

## Failure

- Vague ticket or broken environment: fix the cause and keep the model.
- Otherwise start a fresh subagent one step up, without a second try at the same
  level. The provider rules pick between the two models of a step:

  | Failed on | Next |
  |---|---|
  | Haiku, Luna or Terra | Sonnet `medium` or Sol `medium` |
  | Sonnet or Sol | Opus `medium` or Astra `high` |
  | Opus | Astra `high` |
  | Astra | Opus `medium` |

- After two failures on a ticket, stop and ask yoann.

## Tracking

When closing a ticket, add one line to its closing comment:
`Modèle : <model>, effort <effort>, durée <duration>, reprises : <count>`.
After about twenty tickets, propose a revision of the grid from these lines.

## Evidence

As of 2 January 2027. Revise when a model changes.

- FrontierCode-AA 2.0 (Artificial Analysis, tasks in real repositories): Haiku
  and Luna score far below Sonnet and Opus at every effort, and Opus leads Astra.
- Artificial Analysis Intelligence Index: Haiku at `high` costs more per task
  than Sonnet at `low` and scores lower. Move up a model rather than raising the
  effort of a small one.
- SWE-bench Multimodal (Vals AI, visual bugs in JavaScript repositories): Opus
  resolves 62%, Astra 43%. It is the closest benchmark found for row 6.
- OpenAI's model selection guide recommends Sol 6.2 for bugs and features in an
  existing codebase, Luna for small bounded edits, Terra for visual work.
- Rows 2 and 8 are judgement: no benchmark found covers them, nor Django, NixOS
  or Ansible. Published costs are API prices, not subscription quota.
