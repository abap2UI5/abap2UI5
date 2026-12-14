---
target: abaplint
title: 'Report a reference to an IMPORTING parameter that leaves its method'
summary: 'a method returns `REF #( <comp> )` where `<comp>` is a component of its IMPORTING parameter: the reference stays write-protected for the caller - MOVE_TO_LIT_NOTALLOWED_NODATA or CX_SY_DYN_CALL_ILLEGAL_TYPE on a system, green in abaplint and in the transpiled runtime'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5110
done: 2026-12-13
first_seen: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'abap-util/abap-pdf#14 (2026-12-10): `component_of( node TYPE any ) RETURNING REF TO data` assigns a component of `node` and returns `REF #( <component> )`; a caller filled sample values through it. On a consumer system on S/4HANA: CX_SY_DYN_CALL_ILLEGAL_TYPE "the actual parameter for VALUE is write-protected" in three unit tests, and no sample data in 13 tests of a consumer. abaplint green, transpiled green (runtime-importing-reference-write-protected)'
  - 'abap-util/technical-api#181 (2026-12-10): a private helper of the same shape, and a caller that wrote a message row through its result - runtime error MOVE_TO_LIT_NOTALLOWED_NODATA in a unit test on the same system'
  - 'probed 2026-12-10 against abaplint 2.120.125 with every default rule on (`abaplint -d`, 245 rules) on an isolated class with the helper and both kinds of write: no finding; control - 13 other rules reported on the same file'
  - 'both helpers still exist after the fixes, for the callers that only read: a rule that reports the helper reports two sites that are correct today (see "Not reported")'
  - 'filed 2026-12-13 as abaplint/abaplint#5110, rule importing_reference_escapes: RETURNING, EXPORTING and CHANGING parameters as the target, not attributes (with attributes 3 more findings in the ajson copies, private attributes read only), sources through ->, => and ->* not followed, IMPORTING by VALUE not reported; over 800 ABAP objects of 9 local repositories with dependencies 3 findings; 6 of 15 new tests fail without the rule, full core suite 20185'
  - 'abaplint/abaplint#5110 merged 2026-12-13 (4af8be9c4), not yet released (2.120.145 is the latest)'
---

# Report a reference to an IMPORTING parameter that leaves its method

## Motivation

```abap
METHODS component_of
  IMPORTING node          TYPE any
            name          TYPE string
  RETURNING VALUE(result) TYPE REF TO data.

METHOD component_of.
  ASSIGN COMPONENT name OF STRUCTURE node TO FIELD-SYMBOL(<component>).
  IF sy-subrc = 0.
    result = REF #( <component> ).
  ENDIF.
ENDMETHOD.

" a caller, months later
ASSIGN component_of( node = ls_data name = `CITY` )->* TO <value>.
<value> = `Berlin`.          " system: MOVE_TO_LIT_NOTALLOWED_NODATA
```

`node` is read-only inside the method, and a reference taken from it carries
that protection to wherever it goes - the caller's own variable being
writable does not help. The helper reads like a general accessor, the write
compiles, and a runtime without write protection runs it. For a parameter
passed by `VALUE( )` the same statement returns a reference to a local copy
that ends with the method.

## Proposal

A rule that reports `GET REFERENCE OF x INTO r` and `r = REF #( x )` when

- `x` is an IMPORTING parameter of the method, or a field symbol the method
  assigned from one (`ASSIGN param TO`, `ASSIGN COMPONENT ... OF STRUCTURE
  param TO`, `ASSIGN param-comp TO`, a row of an imported table), and
- `r` leaves the method: a RETURNING, EXPORTING or CHANGING parameter, or an
  attribute.

Message: the reference is write-protected for whoever receives it - return
the value, or take the data as CHANGING.

## Not reported

- A reference that stays in the method (a local variable, the row of a local
  parameter table for a dynamic call).
- CHANGING and EXPORTING parameters as the source.
- A source reached through an object reference (`io_obj->attr`): the attribute
  is not part of the parameter.
- A method documented as a read accessor is still reported - the rule cannot
  see who writes. Hence a severity of its own and a pseudo comment; the two
  helpers named in the evidence would carry it.

## Where

`packages/core/src/rules/` (a new rule; it needs the method's parameter
directions and the assignments of field symbols within one method body, no
cross-method flow). **Effort:** M.
