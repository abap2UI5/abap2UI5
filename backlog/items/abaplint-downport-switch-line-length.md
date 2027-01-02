---
target: abaplint
title: 'The 702 downport joins a multi-line branch of SWITCH onto one line over 255 characters'
summary: 'a SWITCH branch whose value is a multi-line && comes out of the downport as one line, 306 characters in the example - the source does not activate; #5009 repaired xsdbool, boolc and COND, SWITCH still joins'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/5405
done: 2026-12-31
first_seen: 2026-12-26
checked_upstream: 2026-12-30
upstream: abaplint/abaplint
evidence:
  - 'a generated 7.02 distribution on 2026-12-26: three lines of over 255 characters from one SWITCH, its build red on line_length for days; the source was rewritten as CASE'
  - 'reproduced 2026-12-26 on 2.120.154, v702, rules downport and line_length, --fix: one line of 306 characters'
  - 'follow-up of abaplint-downport-line-length-joined-expressions (done, abaplint/abaplint#5009)'
  - 'filed 2026-12-30 as abaplint/abaplint#5405: operand, WHEN values and results keep their line breaks, and a kept line that starts with * gets a blank in front - it became a comment, for COND too; full core suite 34648 passing, regression without a new finding'
  - 'merged 2026-12-31 as abaplint/abaplint#5405, the kept indentation is an optional parameter that only the downport sets'
---

# The 702 downport: a SWITCH branch over 255 characters

```abap
text = SWITCH #( event
                 WHEN `A`
                 THEN |<about 95 characters> |
                   && |<about 95 characters> |
                   && |<about 95 characters>|
                 ELSE `x` ).
```

**Actual:** `temp1 = |...| && |...| && |...|.` on one line of 306 characters.
An ABAP source line has at most 255, so the class does not activate.
**Expected:** the value keeps the line breaks of the source, as COND does since
abaplint/abaplint#5009.

**Where:** `packages/core/src/rules/downport.ts`, the outlining of `SWITCH`.

## Must not change

A branch written on one line stays on one line.
