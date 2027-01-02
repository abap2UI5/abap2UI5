---
target: abaplint
title: 'Check the actual parameters of a dynamic method call whose class and method are literals'
summary: '`lv_class = `CL_X`. CALL METHOD (lv_class)=>(`METH`) EXPORTING p = lv_c10` for a formal typed string: the static call is a syntax error, the dynamic one CX_SY_DYN_CALL_ILLEGAL_TYPE on a system - abaplint knows the class and the method and could compare the types'
priority: high
state: filed
filed: https://github.com/abaplint/abaplint/pull/5081
checked_upstream: 2026-12-14
first_seen: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'abap-util/technical-api#181 (2026-12-10): three hash methods called CL_ABAP_MESSAGE_DIGEST / CL_ABAP_HMAC by name - class and method both literals - with the algorithm in a `c LENGTH 10` field for a formal typed `string`. On a consumer system on S/4HANA every call failed behind the CATCH cx_root around it (14 failing unit tests of a consumer); the sibling method with a `string` field passed. abaplint green, transpiled green (runtime-dynamic-call-parameter-type-unchecked)'
  - 'probed 2026-12-10 against abaplint 2.120.125 with every default rule on (`abaplint -d`, 245 rules) on an isolated class with `lv_c TYPE c LENGTH 10` and `take_string IMPORTING iv TYPE string`: the static call `take_string( lv_c )` is reported (check_syntax, "Method parameter type not compatible"); `CALL METHOD (''ZCL_PROBE'')=>(''TAKE_STRING'') EXPORTING iv = lv_c` only by no_dynamic_stuff, as every dynamic call is'
  - 'abaplint/abaplint#5081 opened 2026-12-11: rule dynamic_call_parameter_type, main merged; full core suite 19976 passing'
  - 'checked 2026-12-14: abaplint/abaplint#5081 (dynamic_call_parameter_type) still open'
  - '2026-12-31: reworked after the review, the check is in the rule now and 5_syntax is unchanged; 41 tests, waiting for the next review'
---

# Check the actual parameters of a dynamic call whose names are literals

## Motivation

```abap
DATA lv_class TYPE string.
DATA lv_alg   TYPE c LENGTH 10.

lv_class = `CL_ABAP_MESSAGE_DIGEST`.
CALL METHOD (lv_class)=>(`CALCULATE_HASH_FOR_RAW`)
  EXPORTING
    if_algorithm   = lv_alg          " the formal is TYPE string
    if_data        = val
  IMPORTING
    ef_hashxstring = result.
```

Portable code calls an API by name so that it compiles where the class is
missing. The names are still literals, the class is usually one abaplint has
(a dependency, or the project itself), and the parameter check of the static
call applies unchanged: a dynamic call does not convert its actual
parameters, it raises `CX_SY_DYN_CALL_ILLEGAL_TYPE`. Such calls sit in a
`CATCH cx_root` almost by definition, so the failure reads as "API not
available" and nothing reports it.

This is the method counterpart of `abaplint-call-parameter-type-conflict`
(function modules) and uses the name resolution of
`abaplint-dynamic-name-literal-unknown`.

## Proposal

For `CALL METHOD (c)=>(m)` and `CALL METHOD obj->(m)` where `c` and `m`
resolve to one literal each - written in place, a constant, or a local
variable with exactly one assignment of a literal in the method - and the
class is known: run the compatibility check of the static call
(abaplint/abaplint#4793) over the `EXPORTING` / `IMPORTING` / `CHANGING` /
`RECEIVING` actuals, and report a parameter name the method does not have.

## Not reported

- A class abaplint does not know, a name that is not a single literal.
- A `PARAMETER-TABLE` call.
- Generic formals, and literals where the static call accepts them.

## Where

`packages/core/src/abap/5_syntax/statements/call.ts` next to the static
parameter check, or a rule that reuses it. **Effort:** M.
