---
target: abap2ui5-linter
title: 'An editable property bound to a READ-ONLY attribute: the edit never arrives on a system'
summary: 'A PUBLIC ... READ-ONLY attribute is write-protected for the framework, which reaches it from outside the class. Since abap2UI5 #3129 the model write-back skips such an attribute and traces the edit; before, the write was the runtime error MOVE_TO_LIT_NOTALLOWED_NODATA. The transpiled runtime knows no write protection, so the same app takes the edit in every test. The linter reads READ-ONLY into its model (readOnly, lib/abap-model.mjs) and no rule asks for it'
priority: medium
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/244
first_seen: 2026-12-11
evidence:
  - 'abap2UI5 2026-11-30, z2ui5_cl_ui5_srv_model=>check_attri_read_only (#3129) and its caller in z2ui5_cl_ui5_srv_model_in: "a READ-ONLY attribute is write-protected from here - a write is a runtime error no CATCH stops. Traced like a refused value: the app keeps its value and learns the edit did not arrive". The guard exists because the write happened'
  - 'backlog item runtime-rtti-attribute-read-only: open-abap leaves is_read_only empty and a dynamic ASSIGN of a READ-ONLY attribute yields a writable field symbol - so the unit test of that guard returns early in the transpiled build, and an app that binds an Input to a READ-ONLY attribute is green there'
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), a throwaway app class, 2026-12-10/11, every default rule on: `DATA mv_ro TYPE string READ-ONLY.` with `)->a( n = `value` v = client->_bind( mv_ro ) )` on a sap.m.Input - no finding'
  - 'measured 2026-12-11 with a throwaway detector over the documents the abap2UI5-linter 0.13.3 reconstructs from abap2UI5 (src and node/srv, 3050b74), samples (3468ab2), samples-controls (67e970b) and samples-stack (4dc3733) - 984 classes, 910 of them building a view, 1,054 documents: no editable property is bound to a READ-ONLY attribute; five display properties are (the text of a Title, an InfoLabel and a Button, in four classes of samples and samples-stack) - the shape the rule must leave alone'
  - 'filed 2026-12-11 as abap2UI5/linter#244; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#244 merged 2026-12-11, after v0.13.3'
---
# A control the user edits, bound to an attribute the framework may not write

## What goes wrong

```abap
PUBLIC SECTION.
  INTERFACES z2ui5_if_app.
  DATA mv_name TYPE string READ-ONLY.
…
)->tag( `Input`
    )->a( n = `value`  v = client->_bind( mv_name ) )
```

`READ-ONLY` lets every other class read the attribute and only its own class
write it. The framework is another class: it writes what the user entered
back through a dynamic `ASSIGN`, and for a `READ-ONLY` attribute that is a
write-protected data object.

- **On a system, abap2UI5 from #3129 on:** the edit is skipped and traced.
  The user types, the roundtrip runs, the attribute keeps its old value.
- **On a system before that:** `MOVE_TO_LIT_NOTALLOWED_NODATA`, a runtime
  error no `CATCH` stops.
- **Transpiled (`npm run unit`, the node backend, the Pages demos):** the
  edit arrives. open-abap knows no write protection and its RTTI leaves
  `is_read_only` empty.

So the app is green wherever it can be tried without a system, and loses
the input where it is used.

## The rule

`binding-to-read-only`, a warning: a `client->_bind( )` of an attribute the
class declares `READ-ONLY`, as the value of a property the control writes
back - `value`, `selected`, `selectedKey`, `selectedKeys`, `state`,
`dateValue`, `pressed`, `selectedIndex`: the properties a control changes
when the user acts on it. The message names both ways out: drop
`READ-ONLY`, or bind a property that only shows the value.

The model has the fact: `lib/abap-model.mjs` sets `readOnly` on every
attribute it reads. Nothing consumes it today.

## What it must not report

- a `READ-ONLY` attribute bound to a display property (`text`, `title`,
  `visible`, `enabled`, …) - correct, and five such bindings stand in the
  corpora;
- a component of a `READ-ONLY` structure bound to a display property, the
  same;
- an attribute behind a data reference (`mr_x->*`): what a read-only
  REFERENCE points to is not write-protected, the framework's own guard
  leaves it alone;
- an attribute whose declaration this source does not show (a superclass
  outside the run) - unknown is not read-only;
- a control with a literal `editable="false"` or `enabled="false"`.
