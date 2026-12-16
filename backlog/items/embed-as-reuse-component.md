---
target: abap2ui5
title: 'Embed abap2UI5 in other UI5 apps as a reuse component (freestyle views, Fiori elements extensions)'
summary: Stage 2 is done - the frontend state is per component (core/Context.js) and several z2ui5.Component instances run side by side on one page - and the control that wraps it exists (z2ui5.embed.Container, abap2UI5-addons/embed-ui5-control, loading the frontend through ?z2ui5-bundle); of stage 1 the embedded flag leaves the page to the host - the URL, the title, the favicon, the global busy indicator and the leave-page prompt - and ownsPage hands it back to a host that is the component and nothing else (the control's ownsPage property too, abap2UI5-addons/embed-ui5-control#29); an embedded component's root is a sap.m.NavContainer instead of the full-screen sap.m.App (2026-10-13), and its messages stay in the page-wide messaging by decision (2026-10-13); the rest of the wire is decided (2026-12-16) - an app's HASH_BACK is refused and logged and the page location (ORIGIN/PATHNAME/SEARCH) is not sent unless the host hands the page over (ownsPage), as for HASH
priority: low
state: done
filed: https://github.com/abap2UI5/abap2UI5/pull/3229
done: 2026-12-16
first_seen: 2026-09-23
upstream: abap2UI5/abap2UI5
checked_upstream: 2026-12-16
evidence:
  - frontend audit 2026-09-23 after the z2ui5 global was removed - findings and file references below
  - the framework ids are component-prefixed since the same day (ViewSlots.ownId), the one part that needed no embedding mode
  - 'searched abap2UI5/abap2UI5 issues 2026-10-23 for embed / reuse component / Fiori elements extension: no open issue; the closest, #1985 "Using sap.ui.core.ComponentContainer inside Fiori app" (closed 2025), is the use case this item generalises'
  - 'read 2026-12-14: abap2UI5-addons/embed-ui5-control merged ownsPage (#29, release 0.3.0) and bundle/webapp reads componentData.ownsPage; the rest of the wire (HASH_BACK, PATHNAME/SEARCH) has no user asking for it - deferred until one does'
  - 'maintainer decision 2026-12-16: finish stage 1. HASH_BACK: core/Router.js navBack already refused it on a host''s page and logged (since #3170, 2026-12-07), pinned by router.spec.js "navBack leaves a host''s history alone"; the browser proof is embedded.spec.js "an app''s hash_back leaves the host''s history alone" (zcl_tst_nav_hub, a view-wired hash_back), which fails with the guard removed (the host''s hash goes back to #list)'
  - 'PATHNAME/SEARCH, 2026-12-16: core/Server.js sent ORIGIN/PATHNAME/SEARCH of the host''s page on the first and every app-start-shaped roundtrip of an embedded component; the backend reads app_start and get_start_param out of SEARCH and check_launchpad_active out of PATHNAME/SEARCH. Now sent only with state.ownsPage; pinned by serverLocation.spec.js "an embedded component does not report the host''s location" and embedded.spec.js "an embedded app does not send the host''s URL" / "handed the page, the app sends the location" - the first two fail without the change'
  - 'searched abap2UI5/abap2UI5 issues 2026-12-16 for embed / HASH_BACK / PATHNAME: no open issue'
---

# Embed abap2UI5 in other UI5 apps as a reuse component

**Done (2026-12-16, #3229). Stage 1 finished (maintainer decision):** the rest of the
wire is decided - an app's `HASH_BACK` is refused and logged on a host's
page, and the page location (`ORIGIN` / `PATHNAME` / `SEARCH`) travels only
when the host hands the page over (`ownsPage`), as `HASH` does. Section
"Done 2026-12-16" below. (It was deferred on 2026-12-14 for want of a host
asking for it.)

**Status: stage 2 done (2026-09-23, maintainer decision to build it after
all), the custom control exists, stage 1 in part: the embedded flag and the
URL (2026-09-28, for the Fiori elements example of abap2UI5/embed-control),
the rest of the page (2026-10-12), the root and the messaging decision
(2026-10-13), the rest of the wire (2026-12-16) - stage 1 is finished.** abap2UI5 is built for the
whole page: a stateful roundtrip per event, and the backend drives routing,
popups, title and favicon. Embedding it as one area of a host app (a
freestyle view, a Fiori elements V4 custom section or V2 reuse component)
needs stage 1 below, which is only worth its cost once someone actually
needs it; a custom control is a thin wrapper on top of it.

## Already in place

- `z2ui5.Component` is a self-contained UIComponent with its own manifest,
  and there is no frontend global. Configuration arrives as
  `componentData` (`Component.init`).
- The start app does not need the URL. `componentData.startupParameters.app_start`
  is read by the backend (`z2ui5_cl_ui5_handler`, the launchpad path).
- The backend endpoint comes from `sap.app/dataSources/http`, or - since
  2026-09-24 - from `componentData.endpoint`, which a host passes per
  instance (`Component.init`, `controller/App.controller.js`). Only the top
  level of the component data is read, never the launchpad's
  `startupParameters`, so a link cannot point the roundtrips elsewhere.
- `Component.exit` tears down listeners, timers, popups and OData clients.
- Actions are data (no eval, no custom JS), so a host with a strict CSP is
  fine.
- **Done 2026-09-23:** the MAIN view (`mainView`) and the popup/popover
  fragments (`popupId`/`popoverId`) are created under the owner component's
  id (`ViewSlots.ownId`), and the fatal-error overlay is
  `z2ui5ServerErrorContainer`. Nothing the framework creates carries a bare
  page-global id any more.
- **Done 2026-09-23 (stage 2):** the frontend state is per component.
  `core/Context.js` creates one context per `z2ui5.Component` - the state
  of `core/AppState.js` plus the module records of Server, Session, Router,
  Shortcuts, ScrollFocus, ErrorView and the developer tools - and every
  module takes it as its first argument or resolves it from the control
  (`Context.of`, through the owner component: views and fragments are built
  under `Context.runAsOwner`). Several instances run side by side; the
  instance guard that briefly refused a second one is gone. Proven in the
  browser by `node/tests/e2e/two-components.spec.js`.

## Stage 1 - one embedded instance per page (feasible, a few days)

A host would write
`<core:ComponentContainer name="z2ui5" async="true" settings="{componentData: {embedded: true, startupParameters: {app_start: ['ZCL_MY_APP']}}}"/>`.

**Done 2026-09-28 - the flag and the URL.** `componentData.embedded`
lands in `state.embedded` (`Component.init`, read on the top level only,
never from the launchpad's startup parameters), and the z2ui5/embed module
of `?z2ui5-bundle` passes it, so every page that loads the frontend that
way embeds it. An embedded component leaves the URL to its host:
`core/Router.js` neither listens to the hash nor writes it - above all not
the `replaceHash("")` that ended every roundtrip and took a Fiori elements
object page's route away - and `core/Server.js` sends no `HASH`, whose
`#/app/<CLASS>` route would win over the host's `app_start`. What drove it:
the Fiori elements example of abap2UI5/embed-control (an object page custom
section), which the cleanup sent back to its list after every click.
What was still open of the URL item then - an app's explicit HASH_BACK and
`PATHNAME`/`SEARCH` on the wire - is done 2026-12-16 (below);
`cc/History.js`, which was open here too, left with the obsolete invisible
controls on 2026-10-23.

**Done 2026-10-10 - the hash handed back.** A host whose page is the one
component and nothing else - the abap2UI5/frontend branches `standard_new`
and `cloud_new` (then the repository abap2UI5/frontend-new), a
`z2ui5.embed.Container` filling an empty page - routes by nothing, and its
app should route as on a page of its own. `componentData.ownsHash: true`
(top level only, a boolean only, passed by a host and never by the bundle)
lands in `state.ownsHash`, which `Component.init` derives as "not embedded,
or handed back"; `core/Router.js` and `core/Server.js` ask `ownsHash`
instead of `embedded`, so such a component listens to the hash, writes its
routes and sends `HASH` again - hash routing, `set_push_state`,
`hash_replace`, Back and Forward between routed apps, a route restored on
reload. Everything else an embedded component does to stay out of the
host's page (class globals, mobile setup, focus guard, restart in place)
stays. One such component per page: the hash is page-wide.

**Done 2026-10-12 - the rest of the page, and the switch that hands it
back.** Asked for by the maintainer. The document title and the favicon
(`SET_TITLE`, `SET_FAVICON` in `core/actions/Browser.js`), the global
busy indicator (`showBusy`/`hideBusy` in `core/Server.js` and
`controller/View1.controller.js`) and the browser's "leave page?" prompt
(`cc/Dirty.js`) ask `state.ownsPage`. An embedded component without it
leaves the title and the favicon to the host, shows a roundtrip's busy
state on its own root control (`Lib.setComponentBusy`) instead of
blocking the host's page, and raises no prompt for the host's page (the
FLP dirty flag is the shell's and stays). `componentData.ownsPage: true`
(top level only, a boolean only) hands all of it back together with the
hash; `ownsHash: true`, its older name, hands back the same, because its
host is by contract the same page - so `standard_new` and `cloud_new`
keep what they had. `state.ownsHash` is now always equal to
`state.ownsPage`. Pinned by `componentData.spec.js`,
`browserActions.spec.js`, `dirty.spec.js` and
`serverReadHttp.spec.js`. What an app calls on the BusyIndicator itself
(`GLOBAL_TARGETS` in `core/actions/ControlCall.js`) is the app's explicit
choice and still reaches the global one.

**Done 2026-12-16 - the rest of the wire.** Maintainer decision: finish
it. Both follow the reasoning of 2026-09-28 and 2026-10-10: on a host's page
the URL is the host's, and the component neither acts on it nor reports it;
`ownsPage` (and its older name `ownsHash`) hands all of it back together.

- *HASH_BACK.* `cs_event-hash_back` is `history.back( )`, or a fallback
  hash written in place - on a host's page that is the host's history: it
  takes a Fiori elements object page back to its list, or the user off the
  page. Of the three choices - step back inside the component, refuse and
  log, hand it to the host as an event - the component refuses and logs
  (`Router.navBack`, "hash_back needs the page"), as it refuses hash
  routing, `hash_set` and `hash_replace` there (`Router.sync`). Inside the
  component an app moves with `nav_app_call( )` / `nav_app_leave( )`, which
  need no URL and run in the `sap.m.NavContainer` root (2026-10-13); an
  event to the host would be a second channel next to the control's events
  that no host asked for. The guard went in with #3170 (2026-12-07) and
  the interface already says so (`z2ui5_if_client`, cs_event-hash_back);
  this change adds the browser proof (`embedded.spec.js`, a view-wired
  `hash_back` in `zcl_tst_nav_hub`).
- *PATHNAME / SEARCH.* The location trio described the host's page: the
  backend read the start app (`?app_start=`, `request_app_start` - after the
  component data, so the control's `app` still won), the app's start
  parameters (`get_start_param`) and `check_launchpad_active`
  (`launchpad_derive`: an FLP path or `scenario=LAUNCHPAD`) out of it, and
  composed `app_state_get_href` from it - the host's query reached the
  embedded app as its own, which `core/Embed.js` (`withHostStart`) already
  ruled out for a host's startup parameters. `core/Server.js` now sends
  `ORIGIN`, `PATHNAME` and `SEARCH` only with `state.ownsPage`, like `HASH`;
  `ORIGIN` goes with the other two because a link built from it alone
  points at nothing either. The protocol is unchanged: the backend has
  always taken a request without them (`session_merge` keeps what the draft
  has, empty for an embedded session), so no `PROTOCOL` raise and no ABAP
  change. An embedded app sees `get( )-s_config` empty, gets its start
  parameters from the component data (the control's `params`), and reads
  `check_launchpad_active = abap_false` - its shell is the host's.

Pinned by `router.spec.js`, `serverLocation.spec.js` and
`node/tests/e2e/embedded.spec.js`; documented on `z2ui5_if_client`
(`s_config`, `get_start_param`, `cs_event-hash_back`).

**Done 2026-09-29 - the focus.** An embedded app no longer takes the focus
from the host page: `sap.m.App` holds its autofocus off until its first page
has rendered (`controller/App.controller.js`), and SET_FOCUS and a
CONTROL_BY_ID `focus( )` ask the guard in `core/ScrollFocus.js` first - yes
while the focus is in the app, or nowhere after the user's last focus or
click went there. Found by the review of abap2UI5/embed-control, pinned by
`node/tests/e2e/embedded.spec.js`.

**Done 2026-09-29 - the window.** UI5 1.x exports every class it creates as
a global, so the frontend's classes rebuilt a `window.z2ui5` on the host's
page. Every class module hands its class to `Env.ownClass`, and an embedded
component takes the exports off (`Env.dropClassGlobals`); a page of the
app's own keeps them for 1.71 (`docs/removal-plan.md` §3).

**Done 2026-09-29 - the Restart.** The fatal-error overlay's Restart
reloaded the host's page. An embedded component restarts the app in place
instead (`ctx.restart` -> `Component._restartApp`, `ErrorView.restart`):
the app ends as on exit, the App controller starts it again with new
controllers and a new backend session.

**Done 2026-10-01 - the page's mobile setup.** `sap.m.App`, the root of
`view/App.view.xml`, runs `sap/ui/util/Mobile.init` when it is created -
once per page, with the settings of whoever calls first - and on a host's
page without a `sap.m.App` of its own that put `height: 100%` on `<html>`,
a viewport meta tag that disables zooming and a format-detection meta tag
there, and on iOS took the host's scrolling (`position: fixed` on `<html>`).
An embedded component makes the call first, with everything off
(`Component.init`); a host that has a `sap.m.App` has made it already. What
stayed was the web-app-capable meta tag `sap.m.App` sets on every rendering
on a phone or tablet - item 2 below ended that on 2026-10-13. The call
itself stays: a `sap.m.Shell` or `sap.m.SplitApp` in the app's view makes
it too when it is created (the hello world app has a Shell). Found by the review of abap2UI5/embed-control, pinned by
`node/tests/componentData.spec.js` and `node/tests/e2e/embedded.spec.js`.

**Done 2026-09-29 - the console.** The developer tools' page-wide capture
(`devtools/Console.js`: the console methods, `error`/`unhandledrejection`,
the UI5 log) took in the host's output and errors on a host's page. An
embedded component installs its tools without it (`devtools/DevTools.js`).

What else stage 1 needs:

1. **An `embedded` flag in `componentData`** that switches off what belongs
   to the page, not to an area of it:
   - URL ownership: `core/Router.js` (HashChanger writes, `pushState`,
     `replaceState`) and `HASH`/`PATHNAME`/`SEARCH` on
     the wire (`core/Server.js`, `core/Session.js`): done 2026-09-28 (the
     hash), 2026-12-16 (HASH_BACK and the location).
   - Document title and favicon: done 2026-10-12 (`state.ownsPage`).
   - `window.onbeforeunload` (`cc/Dirty.js`): done 2026-10-12 (the
     prompt, `state.ownsPage`). The unload listener in `Component.js` is
     the component's own teardown on `pagehide` and stays.
   - The developer tools' page-wide capture (`devtools/Console.js`
     `error`/`unhandledrejection`, `sessionStorage`).
2. **A neutral root container** instead of `sap.m.App`: done 2026-10-13.
   `sap.m.App` is a full-screen root - it sets the page up as a mobile app
   (the web-app-capable meta tag on a phone or tablet), paints the theme's
   background and gives every ancestor up to `<html>` a height of 100% -
   and inside an Object Page section it is the wrong control. An embedded
   component's root is its base class, a `sap.m.NavContainer`, with the
   same pages and navigation API (`core/actions/Slots.js` swaps MAIN with
   `removeAllPages`/`insertPage` and `to`/`backToPage`) and the same
   autofocus; a host that hands the page back (`ownsPage`) gets the
   `sap.m.App` again. The class is only known at run time and an XMLView
   renders only what its XML declared, so `view/App.view.xml` declares the
   place (`core/RootSlot.js`, one element of 100% width and height) and
   `controller/App.controller.js` (`createRoot`) puts the root there. The
   host gives the root its height, as `z2ui5.embed.Container` does. A
   `sap.m.Shell` in an app's view still walks up the DOM like `sap.m.App`
   did; the control stops that walk at its own element
   (`data-sap-ui-root-content`). Pinned by `appController.spec.js`,
   `rootSlot.spec.js` and `embedded.spec.js`.
3. **A decision on messaging:** decided 2026-10-13, by the maintainer - it
   stays as it is. `Env.getMessaging` is the page-wide
   `Messaging`/`MessageManager`, so in Fiori elements the embedded app's
   messages show up in the host's message button, which is what a Fiori
   elements host usually wants.

**Why this is NOT done for the standalone and launchpad case:** document-wide
listeners cannot simply be scoped to the component's DOM. UI5 renders
dialogs and popovers into the static UI area outside the component, so
keyboard shortcuts (`core/actions/Shortcuts.js`, `keydown` on `document`)
and scroll tracking (`Component._installScrollListener`, capture on
`document`) would stop working inside popups. The fatal-error overlay
(`core/ErrorView.js`) is full-page by design. All three have to become
component-scoped only in embedded mode, and that mode has to handle the
static area explicitly.

**Done 2026-11-27 - the keyboard shortcuts.** The `keydown` listener stays
on `document` (the static area), but on a host's page (`state.ownsPage`
false) it answers only a keystroke whose target is the component's -
`ScrollFocus.isInComponent`, which asks the control's owner component and
so counts the component's popups in the static area - or, with the focus
on the body, one after the user's last focus or click went into the
component (`ctx.focus.userInside`, the rule of `ScrollFocus.mayMoveFocus`).
Ctrl+S in the host's own form no longer fires the app's save
(`ownsKeystroke` in `core/actions/Shortcuts.js`, pinned by
`shortcuts.spec.js`). The scroll tracking and the full-page error overlay
are as described above.

Before building stage 1: a 1-2 day spike with a freestyle test page hosting
the component in a `ComponentContainer`, to see what actually breaks.

## Stage 2 - several instances per page (done 2026-09-23)

Was: every piece of frontend state a module singleton (`core/AppState.js`
plus the module state of `Server`, `Session`, `Router`, `Shortcuts`,
`ErrorView`), and `Component.init` reset it for whoever came last. Is: one
context per component (`core/Context.js`), found through the controller
(`oController.ctx`), the component, or the owner component of a control.
What is still shared between two instances is what the page owns - the URL
hash (both routed instances react to a change; an embedded instance leaves
routing off, see stage 1), document title and favicon, the global
BusyIndicator (each instance shows and hides it; two busy instances overlap
on one overlay), the messaging facade, the developer tools' console capture
(installed once, use-counted), the unsaved-changes prompt and the raw
fatal-error overlay (one at a time). Two stateful apps side by side is still
a rare UI; what the stage bought is that a launchpad in keep-alive mode, or
a host that creates the component twice, no longer corrupts the first
instance.

- **Done 2026-09-26:** the frontend as a script of its own. A GET of the
  node with `?z2ui5-bundle` answers with the preload the page embeds
  (`z2ui5_cl_ui5f_preload=>get_bundle`, generated from the same entries as
  the page script) plus a `z2ui5/embed` module with the sibling BSP paths
  (`z2ui5_cl_ui5_http_handler=>_http_get_bundle`). A host loads it with a
  `<script src>` and creates the component - no copy of the frontend in the
  host, and always the frontend of the backend it talks to. Without the
  parameter the node answers with the page as before.

- **Done 2026-10-01:** the sibling BSP roots behind a prefixing proxy. The
  bundle handed the roots over as the system's absolute paths, so a page
  that reaches the node through SAP Build Work Zone's destination proxy or
  an approuter route (`https://<site>/dynamic_dest/<name>/sap/bc/z2ui5`)
  requested them on its own origin, where nothing is - the known limitation
  of the control's README. The `z2ui5/embed` module now also reports the
  path the node has on the system (`nodePath`, from `ty_s_http_req-path`,
  `~path` on the ICF and `req.path` in the Node shim), and `Component.init`
  puts what the host's endpoint has in front of that path - the proxy's
  prefix, and the endpoint's origin when it is not the page's - in front of
  both roots before `sap.ui.loader.config`. An endpoint that does not end in
  the node path (a rewriting proxy) leaves them as they are. Pinned by
  `test_main_get_bundle` / `test_main_get_bundle_path`,
  `node/tests/componentData.spec.js` and the proxy case of
  `node/tests/e2e/embedded.spec.js`; the control needs no change.

## A custom control (exists)

The wrapper around the `ComponentContainer` came before stage 1 after all:
`z2ui5.embed.Container` in
[abap2UI5-addons/embed-ui5-control](https://github.com/abap2UI5-addons/embed-ui5-control), the
npm package `@abap2ui5/embed-control`, with `app`, `endpoint` and `params`
properties. It ships no frontend - it loads the bundle above from the
backend it talks to, so it needs abap2UI5 1.145.0 or later - and it is what
asked for `componentData.endpoint` and the bundle. The stage 1 items above
are done: the URL (2026-09-28), the title, the favicon, the busy indicator
and the prompt (2026-10-12), the root, a `sap.m.NavContainer` (2026-10-13),
and the rest of the wire (2026-12-16). Its `ownsPage` property
(abap2UI5-addons/embed-ui5-control#29) hands the whole page back, `ownsHash` is its
older name.

The control requires the bundle's `z2ui5/embed` module by that name, and
its own namespace `z2ui5.embed` sits below it, mapped to the host app's
`thirdparty/` - so the module keeps its name and `bundle/webapp` gets no
`embed/` folder.

## The GET page is a host too (2026-11-12)

Asked for by the maintainer, on a branch: the page the HTTP service answers
a GET with no longer embeds the frontend and creates the component itself.
It is the minimal UI5 app of `app_source/webapp` - a component, a manifest and
one XML view, a `sap.m.Shell` with the control in it - carried in the
page's one inline script (`tools/app2abap/trans2abap.js`), and the control
loads the frontend through `?z2ui5-bundle` with `ownsPage`. `app_source` is a
UI5 project of its own with a standard `index.html`; the page of the node
is a variant of it (the files as a preload, `checkLocal`, the stylesheet at
`<node>/embed/Container.css`).

The control's source moved into `app_source/webapp/embed` on 2026-11-13
(maintainer decision), from abap2UI5/embed-control 0.3.0. One change since:
a control that owns the page starts without `app` and hands no `app_start`
over, so the backend decides the class from the page's URL as it always
did. The npm package `@abap2ui5/embed-control` is built from here from 0.4.0
on (`app_source/embed-control`, `npm run pack:embed-control`; maintainer
decision 2026-11-13) - packed, not published yet - and `app_npm` is the same
app with the control from npm. Planned, not done: `frontend/embed` becomes
a sample of embedding the control in another app, the abap2UI5/frontend
branches are built from `app_source`, and `bundle/` stops being a deliverable app
(its `webapp/` stays the source of the bundle).

What changed for an app on that page: the roundtrips go to the page's path
without its query (the control takes no query), the page component has a
generated id, and the control's stylesheet applies inside the page's Shell.
The developer tools capture the console again when the component owns the
page.

## bundle/, app_source/, app_npm/ (2026-11-13)

Maintainer decisions of the same day: `app/` became `bundle/` and stopped
being an app (no `index.html`, no launchpad inbound, no `checkLocal`),
`app_v2` is `app_source` and `app_v3` is `app_npm`. With it the branches
`cloud`, `cloud_v2`, `standard`, `standard_v2` and the renamed variants left
`tools/build-branches.mjs` - they shipped `bundle/webapp` as an app. Open:
building them from `app_npm` (component name `z2ui5`, the launchpad inbound
and `ShellUIService` then belong into that app's manifest;
`tools/check-identity.mjs` is out of `check:frontend` until then), publishing
`@abap2ui5/embed-control` 0.4.0, the lockfile of `app_npm` (needs 0.4.0 on
npm), and a way to run `bundle/webapp` unbuilt against a backend while
developing it - `fiori run` on its `index.html` did that.

## The control is a shell (2026-11-14)

Maintainer decision: everything that can come from the bundle does. The
bundle's `z2ui5/embed` module has `create( settings )`, which hands the
host's settings and the installation's to `bundle/webapp/core/Embed.js` -
startup parameters, component data, the component under the bundle's second
name in the host's owner component, the `ComponentContainer`, the one style
rule of the area. The control keeps what has to happen before there is a
bundle: the endpoint check, loading the bundle, when an app starts and ends,
and the size setters a Fiori elements section needs. No fallback for a
bundle without `create( )`; `componentName` and `componentData` stay in the
module, so 0.3.0 keeps running against a new backend. The stylesheet, its
path below the node and `ownsHash` are gone. Checked against
abap2UI5-addons/custom-controls: its controls load through `z2ui5_cci` on
the new page, on 1.144 and 1.71, under the shipped CSP.


`ComponentContainer`, `componentData` and `Component#createId` all exist in
1.71. No stage is blocked by the floor.

## The app is z2ui5, without a Shell (2026-11-14)

Done on the maintainer's word: the minimal app (`app_source`, `app_npm`) is
the component `z2ui5` with the launchpad inbound, `ShellUIService` and
`sap.cloud` in its manifest - only `Component.js` and the manifest are below
`z2ui5/`, the view is `abap2ui5/page/` - and its view is the control alone.
The `sap.m.Shell` went out again: the old frontend had none of its own (its
root was a `sap.m.App`, a Shell came from an app's view), and with one in the
page's view an app without a Shell was 1280px wide. A tile's startup
parameters are read by the bundle (`core/Embed.js`, `withHostStart`) when
the page is the app's; the all-off `Mobile.init` is made on a host's page
only. Built from this app since 2026-11-17: the BSP `Z2UI5` (`src/03/02`,
with the ICF node and its handler in `src/03/01`) and the app of the
generated branch `cloud` - the delivery into abap2UI5/frontend ended, and
`frontend/embed` with the control 0.3.0 went with it.

## The control lives in abap2UI5/embed-control again (2026-11-17)

On the maintainer's word the control, its tests and its npm package went
back to [abap2UI5/embed-control](https://github.com/abap2UI5/embed-control),
which publishes 0.4.0 - the shell - from there, with its examples. This
repository keeps the app around it (`app_source`, the control as an npm
dependency) and copies the control from a pinned commit of that repository
into what it serves: the GET page (`src/01/03`) and the BSP `Z2UI5`
(`src/03/02`) - `node/setup/fetch-deps.mjs`, `tools/deps/`. `app_npm` went:
with the source gone, `app_source` is that app. The contract between the
two repositories is the bundle's `z2ui5/embed` module and what its
`create( )` takes.
