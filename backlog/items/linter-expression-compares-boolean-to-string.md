---
target: abap2ui5-linter
title: 'An expression binding compares an abap_bool or a numeric attribute with a string literal'
summary: 'An abap_bool attribute reaches the model as true/false and a numeric one as a number, so {= ${/MV_FLAG} === X } and {= ${/MV_COUNT} === 0 } are false for every value - the ABAP habit of asking a flag for X. The view loads; the control is simply never visible, enabled or styled. binding-type-mismatch knows the ABAP type of a bound attribute and invalid-expression-binding reads the expression, neither compares the two'
priority: low
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/255
first_seen: 2026-12-11
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), a throwaway app class, 2026-12-10/11, every default rule on: Text controls with visible = |{= ${ client->_bind( mv_flag ) } === X }| (mv_flag TYPE abap_bool) and the same against 0 for a TYPE i attribute - no finding, with the render gate on as well: the view loads, the expression is simply false'
  - 'abap2UI5, z2ui5_cl_ui5_util_context: the serializer asks the type by name (\TYPE-POOL=ABAP\TYPE=ABAP_BOOL, \TYPE=ABAP_BOOLEAN, \TYPE=XSDBOOLEAN) and writes a JSON boolean for it'
  - 'measured 2026-12-11 with a throwaway detector over the documents the abap2UI5-linter 0.13.3 reconstructs from abap2UI5 (src and node/srv, 3050b74), samples (3468ab2), samples-controls (67e970b) and samples-stack (4dc3733) - 984 classes, 910 of them building a view, 1,054 documents: 142 comparisons of a root attribute with a string literal in an expression, all in samples-controls and all on attributes declared TYPE string - correct, and what the rule must leave alone. None on an abap_bool or a numeric attribute. The detector resolved root paths only (${/NAME}), not a path relative to a row'
  - 'no case from an app in the field is known - the item says what the linter cannot see and how clean the corpora are, not that somebody was bitten'
  - 'filed 2026-12-11 as abap2UI5/linter#250; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#250 closed in favour of #255, which carries #246-#254 together; #255 merged 2026-12-11, after v0.13.3'
---
# `=== 'X'` on a value that is `true`

## What goes wrong

```abap
DATA mv_locked TYPE abap_bool.
…
)->tag( `MessageStrip`
    )->a( n = `text`     v = `This order is locked`
    )->a( n = `visible`  v = |\{= ${ client->_bind( mv_locked ) } === 'X' \}| )
```

In ABAP the flag is `'X'`. In the model it is `true`: the framework writes a
JSON boolean for an `abap_bool`. `true === 'X'` is false, and so is
`true == 'X'`. The strip never shows, in any state, and nothing says why.

The same with a number: `mv_count TYPE i` arrives as `0`, and `0 === '0'`
is false. (`0 == '0'` is true in JavaScript - the loose comparison of a
number is not a defect and not reported.)

## The rule

A warning, where the linter knows the ABAP type of the attribute behind a
path in an expression binding:

- an `abap_bool` (also `abap_boolean`, `xsdboolean`) compared with a string
  literal by `===`, `!==`, `==` or `!=` - always the same result;
- a numeric type (`i`, `int8`, `p`, `f`, `decfloat*`) compared with a
  string literal by `===` or `!==`.

The message names the value the model carries and the comparison that
works: `${…} === true`, or the path alone; `${…} === 0`.

## What it must not report

- a comparison of a `string`, `c`, `n`, `d` or `t` attribute with a string
  literal - the 142 of the corpora;
- a `char1` flag that is not typed `abap_bool`: it travels as `"X"` and the
  comparison is right;
- an attribute whose type this source does not show;
- a path into a named model (`device>`, `i18n>`) or with a formatter in
  between;
- a numeric attribute under `==` / `!=`.
