---
target: abaplint
title: 'Report a CATCH that is meant to stop a duplicate key of a table assignment - ITAB_DUPLICATE_KEY is not catchable there'
summary: 'TRY. <sorted_unique> = <standard>. CATCH cx_root. ... ENDTRY. - an assignment that makes a unique primary key a duplicate is a non-handleable runtime error on a system, the CATCH never runs; the transpiled runtime throws something catchable, so a unit test of the CATCH passes'
priority: high
state: done
done: 2026-12-15
filed: https://github.com/abaplint/abaplint/pull/5062
first_seen: 2026-11-30
checked_upstream: 2026-12-15
upstream: abaplint/abaplint
evidence:
  - 'abaplint/abaplint#5062 merged 2026-12-15 (rule uncatchable_duplicate_key), after main 2.120.146, so not yet in a release'
  - 'abap2UI5 2026-11-30, z2ui5_cl_ui5_srv_model_in=>delta_apply_keyed (merged in #3129, corrected in #3132 before a release): the row delta of a bound sorted table went into a standard copy that was assigned back inside TRY ... CATCH cx_root - meant to refuse an edited key that another row already has. A system ends the request with ITAB_DUPLICATE_KEY (ABAP keyword documentation 7.52, "Conversion Rules for Internal Tables": a non-handleable exception when a duplicate of a unique primary or secondary key arises); the unit test delta_sorted_applied passed in the transpiled suite. Rewritten as INSERT ... INTO TABLE row by row with a sy-subrc check'
  - 'related: abaplint-value-duplicate-unique-key (literal rows of a VALUE) - that one is decidable from the literals, this one from the types'
  - 'upstream search 2026-11-30: nothing open on it'
  - 'fix filed 2026-12-10 as abaplint/abaplint#5062: new rule uncatchable_duplicate_key reports target = source inside a TRY whose CATCH names cx_root, cx_dynamic_check, cx_sy_itab_error or cx_sy_itab_duplicate_key, when the target has a unique primary or secondary key and the source has no unique key of the same components; CORRESPONDING and VALUE BASE left out; 19 testRule cases and a message test, 10 fail with the check disabled, the full core suite passes (19815)'
  - 'abaplint/abaplint#5062 closed unmerged 2026-12-10 to free a slot for the downport items; the branch stays on the fork'
  - 'abaplint/abaplint#5062 reopened 2026-12-12 with main merged; full core suite 20087 passing, lint and api-extractor clean'
  - 'checked 2026-12-14: abaplint/abaplint#5062 (uncatchable_duplicate_key) still open'
  - 'released 2026-12-17 in @abaplint/core and @abaplint/cli 2.120.147 (git tag --contains of the merge commit)'
---

# A `CATCH` around a table assignment that can duplicate a unique key

```abap
TRY.
    <sorted> = <standard>.      " target: SORTED/HASHED ... WITH UNIQUE KEY
  CATCH cx_root.
    " never reached on a system: ITAB_DUPLICATE_KEY is a runtime error
ENDTRY.
```

An assignment (and `MOVE`, `=` of a whole table, a `CORRESPONDING` into the
table) that makes a **unique** primary or secondary key a duplicate raises a
non-handleable exception. A `TRY` around it suggests the author expects to
catch it - which only ever works in the transpiled runtime.

**Proposal.** Report a whole-table assignment whose target has a unique key
(sorted/hashed `WITH UNIQUE KEY`, or a unique secondary key) and whose source
is a table of another type, when it stands inside a `TRY` whose `CATCH` covers
`cx_root`, `cx_dynamic_check` or `cx_sy_itab_duplicate_key` - the handler is
dead code. The fix the message names: `INSERT ... INTO TABLE` row by row and a
`sy-subrc` test (4 on a duplicate).
