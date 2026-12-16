---
target: abaplint
title: 'CLI: a baseline file - fail only on findings that are not in it'
summary: 'a rule with existing findings can only be switched on after every finding is fixed; a baseline (findings recorded once, matched by rule, file and statement text) lets a repository switch it on today and stop new ones - ui-toolkit would take clear_after_declaration (130) and unit_test_assertions (121) that way'
priority: medium
state: open
first_seen: 2026-12-05
checked_upstream: 2026-12-14
upstream: abaplint/abaplint
evidence:
  - 'measured 2026-12-05 on 2.120.125 with the correctness rules of abap2UI5''s abaplint.jsonc added: abap2UI5-addons/ui-toolkit 301 findings (clear_after_declaration 130, unit_test_assertions 121, unhandled_classic_exception 23, sequential_read_sorted 11, ...), abap-cloud-gui 93 unhandled_classic_exception - too many for the pull request that switches the rule on, so the rule stays off and new findings keep coming'
  - 'abaplint main d238363: packages/cli has no baseline or "known issues" input; the alternative today is an exclude per file, which also hides every new finding in that file'
  - 'possibly related upstream: abaplint/abaplint#2576 (open, "RFE: allow-list report files")'
---

# CLI: a baseline file

## Motivation

Switching on a rule in a repository with history means fixing every existing
finding in the same change, or not switching it on. The second is what
happens, and the rule then does not stop the next finding either. An `exclude`
per file is the workaround, and it hides new findings in that file as well.

## Proposal

```
abaplint --baseline-write .abaplint-baseline.json   # record today's findings
abaplint --baseline .abaplint-baseline.json         # report only the others
```

- An entry is rule key + file + a fingerprint of the statement (its normalized
  text, not the line number), so moving code does not resurrect a finding.
- A finding in the baseline is not reported; a baseline entry that no longer
  matches is reported as "fixed, remove from baseline" (info), so the file only
  shrinks.
- `--baseline` in the configuration (`global.baseline`) for CI.

## Not reported

Everything in the baseline, by definition; nothing else changes.

## Where

`packages/cli` (filtering after the run). **Effort:** M (the fingerprint).
