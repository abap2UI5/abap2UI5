---
target: abaplint
title: 'check_syntax: SELECT * ... INTO TABLE @itab where the line of itab is not compatible with the database table'
summary: 'SELECT * FROM ztab INTO TABLE @lt_row with lt_row a table of INCLUDE TYPE ztab plus a column of its own - "The types for the database table and work area (or internal table) are not compatible"; abaplint reports nothing'
priority: medium
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4983
first_seen: 2026-11-30
checked_upstream: 2026-11-30
upstream: abaplint/abaplint
evidence:
  - 'a user''s pull of a downstream addon (2026-11-30): two sample classes did not activate - "The types for the database table and work area (or internal table) "MT_TABLE" are not compatible." for `SELECT * FROM <dbtab> INTO TABLE @mt_table UP TO 5 ROWS`, the line type of mt_table being `INCLUDE TYPE <dbtab>` plus `selkz TYPE abap_bool`. INTO CORRESPONDING FIELDS OF TABLE fixed it'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: the shape above with a DDIC table of the probe - no finding'
  - 'searched abaplint/abaplint issues 2026-11-30 for "INTO TABLE not compatible work area" and "select into incompatible": only the two tracking issues (#4873, #4878) and the closed #2902 (the position of INTO in the 702 downport) - nothing on this check'
  - 'filed 2026-12-06 as abaplint/abaplint#4983 (strict SELECT * from one database table with a deep column into a target line with a different number of columns); a check_syntax build of the branch reports the two refused statements in the history of ui-toolkit and adds no finding across the 15 ecosystem repositories'
  - 'merged 2026-12-06 as abaplint/abaplint#4983'
---

# check_syntax: SELECT * INTO TABLE into an incompatible line type

```abap
TYPES BEGIN OF ty_s_row.
INCLUDE TYPE ztab.
TYPES selkz TYPE abap_bool.                 " a column of the app, behind those of the table
TYPES END OF ty_s_row.
DATA mt_table TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.

SELECT * FROM ztab INTO TABLE @mt_table.    " system: the types ... are not compatible
SELECT * FROM ztab INTO CORRESPONDING FIELDS OF TABLE @mt_table.   " fine
```

`SELECT * ... INTO TABLE` (and `INTO wa`) without `CORRESPONDING FIELDS`
needs a target whose line is compatible with the result set - for `*` over
one table, the table's line. In strict mode a longer flat line is refused
too, and a deep one (a string column) never fits. The sibling check for the
other direction - a work area too short for `INSERT`/`MODIFY dbtab FROM` -
is `check_syntax` since #4389.

**Proposal.** In `check_syntax`, for `SELECT *` from one database table (no
join, no dynamic FROM) `INTO [TABLE]` without `CORRESPONDING FIELDS`: report
a target whose line type has components the table does not have, or lacks
one it has, or differs in a type - unless the target is the table's own type
or a type defined `TYPE ztab` / `LIKE ztab`.

**Not reported.** `INTO CORRESPONDING FIELDS OF`, an inline `@DATA( )`
target, a field list other than `*`, a dynamic FROM (the table is not known),
a target typed with the table itself.

**Where.** `check_syntax`, SELECT. **Effort:** M.

**Source.** A downstream addon, a user's pull on a system (2026-11-30).
