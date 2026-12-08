---
target: abaplint
title: 'check_syntax: in strict ABAP SQL a field list, GROUP BY and ORDER BY without any comma'
summary: 'SELECT id name FROM ... WHERE id = @lv INTO ... and ORDER BY a b / GROUP BY a b in a statement with @ do not activate ("must be separated using commas", "B is not allowed here") - abaplint reports only a list that mixes both forms'
priority: high
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4961
first_seen: 2026-11-30
checked_upstream: 2026-12-06
upstream: abaplint/abaplint
evidence:
  - 'a user''s pull of a downstream addon (2026-11-30) into S/4HANA did not activate four classes whose SQL had been rewritten the day before by adding @ to the host variables: "The elements in the "SELECT LIST" list must be separated using commas." (four statements, among them a test class) and ""MSGNR" is not allowed here. "." is expected." / ""DDLANGUAGE" is not allowed here" for ORDER BY a b and GROUP BY a b (three statements). The addon''s CI - abaplint v750 and ABAP Cloud with check_syntax and parser_error on, the 702 downport, the transpiled unit run - was green'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing, one class per shape: `SELECT id name, descr FROM ztab WHERE id = @lv ...` - parser_error (the case of #2871); `SELECT id name descr FROM ztab WHERE id = @lv INTO ...`, `SELECT SINGLE id name ... @`, the same with a dynamic FROM, `SELECT id, name ... ORDER BY id name INTO ...` and `... GROUP BY id name INTO ...` - no finding'
  - 'abaplint/abaplint#2871 (closed 2023-02-14 by #2870, "SELECT fieldlist syntax fix") asked for "all fields must be comma separated" with the example `SELECT foo bar, moo` - a list that has a comma somewhere. A list without any comma, and the GROUP BY / ORDER BY lists, are not mentioned there'
  - 'filed as abaplint/abaplint#4961 (2026-12-06): strictModeChecks reports a field list, GROUP BY or ORDER BY list of two or more elements without a comma; 8 tests; over about 5000 local ABAP files of the ecosystem nothing is reported'
---

# check_syntax: strict ABAP SQL lists without any comma

```abap
" all three refused at activation - every one has an @, so the statement is strict
SELECT sprsl sptxt FROM (lv_tab)                      " "SELECT LIST" ... separated using commas
  WHERE spras = @sy-langu
  INTO CORRESPONDING FIELDS OF TABLE @lt_t002t.

SELECT sprsl, arbgb, msgnr, text FROM (lv_tab)
  WHERE sprsl = @lv_langu
  ORDER BY arbgb msgnr                                " "MSGNR" is not allowed here. "." is expected.
  INTO CORRESPONDING FIELDS OF TABLE @lt_t100.

SELECT arbgb, msgnr, COUNT( * ) AS cnt FROM (lv_tab)
  WHERE arbgb IN @lt_r_arbgb
  GROUP BY arbgb msgnr                                " the same
  INTO CORRESPONDING FIELDS OF TABLE @lt_count.
```

A statement that uses an escaped host variable (`@`), an inline declaration
in `INTO`, an SQL expression or one of the other strict-mode markers is
checked in strict mode: every list - the field list, `GROUP BY`, `ORDER BY`
- is separated by commas. The classic, comma-less form is only allowed in a
statement that has none of the markers.

abaplint models half of it. Since #2870 a field list that has a comma
somewhere is refused when one is missing (`SELECT foo bar, moo`). A list
with no comma at all is taken as the classic form whatever else the
statement holds, and the `GROUP BY` and `ORDER BY` lists are not checked.

This is the shape a mechanical move from 7.02 SQL to strict SQL produces:
add `@` to every host variable, keep the lists as they were. Every check
short of a system stays green - the downport writes the classic form again
from the `@` form, so the 702 lint does not see it either.

**Proposal.** In `check_syntax` (or `parser_error`, wherever the strict-mode
decision is made for #2870): once a SELECT is strict by any marker, report a
field list, a `GROUP BY` list or an `ORDER BY` list of two or more elements
that are not separated by commas.

**Not reported.** A statement with no strict-mode marker (7.02 code), a list
of one element, `ORDER BY PRIMARY KEY`, `SELECT *`.

**Where.** `check_syntax`, SELECT (and `OPEN CURSOR`, `WITH`). **Effort:** S-M.

**Source.** A downstream addon, a user's pull on a system (2026-11-30).
