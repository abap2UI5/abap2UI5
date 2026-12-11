---
target: abaplint
title: 'Report a literal that is no valid date where a TYPE d is built from it'
summary: 'CONV d( `20240230` ) - SLIN "The value 20240230 does not match type D. Admissible: 20240229 (yyyymmdd)"; abaplint reports nothing'
priority: low
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/5060
first_seen: 2026-11-30
checked_upstream: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'abap-util/technical-api#147: a user''s pull (2026-11-30) warned on a test class of zabaputil_cl_util_context: "The value "20240230" does not match type "D". Admissible: "20240229 (yyyymmdd)"" - CONV d( `20240230` ), on purpose (the test checks that an invalid date raises); moved into a variable'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: DATA(lv_date) = CONV d( `20240230` ) - no finding'
  - 'fix filed 2026-12-10 as abaplint/abaplint#5060: new rule invalid_date_literal reports an 8-digit literal that is no valid date yyyymmdd in CONV d( ), DATA/CONSTANTS TYPE d VALUE and an assignment to a d target (00000000 and valid dates incl. 20240229 not reported; a TYPE d method parameter not covered); 20 testRule cases and a message test, 9 fail with the check disabled, the full core suite passes (19764)'
  - 'abaplint/abaplint#5060 merged 2026-12-10 (released in v2.120.143), rule invalid_date_literal'
---

# Report a literal that is no valid date where a TYPE d is built from it

```abap
DATA(lv_date) = CONV d( `20240230` ).   " SLIN: does not match type D, admissible 20240229
DATA lv_d TYPE d VALUE '20241301'.      " the same check, by the message
```

The extended check validates a literal that becomes a `d` - in `CONV d( )`, a
`VALUE` addition, an assignment to a `d` field - and reports a day or month
that does not exist. A literal like that is almost always a typo; where it is
on purpose (a test of the invalid case), the literal goes into a variable.

**Proposal.** A rule (or `check_syntax` as a warning) that reports an 8-digit
literal that is not a valid date `yyyymmdd` when it is converted to `d`:
`CONV d( lit )`, `DATA x TYPE d VALUE lit`, `x = lit` with `x TYPE d`, a `d`
formal. `00000000` is valid (initial).

**Not reported.** A literal of another length (that is a different finding),
a literal assigned to `c` or `string`, a value from a variable.

**Where.** A new rule, or `check_syntax`. **Effort:** S.

**Source.** abap-util, a user's pull on a system (2026-11-30).
