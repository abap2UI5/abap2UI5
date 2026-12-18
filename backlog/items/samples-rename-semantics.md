---
target: abap2ui5
title: 'Sample corpora rename with the framework: what is left in samples and samples-stack, and the docs'
summary: 'every sample corpus renames with the framework - samples and samples-controls whole, samples-stack 98 files; with DDLS|BDEF|SRVD|SRVB|G4BA|SAPC|SAMC|SMIM in the shared rename.mjs (2026-12-16) MIME (src/08) is renamed as well; left out stay the RAP packages (16-character tables, kept by decision) and APC/AMC (a handler base class the lint dependency does not know); the docs paragraph is on main (abap2UI5/docs #496)'
priority: low
state: done
first_seen: 2026-11-26
checked_upstream: 2026-12-16
upstream: abap2UI5/samples
filed: https://github.com/abap2UI5/samples-stack/pull/142
done: 2026-12-16
evidence:
  - 'read 2026-12-16: samples #935, samples-stack #141 and docs #496 merged 2026-12-14 - the literal rewrite of samples and the docs paragraph (point 4) are on main'
  - 'measured 2026-12-16, samples-stack main efcf321 with the extended TYPES: without the skip of src/08 npm run rename 98 files, 0 issues (the two SMIM renamed); src/03-05, 11, 12 stop at the 16-character tables (Z2UI5_T_SMPS_FIL -> 21, at most 16), src/07 at the handler z2ui5_cl_smps_app_489_ws (INHERITING FROM cl_apc_wsp_ext_stateless_base, unknown to the lint dependency); branch claude/busy-maxwell-binlrr drops the src/08 skip and gives the others these reasons, npm run check green'
  - 'samples origin/main a3b0c03, npm run rename (.github/abaplint/rename_test.jsonc) 2026-11-26: 0 issues, 294 files - pattern ^z2ui5(.*)$ -> zabap2ui5$1 over src/*.* only, abap2UI5 main a plain dependency (not renamed), no literal check; 140 literals of the form ''z2ui5_cl_smp_...'' in src (z2ui5_cl_smp_app_000 and others)'
  - 'samples-controls origin/main 415b255, the shared addon rename.mjs on a copy with the core narrowed to src/0[0-2]: "zxxxxxxxxx_cl_smpc_app_000.clas.abap:15184: the literal ''z2ui5_cl_smpc_app_599'' names Z2UI5_CL_SMPC_APP_599 - the rename does not rewrite a literal" ... "rename: 676 problem(s) in the renamed src/"; names fit (longest 24, all CLAS)'
  - 'samples-stack origin/main 7538290: BDEF, DDLS, SRVD, SRVB, SAPC, SAMC, SUSH, G4BA, SMIM objects and the SICF z2ui5_apc_smp_202689da8c04c25e7370ed1ba2 (40); 58 class-name literals'
  - 'DEV of the three corpora, 2026-11-26 - the work list done as far as abaplint carries it: samples (npm run rename is the shared scripts/rename.mjs, 294 files, 0 issues, 7 literals of z2ui5_cl_smp_app_104/105 kept and listed), samples-controls (check-rename / build-rename, 1395 files, 0 issues - the generator writes derived names), samples-stack (check-rename / build-rename, 47 files, 0 issues, 10 packages left out by config.renameSkip, each with its reason)'
  - 'samples-stack, new in that run: src/06 and src/10 cannot be renamed for a reason that is not abaplint''s - their tables z2ui5_t_smps_01 (15 characters) and z2ui5_t_smps_llm (16) leave no room under the 16 of a transparent table ("a new name is too long for its object type: TABL Z2UI5_T_SMPS_LLM -> zxxxxxxxxx_T_SMPS_LLM"); with a 5-character name the run reaches the next gap - three literals naming Z2UI5_T_SMPS_01 in the lock samples and three class names in z2ui5_cl_smps_llm_factory. Shortening a table is breaking (data); the decision is open'
  - 'samples-stack DEV 2026-11-26, maintainer decision: the two tables shortened (breaking) - Z2UI5_T_SMPS_01 -> Z2UI5_T_SLK, Z2UI5_T_SMPS_LLM -> Z2UI5_T_SAI (11 characters, the most a transparent table the rename takes may have); the lock samples read the table name from a typed row, z2ui5_cl_smps_llm_factory=>class_name( ) completes its transport names; src/06 and src/10 out of config.renameSkip - npm run rename 90 files, 0 issues, 8 packages left out; the README says how to copy the configuration row and to delete the old tables'
  - 'measured 2026-12-11, npm ci && npm run rename on a fresh checkout of each main: samples 68d5002 296 files, 0 issues, 7 literals of z2ui5_cl_smp_app_104/105 kept and listed; samples-controls 4c9daa5 1395 files, 0 issues; samples-stack 99052f5 90 files, 0 issues, 8 paths not renamed (03-05, 07, 08, 11-13, each with its reason). Points 1-3 hold on main; point 4 is still open - docs advanced/renaming.md lists the samples namespaces (smp, smps, smpc) but does not say that the samples rename with the framework, nor how'
  - 'measured 2026-12-14, npm ci && npm run rename on each main: samples 8cfca6b 296 files, 0 issues, 7 literals kept, all in z2ui5_cl_smp_app_104 / 105 (they name app_105 and app_112), listed in config.renameLiterals; samples-controls a746955 1395 files, 0 issues; samples-stack 9e2a6f4 90 files, 0 issues, 8 paths not renamed (src/03, 04, 05, 07, 08, 11, 12, 13), each with its reason in config.renameSkip. The work landed on main on 2026-11-26 (samples #910, samples-controls #302, samples-stack #119, which also brought the tables Z2UI5_T_SLK and Z2UI5_T_SAI); no repository has a branch DEV; samples has no rename_test.jsonc any more'
  - 'read 2026-12-14, abap2UI5/docs c7acb4c docs/advanced/renaming.md: names the samples segments (smp, smps, smpc); a search for renameSkip, "not renamed" and the kept literals found nothing - point 4 is open'
  - 'measured 2026-12-14: abap2UI5/samples with config.renameLiteralsRewrite (abaplint rename.literals, #4719, 2.120.128) instead of config.renameLiterals - npm run rename 296 files, 0 issues, 0 literals kept; the 21 literal lines it changes name sample classes, z2ui5_if_app and the start parameter of app 073; npm run check green (branch claude/busy-maxwell-binlrr, not merged)'
  - 'maintainer decision 2026-12-14: the 8 RAP tables of samples-stack are not shortened; its RAP packages stay in config.renameSkip'
  - 'measured 2026-12-14 in samples-stack: without renameSkip the run stops at src/07 (cl_apc_wsp_ext_stateless_base unknown to the lint dependency); without the skips of the RAP packages at 8 tables of 16 characters (Z2UI5_T_SMPS_REQ, _FIL, _TCK, _LOG, Z2UI5_D_SMPS_TCK, Z2UI5_T_SMPS_TRD, Z2UI5_D_SMPS_TRD, Z2UI5_T_SMPS_TRV -> 21 characters, at most 16); src/08 alone is green but delivers its two SMIM objects unrenamed, with the original ids - .github/shared/rename.mjs TYPES is CLAS|INTF|TABL|DTEL|DOMA|TTYP|PROG|MSAG|SICF|FUGR|FUNC|IWPR|IWMO|IWSV, so SMIM, DDLS, BDEF, SRVD, SRVB, G4BA, SAPC and SAMC are never handed to abaplint although it renames them since 2.120.141'
  - 'merged 2026-12-16: abap2UI5/samples-stack#142 (MIME renamed, the remaining skips with their real reasons) and abap2UI5-addons/rap-runtime#71; the source of the shared rename.mjs is abap2UI5/abap2UI5#3227 - every sample corpus renames what can be renamed, the RAP packages and APC/AMC stay out by decision and for the lint dependency'
  - 'measured 2026-12-17: the MIME package src/08 of samples-stack renames into a customer name but not into a namespace - abaplint 2.120.142-147 stops with "RenameMIMEObject, not a file name: /z2ui5/smp_success.mp3", so after #142 the build of standard-#z2ui5# and 702-#z2ui5# failed; abap2UI5/samples-stack#145 puts src/08 back into renameSkip (both runs 90 files, 0 issues); backlog abaplint-rename-mime-into-namespace'
