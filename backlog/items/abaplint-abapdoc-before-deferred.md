---
target: abaplint
title: 'wrong_abapdoc_position: ABAP Doc in front of CLASS ... DEFINITION DEFERRED and LOCAL FRIENDS'
summary: 'a "! banner in front of CLASS ltcl DEFINITION DEFERRED in a test include - SLIN "No ABAP Doc comments are possible for the current statement"; abaplint#5000 covers INTERFACES and the section keywords, not these'
priority: low
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/5039
first_seen: 2026-12-09
checked_upstream: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'abap-util/technical-api#180: a user''s pull (2026-12-09) warned "No ABAP Doc comments are possible for the current statement" on a five-line "! section banner in front of `CLASS ltcl_job_monitor_wf DEFINITION DEFERRED.` (followed by `... DEFINITION LOCAL FRIENDS ltcl_job_monitor_wf.`) in the test include of zabaputil_cl_util_util_context. Fixed by writing plain comments'
  - 'probed 2026-12-09 against abaplint 2.120.139 (after abaplint#5000), every rule on from `abaplint --default`, syntax v757, a control finding firing in a second class: "! banner in front of `CLASS ltcl DEFINITION DEFERRED.` in a test include - no finding'
  - 'abaplint/abaplint#5039 (2026-12-10): wrong_abapdoc_position reports ABAP Doc in front of CLASS ... DEFINITION DEFERRED, CLASS ... DEFINITION LOCAL FRIENDS and INTERFACE ... DEFERRED, no quick fix (like INTERFACES); 2 cases fail before, the normal-comment case passes in both, 19601 passing'
  - 'abaplint/abaplint#5039 merged 2026-12-10'
---

# wrong_abapdoc_position: ABAP Doc in front of DEFINITION DEFERRED and LOCAL FRIENDS

```abap
"! ================================================================
"! APPLICATION JOBS - the parts that need no system
"! ================================================================
CLASS ltcl_jobs DEFINITION DEFERRED.          " SLIN: No ABAP Doc comments are possible for the current statement
CLASS zcl_x DEFINITION LOCAL FRIENDS ltcl_jobs.
```

`CLASS ... DEFINITION DEFERRED` and `CLASS ... DEFINITION LOCAL FRIENDS`
declare no class of their own - the documented definition is the full
`CLASS ... DEFINITION` further down - so they take no ABAP Doc, and the
compiler drops the block with a warning. abaplint#5000 taught
`wrong_abapdoc_position` the same for `INTERFACES`, `ALIASES` and the section
keywords; these two statements are the same case and are not in its list.

**Proposal.** Add `CLASS ... DEFINITION DEFERRED` (also `... DEFERRED
PUBLIC`), `CLASS ... DEFINITION LOCAL FRIENDS` and `INTERFACE ... DEFERRED`
to the statements `wrong_abapdoc_position` reports an ABAP Doc block in front
of. Quick fix: `"!` -> `"`.

**Not reported.** ABAP Doc in front of a full `CLASS ... DEFINITION` or
`INTERFACE ...`.

**Where.** `wrong_abapdoc_position`. **Effort:** S.

**Source.** abap-util/technical-api, a user's pull on a system (2026-12-09).

Related upstream: abaplint/abaplint#5000 (merged - INTERFACES and the section keywords).
