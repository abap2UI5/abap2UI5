---
target: open-abap
title: 'sqrt( ) and the other float functions cut a decfloat34 to its integer part'
summary: 'sqrt( v ) with v TYPE decfloat34 = 7.5 gives sqrt( 7 ), silently - exp, log, sin, cos and the rest carry the same branch'
priority: high
state: filed
filed: https://github.com/abaplint/transpiler/pull/2391
first_seen: 2026-12-26
upstream: abaplint/transpiler
evidence:
  - 'a downstream app computes on TYPE f for this reason; without that two of its unit tests fail'
  - 'reproduced 2026-12-26 with @abaplint/runtime 2.15.6 and 2.14.41; an integer value hides it'
  - 'the upstream tracker was not searched (not reachable from the session that found it) - search before filing'
  - 'filed 2026-12-31 as abaplint/transpiler#2391: sqrt, exp, log, log10 and sign; sin, cos and the other trigonometric functions refuse a decfloat argument in check_syntax, so they are not affected'
---

# `sqrt( )` of a decfloat34

```abap
DATA v TYPE decfloat34.
DATA w TYPE decfloat34.
v = '7.5'.
w = sqrt( v ).   " expected 2.7386..., gets 2.6457... = sqrt( 7 )
w = exp( v ).    " the same: exp( 7 )
```

**Cause:** `packages/runtime/src/builtin/sqrt.ts` and its siblings call
`parseFloat(input.val.get().toString())`. `DecFloat34.get()` returns the text
with a decimal comma (`7,5`), where `parseFloat` stops.

**Proposal:** use the parser of `packages/runtime/src/operators/_parse.ts`,
which has a branch for `DecFloat34`, in all float functions.

## Must not change

Arguments of type `f`, `i`, packed and text.
