---
target: abaplint
title: 'wrong_abapdoc_position: an ABAP Doc block inside a chain, separated from its declaration by a comment'
summary: 'TYPES: then "! doc, then " a plain comment, then BEGIN OF - SLIN "ABAP Doc comment is in the wrong position"; the rule reports the comment between a block and DATA, not inside a chain'
priority: low
state: done
done: 2026-12-07
filed: https://github.com/abaplint/abaplint/pull/5000
first_seen: 2026-12-01
upstream: abaplint/abaplint
evidence:
  - 'one pull of a downstream app repository into a consumer system (2026-12-01): "ABAP Doc comment is in the wrong position" (warning) on TYPES: / "! two lines / " two plain lines / BEGIN OF ty_s_..., in a protected section. Fixed by putting the plain comment first'
  - 'probed 2026-12-01 against abaplint 2.120.127, every rule on from `abaplint --default`, open-abap-core as dependency, syntax v757, an isolated project with control findings firing (inline_packed_computation, no_public_attributes): TYPES: / "! doc of the structure / " a plain comment / BEGIN OF ty_s_x, - no finding; the same shape in front of DATA outside a chain is reported ("ABAP Doc is separated from its declaration by a comment", seen 2026-12-01 on 2.120.121)'
  - 'filed 2026-12-07 as abaplint/abaplint#5000 (wrong_abapdoc_position: ABAP Doc in front of INTERFACES, and separated from a chained declaration by a comment - a blank line there too, by the rule''s existing reading, unmeasured); the rule''s findings over the 15 ecosystem repositories unchanged, the measured sites were fixed before'
  - 'merged 2026-12-07 as abaplint/abaplint#5000'
---

# wrong_abapdoc_position: an ABAP Doc block inside a chain, separated from its declaration by a comment

```abap
TYPES:
  "! a screen CALL SCREEN returns to
  " the screen and the dynpro CALL SCREEN came from      " SLIN: ABAP Doc comment is in the wrong position
  BEGIN OF ty_s_call,
    screen TYPE string,
  END OF ty_s_call.

TYPES:
  " the screen and the dynpro CALL SCREEN came from
  "! a screen CALL SCREEN returns to                     " fine
  BEGIN OF ty_s_call2,
    screen TYPE string,
  END OF ty_s_call2.
```

A plain comment between an ABAP Doc block and its declaration detaches the
block. `wrong_abapdoc_position` reports this in front of a `DATA` statement
("ABAP Doc is separated from its declaration by a comment"), and it reports a
block in front of the chain keyword ("move it after the colon") - the block
inside the chain, separated from the chained declaration by a comment, falls
between the two checks.

**Proposal.** Apply the separated-by-a-comment check to a block inside a
chained `TYPES:`/`DATA:`/`CONSTANTS:` as well.

**Not reported.** A plain comment before the ABAP Doc block; the block
directly in front of the chained declaration.

**Where.** `wrong_abapdoc_position`. **Effort:** S.

**Source.** A consumer system, one pull of a downstream app repository.
