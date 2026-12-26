---
target: abaplint
title: 'rename: SUSH of a function module (TYPE RF)'
summary: 'the authorization default values of a function module are named after it - the module name padded to 30 characters plus RF - so --rename can follow the FUNC rename; today a pattern of type SUSH ends in "Renaming of SUSH not yet supported"'
priority: high
state: open
first_seen: 2026-12-26
upstream: abaplint/abaplint
evidence:
  - 'measured 2026-12-26 with @abaplint/cli 2.120.154, abaplint --rename with the type FUGR|FUNC|SUSH over a function group and its SUSH: "Error: Renaming of SUSH not yet supported" from Renamer.factory'
  - 'abap2UI5-addons/connector-rfc delivers the file unrenamed (config.renameSkip), so a renamed installation has default values for a module it does not have'
  - 'abaplint-rename-authorization-objects (done, abaplint/abaplint#4963) left SUSH out because its name is a hash. That holds for services; for TYPE RF it does not'
  - 'the upstream tracker was not searched (not reachable from the session that found it) - search before filing'
---

# rename: the authorization default values of a function module

`z2ui5_fm_rfc_connector        rf.sush.xml` belongs to the function module
`Z2UI5_FM_RFC_CONNECTOR`: the object name is the module name, padded with blanks
to 30 characters, followed by the type `RF`. The content repeats it:

```xml
<HEAD>
 <NAME>Z2UI5_FM_RFC_CONNECTOR</NAME>
 <TYPE>RF</TYPE>
 <DISPLAY_NAME>Z2UI5_FM_RFC_CONNECTOR</DISPLAY_NAME>
</HEAD>
<USOBX><USOBX><NAME>Z2UI5_FM_RFC_CONNECTOR</NAME><TYPE>RF</TYPE></USOBX></USOBX>
```

**Actual:** a rename pattern of type `SUSH` throws. **Expected:** a SUSH of type
`RF` is renamed with its function module: the file name with the padding kept at
30, `HEAD/NAME`, `HEAD/DISPLAY_NAME` and `USOBX/NAME`.

## Where

`packages/core/src/objects/rename/renamer.ts` (factory) and a new renamer beside
the ones for SUSO and AUTH.

## Must not change

A SUSH of another type, whose name is a hash the system builds, stays as it is.
