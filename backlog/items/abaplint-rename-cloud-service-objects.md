---
target: abaplint
title: 'rename: the business catalog (SIA1) and its app assignment (SIA7) of ABAP Cloud'
summary: 'abaplint#4809 (merged 2026-11-28) renames the HTTP service, the inbound service (SCO2) and the IAM app (SIA6); the business catalog and its app assignment are still not renamed, so a renamed cloud installation keeps them under the old name'
priority: high
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4962
upstream: abaplint/abaplint
first_seen: 2026-11-26
checked_upstream: 2026-12-06
evidence:
  - 'abaplint 2.120.120 Renamer.factory: no HTTP, SCO2, SIA1, SIA6, SIA7'
  - 'abap2UI5 main, cloud/src/03: z2ui5.http.xml, z2ui5_http.sco2.xml, z2ui5_http_ibs.sia6.xml (01), z2ui5_bc.sia1.xml, z2ui5_iam_ext.sia6.xml, z2ui5_bc_0001.sia7.xml (02) - build-rename builds rename_<name> and rename_<name>_702 but no cloud variant (backlog item rename-variants-cloud)'
  - 'gh search 2026-11-26 (repo:abaplint/abaplint: "rename HTTP service", "rename SIA6"): nothing - #4717/#4718 are the classic SICF node'
  - 'abap2ui5-local DEV 2026-11-26: the shared rename.mjs on a checkout of the cloud branch renames z2ui5_cl_abap2ui5_local (10 files, 0 issues), but src/01 z2ui5_service_http.http.xml, z2ui5_service_http_http.sco2.xml and z2ui5_service_http_http_ibs.sia6.xml keep naming the original class - check_rename.yaml / build_rename.yaml therefore cover standard and 702 only'
  - 'abaplint/abaplint#4809 "rename: HTTP service, inbound service and IAM app of ABAP Cloud" open since 2026-11-27: renames HTTP, SCO2 and SIA6, and lets SERVICEHANDLER of the HTTP service, HTTP_SERVICE_ID, SECONDARY_ID and the APP_ID of the business catalog assignments follow; the business catalog (SIA1) and its app assignment (SIA7) are not renamed by it - that part of this item is left'
  - 'abaplint/abaplint#4809 merged 2026-11-28: HTTP, SCO2 and SIA6 are renamed, with SERVICEHANDLER, HTTP_SERVICE_ID, SECONDARY_ID and the APP_ID of the business catalog assignments following. Left open: SIA1 and SIA7 themselves'
  - 'SIA1 and SIA7 filed as abaplint/abaplint#4962 (2026-12-06): RenameBusinessCatalog (BU_CATALOG_ID, CATALOG_ID, AGR_NAME; SIA7 BU_CATALOG_ID and the catalog part of CHIP_ID follow) and RenameBusinessCatalogAppAssignment (NAME, BU_CATALOG_APP_ID). Tried on abap2UI5 cloud/src/03/02: SIA1 and SIA7 clean afterwards; the SIA6 z2ui5_iam_ext keeps UI_APP_ID Z2UI5_UI5R and REL_NAME Z2UI5, references to other objects that no renamer follows yet'
  - 'abaplint/abaplint#4962 merged 2026-12-06: SIA1 and SIA7 are renamed. The SIA6 UI_APP_ID and REL_NAME references stay with backlog item rename-variants-cloud'
---

# rename: ABAP Cloud service objects

## Why

Every repository of the abap2UI5 ecosystem has to be renameable, on every
target it ships for. abap2UI5 ships ABAP Cloud as the branch `cloud`, whose
`src/03` is the cloud form of the service: an HTTP service with its handler
class, the communication scenario it belongs to, an IAM app and a business
catalog. `src/00`-`02` rename fine; these do not.

## Proposed

Renamers that follow each other:

- `HTTP` (HTTP service): its name, the handler class (a CLAS rename the
  service has to follow) and the URL `/sap/bc/http/sap/<name>`;
- `SCO2` (communication scenario): its name and the inbound service it lists;
- `SIA6` (IAM app): its name and the service it authorizes; `SIA1` (business
  catalog) and `SIA7` (catalog to app assignment, `<catalog>_<nnnn>`).

The IAM names are short (SIA1 and SIA6 take fewer characters than a class), so
the name map of `abaplint-rename-authorization-objects` applies here too.
