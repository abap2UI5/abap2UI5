---
target: open-abap
title: 'runtime: RTTI leaves abap_attrdescr-is_read_only empty, and a READ-ONLY attribute is writable from outside'
summary: 'cl_abap_objectdescr=>attributes never fills is_read_only, and a dynamic ASSIGN of a READ-ONLY public attribute from outside its class yields a writable field symbol - code that guards the write (a system ends it with MOVE_TO_LIT_NOTALLOWED_NODATA) cannot be tested in the transpiled build'
priority: medium
state: open
first_seen: 2026-11-30
checked_upstream: 2026-12-12
upstream: open-abap/open-abap-core
evidence:
  - 'read 2026-11-30 in open-abap-core 370c4b5, src/rtti/cl_abap_objectdescr.clas.abap add_attributes: is_interface, is_constant and is_class are set from the kernel metadata, is_read_only is not (it is never written in the class)'
  - 'abap2UI5 2026-11-30, z2ui5_cl_ui5_srv_model=>check_attri_read_only (#3129): asks the app''s RTTI for READ-ONLY attributes so the model write-back traces an edit instead of writing through a write-protected field symbol (MOVE_TO_LIT_NOTALLOWED_NODATA on a system, not catchable). Its unit test read_only_traced returns early when the runtime answers is_read_only = space - the transpiled suite cannot exercise the guard'
  - 'abap2UI5-addons/abap-cloud-gui#115 (2026-12-10): a superclass that restores the public attributes of the object by name (`ASSIGN me->(name)`) ended on a consumer system on S/4HANA in MOVE_TO_LIT_NOTALLOWED_NODATA for a READ-ONLY attribute of a subclass; green transpiled. The fix skips what RTTI marks is_read_only - a guard the transpiled suite cannot exercise, as in abap-util/abap-pdf#14'
  - 'checked 2026-12-11: the transpiler emits no read-only flag for attributes (buildAttributes), so open-abap-core cannot fill is_read_only; the transpiler change comes first, then a one-line follow-up in add_attributes'
  - 'abaplint/transpiler#2353 (opened 2026-12-11): the transpiler writes is_read_only into the ATTRIBUTES metadata of classes, interfaces and INTF~ATTR entries; 8 tests, all failed before. Open: open-abap-core add_attributes has to read it (one line like is_class), and reads the flags of inherited attributes from the wrong entry'
  - 'abaplint/transpiler#2353: the maintainer asked for an abaplint meta instead of reading the tokens; abaplint/abaplint#5086 (IdentifierMeta.AttributeReadOnly) merged 2026-12-12, not in a release yet (latest 2.120.144) - #2353 switches to it after the next release'
  - 'abaplint/transpiler#2353 merged 2026-12-12 (is_read_only from IdentifierMeta.AttributeReadOnly, abaplint 2.120.145): the class metadata carries the flag from the next transpiler release on; left is open-abap-core cl_abap_objectdescr add_attributes copying it into abap_attrdescr-is_read_only'
---

# runtime: `is_read_only` of an attribute is never filled

```abap
CLASS lcl DEFINITION.
  PUBLIC SECTION.
    DATA mv_ro TYPE string READ-ONLY.
ENDCLASS.

DATA(lo) = CAST cl_abap_classdescr( cl_abap_typedescr=>describe_by_object_ref( NEW lcl( ) ) ).
" system:     lo->attributes[ name = 'MV_RO' ]-is_read_only = 'X'
" transpiled: space
```

`add_attributes` in `cl_abap_objectdescr` copies `is_constant` and `is_class`
from the kernel's `ATTRIBUTES` metadata, not `is_read_only`. The transpiler
would have to emit the flag into that metadata as well.

The write side behaves differently too: on a system a dynamic
`ASSIGN ('LO->MV_RO') TO <fs>` from outside the class gives a write-protected
field symbol (a write is `MOVE_TO_LIT_NOTALLOWED_NODATA`); transpiled it is
writable. Both together mean a framework that guards such writes cannot test
the guard in the transpiled build.
