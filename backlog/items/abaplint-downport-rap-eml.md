---
target: abaplint
title: 'downport: report the objects and statements that have no 7.02 form (EML, behavior pools, CDS, RAP)'
summary: samples-stack has to downport to 7.02 like every repository, but after abaplint --fix at v702 its RAP packages keep MODIFY/READ/COMMIT/ROLLBACK ENTITIES (parser errors), behavior pools on cl_abap_behavior_handler, xco classes, and DDLS/BDEF/SRVD/SRVB the downport never looks at - nothing says which objects cannot be downported, so a repository cannot drop them the way abap2UI5 drops its BSP
priority: high
state: done
done: 2026-12-11
filed: https://github.com/abaplint/abaplint/pull/5069
upstream: abaplint/abaplint
first_seen: 2026-11-26
checked_upstream: 2026-12-11
evidence:
  - 'samples-stack origin/main 7538290, 2026-11-26: a copy of src/ linted with abaplint 2.120.120 at v702 (downport, check_syntax, parser_error), --fix run four times: parser errors on MODIFY/READ/COMMIT/ROLLBACK ENTITIES remain in src/03, 04, 05, 11, 12 and 13 (e.g. 03: 18 MODIFY, 7 READ, 10 COMMIT, 25 ROLLBACK), "Super class cl_abap_behavior_handler not found" (5), "Unknown class xco_cp_xlsx" (8), "Cannot downport, inferred type is void" (5); the packages without EML (01, 02, 06-10, 14) show no such statement'
  - 'samples-stack AGENTS.md: "No 7.02 downport. EML sets the floor at 1909" - against the requirement that every repository of the ecosystem downports to 7.02'
  - 'abap2UI5 main: node/setup/downport-fix.mjs drop-bsp removes src/03/02 from the 702 tree by hand, because nothing in the downport says a BSP with a UI5 > 7.02 app has no 7.02 form'
  - 'gh search 2026-11-26 (repo:abaplint/abaplint, open issues "downport"): #3503 downport EXACT, #3735 cx_sy_itab_line_not_found, #3505 SQL literals - nothing on EML or object types; #4517 (merged 2026-11-03) reports what cannot be downported inside a statement'
  - 'samples-stack DEV 2026-11-26 (commit "7.02 downport and namespace rename, per package"): the 702 downport now exists, scripts/check-702.mjs + .github/abaplint/abap_702.jsonc, 671 findings before --fix and 0 after - with a HAND-KEPT exclude list: src/03, 04, 05, 11, 12, 13 (EML, CDS/BDEF), src/07 (cl_apc_wsp_ext_stateless_base: "Method definition if_apc_wsp_extension~on_close not found" at v702 - APC exists from 7.40) and src/10/02, 10/03 (cl_web_http_client_manager and the ABAP AI SDK: "Cannot downport, type of error is void", "Downport CONV, type of # not known") - exactly the list a downport_unavailable report would produce'
  - 'fix filed 2026-12-11 as abaplint/abaplint#5069: new rule downport_unavailable, one finding per object below v740sp02 - object types (objectTypes, default BDEF DCLS DDLS DDLX DRTY G4BA HTTP SAMC SAPC SIA6 SRVB SRVD), EML statements (files with unknown statements read again at the newest release), static names of classes and interfaces (classes, default cl_abap_behavior_ xco_ cl_apc_ if_apc_ cl_web_http_client_manager cl/cx/if_aic_), and the objects that name a reported object, until nothing changes. Measured at v702: samples-stack 67 of 127 objects, all in and covering its hand-kept exclude list (03, 04, 05, 07, 10/02, 10/03, 11, 12, 13); abap2UI5, samples, samples-controls, abap2ui5-ext, custom-controls 0. 25 tests, 16 fail without the rule, the full core suite passes (19870)'
  - 'abaplint/abaplint#5069 merged 2026-12-11, released in v2.120.143'
---

# downport: report what has no 7.02 form

## Why

Every repository of the abap2UI5 ecosystem has to downport to 7.02.
samples-stack is the one that cannot, and it is not a defect of the downport
that EML does not exist on 7.02. What is missing is the **answer to "what
does not downport"**: today it is a few hundred parser and syntax errors
spread over a tree, and a repository has to read them to decide which
packages it can deliver for 7.02.

## Proposed

A downport mode (or a rule, `downport_unavailable`) that reports per OBJECT:

- object types that do not exist at the target version (`DDLS`, `BDEF`,
  `SRVD`, `SRVB`, `G4BA`, `HTTP`, `SIA*`, ... at v702), and
- objects whose code needs something with no downport: EML
  (`MODIFY/READ/COMMIT/ROLLBACK ENTITIES`), a behavior pool
  (`cl_abap_behavior_handler`), a released-API class that has no 7.02
  counterpart (`xco_cp_*`),

with the transitive closure (a class that calls such an object). A repository
then drops exactly those objects from its 7.02 tree, the way abap2UI5 drops
its BSP, and delivers the rest - for samples-stack the packages 01, 02 and
06-10, 14 look downportable.

## Must not

Report an object whose statements `--fix` can lower (the 824 `downport`
findings of the same run that `--fix` removed).
