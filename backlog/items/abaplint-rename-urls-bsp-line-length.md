---
target: abaplint
title: 'rename: the urls option leaves a BSP page line longer than 255 characters'
summary: 'abaplint --rename with urls (#4732) replaces an ICF URL inside a BSP page line padded to 255 characters and leaves the line at 256-260 - the only difference left between abaplint and tools/bsp_rename for abap2UI5''s src/03; filed as abaplint/abaplint#4952, once released bsp_rename and rename-service.mjs can go'
priority: high
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4952
first_seen: 2026-11-29
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - '2026-11-29, abap2UI5 main cac35c9 with @abaplint/cli 2.120.125: src/03 renamed once with tools/bsp_rename (.github/scripts/rename-service.mjs) and once by abaplint --rename alone (rename.jsonc without the src/03 exclude, patterns WAPA ^z2ui5$ and SICF ^z2ui5 .*$, "rename": {"urls": true}, open-abap-core as dependency), for zmyui5 and /ca2ui5/. Everything matches - WAPA file names, APPLNAME/APPLEXT, the three SICF nodes with their hashes, URLs and namespace nodes, the handler class and ICFHANDLER, src/00-02 - except three BSP page lines'
  - 'the three lines hold an ICF URL: manifest.json line 12 (the data source uri) and thirdparty/z2ui5/embed/Container.js lines 34 and 146. abapGit stores each page line padded to 255 characters; tools/bsp_rename re-pads after the replacement, the urls option of abaplint (abaplint/abaplint#4732, RenameURLs) replaces the URL inside the padded line and leaves it longer: 256 characters for zmyui5, 260 for /ca2ui5/ui5. tools/bsp/lib/check.mjs (checkBspFolder) reports 3 problems on the abaplint result for each name, none on the bsp_rename one - a page line over 255 characters comes back cut into chunks with newlines in between'
  - 'upstream search 2026-11-29: nothing open on it; abaplint main 126de9d has the same behaviour'
  - 'abaplint/abaplint#4952 opened 2026-12-05: a page line padded to 255 characters keeps that width (blanks removed or added); abap2UI5 src/03 renamed to zmyui5 and /ca2ui5/ui5 with that core - 0 page lines over 255, main 3 (256 and 260)'
---

# rename: the `urls` option keeps a BSP page line at 255 characters

`abaplint --rename` with `"rename": { "urls": true }` (#4732) replaces the
URL of a renamed ICF node inside the pages of a BSP application. abapGit
stores a page as lines of exactly 255 characters - the content padded with
blanks to that width. The replacement is made inside such a line and leaves
its length as it is plus the difference of the two URLs:

```
"uri": "/sap/bc/z2ui5"                              <blanks to 255>
"uri": "/sap/bc/ca2ui5/ui5"                         <blanks to 255>     -> 260 characters
```

A page line over 255 characters does not import as it is: abapGit stores it
cut into chunks with a line break in between, and a `.js` or `.json` page
breaks.

## Proposal

After replacing a URL in a page of a WAPA (the `.wapa.*` page files, not the
XML), bring the line back to the format it was read in: remove the padding
blanks that make it longer than 255, or add blanks when the new URL is
shorter. A line whose content itself no longer fits into 255 characters
needs a line break at a place the page format allows - or, simpler and
honest, an issue naming the page and the line.

## Must not change

Pages that were not padded (a repository that stores pages unpadded); the
XML of the WAPA and of the SICF nodes; the replacement itself.

## Why it matters

It is the last difference between `abaplint --rename` and abap2UI5's own
`tools/bsp_rename` for its `src/03` (BSP, ICF nodes, handler class): with
this fixed and released, `tools/bsp_rename` and
`.github/scripts/rename-service.mjs` can go, and the addons with a BSP
(custom-controls, custom-controls-customer, embed-excel) can rename it with
abaplint instead of leaving it out (`config.renameSkip`).
