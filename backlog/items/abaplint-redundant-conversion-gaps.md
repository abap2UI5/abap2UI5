---
target: abaplint
title: 'redundant_conversion: three shapes the extended check reports and the rule does not'
summary: 'DATA(x) = CONV string( lr->comp ) with a string component, CONV #( xsdbool( ... ) ) for a string formal and CONV #( lr->comp ) for a clike formal - SLIN "Redundant conversion", redundant_conversion silent on all three'
priority: high
state: open
first_seen: 2026-11-24
checked_upstream: 2026-12-20
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5/abap2UI5 1f85280c: a user''s pull (2026-11-24) warned "Redundant conversion for type STRING" on z2ui5_cl_ui5_http_handler->_bootstrap_attributes, `DATA(lv_name) = CONV string( lr_config->n ).` in a LOOP ... REFERENCE INTO, n TYPE string'
  - 'abap2UI5-addons/layout-management 5b1c8b7: the same pull warned on z2ui5_cl_layo_xml_builder->xml_build_table, `->a( n = `growing` v = CONV #( xsdbool( i_growingthreshold <> space ) ) )` with v TYPE string'
  - 'abap2UI5-addons/table-maintenance 3751aca: the same day''s pull warned "Redundant conversion for type ROLLNAME" on z2ui5_cl_tm_pop->get_fixval, `rtti_get_t_ddic_fixed_values( CONV #( dfies->rollname ) )` with the formal `rollname TYPE clike` - CONV # takes the operand''s own type for a generic formal'
  - 'probed 2026-11-24 against abaplint 2.120.113, redundant_conversion on, an isolated syntax-clean class: `take_clike( CONV #( df->roll ) )` - no finding; reported are `DATA(x) = CONV string( lv_string )`, `lv_s = CONV string( lv_s )` and `lv_tgt = CONV string( lr->n )` (typed target); NOT reported are `DATA(x) = CONV string( lr->n )`, `DATA(x) = CONV string( <fs>-n )` and `take_str( CONV #( xsdbool( a > 0 ) ) )`'
  - 'one activation of a consumer system on S/4HANA (2026-11-24) warned "Redundant conversion" at 57 sites - the repository had redundant_conversion off, and most sites are shapes the rule reports when on; two are not: take_clike( CONV #( ''SIMPLE_VIEW'' ) ) (a literal into a generic formal) and take_str( CONV string( lr->n ) ) (a component through a reference as an actual parameter)'
  - 'probed 2026-11-24 against abaplint 2.120.116, every rule on from `abaplint --default`, open-abap-core as dependency, an isolated syntax-clean project with a control finding firing: CONV #( ''SIMPLE_VIEW'' ) into val TYPE clike and take_str( v = CONV string( lr_nv->name ) ) inside LOOP ... REFERENCE INTO - no finding; lv_str = CONV string( lr_nv->name ) on the next line IS reported, and so are take_str( v = CONV string( ls_nv-name ) ) and take_str( v = CONV string( lv_msg ) )'
  - 'abap-util/technical-api#147: a user''s pull (2026-11-30) warned "Redundant conversion for type STRING" on zabaputil_cl_pdf_writer->hex, `result = CONV string( zabaputil_cl_util_context=>conv_get_xstring_by_string( ... ) ).` - result TYPE string, the call returns xstring: the assignment converts anyway, so the CONV is the redundant one (a fourth shape: CONV into the type of a typed target, the operand a functional call of another type)'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: `rv_result = CONV string( to_x( ... ) ).` with rv_result TYPE string and to_x RETURNING xstring - no finding'
  - 'a fifth shape, from four pulls of 2026-12-09 (abap-util/technical-api, abap2UI5-addons/custom-controls twice, a private downstream repository): "Redundant conversion for type F" / "... for type I" on an inline declaration whose operand is an arithmetic expression of the CONV type already - `DATA(lv_x) = CONV f( a-x + ( b-x - a-x ) * lv_share ).` (every operand f), `DATA(lv_week) = CONV i( demand / 52 ).` (demand TYPE i) and `DATA(lv_length) = CONV i( lo_type->length / cv_charsize ).` (both i). custom-controls had redundant_conversion on and was green'
  - 'probed 2026-12-09 against abaplint 2.120.139, every rule on from `abaplint --default`, syntax v757, a control finding firing in a second class (`DATA(t) = CONV string( lv_s ).` - reported): `DATA(lv_x) = CONV f( a + ( b - a ) * a ).` with a, b TYPE f and `DATA(lv_w) = CONV i( n / 52 ).` with n TYPE i - no finding. The rule documents that it skips inline declarations; the kernel reports them when the calculation type equals the CONV type, because then the inferred type does not change'
  - 'abaplint/abaplint#5211 (opened 2026-12-20), extension 1 only: chainType( ) resolves ref->component through a data reference, so DATA(x) = CONV string( lr->n ) and take_str( v = CONV string( lr->n ) ) are reported. <fs>-n was already reported on main ab40847b6 (measured). 4 new tests, the 2 positive ones failed on main; full core suite and lint green. Extensions 2-3 and the fourth and fifth shapes stay open for further pull requests'
  - 'abaplint/abaplint#5211 merged 2026-12-20 (extension 1, ref->component); not yet in a release (2.120.149 is the latest). Extensions 2-3 and the fourth and fifth shapes are still open'
  - 'abaplint/abaplint#5211 released in 2.120.150 (2026-12-21)'
  - 'abaplint/abaplint#5234 (opened 2026-12-21): the fifth shape - an inline CONV i/f of an arithmetic expression whose calculation type is already i/f. Measured on main e3208d29d: CONV # at a clike/csequence formal is reported by inline_generic_source, at a simple/any formal and the fourth shape (typed target, call of another type) by redundant_conversion itself; only CONV #( xsdbool( ... ) ) at a string formal is reported by no rule and stays open'
  - 'abaplint/abaplint#5234 merged and released in 2.120.151 (2026-12-21); only CONV #( xsdbool( ... ) ) at a string formal is left'
  - 'probed 2026-12-26 on 2.120.154 with every rule on, a control finding firing: `take( CONV #( xsdbool( 1 = 2 ) ) )` at a string formal - no finding'
