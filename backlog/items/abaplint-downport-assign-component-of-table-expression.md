---
target: abaplint
title: 'The 702 downport of ASSIGN COMPONENT ... OF STRUCTURE itab[ n ] loses the component'
summary: 'ASSIGN COMPONENT c OF STRUCTURE itab[ n ] TO <fs> is lowered so that the component selection is lost - the field symbol points at the row, silently'
priority: high
state: open
first_seen: 2026-11-29
checked_upstream: 2026-11-29
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/abap-cloud-gui report testclasses:1724, abap-util and table-content-loader xlsx testclasses:1541 read the row into a field symbol first and assign the component from it'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same: the lowering still drops COMPONENT ... OF STRUCTURE for a table expression operand'
---

# The 702 downport: `ASSIGN COMPONENT ... OF STRUCTURE itab[ n ]`

```abap
ASSIGN COMPONENT `NAME` OF STRUCTURE lt_rows[ 1 ] TO <fs>.
```

The table expression is outlined, and the `COMPONENT ... OF STRUCTURE` part
does not survive: `<fs>` ends up assigned to the row, not to its component.
It compiles; the value is wrong.

## Proposal

Outline the row into a field symbol (`READ TABLE ... ASSIGNING <row>`) and
keep `ASSIGN COMPONENT ... OF STRUCTURE <row> TO <fs>`.
