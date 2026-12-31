---
target: open-abap
title: 'runtime: arithmetic with a text operand answers a Float - `s = s / 1000` writes 7.5E-01 into the string, and the next comparison with an integer ends in CONVT_NO_NUMBER'
summary: '`lv = lv / 1000` with lv TYPE string holding `750` leaves `7.5000000000000000E-01` in lv: a c or string operand goes through the Float fallback of the operators, where the calculation type of a text operand is p; since a text that is no number raises in a comparison (#2349), `IF lv < 1` right after it ends in CONVT_NO_NUMBER - four ports of samples-controls answered HTTP 500 from the runtime bump on'
priority: high
state: filed
filed: https://github.com/abaplint/transpiler/pull/2392
first_seen: 2026-12-27
upstream: abaplint/transpiler
evidence:
  - 'measured 2026-12-27 with @abaplint/runtime 2.15.6: `divide( String `750`, Integer 1000 )` answers a Float and writes `7.5000000000000000E-01` into a string; `multiply( `4.2`, 1 )` writes `4.2000000000000002E+00`, `add( `4.2`, 1 )` writes `5.2000000000000002E+00`; a c field of length 3 answers the same as the string. `lt( `7.5E-01`, 1 )` throws CONVT_NO_NUMBER, `lt( `0.75`, 1 )` answers true'
  - 'abap2UI5/samples-controls nightly e2e of 2026-12-27: apps 022, 092, 235 and 557 answer HTTP 500 with CONVT_NO_NUMBER in `model_init`; the night before, with the runtime of the 2.15.1 lock, they passed. The ports now calculate in decfloat34'
  - 'not measured on a system: that the calculation type is p follows from the ABAP documentation (calculation type of a text-like operand)'
  - 'filed 2026-12-31 as abaplint/transpiler#2392: + - * / DIV MOD calculate a text operand in p; f, decfloat34 and int8 operands and ** unchanged'
---

# runtime: arithmetic with a text operand answers a Float

```abap
DATA weight TYPE string.
weight = `750`.
weight = weight / 1000.
" runtime 2.15.6: weight = `7.5000000000000000E-01`
IF weight < 1.          " runtime: CONVT_NO_NUMBER, not catchable
ENDIF.
```

`operators/divide.ts` (and add, minus, multiply) end in
`new Float().set( … )` for operands that have no branch of their own; a c or
string operand is one of them. The Float writes itself into a text in
scientific notation, which is right for a field of type f. The text is then no
number for a comparison with an i or p.

## Proposed change

A text operand (c, n, string) without an f or decfloat operand beside it takes
the branch of `Packed`: calculate on the decimal value, answer a `Packed`.

## Test

`DATA s TYPE string. s = '750'. s = s / 1000. IF s < 1. WRITE 'lt'. ENDIF.`
writes `lt`; `s` holds no exponent.

## How to file

An issue against abaplint/transpiler with the snippet, naming #2349 as the
change that made it visible.
