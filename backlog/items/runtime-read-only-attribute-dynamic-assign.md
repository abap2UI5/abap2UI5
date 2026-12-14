---
target: open-abap
title: 'runtime: a dynamic ASSIGN of a READ-ONLY attribute from outside its class gives a writable field symbol'
summary: 'ASSIGN (''LO->MV_RO'') TO <fs> from outside the class of a READ-ONLY attribute is write-protected on a system (a write ends in MOVE_TO_LIT_NOTALLOWED_NODATA), transpiled the write goes through - code that writes object attributes by name is green transpiled and dumps on a system'
priority: medium
state: filed
filed: https://github.com/abaplint/transpiler/pull/2345
first_seen: 2026-11-30
checked_upstream: 2026-12-14
upstream: abaplint/transpiler
evidence:
  - 'abap2UI5-addons/abap-cloud-gui#115 (2026-12-10): a superclass that restores the public attributes of the object by name (`ASSIGN me->(name)`) ended on a consumer system on S/4HANA in MOVE_TO_LIT_NOTALLOWED_NODATA for a READ-ONLY attribute of a subclass; the transpiled suite was green'
  - 'abap2UI5 z2ui5_cl_ui5_srv_model=>check_attri_read_only (#3129, 2026-11-30): the model write-back asks RTTI for READ-ONLY attributes to avoid that write; the transpiled build cannot show what happens without the guard, because the write goes through'
  - 'split 2026-12-14 from the item core-rtti-attribute-read-only, which keeps the RTTI flag; abaplint/transpiler#2353 emits is_read_only into the class metadata, which a runtime check of the write could use - nothing in the runtime protects the field symbol today (not measured again after #2353)'
  - 'filed 2026-12-14 as a second commit in abaplint/transpiler#2345: the transpiler passes the calling class to the runtime ASSIGN, the runtime checks is_read_only from the #2353 metadata; writable in the class, its subclasses and friends; static => and interface attributes not covered; 10 new tests, 4 fail without the change, the full suite keeps its baseline (only the Postgres tests fail)'
---

# runtime: a `READ-ONLY` attribute is writable through a dynamic `ASSIGN`

```abap
CLASS lcl DEFINITION.
  PUBLIC SECTION.
    DATA mv_ro TYPE string READ-ONLY.
ENDCLASS.

DATA(lo) = NEW lcl( ).
ASSIGN ('LO->MV_RO') TO FIELD-SYMBOL(<fs>).
<fs> = `changed`.
" system:     MOVE_TO_LIT_NOTALLOWED_NODATA, not catchable
" transpiled: lo->mv_ro is `changed`
```

Outside its class a `READ-ONLY` attribute can be read, not written. A dynamic
`ASSIGN` of it gives a write-protected field symbol on a system; the runtime
hands out a writable one.

## Proposal

Mark the field symbol of such an `ASSIGN` write-protected when the
assignment happens outside the class of the attribute, as
abaplint/transpiler#2345 proposes for data of an `IMPORTING` parameter.

## Not changed

Inside the class of the attribute the field symbol stays writable.
