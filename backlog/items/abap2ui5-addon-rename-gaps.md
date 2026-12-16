---
target: abap2ui5
title: 'Namespace rename: the addons that do not have it yet, and why'
summary: 'every addon of the ecosystem with an ABAP package renames on main (config-management, connector-rfc, launchpad-kpi and rap-runtime merged 2026-12-14); rap-runtime renames without a skip once the shared rename.mjs hands DDLS to abaplint (2026-12-16). Left, none of it ours to do from here: connector-rfc and rap-runtime allow 9 characters (10 needs a breaking rename - a maintainer decision), app-pdf-forms waits as a patch (no push rights), the legacy-* are not pushable, customer-frontend-extension keeps its BSP for the frontend path z2ui5_ccc by design'
priority: low
state: deferred
first_seen: 2026-11-03
checked_upstream: 2026-12-16
upstream: abap2UI5-addons
evidence:
  - 'read 2026-12-16: the branches of config-management (#46), connector-rfc (#36), launchpad-kpi (#31) and rap-runtime (#70) were merged on 2026-12-14, each repository carries a byte-identical copy of the shared rename.mjs (now on the shared-file gate''s list)'
  - 'measured 2026-12-16: with DDLS|BDEF|SRVD|SRVB|G4BA|SAPC|SAMC|SMIM in TYPES of the shared rename.mjs, rap-runtime renames all 61 files with 0 issues and no renameSkip, npm run check green (branch claude/busy-maxwell-binlrr); of the 22 other copies none has an object of those types'
  - 'deferred 2026-12-16: what is left needs a maintainer decision (a 10-character name for connector-rfc and rap-runtime is breaking) or push rights this session does not have (app-pdf-forms, legacy-*)'
  - 'abap2UI5 and addons, 2026-12-12 - the /Z2UI5/ variants (build-namespace) of config-management, connector-rfc, connector-http, launchpad-kpi and rap-runtime: rename.mjs renames FUGR/FUNC (the module interface in the .fugr.xml by itself), IWPR/IWMO/IWSV, takes the lint''s skipGenerated* and noIssues over, puts the widest API dependency first, whoever lists it, leaves out the namespace''s ICF node and counts a namespace one less; config.renameLiteralsRewrite (abaplint rename.literals) for launchpad-kpi''s generated MPC and rap-runtime''s dynamic class names; connector-rfc''s handler shortened to the handler class of connector-rfc; SUSO/AUTH stay unrenamed (10 characters), SUSH skipped'
  - 'abap2UI5-addons, 2026-11-03 - namespace rename rolled out to admin-cockpit, http-connector, layout-management, lock-manager, open-source-libs, popups, range-filter, se16n, table-content-loader and table-maintenance (branch claude/addon-repo-namespaces-dnjqev): npm run rename green in all ten with the worst-case name of 10 characters (http-connector: 6), ZMYUI5 and /CA2UI5/ built for popups'
  - 'abap2UI5-addons, 2026-11-03 - headless-frontend (z2ui5_cl_frontend_sim and the example apps), abap-agent-runtime (z2ui5_cl_agent_llm_claude; names of at most 9 characters for its ICF node) and abap-cloud-gui (fifteen classes and interfaces) shortened to 25 characters and given the rename; abap2UI5''s developer tools generate the new simulator name'
  - 'the object types abaplint 2.120.92 renames: CLAS, INTF, TABL, DTEL, DOMA, TTYP, PROG, MSAG, SICF (Renamer.factory) - anything else throws "Renaming of <type> not yet supported"'
  - 'audit 2026-11-26, origin/main of every repository, abaplint 2.120.113-120: npm run rename green in layout-management, popups, table-maintenance, admin-cockpit, http-connector, lock-manager, range-filter, se16n, table-content-loader (popups and admin-cockpit also with --name /CA2UI5/); headless-frontend, abap-agent-runtime and abap-cloud-gui see addon-rename-behind-core-1-151'
  - 'audit 2026-11-26 - the shared rename.mjs copied into custom-controls: first IF_HTTP_EXTENSION unknown (its config takes abap2UI5 /src/**, see addon-rename-core-src03), with src/0[0-2] then "a new name is too long for its object type: CLAS Z2UI5_CL_CCI_SIGNATURE_PAD"; over 25 characters are z2ui5_cl_cci_network_status (27), _rich_text_editor (29), _signature_pad (26), _barcode_scanner (28)'
  - 'audit 2026-11-26 - the same in custom-controls-customer: with src/0[0-2] "zxxxxxxxxx_cl_ccc.clas.abap:25: the literal ''z2ui5_ccc'' names Z2UI5_CCC" - c_ns / c_ns_uri name the BSP''s resource root, and the BSP Z2UI5_CCC (WAPA) and its SICF nodes stay unrenamed'
  - 'audit 2026-11-26 - no addon on main references an object of abap2UI5-ext any more: z2ui5_cl_util appears only in a comment of each *_context class (layout-management, popups, table-maintenance, lock-manager, range-filter, table-content-loader); the shared rename.mjs copied into abap2UI5-ext renames it green against abap2UI5 main (90 files, z2ui5_t_91 -> 15 characters, within the 16 of a transparent table) and fails against its pin 1.149.0 and against 1.150.0 (11 issues, Z2UI5_IF_EXIT unknown in src/01/04/z2ui5_cl_ui5_user_exit - that release keeps the interface in its src/99)'
  - 'custom-controls DEV 2026-11-26: npm run rename with the shared rename.mjs - package.json config.renameMaxLength 6 (the four classes over 25 characters are NOT shortened: a breaking change for every app using them, a maintainer decision still open), src/01 (the BSP) in config.renameSkip, c_ns and two demo texts in config.renameLiterals; its overview app (sample 00) derives its 15 demo class names from its own name; 70 files, 0 issues; check / rename on (template input rename: true), build-rename added'
  - 'custom-controls DEV 2026-11-26, maintainer decision: the four classes over 25 characters shortened (breaking) - z2ui5_cl_cci_rich_text_editor -> z2ui5_cl_cci_rich_text, _barcode_scanner -> _barcode_scan, _network_status -> _net_status, _signature_pad -> _signature; config.renameMaxLength 6 removed, npm run rename green with zxxxxxxxxx_ and /ABCDEFGH/ (70 files, 0 issues); changelog.txt and the README name the old classes to delete after the pull; a downstream app repository and docs follow the new names'
  - 'custom-controls-customer DEV 2026-11-26: npm run rename - src/01 (BSP Z2UI5_CCC, two ICF nodes) in config.renameSkip, c_ns in config.renameLiterals; 6 files, 0 issues'
  - 'the shared rename.mjs gained optional package.json options on 2026-11-26 (renameSkip, renameLiterals, renameOwn, renameSource, renameLint, renameMaxLengthWhy; the root is the nearest folder with a package.json) and went out byte-identical to every repository that has it - additive, every existing npm run rename unchanged and green'
  - '2026-11-29: abaplint renames a BSP application (WAPA, abaplint/abaplint#4722) and an ICF node into a registered namespace with the node of the namespace (#4717, #4718) since 2.120.121 - an addon whose pin is 2.120.121 or later can take its BSP out of config.renameSkip (custom-controls, custom-controls-customer) or get the rename at all (embed-excel); the items that tracked the upstream half (abaplint-rename-wapa, abaplint-rename-sicf-namespace) are deleted'
  - 'layout-management 2a91e97 and table-maintenance 1ac9421 (2026-11-27) pinned @abaplint/cli to 2.120.121 because the --rename of 2.120.122 to 2.120.125 writes a file above the configuration folder outside rename.output; fixed by abaplint/abaplint#4813 (merged 2026-11-29, after 2.120.125) - lift the pin with the first release after it'
  - 'upstream search 2026-12-05 (open issues and pull requests of abap2UI5-addons with rename): none'
  - 'measured 2026-12-14, npm ci && npm run rename on each default branch, all exit 0 and 0 issues: abap2UI5/headless-frontend 14 files, mcp-app-endpoint 88, abap-cloud-gui 226, custom-controls 487 (0 paths not renamed, 2 literals kept - its src/01 is classes now, no BSP), customer-frontend-extension 8 (1 path not renamed: src/01, the BSP), embed-excel 4 (src/02, the BSP, skipped), app-admin-cockpit 93, connector-http 10, lock-manager 15, app-basis-tools 94, ui-toolkit 343, app-sql-console 12 (src/02 skipped, z2ui5_cl_sql_native_console_st has 30 characters), abap2UI5-ext 55c1bce 90, legacy-layout-management 51, legacy-popups 141, legacy-range-filter 25, legacy-se16n 10, legacy-table-content-loader 44, legacy-table-maintenance 13'
  - 'read 2026-12-14: no rename.mjs and no rename script in config-management, connector-rfc, launchpad-kpi (build-namespace.yaml only), rap-runtime (addon-build-rename.yaml, a workflow_call template calling .github/scripts/rename.mjs, which the repository does not have), app-pdf-forms, embed-mobile, embed-ui5-control, embed-webcomponent. The org listing was not available in this session; the list is the addons of .github/ecosystem.json'
  - 'read 2026-12-14: customer-frontend-extension config.renameSkip gives "abaplint 2.120.120 has no WAPA renamer" for src/01, its @abaplint/cli is 2.120.144; legacy-layout-management package-lock @abaplint/cli 2.120.121, legacy-table-maintenance 2.120.125, legacy-popups / -se16n / -table-content-loader 2.120.120; the legacy-* carry an older copy of the shared rename.mjs than abap2UI5 .github/shared/rename.mjs'
  - 'measured 2026-12-14, branches claude/busy-maxwell-binlrr: config-management 684d2f0 10 files, 0 issues, Z2UI5_CONF (SUSO) and Z2UI5_CTYP (AUTH) in renameSkip - 10 characters, no prefix fits; connector-rfc 7344292 15 files, 0 issues, renameMaxLength 9 (FUGR Z2UI5_FG_RFC_CONNECTOR, 27 characters at 10), SUSH skipped; launchpad-kpi 1217ab6 19 files, 0 issues, nothing skipped, its sample class shortened by 6 characters (27, 32 at 10); rap-runtime d1f0367 53 files, 0 issues, renameMaxLength 9 (two floorplan classes of 26 characters), the two demo CDS views and the demo app in renameSkip because rename.mjs TYPES has no DDLS; every npm run check green'
  - 'measured 2026-12-14, after the maintainer''s decisions: config-management aa876ac (renameSkip removed - Z2UI5_CONF and Z2UI5_CTYP delivered unrenamed in every renamed variant, as the /Z2UI5/ variant delivered them before) npm run rename 12 files, 0 paths not renamed, 2 literals kept, npm run check green; launchpad-kpi: the shortened sample class stays (maintainer, a sample app)'
  - 'measured 2026-12-14: app-pdf-forms npm run rename 7 files, 0 issues and npm run check green with the shared rename.mjs; the push is refused (no Claude GitHub app on the repository) - the change is a patch; legacy-layout-management likewise not pushable; customer-frontend-extension: the abap2UI5 frontend loads its controls from /sap/bc/ui5_ui5/sap/z2ui5_ccc (bundle/webapp/Component.js), renamed or not, so its BSP stays unrenamed - reason corrected on its branch; embed-mobile, embed-ui5-control and embed-webcomponent have ABAP only in examples/demo folders (read)'
