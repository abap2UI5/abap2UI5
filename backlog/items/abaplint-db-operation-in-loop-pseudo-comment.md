---
target: abaplint
title: 'db_operation_in_loop: a pseudo comment to accept one statement'
summary: 'the rule has no pseudo comment, so a deliberate SELECT in a loop can only be accepted by excluding the whole file - admin-cockpit excludes files for it'
priority: high
state: open
first_seen: 2026-11-29
checked_upstream: 2026-12-14
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/admin-cockpit abaplint.jsonc:137, db_operation_in_loop file excludes'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same'
  - 'measured 2026-12-26 on 2.120.154: SELECT in a LOOP with "#EC CI_IN_LOOP behind it is still reported; one addon repository excludes four files for it'
---

# `db_operation_in_loop` without a pseudo comment

A database read in a loop is sometimes the right choice (a small, bounded
loop). The rule can only be switched off per file, which hides every other
finding in that file.

## Proposal

A pseudo comment (for example `"#EC DB_IN_LOOP` or the code inspector's
`"#EC CI_IN_LOOP`) that accepts the one statement.
