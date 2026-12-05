---
target: abaplint
title: 'CLI: an opt-in threshold that makes warnings fail the run (--fail-on warning)'
summary: 'since #3996 a run with warnings only exits 0, which is right as a default - but a CI configuration then has no way to say "warnings are findings too"; 22 configurations of the abap2UI5 ecosystem set rules to Warning that nobody ever sees fail'
priority: low
state: open
first_seen: 2026-12-05
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - 'abaplint main d238363, packages/cli/src/cli.ts: exit 1 when an issue has Severity.Error, otherwise exit 0 ("only Warnings/ Infos") - the behaviour asked for in abaplint/abaplint#3996 and #3190 (both closed)'
  - 'read 2026-12-05: abap2UI5''s abaplint.jsonc sets prefix_is_current_class and sequential_blank to "Warning", and so do 21 abap2UI5-addons configurations; their CI runs `npx abaplint` and checks the exit code only, so a warning never fails a pull request and nobody reads the log of a green job'
---

# CLI: an opt-in threshold that makes warnings fail the run

## Motivation

abaplint/abaplint#3996 made the exit code follow the severity: warnings and
infos only, exit 0. That is the right default for an editor-like use. In CI,
though, a configuration that sets a rule to `Warning` usually means "report it,
it is less important" - not "never stop a merge for it". With the exit code
as the only signal a pipeline reads, the warning is invisible: the job is
green and nobody opens the log of a green job.

## Proposal

```
abaplint --fail-on warning      # exit 1 on Error or Warning
abaplint --fail-on info         # exit 1 on any issue
```

or the same in the configuration, so it travels with the rules:

```jsonc
"global": { "failOnSeverity": "Warning" }
```

Default unchanged (`Error`), so #3996 keeps its behaviour.

## Where

`packages/cli/src/cli.ts` (the exit decision) and `packages/cli/src/index.ts`
(argument parsing). **Effort:** S.
