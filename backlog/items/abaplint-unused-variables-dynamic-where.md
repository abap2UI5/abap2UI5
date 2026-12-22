---
target: abaplint
title: 'unused_variables reports a variable used only as a dynamic WHERE of DELETE on an internal table'
summary: 'DELETE <tab> WHERE (lv_clause). - lv_clause is reported as unused; sql-console keeps it in skipNames'
priority: low
state: open
first_seen: 2026-11-29
checked_upstream: 2026-12-22
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/sql-console abaplint.jsonc:516, unused_variables skipNames lv_clause'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same: lv_clause still reported when it is used only in DELETE <tab> WHERE (lv_clause)'
  - 'probed 2026-12-22 with @abaplint/cli 2.120.151, a control finding firing: still reported, for DELETE <tab> WHERE (lv_clause) and for DELETE tab WHERE (lv_clause) on a typed table, when the variable is declared inline'
---

# `unused_variables` and a dynamic `WHERE`

```abap
DATA(lv_clause) = |name = '{ lv_name }'|.
DELETE <tab> WHERE (lv_clause).
```

`lv_clause` is read by the statement; `unused_variables` reports it as
unused.

## Proposal

Count a dynamic `WHERE ( ... )` of `DELETE`/`LOOP`/`MODIFY` on an internal
table as a read of the variable.
