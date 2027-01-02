---
target: abaplint
title: 'db_operation_in_loop: a pseudo comment to accept one statement'
summary: 'the rule has no pseudo comment, so a deliberate SELECT in a loop can only be accepted by excluding the whole file - admin-cockpit excludes files for it'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/5464
done: 2026-12-31
first_seen: 2026-11-29
checked_upstream: 2026-12-14
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/admin-cockpit abaplint.jsonc:137, db_operation_in_loop file excludes'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same'
  - 'measured 2026-12-26 on 2.120.154: SELECT in a LOOP with "#EC CI_IN_LOOP behind it is still reported; one addon repository excludes four files for it'
  - 'filed 2026-12-31 as abaplint/abaplint#5464 with the names of the Code Inspector check CL_CI_TEST_DB_OPS_IN_LOOPS: CI_SEL_NESTED and CI_SROFC_NESTED for SELECT, CI_IMUD_NESTED for INSERT, MODIFY, UPDATE and DELETE; CI_IN_LOOP, proposed here before, is not among the constants of that class'
  - 'merged 2026-12-31 as abaplint/abaplint#5464'
---

# `db_operation_in_loop` without a pseudo comment

A database read in a loop is sometimes the right choice (a small, bounded
loop). The rule can only be switched off per file, which hides every other
finding in that file.

## Proposal

The pseudo comments of the Code Inspector check for database operations in
loops accept the one statement: `"#EC CI_SEL_NESTED` or `"#EC CI_SROFC_NESTED`
for a `SELECT`, `"#EC CI_IMUD_NESTED` for a change.
