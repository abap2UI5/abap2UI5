---
target: abap2ui5-linter
title: 'A deprecated value of an enum is not reported, only a deprecated control or member'
summary: 'The metadata snapshot records for an enum which values exist and since when (enums, enumSince), not which are deprecated. sap.m.Input type="Date" - deprecated since 1.9.1 together with Datetime, DatetimeLocale, Month, Time and Week - passes control-deprecated, member-deprecated and deprecated-after-target, with a deprecation horizon set as well. At least 17 values in 6 enums of the pinned OpenUI5 carry @deprecated'
priority: low
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/255
first_seen: 2026-12-11
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), a throwaway app class, 2026-12-10/11, every default rule on: a sap.m.Input with type = `Date` - no finding about the value, with --deprecated-at 1.136 either'
  - 'read in OpenUI5 1.154, library.js of sap.m and sap.ui.layout, 2026-12-11: @deprecated on the values of sap.m.InputType (Date, Datetime, DatetimeLocale, Month, Time, Week - 1.9.1), sap.m.PlacementType (the four VerticalPrefered*/HorizontalPrefered* spellings - 1.36), sap.m.DateTimeInputType (Date 1.22.0, DateTime and Time 1.32.8), sap.m.OverflowToolbarPriority (Never, Always - 1.48), sap.m.FrameType (TwoThirds - 1.48.0) and sap.ui.layout.BlockBackgroundType (Mixed - 1.50). Counted by a regex over the enum blocks of library.js: a lower bound, an enum declared in a module of its own is not in it'
  - 'measured 2026-12-11 with a throwaway detector over the documents the abap2UI5-linter 0.13.3 reconstructs from abap2UI5 (src and node/srv, 3050b74), samples (3468ab2), samples-controls (67e970b) and samples-stack (4dc3733) - 984 classes, 910 of them building a view, 1,054 documents: none of those 17 values is written on a property of its enum type'
  - 'no case from an app in the field is known - the item says what the linter cannot see and how clean the corpora are, not that somebody was bitten'
  - 'filed 2026-12-11 as abap2UI5/linter#247; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#247 closed in favour of #255, which carries #246-#254 together; #255 merged 2026-12-11, after v0.13.3'
---
# An enum value on its way out

## What goes wrong

```abap
)->tag( `Input`
    )->a( n = `type`   v = `Date`                 " sap.m.InputType.Date, deprecated since 1.9.1
    )->a( n = `value`  v = client->_bind( mv_date ) )
```

A deprecated control is `control-deprecated`, a deprecated property is
`member-deprecated`, and with a horizon both become
`deprecated-after-target`. A deprecated VALUE of an enum-typed property is
none of them: the snapshot (`data/properties.json`) holds `enums` and
`enumSince`, the list of values and the release each arrived in, and no
deprecation.

`InputType.Date` is the one that matters in an abap2UI5 app: it is what a
developer coming from a dynpro date field reaches for, and the control UI5
means for it is `sap.m.DatePicker`.

## The change

1. `scripts/generate-metadata.mjs` reads `@deprecated` on an enum value the
   way it reads `@since`, into an `enumDeprecated` map beside `enumSince`
   (`{ "sap.m.InputType": { "Date": { "since": "1.9.1", "text": … } } }`).
2. The value check reports it under the existing ids, so that no config has
   to learn a new rule: a deprecation in effect at the target is
   `member-deprecated` with the value in the message, one after the target
   and up to the horizon is `deprecated-after-target`.

## What it must not report

- a value that is not deprecated, on a property that is: `member-deprecated`
  has said it;
- a value the reconstructor did not resolve, and each branch of a literal
  `COND` on its own (`branchValues`);
- a string property that happens to hold `Date`: the type of the property
  decides, not the text.
