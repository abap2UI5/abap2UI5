---
target: abaplint
title: 'Report empty ABAP Doc - a @parameter without text, a lone "! before the declaration'
summary: '"! @parameter client | with nothing after the bar, or a "! line that is the whole comment or ends it - SLIN "Empty documentation is not allowed", abaplint reports only MISSING ABAP Doc'
priority: medium
state: done
done: 2026-12-08
filed: https://github.com/abaplint/abaplint/pull/5003
first_seen: 2026-11-24
checked_upstream: 2026-11-24
upstream: abaplint/abaplint
evidence:
  - 'one activation of a consumer system on S/4HANA (2026-11-24) warned "Empty documentation is not allowed" about 20 times in one class and in two more - "! @parameter <name> | with no text, a lone "! in front of CLASS, and a "! line ending a block'
  - 'probed 2026-11-24 against abaplint 2.120.116, every rule on from `abaplint --default`, open-abap-core as dependency, an isolated syntax-clean project with a control finding firing: a lone "! in front of CLASS and "! @parameter client | - no finding (abapdoc, check_syntax, wrong_abapdoc_position all on)'
  - 'filed 2026-12-07 as abaplint/abaplint#5003, a new rule abapdoc_empty (the three measured shapes; @raising and @exception without text left out, unmeasured); no finding over the 15 ecosystem repositories, the empty "! paragraph separators in abap2UI5 are not reported'
  - 'merged 2026-12-08 as abaplint/abaplint#5003'
---

# Report empty ABAP Doc - a @parameter without text, a lone "! before the declaration

```abap
"!
CLASS zcl_doc DEFINITION PUBLIC FINAL CREATE PUBLIC.   " SLIN: Empty documentation is not allowed
  PUBLIC SECTION.
    "! Does something
    "!
    "! @parameter client |                              " SLIN: Empty documentation is not allowed
    "! @parameter result | the result
    METHODS run
      IMPORTING client TYPE i
      RETURNING VALUE(result) TYPE i.
```

The system reads an ABAP Doc comment that documents nothing as an error of the
documentation: a `@parameter` (`@raising`, `@exception`) whose text after
the bar is empty, a comment that consists of `"!` lines only, and a trailing
`"!` that closes the block. `abapdoc` reports a declaration that has NO ABAP
Doc; it is silent about one that has an empty one - which is what an editor
template or a generator leaves behind.

**Proposal.** An option of `abapdoc` (or a check in the ABAP Doc rule family
of #4385): report

1. `"! @parameter <name> |` (and `@raising`, `@exception`) with nothing but
   blanks after the bar;
2. an ABAP Doc block all of whose lines are empty;
3. an empty `"!` that is the last line of the block, directly in front of the
   declaration.

**Not reported.** An empty `"!` used as a separator inside a block, between
two lines with text (the summary line and the `@parameter` lines above - the
system accepts it).

**Where.** `abapdoc`, or a new `abapdoc_empty`. **Effort:** S.

**Source.** A consumer system, one activation on S/4HANA.

Related upstream: abaplint/abaplint#4385 (ABAP Doc checks a system warns about - position, `@` lines, tags; empty documentation is not among them), #4690 (rules that report syntax errors).
