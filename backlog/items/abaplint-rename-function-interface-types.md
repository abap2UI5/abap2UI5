---
target: abaplint
title: 'rename: the parameter types of a function module interface'
summary: 'the FUNC renamer (abaplint/abaplint#4969) renames the module, its file and the CALL FUNCTION literals, but not the types of its parameters - TYP and DBFIELD in the .fugr.xml and the *" interface comment of the module keep the old name, so the renamed group refers to structures that no longer exist; the namespace rename of an RFC add-on patches them by hand'
priority: medium
state: done
first_seen: 2026-12-12
filed: https://github.com/abaplint/abaplint/pull/5159
checked_upstream: 2026-12-16
done: 2026-12-16
evidence:
  - 'abaplint 2.120.145, an RFC add-on renamed to /Z2UI5/ with the workaround below turned off: the renamed .fugr.xml still holds <TYP>Z2UI5_S_RFC_REQ</TYP> (and the other parameter types) next to the renamed table /Z2UI5/S_RFC_REQ; the module file keeps *"     VALUE(IS_REQ) TYPE  Z2UI5_S_RFC_REQ in its interface comment. abaplint itself reports nothing - the renamed group names types the renamed package no longer has'
  - 'abap2UI5 9a20a1e (#3207), .github/shared/rename.mjs renameFunctionInterface: after the abaplint run, every renamed name is replaced as a whole word in the .fugr.xml and in the *" lines of the function group files - a workaround every repository with a function group carries through the shared script'
  - 'gh search 2026-12-12 (repo:abaplint/abaplint, issues and pull requests: "rename function module parameter type"): nothing'
  - 'filed 2026-12-16 as abaplint/abaplint#5159 on main f615702d0: RenamerHelper.renameDDICFUGRReferences( ), called by the TABL, DTEL and TTYP renamers - TYP, DBSTRUCT and DBFIELD (whole name or <name>-<field>) in the .fugr.xml and the name after TYPE/LIKE/STRUCTURE in the *" comment, whole names only; 3 new tests fail without it, core suite 21169 passing. Once released, renameFunctionInterface in .github/shared/rename.mjs can go'
  - 'merged 2026-12-16 18:40 as abaplint/abaplint#5159, in no release yet (latest 2.120.146); renameFunctionInterface in .github/shared/rename.mjs stays until a release has it'
  - 'released 2026-12-17 in @abaplint/core and @abaplint/cli 2.120.147 (git tag --contains of the merge commit)'
---

# rename: the parameter types of a function module interface

## Motivation

Since abaplint/abaplint#4964 and #4969 a function group and its modules are
renameable. The interface of a module is the part left over: its
parameters are typed with DDIC objects (a structure, a table type, a data
element) that the same run renames, yet the references to them stay:

```xml
<!-- src/z2ui5_fg_rfc.fugr.xml after the rename -->
<RSIMP>
 <PARAMETER>IS_REQ</PARAMETER>
 <TYP>Z2UI5_S_RFC_REQ</TYP>          <!-- the table is /Z2UI5/S_RFC_REQ now -->
</RSIMP>
```

```abap
FUNCTION /z2ui5/fm_rfc_connector.
*"----------------------------------------------------------------------
*"*"Local Interface:
*"  IMPORTING
*"     VALUE(IS_REQ) TYPE  Z2UI5_S_RFC_REQ
```

abaplint reads the interface from the XML and finds nothing to report
(the old type is only void there). A system the group is pulled into then
finds a parameter typed with an object that does not exist.

## Proposal

The FUNC renamer (or the renamer of the DDIC type, the way a class
reference is followed today) also renames:

- `TYP` and `DBFIELD` of `RSIMP`, `RSCHA`, `RSEXP`, `RSTBL` in the
  `.fugr.xml` (the latter as `TABNAME-FIELD`, only the table part),
- the type names of the `*"` interface comment of the module file, which
  the system rewrites from the XML anyway but which a reader and a diff see.

**Not renamed.** A type outside the patterns of the run, and a name that
only contains the old name (`Z2UI5_S_REQUEST` when `Z2UI5_S_REQ` is
renamed): only whole names.

**Where.** `@abaplint/core`, `objects/rename/rename_function_group.ts` (or
the FUNC part of it) and the references of the DDIC renamers. **Effort:** S.

**Source.** The namespace rename of an RFC add-on, 2026-12-12.

Related: `abaplint-rename-function-groups` (done).
