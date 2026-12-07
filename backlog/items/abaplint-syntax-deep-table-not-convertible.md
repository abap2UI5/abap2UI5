---
target: abaplint
title: 'check_syntax: assigning an internal table to one whose deep line type is not compatible'
summary: 'result = select_layouts( ) with result a table of INCLUDE TYPE ztab plus two columns and the method returning a table of ztab (which has a string column) - "The result type of the functional method cannot be converted into the type of RESULT"; abaplint reports nothing'
priority: medium
state: done
done: 2026-12-07
filed: https://github.com/abaplint/abaplint/pull/4988
first_seen: 2026-11-30
checked_upstream: 2026-11-30
upstream: abaplint/abaplint
evidence:
  - 'a user''s pull of a downstream addon (2026-11-30) did not activate a popup class: "The result type of the functional method cannot be converted into the type of RESULT." for `result = <class>=>select_layouts( ... )`, the method returning STANDARD TABLE OF <dbtab> (the table has a STRING column), RESULT a STANDARD TABLE of `INCLUDE TYPE <dbtab>` plus `selkz TYPE abap_bool` and `active TYPE c LENGTH 1`. Copying row by row with MOVE-CORRESPONDING fixed it'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: `result = heads( )` and `result = it_head` (an IMPORTING parameter of the head table type) with the line types above and a DDIC table that has a STRG column - no finding'
  - 'searched abaplint/abaplint issues 2026-11-30 for "internal table not convertible" and "deep structure convertible" - nothing'
  - 'filed 2026-12-06 as abaplint/abaplint#4988 (table into table, both lines known structures, one deep, fragment views differ); every check_syntax finding of a main build and a branch build compared over the 15 ecosystem repositories: none added, none removed'
  - 'merged 2026-12-07 as abaplint/abaplint#4988'
---

# check_syntax: a deep table line that does not convert

```abap
TYPES ty_t_head TYPE STANDARD TABLE OF ztab WITH EMPTY KEY.   " ztab has a STRING column
TYPES BEGIN OF ty_s_row.
INCLUDE TYPE ztab.
TYPES selkz  TYPE abap_bool.
TYPES active TYPE c LENGTH 1.
TYPES END OF ty_s_row.
TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.

METHODS rows RETURNING VALUE(result) TYPE ty_t_row.
...
result = heads( ).      " heads( ) RETURNING ty_t_head
" system: The result type of the functional method cannot be converted into the type of RESULT
```

Two internal tables convert into each other when their line types do. For
flat structures that is the conversion by fragments, which a longer target
line passes. A deep structure - one with a string, a table or a reference in
it - converts only into a compatible one: the same components in the same
order. A table of database rows with a `STRING` column, assigned to a table
of the same rows plus two columns of the app, is therefore refused - in an
assignment, a `RETURNING` value, an `EXPORTING` actual by value.

**Proposal.** In `check_syntax`, for an assignment (and the parameter
passing that follows the assignment rules) of an internal table to an
internal table: report it when both line types are structures, at least one
is deep, and they are not compatible. The flat case and elementary lines
keep the conversion rules they have now.

**Not reported.** Flat line types (the fragment conversion applies),
`CORRESPONDING #( )` and `MOVE-CORRESPONDING`, a generic target (`ANY TABLE`,
`data`), compatible line types.

**Where.** `check_syntax`, assignment compatibility of tables. **Effort:** M.

**Source.** A downstream addon, a user's pull on a system (2026-11-30).
