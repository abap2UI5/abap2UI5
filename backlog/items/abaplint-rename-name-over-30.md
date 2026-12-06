---
target: abaplint
title: 'rename: an option to shorten a new name over 30 characters'
summary: 'when a renamed name exceeds the object type''s limit, --rename stops and there is no option to shorten it (cut to the limit, or a map old name -> new name) - it blocks rfc-connector (a 30-character handler) and sql-console, and blocked custom-controls until its four classes over 25 were shortened on 2026-11-26; naming every name that is too long is done (abaplint/abaplint#4810), #3784 (strip to 30) and #1589 are open'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/4966
done: 2026-12-06
upstream: abaplint/abaplint
first_seen: 2026-11-26
checked_upstream: 2026-12-06
evidence:
  - 'abaplint 2.120.120 cli.js Renamer.rename: `else if (newName.length > obj.getAllowedNaming().maxLength) { throw new Error("Name not allowed"); }` - neither the object nor the new name is in the message'
  - 'audit 2026-11-26 (backlog item abap2ui5-addon-rename-gaps): custom-controls stops at Z2UI5_CL_CCI_SIGNATURE_PAD; over 25 characters are z2ui5_cl_cci_rich_text_editor (29), _barcode_scanner (28), _network_status (27), _signature_pad (26); rfc-connector has Z2UI5_CL_RFC_CONNECTOR_HANDLER (30); sql-console Z2UI5_CL_SQL_NATIVE_CONSOLE_ST (30)'
  - 'abap2UI5 and every addon with a rename cap their names at 25 characters by hand (rename.jsonc header, samples-stack object_naming) so that a 10-character prefix fits - a rule abaplint cannot enforce for the rename, only object_naming can'
  - 'custom-controls DEV 2026-11-26: the four classes shortened (z2ui5_cl_cci_rich_text, _barcode_scan, _net_status, _signature; breaking, changelog.txt) - npm run rename with the full 10 characters, 70 files, 0 issues; the cap renameMaxLength 6 is gone'
  - 'gh search 2026-11-26: abaplint/abaplint#1589 "--rename fails if renamed class name is >30 chars" open since 2020-12-03; #3784 "automatic renaming - add option to strip the filename to 30" open since 2025-12-05'
  - 'abaplint/abaplint#4810 merged 2026-11-29, after 2.120.126: --rename works out every rename first and, before renaming anything, fails with "Name not allowed, N new name(s) too long:" and one line per name (type, old and new name, length, limit) - the half of this item that named the object is done and left it; the shortening half is #3784 (open, this item now points at it) and #1589 (open)'
  - 'the shared .github/shared/rename.mjs (abap2UI5 and every addon with a rename) reads the last "Renaming ..." line of the log to name the object when abaplint answers "Error: Name not allowed" - it can name every one from the #4810 message once the pins take the first release after 2.120.126'
  - 'filed as abaplint/abaplint#4966 (2026-12-06), for #3784 and #1589: rename.names, an explicit new name per object checked before the patterns, the length check covers it and its error points to the setting - a map instead of cutting to the limit, which can collide two names'
---

# rename: no option to shorten a new name over 30 characters

## Current behaviour

A pattern `^z2ui5_(.*)$` -> `zmyui5_$1` over a class named
`z2ui5_cl_cci_rich_text_editor` (29) gives 30+ characters, and the rename
stops with `Error: Name not allowed`. Since abaplint/abaplint#4810 (merged
2026-11-29, after 2.120.126) the message lists every new name that is too
long, before anything is renamed - but the only way past it is still to
rename the objects in the source, for everyone.

## Blocked today

rfc-connector (its handler, 30 characters), sql-console (four classes).
custom-controls was blocked by four classes until it shortened them
(2026-11-26, breaking). Every other repository caps its names at 25 by hand.

## Proposed

#3784: an option that shortens a name over the limit deterministically
(cut to the limit, or a configured map `oldName -> newName` that takes
precedence over the patterns), so a repository with a few long names can be
renamed without renaming its objects for everyone. (Naming the objects,
#1589's half, is done by #4810.)
