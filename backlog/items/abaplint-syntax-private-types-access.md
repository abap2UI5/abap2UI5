---
target: abaplint
title: 'check_syntax does not report the use of a private TYPES of another class'
summary: 'lcl_other=>ty_private used outside its class (and without a FRIENDS relation) is refused on a system; abaplint reports private methods, attributes and constants since, not types - abap2UI5 keeps two gates for it'
priority: low
state: done
done: 2026-12-09
filed: https://github.com/abaplint/abaplint/pull/4990
first_seen: 2026-11-29
checked_upstream: 2026-12-09
upstream: abaplint/abaplint
evidence:
  - 'probed 2026-11-29 with abaplint 2.120.125 and abaplint main 126de9d: a private or protected method, attribute, constant and class-data used from a test class or another class is reported ("... is protected and cannot be accessed"), LOCAL FRIENDS is respected; a private TYPES used the same way is not reported'
  - 'abap2UI5 main, .github/scripts/testclass-visibility-gate.mjs and member-visibility-gate.mjs: both can be narrowed to TYPES (ALIASES not probed)'
  - 'probed 2026-11-29 with abaplint 2.120.125: a protected ALIASES called through a reference (lo->alias( )) from a test class or another class is not reported either. abap2UI5 narrowed both gates the same day to TYPES and ALIASES'
  - 'abap-util/technical-api#148: a user''s pull (2026-11-30) refused the test classes of zabaputil_cl_util_context with "Access to private type "TY_T_FM_PARAM" is not allowed" and "Compilation was canceled" - the private type in the RETURNING of a test-class method, `METHODS interface RETURNING VALUE(result) TYPE zabaputil_cl_util_context=>ty_t_fm_param.`, and `CLASS zabaputil_cl_util_context DEFINITION LOCAL FRIENDS ltcl_fm_wrappers.` after that definition: the friendship does not reach the definition it follows. Fixed with `CLASS ltcl_fm_wrappers DEFINITION DEFERRED.` and the LOCAL FRIENDS before the definition. Green in abaplint and in abap2UI5''s testclass-visibility-gate.mjs (run against that repository the same day), which reads uses in the implementation, not in the signature of the definition'
  - 'filed 2026-12-07 as abaplint/abaplint#4990 (class=>type of another class, private and protected, through the existing member visibility with friends and subclasses; interface types, ALIASES and code outside a class are not checked, and LOCAL FRIENDS counts wherever it is declared, so the measured test-class shape is not reported yet). Every check_syntax finding of a main build and a branch build compared over the 15 ecosystem repositories and abaplint/deps: none added'
  - 'abaplint/abaplint#4990 merged 2026-12-09 (971054f5), first release with it: v2.120.139'
---

# A private `TYPES` used from outside its class

```abap
CLASS lcl_a DEFINITION.
  PRIVATE SECTION.
    TYPES ty_secret TYPE string.
ENDCLASS.

DATA x TYPE lcl_a=>ty_secret.        " refused on a system, check_syntax silent
```

`check_syntax` reports the use of a private or protected method, attribute
and constant from outside, and respects `FRIENDS` / `LOCAL FRIENDS`. A type
declared in the private or protected section is not checked.

## Proposal

The same visibility check when a type is named with `class=>type` or
`intf=>type` - in `TYPE`, `TYPE TABLE OF`, `TYPE REF TO`, `VALUE`, `CONV`
and the other places a type name is read.

## Must not report

A type of the public section; a type used inside its class or its
subclasses (protected); a friend.

## Where the friendship is declared matters

The case that reached a system (2026-11-30) was a test class, and the
friendship was there - just after the definition that names the type:

```abap
CLASS ltcl_x DEFINITION FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.
  PRIVATE SECTION.
    METHODS interface RETURNING VALUE(result) TYPE zcl_a=>ty_private.  " refused
ENDCLASS.

CLASS zcl_a DEFINITION LOCAL FRIENDS ltcl_x.   " too late for the line above

" activates:
CLASS ltcl_x DEFINITION DEFERRED.
CLASS zcl_a DEFINITION LOCAL FRIENDS ltcl_x.
CLASS ltcl_x DEFINITION FOR TESTING ...
```

`LOCAL FRIENDS` takes effect from the statement on. So a check that
respects friendship has to take its position into account: a private type in
a friend's **definition** is allowed only when the friendship is declared
before it (with `DEFINITION DEFERRED`), and in its implementation either way.
