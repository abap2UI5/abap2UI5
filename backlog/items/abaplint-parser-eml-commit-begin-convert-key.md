---
target: abaplint
title: 'Parser: CONVERT KEY OF with a dynamic entity name'
summary: 'CONVERT KEY OF (entity_name) is a parser error; the static forms of COMMIT ENTITIES BEGIN/END and CONVERT KEY OF parse since #5091, the dynamic form one addon uses does not'
priority: low
state: done
filed: https://github.com/abaplint/abaplint/pull/5117
done: 2026-12-14
first_seen: 2026-11-27
checked_upstream: 2026-12-14
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/rap-ext, abaplint.jsonc and abaplint-cloud.jsonc (in place since 2026-10, still there after 11f2319): global.noIssues for three one-statement classes, "the dynamic EML statements abaplint cannot parse" - z2ui5_cl_rap_eml_key and z2ui5_cl_rap_eml_read are the two this item is about'
  - 'probed 2026-11-27 against abaplint main after 2.120.122, v758: parser_error for COMMIT ENTITIES BEGIN RESPONSES FAILED failed REPORTED reported., CONVERT KEY OF (entity_name) FROM pid TO key., COMMIT ENTITIES END., READ ENTITIES OPERATIONS operations FAILED failed REPORTED reported. - and for the static forms COMMIT ENTITIES BEGIN RESPONSE OF zi_root FAILED DATA(f) REPORTED DATA(r). and CONVERT KEY OF zi_root FROM pid TO DATA(key).'
  - 'the same probe: GET PERMISSIONS OPERATIONS and MODIFY ENTITIES OPERATIONS parse, so the third noIssues entry of rap-ext (z2ui5_cl_rap_eml_perm) is stale'
  - 'the dynamic forms in rap-ext were written from the keyword documentation and not verified on a system; the static BEGIN / END / CONVERT KEY forms are the safe part to start with'
  - 'filed 2026-12-12 as abaplint/abaplint#5091: COMMIT ENTITIES BEGIN / END and CONVERT KEY OF ... FROM ... TO parse at v754 and up (not KeyUser), CONVERT KEY declares its inline target; READ ENTITIES OPERATIONS already parsed in 2.120.144; 14 new tests fail without the change, the full core suite passes (20055)'
  - 'abaplint/abaplint#5091 merged 2026-12-13 (efe705b23), not yet released (2.120.145 is the latest): ConvertKey takes a NamespaceSimpleName, so CONVERT KEY OF (entity_name) FROM pid TO key. - the form of z2ui5_cl_rap_eml_key in rap-ext - is still a parser error; that form is from the keyword documentation and not verified on a system, so what is left waits for a system check'
  - 'filed 2026-12-14 as abaplint/abaplint#5117: ConvertKey takes Dynamic in place of the entity name, the syntax check reads the variable in it; 6 new tests fail without the change, the full core suite passes (20204); the PR says the form is from the keyword documentation and not run on a system'
  - 'abaplint/abaplint#5117 merged 2026-12-14 10:59 UTC; not in a release yet - the latest, 2.120.145, was published 2026-12-12'
---

# Parser: `CONVERT KEY OF` with a dynamic entity name

```abap
CONVERT KEY OF (entity_name) FROM pid TO key.
```

A parser error. Since abaplint/abaplint#5091 the static forms parse:
`COMMIT ENTITIES BEGIN` / `END` and `CONVERT KEY OF zi_root FROM pid TO
DATA(key).`, and `READ ENTITIES OPERATIONS` already parsed before.
`statements/convert_key.ts` takes a `NamespaceSimpleName` only.

## Proposal

Accept a dynamic entity name in `ConvertKey`, once a system confirmed the
form; rap-ext wrote it from the keyword documentation.

## Must not change

The static `CONVERT KEY OF`, plain `COMMIT ENTITIES` and the existing
`CONVERT` statements.

Related: `abaplint-downport-rap-eml` is about EML in the 7.02 downport, not
about parsing it.
