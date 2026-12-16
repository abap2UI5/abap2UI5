---
target: open-abap
title: 'core: RTTI leaves abap_attrdescr-is_read_only empty'
summary: 'cl_abap_objectdescr=>attributes never fills is_read_only, so code that asks RTTI for READ-ONLY attributes before a dynamic write (a system ends that write with MOVE_TO_LIT_NOTALLOWED_NODATA) cannot be tested in the transpiled build; the transpiler emits the flag since abaplint/transpiler#2353, add_attributes does not copy it'
priority: medium
state: done
filed: https://github.com/open-abap/open-abap-core/pull/1397
first_seen: 2026-11-30
checked_upstream: 2026-12-14
upstream: open-abap/open-abap-core
done: 2026-12-16
evidence:
  - 'PR open-abap/open-abap-core#1397 (2026-12-14): add_attributes copies is_read_only; needs a transpiler release after 2.15.2 that contains abaplint/transpiler#2353 - verified with a CLI built from transpiler main (ef36edda), the new test fails with the released 2.15.2'
  - 'measured 2026-12-14 with open-abap-core df18c48 and @abaplint/runtime 2.15.2: is_read_only of a READ-ONLY attribute of a global class is space; add_attributes still copies is_class only'
  - 'read 2026-11-30 in open-abap-core 370c4b5, src/rtti/cl_abap_objectdescr.clas.abap add_attributes: is_interface, is_constant and is_class are set from the kernel metadata, is_read_only is not (it is never written in the class)'
  - 'abap2UI5 2026-11-30, z2ui5_cl_ui5_srv_model=>check_attri_read_only (#3129): asks the app''s RTTI for READ-ONLY attributes so the model write-back traces an edit instead of writing through a write-protected field symbol (MOVE_TO_LIT_NOTALLOWED_NODATA on a system, not catchable). Its unit test read_only_traced returns early when the runtime answers is_read_only = space - the transpiled suite cannot exercise the guard'
  - 'abap2UI5-addons/abap-cloud-gui#115 (2026-12-10): a superclass that restores the public attributes of the object by name (`ASSIGN me->(name)`) ended on a consumer system on S/4HANA in MOVE_TO_LIT_NOTALLOWED_NODATA for a READ-ONLY attribute of a subclass; green transpiled. The fix skips what RTTI marks is_read_only - a guard the transpiled suite cannot exercise, as in abap-util/abap-pdf#14'
  - 'checked 2026-12-11: the transpiler emits no read-only flag for attributes (buildAttributes), so open-abap-core cannot fill is_read_only; the transpiler change comes first, then a one-line follow-up in add_attributes'
  - 'abaplint/transpiler#2353 (opened 2026-12-11): the transpiler writes is_read_only into the ATTRIBUTES metadata of classes, interfaces and INTF~ATTR entries; 8 tests, all failed before. Open: open-abap-core add_attributes has to read it (one line like is_class), and reads the flags of inherited attributes from the wrong entry'
  - 'abaplint/transpiler#2353: the maintainer asked for an abaplint meta instead of reading the tokens; abaplint/abaplint#5086 (IdentifierMeta.AttributeReadOnly) merged 2026-12-12, not in a release yet (latest 2.120.144) - #2353 switches to it after the next release'
  - 'abaplint/transpiler#2353 merged 2026-12-12 (is_read_only from IdentifierMeta.AttributeReadOnly, abaplint 2.120.145): the class metadata carries the flag from the next transpiler release on; left is open-abap-core cl_abap_objectdescr add_attributes copying it into abap_attrdescr-is_read_only'
  - 'split 2026-12-14: the write side (a dynamic ASSIGN of a READ-ONLY attribute from outside is writable) is the transpiler runtime item runtime-read-only-attribute-dynamic-assign; this item keeps the RTTI flag'
  - 'read 2026-12-14 in open-abap-core a64d0f8, add_attributes: is_read_only is still not copied. The remark of 2026-12-11 that inherited attributes are read from the wrong entry does not hold: allAttributes is the same object as p_object.ATTRIBUTES, the inherited entries are merged into it and read from there (the merge writes into the class metadata, a side effect, not a wrong flag)'
  - 'the transpiler with #2353 is not released yet (latest 2.15.2, published before the merge); add_attributes can copy the flag now, it falls back to space where the metadata has none, a test that expects X needs the release'
  - 'merged 2026-12-16 15:08 as open-abap/open-abap-core#1397'
---

# core: `is_read_only` of an attribute is never filled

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
writes the flag into that metadata since abaplint/transpiler#2353; one line
next to `is_class` copies it.

The write side - a dynamic `ASSIGN` of the attribute from outside its class
is writable when transpiled - is `runtime-read-only-attribute-dynamic-assign`.
