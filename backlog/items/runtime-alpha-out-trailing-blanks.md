---
target: open-abap
title: 'String templates: ALPHA = OUT keeps the width of the value - `|{ `0000004711` ALPHA = OUT }|` is `4711      `'
summary: 'a string template with ALPHA = OUT and no WIDTH answers the digits followed by one blank per removed zero, for a string and for a TYPE c field alike (`4711` plus six blanks for `0000004711`); the keyword documentation has the blanks removed without WIDTH. Not measured on a system for this item'
priority: low
state: open
first_seen: 2026-12-01
checked_upstream: 2026-12-11
upstream: abaplint/transpiler
evidence:
  - 'abap-util/technical-api - a helper that applies an edit mask answered `==ALPHA` with `|{ lv_value ALPHA = OUT }|`; its transpiled unit test failed with "Expected ''4711'', got ''4711      ''" (2026-12-01). The helper cuts the blanks at the end itself now'
  - 'measured 2026-12-01 with @abaplint/runtime 2.14.41 and @abaplint/transpiler-cli 2.14.41 in a unit test of two methods: `DATA(lv_val) = `0000004711`. DATA(lv_out) = |{ lv_val ALPHA = OUT }|.` and the same with `DATA lv_val TYPE c LENGTH 10 VALUE ''0000004711''` - both `|[{ lv_out }]|` are `[4711      ]`'
  - 'checked 2026-12-11 in abaplint/transpiler main 389e238: the keyword documentation keeps the blanks without WIDTH and the runtime follows it since abaplint/transpiler#2220 - the premise of this item (blanks removed) does not hold; to be confirmed on a system before anything is filed'
---

# String templates: ALPHA = OUT keeps the width of the value

## What happens

```abap
DATA(lv_text) = `0000004711`.
DATA lv_char TYPE c LENGTH 10 VALUE '0000004711'.

DATA(lv_a) = |{ lv_text ALPHA = OUT }|.
DATA(lv_b) = |{ lv_char ALPHA = OUT }|.
" transpiled: both are `4711      ` - ten characters
" expected:   both are `4711`
```

The leading zeros go, and the result keeps the length the value had: one blank
at the end for every zero taken away. A string built from it - a key, a text
of a message, a cell of a list - carries the blanks along.

**The ABAP side is from the documentation, not from a system.** The keyword
documentation of embedded expressions describes `ALPHA = OUT` as removing the
leading zeros and left-aligning the remaining digits, and without `WIDTH` the
blanks are not part of the result. Whoever picks this up should confirm it
with the two assertions below on a system before filing.

## The change

In the template formatting of the runtime, for `alpha === "out"` without a
`width`, return the text without the padding (`trimEnd( )` after the zeros
are removed). With `WIDTH` the padding stays what `WIDTH` makes it.

## Example

```abap
DATA lv_char TYPE c LENGTH 10 VALUE '0000004711'.
cl_abap_unit_assert=>assert_equals( act = |[{ `0000004711` ALPHA = OUT }]|  exp = `[4711]` ).
cl_abap_unit_assert=>assert_equals( act = |[{ lv_char ALPHA = OUT }]|       exp = `[4711]` ).
cl_abap_unit_assert=>assert_equals( act = |[{ `ABC` ALPHA = OUT }]|         exp = `[ABC]` ). " no digits: as it is
```

See also `runtime-alpha-in-width` (abaplint/transpiler#2126), the same option
in the other direction.
