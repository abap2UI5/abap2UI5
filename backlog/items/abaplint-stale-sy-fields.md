---
target: abaplint
title: 'A sy-subrc or sy-tabix that is stale where it is read'
summary: 'a sy-subrc test after a statement that does not set sy-subrc, and an INDEX sy-tabix in a LOOP after another statement overwrote sy-tabix, both read a system field that no longer means what the author assumes - one data-flow walk over the statements'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5236
done: 2026-12-21
first_seen: 2026-10-11
checked_upstream: 2026-12-21
upstream: abaplint/abaplint
evidence:
  - 'abapGit/abapGit 11a7e58 introduced `read_progdir( )` followed by `IF sy-subrc = 0`, e2c625f replaced it two PRs later'
  - 'current site: abapGit zcl_abapgit_sap_package.clas.abap:446'
  - 'the 2026-10-11 harvest (other linters, 18 ABAP repositories'' fix history, the abaplint tracker): checked against abaplint 2.120.74 - most examples probed with every rule on, the rest against the rule sources; no rule covers the shape'
  - 'sbcgua/ajson fedc4e3: sy-tabix in a LOOP over a hashed table made every array index 0 (ITAB_DUPLICATE_KEY)'
  - 'abap2UI5 2026-11-30, z2ui5_cl_ui5_srv_mdl_out=>json_quote_lossy (#3129): |{ iv_path }/{ sy-tabix }| in a LOOP over a generic ANY TABLE field symbol - for a bound hashed table every row was looked up at /0 and its wide numbers went out unquoted (the browser rounded them). The same shape as the ajson case: sy-tabix inside a LOOP whose table is hashed or typed generically (ANY TABLE / HASHED TABLE) is 0 or meaningless; counted by hand since'
  - 'abaplint/abaplint#3260 (sy-tabix in DO/WHILE) asks for part of it'
  - 'abaplint/abaplint#4418 (delete_index_in_loop, merged) covers DELETE only'
  - 'filed 2026-11-17 as abaplint/abaplint#4581, the rule `stale_subrc`: a sy-subrc check right after a method call without EXCEPTIONS or an assignment from a call. One real finding in abapGit (zcl_abapgit_sap_package, a check after read_parent( ) that is always true). The check after a plain assignment or CLEAR was dropped (a false positive in abapGit zcl_abapgit_object_ttyp), and the sy-tabix half is a follow-up'
  - 'the method-call half shipped in abaplint 2.120.109 as stale_subrc (abaplint/abaplint#4581), on in abaplint.jsonc. What is left: the sy-subrc check after a plain assignment or CLEAR (dropped from #4581 after a false positive in abapGit zcl_abapgit_object_ttyp, where the assignment sits inside a branch that already tested sy-subrc) and the sy-tabix half'
  - 'checked 2026-12-14 on 2.120.145: stale_subrc (#4581) covers a check after a method call, sy_tabix_after_read (#5063) a sy-tabix after READ; a sy-subrc check after an assignment or CLEAR, sy-tabix in a LOOP over a HASHED table and MODIFY ... INDEX sy-tabix after it was overwritten give no finding'
  - 'the sy-subrc half is covered upstream by stale_subrc (a check of sy-subrc directly after a method call without EXCEPTIONS). The sy-tabix half is abaplint/abaplint#5236 (opened 2026-12-21, See #3260): new rule sy_tabix_overwritten_in_loop - MODIFY/INSERT/READ ... INDEX sy-tabix on the loop table after READ TABLE/APPEND/INSERT/COLLECT on another table, or inside a nested loop over another table; 28 tests, 11 failed with the check inactive; no finding over 1277 local .abap files'
  - 'abaplint/abaplint#5236 merged and released in 2.120.151 (2026-12-21)'
---

# A sy-subrc or sy-tabix that is stale where it is read

Both need the same thing: which statement last set the system field before the read. The ASSIGN case is subrc_after_assign and the DELETE … INDEX case delete_index_in_loop, both shipped.

Merged on 2026-10-12 from the items `abaplint-subrc-after-method-call`, `abaplint-sy-tabix-overwritten`.

## Report a sy-subrc test directly after a statement that does not set sy-subrc

```abap
lv = lo->get( ).
IF sy-subrc <> 0.
```

**Proposal.** Report IF/CHECK/CASE/ASSERT on sy-subrc whose nearest preceding statement in the same block is a method call without EXCEPTIONS, an assignment, CLEAR or MOVE.

**Not reported.** Methods with classic EXCEPTIONS; statements that set sy-subrc.

**Source.** abapGit fix history; generalises subrc_after_assign.

## Report MODIFY/INSERT/READ … INDEX sy-tabix in a LOOP after sy-tabix was overwritten

```abap
LOOP AT lt_a INTO ls.
  READ TABLE lt_b INTO DATA(lb) INDEX 1.
  MODIFY lt_a FROM ls INDEX sy-tabix.
ENDLOOP.
```

**Proposal.** Extend delete_index_in_loop to MODIFY/INSERT/READ … INDEX sy-tabix, and report sy-tabix reads in loops over hashed tables.

**Not reported.** Read-then-modify directly after READ TABLE of the same table.

**Source.** ajson fix history; abaplint/abaplint#3260.

sy-tabix read after a `READ TABLE` that found nothing (no sy-subrc check in between) is the item `abaplint-sy-tabix-after-failed-read`.

**Where.** a new rule, one option per check. **Effort:** M.

An upstream request exists (https://github.com/abaplint/abaplint/issues/3260); this item collects the cases and the scope for a pull request.
