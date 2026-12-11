---
target: abaplint
title: 'rename: CDS and RAP objects (DDLS, BDEF, SRVD, SRVB)'
summary: 'abaplint/abaplint#5016, #5017 and #5036 (merged 2026-12-08 to 2026-12-10) rename DDLS, BDEF, SRVD and SRVB and the references to them in ABAP (SELECT FROM, EML, TYPE TABLE FOR ...) - what blocked the namespace rename of rap-ext and samples-stack'
priority: high
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/5036
upstream: abaplint/abaplint
first_seen: 2026-11-26
checked_upstream: 2026-12-10
evidence:
  - 'abaplint 2.120.120 Renamer.factory: no DDLS, BDEF, SRVD, SRVB'
  - 'audit 2026-11-26 (backlog item abap2ui5-addon-rename-gaps): rap-ext - two CDS views (DDLS), no namespace rename'
  - 'samples-stack origin/main 7538290: 14 ddls, 9 bdef, z2ui5_sd_smps_tck.srvd.xml, z2ui5_sb_smps_tck.srvb.xml (src/05/01); classes reference them in SELECT, EML (MODIFY/READ ENTITIES OF) and derived types - no rename (backlog item samples-rename-semantics)'
  - 'gh search 2026-11-26 (repo:abaplint/abaplint: "rename DDLS", "rename CDS"): nothing'
  - 'samples-stack DEV 2026-11-26: npm run rename (the shared scripts/rename.mjs) leaves out src/03, 04, 05, 11, 12 (DDLS/BDEF and the EML naming them) and src/13 (EML on the business object of src/03) via package.json config.renameSkip - 47 files renamed, 0 issues, the six packages printed as not renamed on every run'
  - 'abaplint/abaplint#5016 (2026-12-08): renames DDLS - files, DDLNAME, the entity name in DDLS/DDLX/DCLS/BDEF/SRVD sources (whole name, case kept) and the DDIC references in ABAP written with the entity name; a DDLS with a BDEF of the same name is refused. Measured on rap-ext (two DDLS, no BDEF/SRVD/SRVB): both renamed, no old name left, check_syntax 880 before and after. Left for samples-stack: BDEF (and the EML naming it), SRVD, SRVB'
  - 'abaplint/abaplint#5016 merged 2026-12-08: the DDLS part. Open: BDEF (and the EML naming it), SRVD, SRVB - what samples-stack needs'
  - 'abaplint/abaplint#5017 (2026-12-08, open): renaming a DDLS renames the BDEF of the same name with it - files, NAME and links of its XML, CLSDEFINT of the behavior pools, the name in EML, FOR BEHAVIOR OF and after FOR (derived types, handler methods); the CLI drops a BDEF renamed with its DDLS. Measured on samples-stack 4dc3733: all 9 DDLS with a BDEF renamed, check_syntax 1080 before and after, old names left only in comments and literals. Left: SRVD, SRVB'
  - 'abaplint/abaplint#5017 merged 2026-12-09: the BDEF part. Open: SRVD, SRVB'
  - 'abaplint/abaplint#5036 (2026-12-09, open): renames SRVD - files, NAME and SOURCE_URI, the name in define service, and the SRVD_REF (NAME, URI) in every service binding - and SRVB - file, NAME of the metadata and of the binding implementation, SERVICE_NAME, and the G4BA service group of the same name (file, GROUP_ID, EXTERNAL_GROUP_ID). 7 new cases fail before and pass after, 19593 passing. Not yet measured on samples-stack'
  - 'abaplint/abaplint#5036 merged 2026-12-10: SRVD and SRVB, with that DDLS, BDEF, SRVD and SRVB are all renamed. Not measured on samples-stack after the merge'
---

# rename: CDS and RAP objects

## Why

Every repository of the abap2UI5 ecosystem has to be renameable. Two are
blocked by CDS/RAP objects:

- **rap-ext** - two CDS views.
- **samples-stack** - RAP packages (`src/03`, `src/04`, `src/05`, ...):
  root view entities `Z2UI5_R_SMPS_*`, their behavior definitions, a service
  definition and binding.

## Proposed

Renamers for `DDLS`, `BDEF`, `SRVD`, `SRVB` (in that order of need):

- DDLS: the entity name (`define view entity`), the SQL view name where there
  is one (16 characters), associations and `select from` of other renamed
  entities, and the ABAP references (`SELECT ... FROM`, `TYPE`, `READ
  ENTITIES OF`, `TYPE TABLE FOR CREATE`, ...);
- BDEF: its name (= the root entity), `implementation in class` (a renamed
  class), the draft table and persistent table names, `with draft;` targets;
- SRVD/SRVB: `expose <entity>`, the binding's service definition.

The parser already reads DDLS and BDEF, so the references are known.
