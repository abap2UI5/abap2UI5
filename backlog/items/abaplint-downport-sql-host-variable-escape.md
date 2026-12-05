---
target: abaplint
title: 'The 702 downport drops @ from an Open SQL host variable - a variable named like a column then compares the column with itself'
summary: 'WHERE id = @id becomes WHERE id = id on 7.02, which compares the column with itself and selects every row - silently'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/4944
done: 2026-12-05
first_seen: 2026-11-29
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/admin-cockpit setup:444, alert:426, rec:253, session:3293 rename the host variables (lv_id instead of id) because of it'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same'
  - 'abaplint/abaplint#4944 opened 2026-12-05: a host variable named like a column of the statement tables is outlined into a variable of its own (DATA(temp1) = id. ... WHERE id = @temp1); a void table has no columns to compare with'
  - 'abaplint/abaplint#4944 merged 2026-12-05; no release carries it yet'
---

# The 702 downport: `@` before a host variable

```abap
SELECT * FROM ztab WHERE id = @id INTO TABLE @DATA(rows).
```

The downport removes `@` for 7.02. When the variable has the name of a
column, `WHERE id = id` compares the column with itself: every row matches.
It compiles and passes every check.

## Proposal

Before removing `@`, check whether the host variable's name is also a column
of a table in the `FROM`; if so, report it ("cannot downport, host variable
named like a column") instead of writing a different statement.
