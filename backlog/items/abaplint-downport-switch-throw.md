---
target: abaplint
title: 'The 702 downport of SWITCH with THROW gives a statement that does not parse'
summary: 'a THROW result of SWITCH is written as the value of an assignment, "temp1 = THROW cx_sy_zerodivide( )." - COND writes RAISE EXCEPTION'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5458
done: 2026-12-31
first_seen: 2026-12-31
checked_upstream: 2026-12-31
upstream: abaplint/abaplint
evidence:
  - 'found 2026-12-31 while writing the tests of abaplint/abaplint#5457'
  - 'merged 2026-12-31 as abaplint/abaplint#5458: SWITCH and COND share outlineThrow( )'
---

# 702 downport: `SWITCH` with `THROW`

```abap
lv_text = SWITCH string( lv_a WHEN `A` THEN `B` ELSE THROW cx_sy_zerodivide( ) ).
```

**Before:** `temp1 = THROW cx_sy_zerodivide( ).` under `WHEN OTHERS`.
**Now:** the exception is raised there, as `COND` does it.