---

# Sample corpora and the rename

Decided 2026-11-26: every sample corpus renames with the framework.

## Where it stands (2026-12-14)

- **samples** - renamed whole once its branch `claude/busy-maxwell-binlrr`
  merges: abaplint rewrites the class-name literals with the rest
  (`config.renameLiteralsRewrite`), so `z2ui5_cl_smp_app_104` starts its
  sub-apps in a renamed installation too.
- **samples-controls** - renamed whole.
- **samples-stack** - 90 files renamed; `src/03`-`05`, `07`, `08`, `11`-`13`
  left out, each with its reason.
- **docs** `advanced/renaming.md` - a paragraph on the samples and what stays
  behind (abap2UI5/docs, branch `claude/busy-maxwell-binlrr`).

## What is left

1. **`.github/shared/rename.mjs` hands abaplint too few object types.** Its
   `TYPES` stops at the Gateway project; DDLS, BDEF, SRVD, SRVB, G4BA, SAPC,
   SAMC and SMIM (2.120.141) and SUSO/AUTH (2.120.137) are renamed by abaplint
   but never asked for. Adding them is a change to a shared file: every copy
   (`check:shared`, the consumers' `sync-shared`) follows, and each consumer's
   `renameSkip` decides whether it uses them.
2. **The RAP tables of samples-stack** have 16 characters, so a renamed name
   (21) does not fit. Decided 2026-12-14: they keep their names - shortening
   is breaking (data) and the RAP packages are out for their DDLS/BDEF
   anyway. `src/03`-`05`, `11`-`13` stay in `renameSkip` even once point 1
   lands; the reason there names the tables as well.
3. **APC/AMC (`src/07`)** stays out for its SUSH in any case - its name is
   derived by the system - and its handler's base class is unknown to the lint
   dependency.
