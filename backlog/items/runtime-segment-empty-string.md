---
target: open-abap
title: 'segment( ) on an empty string returns an empty string - ABAP raises CX_SY_STRG_PAR_VAL'
summary: '`segment( val = `` index = 1 sep = ` ` )` raises CX_SY_STRG_PAR_VAL in a system ("There is no result for INDEX = 1"); `segment( )` of @abaplint/runtime splits the empty string into one empty segment and returns it, so a test over that path passes where the system dumps'
priority: medium
state: done
done: 2026-12-08
filed: https://github.com/abaplint/transpiler/pull/2326
checked_upstream: 2026-12-08
first_seen: 2026-12-07
upstream: abaplint/transpiler
evidence:
  - 'a user''s system (2026-12-07, release 816): z2ui5_cl_cockpit_desk of abap2UI5-addons/app-admin-cockpit dumped on its first rendering - CX_SY_STRG_PAR_VAL, "Function SEGMENT: There is no result for INDEX = 1" - in load_list at `segment( val = ls_problem-ticket index = 1 sep = ` ` )` for a reported problem without a ticket. Fixed in `504e419` with a head_of( ) that uses SPLIT'
  - 'read 2026-12-07 in @abaplint/runtime 2.14.41 `build/src/builtin/segment.js`: it raises only for index 0, an empty separator or an index above `val.split(sep).length`; `"".split(" ")` is `[""]`, so index 1 returns `""` - checked with node'
---

# segment( ) on an empty string

```abap
DATA(lv_head) = segment( val = `` index = 1 sep = ` ` ).
" system:  CX_SY_STRG_PAR_VAL - Function 'SEGMENT': There is no result for INDEX = 1
" runtime: lv_head = ``
```

ABAP finds no segment in an empty string, so every index raises. The runtime
splits with JavaScript's `split`, which gives one empty element for an empty
input, and returns it. A test of the empty case passes on the runtime and
would dump in a system - the one test that could have caught the cockpit's
dump would have been green.

## The change

In `segment( )`, raise `CX_SY_STRG_PAR_VAL` when `val` is empty, before the
split.
