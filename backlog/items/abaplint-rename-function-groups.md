---
target: abaplint
title: 'rename: function groups (FUGR) and their function modules'
summary: 'abaplint/abaplint#4964 (merged 2026-12-06) renames the function group, its main program and includes; the function modules and their CALL FUNCTION literals keep their names - it still blocks the namespace rename of rfc-connector, whose RFC entry points are named in the customer namespace'
priority: high
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4969
upstream: abaplint/abaplint
first_seen: 2026-11-26
checked_upstream: 2026-12-06
evidence:
  - 'abaplint 2.120.120 Renamer.factory: no FUGR - "Renaming of FUGR not yet supported"'
  - 'audit 2026-11-26 (backlog item abap2ui5-addon-rename-gaps): rfc-connector has a function group and SUSH objects (not renameable) and Z2UI5_CL_RFC_CONNECTOR_HANDLER with 30 characters - no namespace rename'
  - 'gh search 2026-11-26 (repo:abaplint/abaplint, issues and pull requests: "rename function group", "renaming FUGR"): nothing'
  - 'gh search 2026-12-06 (repo:abaplint/abaplint, issues and pull requests: "rename function group", "rename FUGR", "rename function module"): nothing'
  - 'filed as abaplint/abaplint#4964 (2026-12-06): RenameFunctionGroup renames the group, SAPL<group> and the L<group>xxx includes - files, INCLUDES-SOBJ_NAME, PROGDIR-NAME, dynpro PROGRAM, FUNCTION-POOL, INCLUDE and PERFORM ... IN PROGRAM, namespaced groups too. Tried on open-abap-core: its four function groups renamed in one run, the same distinct issues before and after. Left open: the function modules and their CALL FUNCTION literals keep their names'
  - 'abaplint/abaplint#4964 merged 2026-12-06: FUGR is renamed (group, SAPL<group>, L<group>xxx, files, XML, FUNCTION-POOL, INCLUDE, PERFORM ... IN PROGRAM). Left open: the function modules - a FUNC is no object of its own in abaplint, so a rename pattern cannot match it today; it needs a module renamer (FUNCNAME, the module file, FUNCTION, CALL FUNCTION literals) and the CLI to offer the modules to the patterns'
  - 'the function modules filed as abaplint/abaplint#4969 (2026-12-06): Renamer FUNC (FUNCNAME, module file, FUNCTION, CALL FUNCTION literals), the CLI offers the modules of the groups to the patterns as FUNC, and a file renamed by group and module is written once. Tried on open-abap-core: its 20 modules renamed, the same issues before and after, no old CALL FUNCTION literal left'
  - 'abaplint/abaplint#4969 merged 2026-12-06: function modules are renamed (FUNC), the CLI offers them to the patterns; with #4964 the function group and its modules are renameable'
---

# rename: function groups (FUGR)

## Why

Every repository of the abap2UI5 ecosystem has to be renameable into a
customer namespace. **rfc-connector** cannot be: its RFC entry points live in
a function group, and abaplint has no renamer for `FUGR`.

## Proposed

A `FUGR` renamer, used by a pattern of `type: "FUGR"`:

- the group (`<name>.fugr.xml`, the folder of its includes), its includes
  `L<group>TOP`, `L<group>UXX`, `L<group>U01`... and `SAPL<group>`;
- every function module matched by the same pattern (`FUNC` names are
  global like class names), with its `CALL FUNCTION 'NAME'` references - which
  are literals, so this needs the literal handling of #4719 or the renamer has
  to rewrite exactly the `CALL FUNCTION` operand;
- the 26-character limit of a function group name and 30 of a function module.

## Must not

Rename a `CALL FUNCTION` of a module that is not part of the renamed set
(SAP standard, another group).
