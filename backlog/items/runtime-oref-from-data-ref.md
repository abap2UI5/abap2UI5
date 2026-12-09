---
target: open-abap
title: 'runtime: a data reference moved into a REF TO object through a generic field symbol is accepted, and RTTI on it ends in a JavaScript TypeError'
summary: 'lo_obj = <fs> where <fs> holds a REF TO data is a runtime error on a system; transpiled the assignment succeeds and the next describe_by_object_ref( lo_obj ) throws TypeError: Cannot read properties of undefined - no ABAP exception, CATCH cx_root does not stop it'
priority: low
state: done
done: 2026-12-09
filed: https://github.com/abaplint/transpiler/pull/2336
first_seen: 2026-11-30
checked_upstream: 2026-12-09
upstream: abaplint/transpiler
evidence:
  - 'abap2UI5 2026-11-30, first version of z2ui5_cl_ui5_srv_model=>check_attri_read_only: the owner of a row name (`MR_X->*-...` is a data reference) was assigned to a REF TO object through a generic field symbol inside TRY ... CATCH cx_root; the transpiled unit suite (ltcl_07_alias_dref->dref_below_alias_kept) stopped with TypeError: Cannot read properties of undefined (reading ''get'') at cl_abap_classdescr._construct <- describe_by_object_ref <- rtti_get_t_attri_by_oref, @abaplint/runtime of the abap2UI5 pin. Fixed in the source by asking the type kind (oref) before the assignment'
  - 'abaplint/transpiler#2336 (2026-12-09): ABAPObject.set raises OBJECTS_MOVE_NOT_SUPPORTED for a field symbol that holds no object reference (data reference, integer) and GETWA_NOT_ASSIGNED for an unassigned one, the names DataReference.set uses for the mirror case; 4 new error tests fail before (two with the TypeError) and pass after, full suite otherwise unchanged'
  - 'abaplint/transpiler#2336 merged 2026-12-09: a field symbol holding no object reference raises OBJECTS_MOVE_NOT_SUPPORTED / GETWA_NOT_ASSIGNED when moved into a REF TO object'
---

# runtime: a `REF TO data` in a `REF TO object`

```abap
DATA lr_data TYPE REF TO data.
CREATE DATA lr_data TYPE string.
FIELD-SYMBOLS <any> TYPE any.
ASSIGN lr_data TO <any>.
DATA lo_obj TYPE REF TO object.
TRY.
    lo_obj = <any>.
    " system:     runtime error (a data reference is no object reference)
    " transpiled: accepted
    cl_abap_typedescr=>describe_by_object_ref( lo_obj ).
    " transpiled: TypeError in cl_abap_classdescr._construct - a JS error,
    "             no ABAP exception, the CATCH below does not run
  CATCH cx_root.
ENDTRY.
```

Two differences in one: the move is not refused, and the RTTI call on the
result fails outside ABAP's exception model. Either one alone would have shown
the mistake as an ABAP error.
