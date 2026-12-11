---
target: abaplint
title: 'check_syntax accepts LIKE REF TO a field symbol typed c, n, x or p without length - and the downport writes it'
summary: 'a field symbol TYPE c (n, x, p) has a generic length; DATA temp LIKE REF TO <c> is refused on a system, check_syntax is silent, and the 702 downport writes exactly that for REF #( <c> ) - the other generic types (any, data, clike, tables) are reported since #4786'
priority: low
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4981
first_seen: 2026-11-29
checked_upstream: 2026-11-29
upstream: abaplint/abaplint
evidence:
  - 'probed 2026-11-29 with abaplint 2.120.125 and abaplint main 126de9d: for 66 declarations LIKE / LIKE LINE OF / LIKE REF TO a generically typed field symbol, check_syntax at v702 reports 54; the 12 it misses are field symbols TYPE c, n, x and p, and the downport writes DATA temp1 LIKE REF TO <c> for them'
  - 'abap2UI5 main until 2026-12-11, node/setup/downport-fix.mjs check-generic-like: the gate stayed for these four types only; src had no such field symbol'
  - 'abap2UI5 2026-11-29: check-generic-like narrowed to field symbols TYPE c, n, x and p - the other 54 shapes are left to the check_syntax of the downport run'
  - 'filed 2026-12-06 as abaplint/abaplint#4981, with the 702 downport declaring the temporary TYPE REF TO data; a check_syntax build of the branch adds no finding across the 15 ecosystem repositories'
  - 'merged 2026-12-06 as abaplint/abaplint#4981'
  - 'released: measured 2026-12-11, check_syntax at v702 over a class with all four shapes (DATA LIKE REF TO <c>, DATA LIKE <n>, FIELD-SYMBOLS LIKE <x>, DATA LIKE REF TO <p>) - abaplint 2.120.125 reports 0, 2.120.142 reports 4; abap2UI5 dropped check-generic-like with the 2.120.142 pin'
---

# `LIKE REF TO` a field symbol typed `c`, `n`, `x` or `p`

```abap
FIELD-SYMBOLS <c> TYPE c.            " generic: the length is open
DATA lr LIKE REF TO <c>.             " refused on a system, check_syntax silent
```

`TYPE c`, `n`, `x` and `p` without a length are generic types. Since #4786
`check_syntax` reports `LIKE` a generic field symbol for `any`, `data`,
`clike`, the table kinds and the like - not for these four. The 7.02 downport
of `REF #( <c> )` writes `DATA temp1 LIKE REF TO <c>`, which a system does
not activate.

## Proposal

Treat `c`, `n`, `x` and `p` without length as generic in the same check, and
let the downport write `TYPE REF TO data` for them, as it does for the other
generic types.
