---
target: abaplint
title: 'check_syntax: offset/length on a STRING component in a LOOP ... WHERE'
summary: 'LOOP AT t INTO s WHERE name(1) <> `%` with name TYPE string - the system refuses "Offsets or lengths cannot be specified for fields of type STRING or XSTRING in the current statement" (an error); abaplint accepts it'
priority: medium
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4976
first_seen: 2026-12-01
upstream: abaplint/abaplint
evidence:
  - 'one pull of a downstream app repository into a consumer system (2026-12-01): "Offsets or lengths cannot be specified for fields of type "STRING" or "XSTRING" in the current statement" (error, compilation canceled) on LOOP AT ls_result-fields INTO DATA(ls_field) WHERE value IS NOT INITIAL AND name(1) <> `%`, name TYPE string. Fixed with a CP test in the loop body'
  - 'probed 2026-12-01 against abaplint 2.120.127, every rule on from `abaplint --default`, open-abap-core as dependency, syntax v757, an isolated project with control findings firing (inline_packed_computation, no_public_attributes): the same LOOP over a table of BEGIN OF name TYPE string, value TYPE string - no finding'
  - 'filed 2026-12-06 as abaplint/abaplint#4976; a check_syntax build of the branch reports nothing across the 15 ecosystem repositories - the one known case was rewritten before'
  - 'merged 2026-12-06 as abaplint/abaplint#4976'
---

# check_syntax: offset/length on a STRING component in a LOOP ... WHERE

```abap
TYPES: BEGIN OF ty_s_field,
         name  TYPE string,
         value TYPE string,
       END OF ty_s_field.
DATA lt_field TYPE STANDARD TABLE OF ty_s_field WITH EMPTY KEY.

LOOP AT lt_field INTO DATA(ls_field) WHERE name(1) <> `%`.   " system: no offset/length on STRING here
ENDLOOP.

LOOP AT lt_field INTO ls_field.
  IF ls_field-name CP `%*`.                                   " fine
    CONTINUE.
  ENDIF.
ENDLOOP.
```

Offset and length on a `string`/`xstring` are allowed only in some operand
positions (a read position of an assignment, for example), not in the
condition of `LOOP ... WHERE` (nor `READ TABLE ... WITH KEY`, `DELETE ...
WHERE`, `MODIFY ... WHERE`). The statement does not activate. abaplint
accepts the offset like any other read.

**Proposal.** In `check_syntax`, report an offset/length specification on a
component of type `string` or `xstring` in the `WHERE` of `LOOP`, `DELETE`,
`MODIFY` and in the key of `READ TABLE`.

**Not reported.** The same on a `c`, `n` or `x` component; offset/length on
a string in an ordinary assignment or comparison outside these statements.

**Where.** `check_syntax`. **Effort:** S. The list of statements needs a probe
on a system.

**Source.** A consumer system, one pull of a downstream app repository.

Related: `abaplint-string-offset-unguarded` (the runtime side of an offset on
a string).
