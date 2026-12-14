---
target: abaplint
title: 'check_syntax at v702 does not report a built-in function in the WHERE of LOOP, DELETE and MODIFY on an internal table'
summary: 'LOOP AT it WHERE name = to_upper( x ). - a built-in function as operand of an internal table WHERE is only allowed from 7.40; at v702 check_syntax reports it in WITH KEY and before IS INITIAL, not in WHERE'
priority: low
state: deferred
filed: https://github.com/abaplint/abaplint/pull/4989
first_seen: 2026-11-29
checked_upstream: 2026-12-14
upstream: abaplint/abaplint
evidence:
  - 'probed 2026-11-29 with abaplint 2.120.125 and abaplint main 126de9d, syntax v702: READ TABLE ... WITH KEY and WITH TABLE KEY with to_upper( ), and condense( ... ) IS INITIAL are reported; LOOP AT it WHERE name = to_upper( x ), DELETE it WHERE ... and MODIFY it ... WHERE ... are not'
  - 'abap2UI5 main, .github/scripts/downport-operand-gate.mjs (check:downport) checks these three statements itself; its WITH KEY and predicate parts are covered by abaplint since #4432 and #4811'
  - 'probed 2026-11-29 with abaplint 2.120.125, syntax v702: DELETE TABLE it WITH TABLE KEY name = to_upper( x ) is not reported either (READ TABLE with the same key is). abap2UI5 narrowed check:downport the same day to the WHERE of LOOP/DELETE/MODIFY and the key of DELETE TABLE; its READ TABLE key and predicate positions are gone'
  - 'filed 2026-12-07 as abaplint/abaplint#4989 (LOOP, DELETE and MODIFY WHERE, the built-ins with a release, the same rule as the READ TABLE key check). A build of the branch over the published 702 branches: 3 findings, one vendored method in abap-util, technical-api and ui-toolkit - DELETE result WHERE n = to_lower( ... ); none in the other eleven or in abaplint/deps'
  - 'deferred 2026-12-07, the premise is wrong: abaplint/abaplint#4989 was closed after its regression run found two abapGit lines, `LOOP AT mt_includes_all ASSIGNING <lv_include> WHERE table_line = to_upper( iv_extra )` and the same over lt_functions in zcl_abapgit_object_fugr - abapGit runs on 7.02, the lines are three years old. The WHERE of an internal table was assumed from the READ TABLE key and never measured on a system; check:downport dropped the position the same day. The key of DELETE TABLE ... WITH TABLE KEY stays unmeasured'
  - '2026-12-14, measured with @abaplint/core 2.120.145, syntax v702, check_syntax: of LOOP AT ... WHERE, DELETE ... WHERE, MODIFY ... WHERE, DELETE TABLE ... WITH TABLE KEY and READ TABLE ... WITH TABLE KEY, each with `to_upper( x )`, only the READ TABLE key is reported. The DELETE TABLE key stays unmeasured on a 7.02 system, so there is nothing to file'
---

# A built-in function in the `WHERE` of an internal table at v702

**Deferred, the premise is wrong (2026-12-07):** abapGit runs `LOOP AT ...
WHERE table_line = to_upper( iv_extra )` on 7.02 systems. Kept for the record
and for the unmeasured key of `DELETE TABLE ... WITH TABLE KEY`.

```abap
LOOP AT it INTO DATA(row) WHERE name = to_upper( lv_name ).
```

Before 7.40 an operand of the `WHERE` condition of `LOOP AT itab`,
`DELETE itab` and `MODIFY itab` cannot be a built-in function. At v702
`check_syntax` reports the same in `WITH KEY` and before `IS INITIAL`
(#4432, #4811), not in these three statements.

## Proposal

The same check for the `WHERE` of `LOOP AT`, `DELETE ... WHERE` and
`MODIFY ... WHERE` on an internal table, before v740sp02. The downport can
outline the call into a helper variable in front of the statement.

## Must not report

A functional method call (allowed on 7.02); Open SQL `WHERE`; v740sp02 and
newer.
