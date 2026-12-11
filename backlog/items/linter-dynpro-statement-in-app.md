---
target: abap2ui5-linter
title: 'A dialog statement of classic ABAP in an app class: MESSAGE without INTO, WRITE, CALL SCREEN, a POPUP_ function module'
summary: 'An abap2UI5 app runs inside an HTTP request. There a MESSAGE of type I, S or W is ignored - the user sees nothing - and one of type E, A or X ends the request with a rollback; WRITE has no list to write to, CALL SCREEN and the POPUP_* and REUSE_ALV_* function modules have no GUI. It is what a report moved into an app class carries along. No rule of the linter reads these statements; abaplint judges them as ABAP, which they validly are'
priority: low
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/255
first_seen: 2026-12-11
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), a throwaway app class, 2026-12-10/11, every default rule on: an app class whose event handler holds MESSAGE `Saved` TYPE S, MESSAGE e001(zmsg) WITH …, WRITE: / …, CALL FUNCTION POPUP_TO_CONFIRM, CALL SCREEN 100 and a cl_gui_frontend_services=> call - no finding on any of them'
  - 'ABAP keyword documentation, "Behavior of Messages" for ICF processing, read 2026-12-11 in a mirror of the 7.40 edition: messages behave as in RFC processing, types I, S and W are ignored, types A, E and X end the processing with a database rollback, and dialog and list processing need the GUI link of the service. Not tried on a system for this item'
  - 'measured 2026-12-11 with a throwaway detector over the documents the abap2UI5-linter 0.13.3 reconstructs from abap2UI5 (src and node/srv, 3050b74), samples (3468ab2), samples-controls (67e970b) and samples-stack (4dc3733) - 984 classes, 910 of them building a view, 1,054 documents: no such statement in an app class. The one MESSAGE statement of the corpora is a MESSAGE … INTO (a class of samples-stack), which is the form that is right; the eight other hits of the detector were assignments to a variable or a component named message'
  - 'no case from an app in the field is known - the item says what the linter cannot see and how clean the corpora are, not that somebody was bitten. The corpora are apps written for abap2UI5, so they could not hold one; the place to measure this rule is a report on its way into an app class'
  - 'filed 2026-12-11 as abap2UI5/linter#252 - measured for precision only, no ported reports at hand; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#252 closed in favour of #255, which carries #246-#254 together; #255 merged 2026-12-11, after v0.13.3'
---
# What a report brings along into an app class

## What goes wrong

```abap
METHOD on_event.
  CASE client->get_event( ).
    WHEN `SAVE`.
      save( ).
      MESSAGE `Order saved` TYPE 'S'.            " ignored: the user sees nothing
    WHEN `DELETE`.
      CALL FUNCTION 'POPUP_TO_CONFIRM' …         " no GUI behind an HTTP request
      IF lv_answer <> '1'.
        MESSAGE e010(zorders).                   " ends the request, rollback
      ENDIF.
  ENDCASE.
ENDMETHOD.
```

All of it is valid ABAP and activates. In the HTTP request an abap2UI5 app
runs in, a status message goes nowhere, an error message turns into a
failed roundtrip instead of a text on the screen, and the dialog statements
have no dialog.

## The rule

A warning in a class that implements `z2ui5_if_app` (and in the methods it
calls in its own class), with the abap2UI5 call that does the job:

| Statement | Instead |
|---|---|
| `MESSAGE … TYPE 'S' / 'I' / 'W'` (no `INTO`) | `client->message_toast_display( )` / `message_box_display( )` |
| `MESSAGE … TYPE 'E' / 'A' / 'X'`, `MESSAGE e…( )` | `message_box_display( type = \`error\` )`, or raise an exception |
| `WRITE`, `ULINE`, `SKIP` | a view |
| `CALL SCREEN`, `CALL SELECTION-SCREEN`, `SET PF-STATUS`, `SET TITLEBAR`, `LEAVE TO SCREEN` | a view, `nav_app_call( )` |
| `CALL FUNCTION 'POPUP_…'`, `'REUSE_ALV_…'`, `'F4IF_…'` | a popup of the app, a table in the view |
| `cl_gui_…=>` | `client->follow_up_action( )` |

`lib/abap-model.mjs` has the statements; this is a `'class'`-scope rule
over them, no view needed - so it also runs for an app on the frozen
builder.

## What it must not report

- `MESSAGE … INTO` - it builds a text and shows nothing; the one MESSAGE
  statement of the corpora is this form;
- `MESSAGE … RAISING` inside a function module or a method with classic
  exceptions is no app code, and a class that is no app is not read;
- a variable, component or method named `message` (`message = …`,
  `ls_msg-message`) - eight of eight hits of the first detector;
- `RAISE EXCEPTION … MESSAGE …` and `cx->get_text( )`: an exception with a
  message is the right tool;
- a `SUBMIT … AND RETURN` or `CALL TRANSACTION` in a background step is not
  decidable from here and stays out of a first cut.

## Before it is written

Measure it where it can fire: the classes `migrate_report` of the MCP
server writes, and a handful of reports ported by hand. The sample corpora
answer only the second half of the question - that the rule stays silent on
apps written for abap2UI5.
