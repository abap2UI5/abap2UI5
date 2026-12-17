---
target: abap2ui5
title: 'Renamed installation: the BSP keeps the UI5 identity z2ui5 - two installations in one launchpad session'
summary: 'a renamed installation has a UI5 identity of its own since #3230 (2026-12-16): the rename regenerates src/01/03 under a namespace derived from the name (zmyui5 -> zmyui5, /ca2ui5/ -> nsca2ui5, /z2ui5/ -> nsz2ui5) and gives the BSP the same component, sap.app.id, inbound and semantic object; the frontend maps what apps write (z2ui5.cc, z2ui5/model/...) onto its own namespace, so apps need no change; the original z2ui5 installation is unchanged. Not done: the test with two installations in one real Fiori launchpad (needs a system)'
priority: low
state: done
first_seen: 2026-11-26
upstream: abap2UI5/abap2UI5
filed: https://github.com/abap2UI5/abap2UI5/pull/3230
done: 2026-12-16
evidence:
  - 'abap2UI5 origin/main d6b0d4a4, npm run rename / rename-service.mjs with zabc and /ca2ui5/, 2026-11-26: lint green; renamed src/03/02/#ca2ui5#ui5.wapa.component.js line 18 UIComponent.extend("z2ui5.Component", ...), #ca2ui5#ui5.wapa.manifest.json "id": "z2ui5", inbound "z2ui5-display" with "semanticObject": "z2ui5", dataSource uri /sap/bc/ca2ui5/ui5 (renamed), index.html data-name="z2ui5", resourceroots { "z2ui5": "./" }'
  - 'tools/bsp_rename/README.md "What it deliberately keeps": the UI5 framework namespace z2ui5; docs advanced/renaming.md "The Frontend Namespace": "the frontend namespace lives inside one browser page, where only one abap2UI5 installation is ever loaded"'
  - 'read 2026-12-14, abap2UI5/docs c7acb4c docs/advanced/renaming.md: "The Fiori launchpad is different: it is one page for the whole session ... That has not been tested yet. Until it is, give each launchpad one abap2UI5 installation, or isolate the second one, for example by starting its apps in their own iframe." The renamed branch standard-#z2ui5# (8d18cdd, built 2026-12-13) still has UIComponent.extend("z2ui5.Component") and "id": "z2ui5" (measured, git show)'
  - 'merged 2026-12-16: abap2UI5/abap2UI5#3230 (own UI5 identity; an e2e spec runs the original and a renamed frontend on one page, Chromium and UI5 1.71.80), follow-ups #3233 (the specs fetch the embed control themselves), #3234 (the identity check of rename-frontend.mjs with a left boundary, so /z2ui5/ -> nsz2ui5 passes build_rename) and #3235 (the renamed spec opens its control through the app''s button); main 59ecd0ec5: test, browser (chromium, firefox, webkit, ui5-1.71) and build_rename green. The two-installation test in a real launchpad needs a system and is not done'
---

# Renamed installation: the BSP keeps the UI5 identity `z2ui5`

## What happens

`build-rename` gives the BSP, its SICF nodes and the ICF handler the new name.
The handler and the data source point at the renamed backend. All of that
lints and is consistent.

What stays the same by design is the browser side:

- the component `z2ui5.Component` and `sap.app.id` `z2ui5`
- the inbound `z2ui5-display` (semanticObject `z2ui5`)
- the module namespace `z2ui5/core/*` of the frontend bundle the page loads
  (`?z2ui5-bundle`)

The docs justify this with "only one abap2UI5 installation is ever loaded" per
page. That holds for the standalone BSP URL. It is not guaranteed in the
**Fiori launchpad**, which is one page for the whole session. Take a user who
opens an app of installation A (version N) and then one of installation B
(version N+3), which the rename exists for. UI5's loader already holds
`z2ui5/Component` and `z2ui5/core/*` from A. Whether B then runs on A's
frontend code, or the launchpad reuses A's component, has not been tested. In
either case the frontend and backend versions of B no longer match, which
protocol 3 does not tolerate. A second launchpad tile also needs its own
semantic object (the BSP's inbound is the same for both).

## Proposed

1. Test it: two renamed installations of different versions, two tiles, both
   opened one after the other in one launchpad session.
2. If they collide, give a renamed BSP its own component id, and the frontend
   bundle a module prefix derived from the name (`tools/bsp_rename
   --with-namespace` already rewrites the namespace; the bundle would need the
   same). The documentation half is done: renaming.md says that the launchpad
   is untested and advises one installation per launchpad or an iframe
   (2026-12).
3. Rename the inbound's semantic object along with the BSP (`<name>`), so the
   target mappings of two installations do not clash.

## Reproduce

    npm run rename   # in abap2UI5 main
    grep -n 'extend(\|"id"\|semanticObject' .github/abaplint/output/**/src/03/02/*component.js .github/abaplint/output/**/src/03/02/*manifest.json
