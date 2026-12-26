---
target: abaplint
title: 'single_use_expression_temp inlines a data reference as a method receiver and a RETURNING value into a converting target'
summary: 'two cases where single_use_expression_temp reports a temporary that must stay and its quick fix breaks the code: v->comp with v a data reference becomes meth( )->comp, which check_syntax rejects, and <fs> = v. with v holding a RETURNING value becomes <fs> = meth( ), which moves the conversion into the callee - the uncatchable CONVT_NO_NUMBER that the temporary was written to avoid. Until both are fixed the rule cannot be switched on in abap2UI5'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5210
done: 2026-12-21
first_seen: 2026-12-14
checked_upstream: 2026-12-20
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 main 018a23e8, @abaplint/cli 2.120.144, single_use_expression_temp alone: 196 findings over src and node/srv, 175 of them in .testclasses.abap, 14 in src, 7 in node/srv'
  - 'the quick fix of all of them (abaplint --fix with only this rule): 16 check_syntax "Not an object reference(AttributeChain)" in src/01/02/z2ui5_cl_ui5_srv_model.clas.testclasses.abap and z2ui5_cl_ui5_srv_bind.clas.testclasses.abap - DATA(lr_attri) = mo_model->main_attri_search( ... ). ... lr_attri->name became main_attri_search( ... )->name; main_attri_search returns REF TO z2ui5_if_ui5_types=>ty_s_attri'
  - 'abaplint main bc7814cf3, packages/core/src/rules/single_use_expression_temp.ts: a read followed by -> is classified as Placement.Receiver unless the next token is *; the type of the variable is not looked at'
  - 'src/01/02/z2ui5_cl_ui5_srv_model_in.clas.abap, two places: DATA(lv_bool) = io_delta->get_boolean( iv_path ). <comp> = lv_bool. - commented "assigning the RETURNING value directly into a numeric <comp> converts at ENDMETHOD (uncatchable CONVT_NO_NUMBER dump) instead of raising CX_SY_CONVERSION_NO_NUMBER into CATCH". The rule reports both and the fix writes <comp> = io_delta->get_boolean( iv_path ). Not verified on a system here; the comment is the repository''s'
  - 'the same run, outside the rule''s defects: in node/srv the fix merges view builder chains (page = view->ele( ... ). page->tag( ... ) into one chain), against the house layout of the view-chain-layout skill'
  - 'upstream search 2026-12-14 (issues and pull requests of abaplint/abaplint, "single_use_expression_temp"): nothing on either case'
  - 'abaplint/abaplint#5210 (opened 2026-12-20): a data reference is no longer inlined as a receiver; v = m( ). y = v. is no longer reported when y is generic or of another known type than v (same-typed targets, references, built-in functions and unknown/void types still are). 6 new tests, all 6 failed on main ab40847b6; full core suite and lint green'
  - 'abaplint/abaplint#5210 merged 2026-12-21; not yet in a release (2.120.149 is the latest)'
  - 'abaplint/abaplint#5210 released in 2.120.150 (2026-12-21)'
  - 'measured 2026-12-26 on 2.120.154 with .testclasses.abap excluded: 22 findings, 15 in src and 7 in node/srv, neither of the two shapes among them; abap2UI5 leaves the rule off as a matter of style'
---

# `single_use_expression_temp`: two temporaries it must leave alone

## Data reference as receiver

```abap
DATA(lr_attri) = mo_model->main_attri_search( lr_ref ).  " REF TO ty_s_attri
cl_abap_unit_assert=>assert_equals( exp = `X` act = lr_attri->name ).
```

The rule reports `lr_attri`, and the fix writes
`main_attri_search( lr_ref )->name`. That is valid only for an object
reference; for a data reference `check_syntax` reports "Not an object
reference". The rule has to check that the variable is an object reference
before taking `v->` as a receiver.

## RETURNING value into a converting target

```abap
DATA(lv_bool) = io_delta->get_boolean( iv_path ).
<comp> = lv_bool.          " <comp> numeric at runtime
```

The temporary converts at the caller, where `CATCH cx_sy_conversion_no_number`
around the statement sees the exception. `<comp> = io_delta->get_boolean( ... )`
hands the target to the method and converts at `ENDMETHOD`, where the
exception is not catchable. The rule already refuses expressions whose type
depends on the target. A method call into a target of another, or a generic,
type needs the same refusal.

## Expected

No finding for either. Then the rule can be switched on for src with
`.testclasses.abap` excluded - tests name their temporaries on purpose
(`li_first`, `li_second`).
