---
target: abaplint
title: 'Report a statement that reassigns the field symbol or reference of the LOOP it is in'
summary: 'inside `LOOP AT ... ASSIGNING <fs>`: `ASSIGN ... TO <fs>`, `UNASSIGN <fs>` and the `ASSIGNING <fs>` addition of INSERT / APPEND / COLLECT / MODIFY / READ TABLE - the extended program check reports the first two with priority 1, all of them are the runtime error ITAB_ILLEGAL_REG; inside `LOOP AT ... REFERENCE INTO dref` the same for `CLEAR dref` and every other write to `dref` (MOVE_TO_LOOP_REF); abaplint 2.120.125 reports none of them'
priority: medium
state: done
done: 2026-12-11
filed: https://github.com/abaplint/abaplint/pull/5058
first_seen: 2026-12-10
checked_upstream: 2026-12-11
upstream: abaplint/abaplint
evidence:
  - 'abap-util/abap-pdf#13 (2026-12-10): an ATC run on a consumer system on S/4HANA reported, with priority 1, "Use of ASSIGN or UNASSIGN on field symbol ... forbidden" for an `UNASSIGN <repeat>` inside `LOOP AT ... ASSIGNING <repeat>`; the same finding several times in a second catalog of the same landscape. abaplint green'
  - 'abap-util/technical-api#181 (2026-12-10): `INSERT <line> INTO TABLE <keep> ASSIGNING <line>` inside the loop over `<line>` ended a unit test on the same system with ITAB_ILLEGAL_REG, in two loops of one method. abaplint green, the transpiled unit run green (runtime-loop-field-symbol-reassign)'
  - 'probed 2026-12-10 against abaplint 2.120.125 with every default rule on (`abaplint -d`, 245 rules, loop_target_misuse among them) on an isolated class with both shapes: no finding on either statement; control - 13 other rules reported on the same file'
  - 'a throwaway scan of the six repositories of that day (about 700 .abap files) for the three statement shapes inside the loop of the same field symbol: the three sites above and no other'
  - 'fix filed 2026-12-10 as abaplint/abaplint#5058: loop_target_misuse option reassignedInLoop (default true) reports ASSIGN ... TO <fs>, UNASSIGN <fs> and INSERT/APPEND/COLLECT/MODIFY/READ TABLE ... ASSIGNING <fs> for the field symbol of an enclosing LOOP ... ASSIGNING; 11 new cases plus option-off, defaults and message tests, 8 fail without the change, the full core suite passes (19739)'
  - 'abaplint/abaplint#5058 merged 2026-12-10 (released in v2.120.143) - covers the field symbol of LOOP ... ASSIGNING only; the LOOP ... REFERENCE INTO part added 2026-12-11 (CLEAR dref and other writes to dref, MOVE_TO_LOOP_REF) is still open'
  - 'abap-util/business-api#29 (2026-12-11): seven unit tests ended on a consumer system on S/4HANA in runtime errors - six ITAB_ILLEGAL_REG from `UNASSIGN <row>` inside `LOOP AT ... ASSIGNING <row>`, one MOVE_TO_LOOP_REF ("illegal assignment to dref in a LOOP ... REFERENCE INTO dref") from `CLEAR dref` inside `LOOP AT ... REFERENCE INTO dref`, both in the "found it" idiom; 13 such loops in six classes, abaplint and the transpiled unit run green. The repository was not among the six of the scan above'
  - 'probed 2026-12-11 against abaplint 2.120.125 with every default rule on (`abaplint -d`): no finding on `UNASSIGN <fs>` in the loop of `<fs>`, nor on `CLEAR dref` in `LOOP ... REFERENCE INTO dref`'
  - 'abaplint/abaplint#5058 merged 2026-12-10'
---

# Report a statement that reassigns the field symbol or reference of the LOOP it is in

## Motivation

```abap
LOOP AT lt_element ASSIGNING <repeat>.
  IF <repeat>-name = lv_name.
    EXIT.
  ENDIF.
  UNASSIGN <repeat>.                                  " extended check, priority 1; runtime error ITAB_ILLEGAL_REG
ENDLOOP.

LOOP AT lt_stock REFERENCE INTO lr_stock.
  IF lr_stock->matnr = lv_matnr.
    EXIT.
  ENDIF.
  CLEAR lr_stock.                                     " runtime error MOVE_TO_LOOP_REF
ENDLOOP.

LOOP AT signature ASSIGNING <line>.
  INSERT <line> INTO TABLE <keep> ASSIGNING <line>.   " runtime error ITAB_ILLEGAL_REG
ENDLOOP.
```

The field symbol of a running loop belongs to the loop, and so does the
reference variable of `LOOP ... REFERENCE INTO`. Pointing either elsewhere is
refused by the kernel - for the field symbol also as the `ASSIGN` /
`UNASSIGN` finding of the extended program check. None of it needs type
information: the loop names its target, and the statement names the same
one.

## Proposal

A fifth check of `loop_target_misuse` (option `reassignedInLoop`, default
true), or a rule of its own: between `LOOP AT ... ASSIGNING <fs>` and its
`ENDLOOP`, report

- `ASSIGN ... TO <fs>` and `UNASSIGN <fs>`,
- `INSERT`, `APPEND`, `COLLECT`, `MODIFY` and `READ TABLE` with
  `ASSIGNING <fs>`;

and between `LOOP AT ... REFERENCE INTO dref` and its `ENDLOOP`

- `CLEAR dref`, `FREE dref`, `dref = ...`, `GET REFERENCE OF ... INTO dref`,
- the `REFERENCE INTO dref` addition of another table statement.

The fix is a second field symbol or reference, or - for the "found it" idiom
of the first two examples - looping with another one and assigning the result
on the match (`ASSIGN <hit> TO <row>.` / `lr_row = lr_hit.`, then `EXIT`).

## Not reported

- The same field symbol or reference after `ENDLOOP`, or in another method.
- `LOOP ... INTO wa`: a work area may be set inside the loop.
- A write to the row a reference points at (`dref->field = ...`): that is the
  table row, not the reference.
- A nested `LOOP ... ASSIGNING <fs>` over the same field symbol - check 2 of
  `loop_target_misuse` reports that already.
- An inline `FIELD-SYMBOL(<fs>)` declared by the inner statement with another
  name.

## Where

`packages/core/src/rules/loop_target_misuse.ts` - the rule already tracks the
target of each open loop. **Effort:** S.
