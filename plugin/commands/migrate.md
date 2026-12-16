---
description: Bring an abap2UI5 app class written against the removed API (z2ui5_cl_xml_view, _bind_edit, view_model_update, a check_initialized flag, client->get( )-event) to the current one - behaviour kept, and run before and after where the local backend can.
argument-hint: <app class or path to its .clas.abap>
allowed-tools: Read, Grep, Glob, Edit, mcp__plugin_abap2ui5_abap2ui5__api_reference, mcp__plugin_abap2ui5_abap2ui5__app_guide, mcp__plugin_abap2ui5_abap2ui5__examples, mcp__plugin_abap2ui5_abap2ui5__read_example, mcp__plugin_abap2ui5_abap2ui5__lint_abap, mcp__plugin_abap2ui5_abap2ui5__validate_view, mcp__plugin_abap2ui5_abap2ui5__fix_view, mcp__plugin_abap2ui5_abap2ui5__verify_app, mcp__plugin_abap2ui5_abap2ui5__app_start, mcp__plugin_abap2ui5_abap2ui5__app_act, mcp__plugin_abap2ui5_abap2ui5__interact_app, mcp__plugin_abap2ui5_abap2ui5__flow_record, mcp__plugin_abap2ui5_abap2ui5__flow_run, mcp__plugin_abap2ui5_abap2ui5__migrate_report
---

Bring this abap2UI5 app to the current API: **$ARGUMENTS**

Nothing given: ask for the class (a name or a path) and stop.

Find the class (`**/<name lower-cased>.clas.abap`) and read it whole, with
its test include and local-class includes if it has them.

**Not an abap2UI5 app at all** - a classic `REPORT` with `PARAMETERS`,
`SELECT-OPTIONS`, `WRITE` or an ALV: that is a different migration. Hand it
to MCP `migrate_report` (it converts the report's user interface into an app
of the abap-cloud-gui addon and lists what it did not carry over), show its
report, and stop here.

## 1. What the app does now - written down before anything changes

The old class does not build on the current backend (`_bind_edit` and
`view_model_update` no longer exist), so its behaviour cannot be recorded by
running it. Take it from the source instead and write it down as a list -
this list is the contract the migration is checked against:

- every field on the screen: the control, the attribute behind it, and
  whether the user can CHANGE it. Under the old API `_bind_edit( x )` was
  two-way and `_bind( x )` was ONE-way - a field bound with `_bind` was
  shown, and what the user typed into it never reached the ABAP. A plain
  value (`value = product`) was not bound at all;
- every event: its name, what fires it (the button, the row, the popup),
  and what the handler does (the toast and its text, the attribute it
  changes, the popup it opens or closes, the app it calls);
- what the first start shows (the initial values) and what a return from a
  called app shows;
- every popup and popover, what opens and what closes it.

## 2. The removed API, line by line

Find every use (Grep, and `lint_abap { file }` - the linter reports most of
them) and replace it. Look each current name up with `api_reference`
instead of remembering it; the usual mapping:

| Old | Current |
|---|---|
| `z2ui5_cl_xml_view=>factory( )->shell( )->page( ... )`, `factory_popup( )` | `z2ui5_cl_ui5_view_builder=>factory( )` with `ele` / `tag` / `a` / `end` / `stringify` - the view written out as the UI5 XML it produced (`app_guide` chapter on views; the `view-chain-layout` skill for the layout of the chain) |
| `client->_bind_edit( x )` | `client->_bind( x )` - always two-way |
| `client->_bind( x )` on a field the user must not change | `client->_bind( x )` AND the control made read-only (`editable`/`enabled` = `false`, or a `Text`) - binding is two-way now, so read-only has to be said in the view |
| `client->view_model_update( )`, `popup_model_update( )` | delete - changed bound data is sent automatically |
| a `check_initialized` flag | `IF client->check_on_init( ). ... ELSEIF client->check_on_navigated( ). ... ELSEIF client->check_on_event( ... ).`, and the attribute removed |
| `client->get( )-event`, `CASE client->get( )-event` | `client->get_event( )`, or one `check_on_event( )` branch per event |
| `client->get( )-t_event_arg[ 1 ]` | `client->get_event_arg( 1 )` |
| `client->_event_client( ... )` | `client->follow_up_action( ... )` with the `cs_event` constant |

Keep everything else: the attribute names, the event names, the texts, the
order of the controls. A view rebuilt from scratch "to look the same" is a
second app, not a migration. Where the old chain used a helper of
`z2ui5_cl_xml_view` with no direct UI5 name (`->shell( )`, `->content(
'form' )`), write the UI5 XML it generated - `examples` and `read_example`
show the current spelling of the same screen.

## 3. Check it, then run it against the list

- `lint_abap { file }` and `validate_view { file }` (`fix_view` applies the
  mechanical fixes) until both are clean - nothing of the removed API left.
- `verify_app { file }`: it builds and boots on the current backend.
- Then the behaviour: `app_start`, and for every event of the list from 1
  an `app_act` (fill the fields, fire the event, read the next screen)
  - or `interact_app` for what only a browser shows. Every line of the list
  is checked: the editable fields take a value and it arrives in the
  handler, the read-only ones cannot be changed, every toast and popup is
  there with its text.
- Where the MCP server lists `flow_record`, record that walk as
  `flows/<class>.flow.json`: the migration's proof, and `flow_run` repeats
  it after the next change.

A line of the list that does not hold is a migration bug - fix it and run
again. Could not run (no server, a table only the system has): say "not
run" and why.

## Report

What was replaced (old → new, with the lines), the behaviour list from 1
with the result of the run for each entry, the flow file if one was
recorded, and what the person has to check on the system - the release
(the `ui5-check` skill for UI5 names the old app may use that 1.71 does not
have) and whatever the local backend could not run.
