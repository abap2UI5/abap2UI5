---
target: abaplint
title: 'downport: VALUE #( ) for a parameter typed REF TO object is left as it is - the statement is a parser error at v702, and the rule says nothing'
summary: '`take( app = VALUE #( ) names = VALUE #( ( `A` ) ) )` with app TYPE REF TO object: --fix rewrites the second constructor into a temporary and leaves the first where it stands, so the statement stays 7.40 syntax; the only finding is parser_error, the downport rule reports neither a fix nor "cannot downport". The same call with app TYPE REF TO a class is downported (DATA temp TYPE REF TO zcl ... CLEAR temp)'
priority: low
state: done
filed: https://github.com/abaplint/abaplint/pull/5048
done: 2026-12-11
first_seen: 2026-12-01
checked_upstream: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/ui-toolkit - two unit tests passed an unbound reference as `app = VALUE #( )` to a method whose parameter is TYPE REF TO object; the 7.02 gate of the repository (a scratch copy, `abaplint --fix`, then a lint at v702) failed with "Statement does not exist in the configured ABAP version(or a parser error)" on both statements, and nothing named the constructor. The tests declare a typed reference variable instead'
  - 'probed 2026-12-01 against abaplint 2.120.125, syntax v702, rules downport, parser_error, check_syntax and unknown_types on, one isolated class, `abaplint --fix` and then a lint: `lv_count = take( app = VALUE #( ) names = VALUE #( ( `A` ) ) ).` with `app TYPE REF TO object` keeps `app = VALUE #( )` while `names` becomes a temporary - 2 findings, both parser_error, none of downport. With `app TYPE REF TO zcl_probe_dp` the same file is downported completely (`DATA temp1 TYPE REF TO zcl_probe_dp. CLEAR temp1.`) and lints with 0 issues'
  - 'fix filed 2026-12-10 as abaplint/abaplint#5048: the inferred type of VALUE #( ) for a REF TO object / REF TO data target is now REF TO object / REF TO data, so the constructor becomes a typed temporary; 3 new downport tests, 2 fail without the change, the full core suite passes (19642)'
  - 'abaplint/abaplint#5048 merged 2026-12-10 (after v2.120.140)'
  - 'measured 2026-12-11: the class of the probe above, syntax v702, rules downport, parser_error and check_syntax, `abaplint --fix` and then a lint - 2.120.125 leaves `app = VALUE #( )` and reports parser_error, 2.120.142 downports the statement and reports nothing; released in 2.120.142 (abaplint/abaplint#5048)'
---

# downport: `VALUE #( )` where the type is `REF TO object`

```abap
CLASS-METHODS take
  IMPORTING
    app           TYPE REF TO object
    names         TYPE ty_t_name
  RETURNING
    VALUE(result) TYPE i.
...
lv_count = take( app   = VALUE #( )
                 names = VALUE #( ( `A` ) ) ).
```

After `abaplint --fix` at v702:

```abap
DATA temp1 TYPE zcl_probe_dp=>ty_t_name.
CLEAR temp1.
INSERT `A` INTO TABLE temp1.
lv_count = take( app   = VALUE #( )
                 names = temp1 ).
" lint: Statement does not exist in the configured ABAP version(or a parser error), "lv_count" (parser_error)
```

The constructor for the table is moved into a temporary; the one whose
inferred type is the generic object reference is skipped without a word, so
what is left is neither 7.02 code nor a finding that says why. With a
parameter typed `REF TO zcl_probe_dp` the rule writes
`DATA temp1 TYPE REF TO zcl_probe_dp. CLEAR temp1.` and the file is clean.

**Proposal.** Treat `REF TO object` (and `REF TO data`) like any other
reference type when the downport rule infers the type of `VALUE #( )`: declare
the temporary with that type and `CLEAR` it. If there is a reason not to,
report "Cannot downport" at the constructor, as the rule does for a void type,
instead of leaving the parser error as the only message.

**Not reported / unchanged.** A constructor whose type is inferred as a class
or interface reference, a structure or a table - they are downported today.

**Where.** `downport`, the `VALUE #( )` with an inferred type. **Effort:** S.

**Source.** abap2UI5-addons/ui-toolkit, its 7.02 gate (2026-12-01).
