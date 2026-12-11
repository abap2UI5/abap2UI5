---
target: open-abap
title: 'ASSIGN (name) with a -> path across an interface-typed reference finds attributes of the implementing class - a system does not'
summary: '`ASSIGN (''LO->MI_APP->MV_STRING'')` where MI_APP is `TYPE REF TO` an interface and MV_STRING a public attribute of the implementing class: the runtime resolves the hop against the JS object and assigns the attribute; a system resolved it against the interface and left the field symbol unassigned, so a path walk that is green in a transpiled test fails on a system'
priority: medium
state: done
done: 2026-12-10
filed: https://github.com/abaplint/transpiler/pull/2327
first_seen: 2026-12-08
checked_upstream: 2026-12-11
upstream: abaplint/transpiler
evidence:
  - 'abap2UI5#3179 (2026-12-08): four ABAP Unit tests of abap2UI5 failed on a real SAP system (A4H25) and passed in `npm run unit` - INTERFACE_REF_FOLLOWED, REFRESH_FINDS_LATE_OBJ, SEARCH_REFRESHES_LATE_OBJ, INTERFACE_AND_OBJ_TABLE. z2ui5_cl_ui5_srv_model=>attri_get_val_ref built `MO_APP->MI_APP->MV_STRING` with MI_APP typed as the interface z2ui5_if_app and assigned it dynamically. The fix walks the path hop by hop through a `REF TO object`, which the system resolves against the dynamic class'
  - 'measured 2026-12-08 with @abaplint/runtime 2.15.0 and open-abap-core main (5875fae): an interface with one attribute, a class implementing it with a public `mv_string`, a holder with `mi_app TYPE REF TO` the interface - `ASSIGN (''LO->MI_APP->MV_STRING'') TO <fs>` gives an assigned field symbol with the class attribute''s value'
  - 'abaplint/transpiler#2327 merged 2026-12-10, released in @abaplint/runtime 2.15.1'
---

# ASSIGN (name) across an interface-typed reference

```abap
INTERFACE zif_probe PUBLIC.
  DATA mv_intf TYPE string.
ENDINTERFACE.

CLASS zcl_probe_impl DEFINITION PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_probe.
    DATA mv_string TYPE string VALUE `class attr`.
ENDCLASS.

" in a class with  DATA mi_app TYPE REF TO zif_probe.
lo->mi_app = NEW zcl_probe_impl( ).
ASSIGN ('LO->MI_APP->MV_STRING') TO <fs>.
" transpiled: <fs> is assigned, value `class attr`
" system:     <fs> is not assigned
```

The runtime follows `->` through the JS object the reference points to, so
every public attribute of the dynamic class is reachable. On the system the
hop after an interface-typed reference only found the interface's members;
the same name through a `REF TO object` (`ASSIGN ('LO_OBJ->MV_STRING')`) was
found. The failing tests and the fix are in abap2UI5#3179.
abaplint/transpiler#2327 measured the rule on an A4H system: through an
interface-typed reference a dynamic name reaches only that interface's
components (`ATTR` means `INTF~ATTR`); references typed with a class or
`OBJECT` use the dynamic type. It also fixes the reverse difference: the
short name of the interface's own attribute returned 4 in the runtime.

## The change

When a dynamic `ASSIGN (name)` follows `->` through a reference whose static
type is an interface, look the next component up in that interface (its own
attributes and aliases), not in the object's class - and leave the field
symbol unassigned, `sy-subrc = 4`, when it is not there.
