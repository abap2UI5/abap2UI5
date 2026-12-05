---
target: abaplint
title: 'The 702 downport of a chained table expression itab[ i ]-sub[ k ] loses the inner key'
summary: 'mt_node[ index ]-t_child[ name = x ] is lowered to a READ TABLE of the outer table only (READ TABLE mt_node INDEX index TRANSPORTING NO FIELDS) - the inner selection is gone and the 702 gate stays green'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/4945
done: 2026-12-05
first_seen: 2026-11-29
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/layout-management layo_xml_tree:668 splits the chain into two reads; in the layout context run the chained form became READ TABLE mt_node INDEX index TRANSPORTING NO FIELDS with 0 issues'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same'
  - 'abaplint main 2026-12-05: still the same, only line_exists( ) and line_index( ) are affected - a plain read and ASSIGN of the chain are lowered step by step; fix with tests on the fork branch oblomov-dev/fork-abaplint downport-chained-table-expression (the READ is on the chain before the last table expression, with its condition), filed as abaplint/abaplint#4945 the same day'
  - 'abaplint/abaplint#4945 merged 2026-12-05; no release carries it yet'
---

# The 702 downport: a chained table expression

```abap
IF line_exists( mt_node[ index ]-t_child[ name = lv_name ] ).
```

comes out as `READ TABLE mt_node INDEX index TRANSPORTING NO FIELDS` - the
second table expression and its key are dropped. It compiles and lints
green; the check asks a different question.

## Proposal

Lower a chain step by step: `READ TABLE` of the outer row into a field
symbol, then the inner table expression on its component - as #4820 does for
chained `REF #( ... OPTIONAL )`.
