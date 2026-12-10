---
target: open-abap
title: 'runtime: the field symbol of a running LOOP can be reassigned - a system ends in ITAB_ILLEGAL_REG'
summary: '`INSERT <line> INTO TABLE <keep> ASSIGNING <line>` inside `LOOP AT ... ASSIGNING <line>` runs transpiled; a system ends in the runtime error ITAB_ILLEGAL_REG (illegal reassignment of a LOOP field symbol)'
priority: medium
state: open
first_seen: 2026-12-10
upstream: abaplint/transpiler
evidence:
  - 'abap-util/technical-api#181 (2026-12-10): a unit test ended on a consumer system on S/4HANA with ITAB_ILLEGAL_REG "Illegal reassignment of a LOOP field symbol" - a method copied the rows it keeps with `INSERT <line> INTO TABLE <keep> ASSIGNING <line>` inside the loop over `<line>`, in two loops. Green in the transpiled unit run'
  - 'measured 2026-12-10 with @abaplint/runtime 2.14.41 and open-abap-core 73e0289: the example below runs without an error and the loop sees every row; `UNASSIGN <line>` inside the loop runs too'
---

# The field symbol of a LOOP can be reassigned inside it

```abap
LOOP AT lt_from ASSIGNING <line>.
  INSERT <line> INTO TABLE lt_keep ASSIGNING <line>.
  " transpiled: goes on, <line> points at the new row of lt_keep
  " system:     runtime error ITAB_ILLEGAL_REG
  <line>-a = <line>-a + 10.
ENDLOOP.
```

While a `LOOP AT ... ASSIGNING <fs>` runs, the kernel registers `<fs>` with
the loop, and a statement that would point it elsewhere is refused. The
extended program check reports the `ASSIGN` / `UNASSIGN` form statically
(priority 1); the `ASSIGNING` addition of another table statement is found
only when it runs.

## The change

Mark the field symbol of a running `LOOP ... ASSIGNING` (and release it at
`ENDLOOP` or when the loop is left), and end a statement that assigns it -
the `ASSIGNING` addition of `INSERT`, `APPEND`, `COLLECT`, `MODIFY`,
`READ TABLE` - the way the runtime ends other runtime errors
(`ITAB_ILLEGAL_REG`).

What the change must NOT touch: the same field symbol after `ENDLOOP`, a
nested loop with a field symbol of its own, and `LOOP ... INTO` - a work area
is free.

Whether a plain `ASSIGN ... TO <line>` or `UNASSIGN <line>` inside the loop
is a runtime error as well, or only the finding of the extended check, was
not measured on a system; `abaplint-loop-field-symbol-reassigned` is the
static half.
