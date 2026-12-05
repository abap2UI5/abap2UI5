---
target: abaplint
title: 'downport: a CAST or CONV in a COND result is run before the IF, also when its branch is not taken'
summary: 'the 702 downport outlines a CAST or CONV inside the THEN/ELSE result of a COND before the statement, so it runs for every value - CX_SY_MOVE_CAST_ERROR, CX_SY_CONVERSION_NO_NUMBER; filed as abaplint/abaplint#4942'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/4942
done: 2026-12-05
first_seen: 2026-11-29
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - 'abap-cloud-gui, 2026-11-29: its report runtime downported to 7.02 failed 50 of its unit tests on the transpiled runtime - every control event raised (describe_by_name( ) of the empty class name of an instance handler, cast in the ELSE result), every WRITE of a non-numeric text raised CX_SY_CONVERSION_NO_NUMBER (CONV i( text ) in the THEN result of a SKIP) - six such COND in its v750 source; the published branch 702 carries the same code'
  - 'abap2UI5-addons/abap-cloud-gui writes the COND into a helper variable before the CONV/CAST at alv:4240, textedit:482, list:878, :1144, :1173, salv_nodes:70, gui:287 - each with a comment that the downport runs every branch (from the duplicate abaplint-downport-cond-conv-every-branch, merged here 2026-11-29)'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same: CONV t( COND #( WHEN a THEN x( ) ELSE y( ) ) ) is still lowered so that the expressions of every branch run'
  - 'abaplint/abaplint#4942 opened 2026-12-05: a CAST or CONV in a COND result is left to outlineCond( ), which puts it into its branch of the IF'
  - 'abaplint/abaplint#4942 merged 2026-12-05; no release carries it yet'
---

# downport: a `CAST` or `CONV` in a `COND` result is run before the `IF`

**A fix is ready:** branch `downport-cond-cast-in-branch` of the fork
`oblomov-dev/fork-abaplint` (commit b474a1e, on abaplint `main` at 2fca3c9) -
the change in `packages/core/src/rules/downport.ts`, three tests in
`packages/core/test/rules/downport.ts`, `npm test` of `packages/core` green
(17346 passing, lint clean). To open the pull request:
https://github.com/abaplint/abaplint/compare/main...oblomov-dev:fork-abaplint:downport-cond-cast-in-branch?expand=1
- the text below is its description. If upstream `main` has moved on, rebase
the branch first.

## Current behaviour

`outlineCast( )` and `outlineConv( )` run before `outlineCond( )` and outline a
`CAST` or `CONV` anywhere in the statement - also one inside the `THEN` or
`ELSE` result of a `COND`. Placed before the statement, it runs for every
value, also when its branch is not taken, which the original never does.

```abap
dec = COND i( WHEN descr->type_kind = cl_abap_typedescr=>typekind_packed
              THEN CAST cl_abap_elemdescr( descr )->decimals
              ELSE 0 ).
```

is downported to

```abap
DATA temp1 TYPE REF TO cl_abap_elemdescr.
temp1 ?= descr.                 " runs for every descr - a structure descriptor fails here
DATA temp2 TYPE i.
IF descr->type_kind = cl_abap_typedescr=>typekind_packed.
  temp2 = temp1->decimals.
ELSE.
  temp2 = 0.
ENDIF.
```

The same for `CONV` (`THEN nmax( val1 = 1 val2 = CONV i( text ) )` converts
every text - `CX_SY_CONVERSION_NO_NUMBER`) and for the `ELSE` result
(`ELSE CAST cl_abap_objectdescr( cl_abap_typedescr=>describe_by_name( name ) )`
looks up an empty name). Method calls in a result stay in their branch - only
`CAST` and `CONV` move.

## The change (on the fork branch)

A `CAST` or `CONV` inside a `COND` result is left to `outlineCond( )`, which
puts each result into its branch of the `IF`; the next pass outlines the cast
there:

```abap
DATA temp1 TYPE i.
IF descr->type_kind = cl_abap_typedescr=>typekind_packed.
  DATA temp2 TYPE REF TO cl_abap_elemdescr.
  temp2 ?= descr.
  temp1 = temp2->decimals.
ELSE.
  temp1 = 0.
ENDIF.
```

Only for a `COND` that `outlineCond( )` can outline (its type is known); any
other keeps the former behaviour. The type decision of `outlineCond( )` moved
into `condType( )`, so both use the same one. A cast in a `WHEN` condition is
unchanged; `SWITCH` was not looked at.

## Workaround until it is released

Write such a `COND` as `IF` / `ELSE` in the v750 source, with the cast or
conversion inside its branch - the downport then has nothing to move.
