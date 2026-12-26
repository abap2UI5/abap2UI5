---
target: abaplint
title: 'The 702 downport and definitions_top leave blanks at the end of a line'
summary: 'moving INTO or dropping FIELDS * leaves a line of blanks, and definitions_top leaves the blank in front of a moved DATA - abapGit strips trailing blanks, so the next pull shows a diff'
priority: high
state: open
first_seen: 2026-12-26
upstream: abaplint/abaplint
evidence:
  - 'several addon repositories ran a sed over the downported source for it until 2026-12-26; whitespace_end in the same --fix run cleans it as well'
  - 'reproduced 2026-12-26 on 2.120.154, v702, --fix, all three shapes below'
  - 'the upstream tracker was not searched (not reachable from the session that found it) - search before filing'
---

# Blanks at a line end after `--fix`

1. `definitions_top` moves an outlined `DATA` out of a line that starts with
   another statement:

   ```abap
   IF iv IS NOT INITIAL. rv = condense( CONV string( iv ) ). ENDIF.   " iv TYPE any
   ```

   leaves `IF iv IS NOT INITIAL. ` with a blank at the end.
2. `downport`, `FIELDS *` on a line of its own: the line stays, blanks only.
3. `downport`, `SELECT * ... WHERE ... INTO CORRESPONDING FIELDS OF TABLE @result.`:
   `INTO` moves up behind `FROM`, its old line stays, blanks only.

**Expected:** no blank at a line end, and an emptied line goes.

**Where:** `packages/core/src/rules/definitions_top.ts` and `downport.ts`.
**Until then:** `"whitespace_end": true` in the 702 config cleans all three.

## Must not change

Blank lines and trailing blanks the source had before.
