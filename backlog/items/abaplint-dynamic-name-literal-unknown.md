---
target: abaplint
title: 'Report a literal object name in a dynamic position that names no object of the error namespace'
summary: 'CREATE OBJECT x TYPE (`ZCL_MISSING`), CALL METHOD (`ZCL_MISSING`)=>m and describe_by_name( `ZIF_MISSING` ) compile, lint and transpile green when the literal names nothing - a rename that forgot one literal disabled abap2UI5''s user exit on every system without an error; abaplint knows every object of the error namespace and could check the literal'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/5229
done: 2026-12-21
first_seen: 2026-12-05
checked_upstream: 2026-12-21
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 #2564: a rename carried into the interface literal of the exit lookup produced the name of an interface that does not exist; from that commit no user exit was found on any system (no theme, no CSP override, no error), until a user noticed. abap2UI5 .github/scripts/dynamic-name-gate.mjs (115 lines) checks it since, without a parser'
  - 'abaplint 2.120.125: check_syntax resolves a static TYPE REF TO zcl_missing (unknown_types, error namespace) but not a literal in a dynamic position; the same name is reported or not depending on whether it is written as a reference or as a string'
  - 'abaplint/abaplint#5229 (opened 2026-12-21): new rule dynamic_name_exists - CREATE OBJECT TYPE (lit), CALL METHOD (lit)=>m, CREATE DATA TYPE (lit), describe_by_name( lit ) of the RTTI classes, constants and absolute names resolved; option allowGuarded (EXCEPTIONS, TRY with a CATCH of the dynamic-creation exceptions). 39 tests, 19 failed with the rule inactive'
  - 'abaplint/abaplint#5229 merged 2026-12-21; not yet in a release (2.120.150 is the latest)'
  - 'abaplint/abaplint#5229 released in 2.120.151 (2026-12-21)'
---

# Report a literal object name in a dynamic position that names nothing

## Motivation

```abap
CREATE OBJECT lo TYPE (`ZCL_MY_IMPL`).                       " ZCL_MY_IMPL does not exist
CALL METHOD (`ZCL_MY_UTIL`)=>run.                            " nor this
cl_abap_typedescr=>describe_by_name( `ZIF_MY_EXIT` ).        " nor this
```

A dynamic call exists to name something the caller does not want to depend on
statically, but a literal in that position is a static name in disguise. When
it is wrong, nothing reports it until the statement runs - and code that reads
"not found" as "not configured" never reports it at all.

## Proposal

A rule (`dynamic_name_literal`, or an option of `check_syntax`) that reads the
**literal** operand (a constant counts too) of

- `CREATE OBJECT ... TYPE (lit)`, `CREATE DATA ... TYPE (lit)`,
- `CALL METHOD (lit)=>...`, `CALL METHOD obj->(lit)` (method of a known class),
- `cl_abap_typedescr=>describe_by_name( lit )`, `cl_abap_classdescr=>describe_by_name( lit )`,
- `\CLASS=lit` / `\INTERFACE=lit` / `\TYPE=lit` absolute names,

and reports it when the name is inside `errorNamespace` and no object of the
files or dependencies has that name (case-insensitive).

## Not reported

- Names outside the error namespace (they may be in a system that abaplint
  does not see).
- A call guarded by an existence check of the same literal (`cl_abap_typedescr=>describe_by_name`
  with `EXCEPTIONS type_not_found` and a sy-subrc test) - the code already
  expects it to be absent. An option `allowGuarded` (default true).
- A variable operand, a string template with an expression.

## Where

`packages/core/src/rules/` (a new rule; the object lookup is the registry the
syntax check uses). **Effort:** M.
