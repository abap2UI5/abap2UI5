---
target: abaplint
title: 'wrong_abapdoc_position: ABAP Doc in front of INTERFACES (and other statements that take none)'
summary: '"! doc in front of INTERFACES zif_x. - SLIN "No ABAP Doc comments are possible for the current statement"; wrong_abapdoc_position reports nothing'
priority: low
state: done
done: 2026-12-07
filed: https://github.com/abaplint/abaplint/pull/5000
first_seen: 2026-12-01
upstream: abaplint/abaplint
evidence:
  - 'one pull of a downstream app repository into a consumer system (2026-12-01): "No ABAP Doc comments are possible for the current statement" (warning), three times, on "! lines in front of INTERFACES in a public section. Fixed by writing plain comments'
  - 'probed 2026-12-01 against abaplint 2.120.127, every rule on from `abaplint --default`, open-abap-core as dependency, syntax v757, an isolated project with control findings firing (inline_packed_computation, no_public_attributes): "! doc in front of INTERFACES zif_probe. - no finding (wrong_abapdoc_position, abapdoc on)'
  - 'filed 2026-12-07 as abaplint/abaplint#5000 (wrong_abapdoc_position: ABAP Doc in front of INTERFACES, and separated from a chained declaration by a comment - a blank line there too, by the rule''s existing reading, unmeasured); the rule''s findings over the 15 ecosystem repositories unchanged, the measured sites were fixed before'
  - 'merged 2026-12-07 as abaplint/abaplint#5000'
---

# wrong_abapdoc_position: ABAP Doc in front of INTERFACES (and other statements that take none)

```abap
CLASS zcl_x DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    "! the files of the frontend
    INTERFACES zif_files.                 " SLIN: No ABAP Doc comments are possible for the current statement
    " the files of the frontend
    INTERFACES zif_files2.                " fine
ENDCLASS.
```

ABAP Doc documents declarations that have a documentation of their own:
types, constants, data, methods, events, the class and the interface.
`INTERFACES` (and `ALIASES`, a section keyword) take
none; the comment is dropped with a warning. `wrong_abapdoc_position` checks
where a block stands relative to a declaration and the chain colon, not
whether the statement it precedes can carry one.

**Proposal.** In `wrong_abapdoc_position`, report an ABAP Doc block directly
in front of a statement that takes no ABAP Doc: `INTERFACES`, `ALIASES`,
`PUBLIC/PROTECTED/PRIVATE SECTION`, `ENDCLASS`, `CLASS ... IMPLEMENTATION`.
Quick fix: `"!` -> `"`.

**Not reported.** ABAP Doc in front of `TYPES`, `CONSTANTS`, `DATA`,
`CLASS-DATA`, `METHODS`, `CLASS-METHODS`, `EVENTS`, `CLASS-EVENTS`,
`CLASS ... DEFINITION`, `INTERFACE`.

**Where.** `wrong_abapdoc_position`. **Effort:** S.

**Source.** A consumer system, one pull of a downstream app repository.
