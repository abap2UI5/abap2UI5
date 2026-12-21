# Follow one edit from UI5 to ABAP

Open the [Hello World class](../../src/01/04/z2ui5_cl_ui5_app_hi_world.clas.abap)
beside the [roundtrip tests](../../node/tests/e2e/roundtrip.spec.js).
Search both for `BUTTON_POST`. Predict what happens when you type
`Roundtrip` and press **Post**. Which request needs the view XML?

| Step | What to follow | What to expect |
|---|---|---|
| Start | The first POST carries `?app_start=z2ui5_cl_ui5_app_hi_world`. In `main`, `check_on_navigated( )` selects `view_display( )`. | The response includes a draft ID and XML for the input and button. This app has no data to seed. |
| Edit | The input's `value` uses `client->_bind( name )`. The button's `press` uses ``client->_event( `BUTTON_POST` )``. | The browser knows which field changed and which event to send. |
| Post | Find `MODEL: { NAME: "Roundtrip" }` in the test. The request also carries the previous ID and `S_FRONT.EVENT`. | The framework restores the app and applies the edit **before** calling `main`. |
| Respond | `check_on_event` matches the button. The app calls `message_box_display` using the current `name`. | The dialog says **Your name is Roundtrip**. Only the initial response needed view XML. The event leaves the existing view in place. |

## Locate a regression

- **Wrong text even with a prefilled attribute** — start with
  [test_post_names_input](../../src/01/04/z2ui5_cl_ui5_app_hi_world.clas.testclasses.abap).
  It sets `name` to `Ada` directly and checks the outgoing action. This isolates
  the event handler from browser input and draft restoration.
- **Correct with Ada, stale after POST** — compare the ID, event and model delta
  in the HTTP test above. Follow `main_process` in the
  [handler](../../src/01/02/z2ui5_cl_ui5_handler.clas.abap) to the app call.
- **HTTP test passes, browser fails** — the browser test enters `Browser` and
  checks the visible dialog. Inspect the outgoing delta and returned actions
  before changing either side. Read [frontend rules](../../bundle/AGENTS.md)
  before editing the shell.

## Try a change in a consumer app

Use `node tools/agent.mjs guide 2` from the framework root for a complete
template. Add a second event to clear the input. Predict whether the value
will survive a return from another app. Check your reasoning against
sections 4, 5 and 7 of the [app guide](building-apps.md). Seed defaults
only on initialization. Rebuilding the view on navigation should preserve
the user's cleared value.
