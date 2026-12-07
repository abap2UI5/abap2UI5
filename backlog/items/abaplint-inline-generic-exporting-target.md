---
target: abaplint
title: 'inline_generic_source: DATA( ) as the actual parameter of a generic EXPORTING formal'
summary: 'load( IMPORTING url = DATA(lv_url) ) with url TYPE clike - SLIN "The fixed type STRING is used for the generic type CLIKE"; inline_generic_source reports DATA(x) = generic, not an inline target at a generic formal'
priority: low
state: done
done: 2026-12-07
filed: https://github.com/abaplint/abaplint/pull/5001
first_seen: 2026-12-01
upstream: abaplint/abaplint
evidence:
  - 'one pull of a downstream app repository into a consumer system (2026-12-01): "The fixed type "STRING" is used for the generic type "CLIKE"" (warning) on lo_viewer->load_data( IMPORTING assigned_url = DATA(lv_url) ... ), assigned_url TYPE clike. Fixed with DATA lv_url TYPE string before the call'
  - 'probed 2026-12-01 against abaplint 2.120.127, every rule on from `abaplint --default`, open-abap-core as dependency, syntax v757, an isolated project with control findings firing (inline_packed_computation, no_public_attributes): METHODS load EXPORTING url TYPE clike, load( IMPORTING url = DATA(lv_url) ) - no finding'
  - 'filed 2026-12-07 as abaplint/abaplint#5001 (inline_generic_source: an inline declaration at a generic EXPORTING formal and CONV # at a generic IMPORTING formal; clike measured, csequence and xsequence reported by the rule''s existing fixed types, unmeasured); no new finding of the rule over the 15 ecosystem repositories'
  - 'merged 2026-12-07 as abaplint/abaplint#5001'
---

# inline_generic_source: DATA( ) as the actual parameter of a generic EXPORTING formal

```abap
METHODS load EXPORTING url TYPE clike.
...
load( IMPORTING url = DATA(lv_url) ).        " SLIN: The fixed type STRING is used for the generic type CLIKE

DATA lv_url2 TYPE string.
load( IMPORTING url = lv_url2 ).             " fine
```

An inline declaration takes the type of the formal it is bound to; a generic
formal gives none, so the kernel picks a fixed type (`string` for
`clike`/`csequence`) and warns about the pick. `inline_generic_source`
reports the same decision for `DATA(x) = <generic data object>`; the inline
target of a generic `EXPORTING`/`CHANGING`-like position is not covered. The
pattern is common with the classic GUI-control wrappers (`assigned_url TYPE
clike`).

**Proposal.** Report `DATA( )` / `FINAL( )` as the actual parameter of an
`EXPORTING` (or `RECEIVING`) formal with a generic type, in
`inline_generic_source`. Quick fix: declare the variable with the type the
kernel picks before the call.

**Not reported.** A formal with a complete type; an explicitly declared
actual parameter.

**Where.** `inline_generic_source`. **Effort:** S.

**Source.** A consumer system, one pull of a downstream app repository.

Related: `abaplint-conv-generic-formal-fixed-type` (the same kernel pick for
`CONV #( )` into a generic IMPORTING formal).
