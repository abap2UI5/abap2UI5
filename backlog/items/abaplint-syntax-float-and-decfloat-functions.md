---
target: abaplint
title: 'check_syntax: sin( ) or cos( ) inside round( ) - "Illegal combination of mathematical functions"'
summary: '`x = lv_i + round( val = lc_radius * sin( lv_angle ) dec = 0 )` with lv_angle TYPE f does not activate - "Illegal combination of mathematical functions": a function of binary floats and a function of decimal floats in one arithmetic expression; abaplint reports nothing, and the transpiled runtime computes it'
priority: medium
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4980
first_seen: 2026-12-01
upstream: abaplint/abaplint
evidence:
  - 'a user''s pull of abap2UI5-addons/abap-cloud-gui (2026-12-01) did not activate the class that draws its pie chart: "Illegal combination of mathematical functions." for `DATA(lv_x1) = lv_cx + round( val = lc_radius * sin( lv_angle ) dec = 0 ).`, lv_angle TYPE f, lc_radius and lv_cx TYPE i. The line had passed the repository''s abaplint v750, ABAP Cloud and 7.02 gates and the transpiled unit tests of the class. Fixed in abap2UI5-addons/abap-cloud-gui#106 by computing `lc_radius * sin( lv_angle )` into a TYPE f variable in a statement of its own and rounding that'
  - 'probed 2026-12-01 against abaplint 2.120.125, every rule on from `abaplint --default` (245 rules), syntax v758, one isolated class with `result = lv_cx + round( val = lc_radius * sin( angle ) dec = 0 ).` and a control finding firing in the same class (`"lv_nothere" not found, Target (check_syntax)`): no finding of check_syntax or any other rule about the expression'
  - 'filed 2026-12-06 as abaplint/abaplint#4980; a check_syntax build of the branch reports only the four refused lines in the history of abap-cloud-gui across the 15 ecosystem repositories'
  - 'merged 2026-12-06 as abaplint/abaplint#4980'
---

# check_syntax: a float function and a decfloat function in one expression

```abap
CONSTANTS lc_radius TYPE i VALUE 110.
DATA lv_cx    TYPE i VALUE 118.
DATA lv_angle TYPE f.
DATA lv_x     TYPE i.

lv_x = lv_cx + round( val = lc_radius * sin( lv_angle ) dec = 0 ).
" system: Illegal combination of mathematical functions.
```

`sin( )`, `cos( )`, `tan( )`, `sqrt( )`, `exp( )`, `log( )` and the other
floating point functions calculate with binary floats (`f`); `round( )` and
`rescale( )` are functions of decimal floats (`decfloat34`). An arithmetic
expression has one calculation type, and the compiler refuses an expression
that holds a function of each family. The class does not activate. abaplint
accepts the line, and so does the transpiled runtime, which has no calculation
type to disagree about.

What activates - the float part in a statement of its own:

```abap
DATA lv_dx TYPE f.
lv_dx = lc_radius * sin( lv_angle ).
lv_x = lv_cx + round( val = lv_dx dec = 0 ).
```

**Proposal.** In `check_syntax`, report an arithmetic expression that contains
a call of a floating point function (`acos asin atan cos sin tan cosh sinh tanh
exp log log10 sqrt`) and a call of a decimal float function (`round rescale`),
at any nesting depth of the same expression - the argument of one inside the
other included.

**Not reported.** The two families in separate statements; one family alone
(`round( val = lv_dec dec = 2 )`, `sqrt( lv_f ) * sin( lv_f )`); the general
numeric functions (`abs sign ceil floor trunc frac ipow nmax nmin`), which take
their type from the argument. Whether a functional method call between the two
separates them (`round( val = lo->get( sin( x ) ) dec = 0 )`) was not tried on
a system - leave it out of the first cut.

**Where.** `check_syntax`, the type of an arithmetic expression (the source of
an assignment, an inline declaration, an actual parameter). **Effort:** M.

**Source.** abap2UI5-addons/abap-cloud-gui, a user's pull on a system
(2026-12-01).
