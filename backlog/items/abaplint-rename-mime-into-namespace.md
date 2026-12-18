---
target: abaplint
title: 'rename: a MIME object (SMIM) into a namespace'
summary: 'renaming SMIM z2ui5_smp_success.mp3 with a customer name works; into the namespace /z2ui5/ abaplint stops with "RenameMIMEObject, not a file name: /z2ui5/smp_success.mp3" - so a package with MIME objects cannot be renamed into a registered namespace'
priority: low
state: deferred
first_seen: 2026-12-17
upstream: abaplint/abaplint
evidence:
  - 'measured 2026-12-17 with @abaplint/cli 2.120.142 (samples-stack main 88c26b9, shared rename.mjs with SMIM in TYPES): node scripts/rename.mjs --name /z2ui5/ -> "Renaming SMIM z2ui5_smp_success.mp3 -> /z2ui5/smp_success.mp3", then "Error: RenameMIMEObject, not a file name: /z2ui5/smp_success.mp3" (exit 2); npm run rename (zxxxxxxxxx_) renames the same two objects with 0 issues'
  - 'workaround: samples-stack keeps src/08 in config.renameSkip (abap2UI5/samples-stack#145)'
  - 'deferred 2026-12-17 (maintainer): a renamed MIME object keeps its GUID (rename_mime_object.ts: the object name is a GUID and stays), so a renamed installation delivers the same two SMIM objects as the original and abapGit would move them into its package - renaming the file name avoids no collision, for a customer name either; and a namespace in a MIME file name has no SAP convention to follow. MIME stays out of the rename (samples-stack #145); a real fix would give the renamed object a new GUID, a design question for abaplint, not an S-sized fix'
---

# rename: a MIME object (SMIM) into a namespace

`RenameMIMEObject` takes the new name as a file name. A namespace puts
slashes into it (`/z2ui5/smp_success.mp3`), which it refuses - the
abapGit file name would be `#z2ui5#smp_success.mp3`, as for every other
namespaced object.

**Proposal.** Escape the namespace in the file name like the other renamers
do (`#ns#name`), and keep the MIME URL path consistent with it.

**Where.** `@abaplint/core`, `objects/rename/rename_mime_object.ts`.
**Effort:** S.
