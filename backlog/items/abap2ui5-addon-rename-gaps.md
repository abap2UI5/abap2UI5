---
target: abap2ui5
title: 'Namespace rename: the addons that do not have it yet, and why'
summary: 'most addons rename green with the shared rename.mjs - abap2UI5-ext, custom-controls, customer-frontend-extension (without its BSP), embed-excel (without its BSP), app-sql-console and the legacy-* among them (2026-12-14); left without a rename are config-management, connector-rfc and launchpad-kpi (only the /Z2UI5/ variant), rap-runtime (its CI template calls a rename.mjs it does not ship), app-pdf-forms, embed-mobile, embed-ui5-control and embed-webcomponent; customer-frontend-extension still skips its BSP for a reason abaplint 2.120.121 removed, and legacy-layout-management still pins abaplint 2.120.121'
priority: low
state: open
first_seen: 2026-11-03
checked_upstream: 2026-12-05
upstream: abap2UI5-addons
evidence:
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
---

# Namespace rename: the addons that do not have it yet, and why

abap2UI5's namespace rename (`build-rename`, `.github/abaplint/rename.jsonc`)
reached the addons on 2026-11-03: `.github/scripts/rename.mjs` in each, the
same file everywhere, clones the abap2UI5 repositories an addon depends on,
renames them together with its `src/` and keeps only `src/` - so a renamed
addon runs on an abap2UI5 renamed with the same name. `npm run rename` checks
it in CI with the longest name the addon allows; `build-rename` pushes
`rename_<name>`.

## Where it stands (2026-12-14)

The shared script renames green in every addon that has it (evidence), and
it lints the core as `src/0[0-2]` by itself, whatever an addon's config says.
abap2UI5-ext has the rename since 2026-12, so an app on the legacy API moves
to a renamed installation with it.

Left without a rename, each for a reason that needs a decision or upstream
work:

| Addon | What stops it |
|---|---|
| config-management | authorization object `Z2UI5_CONF` and field `Z2UI5_CTYP` - not renameable, and at most 10 characters; only the `/Z2UI5/` variant (`build-namespace`) |
| connector-rfc | function group and SUSH objects; only the `/Z2UI5/` variant |
| launchpad-kpi | the Gateway project and service (IWPR, IWSV, IWMO, IWOM, IWSG) - the service name is in the OData URL; only the `/Z2UI5/` variant |
| rap-runtime | two CDS views (DDLS); its CI template `addon-build-rename.yaml` calls a `rename.mjs` the repository does not ship |
| app-pdf-forms, embed-mobile, embed-ui5-control, embed-webcomponent | no rename at all - not looked into |

Two leftovers in addons that do rename:

- **customer-frontend-extension** skips its BSP (`src/01`) with the reason
  "abaplint 2.120.120 has no WAPA renamer". It runs 2.120.144, and WAPA is
  renamed since 2.120.121: try it without the skip.
- **legacy-layout-management** still pins `@abaplint/cli` 2.120.121 (the pin
  for the output-path bug, fixed by abaplint/abaplint#4813). The legacy-*
  addons carry an older copy of the shared `rename.mjs`; re-sync them.

## Next step

1. customer-frontend-extension: drop the `src/01` skip and run
   `npm run rename`.
2. legacy-layout-management: lift the abaplint pin, re-sync `rename.mjs` in
   the legacy-* addons.
3. The four addons without any rename: check which are pure CLAS/INTF and can
   take the shared script as it is.

## What a rollout needs

- Not-renameable object types: a text replacement in the workflow, the way
  abap2UI5 builds its renamed BSP (`tools/bsp_rename`), or an upstream
  renamer in abaplint for the type - `abaplint-rename-function-groups`,
  `abaplint-rename-cds-rap`, `abaplint-rename-authorization-objects`,
  `abaplint-rename-gateway-objects`; literals
  `abaplint-rename-string-literals`.
- Names over 25 characters: shortened, with a README note which old objects to
  delete after the pull - or a lower `config.renameMaxLength` in package.json.
- A dependency without a rename: that one first.

**Reproduce.** Copy `.github/shared/rename.mjs` of abap2UI5 into the
repository as `.github/scripts/rename.mjs`, `npm ci`,
`node .github/scripts/rename.mjs` - it prints the first failure.
