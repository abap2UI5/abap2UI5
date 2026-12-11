---
target: abap2ui5-linter
title: 'An event wired on a control whose property that switches the event on is left at its default'
summary: 'Several UI5 events only fire once a property of the same control says so: navButtonPress needs showNavButton, valueHelpRequest needs showValueHelp, suggest needs showSuggestion, itemPress and the press of a list item need an item type other than Inactive, selectionChange needs a mode other than None, delete needs mode Delete. Each default is the off position, so a handler wired without the property is dead code - no error, nothing logged. event-on-disabled-control covers a literal enabled="false" only'
priority: low
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/255
first_seen: 2026-12-11
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), a throwaway app class, 2026-12-10/11, every default rule on: a Page with navButtonPress and no showNavButton, an Input with valueHelpRequest and suggest and neither showValueHelp nor showSuggestion, a Table with itemPress, selectionChange and delete, no mode and a ColumnListItem without type - no finding on any of the six'
  - 'read in OpenUI5 1.154 (the @openui5 packages the linter pins): sap.m.Page showNavButton defaultValue false; sap.m.ListBase mode defaultValue None, and itemPress "Fires when an item is pressed unless the items type property is Inactive"; ListItemBase fires tap and press under hasActiveType( ) (Active, Navigation, DetailAndActive); sap.m.Input shows the value help icon under getShowValueHelp( ) and triggers suggest under getShowSuggestion( )'
  - 'measured 2026-12-11 with a throwaway detector over the documents the abap2UI5-linter 0.13.3 reconstructs from abap2UI5 (src and node/srv, 3050b74), samples (3468ab2), samples-controls (67e970b) and samples-stack (4dc3733) - 984 classes, 910 of them building a view, 1,054 documents: 0 sites and 340 correct wirings - navButtonPress with showNavButton 223, the press of a list item with a type 47, selectionChange with a mode 32, valueHelpRequest with showValueHelp 15, itemPress over items with an active type 11, delete with a mode 6, suggest and suggestionItemSelected with showSuggestion 5'
  - 'the same run, two shapes that look like a site and are correct: 21 sap.m.NotificationListItem with press and no type, in three classes of samples-controls - its init( ) sets the type to Active ("so the press and tap events are fired") - and a sap.m.MultiInput with valueHelpRequest, whose init( ) sets showValueHelp to true'
  - 'no case from an app in the field is known - the item says what the linter cannot see and how clean the corpora are, not that somebody was bitten'
  - 'filed 2026-12-11 as abap2UI5/linter#246; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#246 closed in favour of #255, which carries #246-#254 together; #255 merged 2026-12-11, after v0.13.3'
---
# A handler that can never run, because the switch beside it is off

## What goes wrong

```abap
)->ele( `Page`
    )->a( n = `title`           v = `Orders`
    )->a( n = `navButtonPress`  v = client->_event( `BACK` )   " no showNavButton: no button, no event
    )->ele( `Table`
        )->a( n = `items`      v = client->_bind( mt_orders )
        )->a( n = `itemPress`  v = client->_event( `OPEN` )    " the items are Inactive: never fires
        …
            )->ele( `ColumnListItem`                           " no type
```

The view loads, renders and logs nothing. The back button is not there, a
click on a row does nothing, and `check_on_event( \`OPEN\` )` reads like a
live branch.

## The rule

A hint (as `event-on-disabled-control` is): an event attribute on a control
whose enabling property is absent or a literal that switches it off.

| Event | Fires only when |
|---|---|
| `sap.m.Page` `navButtonPress` | `showNavButton` is true |
| `sap.m.Input` `valueHelpRequest` | `showValueHelp` is true |
| `sap.m.Input` `suggest`, `suggestionItemSelected` | `showSuggestion` is true |
| `sap.m.ListBase` `itemPress` | an item of it has `type` Active, Navigation or DetailAndActive |
| `sap.m.ListItemBase` `press` | its `type` is one of those |
| `sap.m.ListBase` `selectionChange` | `mode` is not None |
| `sap.m.ListBase` `delete` | `mode` is Delete |

The table is a hand-kept one, like the closed sets the linter already
carries: the metadata knows the default of the property, it does not know
which event hangs on it.

## What it must not report

- the enabling property bound or written with a value the reconstructor
  does not resolve - it can become true at runtime (`unresolvedAttrs`
  counts as present);
- **a control that sets the property itself.** `sap.m.NotificationListItem`
  sets its type to Active in `init( )`, `sap.m.MultiInput` sets
  `showValueHelp` to true. The default in the metadata is the parent's and
  is wrong for them; the table needs these two as exceptions, and a new
  entry needs the control's `init( )` read first. 21 of the 21 hits of the
  first detector were this;
- `itemPress` on a list whose items this document does not hold (built in
  another method, a fragment) - unknown, not Inactive;
- `selectionChange` of a control that is no `sap.m.ListBase` (`Select`,
  `ComboBox`, `sap.ui.table.Table` have events of that name or a like one
  with their own rules);
- a 1:1 port that demonstrates the off state on purpose - which is why it
  is a hint.

## State

The corpora are clean on all seven rows: 340 wirings, every one with its
switch. That is the precision argument - the rule would have said nothing
wrong there - and it is also the reason this is `low`: no app is known that
shipped the defect.
