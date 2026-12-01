---
target: abaplint
title: 'abapdoc_html_tag: check the ABAP Doc block in front of CLASS ... DEFINITION'
summary: 'an unsupported tag in the class header comment ("! ... <request> in front of CLASS) is not reported, the same tag in front of a METHODS is - SLIN reports both ("HTML tag <request> is not supported in ABAP Doc" and "... is not closed")'
priority: medium
state: filed
filed: https://github.com/abaplint/abaplint/issues/4655
first_seen: 2026-12-01
checked_upstream: 2026-12-01
upstream: abaplint/abaplint
evidence:
  - 'one pull of a downstream app repository into a consumer system (2026-12-01) warned "HTML tag <request> is not supported in ABAP Doc" and "HTML tag <request> is not closed (HTML tags must be noted in a line)" at line 5 of a class - the class header comment, a placeholder written as `ToC <request>`; the repository had abapdoc_html_tag off, but switching it on did not report it either'
  - 'probed 2026-12-01 against abaplint 2.120.127, an isolated syntax-clean project with only abapdoc_html_tag on: "! `ToC <request>` and "! ToC <request> in front of METHODS - reported (the control); the same two lines and "! <b>bold in front of CLASS zcl_probe DEFINITION - no finding'
---

# abapdoc_html_tag: check the ABAP Doc block in front of CLASS ... DEFINITION

```abap
"! one - `ToC <request>`          " SLIN: not supported + not closed - abaplint: nothing
"! three - <b>bold                " SLIN: not closed                  - abaplint: nothing
CLASS zcl_probe DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    "! four - `ToC <request>`      " abaplint: reported
    METHODS a.
ENDCLASS.
```

The class header comment is ABAP Doc like any other block and is parsed as
HTML by the system, so an unsupported or unclosed tag there is a warning on
activation. `abapdoc_html_tag` checks the blocks in front of the
declarations inside the class and skips the one in front of `CLASS`
(and, by the same token, presumably the one in front of `INTERFACE`).
The header is the block most likely to hold prose with placeholders
(`<request>`, `<name>`), because it is where a class explains itself.

**Proposal.** Run the same check over the ABAP Doc lines directly in front
of `CLASS ... DEFINITION` and `INTERFACE ...`, with the same `&lt;` quick
fix.

**Not reported.** The supported tags; `&lt;` already escaped; a plain `"`
comment in front of `CLASS` (not ABAP Doc); ABAP Doc in front of
`CLASS ... IMPLEMENTATION` is not ABAP Doc at all - SLIN reports its
position, not its tags.

**Where.** `abapdoc_html_tag`. **Effort:** S.

**Source.** A consumer system, one pull of a downstream app repository.

Related: `abaplint-abapdoc-html-tag-namespaced` (the other gap of the same
rule).
