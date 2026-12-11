---
target: abaplint
title: 'check_syntax does not check member visibility in a function module or a program'
summary: 'a protected or private method or attribute of a class used from a function module or a report is refused on a system; check_syntax reports the same use from another class, not from FUGR or PROG code'
priority: medium
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/4982
first_seen: 2026-11-30
checked_upstream: 2026-11-30
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/connector-rfc, function module Z2UI5_FM_RFC_CONNECTOR: it calls `z2ui5_cl_ui5_http_handler=>_main( )` and names `z2ui5_cl_ui5_http_handler=>ty_s_http_req`/`ty_s_http_res`. abap2UI5 core 91cfbc0 (#3100) made `_main( )` and `ty_s_http_res` PROTECTED; check_syntax in connector-rfc stayed green, the function module no longer activated on a system. Fixed by making both public again (abap2UI5 #3127)'
  - 'probed 2026-11-30 with abaplint 2.120.127, check_syntax at v750: a class with a protected (and, separately, a private) CLASS-METHODS main, a protected CLASS-DATA and a protected TYPES; the same three uses from another class, a report and a function module. Reported: only the method call from the class ("Method "main" is protected and cannot be accessed"). Not reported: the method call and the attribute from the report and the function module. An unknown method (zcl_vis=>nope( )) is reported in all three, so the report and the function module are analysed'
  - 'gh search 2026-11-30 (repo:abaplint/abaplint "function module protected", "visibility function", "function group access"): nothing'
  - 'filed 2026-12-06 as abaplint/abaplint#4982 (methods, attributes, class-data and constants from a program, a form or a function module; TYPES stay with abaplint-syntax-private-types-access); a check_syntax build of the branch adds no finding across the 15 ecosystem repositories'
  - 'abaplint/abaplint#4982 merged 2026-12-10 (released in v2.120.143)'
---

# check_syntax does not check member visibility in a function module or a program

```abap
CLASS zcl_vis DEFINITION PUBLIC CREATE PUBLIC.
  PUBLIC SECTION.
  PROTECTED SECTION.
    CLASS-METHODS main RETURNING VALUE(result) TYPE string.
    CLASS-DATA gv_attr TYPE string.
ENDCLASS.
CLASS zcl_vis IMPLEMENTATION.
  METHOD main.
    result = `x`.
  ENDMETHOD.
ENDCLASS.
```

```abap
FUNCTION zvis_fm.
  DATA(lv) = zcl_vis=>main( ).      " refused on a system, check_syntax silent
  ev = zcl_vis=>gv_attr.            " refused on a system, check_syntax silent
ENDFUNCTION.
```

```abap
REPORT zvis_prog.
DATA(gv) = zcl_vis=>main( ).        " refused on a system, check_syntax silent
WRITE zcl_vis=>gv_attr.             " refused on a system, check_syntax silent
```

The same call from a method of another class is reported:

```
zcl_caller.clas.abap[8, 25] - Method "main" is protected and cannot be accessed (check_syntax)
```

Probed with abaplint 2.120.127, `check_syntax` at v750. The report and the
function module are analysed (`zcl_vis=>nope( )` is reported in both as
"Method "nope" not found"), only the visibility check is missing there. It
looks as if the check runs only where the calling scope is a class.

## Why it matters

A class that narrows a member it used to publish breaks every function
module and report that uses it, and nothing in CI says so. The case that
reached a system: an RFC-enabled function module in a separate repository
called a framework method that a refactoring made protected; that
repository's lint stayed green, the function module did not activate.

## Proposal

Apply the visibility check of method calls and attribute reads to every
scope, not only class scopes: outside a class (function module, FORM,
report, include of a function group) only public members are accessible,
except for a friend - and a function group or program cannot be one.

## Must not report

A public member; a protected or private member used inside its class, its
subclasses (protected) or a friend; a local class of the program or function
group that is itself the owner or a friend.

Related: `abaplint-syntax-private-types-access` (a private or protected
`TYPES` is not checked from anywhere, a class included).
