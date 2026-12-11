---
target: abap2ui5-linter
title: 'An id UI5 refuses is found by the render gate only, without a position'
summary: 'UI5 creates no control whose id holds a character outside [-A-Za-z0-9_.:] - a blank is enough - and the view does not load. The render gate reports it as render-error ("__xmlview0--my text" is not a valid ID.) with no line; a run without the render runtime, which is the default install and the editor, reports nothing, although the snapshot carries the pattern of sap.ui.core.ID'
priority: low
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/255
first_seen: 2026-12-11
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), a throwaway app class, 2026-12-10/11, every default rule on: a sap.m.Text with id = `my text` - no finding without the render gate; with it, one error without a position: `CREATE: "__xmlview0--my text" is not a valid ID.  render-error`. A second Text with id = `1st` is accepted by both, rightly: inside a view the id is prefixed with the id of the view, so a leading digit is no defect there'
  - 'read in OpenUI5 1.154: sap/ui/base/ManagedObject.js throws `"${sId}" is not a valid ID.` when the id fails sap.ui.core.ID, whose check in DataType.js is /^([A-Za-z_][-A-Za-z0-9_.:]*)$/; data/properties.json of the linter holds the same pattern under typePatterns'
  - 'measured 2026-12-11 with a throwaway detector over the documents the abap2UI5-linter 0.13.3 reconstructs from abap2UI5 (src and node/srv, 3050b74), samples (3468ab2), samples-controls (67e970b) and samples-stack (4dc3733) - 984 classes, 910 of them building a view, 1,054 documents: no literal id with a character outside that set'
  - 'no case from an app in the field is known - the item says what the linter cannot see and how clean the corpora are, not that somebody was bitten'
  - 'filed 2026-12-11 as abap2UI5/linter#253; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#253 closed in favour of #255, which carries #246-#254 together; #255 merged 2026-12-11, after v0.13.3'
---
# `id = \`my text\`` takes the view down, and only the browser knows

## What goes wrong

```abap
)->tag( `Text`
    )->a( n = `id`    v = `my text`
    )->a( n = `text`  v = `…` )
```

`XMLView.create` throws while it builds the control: *"__xmlview0--my text"
is not a valid ID.* The app shows nothing.

## Current behaviour

`id` is a framework attribute for the property walk
(`isFrameworkAttr( )`), so no value rule sees it, and the pattern of
`sap.ui.core.ID` in the snapshot's `typePatterns` is applied to declared
properties only. The render gate does find it - as a `render-error` that
carries UI5's message and no position, in a run that has the render
runtime installed (about 123 MB of UI5 beside the 750 kB of the linter). A
run of the property gate alone says nothing.

## The rule

An error with the position of the attribute: a literal `id` (the view's
own, a control's, a fragment's) with a character outside
`[-A-Za-z0-9_.:]`, or empty.

## What it must not report

- a leading digit, `-`, `.` or `:` - inside a view the id is prefixed
  (`__xmlview0--1st` is valid), and the render gate agrees;
- an id that is a binding or was not resolved;
- an id in a document that is not created through a view (if the linter
  ever reads one): there the first character counts too;
- the id of an association target (`labelFor`, `ariaLabelledBy`) - that is
  `association-unknown-id`'s business, and an invalid one cannot match a
  valid one anyway.
