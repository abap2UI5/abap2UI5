---
target: abaplint
title: 'The 702 downport of THROW RESUMABLE, THROW SHORTDUMP and THROW with MESSAGE does not parse'
summary: 'COND and SWITCH: "THROW RESUMABLE cx( )" becomes "RAISE EXCEPTION NEW RESUMABLE cx( )", SHORTDUMP the same, and a MESSAGE stays inside the parentheses of NEW'
priority: low
state: open
first_seen: 2026-12-31
checked_upstream: 2026-12-31
upstream: abaplint/abaplint
evidence:
  - 'measured 2026-12-31 with the rule downport at v702 on abaplint main after 2.120.158 (with #5458), for COND'
  - 'upstream search for downport and THROW on 2026-12-31 without a match'
---

# 702 downport: the additions of `THROW`

```abap
lv_text = COND string( WHEN lv_a = `A` THEN `B` ELSE THROW RESUMABLE cx_sy_zerodivide( ) ).
lv_text = COND string( WHEN lv_a = `A` THEN `B` ELSE THROW SHORTDUMP cx_sy_zerodivide( ) ).
lv_text = COND string( WHEN lv_a = `A` THEN `B` ELSE THROW cx_sy_zerodivide( MESSAGE e001(00) ) ).
```

**Actual:** `RAISE EXCEPTION NEW RESUMABLE cx_sy_zerodivide( ).`,
`RAISE EXCEPTION NEW SHORTDUMP ...` and
`RAISE EXCEPTION NEW cx_sy_zerodivide( MESSAGE e001(00) ).` - none of them parses.
**Expected:** `RAISE RESUMABLE EXCEPTION ...`, and `RAISE EXCEPTION TYPE ...
MESSAGE ...` for the message. `RAISE SHORTDUMP` does not exist on 7.02, so that
case is better reported without a fix.

**Where:** `packages/core/src/rules/downport.ts`, `outlineThrow( )`.

**Must not change.** A plain `THROW cx( ... )`.
