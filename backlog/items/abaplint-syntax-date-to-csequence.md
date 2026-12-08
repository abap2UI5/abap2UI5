---
target: abaplint
title: 'check_syntax: a field of type D, T or N is not a CSEQUENCE'
summary: 'cl_abap_dyn_prg=>quote( iv_date ) with iv_date TYPE d is refused on the system ("The type D of IV_DATE_FROM is not compatible with the type CSEQUENCE of VAL") - csequence is c and string only; abaplint takes d as character-like'
priority: medium
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4977
first_seen: 2026-11-30
checked_upstream: 2026-11-30
upstream: abaplint/abaplint
evidence:
  - 'abap-util/business-api#22: a user''s pull (2026-11-30) refused zabaputil_cl_bus_sd_delivery->read_open_items with "The type "D" of "IV_DATE_FROM" is not compatible with the type "CSEQUENCE" of "VAL"" - `cl_abap_dyn_prg=>quote( iv_date_from )`, iv_date_from TYPE d. Fixed with CONV string( )'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: a method `quote IMPORTING val TYPE csequence` called with a TYPE d - no finding'
  - 'searched abaplint/abaplint issues 2026-11-30 for csequence: #2657 (infer csequence to string) and #806 are other questions, nothing on this'
  - 'filed 2026-12-06 as abaplint/abaplint#4977 (d, t, n and flat structures into a csequence formal); a check_syntax build of the branch adds no finding across the 15 ecosystem repositories'
  - 'merged 2026-12-06 as abaplint/abaplint#4977'
---

# check_syntax: a field of type D, T or N is not a CSEQUENCE

```abap
CLASS-METHODS quote IMPORTING val TYPE csequence RETURNING VALUE(result) TYPE string.
...
DATA iv_date TYPE d.
result = quote( iv_date ).
" system: The type "D" of "IV_DATE" is not compatible with the type "CSEQUENCE" of "VAL"
```

The generic type `csequence` stands for `c` and `string` only. `d`, `t` and
`n` are character-like (`clike`) but not `csequence`, so a field of one of
them is refused as the actual of a `csequence` formal - the kernel says *not
compatible* and the class does not activate. abaplint accepts it.
`cl_abap_dyn_prg=>quote( )`, `escape_quotes( )` and many string helpers are
typed `csequence`, so a date or a NUMC passed straight into one is the usual
shape.

**Proposal.** In `check_syntax`, report an actual parameter of type `d`, `t`
or `n` (and a structure, which is `clike` but not `csequence`) for a formal
typed `csequence`.

**Not reported.** `c` and `string` of any length, a string template or a
literal, `CONV string( )`, a formal typed `clike` or `simple`.

**Where.** `check_syntax`, the generic type compatibility. **Effort:** S.

**Source.** business-api, a user's pull on a system (2026-11-30).