---

# redundant_conversion: three shapes the extended check reports and the rule does not

```abap
LOOP AT it REFERENCE INTO DATA(lr).            " it: TABLE OF ty_nv, n TYPE string
  DATA(lv_name) = CONV string( lr->n ).        " SLIN: Redundant conversion for type STRING
ENDLOOP.

take_str( CONV #( xsdbool( amount > 0 ) ) ).   " take_str IMPORTING v TYPE string
                                               " SLIN: Redundant conversion for type STRING

take_clike( CONV #( df->roll ) ).              " take_clike IMPORTING val TYPE clike
                                               " SLIN: Redundant conversion for type ROLLNAME
```

`redundant_conversion` reports `DATA(x) = CONV string( lv_string )` and
`lv_tgt = CONV string( lr->n )` into a typed target. It is silent when the
target is an **inline declaration and the operand a component** - reached
through a data reference (`lr->n`) or a field symbol (`<fs>-n`) - and for a
`CONV #( )` whose inferred target is the type of the formal parameter it is
passed to, around a built-in function. And for `CONV #( x )` passed to a
**generic** formal (`clike`, `csequence`, `any`): `#` then resolves to the
operand's own type, so the CONV converts nothing.

**Proposal.** Three extensions of the rule:

1. for an inline declaration `DATA(x) = CONV t( operand )`, resolve the
   operand's type through `->` and `-` component selectors, as the rule
   already does when the target is declared;
2. report `CONV #( <functional call or built-in function> )` as an actual
   parameter, when `#` resolves to the formal's own type and the formal is
   passed by value or the operand is an expression (the kernel creates the
   temporary anyway);
3. report `CONV #( operand )` as the actual of a generic formal - `#` takes
   the operand's type, the result is the operand.

Two more shapes, measured on 2.120.116 (a consumer system,
2026-11-24):

```abap
take_clike( CONV #( 'SIMPLE_VIEW' ) ).        " a literal into a generic formal - # is the literal's type
LOOP AT lt_nv REFERENCE INTO DATA(lr_nv).
  take_str( v = CONV string( lr_nv->name ) ). " not reported - name TYPE string
  lv_str = CONV string( lr_nv->name ).        " reported
ENDLOOP.
```

The first is extension 3 with a literal operand. The second is extension 1 for
an actual parameter instead of an inline declaration: the rule resolves
`ls_nv-name` there, and `lr_nv->name` into a typed variable, but not
`lr_nv->name` as the actual of a `string` formal.

A fourth shape (2026-11-30): the target is typed, the CONV names its type,
and the operand is a call of another type - the assignment would convert just
the same:

```abap
rv_result = CONV string( to_x( val ) ).   " rv_result TYPE string, to_x RETURNING xstring
```

A fifth shape (2026-12-09): an inline declaration whose operand is an
arithmetic expression that already has the CONV type as its calculation type.
The rule skips inline declarations on purpose - removing the CONV usually
changes the inferred type - but here it does not, and the system reports it:

```abap
DATA(lv_x)    = CONV f( a + ( b - a ) * share ).   " a, b, share TYPE f
DATA(lv_week) = CONV i( demand / 52 ).             " demand TYPE i
" SLIN: Redundant conversion for type F / for type I
```

Report an inline `CONV t( <arithmetic> )` when the calculation type of the
expression is `t` (all operands `i` for `i`, any `f` operand without `decfloat`
for `f`, ...). Not when the calculation type differs - `CONV i( lv_p / 2 )`
or `CONV f( n / 52 )` with `n TYPE i` change the type and stay.

**Not reported.** A CONV whose operand is generic (`clike`, `any`) - there the
CONV fixes the type; a CONV whose target differs from the operand's type in
length; a CONV in a comparison or arithmetic expression.

**Where.** `redundant_conversion`. **Effort:** M.

**Source.** abap2UI5 and layout-management, a user's pull on S/4HANA.
