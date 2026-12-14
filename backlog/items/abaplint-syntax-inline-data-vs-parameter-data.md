---
target: abaplint
title: 'check_syntax: INTO @DATA( x ) reported as a write to a parameter named data ("DATA" cannot be modified)'
summary: 'From 2.120.139 on, an inline declaration @DATA( lv_x ) in the INTO of a SELECT, in a method with an IMPORTING parameter named data, is reported as "DATA" cannot be modified, it is readonly - the statement declares a new variable and activates; 2.120.138 reports nothing'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/5078
done: 2026-12-11
checked_upstream: 2026-12-11
first_seen: 2026-12-11
upstream: abaplint/abaplint
evidence:
  - 'bisected 2026-12-11 on a single class (below), syntax Cloud, only check_syntax on: 2.120.125, 2.120.135, 2.120.136, 2.120.137 and 2.120.138 report nothing for it; 2.120.139, 2.120.140, 2.120.141 and 2.120.142 report `"DATA" cannot be modified, it is readonly` at the column of DATA in INTO @DATA( lv_id )'
  - 'abap2UI5/distributions, npm run lint:cloud with @abaplint/cli 2.120.142, 2026-12-11: 1 issue, the SELECT SINGLE ... INTO @DATA( lv_id ) of a save method with IMPORTING data TYPE any in the vendored ui-toolkit sources; 2.120.125 reports 0 issues on the same tree'
  - 'abap2UI5/abap2UI5-ext, npm run lint and check:cloud with 2.120.142, 2026-12-11: the same finding in the same shape of method (save, IMPORTING data TYPE any); 0 with 2.120.138, 1 with 2.120.139. Its v702 lint, which runs over the downported tree, does not report it - the downport writes a DATA declaration of its own'
  - 'fix filed 2026-12-11 as abaplint/abaplint#5078 and merged the same day (after v2.120.143): SELECT declares its inline targets before it checks all targets, so x of DATA( x ) already existed and with data in scope the target was re-read as the substring data(x) (#5018); a variable declared by the inline token itself is no longer taken as the length. 5 new tests, 4 fail without the change; full core suite passes (19913); abap2UI5-addons/abap2UI5-ext 1 finding before, 0 after'
---

# check_syntax: `INTO @DATA( x )` taken for the parameter `data`

```abap
CLASS zcl_repro DEFINITION PUBLIC CREATE PUBLIC.
  PUBLIC SECTION.
    CLASS-METHODS save
      IMPORTING
        data TYPE any.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS zcl_repro IMPLEMENTATION.
  METHOD save.
    SELECT SINGLE carrid FROM sflight INTO @DATA(lv_id).
    DATA(lv_x) = lv_id.
  ENDMETHOD.
ENDCLASS.
```

`abaplint` 2.120.139 and later, syntax `Cloud` (also v750), rule
`check_syntax`:

```
src/zcl_repro.clas.abap[12, 45] - "DATA" cannot be modified, it is readonly (check_syntax)
```

`@DATA( lv_id )` is an inline declaration: it declares `lv_id` and writes
the column into it. It never writes the importing parameter `data`, and the
class activates. Up to 2.120.138 abaplint agreed. A parameter called `data`
is common in persistence helpers (`save( data = ... )`), so the false
positive turns an existing, correct tree red on the version bump.

**Proposal.** Resolve `@DATA( name )` (and `@FINAL( name )`) in an SQL
target as the inline declaration before any lookup of a variable named
`data`, as the target of a plain `DATA( name ) = ...` already is - that one
is not reported in the same method.

**Not reported / unchanged.** A real write to an importing parameter
(`data = 1.`, `INTO @data`), which stays an error.

**Where.** `check_syntax`, the SQL INTO target; the change landed between
2.120.138 and 2.120.139. **Effort:** S.
