---
target: abaplint
title: 'Configuration: "extends" - take the rules from a shared file or URL and override locally'
summary: 'the abap2UI5 ecosystem keeps one app rule set in abap2UI5 (.github/abaplint/app-rules.json) and copies it verbatim into four repositories, held together by two gate scripts; 25 addon repositories have no shared set at all and range from 13 to 244 rules - an extends would make the shared set the configuration instead of a copy of it'
priority: medium
state: open
first_seen: 2026-12-05
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 .github/abaplint/app-rules.json (2026-12-05): "samples, samples-controls and samples-stack carry it as the rule block of their abaplint.jsonc, held to it by .github/scripts/shared-file-gate.mjs here and scripts/check-app-rules.mjs there; abap2UI5/protocol carries it the same way" - five files, two gates, one rule set'
  - 'measured 2026-12-05: the abaplint.jsonc of 25 abap2UI5-addons repositories configure 13 (ui-toolkit), 16 (abap2UI5-ext), 18 (app-basis-tools), ~80 (app-pdf-forms, app-template) up to 244 rules; the correctness rules abap2UI5 added in the last weeks (stale_subrc, sort_required, loop_target_misuse, is_assigned_in_loop, ...) reached none of the small ones - adding them found 10 is_assigned_in_loop sites in one of them'
  - 'abaplint main d238363: packages/core/src/config.ts reads one JSON5 file; no include, extends or ruleset key'
  - 'related upstream: abaplint/abaplint#3923 (open, rulesets: "take the default config, override with the rules below")'
---

# Configuration: `extends`

## Motivation

An organisation with more than one repository wants one rule set and a few
local deviations. abaplint's configuration is one self-contained file, so the
rule set is copied, and copies drift: a rule switched on in the source reaches
the copies only if somebody carries it over, and a gate has to check that they
are still equal.

## Proposal

```jsonc
{
  "extends": [
    "https://raw.githubusercontent.com/abap2UI5/abap2UI5/1.152.0/.github/abaplint/app-rules.json",
    "./abaplint.base.jsonc"
  ],
  "global": { "files": "/src/**/*.*" },
  "rules": {
    "object_naming": { "clas": "^ZCL_MYAPP_" },      // local deviation
    "7bit_ascii": false                              // local opt-out
  }
}
```

- `extends` is a list of paths (relative to the configuration) or URLs, applied
  in order; the file itself is applied last.
- Merge per rule key: a local `false`/`true`/object replaces the inherited
  entry as a whole (no deep merge - otherwise the partial-option question of
  `abaplint-rule-config-partial-options` comes back through the side door).
- `global`, `syntax` and `dependencies` merge per key the same way.
- A URL should be pinned by the caller (a tag or commit in the URL), so the
  lint stays reproducible; abaplint fetches it once per run.
- `abaplint --print-config` writes the effective configuration, so a reader can
  see what is active.

## Not covered

Rule-set versioning beyond "the URL names a tag" - that is the caller's job.

## Where

`packages/core/src/config.ts` (resolution before `getEnabledRules`) and
`packages/cli` (fetching, `--print-config`). **Effort:** M.
