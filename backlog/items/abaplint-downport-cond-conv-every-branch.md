---
target: abaplint
title: 'The 702 downport of CONV / CAST around a COND evaluates every branch'
summary: 'CONV t( COND #( WHEN a THEN x( ) ELSE y( ) ) ) is lowered so that the expressions of all branches run, not only the chosen one - a silent change of behaviour when a branch has a side effect or fails'
priority: high
state: open
first_seen: 2026-11-29
checked_upstream: 2026-11-29
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/abap-cloud-gui writes the COND into a helper variable before the CONV/CAST at alv:4240, textedit:482, list:878, :1144, :1173, salv_nodes:70, gui:287 - each with a comment that the downport runs every branch'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same: the shape is still lowered that way'
---

# The 702 downport: `CONV` / `CAST` of a `COND`

```abap
lv = CONV string( COND #( WHEN lo IS BOUND THEN lo->get( ) ELSE `none` ) ).
```

`COND` evaluates only the branch whose condition holds. Wrapped in `CONV` or
`CAST`, the downport's lowering computes the expressions of every branch -
here `lo->get( )` runs on an unbound reference. The result compiles, so
nothing reports it.

## Proposal

Lower the inner `COND` to its `IF`/`ELSEIF` form first and apply the
conversion to the one result, as for a `COND` that stands alone.
