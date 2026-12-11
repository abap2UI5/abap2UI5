---
target: abap2ui5-linter
title: 'selectedKey is bound and the items of the control carry no key'
summary: 'A Select, ComboBox, SegmentedButton or IconTabBar whose selectedKey is bound, with items written without a key: every item has the same empty key, so the bound attribute cannot tell them apart - whatever the user picks, the backend reads an initial value. The view loads and renders the texts. No rule looks at the pair'
priority: low
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/255
first_seen: 2026-12-11
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), a throwaway app class, 2026-12-10/11, every default rule on: a Select with selectedKey = client->_bind( mv_key ), items bound to a table and a core:Item template with a text and no key - no finding'
  - 'read in OpenUI5 1.154: sap.ui.core.Item key is a string property with defaultValue null'
  - 'measured 2026-12-11 with a throwaway detector over the documents the abap2UI5-linter 0.13.3 reconstructs from abap2UI5 (src and node/srv, 3050b74), samples (3468ab2), samples-controls (67e970b) and samples-stack (4dc3733) - 984 classes, 910 of them building a view, 1,054 documents: 174 controls with a bound selectedKey whose items all carry a key, and no control whose items have none'
  - 'the same run, what the first detector took for a site and is none: nine Select in three classes whose items DO write a key, with a value the reconstructor does not resolve (a loop variable, a string template with sy-index, a constant of another class) - the attribute is dropped from the reconstructed document; and two IconTabBar whose fifth item is an IconTabSeparator, which has no key property'
  - 'no case from an app in the field is known - the item says what the linter cannot see and how clean the corpora are, not that somebody was bitten'
  - 'filed 2026-12-11 as abap2UI5/linter#248; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#248 closed in favour of #255, which carries #246-#254 together; #255 merged 2026-12-11, after v0.13.3'
---
# The backend asks which entry was picked, and every entry answers ""

## What goes wrong

```abap
)->ele( `Select`
    )->a( n = `selectedKey`  v = client->_bind( mv_country )
    )->a( n = `items`        v = client->_bind( mt_countries )
    )->tag( n = `Item` ns = `core`
        )->a( n = `text`  v = `{NAME}` )          " no key
```

The dropdown shows the names. `mv_country` is bound to `selectedKey`, and
the key of every item is the default: nothing. The handler reads
`mv_country` initial after every selection.

## The rule

A warning: a control with a bound `selectedKey` (`sap.m.Select`,
`ActionSelect`, `ComboBox`, `SegmentedButton`, `IconTabBar`; `selectedKeys`
of `MultiComboBox`) whose items in this document are all written without
`key` - the item template of a bound aggregation, or every literal item.

Some items with a key and some without is the same defect for those
without; it can be a second message of the rule or left out of a first cut.

## What it must not report

- **an item whose `key` is written with a value the reconstructor could
  not resolve** (`a( n = \`key\` t = position )` in a loop, a constant of
  another class). It is in `unresolvedAttrs`, not in the document, and it
  is a key. All nine `Select` hits of the first detector were this - the
  rule has to read `unresolvedAttrs`, as the namespace and aggregation
  rules already do;
- an item type that has no key: `sap.m.IconTabSeparator` among the filters
  of an `IconTabBar`;
- a control whose items this document does not hold;
- a `selectedKey` that is a literal - nothing reads it back;
- `selectedItem` / `selectedIndex` bound instead: another contract.