---

# Namespace rename: the addons, where they stand

## On branches `claude/busy-maxwell-binlrr` (2026-12-14, not merged)

| Addon | Rename | Decision open |
|---|---|---|
| config-management | green, 10 characters | none - `Z2UI5_CONF` / `Z2UI5_CTYP` (10 characters, no prefix fits) are delivered unrenamed, as the `/Z2UI5/` variant did; a parallel installation under a name of its own shares them with the original |
| connector-rfc | green, at most 9 characters | 10 needs a shorter function group (breaking: the module cannot be in two groups) |
| launchpad-kpi | green, 10 characters, nothing skipped | none - its sample class is shortened by 6 characters (breaking; maintainer: kept, a sample app) |
| rap-runtime | green, at most 9 characters | two floorplan classes of 26 characters; the demo CDS views wait for `rename.mjs` |
| customer-frontend-extension | unchanged, reason corrected | the BSP keeps its name: the frontend loads `z2ui5_ccc` |

## Not done from here

- **app-pdf-forms** - green with the shared script, but this session may not
  push there; the change is a patch.
- **legacy-\*** - not pushable from here (abaplint pin, older `rename.mjs`).
- **embed-mobile, embed-ui5-control, embed-webcomponent** - no ABAP package to
  rename (examples and demos only).

## What unblocks more

The shared `.github/shared/rename.mjs` hands abaplint only `CLAS`, `INTF`,
`TABL`, `DTEL`, `DOMA`, `TTYP`, `PROG`, `MSAG`, `SICF`, `FUGR`, `FUNC`,
`IWPR`, `IWMO`, `IWSV`. abaplint renames DDLS, BDEF, SRVD, SRVB, G4BA, SAPC,
SAMC, SMIM (2.120.141) and SUSO/AUTH (2.120.137) as well; adding them to
`TYPES` is what lets rap-runtime and samples-stack drop skips.

**Reproduce.** `npm ci && npm run rename` on the branch of each addon.
