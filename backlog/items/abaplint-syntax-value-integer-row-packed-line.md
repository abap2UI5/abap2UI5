---
target: abaplint
title: 'check_syntax: an integer literal as the row of a table with a packed line type'
summary: 'VALUE ty_t_value( ( 35 ) ) with ty_t_value a table of p LENGTH 16 DECIMALS 2 - the system refuses "The type I of 35 is not compatible with the line type P(16.2)" (an error); abaplint accepts it'
priority: medium
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4975
first_seen: 2026-12-01
upstream: abaplint/abaplint
evidence:
  - 'one pull of a downstream app repository into a consumer system (2026-12-01): "The type "I" of "35" is not compatible with the line type "P(16.2)" of "TY_T_VALUE"" (error, compilation canceled) on VALUE zcl_x=>ty_t_value( ( 35 ) ( 9 ) ) in a test class, three statements; also through VALUE #( ( 30 ) ( 10 ) ) into a component of that type. Fixed with ( CONV ty_value( 35 ) )'
  - 'probed 2026-12-01 against abaplint 2.120.127, every rule on from `abaplint --default`, open-abap-core as dependency, syntax v757, an isolated project with control findings firing (inline_packed_computation, no_public_attributes): TYPES ty_value TYPE p LENGTH 16 DECIMALS 2, ty_t_value a table of it, result = VALUE ty_t_value( ( 35 ) ( 9 ) ) - no finding'
  - 'filed 2026-12-06 as abaplint/abaplint#4975; a check_syntax build of the branch reports the eight refused rows in abap-cloud-gui src/01/z2ui5_cl_cgui_chart.clas.testclasses.abap (lines 83-131) and nothing else across the 15 ecosystem repositories'
  - 'merged 2026-12-06 as abaplint/abaplint#4975'
---

# check_syntax: an integer literal as the row of a table with a packed line type

```abap
TYPES ty_value   TYPE p LENGTH 16 DECIMALS 2.
TYPES ty_t_value TYPE STANDARD TABLE OF ty_value WITH EMPTY KEY.

DATA(lt_value) = VALUE ty_t_value( ( 35 ) ( 9 ) ).          " system: type I not compatible with P(16.2)
DATA(lt_ok)    = VALUE ty_t_value( ( CONV #( 35 ) ) ).       " fine
```

For a table with an elementary line type, a row `( dobj )` of `VALUE` is
checked for compatibility with the line type, not just convertibility as an
assignment would be. An integer literal is of type `i`; with a packed line
type the statement does not activate. abaplint treats the row like an
assignment and accepts it. Tests are where this shape lives (expected values
written as literals), so the class activates everywhere except its test
include - which is still a failed pull.

**Proposal.** In `check_syntax`, report a row `( operand )` of `VALUE` for a
table with an elementary line type when the operand's type is not compatible
with the line type - at least for a literal of another type (`i` into `p`,
`f`, `decfloat`; a text literal into a numeric line).

**Not reported.** A row whose operand has the line type; `CONV #( )` in the
row; a structured line type (`( comp = 35 )` is an assignment per component,
converted).

**Where.** `check_syntax`. **Effort:** S. The exact rule of the kernel
(compatible vs. convertible per type pair) needs a probe on a system before
the implementation.

**Source.** A consumer system, one pull of a downstream app repository.
