---
target: abaplint
title: 'The 702 downport of SWITCH with LET gives a statement that does not parse'
summary: 'SWITCH string( LET x = ... IN a WHEN ... ) is outlined with the LET part left in front of CASE - "LET lv_x = lv_a INCASE lv_a." - so the downported source does not activate'
priority: medium
state: open
first_seen: 2026-12-30
checked_upstream: 2026-12-30
upstream: abaplint/abaplint
evidence:
  - 'found 2026-12-30 while writing the tests of abaplint/abaplint#5405, reproduced with the rule downport at v702 on main after 2.120.156; upstream search for downport, LET and SWITCH without a match'
---

# The 702 downport of `SWITCH` with `LET`

```abap
DATA lv_a TYPE string.
DATA lv_text TYPE string.
lv_text = SWITCH string( LET lv_x = lv_a IN lv_a WHEN `A` THEN lv_x ).
```

**Actual:**

```abap
DATA(lv_x) = lv_a.
DATA temp1 TYPE string.
LET lv_x = lv_a INCASE lv_a.
  WHEN `A`.
    temp1 = lv_x.
ENDCASE.
lv_text = temp1.
```

**Expected:** the same without the `LET` part, `CASE lv_a.`

**Where:** `packages/core/src/rules/downport.ts`, `outlineSwitch( )`. The loop
over the children of the `SwitchBody` copies the `Let` expression as it stands.
The declarations in front of it use the first source of the body for every
`LET` variable, so a second variable would get the value of the first;
`outlineLet( )`, used for `COND`, handles both.
