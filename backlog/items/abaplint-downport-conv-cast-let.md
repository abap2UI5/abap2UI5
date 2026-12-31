---
target: abaplint
title: 'The 702 downport of CONV and CAST with LET'
summary: 'CONV string( LET x = a IN x ) becomes "temp1 = LET x = a IN x.", which does not parse; CAST drops the LET, so x is not defined'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5462
done: 2026-12-31
first_seen: 2026-12-31
checked_upstream: 2026-12-31
upstream: abaplint/abaplint
evidence:
  - 'found 2026-12-31 with the rule downport at v702 on abaplint main after 2.120.158'
  - 'filed 2026-12-31 as abaplint/abaplint#5462, approved: both use outlineLet( ); 3 new tests, all fail before'
  - 'merged 2026-12-31 as abaplint/abaplint#5462'
---

# 702 downport: `CONV` and `CAST` with `LET`

```abap
lv_text = CONV string( LET lv_x = lv_a IN lv_x && `1` ).
lx_root = CAST cx_root( LET lo_x = lo_obj IN lo_x ).
```

**Actual:** `temp1 = LET lv_x = lv_a IN lv_x && ...` and `temp1 ?= lo_x.` without
a declaration of `lo_x`.
**Expected:** the `LET` variables are declared and filled in front of the
assignment, as for `COND`, `SWITCH`, `REDUCE` and `VALUE`.
