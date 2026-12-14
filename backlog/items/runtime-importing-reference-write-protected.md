---
target: open-abap
title: 'runtime: a reference or field symbol into an IMPORTING parameter is writable - a system keeps it write-protected'
summary: 'a helper assigns a component of its IMPORTING parameter and returns a reference to it; the caller writes through it. Transpiled the write lands in the caller''s structure; a system ends in MOVE_TO_LIT_NOTALLOWED_NODATA, or raises CX_SY_DYN_CALL_ILLEGAL_TYPE when the field is passed on as a CHANGING parameter'
priority: high
state: filed
filed: https://github.com/abaplint/transpiler/pull/2345
first_seen: 2026-12-10
checked_upstream: 2026-12-11
upstream: abaplint/transpiler
evidence:
  - 'abap-util/abap-pdf#14 (2026-12-10): on a consumer system on S/4HANA three unit tests of a form class failed with CX_SY_DYN_CALL_ILLEGAL_TYPE "the actual parameter for VALUE is write-protected", and every preview of a form editor built on it had no sample data (13 more failing tests, one GETWA_NOT_ASSIGNED) - a method filled sample values through the reference a helper returned for a component of its IMPORTING parameter. Green in the transpiled unit run'
  - 'abap-util/technical-api#181 (2026-12-10): the same shape one repository further - a row filled through such a reference ended a unit test on the same system with the runtime error MOVE_TO_LIT_NOTALLOWED_NODATA. Green transpiled'
  - 'measured 2026-12-10 with @abaplint/runtime 2.14.41 and open-abap-core 73e0289: both forms of the example below run without an error, and the caller''s structure holds the written value afterwards'
  - 'fix filed 2026-12-11 as abaplint/transpiler#2345: a read-only flag on field symbols and data references derived from an IMPORTING parameter passed by reference (ASSIGN, ASSIGN COMPONENT, GET REFERENCE, REF #( ), copies, dereference); set/clear end in MOVE_TO_LIT_NOTALLOWED_NODATA, a protected CHANGING actual raises CX_SY_DYN_CALL_ILLEGAL_TYPE; not yet: component writes through it (`<s>-a = 1`), table statements, LOOP/READ ASSIGNING on an IMPORTING table, dynamic ASSIGN by the parameter name; 22 tests, 14 fail without the change, same failure set in the full suite and in the open-abap-core unit run'
---

# A reference into an IMPORTING parameter is writable in the runtime

```abap
CLASS-METHODS comp_ref
  IMPORTING is_data   TYPE any
  RETURNING VALUE(rr) TYPE REF TO data.
CLASS-METHODS set_value
  CHANGING value TYPE any.

METHOD comp_ref.
  FIELD-SYMBOLS <comp> TYPE any.
  ASSIGN COMPONENT 'A' OF STRUCTURE is_data TO <comp>.
  GET REFERENCE OF <comp> INTO rr.
ENDMETHOD.

" the caller - ls is its own, writable structure
lr = comp_ref( ls ).
ASSIGN lr->* TO <v>.

<v> = 5.
" transpiled: ls-a = 5
" system:     runtime error MOVE_TO_LIT_NOTALLOWED_NODATA

set_value( CHANGING value = <v> ).
" transpiled: ls-a = 7
" system:     CX_SY_DYN_CALL_ILLEGAL_TYPE - the actual parameter for VALUE is write-protected
```

An IMPORTING parameter passed by reference is read-only inside its method, and
the kernel carries that protection along with every field symbol and data
reference derived from it - also after the method has returned, and although
the caller's own variable is writable. The runtime has no such protection, so
the helper "works" as a setter in every transpiled test and fails on the first
system. Both cases above were found by users, not by CI.

`runtime-read-only-attribute-dynamic-assign` is the same gap for a `READ-ONLY`
attribute assigned dynamically from outside its class.

## The change

Carry a read-only mark on a field symbol or data reference that is assigned
from an IMPORTING parameter passed by reference (directly, by `ASSIGN
COMPONENT`, by `GET REFERENCE OF` / `REF #( )`, and from a field symbol or
reference that already carries it), and end a write through it the way the
runtime ends other runtime errors (`MOVE_TO_LIT_NOTALLOWED_NODATA`); passing it
as a `CHANGING` or `EXPORTING`-receiving actual raises
`CX_SY_DYN_CALL_ILLEGAL_TYPE`.

What the change must NOT touch: an IMPORTING parameter passed by `VALUE( )`
(a local copy, writable), CHANGING and EXPORTING parameters, and reads through
the reference - the helpers that return such a reference for reading are
correct ABAP and frequent.
