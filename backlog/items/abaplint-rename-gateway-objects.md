---
target: abaplint
title: 'rename: SAP Gateway objects (IWPR, IWSV, IWMO, IWOM, IWSG, G4BA)'
summary: 'abaplint/abaplint#5036, #5037 and #5042 (merged 2026-12-10) rename the Gateway service, model, project and V4 service group, with the service and model groups following, and the MPC/DPC classes followed in them - what blocked the namespace rename of launchpad-kpi and the OData V4 package of samples-stack'
priority: high
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/5042
upstream: abaplint/abaplint
first_seen: 2026-11-26
checked_upstream: 2026-12-10
evidence:
  - 'abaplint 2.120.120 Renamer.factory: no IWPR, IWSV, IWMO, IWOM, IWSG, G4BA'
  - 'audit 2026-11-26 (backlog item abap2ui5-addon-rename-gaps): launchpad-kpi - the Gateway project and service (IWPR, IWSV, IWMO, IWOM, IWSG) are not renameable, and the service name is in the OData URL'
  - 'samples-stack origin/main 7538290: src/05/01/z2ui5_sb_smps_tck.g4ba.xml next to its service binding'
  - 'gh search 2026-11-26 (repo:abaplint/abaplint: "rename IWSV", "rename gateway"): nothing'
  - 'samples-stack DEV 2026-11-26: src/05 left out of npm run rename (config.renameSkip) for its G4BA among the CDS/RAP objects'
  - 'abaplint/abaplint#5036 merged 2026-12-10: a G4BA of the name of a renamed SRVB is renamed with it (file, GROUP_ID, EXTERNAL_GROUP_ID) - the samples-stack case; a G4BA alone is not renamed'
  - 'abaplint/abaplint#5037 (2026-12-10, open): a renamed class is followed in IWPR (MPC, DPC, NAME and TROBJ_NAME of the generated CLAS artifacts), IWMO and IWSV (CLASS_NAME) - the MPC/DPC classes of a SEGW project, shaped as in launchpad-kpi src/01; 2 cases fail before, 19597 passing. Still open: renaming IWPR, IWSV, IWMO, IWOM, IWSG themselves'
  - 'abaplint/abaplint#5037 merged 2026-12-10: a renamed class is followed in IWPR, IWMO and IWSV. Still open: renaming IWPR, IWSV, IWMO, IWOM, IWSG themselves'
  - 'abaplint/abaplint#5042 (2026-12-10, open): renames IWSV (with the IWSG of its version, EXTERNAL_NAME in IWOM, the service entry, VALUE_NS and IWSV artifact in IWPR), IWMO (with the IWOM of its version, MODEL_TECH_NAME in IWSV, MODEL_IDENTIFIER in IWSG, the model entry and IWMO artifact in IWPR), IWPR (PROJECT, file) and a G4BA alone; the padded file names keep their version and column. 5 new cases fail before, 19618 passing; tried on the launchpad-kpi files, no old name left but in DESCRIPTION. Left: IWOM and IWSG renamed on their own'
  - 'abaplint/abaplint#5042 merged 2026-12-10: IWSV, IWMO, IWPR and G4BA alone are renamed, IWOM and IWSG follow their model and service'
---

# rename: SAP Gateway objects

## Why

Every repository of the abap2UI5 ecosystem has to be renameable.
**launchpad-kpi** serves its KPI tiles through a SEGW project; the project,
its service, model and the generated MPC/DPC classes belong together, and
abaplint renames only the classes. **samples-stack** has a V4 service group
(`G4BA`).

## Proposed

One renamer family that keeps the Gateway set consistent:

- `IWPR` (project) -> its `IWSV` (service, technical name and version),
  `IWMO` (model), `IWOM` (model to service assignment), `IWSG` (service
  group, the activation in /IWFND/MAINT_SERVICE), with the MPC/DPC class names
  the project generates (already CLAS renames, so the project XML has to
  follow them);
- `G4BA` with the service binding it groups.

The OData URL changes with the service name - a consumer's tile or app has to
follow, which is the consumer's part, not abaplint's.
