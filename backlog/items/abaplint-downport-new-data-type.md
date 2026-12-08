---
target: abaplint
title: 'The 702 downport writes CREATE OBJECT for NEW of a data type in an operand position or into a component target'
summary: 'm( NEW ty_t( ( `a` ) ) ) and ls-ref = NEW ty_s( a = 1 ) still become CREATE OBJECT - the target positions were fixed by abaplint#4819 (merged 2026-11-27), these need the rule to resolve the type name itself'
priority: medium
state: done
done: 2026-12-08
filed: https://github.com/abaplint/abaplint/pull/5013
first_seen: 2026-11-27
checked_upstream: 2026-12-08
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 main, src/01/02/z2ui5_cl_ui5_srv_model.clas.testclasses.abap (1dc0803): the test writes CREATE DATA by hand, with the comment that the downport writes the NEW of a type of a local interface as CREATE OBJECT ... TYPE lif_intf_attr; written up in abap-check on 2026-11-24'
  - 'probed 2026-11-27 against abaplint main after 2.120.122, rule downport, syntax v702: DATA(lr) = NEW tt( ). becomes DATA temp1 TYPE REF TO tt. CREATE OBJECT temp1 TYPE tt.; lrs = NEW ty_s( a = 1 ). becomes CREATE OBJECT lrs TYPE ty_s EXPORTING a = 1.; lr = NEW ty_t( ( `a` ) ( `b` ) ). becomes CREATE OBJECT lr TYPE ty_t ClassDefinitionNotFound ERROR., which does not parse; DATA(lr3) = NEW zcl_p=>ty_t( ). becomes CREATE OBJECT temp1 TYPE zcl_p.'
  - 'rules/downport.ts newDataReference handles target = NEW type|#( [one value] ) with a declared target only (abaplint/abaplint#4404, 2.120.72); every other position falls through to the CREATE OBJECT path'
  - 'upstream search 2026-11-27 (open issues and pull requests of abaplint/abaplint): nothing on it; filed the same day as abaplint/abaplint#4819 - components, rows and an inline target become CREATE DATA plus VALUE. Left open by it: NEW of a data type in an operand position (m( NEW ty_t( ... ) ) still writes the CREATE OBJECT that does not parse), a named type into a component target (ls-ref = NEW ty_s( ... )), and one row into a generic reference - there the rule would have to resolve the type name itself'
  - 'abaplint/abaplint#4819 merged 2026-11-27: a declared or inline target, components, rows and types of a class or interface become CREATE DATA plus VALUE. Left open, as the pull request says: NEW of a data type in an operand position (an argument of a method call), a named type into a component target (ls-ref = NEW ty_s( a = 1 ), with # it works), and one row into a generic reference (md = NEW ty_t( ( `a` ) ) with md TYPE REF TO data)'
---

# The 702 downport: `NEW` of a data type becomes `CREATE OBJECT` (what is left after #4819)

```abap
DATA(lr_tab) = NEW ty_t( ).
lr_str = NEW ty_s( a = 1 ).
lr_tab = NEW ty_t( ( `a` ) ( `b` ) ).
```

All three create a data object. The downport treats them as an instantiation:

```abap
CREATE OBJECT temp1 TYPE ty_t.
CREATE OBJECT lr_str TYPE ty_s EXPORTING a = 1.
CREATE OBJECT lr_tab TYPE ty_t ClassDefinitionNotFound ERROR.
```

The first two do not activate, the third does not parse - and a statement
that does not parse stops the downport for the rest of the file.

## Proposal

When the type after `NEW` (or the inferred type of `#`) is not a class,
write `CREATE DATA ref TYPE <type>.` and assign the content through `->*` as
`VALUE <type>( ... )`, so the existing VALUE lowering takes it from there.

## Must not change

`NEW` of a class, or of a type that resolves to an object reference; the form
that works today, `lr = NEW #( `x` )` with a declared target.
