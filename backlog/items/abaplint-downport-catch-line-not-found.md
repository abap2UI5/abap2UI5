---
target: abaplint
title: 'The 702 downport leaves a CATCH cx_sy_itab_line_not_found standing around the table expression it lowers'
summary: 'TRY. x = itab[ k = v ]. CATCH cx_sy_itab_line_not_found. ... - the expression becomes READ TABLE plus the tableExpressionNotFound statement, the CATCH stays: on 7.02 the class does not exist (no activation), and with "ASSERT 1 = 0." the not-found case dumps instead of reaching the handler; the v702 check is green because open-abap-core ships the class'
priority: medium
state: done
done: 2026-12-11
filed: https://github.com/abaplint/abaplint/pull/5080
first_seen: 2026-11-30
checked_upstream: 2026-12-11
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/custom-controls, branch 702 of 2026-11-30: samples 05 and 07 kept CATCH cx_sy_itab_line_not_found after the downport (tableExpressionNotFound "ASSERT 1 = 0."); the 7.02 check with open-abap-core as dependency reported nothing, a build of abap2UI5/distributions found it. Fixed at the source with line_exists( ) first'
  - 'abaplint 2.120.125; upstream: #1372 (open, "catching cx_sy_itab_line_not_found ... mostly these can be avoided with line_exists or VALUE DEFAULT"), #3240 and #3735 (open, downport of the class), #4797 (merged, tableExpressionNotFound) - the option decides what a lowered expression runs when the row is missing, nothing touches a CATCH written in the source'
  - 'fix filed 2026-12-11 as abaplint/abaplint#5080 (See #1372): a TRY whose first statement holds its only table expression, with one CATCH of exactly cx_sy_itab_line_not_found and no INTO/CLEANUP, becomes IF line_exists( ... ) ... ELSE. <handler> ENDIF.; the example of this item at v702 with ASSERT 1 = 0. and all downport fixes: main keeps the CATCH, the change gives READ TABLE and 0 issues; other shapes are left as they were, reporting them is still open; 10 new tests, 2 fail before; full core suite passes (19934)'
  - 'abaplint/abaplint#5080 merged 2026-12-11 (not yet in a release on that day)'
---

# The 702 downport and a hand-written `CATCH cx_sy_itab_line_not_found`

`cx_sy_itab_line_not_found` came with table expressions in 7.40. Source that
catches it:

```abap
TRY.
    DATA(ls_type) = t_type[ bcid = bcid ].
    info = |{ ls_type-text } selected.|.
  CATCH cx_sy_itab_line_not_found.
    info = |Unknown symbology { bcid }.|.
ENDTRY.
```

is downported with `"downport": { "tableExpressionNotFound": "ASSERT 1 = 0." }` to

```abap
TRY.
    READ TABLE t_type WITH KEY bcid = bcid ASSIGNING <temp1>.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_type = <temp1>.
    info = |{ ls_type-text } selected.|.
  CATCH cx_sy_itab_line_not_found.
    info = |Unknown symbology { bcid }.|.
ENDTRY.
```

Two things are wrong with the result:

- **It does not activate on 7.02** - the class of the CATCH does not exist
  there. A v702 check does not see it when its dependencies define the class
  (open-abap-core does, for the transpiler).
- **It does not behave like the source.** With the default
  (`RAISE EXCEPTION TYPE cx_sy_itab_line_not_found`) the handler would still
  run - on a system that had the class. With any 7.02-safe setting of
  `tableExpressionNotFound` (`ASSERT 1 = 0.`) the missing row is a dump the
  CATCH never sees.

## Proposal

When a lowered table expression sits in a TRY whose CATCH names
`cx_sy_itab_line_not_found` (or `cx_sy_itab_error`, `cx_dynamic_check`,
`cx_root`) and the CATCH has no `INTO`, the downport writes the handler into
the not-found branch instead of `tableExpressionNotFound`, and drops a CATCH
that is left with nothing to catch:

```abap
READ TABLE t_type WITH KEY bcid = bcid ASSIGNING <temp1>.
IF sy-subrc <> 0.
  info = |Unknown symbology { bcid }.|.
ELSE.
  ls_type = <temp1>.
  info = |{ ls_type-text } selected.|.
ENDIF.
```

Where that is not possible (statements between the expression and the
handler, a CATCH ... INTO, more than one expression in the TRY), report the
CATCH at v702 - "cx_sy_itab_line_not_found does not exist before 7.40; ask
line_exists( ) first" - rather than leave it silently.

**Not reported:** a CATCH of `cx_sy_itab_line_not_found` in code that is not
downported (syntax 7.40 and higher), and a CATCH of a superclass that other
statements in the TRY can raise - it stays, only the lowered expression
moves into the branch.
