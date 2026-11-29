---
target: abaplint
title: 'The 702 downport does not lower DELETE itab[ ... ]-comp WHERE ...'
summary: 'DELETE lt_rows[ 1 ]-t_items WHERE ... is left as it is and does not parse at 702'
priority: low
state: open
first_seen: 2026-11-29
checked_upstream: 2026-11-29
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5/samples-controls app_115:328 reads the row into a field symbol first'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same'
---

# The 702 downport: `DELETE` on a table component of a table expression

```abap
DELETE mt_rows[ 1 ]-t_items WHERE done = abap_true.
```

is not lowered. Outlining the row (`READ TABLE ... ASSIGNING <row>`) and
`DELETE <row>-t_items WHERE ...` is the 7.02 form.
