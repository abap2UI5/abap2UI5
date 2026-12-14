---
target: open-abap
title: 'String templates: ALPHA = OUT on a STRING pads to the length of the text - `0000004711` gives 4711 and six blanks, not measured on a system'
summary: 'for a STRING the runtime pads the result of ALPHA = OUT with blanks to the length of the text; for n (and c) keeping the field length is measured on a system (abaplint/transpiler#2207), for a STRING nothing is measured and the documentation was not read - a system check decides whether this is a defect'
priority: low
state: open
first_seen: 2026-12-01
checked_upstream: 2026-12-14
upstream: abaplint/transpiler
evidence:
  - 'abap-util/technical-api - a helper that applies an edit mask answered `==ALPHA` with `|{ lv_value ALPHA = OUT }|`; its transpiled unit test failed with "Expected ''4711'', got ''4711      ''" (2026-12-01). The helper cuts the blanks at the end itself now'
  - 'measured 2026-12-01 with @abaplint/runtime 2.14.41 and @abaplint/transpiler-cli 2.14.41 in a unit test of two methods: `DATA(lv_val) = `0000004711`. DATA(lv_out) = |{ lv_val ALPHA = OUT }|.` and the same with `DATA lv_val TYPE c LENGTH 10 VALUE ''0000004711''` - both `|[{ lv_out }]|` are `[4711      ]`'
  - 'checked 2026-12-11 in abaplint/transpiler main 389e238: the keyword documentation keeps the blanks without WIDTH and the runtime follows it since abaplint/transpiler#2220 - the premise of this item (blanks removed) does not hold; to be confirmed on a system before anything is filed'
  - 'corrected 2026-12-14: the entry of 2026-12-11 about the documentation was not verified (help.sap.com serves no text without JavaScript). What is measured on a system is abaplint/transpiler#2207 (ABAP 816): n LENGTH 5 ''00123'' gives `[123  ]`, the field length stays, so the TYPE c case of this item most likely is no defect. abaplint/transpiler#2220 (merged 2026-11-21) pads a STRING to the length of the text; its description states that rule, no measurement for a STRING is given. The technical-api case is a STRING - open until a system answers `|[{ `0000004711` ALPHA = OUT }]|`'
---

# String templates: `ALPHA = OUT` on a `STRING` - with or without the blanks?

## What happens

```abap
DATA(lv_text) = `0000004711`.
DATA(lv_a) = |[{ lv_text ALPHA = OUT }]|.
" transpiled: `[4711      ]` - padded to the ten characters of the text
" system:     not measured
```

The runtime keeps the length of the source: the field length for `c` and `n`,
the length of the text for a `STRING` (abaplint/transpiler#2220). For `n` a
system does the same - `n LENGTH 5` `'00123'` gives `[123  ]`
(abaplint/transpiler#2207, ABAP 816). For a `STRING` there is no measurement:
a `STRING` has no field length, so a system may answer `[4711]`. The case that
raised this item, a helper in technical-api, is a `STRING`.

## Before anything is filed

Run on a system:

```abap
cl_abap_unit_assert=>assert_equals( act = |[{ `0000004711` ALPHA = OUT }]| exp = `[4711]` ).
```

Green: the runtime pads a `STRING` where a system does not - file it against
abaplint/transpiler with the measurement. Red with `[4711      ]`: the runtime
is right, close the item.

See also `runtime-alpha-in-width` (abaplint/transpiler#2126), the same option
in the other direction.
