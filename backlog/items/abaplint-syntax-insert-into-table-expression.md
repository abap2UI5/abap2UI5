---
target: abaplint
title: 'check_syntax does not report a table expression as the target of INSERT ... INTO TABLE'
summary: 'INSERT x INTO TABLE itab[ 1 ]-comp. is a syntax error on a system (also 8.16, not only 7.02); abaplint reports the same target for APPEND ("APPEND, table expression not allowed in target") but accepts it for INSERT'
priority: medium
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4971
first_seen: 2026-11-30
checked_upstream: 2026-12-06
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5/samples-controls#311 changed three sample classes to INSERT ... INTO TABLE itab[ i ]-comp with abaplint and every gate green; after a pull into a release 8.16 system all three had syntax errors - "ITAB[ is not a field name." for a literal index, "Invalid syntax for an association." for a computed one (itab[ index + 1 ]-comp). abap2UI5/samples-controls#312 went back to ASSIGN itab[ i ] TO <row> and INSERT ... INTO TABLE <row>-comp'
  - 'probed 2026-11-30 with abaplint 2.120.113 and 2.120.126, syntax v758, check_syntax on: APPEND 3 TO tab[ 1 ]-comp is reported ("APPEND, table expression not allowed in target"); INSERT 1 INTO TABLE tab[ 1 ]-comp, INSERT 2 INTO tab[ 1 ]-comp INDEX 1 and INSERT LINES OF ... INTO TABLE tab[ 1 ]-comp are not'
  - 'the same probe: COLLECT 1 INTO tab[ 1 ]-comp, SORT tab[ 1 ]-comp, DELETE tab[ 1 ]-comp WHERE ... and MODIFY TABLE tab[ 1 ]-comp FROM ... are not reported either - not measured on a system yet, so they are listed below as candidates, not as part of the finding'
  - 'searched abaplint/abaplint issues 2026-11-30 ("table expression" INSERT, "table expression not allowed"): nothing'
  - 'filed as abaplint/abaplint#4971 (2026-12-06): INSERT ... INTO TABLE / INTO ... INDEX / LINES OF ... INTO TABLE with a table expression target reports "INSERT, table expression not allowed in target", the check of append.ts; COLLECT, SORT, DELETE and MODIFY left out, not measured on a system. check_syntax over 15 ecosystem repositories: no finding'
  - 'abaplint/abaplint#4971 merged 2026-12-06: INSERT with a table expression target is reported'
---

# A table expression as the target of `INSERT ... INTO TABLE`

```abap
TYPES: BEGIN OF ty_row,
         comp TYPE STANDARD TABLE OF i WITH DEFAULT KEY,
       END OF ty_row.
DATA tab TYPE STANDARD TABLE OF ty_row WITH DEFAULT KEY.

INSERT 1 INTO TABLE tab[ 1 ]-comp.          " syntax error on a system, check_syntax silent
INSERT 1 INTO TABLE tab[ idx + 1 ]-comp.    " the same
APPEND 1 TO tab[ 1 ]-comp.                  " reported: "APPEND, table expression not allowed in target"
```

**Current behaviour.** `check_syntax` accepts the statement. The ABAP
compiler refuses it - not only through the 7.02 downport but on a current
release (measured on 8.16): *"TAB[ is not a field name."* with a literal
index, *"Invalid syntax for an association."* with a computed one. The
target of `APPEND` already has the check
(`5_syntax/statements/append.ts`: a `TableExpression` directly under the
`Target` is reported); `5_syntax/statements/insert_internal.ts` has none.

**Proposal.** The same check in `InsertInternal`: when the table operand
after `INTO TABLE` / `INTO` (with `INDEX`) contains a `TableExpression`,
report *"INSERT, table expression not allowed in target"*. This covers
`INSERT wa`, `INSERT VALUE #( ... )`, `INSERT INITIAL LINE` and
`INSERT LINES OF` alike.

Candidates for the same check, accepted by abaplint today and not yet
confirmed on a system: `COLLECT ... INTO itab[ ]-comp`, `SORT itab[ ]-comp`,
`DELETE itab[ ]-comp WHERE ...`, `MODIFY TABLE itab[ ]-comp FROM ...`.

**Must not report.** A table expression as a *writable expression*, which
ABAP allows: `itab[ 1 ]-comp = ...`, `CLEAR itab[ 1 ]-comp`,
`itab[ 1 ]-comp` as a source (`LINES OF itab[ 1 ]-comp`, `INSERT
itab[ 1 ]-x INTO TABLE other`). The workaround that compiles is a field
symbol: `ASSIGN itab[ 1 ] TO FIELD-SYMBOL(<row>).` then
`INSERT ... INTO TABLE <row>-comp.`

**Where.** `check_syntax`, `insert_internal.ts`. **Effort:** S.
