---
target: abap2ui5
title: 'Protocol 3: implemented and followed everywhere; the app state is KEEP routing since 2026-12-14 - left is removing the former app-state format after one release'
summary: The wire is protocol 3 everywhere; the decision on the app-state link was made 2026-12-14 - the app state is KEEP routing (app_state_set_active sets cs_nav_mode-keep, app_state_get_href hands out the route, NAV.setAppStateActive is no longer sent); left is removing what is kept for the former format (Router appStateOf, ROUTE.APP_STATE, the setAppStateActive branch of sync) one release later, with the protocol
priority: low
state: open
first_seen: 2026-11-22
checked_upstream: 2026-11-22
upstream: abap2UI5/abap2UI5
evidence:
  - 'baseline on DEV 1af8c19 (2026-11-22): 1031 ABAP unit test methods and 1867 JS specs green, abap2UI5/protocol f592b16 backend suite 88 of 88 and frontend suite 83 passed / 4 skipped; `check:api` and `check:shared` red before any change of this item (the snapshot and the app-template mirror of #3040)'
  - 'after the protocol-3 changes: 1026 ABAP unit test methods, 1874 JS specs, and in Chromium against the transpiled backend 92 e2e specs on OpenUI5 1.144.0 and 49 on 1.71.80'
  - 'OpenUI5 1.71.80 in Chromium: a handler wired as `.eB([''LIVE'',{queueLast:true,noBusy:true}], ''arg'', ${$source>/text})` is called with `[["LIVE",{"queueLast":true,"noBusy":true}],"arg","x"]`; on 1.153.0 a view with XML templating reads the object too'
  - 'browser experiment through the protocol suite''s mock backend, before the fix: a `core:HTML` whose `afterRendering` is wired to `.eB` reached the backend on the FIRST response (POSTs: start, R1) and was dropped on a LATER one (POSTs: start, NEXT); after it: start, NEXT, R2, and an app that answers the event with the same view again stops at 26 POSTs'
  - 'usage counted in abap2UI5/samples-controls (9f3378a, 690 classes) and abap2UI5/samples-stack (4e268b9, 84 classes); abap2UI5/samples could not be read'
  - 'abap2UI5/protocol branch DEV against this branch (2026-11-22, runtime packed from 1445078): backend suite 91 of 91, frontend suite with the ui5 adapter 88 passed / 4 skipped, its Adaptive Cards renderer 70 passed / 22 skipped, its terminal renderer 80 passed / 12 skipped'
  - 'read 2026-12-14: test.yaml pins abap2UI5/protocol at e5ecb27 of its main (protocol 3, revision 0.11); the protocol repository has no branch DEV any more and records traffic/cap2ui5 and traffic/node-runtime; npm @abap2ui5/node-runtime 1.152.0 (2026-12-01) is tag 1.152.0, whose z2ui5_if_ui5_types has c_protocol 3 (measured); cap2UI5 6b2fede plugin/package.json pins @abap2ui5/node-runtime 1.152.0; abap2UI5/mcp-server lib/appclient.mjs and abap2UI5-addons/embed-webcomponent (formerly abap2UI5/frontend-webcomponent) src/vendor/agent/appclient.mjs read PROTOCOL 3 (VIEWS / NAV / ACTIONS) and 2'
  - 'the first recording of the protocol''s traffic against DEV showed "O_NAV":null,"O_VIEWS":null in every S_FRONT - fixed in 1445078'
  - 'measured 2026-12-14 on branch claude/app-state-keep: unit (with the new test_app_state_is_keep and the reworked client tests), check:js 2173, the e2e suite in Chromium 94/94, npm run verify green; abap2UI5/protocol branch claude/app-state-keep (e212c1b): route.app-state accepts setNavRouting KEEP or setAppStateActive - backend suite 90/90 against @abap2ui5/node-runtime 1.152.0 and against a runtime packed from the change, and the former check fails the change; test.yaml pins that commit'
---

# Protocol 3: what is implemented, what followed in abap2UI5/protocol, who is still on protocol 2, and what is open

