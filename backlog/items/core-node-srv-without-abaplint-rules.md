---
target: abap2ui5
title: 'node/srv: the ABAP classes of the test server are in no abaplint config with rules'
summary: 'the 28 ABAP files under node/srv - the test-server apps the Playwright suite drives - are transpiled, so they parse and type-check, but no abaplint config with a rule set names them; under the root abaplint.jsonc they produce 73 findings (2026-12-14)'
priority: low
state: open
first_seen: 2026-12-01
evidence:
  - 'read 2026-12-01: abaplint.jsonc lists /src/00, /src/01, /src/02 and /src/*.*; the configs under .github/abaplint/ list src/ only - node/srv appears in none of them, only in node/setup/transpile.mjs (the transpile) and in abap2ui5lint.jsonc (`paths: ["src", "node/srv"]`)'
  - 'measured 2026-12-01 on @abaplint/cli 2.120.125: the root abaplint.jsonc with "/node/srv/**/*.*" added to `files` reports 72 issues over 222 files, all under node/srv, where the same config reports 0 over the 162 files it has today - object_naming for every class (ZCL_TST_* is not Z2UI5_CL_*), forbidden_statement (APPEND), no_yoda_conditions, use_new, avoid_use (DEFAULT KEY), short_case, cyclic_oo (zcl_tst_stack_a and _b call each other on purpose)'
  - 'measured 2026-12-14 on @abaplint/cli 2.120.144: the root abaplint.jsonc with "/node/srv/**/*.*" added reports 73 issues over 217 files, all under node/srv - object_naming 26, forbidden_statement 10, use_new 8, prefer_insert_into_table 8, parser_error 4, allowed_object_types 4, cyclic_oo 2, check_syntax 2 and one each of eight more rules; node/srv holds 28 .abap files'
  - 'the abap2UI5 linter is the only style gate these classes have, and it reads app classes: its rules about ABAP as a language (trailing-whitespace, boolc-instead-of-xsdbool, empty-catch-block ...) are what keeps the preset abap2ui5:with-abaplint from being used in this repository'
---

# `node/srv`: test-server classes without an abaplint rule set

## What happens

`node/srv` holds the ABAP side of the test server: the apps the Playwright
suite drives (`zcl_tst_*`), the fixtures of the e2e host and a few helpers.
They are transpiled with the framework, so a parser error or an unknown type
fails `npm run verify`. No abaplint config with a rule set names the folder,
so the house rules of `abaplint.jsonc` - `forbidden_statement`, `use_new`,
`no_yoda_conditions`, `avoid_use` - are not checked there. The measurement in
the evidence is what they say today: 73 findings (2026-12-14).

Some of them are the point of the fixture and must stay: the names
(`ZCL_TST_*` instead of `Z2UI5_CL_*`) and the cycle between
`zcl_tst_stack_a` and `zcl_tst_stack_b`, which is the navigation the spec
tests.

## Proposal

A config of its own, `.github/abaplint/abap_node_srv.jsonc`, beside the
others: `files` is `/node/srv/**/*.*`, the framework's `src/` a dependency,
the rule set the root one's with `object_naming` and `cyclic_oo` off for the
folder. Fix the rest (about fifty statements, most of them `APPEND` and
`CREATE OBJECT`), then run it in `abaplint.yaml` next to `check:service`.

Once the folder has a rule set, `abap2ui5lint.jsonc` can extend
`abap2ui5:with-abaplint` (linter, after 0.13.1), which switches off the ten
linter rules abaplint decides too - today they are the only check of that
kind `node/srv` gets.

## Not part of this

- Renaming the fixtures into the framework's namespace: they are not
  shipped (`pack-npm.mjs` leaves them out) and the specs name them.
- `noIssues` for the folder in the root config: that would add 60 files to
  every parse and report nothing.
