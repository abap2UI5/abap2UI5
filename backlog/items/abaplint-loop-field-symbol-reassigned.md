---
target: abaplint
title: 'Report a statement that reassigns the field symbol of the LOOP it is in'
summary: 'inside `LOOP AT ... ASSIGNING <fs>`: `ASSIGN ... TO <fs>`, `UNASSIGN <fs>` and the `ASSIGNING <fs>` addition of INSERT / APPEND / COLLECT / MODIFY / READ TABLE - the extended program check reports the first two with priority 1, the third is the runtime error ITAB_ILLEGAL_REG; abaplint 2.120.125 reports none of them'
priority: medium
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/5058
first_seen: 2026-12-10
checked_upstream: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'abap-util/abap-pdf#13 (2026-12-10): an ATC run on a consumer system on S/4HANA reported, with priority 1, "Use of ASSIGN or UNASSIGN on field symbol ... forbidden" for an `UNASSIGN <repeat>` inside `LOOP AT ... ASSIGNING <repeat>`; the same finding several times in a second catalog of the same landscape. abaplint green'
  - 'abap-util/technical-api#181 (2026-12-10): `INSERT <line> INTO TABLE <keep> ASSIGNING <line>` inside the loop over `<line>` ended a unit test on the same system with ITAB_ILLEGAL_REG, in two loops of one method. abaplint green, the transpiled unit run green (runtime-loop-field-symbol-reassign)'
  - 'probed 2026-12-10 against abaplint 2.120.125 with every default rule on (`abaplint -d`, 245 rules, loop_target_misuse among them) on an isolated class with both shapes: no finding on either statement; control - 13 other rules reported on the same file'
  - 'a throwaway scan of the six repositories of that day (about 700 .abap files) for the three statement shapes inside the loop of the same field symbol: the three sites above and no other'
  - 'fix filed 2026-12-10 as abaplint/abaplint#5058: loop_target_misuse option reassignedInLoop (default true) reports ASSIGN ... TO <fs>, UNASSIGN <fs> and INSERT/APPEND/COLLECT/MODIFY/READ TABLE ... ASSIGNING <fs> for the field symbol of an enclosing LOOP ... ASSIGNING; 11 new cases plus option-off, defaults and message tests, 8 fail without the change, the full core suite passes (19739)'
  - 'abaplint/abaplint#5058 merged 2026-12-10 (after v2.120.142)'
---

# Report a statement that reassigns the field symbol of the LOOP it is in

## Motivation

```abap
LOOP AT lt_element ASSIGNING <repeat>.
  IF <repeat>-name = lv_name.
    EXIT.
  ENDIF.
  UNASSIGN <repeat>.                                  " extended check, priority 1
ENDLOOP.

LOOP AT signature ASSIGNING <line>.
  INSERT <line> INTO TABLE <keep> ASSIGNING <line>.   " runtime error ITAB_ILLEGAL_REG
ENDLOOP.
```

The field symbol of a running loop belongs to the loop. Pointing it elsewhere
is reported by the extended program check when it is an `ASSIGN` or
`UNASSIGN`, and refused by the kernel when it is the `ASSIGNING` addition of
another table statement. Neither needs type information: the loop names its
field symbol, and the statement names the same one.

## Proposal

A fifth check of `loop_target_misuse` (option `reassignedInLoop`, default
true), or a rule of its own: between `LOOP AT ... ASSIGNING <fs>` and its
`ENDLOOP`, report

- `ASSIGN ... TO <fs>` and `UNASSIGN <fs>`,
- `INSERT`, `APPEND`, `COLLECT`, `MODIFY` and `READ TABLE` with
  `ASSIGNING <fs>`.

The fix is a second field symbol, or - for the "found it" idiom of the first
example - looping with another field symbol and assigning the result on the
match.

## Not reported

- The same field symbol after `ENDLOOP`, or in another method.
- `LOOP ... INTO wa` and `LOOP ... REFERENCE INTO`: a work area or a reference
  variable may be set inside the loop.
- A nested `LOOP ... ASSIGNING <fs>` over the same field symbol - check 2 of
  `loop_target_misuse` reports that already.
- An inline `FIELD-SYMBOL(<fs>)` declared by the inner statement with another
  name.

## Where

`packages/core/src/rules/loop_target_misuse.ts` - the rule already tracks the
target of each open loop. **Effort:** S.
