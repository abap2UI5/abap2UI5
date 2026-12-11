---
target: abaplint
title: 'check_syntax: READ TABLE ... WITH TABLE KEY that names only part of the key'
summary: '`READ TABLE lt INTO ls WITH TABLE KEY name = x.` on a table whose key is KIND and NAME does not activate - "Component KIND of key PRIMARY_KEY of table LT is not specified or is incomplete"; abaplint 2.120.139 reports nothing'
priority: high
state: done
done: 2026-12-09
filed: https://github.com/abaplint/abaplint/pull/5033
first_seen: 2026-12-09
checked_upstream: 2026-12-09
upstream: abaplint/abaplint
evidence:
  - 'a user''s pull of a private downstream repository into a system (2026-12-09): "Component "KIND" of key "PRIMARY_KEY" of table "LT_ALL" is not specified or is incomplete" (an error, the class did not activate) on `READ TABLE lt_all INTO ls_param WITH TABLE KEY name = ls_ref-parameter.` with lt_all TYPE abap_func_parmbind_tab (key KIND NAME). The repository''s abaplint (check_syntax on, v740sp08 and v702) and its transpiled unit tests were green. Fixed with WITH KEY'
  - 'probed 2026-12-09 against abaplint 2.120.139, every rule on from `abaplint --default`, syntax v750: `READ TABLE ... WITH TABLE KEY name = iv.` on a HASHED and on a SORTED table WITH UNIQUE KEY kind name, and on abap_func_parmbind_tab - no finding from check_syntax; check_subrc fires on the same three statements'
  - 'abaplint/abaplint#5033 (2026-12-09): ReadTable reports the first missing component of the primary key or of the named key after WITH TABLE KEY; table expressions with KEY left out; 3 new tests fail before and pass after, 3 negative tests pass in both, 19580 passing'
  - 'abaplint/abaplint#5033 merged 2026-12-09 (31e3ef12), after v2.120.140'
---

# check_syntax: WITH TABLE KEY that names only part of the key

```abap
TYPES: BEGIN OF ty_s, kind TYPE i, name TYPE string, END OF ty_s.
DATA lt TYPE HASHED TABLE OF ty_s WITH UNIQUE KEY kind name.

READ TABLE lt INTO DATA(ls) WITH TABLE KEY name = iv.
" system: Component "KIND" of key "PRIMARY_KEY" of table "LT" is not
"         specified or is incomplete.
```

`WITH TABLE KEY` (and `WITH TABLE KEY keyname COMPONENTS`, and a table
expression `lt[ KEY keyname name = iv ]`) must name every component of the
key - it is the key access, and the kernel refuses an incomplete one at
compile time. `WITH KEY name = iv` (a free key) is what a partial search
looks like. abaplint knows the key of a declared table and of
`abap_func_parmbind_tab`, and accepts the statement.

**Proposal.** `check_syntax` reports `WITH TABLE KEY` / `... COMPONENTS` and a
table expression with an explicit `KEY` whose components are not all the
components of the key: *Component "X" of key "Y" of table "Z" is not
specified or is incomplete*.

**Not reported.** `WITH KEY` (free key); a table with a generic or void type,
whose key abaplint does not know; a key given in full in another order.

**Where.** `check_syntax`. **Effort:** S.

**Source.** A private downstream repository, a user's pull on a system
(2026-12-09).
