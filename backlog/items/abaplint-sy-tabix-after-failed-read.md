---
target: abaplint
title: 'Report sy-tabix read after a READ TABLE without a sy-subrc check'
summary: 'after a READ TABLE that finds nothing sy-tabix is not a defined index, yet code takes it as the position (or as 0); three real cases acted on the wrong row - the same shape the 7.02 downport of line_index( ) produced before abaplint#4820'
priority: medium
state: done
done: 2026-12-12
filed: https://github.com/abaplint/abaplint/pull/5063
first_seen: 2026-11-30
checked_upstream: 2026-12-12
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/ui-toolkit z2ui5_cl_utk_var_pop_read->get_selected: `READ TABLE mt_variant WITH KEY selkz = abap_true TRANSPORTING NO FIELDS. lv_index = sy-tabix. IF lv_index <= 0. RETURN. ENDIF.` - with no row selected Open/Delete could act on another variant. Fixed 2026-11-30 with IF sy-subrc <> 0 (ui-toolkit #24)'
  - 'abap2UI5-addons/ui-toolkit z2ui5_cl_utk_layo_tree: the position of a node in its parent from `READ TABLE lr_parent->t_child WITH KEY table_line = index TRANSPORTING NO FIELDS. temp7 = sy-tabix.` without a sy-subrc check; fixed 2026-11-30 (ui-toolkit #24)'
  - 'abap2UI5-addons/app-basis-tools z2ui5_cl_asc_file=>get_file: the XLSX column position from `READ TABLE fields WITH KEY table_line = lr_column->name TRANSPORTING NO FIELDS. temp18 = sy-tabix.` in a LOOP - a field not in the list got whatever sy-tabix held. Fixed 2026-11-30 (app-basis-tools #15)'
  - 'all three carry the temp variable names of abaplint''s 7.02 downport of `line_index( )`: code downported before abaplint/abaplint#4820 (merged 2026-11-27, "line_index( ) when the row is not found") and kept as source. The downport is fixed; the shape stays in such code and is written by hand as well'
  - 'gh search 2026-11-30 (repo:abaplint/abaplint sy-tabix): #3260 (sy-tabix in DO/WHILE, far from its set) and #3418 (check_subrc should accept a sy-tabix check) are related, neither covers it - #3418 assumes IF sy-tabix <> 0 tests success, which is the assumption the first case above got wrong'
  - 'fix filed 2026-12-10 as abaplint/abaplint#5063: new rule sy_tabix_after_read reports the first read of sy-tabix after READ TABLE with no sy-subrc mention and no IS ASSIGNED/BOUND/INITIAL of the target in between; BINARY SEARCH, INSERT ... INDEX sy-tabix and anything after a statement that may set sy-tabix are left out; a sorted table read without BINARY SEARCH whose insert position is copied is reported (documented); 24 testRule cases and a message test, 8 fail with the check disabled, the full core suite passes (19820)'
  - 'abaplint/abaplint#5063 closed unmerged 2026-12-10 to free a slot for the downport items; the branch stays on the fork'
  - 'abaplint/abaplint#5063 reopened 2026-12-11 with main merged; full core suite 19979 passing, lint and api-extractor clean'
  - 'abaplint/abaplint#5063 merged 2026-12-12 (rule sy_tabix_after_read), released in 2.120.144'
---

# Report sy-tabix read after a READ TABLE without a sy-subrc check

```abap
READ TABLE mt_variant WITH KEY selkz = abap_true TRANSPORTING NO FIELDS.
lv_index = sy-tabix.                 " not an index when nothing was found
IF lv_index <= 0.
  RETURN.
ENDIF.
READ TABLE mt_variant_db INDEX lv_index ASSIGNING <ls_db>.
```

When `READ TABLE` finds no row, sy-subrc is 4 or 8 and sy-tabix is not the
index of a row: for a sorted table or `BINARY SEARCH` it is the position
where the row would be inserted, otherwise it keeps an earlier value (the
loop index, a previous `READ`). Code that takes it as the position - or
tests it against 0 to mean "not found" - acts on another row.

Three real cases, fixed 2026-11-30: a popup that opened or deleted another
variant when no row was selected, a tree node placed at the wrong position
in its parent, and a spreadsheet column written to the position of the
previous field. All three were the 7.02 downport of `line_index( )` from
before abaplint/abaplint#4820, kept as source; the same shape is written by
hand.

## Proposal

Report a read of `sy-tabix` after a `READ TABLE` when no `sy-subrc` check
(or `IS ASSIGNED` / `IS BOUND` of the target) lies between the two on the
path, in the same block or a following one.

## Must not report

```abap
READ TABLE it WITH KEY k = 1 TRANSPORTING NO FIELDS.
IF sy-subrc = 0.
  lv_index = sy-tabix.
ENDIF.

READ TABLE it WITH KEY k = 1 TRANSPORTING NO FIELDS.
IF sy-subrc <> 0.
  RETURN.
ENDIF.
lv_index = sy-tabix.
```

Nor `READ TABLE ... BINARY SEARCH` whose sy-tabix is used as the insert
position of an `INSERT ... INDEX sy-tabix` after a failed read - that is the
documented idiom.

Related: `abaplint-stale-sy-fields` (sy-tabix overwritten inside a LOOP, or
read in a LOOP over a hashed table) - a different shape, the same data-flow
walk.
