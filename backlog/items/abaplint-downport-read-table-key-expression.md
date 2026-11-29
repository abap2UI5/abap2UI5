---
target: abaplint
title: 'The 702 downport does not lower READ TABLE ... WITH TABLE KEY k = <expression>'
summary: 'READ TABLE itab WITH TABLE KEY k = to_upper( x ) ... is left as it is and is a parser error at 702 - the downport handles a WITH KEY operand, not a WITH TABLE KEY one'
priority: low
state: open
first_seen: 2026-11-29
checked_upstream: 2026-11-29
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/admin-cockpit wire:2201 writes the key into a variable first'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same: the statement stays and gives a parser error at v702'
---

# The 702 downport: an expression in `WITH TABLE KEY`

```abap
READ TABLE mt_conn WITH TABLE KEY name = to_upper( lv_name ) INTO DATA(ls).
```

is not lowered; at v702 it is a parser error. The same in `WITH KEY` is
outlined into a helper variable.

## Proposal

The same outlining for `WITH TABLE KEY`.
