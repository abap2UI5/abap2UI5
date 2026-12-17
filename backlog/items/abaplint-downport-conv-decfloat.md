---
target: abaplint
title: 'The 702 downport does not know the type of CONV #( ) for a decfloat16 or decfloat34 parameter'
summary: 'm( CONV #( `1.5` ) ) with a parameter TYPE decfloat34 is reported as "Downport CONV, type of # not known" and left as it is - the same call with TYPE i, string or f is outlined into DATA temp1 TYPE ...'
priority: medium
state: done
first_seen: 2026-12-14
upstream: abaplint/abaplint
filed: https://github.com/abaplint/abaplint/pull/5146
checked_upstream: 2026-12-16
done: 2026-12-16
evidence:
  - 'merged 2026-12-16 as abaplint/abaplint#5146 (main 8f37bd43f), in no release yet (latest 2.120.146)'
  - 'filed 2026-12-16 as abaplint/abaplint#5146 on main e50e07705: DDIC.lookupBuiltinType gave DECFLOAT16/DECFLOAT34 no qualified name (I, F, STRING ... get their own), so CONV # found no type; 2 lines in ddic.ts, VALUE #, COND # and inline DATA( ) were already fine at v702; 5 new tests fail without it, core suite 20991 passing'
  - 'abap-util/technical-api a16ea01 (2026-12): a unit test passed val = CONV #( `12.345` ) to a method with val TYPE decfloat34; the downport reported the type of # as not known, and through abaplint-downport-open-issue-blocks-other-file that broke the 702 gate of the whole class. Fixed by writing CONV decfloat34( ... ) (abap-util/technical-api#191)'
  - 'probed 2026-12-14 with abaplint 2.120.145 (latest on npm), syntax v702, rule downport, --fix: lv = zcl_repro=>round2( CONV #( `1` ) ). with round2 IMPORTING val TYPE i, string or f becomes DATA temp1 TYPE <type>. temp1 = `1`. and 0 issues; with TYPE decfloat16 or decfloat34 it stays and is reported as "Downport CONV, type of # not known" - positional, named (val = CONV #( ... )), with a second parameter, and as EXPORTING val = CONV #( ... ) of a static call alike'
  - 'released 2026-12-17 in @abaplint/core and @abaplint/cli 2.120.147 (git tag --contains of the merge commit)'
---

# The 702 downport: `CONV #( )` into a decfloat parameter

```abap
CLASS-METHODS round2
  IMPORTING val           TYPE decfloat34
  RETURNING VALUE(result) TYPE i.
...
lv = zcl_repro=>round2( CONV #( `1` ) ).
```

`--fix` at v702 leaves the statement and reports
"Downport CONV, type of # not known". The type is known - it is the type of
the parameter - and the same call with `TYPE i`, `string` or `f` is outlined:

```abap
DATA temp1 TYPE i.
temp1 = `1`.
lv = zcl_repro=>round2( temp1 ).
```

`decfloat16` and `decfloat34` exist in 7.02, so the outlining works there too.
Probably the type-to-text step of the outlining has no case for the
`DecFloat16Type` / `DecFloat34Type`.

## Proposal

Outline with `DATA temp1 TYPE decfloat34.` (`decfloat16`) as for the other
built-in types.

## Must not change

A `CONV #` whose type really is not known (a generic parameter, a void type)
is still reported.
