---
target: abaplint
title: 'The 702 downport does not lower READ TABLE ... WITH TABLE KEY k = <expression>'
summary: 'READ TABLE itab WITH TABLE KEY k = to_upper( x ) ... is left as it is and is a parser error at 702 - and so is WITH KEY k = to_upper( condense( x ) ) (2.120.139), which broke a repository''s downport for two days'
priority: medium
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/5035
first_seen: 2026-11-29
checked_upstream: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/admin-cockpit wire:2201 writes the key into a variable first'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same: the statement stays and gives a parser error at v702'
  - 'abap-util/business-api#27: `READ TABLE mt_table_sample INTO DATA(ls_sample) WITH KEY name = to_upper( condense( CONV string( iv_table ) ) ).` (WITH KEY, not WITH TABLE KEY) stayed after `abaplint --fix` at v702, and the 702 check failed with "Built-in function to_upper cannot be a READ TABLE key operand before 7.40" - the repository''s auto_downport failed on every push from 2026-12-08 to 2026-12-09, so its 702 branch fell behind main and a dependent repository''s pull into a system failed ("Interface component ... does not exist")'
  - 'probed 2026-12-09 against abaplint 2.120.139, the downport rule alone at v702: `READ TABLE lt INTO DATA(ls) WITH KEY name = to_upper( condense( iv ) ).` - the inline declaration and the EMPTY KEY are lowered, the key operand stays; check_syntax at v702 then reports it'
  - 'abaplint/abaplint#5035 (2026-12-09): the downport outlines a built-in function that 702 does not allow as a READ TABLE key operand (to_upper, condense, ...) (WITH KEY and WITH TABLE KEY, nested calls and CONV included) into a helper variable; an older built-in such as strlen stays. 4 new cases, 3 of them fail before the change; 19590 passing after'
  - 'regression run on abaplint/abaplint#5035 (2026-12-09): open-abap/open-abap-odata 0 -> 1, a READ TABLE key with to_upper( ) under the open-abap target; fixed 2026-12-10 by leaving the statement for open-abap, as the INSERT and CASE outlining does, with a 5th test'
  - 'abaplint/abaplint#5035 merged 2026-12-10, with the open-abap exception'
---

# The 702 downport: an expression in `WITH TABLE KEY`

```abap
READ TABLE mt_conn WITH TABLE KEY name = to_upper( lv_name ) INTO DATA(ls).
```

is not lowered; at v702 it is a parser error. The same in `WITH KEY` is
outlined into a helper variable.

## Proposal

The same outlining for `WITH TABLE KEY`.
