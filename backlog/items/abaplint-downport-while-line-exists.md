---
target: abaplint
title: 'The 702 downport evaluates a line_exists( ) in a WHILE condition once, before the loop'
summary: 'WHILE line_exists( itab[ ... ] ). becomes READ TABLE ... temp = sy-subrc. WHILE temp = 0. - the read is never repeated, so the loop runs forever or never; abap2UI5 writes a DO ... TIMES with the check inside the body instead'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/4949
done: 2026-12-05
first_seen: 2026-11-29
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 main, src/01/02/z2ui5_cl_ui5_srv_model.clas.abap method dissolve (~644): DO ... TIMES with the pending check inside the body, with a comment that the v702 downport hoists the LINE_EXISTS read out of a WHILE condition and evaluates it once - with an initially empty table only the first pass would run'
  - 'probed 2026-11-29 with abaplint 2.120.125 and abaplint main 126de9d, rule downport, syntax v702: WHILE line_exists( it[ k = 1 ] ). becomes READ TABLE it WITH KEY k = 1 TRANSPORTING NO FIELDS. temp4 = sy-subrc. WHILE temp4 = 0. on both builds - the READ is placed in front of the WHILE and not repeated in the body'
  - 'upstream search 2026-11-29: nothing open on it'
  - 'the same workaround outside abap2UI5 (audit 2026-11-29): abap-util util_context:5621 and pdf:979, table-content-loader tcl_context:1141 - a table expression in a WHILE condition is read once before the loop'
  - 'abaplint/abaplint#4949 opened 2026-12-05: a WHILE whose condition needs downporting becomes DO. IF <condition>. ELSE. EXIT. ENDIF. ... ENDDO., the IF is then downported inside the loop'
  - 'abaplint/abaplint#4949 merged 2026-12-05; no release carries it yet'
---

# The 702 downport: `line_exists( )` in a `WHILE` condition

```abap
WHILE line_exists( mt_pending[ done = abap_false ] ).
  ...
ENDWHILE.
```

comes out as

```abap
READ TABLE mt_pending WITH KEY done = abap_false TRANSPORTING NO FIELDS.
temp4 = sy-subrc.
WHILE temp4 = 0.
  ...
ENDWHILE.
```

The condition is evaluated once. The source evaluates it before every pass:
the loop of the output runs forever when the first read finds a row, and
never when it does not.

## Proposal

For a `WHILE`, evaluate the outlined condition again at the end of the body
(and before every `CONTINUE` in it), or lower the loop to
`DO. <read> IF temp <> 0. EXIT. ENDIF. ... ENDDO.`

## Must not change

`line_exists( )` in `IF`, `ELSEIF`, `CHECK` and assignments.
