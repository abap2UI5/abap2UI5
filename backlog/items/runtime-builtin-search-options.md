---
target: open-abap
title: 'runtime: contains( ) with off/len/case/occ, find( ) with len or regex+off, shift_right( ) with places/circular throw todo'
summary: 'the built-in string functions of the transpiled runtime stop with a "todo" error on parameters the ABAP system accepts - contains( ) ignores off, len, case and occ, find( ) rejects len and regex with off, shift_right( ) supports only sub'
priority: low
state: done
done: 2026-12-09
filed: https://github.com/abaplint/transpiler/pull/2338
first_seen: 2026-12-09
checked_upstream: 2026-12-09
upstream: abaplint/transpiler
evidence:
  - 'found 2026-12-09 by reading packages/runtime/src/builtin/contains.ts, find.ts and shift_right.ts on transpiler main - each throws a todo error on the parameters named in the title'
  - 'abaplint/transpiler#2338 (2026-12-09): contains( ) handles off/len (CX_SY_RANGE_OUT_OF_BOUNDS out of range), case and occ, find( ) handles len and regex with off, shift_right( ) handles places and circular; 9 new tests fail before (todo errors) and pass after, 202 failures are the baseline (Postgres not running), lint clean. Results were compared with the ABAP keyword documentation, not measured on a system'
  - 'abaplint/transpiler#2338 merged 2026-12-09 (b682b603)'
---

# runtime: search options of the built-in string functions

```abap
DATA(lv_hit) = contains( val = `Hello` sub = `hello` case = abap_false ).
DATA(lv_pos) = find( val = `abcabc` sub = `c` off = 1 len = 3 ).
DATA(lv_rot) = shift_right( val = `abcd` circular = 1 ).
" system:     abap_true / 2 / `dabc`
" transpiled: "todo" error
```

## The change

Implement the remaining parameters in the runtime built-ins, with the
range check the system raises as CX_SY_RANGE_OUT_OF_BOUNDS.
