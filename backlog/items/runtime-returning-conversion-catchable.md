---
target: open-abap
title: 'A conversion error assigning a RETURNING value straight into its target is catchable in the runtime - a system ends in the runtime error CONVT_NO_NUMBER'
summary: '`<num> = meth( )` where `<num>` is a numeric field behind a generic field symbol and `meth` returns `abap_true`: the runtime raises CX_SY_CONVERSION_NO_NUMBER and the CATCH around it runs; a system dumped with CONVT_NO_NUMBER, which aborted the test class. Assigned through a local variable first, the system raises the catchable exception too'
priority: medium
state: done
done: 2026-12-10
filed: https://github.com/abaplint/transpiler/pull/2328
first_seen: 2026-12-08
checked_upstream: 2026-12-11
upstream: abaplint/transpiler
evidence:
  - 'abap2UI5#3179 (2026-12-08): LTCL_04_MODEL_IN->DELTA_NUMBER_KINDS of z2ui5_cl_ui5_srv_model_in ended on a real SAP system (A4H25) with CONVT_NO_NUMBER inside a TRY ... CATCH cx_root, in `<comp> = io_delta->get_boolean( iv_path )` (delta_apply_field, scalar_apply) with `<comp> TYPE any` pointing at a numeric field. Green in `npm run unit`. Fixed by `DATA(lv_bool) = io_delta->get_boolean( iv_path ). <comp> = lv_bool.`, after which the system raises CX_SY_CONVERSION_NO_NUMBER into the CATCH'
  - 'measured 2026-12-08 with @abaplint/runtime 2.15.0 and open-abap-core main (5875fae): `ASSIGN lv_i TO <fs>. TRY. <fs> = get_bool( ). CATCH cx_sy_conversion_no_number. ...` - the CATCH runs (lv_i is 0 afterwards)'
  - 'abaplint/transpiler#2328 merged 2026-12-10, released in @abaplint/runtime 2.15.1'
---

# A RETURNING value converted into its target is not catchable on a system

```abap
FIELD-SYMBOLS <fs> TYPE any.
DATA lv_i TYPE i.
ASSIGN lv_i TO <fs>.
TRY.
    <fs> = get_bool( ).            " RETURNING VALUE(result) TYPE abap_bool, returns 'X'
  CATCH cx_sy_conversion_no_number.
    " transpiled: runs
    " system:     never reached - runtime error CONVT_NO_NUMBER
ENDTRY.

DATA(lv_bool) = get_bool( ).
TRY.
    <fs> = lv_bool.                " both: CX_SY_CONVERSION_NO_NUMBER, caught
  CATCH cx_sy_conversion_no_number.
ENDTRY.
```

What the system did is recorded in abap2UI5#3179: the direct form dumped and
took the whole test class down, the form through a local was caught.
abaplint/transpiler#2328 measured it on an A4H system across the shapes: the
kernel converts the RETURNING value into its receiver as the method returns,
and a failure there is `CONVT_NO_NUMBER` / `CONVT_OVERFLOW` - also through
`CONV`, `VALUE`, `RECEIVING`, a structure component and a generic field
symbol. `meth( ) + 1` and a chain ending in an attribute stay catchable.

## The change

When the value of a functional call is assigned to a target of another type
and the conversion fails, raise a non-catchable runtime error (the way the
runtime already treats other runtime errors) instead of
CX_SY_CONVERSION_NO_NUMBER - as abaplint/transpiler#2328 does.

What the change must NOT touch: `x = meth( ) + 1` and other calls inside an
expression, and the assignment from a variable - those stay catchable.