The roundtrip is a written contract - [abap2UI5/protocol](https://github.com/abap2UI5/protocol)
holds the specification, the JSON Schemas and two conformance suites, and
`test.yaml` runs both against every pull request here. The maintainer decided
on 2026-11-22 to break it: the changes below are in this repository, and
abap2UI5/protocol followed - first on a branch `DEV`, since merged into its
main, which `test.yaml` pins in `conformance_backend` and
`conformance_frontend`. **Since 2026-12 every implementation speaks protocol
3** ([below](#who-still-speaks-protocol-2)); what is left of this item is the
decision under [Open](#open---decide-first).

## Implemented here (protocol 3)

`z2ui5_if_ui5_types=>c_protocol` and `PROTOCOL` in
`bundle/webapp/core/Server.js` are 3.

1. **The flags of an event wire are one object.**
   `.eB(['LIVE_CHANGE',{queueLast:true,noBusy:true}], args)` where positions
   `[4]` and `[5]` of the event array carried them behind three slots that
   were always `false`. Writer: `z2ui5_cl_ui5_srv_event=>get_event`. Reader:
   `Lib.eventOptions` (a positional flag is logged and not read).
2. **The response says what the screen is, and what to do on it.**

   ```json
   { "S_FRONT": { "ID": "...", "APP": "...", "PROTOCOL": 3,
       "VIEWS": { "MAIN":  { "XML": "<mvc:View/>", "OPT": { "transition": "slide" } },
                  "POPUP": { "DESTROY": true } },
       "NAV": { "setNavRouting": "KEEP" },
       "ACTIONS": [["SET_FOCUS","id1"]] },
     "MODEL": { } }
   ```

   `S_ACTION.T_SYSTEM` and `S_ACTION.T_CUSTOM` are gone. A section that says
   nothing is absent. The frontend applies `VIEWS` in its own order (MAIN,
   NEST, NEST2, POPUP, POPOVER - `View1._applyViews`); the backend sorts
   nothing (`z2ui5_cl_ui5_frontend=>slots_serialize`, `nav_serialize`).
3. **One owner per teardown rule.** The backend queues the teardown of
   POPUP and POPOVER for every app hop and every app start
   (`z2ui5_cl_ui5_action=>prepare_app_stack`, `factory_first_start`). The
   frontend no longer takes them down when a response names another class.
   That a new MAIN view takes the standalone slots down is the frontend's
   rule alone (`actions/Slots.js` `displayMain`); the backend no longer drops
   a `popup_destroy( )` next to a `view_display( )`.
4. **The route of an app start travels parsed.** A request without a draft
   id carries `S_FRONT.ROUTE` - `{ "APP", "DRAFT" }` for
   `#/app/<CLASS>/<DRAFT>`, `{ "APP_STATE" }` for an app-state link - read by
   `Router.startRoute`. The backend's six route parsers are deleted; it keeps
   `hash_get_shell_part` for the links it composes. `HASH` still travels with
   every request (an app reads `client->get( )-s_config-hash`).
5. **One implementation of the empty-argument rule**
   (`z2ui5_cl_ui5_srv_event=>args_trim_trailing`). No wire change.
6. **Events fired while a view is being built are kept** (2026-11-22, no
   wire change). A control that fires from its rendering - `cc/Storage.js`
   with the value it found, an `afterRendering` an app wired - used to reach
   the backend on the first roundtrip only (it was not busy, and the event
   superseded the response that was building the screen) and was dropped on
   every later one. `View1.eB` keeps such an event (`aRenderEvents`), the
   first roundtrip is busy like every other (`App.controller` `startApp`),
   and the events go out one per landed roundtrip. An unbroken run of 25
   ends with a line in the log - an app that answers a rendering event with
   a view that fires it again. Measured in Chromium through the protocol
   suite's mock backend: first response POSTs `start, R1`, a later one
   `start, NEXT, R2` (before: `start, NEXT`), the looping app stops at 26.
7. **Window requests are kept per table** (`actions/Slots.js`
   `keepWindowRequest`, `dispatchQueuedWindows`), by the model that asked.
   One place for all tables lost every request but the last, and a request
   sent while its view was being built was dropped when it was due.
8. **`hash_set( )` and `hash_replace( )` need the app to own the hash**
   (2026-11-22, maintainer decision): a listener registered with
   `cs_event-hash_attach_changed`, routing off. Without one, and under
   `hash_routing`, `Router.sync` writes nothing and logs it. The suffix
   writes are gone - `writeLegacyUrl` (`history.pushState`, which hasher's
   cache did not see) and the route-plus-suffix of KEEP mode. All 10 apps in
   samples-controls that write a hash register the listener; `hash_routing`
   has no caller in either corpus.

## Followed in abap2UI5/protocol (first on DEV, now main)

| There | What changed |
|---|---|
| `spec/` (revision 0.6), `profiles/ui5.md` | protocol 3 as THE protocol: `VIEWS` / `NAV` / `ACTIONS`, `ROUTE`, the two teardown rules with their owners, the app-owned hash, the options object of a wire; what broke is one table in `spec/versioning.md`; open question 15 is answered |
| `schema/request.schema.json`, `response.schema.json` | the keys above, `PROTOCOL` 3 |
| backend suite | reads the sections, sends `ROUTE`; `slots.several` (was `slots.order`), new `slots.start-teardown`, `slots.hop-teardown`, `route.hash-not-read` (for `route.launchpad-shell-hash`), `ui5.event-wire-options` (the app ECHO has a wire with flags for it) |
| frontend suite | `slots.app-change` turned round; new `slots.order`, `router.start-route`, `router.start-app-state`, `router.no-route-on-events`, `router.hash-write-owner` |
| its renderers (Adaptive Cards, terminal) | read the sections, the terminal sends `ROUTE` |
| `traffic/node-runtime/` | recorded again on a runtime packed from this branch |

`npm test` there is green on a runtime packed from this branch and on the
released packages: an implementation that still speaks protocol 2 is
"behind" - measured by one check, pinned (`test/lib/expected.mjs` there).

## Who still speaks protocol 2

Nobody (read 2026-12-14):

| Where | State |
|---|---|
| `@abap2ui5/node-runtime` (npm) | 1.152.0, released 2026-12-01, protocol 3 |
| cap2UI5, `@cap2ui5/cds-plugin` | pins node-runtime 1.152.0; abap2UI5/protocol records its traffic again (`traffic/cap2ui5`) |
| the agent client of abap2UI5/mcp-server (`lib/appclient.mjs`) | reads protocol 3 and 2, by the number the response declares |
| the Web Components frontend (now abap2UI5-addons/embed-webcomponent) | vendors the same agent client |

## Decided 2026-12-14: the app state is KEEP routing

`app_state_set_active( )` sets `cs_nav_mode-keep`; the URL and the link
`app_state_get_href( )` hands out are the route `#/app/<CLASS>/<DRAFT>`; the
flag `mv_app_state_active` stays only to keep the drafts of such an app
unpruned (`docs/agents/decisions.md`). Kept for the former format, to go one
release later (`docs/removal-plan.md`): `Router.appStateOf` and
`ROUTE.APP_STATE` (links handed out up to 1.152.0), the `setAppStateActive`
branch of `Router.sync` (a backend up to 1.152.0), and in abap2UI5/protocol
the `setAppStateActive` half of `route.app-state`.

## Checked and dropped - do not re-propose

- **One model per app instead of one per slot.** A popup's own model is its
  editing scope: `cs_event-popup_close` closes a dialog without a roundtrip,
  and what was typed into it goes with its model. In a model shared with
  MAIN those edits stay pending and travel with the next roundtrip - values
  the user cancelled - and the page behind the dialog changes while the user
  types. 50 of the 81 classes with a popup in samples-controls close it
  that way (70 uses; 4 classes in samples-stack). The deep copy per push
  (`dataForSlot` in `actions/Slots.js`) is the price of that scope.
- **Park a Back/Forward instead of superseding the request in flight.** The
  response in flight would still run its URL sync, and `updateAppRoute`
  replaces the entry the browser has just gone back to with the route of the
  app on screen; the parked restore then reads a hash that is no longer the
  one the user navigated to. Dropping the response - what the request stamp
  does - is the simpler mechanism for a browser history. With it stays the
  "superseded but not replaced" handling in `View1._processAfterRendering`
  and `isStale( )` in `core/Server.js`. An event after `isBusy` went false
  while the follow-up actions of a response still await is the other way a
  response is superseded; the busy state ends before the actions so that
  `SET_FOCUS` finds its control under no overlay.
- **Navigation options: absent means "no change"** for `setAppStateActive`.
  The backend re-asserts the flag in three lines of `main_end_nav`; making
  the frontend remember it needs a tri-state on the wire (off has to be
  said), a reset on the app switch and the same send conditions the routing
  mode already has (`nav_mode_sent`). More code on both sides for 34 B per
  response of an app that uses the hash.
- **Send the live device fields with every request** to save one latch in
  `core/Session.js`. The block is 77 B, a typical event request 103 to 120 B.
- **Outbound model as a per-attribute patch.** A second model path next to
  the full one; only with a measured case.
- **Slot state as one map.** 17 of the 20 direct accesses to the five view
  and controller fields are already inside `core/ViewSlots.js`.
- **The app stack as a list in the draft.** `id_prev_app_stack` is a column of
  `z2ui5_t_01`, a field of the public `z2ui5_if_client=>ty_s_get-s_draft` and
  of the draft-store seam.
- **Typed arguments in the action list.** `t_arg` is a `string_table`, so
  `castArgAuto` in `core/actions/ControlCall.js` has to keep guessing. This
  belongs to the action object - see `frontend-action-named-api`.
- **The shell part of the hash from the frontend as well.** It is needed on
  every roundtrip (`app_state_get_href( )`, the start page's links) and
  `client->get( )-s_config` has no field for it; `hash_get_shell_part` stays.
- **`z2ui5_cl_ui5_srv_model`'s binding search** and the pre-`main( )`
  snapshot: decided in `docs/agents/decisions.md`.

## How to check a change here

```bash
npm run verify:full                 # this repository
# the protocol's suites against this checkout, as test.yaml runs them:
npm run pack:node-runtime -- --out <dir>
cd <checkout of abap2UI5/protocol, main> && npm ci
npm install --no-save <dir>/abap2ui5-node-runtime-*.tgz
OPEN_ABAP_CORE_DIR=<here>/node/deps/open-abap-core node scripts/run-conformance.mjs node-runtime
ABAP2UI5_HOME=<here> CHROMIUM_BIN=<chrome> node conformance/backend/bin/abap2ui5-conformance.mjs frontend --adapter ui5
```

The frontend suite's mock backend is also the quickest way to try a timing
question in a real browser: `runFrontendSuite({ adapter: "ui5", checks: [...] })`
with a check of your own, as the experiment above did.
