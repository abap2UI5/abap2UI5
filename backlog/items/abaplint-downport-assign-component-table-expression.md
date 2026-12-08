---
target: abaplint
title: 'downport: ASSIGN COMPONENT ... OF STRUCTURE itab[ ... ] drops the component and assigns the row'
summary: 'the 702 downport writes READ TABLE itab ... ASSIGNING <fs> for ASSIGN COMPONENT comp OF STRUCTURE itab[ ... ] TO <fs> - the component is lost, a generic <fs> points at the whole row; filed as abaplint/abaplint#4943'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/4943
done: 2026-12-05
first_seen: 2026-11-29
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - 'abap-cloud-gui, 2026-11-29: a unit test of its report runtime run on the 7.02-downported code failed in the transpiled runtime (setCharacter of a structure) - ASSIGN COMPONENT ... OF STRUCTURE <tab>[ 2 ] TO <box> had become READ TABLE <tab> INDEX 2 ASSIGNING <box>; reproduced with @abaplint/cli 2.120.125'
  - 'abap2UI5-addons/abap-cloud-gui report testclasses:1724, abap-util and table-content-loader xlsx testclasses:1541 read the row into a field symbol first and assign the component from it (from the duplicate abaplint-downport-assign-component-of-table-expression, merged here 2026-11-29)'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same: the lowering still drops COMPONENT ... OF STRUCTURE for a table expression operand'
  - 'abaplint/abaplint#4943 opened 2026-12-05: the row is read into a field symbol of its own and the component is assigned from it when the row was found'
  - 'abaplint/abaplint#4943 merged 2026-12-05; no release carries it yet'
---

# downport: `ASSIGN COMPONENT … OF STRUCTURE itab[ … ]` drops the component

**A fix is ready:** branch `downport-assign-component-of-table-expression` of
the fork `oblomov-dev/fork-abaplint` (commit 5442311, on abaplint `main` at
10b716d) - the change in `assignWithTable( )` of
`packages/core/src/rules/downport.ts`, two tests in
`packages/core/test/rules/downport.ts`, `npm test` of `packages/core` green
(17532 passing, lint, schema and API extractor clean). To open the pull
request:
https://github.com/abaplint/abaplint/compare/main...oblomov-dev:fork-abaplint:downport-assign-component-of-table-expression?expand=1
- the text below is its description. If upstream `main` has moved on, rebase
the branch first.

## Current behaviour

`assignWithTable( )` takes the table expression of the source for the whole
source, also behind `COMPONENT ... OF STRUCTURE`:

```abap
ASSIGN COMPONENT 'BOX' OF STRUCTURE <tab>[ 2 ] TO <box>.
ASSIGN COMPONENT 'BOX' OF STRUCTURE tab[ 1 ] TO <box>.
```

is downported (v702, `@abaplint/cli` 2.120.125) to

```abap
READ TABLE <tab> INDEX 2 ASSIGNING <box>.
READ TABLE tab INDEX 1 ASSIGNING <box>.
```

The component is gone and `<box>` points at the whole row. With a generic
`<box>` (`TYPE any`) this compiles, and writes the row where the field was
meant.

## The change (on the fork branch)

The row is read into a field symbol of its own, and the component is
assigned from it when the row was found - not found leaves `sy-subrc` 4 and
the target as it was, as `ASSIGN` with a table expression does:

```abap
FIELD-SYMBOLS <temp1> TYPE any.
READ TABLE tab INDEX 2 ASSIGNING <temp1>.
IF sy-subrc = 0.
  ASSIGN COMPONENT 'BOX' OF STRUCTURE <temp1> TO <box>.
ENDIF.
```

Index and key conditions both, on a table or a field symbol.

## Workaround until it is released

Assign the row first, then the component:

```abap
ASSIGN <tab>[ 2 ] TO FIELD-SYMBOL(<row>).
ASSIGN COMPONENT 'BOX' OF STRUCTURE <row> TO <box>.
```
