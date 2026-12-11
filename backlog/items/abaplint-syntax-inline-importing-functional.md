---
target: abaplint
title: 'check_syntax: an inline declaration in IMPORTING of a functional method call'
summary: '`DATA(r) = m( EXPORTING a = 1 IMPORTING e = DATA(x) ).` does not activate - "The inline declaration DATA(X) is not possible in this position", the class does not compile; abaplint 2.120.139 reports nothing'
priority: high
state: done
done: 2026-12-09
filed: https://github.com/abaplint/abaplint/pull/5032
first_seen: 2026-12-09
checked_upstream: 2026-12-09
upstream: abaplint/abaplint
evidence:
  - 'a user''s pull of a private downstream repository into a system (2026-12-09): "The inline declaration "DATA(LV_MATNR)" is not possible in this position" and "Compilation was canceled" (errors) on `DATA(lv_unit) = material_unit( EXPORTING iv_matnr = iv_matnr IMPORTING ev_matnr = DATA(lv_matnr) ev_xchpf = DATA(lv_xchpf) ).` - a static method with EXPORTING and RETURNING, called functionally. The repository''s abaplint (v740sp08 and v702, check_syntax on), its rename run and its transpiled unit tests were green. Fixed by declaring both variables before the call'
  - 'probed 2026-12-09 against abaplint 2.120.139, every rule on from `abaplint --default`, syntax v757, a control finding firing in a second class: the same call shape in an isolated class - no finding from check_syntax or any other rule'
  - 'abaplint/abaplint#5032 (2026-12-09): checkFunctionalCallParameters reports DATA( ), FINAL( ) and FIELD-SYMBOL( ) in IMPORTING of a functional call from 7.40 SP02 on; 4 new tests fail before and pass after, 2 negative tests pass in both, 19580 passing'
  - 'abaplint/abaplint#5032 merged 2026-12-09 (137b1528), after v2.120.140'
---

# check_syntax: an inline declaration in IMPORTING of a functional method call

```abap
CLASS-METHODS unit
  IMPORTING iv            TYPE clike
  EXPORTING ev_matnr      TYPE string
  RETURNING VALUE(result) TYPE string.
...
DATA(lv_unit) = unit( EXPORTING iv       = txt
                      IMPORTING ev_matnr = DATA(lv_matnr) ).
" system: The inline declaration "DATA(LV_MATNR)" is not possible in this position.
" system: Compilation was canceled.
```

An inline declaration is allowed after IMPORTING of a **standalone** method
call (`unit( EXPORTING iv = txt IMPORTING ev_matnr = DATA(x) ).`, `CALL
METHOD`). In a **functional** call - a call that is an operand of an
expression or the source of an assignment - the kernel refuses it, and the
class does not compile at all.

abaplint parses the statement and `check_syntax` declares the variable; the
transpiled runtime runs it. So a repository's CI is green and the first
activation fails.

**Proposal.** `check_syntax` reports an inline declaration (`DATA( )`,
`FINAL( )`, `FIELD-SYMBOL( )`) as the actual parameter of IMPORTING (the
caller's view: the method's EXPORTING) or CHANGING when the method call is
functional - an operand of a Source, a condition, or the right-hand side of
an assignment: *The inline declaration "DATA(X)" is not possible in this
position*.

**Not reported.** The same parameters of a standalone call statement, and an
inline declaration as the target of the assignment itself (`DATA(r) = m( )`).

**Where.** `check_syntax`. **Effort:** S.

**Source.** A private downstream repository, a user's pull on a system
(2026-12-09).
