---
target: abaplint
title: 'The 702 downport drops the call or the NEW that is the positional argument of NEW #( ... ) and passes its named arguments instead'
summary: 'x = NEW #( m( a = 1 b = 2 ) ) becomes CREATE OBJECT x EXPORTING a = 1 b = 2. and x = NEW #( NEW zcl( p = me ) ) becomes CREATE OBJECT x EXPORTING p = me. - the second activates and builds the wrong object; omit_parameter_name asks for exactly this form since 2.120.144'
priority: high
state: done
first_seen: 2026-12-12
upstream: abaplint/abaplint
filed: https://github.com/abaplint/abaplint/pull/5145
checked_upstream: 2026-12-16
done: 2026-12-16
evidence:
  - 'filed 2026-12-16 as abaplint/abaplint#5145 on main e50e07705: newParameters took the ParameterListS of a nested call (findFirstExpression), now findDirectExpression - NEW #( NEW lcl( parent = me ) ) becomes temp1 plus CREATE OBJECT lo_child EXPORTING PARENT = temp1; 5 new tests, 3 fail without it (2 guards pass), core suite 20991 passing'
  - 'an addon repository, 2026-12-12: the move to @abaplint/cli 2.120.144 made omit_parameter_name report NEW calls with the name of their only parameter; its quick fix turned NEW #( parent = obj->get_container( row = 1 column = 1 ) ) into NEW #( obj->get_container( row = 1 column = 1 ) ), and the 7.02 gate (abaplint --fix with the downport rule, then check_syntax at v702) reported constructor parameter "ROW" does not exist - the downported line was CREATE OBJECT mo_x EXPORTING row = 1 column = 1. The same for NEW #( NEW zcl_container( container_name = ''CC'' ) ) in a test class'
  - 'probed 2026-12-12 with abaplint 2.120.144, syntax v702, rule downport, one class with METHODS constructor IMPORTING parent TYPE REF TO zcl_repro OPTIONAL and METHODS get IMPORTING row TYPE i column TYPE i RETURNING VALUE(result) TYPE REF TO zcl_repro: lo_child = NEW #( get( row = 1 column = 2 ) ). became CREATE OBJECT lo_child EXPORTING row = 1 column = 2. and lo_child = NEW #( NEW zcl_repro( parent = me ) ). became CREATE OBJECT lo_child EXPORTING parent = me. - the first fails check_syntax, the second passes it and creates an object with parent = me instead of a new zcl_repro'
  - 'worked around in the addon by assigning the argument to a variable first (DATA(lo_top) = obj->get_container( ... ). mo_x = NEW #( lo_top ).), which both omit_parameter_name and the downport accept'
  - 'merged 2026-12-16 as abaplint/abaplint#5145, in no release yet (latest 2.120.146)'
  - 'released 2026-12-17 in @abaplint/core and @abaplint/cli 2.120.147 (git tag --contains of the merge commit)'
---

# The 702 downport: the positional argument of `NEW #( ... )` is lost

```abap
CLASS zcl_repro DEFINITION PUBLIC CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS constructor IMPORTING parent TYPE REF TO zcl_repro OPTIONAL.
    METHODS get IMPORTING row TYPE i column TYPE i
                RETURNING VALUE(result) TYPE REF TO zcl_repro.
    METHODS run.
ENDCLASS.

CLASS zcl_repro IMPLEMENTATION.
  METHOD constructor.
  ENDMETHOD.
  METHOD get.
    result = me.
  ENDMETHOD.
  METHOD run.
    DATA lo_child TYPE REF TO zcl_repro.
    lo_child = NEW #( get( row = 1 column = 2 ) ).
    lo_child = NEW #( NEW zcl_repro( parent = me ) ).
  ENDMETHOD.
ENDCLASS.
```

`abaplint --fix` with `downport` at `v702` writes:

```abap
    CREATE OBJECT lo_child EXPORTING row = 1 column = 2.
    CREATE OBJECT lo_child EXPORTING parent = me.
```

The positional argument of the outer `NEW` is a method call or a `NEW` with
named arguments of its own, and the downport takes those inner arguments as
the outer constructor's. The first line at least fails `check_syntax`
(`constructor parameter "ROW" does not exist`). The second activates: it
passes `me` as `parent` instead of a new `zcl_repro`, silently.

It matters more since 2.120.144: `omit_parameter_name` now reports
`NEW #( parent = ... )` when `parent` is the only parameter, and its quick fix
writes exactly the positional form above.

## Proposal

When the single argument of `NEW` has no parameter name, resolve the
constructor's one importing (or preferred) parameter and write
`EXPORTING <name> = <argument>` with the argument as a whole - lowering a
nested call or `NEW` into a temporary first, the way other operand positions
are handled.

## Must not change

`NEW #( p = x )` with a name; `NEW #( x )` where `x` is a plain variable,
literal or field symbol, which the downport already gets right.
