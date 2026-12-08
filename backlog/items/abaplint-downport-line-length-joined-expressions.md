---
target: abaplint
title: 'The 702 downport joins xsdbool( ) / boolc( ), COND and multi-line && onto one line over 255 characters'
summary: 'after #4720 a VALUE row or an INSERT keeps its line breaks, but an outlined xsdbool/boolc and a COND or structure VALUE with a multi-line && still come out as one line of 283-316 characters - and a 702 config without line_length stays green'
priority: medium
state: done
done: 2026-12-08
filed: https://github.com/abaplint/abaplint/pull/5009
first_seen: 2026-11-29
checked_upstream: 2026-11-29
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons: abap-agent-runtime llm_claude:115, snapshot:2091, :3180; abap-cloud-gui alv:4426, list:1107; layout-management layo_manager:1737 (316 characters, the 702 gate said 0 issues - its 702 config has no line_length); admin-cockpit cockpit_app:3121, 4030, 4248 and session testclasses:1033 (292 and 283 characters) - all split their expressions by hand'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same'
  - 'filed 2026-12-08 as abaplint/abaplint#5009: reproduced on abaplint main after 2.120.137 - an outlined xsdbool( ) 311 characters, a COND with a multi-line && 264; the structure VALUE case no longer joins on that main'
  - 'merged 2026-12-08 as abaplint/abaplint#5009'
---

# The 702 downport: lines over 255 characters

A line over 255 characters does not import into a system. #4720 keeps the
line breaks of `VALUE` rows and `INSERT`/`APPEND` sources. Still joined onto
one line:

- the outlined `xsdbool( )` / `boolc( )` with a long condition,
- a `COND` or a structure `VALUE` whose operand is a multi-line `&&`.

## Proposal

Keep the source's line breaks in these outlinings as well, or break the
generated statement before 255 characters.
