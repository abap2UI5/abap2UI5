---
target: open-abap
title: 'WHERE on a component whose name starts with NOT is negated'
summary: 'LOOP AT t WHERE notif = p and DELETE t WHERE note = p take the first letters of the component for the operator NOT - the condition is inverted, silently: the wrong rows are read or deleted'
priority: high
state: done
filed: https://github.com/abaplint/transpiler/pull/2390
done: 2026-12-31
first_seen: 2026-12-26
upstream: abaplint/transpiler
evidence:
  - 'a downstream app avoids WHERE on a field of that name for this reason'
  - 'reproduced 2026-12-26 with transpiler-cli 2.15.6, 2.14.41 and 2.14.35: the emitted condition is `!abap.compare.eq(I.notif, p)`'
  - 'the upstream tracker was not searched (not reachable from the session that found it) - search before filing'
  - 'merged 2026-12-31 as abaplint/transpiler#2390, reproduced on main before it'
---

# `WHERE notif = p` is negated

```abap
TYPES: BEGIN OF ty_d,
         notif TYPE string,
       END OF ty_d.
DATA t TYPE STANDARD TABLE OF ty_d WITH DEFAULT KEY.  " rows '1' and '2'
DATA d TYPE ty_d.

LOOP AT t INTO d WHERE notif = '1'.   " expected row '1', gets row '2'
ENDLOOP.
DELETE t WHERE notif = '1'.           " deletes every row but '1'
```

**Cause:** `packages/transpiler/src/expressions/component_compare.ts` tests
`concat.startsWith("NOT")`, which holds for `NOTIF = ...` as well. The tests
with `IS INITIAL`, `IS BOUND` and `IS ASSIGNED` below it have the same form.

**Proposal:** look at the first token, not at the first letters. Check
`compare.ts`, `cond.ts` and the SQL condition for the same pattern.

## Must not change

`WHERE NOT notif = '1'` and `WHERE notif IS NOT INITIAL` stay negated.
