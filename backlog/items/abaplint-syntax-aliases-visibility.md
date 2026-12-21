---
target: abaplint
title: 'check_syntax does not report a private or protected ALIASES called from outside its class'
summary: 'lo->alias( ) where alias is declared in the PRIVATE or PROTECTED SECTION is refused on a system; check_syntax reports private methods, attributes, constants and (since #4990) types, not an alias - abap2UI5 keeps two gates for it alone'
priority: low
state: done
filed: https://github.com/abaplint/abaplint/pull/5126
first_seen: 2026-12-14
upstream: abaplint/abaplint
done: 2026-12-16
checked_upstream: 2026-12-16
evidence:
  - 'merged 2026-12-16 as abaplint/abaplint#5126'
  - 'probed 2026-11-29 with abaplint 2.120.125: a protected ALIASES called through a reference (lo->alias( )) from a test class or another class is not reported'
  - 'probed 2026-12-14 with @abaplint/cli 2.120.144, check_syntax only, v750: zcl_x with INTERFACES zif_x, ALIASES stop FOR zif_x~stop in the PROTECTED SECTION and ALIASES run FOR zif_x~run in the PRIVATE SECTION; a local test class of zcl_x without LOCAL FRIENDS calling lo->run( ) and lo->stop( ), and an unrelated global class zcl_y calling lo->run( ) - 0 issues. The same probe with a private TYPES is reported since 2.120.139 (#4990)'
  - 'PR abaplint/abaplint#5126 (2026-12-14): an alias in the PROTECTED or PRIVATE SECTION is checked with its own visibility for method calls (-> and =>) and attributes; 8 new tests, the 5 error cases fail without the change; full core suite 25003 passing'
  - 'abap2UI5 main: .github/scripts/member-visibility-gate.mjs and testclass-visibility-gate.mjs record ALIASES only since 2026-12-14 (docs/agents/decisions.md, "The visibility gates keep ALIASES only")'
  - 'released 2026-12-17 in @abaplint/core and @abaplint/cli 2.120.147 (git tag --contains of the merge commit)'
---

# A private or protected `ALIASES` called from outside its class

```abap
INTERFACE zif_x PUBLIC.
  METHODS run.
ENDINTERFACE.

CLASS zcl_x DEFINITION PUBLIC CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES zif_x.
  PRIVATE SECTION.
    ALIASES run FOR zif_x~run.
ENDCLASS.

CLASS zcl_y DEFINITION PUBLIC CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS m.
ENDCLASS.
CLASS zcl_y IMPLEMENTATION.
  METHOD m.
    DATA(lo) = NEW zcl_x( ).
    lo->run( ).                  " refused on a system, check_syntax silent
  ENDMETHOD.
ENDCLASS.
```

`check_syntax` reports the use of a private or protected method, attribute,
constant and - since abaplint/abaplint#4990 - type from outside its class,
and respects `FRIENDS` / `LOCAL FRIENDS` and subclasses. An alias declared
in the private or protected section is not checked: calling it through a
reference from another class, or from a local test class without `LOCAL
FRIENDS`, passes.

## Proposal

The same visibility check for an alias name reached through `ref->alias`
or `class=>alias` - the method call, and the alias of an attribute or event
where the interface component is one.

## Must not report

An alias of the public section; the interface component reached by its own
name (`lo->zif_x~run( )`, which the interface makes public); a call inside
the class or - for protected - a subclass; a friend.
