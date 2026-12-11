---
target: abaplint
title: 'range_row_values: judge the built-in constant SPACE like the literal '' '''
summary: '`VALUE ty_range( ( sign = space option = space low = … ) )` - the system warns that " " is not a permitted value for SIGN and OPTION, the rule reports `'' ''` and an empty literal but skips `space`; abaplint 2.120.125 reports nothing'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5054
done: 2026-12-11
first_seen: 2026-12-09
checked_upstream: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'a user''s system (2026-12-09), the test classes of the master of this repository''s vendored context class: four warnings, " " is not a permitted value for component "SIGN" / "OPTION" in a selection structure, on two test rows written `( sign = space option = space low = … )` - tests that a row without sign and option is taken as I EQ. That repository has `range_row_values` on (abaplint 2.120.125); its lint, rename run and transpiled unit tests were green. Leaving the two components out is refused by the rule (Specification SIGN is missing), which is how `space` got there. Fixed by passing the blank through a local variable'
  - 'probed 2026-12-09 against abaplint 2.120.125, only `range_row_values` on, syntax v757: in one method, rows with `sign = '' '' option = '' ''`, `sign = `` option = ``` and `sign = ''i''` are reported (5 findings); the row with `sign = space option = space` before them is not'
  - 'fix filed 2026-12-10 as abaplint/abaplint#5054: SIGN and OPTION given as the built-in constant space (resolved to the built-in, as the whole value) are judged like the literal '' '', in a row, the VALUE header and a single range row; a variable or constant of the program and space in LOW/HIGH stay silent; 4 new tests, 3 fail without the change, the full core suite passes (19648)'
  - 'abaplint/abaplint#5054 merged 2026-12-10 (after v2.120.141)'
  - 'measured 2026-12-11: the same row `( sign = space option = space low = `A` )`, only `range_row_values` on, syntax v750 - abaplint 2.120.125 reports nothing, 2.120.142 reports " " for SIGN and for OPTION (2 findings); released in 2.120.142 (abaplint/abaplint#5054)'
---

# range_row_values: judge the built-in constant SPACE like the literal ' '

```abap
TYPES: BEGIN OF ty_s_range,
         sign   TYPE c LENGTH 1,
         option TYPE c LENGTH 2,
         low    TYPE string,
         high   TYPE string,
       END OF ty_s_range,
       ty_t_range TYPE STANDARD TABLE OF ty_s_range WITH EMPTY KEY.

DATA lt TYPE ty_t_range.
lt = VALUE #( ( sign = space option = space low = `a` ) ).
" system: " " is not a permitted value for component "SIGN" in a selection structure.
" system: " " is not a permitted value for component "OPTION" in a selection structure.
" abaplint: nothing

lt = VALUE #( ( sign = ' ' option = ' ' low = `b` ) ).
" abaplint: " " is not a permitted value for SIGN, expected I E (range_row_values)
```

`range_row_values` (abaplint/abaplint#4415) judges literals only - its
documentation says so: *a value from a variable, constant or expression is
not*. `space` is a constant to abaplint, so the row passes. The syntax check
of the system knows the value of `space` and judges it exactly like `' '`.

The gap is not theoretical, and the rule itself leads into it: a test that
wants a row **without** sign and option (to check that it is defaulted to
I EQ) cannot leave the two components out, because the rule then reports
*Specification SIGN is missing*. `sign = space option = space` is the
obvious way to satisfy it - and the one the system warns about.

**Proposal.** `range_row_values` takes the built-in constant `space` (any
case) as the literal `' '` when it is the whole value of `SIGN` or `OPTION`,
in a row and in the header of the `VALUE`, and reports it with the message it
gives for `' '`.

**Not reported.** A local variable or a constant of the program, a method
call, a string template or any other expression - the system does not judge
them either, and passing a blank through a variable is the way out a test
has. A `space` outside SIGN and OPTION (`low = space`).

**Where.** `range_row_values`. **Effort:** S.

**Source.** The test classes of a vendored utility class, a user's system
(2026-12-09).
