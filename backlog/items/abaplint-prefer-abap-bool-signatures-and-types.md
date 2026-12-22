---
target: abaplint
title: 'prefer_abap_bool: read method signatures, a configurable type list and a pseudo comment'
summary: 'the rule reads DATA/TYPES statements only and names four fixed types - IMPORTING iv_x TYPE flag passes, boolean, xsdboolean and char1 cannot be added, and one deliberate declaration can only be accepted by excluding its file; abap2UI5 decides it with a generic_regex line pattern instead'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5228
done: 2026-12-21
checked_upstream: 2026-12-20
first_seen: 2026-12-03
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 abaplint.jsonc, generic_regex: a line pattern refuses fourteen boolean-looking dictionary types after TYPE, with a self-made "#EC BOOL_OK marker for the one test declaration that needs an xsdboolean'
  - 'probed 2026-12-03 with abaplint 2.120.125 and the steampunk-2305-api-intersect-702 dependency: DATA x TYPE flag / xfeld / boole_d / sap_bool is reported; DATA x TYPE boolean / xsdboolean / char1 is not reported by any rule'
  - 'forbidden_void_type does not cover the gap: with the dependency loaded boolean, char1, flag, xfeld and xsdboolean are known types, not void ones, and the rule reports void references only'
  - 'read in the rule source (prefer_abap_bool.js, 2.120.125): the statements collected are Data, ClassData, Constant, Type and FieldSymbol - no method definition'
  - 'abaplint/abaplint#5212 (opened 2026-12-20), the signature half only: parameters of METHODS, CLASS-METHODS, EVENTS, CLASS-EVENTS and FORM typed XFELD/SAP_BOOL/BOOLE_D/FLAG are reported, with the quick fix. 16 new tests and 3 fix tests, 14 failed on main ab40847b6; full core suite and lint green. The configurable type list and the pseudo comment stay open'
  - 'abaplint/abaplint#5212 merged 2026-12-21, not yet in a release (2.120.149 is the latest): the configurable type list and the pseudo comment are still open'
  - 'abaplint/abaplint#5212 released in 2.120.150 (2026-12-21); the rest - option types (quick fix for the four defaults only) and the pseudo comment "#EC PREFER_ABAP_BOOL - in abaplint/abaplint#5228 (opened 2026-12-21), 22 new tests, 12 failed on main 6994cad15'
  - 'abaplint/abaplint#5228 merged 2026-12-21; not yet in a release (2.120.150 is the latest)'
  - 'abaplint/abaplint#5228 released in 2.120.151 (2026-12-21)'
---

# `prefer_abap_bool`: signatures, a configurable list, a pseudo comment

Clean ABAP asks for `abap_bool` as the one boolean type, and
`prefer_abap_bool` is the rule for it. A repository that wants to hold itself
to exactly that cannot do it with the rule today, for three reasons.

## Current behaviour

```abap
DATA lv_a TYPE flag.                       " reported
METHODS m IMPORTING iv_a TYPE flag.        " not reported
DATA lv_b TYPE boolean.                    " not reported
DATA lv_c TYPE xsdboolean.                 " not reported
```

1. **Signatures are not read.** The rule collects `DATA`, `CLASS-DATA`,
   `CONSTANTS`, `TYPES` and `FIELD-SYMBOLS` statements. A parameter typed
   `flag` in `METHODS` / `CLASS-METHODS` passes - and a signature is where a
   boolean type is most visible to a caller.
2. **The list is fixed** to `XFELD`, `SAP_BOOL`, `BOOLE_D`, `FLAG`. `BOOLEAN`,
   `ABAP_BOOLEAN`, `CHAR1`, `XSDBOOLEAN` and the like cannot be added.
   `forbidden_void_type` does not help: it reports void types only, and with
   a dependency loaded these are known types.
3. **No pseudo comment.** A declaration that needs the other type on purpose
   can only be accepted by excluding its whole file.

The workaround is `generic_regex` with a pattern over `TYPE <name>`, which
reads raw lines: it also matches comments and string literals, and misses a
declaration whose type stands on the next line.

## Proposal

- Also read the parameters of `METHODS` and `CLASS-METHODS` (and of `FORM`
  and `EVENTS`, if cheap) - same message, same list. This half is a gap
  rather than a new feature.
- An option `types` (uppercase names; default the four of today) so a
  repository can extend the list. The default does not change for anybody.
  (Not needed if a general `forbidden_types` rule exists -
  `abaplint-forbidden-types`; the signature half above stands either way.)
- A pseudo comment, for example `"#EC PREFER_ABAP_BOOL`, that accepts one
  statement.

## Must not report

- `XSDBOOLEAN` by default. It is not a style choice only: a serializer and
  `CALL TRANSFORMATION` treat it differently from `abap_bool`, and
  `xsdbool( )` returns it. It belongs in a repository's own `types`, never in
  the default.
- A type that merely contains one of the names (`ty_flag`, `zif_x=>flag`):
  only the bare dictionary name.

## Quick fix

The fix replaces the type name with `abap_bool`. For a type added through
`types` that can change behaviour (`xsdboolean`), so the fix should be offered
for the default list only.

**Where.** `prefer_abap_bool`. **Effort:** S.
