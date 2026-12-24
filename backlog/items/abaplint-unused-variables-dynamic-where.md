---
target: abaplint
title: 'unused_variables reports a variable used only as a dynamic WHERE of DELETE on an internal table'
summary: 'DELETE <tab> WHERE (lv_clause). - lv_clause is reported as unused; sql-console keeps it in skipNames'
priority: low
state: done
filed: https://github.com/abaplint/abaplint/pull/5276
done: 2026-12-23
first_seen: 2026-11-29
checked_upstream: 2026-12-24
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/sql-console abaplint.jsonc:516, unused_variables skipNames lv_clause'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same: lv_clause still reported when it is used only in DELETE <tab> WHERE (lv_clause)'
  - 'probed 2026-12-22 with @abaplint/cli 2.120.151, a control finding firing: still reported, for DELETE <tab> WHERE (lv_clause) and for DELETE tab WHERE (lv_clause) on a typed table, when the variable is declared inline'
  - 'abaplint/abaplint#5276 (opened 2026-12-22): the syntax check reads the data object in WHERE / USING KEY / COMPARING / TRANSPORTING / WITH KEY (name) of DELETE, MODIFY, INSERT, APPEND and READ TABLE; 13 forms were reported before. Still reported, measured with the same probe: PERFORM (name) IN PROGRAM, IMPORT (name), EXPORT (name) and ASSIGN struc-(name)'
  - 'abaplint/abaplint#5276 and its follow-up abaplint/abaplint#5295 (PERFORM, IMPORT, EXPORT with its short form, ASSIGN CASTING, struct-(name)) merged and released in 2.120.153 (2026-12-23). Still reported: tab[ (name) = ... ], GROUP BY (name), CONNECTION (name) and ASSIGN LOCAL COPY OF INITIAL (name)'
  - 'follow-ups of 2026-12-23 and 2026-12-24, all merged: abaplint/abaplint#5306 (list, screen, OLE and other statements), abaplint/abaplint#5307 (host variables in SQL), abaplint/abaplint#5313 (tab[ (name) = ... ]), abaplint/abaplint#5314 (MERGE)'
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
