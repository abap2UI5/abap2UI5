---
target: abap2ui5-linter
title: 'handler-without-event: count the event of window_bind_tab( ) and timer_set( ) as a raise'
summary: 'client->window_bind_tab( val total event = `ROWS` ) raises ROWS whenever the table needs rows, but the rule only counts _event( ) and the onclose of the two message displays - so the ROWS handler of every windowed table is reported as dead'
priority: low
state: done
filed: https://github.com/abap2UI5/linter/pull/232
done: 2026-12-01
first_seen: 2026-11-30
evidence:
  - 'abap2UI5/samples z2ui5_cl_smp_app_546:68 and z2ui5_cl_smp_app_547:75 (2026-11-30, @abap2ui5/linter 0.13.0): ELSEIF client->check_on_event( `ROWS` ) gets the hint "the handler for ROWS waits for an event nothing in this class raises", while the same class binds its table with window_bind_tab( ... event = `ROWS` ) a few lines further down'
  - 'lib/rules/handler-without-event.mjs collects raises from client->_event( ), message_box_display( onclose = ) / message_toast_display( onclose = ) and "onClose":"..." in a CONTROL_GLOBAL option object - neither window_bind_tab( event = ) nor timer_set( event = ) is read'
---

# `handler-without-event`: `window_bind_tab( event = )` is a raise

`z2ui5_if_client~window_bind_tab( val total event )` (since 1.149.0) binds a
windowed table; the frontend raises the backend event named in `event` each
time the table needs another window of rows, and when a search or sort
changes the binding. `timer_set( event )` names the event its timer raises
in the same way.

The rule `handler-without-event` builds the set of raised names from
`client->_event( )`, from the `onclose` of `message_box_display( )` /
`message_toast_display( )` and from `"onClose":"..."` in a CONTROL_GLOBAL
option object. The `event` parameter of `window_bind_tab( )` and `timer_set( )`
is not among them, so

```abap
IF client->check_on_event( `ROWS` ).        " <- hint: nothing raises ROWS
  rows_load( ).
ENDIF.
...
table->a( n = `items`
          v = client->window_bind_tab( val   = mt_rows
                                       total = mv_total
                                       event = `ROWS` ) ).
```

gets the hint on the one handler a windowed table cannot do without.

## Proposal

Read a literal `event = ...` of `client->window_bind_tab( )` and
`client->timer_set( )` as a raise, the way the rule already reads `onclose`.

## Must not report / must still report

- Not the case above.
- A non-literal `event` makes the raised set unknowable, like a non-literal
  `_event( )` today: the class is skipped.
- A handler for `ROWS_` against `event = \`ROWS\`` is still reported.
