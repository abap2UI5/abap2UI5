---
target: abaplint
title: 'rename: method parameters and macros (known upstream)'
summary: the renamer's open bugs for interface methods (#3246, open PR #5103 by another contributor; our #5135 closed as its duplicate), method parameters (#3134) and macros (#1466) - not hit by us, since the namespace rename renames objects only (CLAS, INTF, TABL) and src/ has no macro; recorded so the three are checked before a rename of members is ever planned
priority: low
state: filed
filed: https://github.com/abaplint/abaplint/issues/3134
upstream: abaplint/abaplint
first_seen: 2026-11-26
checked_upstream: 2026-12-16
evidence:
  - 'interface members done 2026-12-16: #5103 (prefix of method references) and our #5136 (attributes, definition edit in its own file, prepareRename placeholder) merged, #3246 closed; left: #3134 (method parameters) and #1466 (macros), both open'
  - 'abaplint 2026-12-15: follow-up PR #5136 on main 119ee0b7d - memberNameRange also for renameVariable and the definition edit, definition edit with the URI of the definition, prepareRename without prefix; 2 new tests fail on main, core suite 20790 passing'
  - 'abaplint main 119ee0b7d (#5103 merged 2026-12-15 08:36, only its own commit): the three tests of the closed #5135 run against it - from the definition passes; rename started at a prefixed call in the implementing class leaves METHODS foo in the interface (the definition edit still uses the URI of the cursor); zif_foo~attr = 2 still becomes bar = 2; prepareRename still offers zif_foo~foo / zif_foo~attr as placeholder'
  - 'abaplint 2026-12-15: #5135 closed by larshp at 08:32 as duplicate of #5103 (jay23606, open since 2026-12-12, Fixes #3246); the #5103 diff fixes only the ~ prefix in renameMethod - it leaves the definition edit with the URI of the cursor (rename started in the class), interface attributes (renameVariable) and the prepareRename placeholder as they are'
  - 'abaplint main 3d8533680, 2026-12-15: LSP rename of an interface member replaced the whole "zif_foo~foo" token (METHOD zif_foo~foo became METHOD bar; zif_foo~attr = 2 became bar = 2), and for a method started in the implementing class the definition edit went to the class file at the interface line (PUBLIC SECTION became PUBLIC SbarION); PR #5135 replaces only the part after the last ~ and uses the URI of the definition, 3 new tests fail without it, core suite 20790 passing; #3134 (parameters) and #1466 (macros) not touched'
  - 'gh search 2026-11-26: abaplint/abaplint#3246 "renaming an interface method fails" open (2024-02-22); #3134 "renaming method parameter doesnt fully work" open (2023-10-17); #1466 "renaming, does not work well inside macros" open (2020-10-20)'
  - 'abap2UI5 main, 2026-11-26: rename.jsonc renames object names only (type CLAS|INTF|TABL, ^z2ui5_(.*)$); npm run rename green, 0 issues; no DEFINE in src/ - none of the three is hit by us'
---

# rename: interface methods, method parameters and macros

**Not hit by us.** The namespace rename changes object names; the members of
`z2ui5_if_client` and every other interface keep their names (they are the
public API, rule 5). No source of abap2UI5 defines a macro.

Recorded so that the three upstream issues are known before anyone plans a
rename of members (an API rename with abaplint, or an addon with macros).
Nothing to file - add evidence here if a repository of ours runs into one.
