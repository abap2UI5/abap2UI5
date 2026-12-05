---
target: abaplint
title: 'CLI: verify that every enabled rule can fire under the configuration (run its badExample)'
summary: 'every rule carries a badExample; running it through the rule as configured would name each enabled rule that cannot report anything - the "control probe" this ecosystem writes by hand next to almost every rule, and the check that would have found sequential_blank switched on and dead in 14 configurations'
priority: medium
state: open
first_seen: 2026-12-05
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - 'measured 2026-12-05 on @abaplint/cli 2.120.125: "sequential_blank": { "severity": "Warning" } (no `lines`) reports nothing on a method with five blank lines, `true` reports it - the rule compares `blanks === this.conf.lines`, undefined. Configured that way in abap2UI5''s abaplint.jsonc and in 13 abap2UI5-addons configurations'
  - 'measured 2026-12-05: app-pdf-forms configures empty_structure, check_subrc and dangerous_statement as { "exclude": [] } - on, and every boolean option off, so all three check nothing; the configuration lists them as enabled'
  - 'abap2UI5''s abaplint.jsonc documents a hand-made "control probe fired" next to 47 rules - a file with the bad shape, injected to prove the rule is alive under this configuration before it is trusted to report 0 findings'
  - 'abaplint main d238363 (2026-12-04): packages/core/src/config.ts getEnabledRules hands an object to rule.setConfig as it is; no command checks that a rule is able to report'
---

# CLI: verify that every enabled rule can fire under the configuration

## Motivation

"0 findings" means two different things: the code is clean, or the rule
cannot report anything under this configuration. abaplint cannot tell the two
apart for its users today, and the second one is easy to configure by accident:

```jsonc
"sequential_blank": { "severity": "Warning" },     // on - and never reports
"check_subrc":      { "exclude": [] },             // on - every option off
"empty_structure":  { "exclude": [] }              // on - every option off
```

The abap2UI5 repositories found out by injecting a file with the bad shape
before trusting a rule ("control probe"), by hand, rule by rule. That is
exactly what abaplint can do itself, because every rule already ships the
input: `getMetadata().badExample`.

## Proposal

`abaplint --verify-config [file]` (or an option of the existing run):

1. For every enabled rule that has a `badExample`, parse the example into a
   scratch registry with the configuration's `syntax` and the rule instance
   as configured (`setConfig` exactly as `getEnabledRules` does).
2. Report every rule that returns no issue:

```
sequential_blank        configured, cannot fire: badExample reports nothing with { severity: "Warning" }
empty_structure         configured, cannot fire: badExample reports nothing with { exclude: [] }
parser_702_chaining     configured, cannot fire at v750
```

3. Exit 1 when one is found, so a CI step can run it next to the lint.

## Not reported

- A rule without a `badExample`, or one whose example needs a dependency or
  another object (listed once as "not verifiable", not as a failure).
- A rule whose example fires under the defaults but not under an option the
  configuration chose deliberately to switch something off, when at least one
  other part of the example still fires - the question is "can it fire at
  all", not "does it fire everywhere".

## Where

`packages/cli` (a new flag), reusing `Config.getEnabledRules` and the rule
metadata; the docs site already renders every `badExample`, so the input is
maintained anyway. **Effort:** S-M.

Related: `abaplint-rule-config-partial-options` (the cause of most dead rules;
this is the check that finds them whatever the cause).
