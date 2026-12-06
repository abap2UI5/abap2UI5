---
target: abaplint
title: 'check_syntax: a TABLES parameter takes a standard table - not a field symbol TYPE ANY TABLE, nor a sorted or hashed table'
summary: 'CALL FUNCTION lv_fm TABLES editpos = <rows> with <rows> TYPE ANY TABLE is refused on the system ("<ROWS> is not a STANDARD TABLE"), even for a dynamic call - abaplint reports nothing'
priority: medium
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4974
first_seen: 2026-11-30
checked_upstream: 2026-11-30
upstream: abaplint/abaplint
evidence:
  - 'abap-util/technical-api#147: a user''s pull (2026-11-30) refused zabaputil_cl_util_context->changdoc_read with ""<ROWS>" is not a "STANDARD TABLE". Non-standard tables can only be passed to IMPORTING, EXPORTING, or CHANGING parameters" - CALL FUNCTION lv_fm ... TABLES editpos = <rows>, <rows> TYPE ANY TABLE pointing at a CREATE DATA ... TYPE STANDARD TABLE OF (`CDRED`). A second field symbol TYPE STANDARD TABLE fixed it'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: the dynamic call above - no finding (the function module is unknown, the check does not depend on it)'
  - 'the same day a second downstream addon, which vendors a renamed copy of the same method, was refused on another pull with the same message - the copy had been taken before the master was fixed'
  - 'searched abaplint/abaplint issues 2026-11-30 for "TABLES parameter": #3866 and #2741 are about other TABLES checks, nothing on this'
  - 'filed 2026-12-06 as abaplint/abaplint#4974; the abap-util history: a check_syntax build of the branch reports the refused changdoc_read statement (the version before the fix) and nothing else across the 15 ecosystem repositories'
  - 'merged 2026-12-06 as abaplint/abaplint#4974'
---

# check_syntax: a TABLES parameter takes a standard table

```abap
FIELD-SYMBOLS <rows> TYPE ANY TABLE.
CREATE DATA lr_rows TYPE STANDARD TABLE OF (`CDRED`).
ASSIGN lr_rows->* TO <rows>.
CALL FUNCTION lv_fm
  TABLES
    editpos       = <rows>     " system: "<ROWS>" is not a "STANDARD TABLE"
  EXCEPTIONS
    error_message = 1
    OTHERS        = 2.
```

An actual parameter of a `TABLES` parameter must be a standard table by its
static type. A field symbol or formal typed `ANY TABLE`, `INDEX TABLE`,
`SORTED TABLE` or `HASHED TABLE` is refused at activation - *Non-standard
tables can only be passed to IMPORTING, EXPORTING, or CHANGING parameters*.
This does not need the function module's signature, so it holds for a
dynamic `CALL FUNCTION lv_fm` too, which is where it is easy to miss: the
module is named in a variable precisely so that nothing is checked against it.

**Proposal.** In `check_syntax`, for every actual parameter under `TABLES` of
`CALL FUNCTION` (static or dynamic), report one whose static type is a table
type other than a standard table - generic `ANY TABLE` / `INDEX TABLE`, or a
sorted or hashed table.

**Not reported.** A standard table, a field symbol `TYPE STANDARD TABLE`, a
table with a header line, `TYPE TABLE OF` (standard).

**Where.** `check_syntax`, `CALL FUNCTION`. **Effort:** S.

**Source.** abap-util, a user's pull on a system (2026-11-30).
