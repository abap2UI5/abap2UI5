---
target: abaplint
title: 'Report a WHERE operand of a key component that is typed differently from the component'
summary: 'DELETE mt_prop WHERE n = n with n TYPE clike and the sorted key component n TYPE string - SLIN "To optimize the loop, the value on the right side should be typed in the same way as the component on the left"; abaplint reports nothing'
priority: high
state: open
first_seen: 2026-11-30
checked_upstream: 2026-12-14
upstream: abaplint/abaplint
evidence:
  - 'abap-util/technical-api#147: a user''s pull (2026-11-30) warned on zabaputil_cl_util_xml->prop_set ("N = N", n IMPORTING TYPE clike, mt_prop SORTED ... WITH NON-UNIQUE KEY n, n TYPE string) and on zabaputil_cl_util_context->lock_call_function (DELETE lt_extra WHERE name = `_WAIT`, name TYPE abap_parmname): "To optimize the loop, the value on the right side ... should be typed in the same way as the component on the left"'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: DELETE gt_prop WHERE table_line = iv_val with gt_prop SORTED OF string, iv_val TYPE clike - no finding'
  - 'probed 2026-12-26 on 2.120.154 with every rule on, a control finding firing: `DELETE mt_str WHERE table_line = iv_val` with a table of string and iv_val TYPE clike - no finding'
---

# Report a WHERE operand of a key component that is typed differently

```abap
DATA mt_prop TYPE SORTED TABLE OF ty_s_name_value WITH NON-UNIQUE KEY n.   " n TYPE string
METHODS prop_set IMPORTING n TYPE clike v TYPE clike.
...
DELETE mt_prop WHERE n = n.
" SLIN: To optimize the loop, the value on the right side of "N = N" should be
"       typed in the same way as the component on the left
DELETE lt_extra WHERE name = `_WAIT`.   " name TYPE abap_parmname (c 30)
```

The kernel optimizes a `LOOP`/`DELETE`/`MODIFY ... WHERE` over a sorted or
hashed key (and a secondary key) only when each operand compared with a key
component has the component's type. A generic formal or a literal of another
type makes it a full scan, and the extended check says so.

**Proposal.** A rule, or an addition to an existing performance rule, that
reports in `LOOP AT`, `DELETE ... WHERE` and `MODIFY ... WHERE` over a table
with a sorted/hashed primary key or `USING KEY`: a `comp = operand` on a key
component where the operand's static type is not the component's type -
generic (`clike`, `any`), another length, a string literal for a `c` field.

**Not reported.** A standard table without a key access (no optimization to
lose), an operand of the same type, a non-key component.

**Where.** A new rule. **Effort:** M (needs the key of the table).

**Source.** abap-util, a user's pull on a system (2026-11-30).
