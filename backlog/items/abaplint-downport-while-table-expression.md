---
target: abaplint
title: 'The 702 downport hoists a table expression out of a WHILE condition - unguarded and read once'
summary: 'WHILE lines( it ) >= i AND it[ i ] = x. becomes READ TABLE it INDEX i ... RAISE EXCEPTION TYPE cx_sy_itab_line_not_found in front of the WHILE - the guard on its left does not protect it, and the row is not read again when i changes in the loop; the same shape in an IF is lowered correctly (the READ inside the guard)'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/4949
done: 2026-12-05
first_seen: 2026-11-30
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 2026-11-30, z2ui5_cl_ui5_test=>request_delta (a fix not yet merged at the time): WHILE lines( lt_part ) >= lv_row_idx AND lt_part[ lv_row_idx ] = `*`. passed abaplint at v750 and v702 and failed the transpiled 702 unit suite with ASSERTION_FAILED for every path with fewer parts than the index (the not-found RAISE after the syfixes step); rewritten as a LOOP over the parts'
  - 'probed 2026-11-30 with abaplint 2.120.125, rule downport, syntax v702: the WHILE above becomes READ TABLE it INDEX lv_idx ASSIGNING <temp1>. IF sy-subrc <> 0. RAISE EXCEPTION TYPE cx_sy_itab_line_not_found. ENDIF. WHILE lines( it ) >= lv_idx AND <temp1> = `*`. - outside the loop, without the guard; the same condition in an IF becomes IF lines( it ) >= 3. READ TABLE ... ENDIF. IF lines( it ) >= 3 AND <temp3> = `x`. (correct)'
  - 'related, not the same: abaplint-downport-while-line-exists (line_exists( ) in a WHILE condition is read once) - the shape here also raises, and loses the guard'
  - 'upstream search 2026-11-30: nothing open on it'
  - 'abaplint/abaplint#4949 opened 2026-12-05: a WHILE whose condition needs downporting becomes DO. IF <condition>. ELSE. EXIT. ENDIF. ... ENDDO., the IF is then downported inside the loop'
  - 'abaplint/abaplint#4949 merged 2026-12-05; no release carries it yet'
---

# The 702 downport: a table expression in a `WHILE` condition

```abap
DATA(lv_idx) = 2.
WHILE lines( it ) >= lv_idx AND it[ lv_idx ] = `*`.
  lv_idx = lv_idx + 1.
ENDWHILE.
```

comes out of the downport (abaplint 2.120.125, v702) as

```abap
READ TABLE it INDEX lv_idx ASSIGNING <temp1>.
IF sy-subrc <> 0.
  RAISE EXCEPTION TYPE cx_sy_itab_line_not_found.
ENDIF.
WHILE lines( it ) >= lv_idx AND <temp1> = `*`.
  lv_idx = lv_idx + 1.
ENDWHILE.
```

Two things go wrong:

1. **The guard is lost.** `lines( it ) >= lv_idx` on the left of `AND` is what
   makes `it[ lv_idx ]` safe in the source (ABAP evaluates `AND` from the left
   and stops at the first false operand). Hoisted in front of the `WHILE`, the
   read runs whatever the guard says and raises for a table that is too short.
2. **The row is read once.** `lv_idx` changes in the body, `<temp1>` keeps the
   row of the first pass, so the loop compares the same cell on every pass.

The same condition in an `IF` is lowered correctly - the `READ` is wrapped in
the left operands (`IF lines( it ) >= 3. READ TABLE ... ENDIF.`). The `WHILE`
needs the same, and the read has to be repeated at the end of the body (or the
loop lowered as `DO` with the condition inside).

**Workaround in the source:** no table expression in a `WHILE` condition - a
`LOOP` over the table, or a `DO` with the check in the body.
