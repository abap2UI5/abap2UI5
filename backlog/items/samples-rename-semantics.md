---
target: abap2ui5
title: 'Sample corpora rename with the framework: what is left in samples and samples-stack, and the docs'
summary: decided 2026-11-26 that every sample corpus renames with the framework - done on main of all three (shared rename.mjs, check-rename, build-rename, all green); left are 7 class-name literals in samples (abaplint #4719), 8 packages of samples-stack that need abaplint renamers (CDS/RAP, Gateway, connectivity/MIME, authorization), and a paragraph in docs advanced/renaming.md
priority: medium
state: open
first_seen: 2026-11-26
checked_upstream: 2026-12-11
upstream: abap2UI5/samples
evidence:
  - 'samples origin/main a3b0c03, npm run rename (.github/abaplint/rename_test.jsonc) 2026-11-26: 0 issues, 294 files - pattern ^z2ui5(.*)$ -> zabap2ui5$1 over src/*.* only, abap2UI5 main a plain dependency (not renamed), no literal check; 140 literals of the form ''z2ui5_cl_smp_...'' in src (z2ui5_cl_smp_app_000 and others)'
  - 'samples-controls origin/main 415b255, the shared addon rename.mjs on a copy with the core narrowed to src/0[0-2]: "zxxxxxxxxx_cl_smpc_app_000.clas.abap:15184: the literal ''z2ui5_cl_smpc_app_599'' names Z2UI5_CL_SMPC_APP_599 - the rename does not rewrite a literal" ... "rename: 676 problem(s) in the renamed src/"; names fit (longest 24, all CLAS)'
  - 'samples-stack origin/main 7538290: BDEF, DDLS, SRVD, SRVB, SAPC, SAMC, SUSH, G4BA, SMIM objects and the SICF z2ui5_apc_smp_202689da8c04c25e7370ed1ba2 (40); 58 class-name literals'
  - 'DEV of the three corpora, 2026-11-26 - the work list done as far as abaplint carries it: samples (npm run rename is the shared scripts/rename.mjs, 294 files, 0 issues, 7 literals of z2ui5_cl_smp_app_104/105 kept and listed), samples-controls (check-rename / build-rename, 1395 files, 0 issues - the generator writes derived names), samples-stack (check-rename / build-rename, 47 files, 0 issues, 10 packages left out by config.renameSkip, each with its reason)'
  - 'samples-stack, new in that run: src/06 and src/10 cannot be renamed for a reason that is not abaplint''s - their tables z2ui5_t_smps_01 (15 characters) and z2ui5_t_smps_llm (16) leave no room under the 16 of a transparent table ("a new name is too long for its object type: TABL Z2UI5_T_SMPS_LLM -> zxxxxxxxxx_T_SMPS_LLM"); with a 5-character name the run reaches the next gap - three literals naming Z2UI5_T_SMPS_01 in the lock samples and three class names in z2ui5_cl_smps_llm_factory. Shortening a table is breaking (data); the decision is open'
  - 'samples-stack DEV 2026-11-26, maintainer decision: the two tables shortened (breaking) - Z2UI5_T_SMPS_01 -> Z2UI5_T_SLK, Z2UI5_T_SMPS_LLM -> Z2UI5_T_SAI (11 characters, the most a transparent table the rename takes may have); the lock samples read the table name from a typed row, z2ui5_cl_smps_llm_factory=>class_name( ) completes its transport names; src/06 and src/10 out of config.renameSkip - npm run rename 90 files, 0 issues, 8 packages left out; the README says how to copy the configuration row and to delete the old tables'
  - 'measured 2026-12-11, npm ci && npm run rename on a fresh checkout of each main: samples 68d5002 296 files, 0 issues, 7 literals of z2ui5_cl_smp_app_104/105 kept and listed; samples-controls 4c9daa5 1395 files, 0 issues; samples-stack 99052f5 90 files, 0 issues, 8 paths not renamed (03-05, 07, 08, 11-13, each with its reason). Points 1-3 hold on main; point 4 is still open - docs advanced/renaming.md lists the samples namespaces (smp, smps, smpc) but does not say that the samples rename with the framework, nor how'
  - 'measured 2026-12-14, npm ci && npm run rename on each main: samples 8cfca6b 296 files, 0 issues, 7 literals kept, all in z2ui5_cl_smp_app_104 / 105 (they name app_105 and app_112), listed in config.renameLiterals; samples-controls a746955 1395 files, 0 issues; samples-stack 9e2a6f4 90 files, 0 issues, 8 paths not renamed (src/03, 04, 05, 07, 08, 11, 12, 13), each with its reason in config.renameSkip. The work landed on main on 2026-11-26 (samples #910, samples-controls #302, samples-stack #119, which also brought the tables Z2UI5_T_SLK and Z2UI5_T_SAI); no repository has a branch DEV; samples has no rename_test.jsonc any more'
  - 'read 2026-12-14, abap2UI5/docs c7acb4c docs/advanced/renaming.md: names the samples segments (smp, smps, smpc); a search for renameSkip, "not renamed" and the kept literals found nothing - point 4 is open'
---

# Sample corpora and the rename

## Decision (2026-11-26)

Every repository of the ecosystem renames into a customer namespace, the
sample corpora included - a renamed abap2UI5 without its samples is an
installation nobody can try.

## Done on main (2026-11-26, measured again 2026-12-14)

All three corpora have the shared `rename.mjs` (`npm run rename`), a
`check-rename` and a `build-rename` workflow, and rename green with the full
10-character prefix:

- **samples** - 296 files. The overview derives its names.
- **samples-controls** - 1395 files. Its generator writes derived names.
- **samples-stack** - 90 files. Its two tables were shortened for it
  (breaking: `Z2UI5_T_SLK`, `Z2UI5_T_SAI`; the README says how to move the
  configuration row and delete the old tables).

## What is left

1. **samples: seven literals** in `z2ui5_cl_smp_app_104` / `105` - the sample
   instantiates its sub-apps by name, which is its lesson. They are listed in
   `config.renameLiterals`; `abaplint-rename-string-literals` (abaplint #4719,
   opt-in) would take them.
2. **samples-stack: eight packages** left out by `config.renameSkip` - `03` to
   `05` and `11` to `13` (CDS/RAP, G4BA, EML), `07` (APC/AMC, SUSH), `08`
   (SMIM). They wait for `abaplint-rename-cds-rap`,
   `abaplint-rename-gateway-objects`,
   `abaplint-rename-connectivity-mime-objects` and
   `abaplint-rename-authorization-objects`.
3. **docs `advanced/renaming.md`** - say that the samples rename with the
   framework, under which name, and which parts of samples-stack and which
   literals of samples stay behind.

Points 1 and 2 move with their abaplint items; point 3 is the next step, and
once it is written this item can close in favour of those items.

## Reproduce

    cd samples && npm ci && npm run rename           # 7 literals kept, listed
    cd samples-stack && npm ci && npm run rename     # 8 paths not renamed, each with its reason
