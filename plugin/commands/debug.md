---
description: Find the cause of an abap2UI5 app error in the app class - from a short dump, an error text or a browser console log - and reproduce it without an SAP system where possible.
argument-hint: <the dump, error text or console log - pasted, or a path to a file> [app class]
allowed-tools: Read, Grep, Glob, Edit, mcp__plugin_abap2ui5_abap2ui5__api_reference, mcp__plugin_abap2ui5_abap2ui5__app_guide, mcp__plugin_abap2ui5_abap2ui5__pitfalls, mcp__plugin_abap2ui5_abap2ui5__validate_view, mcp__plugin_abap2ui5_abap2ui5__lint_abap, mcp__plugin_abap2ui5_abap2ui5__read_app, mcp__plugin_abap2ui5_abap2ui5__verify_app, mcp__plugin_abap2ui5_abap2ui5__app_start, mcp__plugin_abap2ui5_abap2ui5__app_act, mcp__plugin_abap2ui5_abap2ui5__interact_app, mcp__plugin_abap2ui5_abap2ui5__run_unit_tests, mcp__plugin_abap2ui5_abap2ui5__flow_record, mcp__plugin_abap2ui5_abap2ui5__flow_run
---

Find the cause of this abap2UI5 error: **$ARGUMENTS**

Nothing given: ask for the dump, the error text or the console log, and for
the app class if the text does not name it - and stop.

## 1. Read the evidence

Say which of these it is, and take out what each one names:

- **An ABAP short dump** (ST22, or its text): the runtime error
  (`OBJECTS_NOT_COMPATIBLE`, `CX_SY_REF_IS_INITIAL`, ...), the exception
  class, and the program, include and line where it happened. A program
  `ZCL_MY_APP====================CP` is the class `ZCL_MY_APP`; the include
  `...CM00n` is one of its methods - the source position in the dump names
  the line in it.
- **abap2UI5's error page or popup** (`Request failed`, `The app ... does
  not exist`, an exception chain with `Z2UI5_CX_UI5_UTIL_ERROR`): the
  request it failed in (`app_start`, or the event), the class, the text of
  every exception in the chain - the innermost is usually the cause.
- **A browser console log**: UI5's own errors (a control or property it
  does not know, a module that failed to load, a binding path that resolves
  to nothing, `frameOptions`/CSP refusals) and failed requests to the
  backend (HTTP 500 - its response body is the error page above).
- **Something else** (a message the app showed, a wrong value): what was
  expected, what happened instead, at which step.

## 2. Find it in the class

Find the class (`**/<name lower-cased>.clas.abap`; MCP `read_app` for one
that is deployed in the local sandbox) and read it whole. Go from the
evidence to the code: the method and line a dump names; the event branch
the failing request ran (`check_on_event( )` and the event name); the view
part a console error names (the control, the property, the binding path).
Check what you suspect against the reference instead of memory:

- `api_reference` for a client method and its parameters - a method that
  was renamed or removed is a common cause in older code;
- `pitfalls` (areas `abap` and `view`) - defects that pass every check and
  break on a real system: a data reference assigned with a MOVE, a name
  that does not exist on UI5 1.71, a draft that cannot be serialized;
- `validate_view { file }` and `lint_abap { file }` for what a rule can
  decide on the class as it is.

## 3. Reproduce it

Before changing anything, make it happen here - a fix for an error nobody
saw is a guess:

- `verify_app { file }`: does the class lint, build and boot at all? A
  failing stage is often the error already.
- `app_start { app }`, then `app_act { session, values, event, row }`
  through the steps that lead to the error - the local backend answers a
  failing roundtrip with the same exception chain a system shows. For what
  only a browser shows (a console error, a layout), `interact_app` with the
  same steps.
- Not reproducible here: name why - a database table, an RFC, an
  authorization or customizing only the system has, a release difference
  (`pitfalls`) - and continue on the evidence alone, saying so.

## 4. Fix, then run it again

Change the least that removes the cause, not the symptom (catching the
exception is not a fix unless the error is expected).

**Not done until it ran.** After the edit, start the app again - `verify_app
{ file }` for the class as it now is, then a NEW `app_start` (a session from
before the edit still runs the old class) - and repeat the step that failed:
the same fields, the same event, through `app_act` or `interact_app`. Read
the answer: the error is gone, the screen does what the person expected, and
the steps around it still do what they did. A lint or `validate_view` that
turned green is a check of the source, not of the behaviour - it is not the
proof.

If the run still fails, the symptom had a second cause: go back to 2 with
what this run showed. A symptom that comes from two faults (a property
misspelled AND an event name that differs between the button and the
handler) is fixed only when the run is.

Where the MCP server lists `flow_record`, keep the steps as a flow
(`flows/<what failed>.flow.json`) so the error stays fixed; `flow_run`
repeats it after the next change.

Could not run it (no server, a dependency only the system has): say "not
run" and why - do not call it fixed.

## Report

The cause in one sentence (every cause, when there were several), the
evidence that points there (the dump line, the chain, the console entry),
the fix (file and lines), and the run after the fix: which steps were
repeated and what they showed - or "not run", why, and what the person has
to check on the system.
