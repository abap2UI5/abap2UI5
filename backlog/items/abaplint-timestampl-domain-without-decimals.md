---
target: abaplint
title: 'check_syntax: "Cannot apply TIMESTAMP to this type" for TYPE timestampl when the domain has no DECIMALS'
summary: '|{ val TIMESTAMP = ISO }| with val TYPE timestampl is reported since 2.120.152 against abapedia/steampunk-2305-api(-intersect-702): the domain TZNTSTMPL there has no DECIMALS, so TIMESTAMPL is taken as p LENGTH 11 DECIMALS 0, although the data element carries DECIMALS 000007'
priority: high
state: done
filed: https://github.com/abapedia/steampunk-2305-api/pull/1
done: 2026-12-30
first_seen: 2026-12-26
checked_upstream: 2026-12-29
upstream: abaplint/abaplint
evidence:
  - 'regression, measured 2026-12-26 with check_syntax at v750 and the dependency abapedia/steampunk-2305-api-intersect-702: 2.120.151 reports nothing, 2.120.152, 2.120.153 and 2.120.154 report "Cannot apply TIMESTAMP to this type (PackedType)"; TYPE timestamp and TYPE p LENGTH 11 DECIMALS 7 give no finding'
  - 'found independently in three groups of repositories on 2026-12-26 while moving the pin to 2.120.154: three addon repositories with their own copy of a time stamp helper have the finding, two of them stay on 2.120.151 because of it'
  - 'with DECIMALS 000007 added to tzntstmpl.doma.xml in a local copy of the dependency the finding is gone; with open-abap-core, whose domain has the decimals, there is none'
  - 'the four packed domains (DEC, CURR, QUAN) of that dependency all lack DECIMALS'
  - 'proposal 1 filed as abaplint/abaplint#5369, closed 2026-12-30 without a merge: the maintainers want the dependency corrected, not abaplint'
  - 'abapedia/steampunk-2305-api-intersect-702#8 adds DECIMALS 000007 to the domains TZNTSTMPL and XSDDATETIME_LONG_Z, merged 2026-12-30 - who depends on it has no finding any more'
  - 'the same change for the other two exports, open since 2026-12-30: abapedia/steampunk-2305-api#1 and abapedia/steampunk-2305-api-intersect-740#4; measured in all three: no finding on TYPE timestampl, every packed data element has its own decimals'
  - 'abapedia/steampunk-2305-api#1 and abapedia/steampunk-2305-api-intersect-740#4 merged 2026-12-30, so all three exports have the decimals'
---

# `TIMESTAMP =` on `TYPE timestampl` is reported as a wrong type

```abap
METHODS run
  IMPORTING val           TYPE timestampl
  RETURNING VALUE(result) TYPE string.

METHOD run.
  result = |{ val TIMESTAMP = ISO }|.
ENDMETHOD.
```

Configuration: `check_syntax`, `v750` (Cloud as well), dependency
`https://github.com/abapedia/steampunk-2305-api-intersect-702`.

**Actual:** `Cannot apply TIMESTAMP to this type (PackedType) (check_syntax)`.
**Expected:** no finding, the statement activates.

## Cause

`isTimestamp( )` in `packages/core/src/abap/5_syntax/expressions/string_template.ts`
accepts a packed type of length 8 without decimals or of length 11 with 7. The
data element `TIMESTAMPL` refers to the domain `TZNTSTMPL`. In the dependency
the domain has `LENG` 21 and no `DECIMALS`, the data element has `DECIMALS`
000007. `packages/core/src/objects/data_element.ts` takes the type from the
domain only, which gives length 11 with 0 decimals.

## Proposal

One of these is enough:

1. `data_element.ts`: when the domain has no `DECIMALS`, use the ones of the
   data element. This also repairs every other packed type of the dependency.
2. `string_template.ts`: accept a packed type whose DDIC name is `TIMESTAMPL` or
   `TZNTSTMPL` whatever its decimals - the rule `timestampl_to_timestamp` has
   that name fallback already.

Independent of abaplint, the export of the abapedia dependencies could carry
the `DECIMALS` of the domains.

## Must not change

A packed type of another length or number of decimals, declared as such, is
still reported.

**Related:** `abaplint-syntax-format-option-generic-operand`,
`abaplint-timestampl-to-timestamp` (both done).
