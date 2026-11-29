---
target: abaplint
title: 'check_syntax does not report the use of a private TYPES of another class'
summary: 'lcl_other=>ty_private used outside its class (and without a FRIENDS relation) is refused on a system; abaplint reports private methods, attributes and constants since, not types - abap2UI5 keeps two gates for it'
priority: low
state: open
first_seen: 2026-11-29
checked_upstream: 2026-11-29
upstream: abaplint/abaplint
evidence:
  - 'probed 2026-11-29 with abaplint 2.120.125 and abaplint main 126de9d: a private or protected method, attribute, constant and class-data used from a test class or another class is reported ("... is protected and cannot be accessed"), LOCAL FRIENDS is respected; a private TYPES used the same way is not reported'
  - 'abap2UI5 main, .github/scripts/testclass-visibility-gate.mjs and member-visibility-gate.mjs: both can be narrowed to TYPES (ALIASES not probed)'
  - 'probed 2026-11-29 with abaplint 2.120.125: a protected ALIASES called through a reference (lo->alias( )) from a test class or another class is not reported either. abap2UI5 narrowed both gates the same day to TYPES and ALIASES'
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
