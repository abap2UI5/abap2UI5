---
target: abaplint
title: 'The 702 downport moves a line_exists( ) read ahead of the condition that guards it'
summary: 'IF a IS NOT INITIAL AND line_exists( itab[ ... ] ). - the READ TABLE is outlined in front of the IF and runs even when the guard is false'
priority: medium
state: done
done: 2026-12-08
filed: https://github.com/abaplint/abaplint/pull/5008
first_seen: 2026-11-29
checked_upstream: 2026-11-29
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/table-maintenance tm_001:694 and :2249 nest the line_exists( ) in an inner IF because of it'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same; for a plain table expression the downport nests the read inside IF <left conjuncts> already (see abap-agent-runtime, sql-console, admin-cockpit, whose workarounds for that case can go), not for line_exists( )'
  - 'filed 2026-12-08 as abaplint/abaplint#5008'
  - 'merged 2026-12-08 as abaplint/abaplint#5008'
---

# The 702 downport: `line_exists( )` behind a guard

```abap
IF lr_tab IS BOUND AND line_exists( lr_tab->*[ key = x ] ).
```

The `READ TABLE` for `line_exists( )` is placed before the `IF`, so it runs
with an unbound `lr_tab` - a dump the source never had. For a plain table
expression the downport already keeps the left operands of `AND` in front
(`IF <left>. READ ... ENDIF.`).

## Proposal

The same nesting for `line_exists( )` and `line_index( )`.
