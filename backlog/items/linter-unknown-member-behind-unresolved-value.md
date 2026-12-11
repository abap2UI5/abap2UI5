---
target: abap2ui5-linter
title: 'unknown-property: a member name is not judged when its value is not a literal'
summary: 'An attribute whose value the reconstructor cannot resolve (a local variable, a method result, a template with a runtime part) is dropped from the reconstructed view. For those attributes the property walk runs member-too-new and the enum rules on the NAME, but not unknown-property - so a( n = `texxt` v = lv_text ) is green, while the same typo with a literal or a binding is an error'
priority: high
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/242
first_seen: 2026-12-10
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), 2026-12-10, a throwaway app class with two typos on one view: `->a( n = `valeu` v = client->_bind( mv_val ) )` is reported (`sap.m.Input has no property/event/association valeu`, unknown-property, error), `->a( n = `texxt` v = lv_txt )` with `DATA(lv_txt) = get_text( ).` is not - the only finding on that line is unescaped-text-in-attribute, which reads the misspelled name back without doubting it'
  - 'the same linter over this repository''s own app classes (`abap2ui5lint.jsonc`: src and node/srv, 24 classes), 2026-12-10: the run summary reports `read in part  9 sources with 35 values or calls the reconstructor could not read`. Template expressions are in that number too, so it is an upper bound - but every attribute among them is one whose name no rule checks against the metadata'
  - 'filed 2026-12-11 as abap2UI5/linter#242; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#242 merged 2026-12-11, after v0.13.3'
---

# A typo in a member name is green when the value is a variable

## What goes wrong

```abap
DATA(lv_txt) = get_text( ).
DATA(view) = z2ui5_cl_ui5_view_builder=>factory(
    )->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`      v = `sap.m`
        )->a( n = `xmlns:mvc`  v = `sap.ui.core.mvc`
        )->ele( `Page`
            )->tag( `Button`
                )->a( n = `texxt`  v = lv_txt                      " not reported
            )->tag( `Input`
                )->a( n = `valeu`  v = client->_bind( mv_val ) ).  " unknown-property
```

UI5 refuses both views in the same way. The linter sees one of them.

## Current behaviour

A value the reconstructor cannot turn into a string is dropped rather than
invented, and the attribute goes into `node.unresolvedAttrs` instead of
`node.attrs`. The loop that judges those in `lib/properties.mjs` (the block
that starts with "Attributes the reconstructor could not resolve") says it
itself: *the NAME is known even when the value is not, and that is all a
version check needs.* It then runs

- `member-too-new` on the name,
- the value check per branch, when every branch of a `COND` / `SWITCH` is a
  literal (`branchValues`), and `enum-cond-without-else`,
- `unresolved-attribute-value`, for an enum-typed property.

`unknown-property` is not among them. `member-too-new` answers nothing for a
name the control does not have, so the typo falls through all three.

## The change

Run the existence check on every name in `unresolvedAttrs` as well: the same
lookup `unknown-property` does for a resolved attribute (properties, events,
associations, aggregations, the inherited ones, the `allow` list, the
snapshot hint), reported at the attribute's position. Whether
`member-deprecated` can join the loop the same way is worth a look in the
same change - it needs the declaration, not the value.

## What it must not report

- framework attributes (`isFrameworkAttr( )` in `lib/properties.mjs`: the
  `xmlns` declarations, the special attributes, every name with a colon), as
  today;
- a name the reconstructor could not resolve either (`a( n = lv_name v = … )`)
  - there is no name to judge;
- anything on a node whose control is unknown or not in the snapshot -
  `unknown-control` has said it, and the members of an unknown control are
  not known to be missing;
- a member listed in `allow`.

## Measure before shipping

`node cli.mjs <corpus> --no-render --json` over the sample corpora, diffed per
finding type against `main`. An honest corpus should add nothing; a hit is
either a real typo that never rendered a property, or a reader that takes
something for an attribute name that is none.
