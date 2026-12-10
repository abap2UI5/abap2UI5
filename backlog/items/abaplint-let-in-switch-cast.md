---
target: abaplint
title: 'syntax and transpiler: LET in SWITCH and CAST - the LET variables are unknown, the transpiler throws "Let todo"'
summary: 'SWITCH #( LET x = ... IN ... ) and CAST #( LET x = ... IN ... ) are valid ABAP; the abaplint syntax check does not declare the LET variables there and reports them as not found, and the transpiler stops with "Let todo"'
priority: low
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/5029
first_seen: 2026-12-09
checked_upstream: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'found 2026-12-09 in abaplint/transpiler: packages/transpiler/src/expressions/switch_body.ts throws "Let todo"; the transpiler test for LET in CAST failed in check_syntax first, so the core gap came out before the transpiler one'
  - 'abaplint/abaplint#5029 (2026-12-09): switch_body.ts and cast.ts in 5_syntax run Let.runSyntax and pop the scope; 5 new tests fail before and pass after, 19566 passing, lint clean'
  - 'transpiler branch oblomov-dev/fork-transpiler let-cast-switch (90edbcf1, 2026-12-09, PR not opened - it needs #5029 in a released core): CAST and SWITCH emit the LET code inside an async block; 3 new tests fail before ("Let todo") and pass after against the patched core'
  - 'abaplint/abaplint#5029 merged 2026-12-09 (09040f4d), after v2.120.139 - the transpiler PR waits for the next core release'
  - 'released in @abaplint/core 2.120.140 (2026-12-09); the transpiler pins 2.120.137, abaplint/transpiler#2339 (larshp, open) moves it to 2.120.140 - the transpiler PR follows that'
  - 'abaplint/abaplint#5029 merged 2026-12-09 and released in @abaplint/core 2.120.141; the transpiler part filed 2026-12-10 as abaplint/transpiler#2343 (let-cast-switch with main merged): the 3 new tests fail without the change and pass with it, the only failures of the full suite are the 202 database tests in both runs, lint clean'
  - 'abaplint/transpiler#2343 merged 2026-12-10 - with #5029 both parts are upstream'
---

# LET in SWITCH and CAST

```abap
DATA(lv_text) = SWITCH string( LET x = 1 IN x WHEN 1 THEN `one` ELSE `other` ).
DATA(lo_obj) = CAST zcl_y( LET r = get( ) IN r ).
" system:     `one` / the cast object
" abaplint:   "x" not found
" transpiled: "Let todo"
```

## The change

Core: run the LET syntax in SWITCH and CAST (#5029). Transpiler: emit
the LET assignments before the result, once a core with #5029 is pinned.
