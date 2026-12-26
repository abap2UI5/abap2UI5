---
target: abaplint
title: 'Report SAP APIs and additions not available in the configured release'
summary: 'a curated per-release list (generalising forbidden_void_type) would catch cl_abap_unit_assert=>skip on 7.50, cl_abap_tstmp=>move_to_short on 7.31, syst_langu, missing exceptions or parameters on 7.51/7.52'
priority: high
state: open
first_seen: 2026-10-11
checked_upstream: 2026-12-14
upstream: abaplint/abaplint
evidence:
  - 'sbcgua/ajson 075a09b; abapGit/abapGit c5a6aed, f6ad8c6, 497b432, 1eafca9'
  - 'the 2026-10-11 harvest (other linters, 18 ABAP repositories'' fix history, the abaplint tracker): checked against abaplint 2.120.74 - most examples probed with every rule on, the rest against the rule sources; no rule covers the shape'
  - 'abaplint/abaplint#4855 (merged 2026-11-29, in 2.120.127) checks built-in functions and types against their release: abaplint 2.120.127 reports utclong_current( ) as 7.54 syntax under v750 in abap2UI5-addons/app-sql-console (its native console, fixed in app-sql-console #86), 2.120.125 did not. The built-in half of this class of check is landing upstream; classes and methods of SAP (cl_abap_unit_assert=>skip, cl_abap_tstmp=>move_to_short) are what this item still asks for'
  - 'checked 2026-12-14 against abaplint main bc7814cf3: check_syntax reports built-ins, DDIC types and FINAL by release (#4855, 2.120.127); forbidden_void_type and forbidden_types are hand-kept lists; a curated per-release list of SAP class methods is missing'
  - 'measured 2026-12-26 on 2.120.154 at v702 with abapedia/steampunk-2305-api-intersect-702: cl_abap_typedescr=>typekind_int8 gives no finding (a constant that does not exist does), although it came with 7.50 - the dependency carries it. Two addon repositories search their downported source for it with a script'
---

# Report SAP APIs and additions not available in the configured release

```abap
cl_abap_unit_assert=>skip( 'not on this release' ).   " not on 7.50
```

**Proposal.** Ship a list of API introductions per release and report uses below the configured syntax.version.

**Not reported.** Repository-defined objects.

**Where.** a new rule (or an option of the closest existing one). **Effort:** L.

**Source.** ajson, abapGit fix history.
