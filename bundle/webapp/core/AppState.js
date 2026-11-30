// The SHAPE of the frontend state of one z2ui5.Component - the field
// inventory below and its defaults (createState). The instance lives on
// the component's context (core/Context.js, one per component since
// 2026-09-23); framework modules reach it as `ctx.state`, and a custom
// control through Context.of(this). There is NO global and NO singleton:
// the `z2ui5` object on `window` that used to mirror every field was
// removed on 2026-09-22 (docs/removal-plan.md, section 0), and the one
// module-level `state` this file kept afterwards went with the
// per-component context - two components on a page used to reset each
// other through it. Configuration from the backend GET page arrives as
// component data (Component.init).
//
// createState() below creates every field with its default in one place -
// no module needs lazy `if (!state.x) state.x = ...` bootstrapping for the
// fields listed here; add a new field with its default there instead.
//
// Field inventory - writer in parentheses:
//
// Configuration
//   endpoint          backend endpoint a host app passed as component data,
//                     e.g. through a ComponentContainer, else null
//                     (Component.init)
//   url               backend endpoint for roundtrips (App.controller)
//   oConfig           { S_UI5: version info, ComponentData } (Component)
//   ccResourceRoot    path of the custom-control BSP as THIS PAGE reaches
//                     it, passed as component data by the backend GET page
//                     and by the z2ui5/embed module of ?z2ui5-bundle when
//                     there is no sibling BSP to resolve "../z2ui5_cci/"
//                     against: the system's absolute path, with the origin
//                     and the path prefix a proxy puts in front of the node
//                     when the endpoint says there is one (nodePath below)
//                     (Component.init)
//   cccResourceRoot   same for the customer frontend-extension BSP
//   endpointPrefix    what the endpoint puts in front of a path of the
//                     system: the proxy's prefix, and the endpoint's origin
//                     when it is not the page's ("" when it is the page's
//                     own path, null when nothing can be said - see
//                     Component.resourceRootPrefix). The resource roots are
//                     rebased with it, and so is the APC path of a
//                     Websocket control
//                     ("../z2ui5_ccc/") (Component.init)
//   nodePath          the path the service node has on the SYSTEM
//                     (/sap/bc/z2ui5), as the z2ui5/embed module of
//                     ?z2ui5-bundle reports it, else null. Compared with the
//                     endpoint it says what a proxy put in front of the
//                     node, which is what the two roots above get
//                     (Component.init)
//   ownsPage          true when the component may act on the whole page:
//                     the URL hash, the document title, the favicon, the
//                     global busy indicator, the browser's "leave page?"
//                     prompt. Only when the host passed ownsPage: true (or
//                     its older name ownsHash: true) - the backend's own
//                     page does. Without it SET_TITLE and
//                     SET_FAVICON change nothing, a roundtrip shows the busy
//                     state on the component's own area, unsaved changes
//                     raise no prompt (Component.init)
//
// Views / controllers / UI5 objects
//   oApp              the root hosting the main view: a sap.m.NavContainer,
//                     or a sap.m.App when the page is the app's
//                     (App.controller)
//   oOwnerComponent, oDeviceModel (Component / App.controller)
//   oView, oViewNest, oViewNest2, oViewPopup, oViewPopover
//                     the five view slots, written by ViewSlots.setView
//   slotXml           the view XML each slot was filled with, per slot key -
//                     recorded by ViewSlots.setView and dropped by
//                     ViewSlots.destroy, so it tracks the slot itself no
//                     matter who tore it down (backend action or a
//                     roundtrip-free frontend close). The developer tools
//                     read a slot's source from here: a fragment or a view
//                     built from a `definition` keeps no viewContent of its
//                     own
//   slotApp           the app class each slot was filled BY, per slot key -
//                     recorded and dropped alongside slotXml. A response
//                     carries the model of ONE app, so this is what says
//                     which open slots it may be pushed into
//                     (actions/Slots.updateModelIfRequired)
//   slotToken         the response each slot was BUILT by, per slot key,
//                     as that response's TOKEN (see oResponse below) -
//                     recorded and dropped alongside slotXml. It is how
//                     View1.eB tells an event a control fires while its view
//                     is being built (kept, aRenderEvents) from a click on a
//                     screen the response in process did not build (dropped).
//                     The token and not the record: the record holds the
//                     whole model and the view XML, which a slot must not
//                     keep alive for as long as its view stands
//   oController, oControllerNest, oControllerNest2, oControllerPopup,
//   oControllerPopover  controller instance per slot (App.controller)
//   oLaunchpad        FLP services when running inside the launchpad, else
//                     null (Component._initLaunchpad). Its pendingTitle
//                     is a shell title that arrived before ShellUIService
//                     (Lib.setShellTitle), set once the service resolves
//
// Page transitions of the MAIN view (view_display( transition ) - written
// by actions/Slots, which keeps the reasoning)
//   mainArrival       the transition the page on MAIN arrived with, "" when
//                     it came without one - what the way back plays in
//                     reverse (the sap.m.NavContainer rule)
//   mainInstance      the app INSTANCE that page belongs to (its display's
//                     appInstance, "" when the display carried none) - a
//                     way back only animates a page that changes owner
//   mainTransition    the page change in flight: a promise that settles once
//                     the old page is gone, null when none runs. The next
//                     MAIN build and the follow-up actions wait for it
//   mainLeaving       the end of a plain swap still pending: the function
//                     that destroys the page the swap replaced, run once
//                     the new page rendered (actions/Slots swapAlone) - or
//                     by the next MAIN display, first thing. Null when no
//                     page is on its way out
//
// Roundtrip state
//   oBody             mirror of the current request payload - the body
//                     itself travels as a parameter through
//                     Server.roundtrip/readHttp; this record exists for
//                     onBeforeRoundtrip hooks and the developer tools
//                     (View1.eB / Server)
//   oResponse         last processed response { ID, VIEWS, NAV, ACTIONS,
//                     OVIEWMODEL, APP, MODELPRESENT, TOKEN }. TOKEN is the
//                     record's identity for everything that outlives it -
//                     slotToken above, the model a display built from it
//                     (_z2ui5BuiltFrom, actions/Slots), an event kept while
//                     it was processed (aRenderEvents): an object of its
//                     own that is only ever compared, so none of them
//                     holds on to the record (Server.readHttp)
//   renderedApp       class name of the last rendered app - an APP switch in
//                     a response drops the event a queue-last wire kept
//                     (View1._processAfterRendering)
//   responseData      raw parsed response JSON (Server.readHttp); kept
//                     besides oResponse because the developer tools render
//                     the raw payload
//   contextId         stateful session id, header transport (Server)
//   lastRequestBytes  a function answering the size of the last request
//                     body as serialized (Server.readHttp), in UTF-8 bytes
//                     - what goes on the wire, the unit of the response
//                     size beside it. A function, not the number: the
//                     count copies the body (Lib.lazyByteLength) and is
//                     paid on the first call only - by the developer
//                     tools' recorder, which shows it as REQ and does not
//                     serialize the body a second time for it
//   lastRoundtripMs   the duration of the last successful roundtrip as the
//                     browser saw it, POST to parsed response, in ms
//                     (Server.readHttp) - the next request carries it to
//                     the backend's roundtrip monitor as MS_CLIENT_PREV
//   lastMainDisplayOptions  the options of the last MAIN display
//                     (actions/Slots), so a re-display of the slot outside
//                     a roundtrip (devtools LiveEdit) keeps the OData
//                     default model a switch-mode view was built with
//   isBusy            roundtrip in flight (View1.eB / Server). Set for every
//                     roundtrip, a check_no_busy wire included - that flag
//                     hides the OVERLAY, it does not exempt the wire from
//                     being the one request in flight
//   terminated        the fatal-error overlay ended the app
//                     (Server.responseError): eB, a route restore and an
//                     app hash change send nothing until the overlay's
//                     Retry clears it (readHttp's onRetry) or a restart
//                     resets the state (resetApp) or reloads the page
//   oQueuedEvent      { controller, args } of the LAST event a
//                     check_queue_last wire fired while a roundtrip was in
//                     flight (View1.eB keeps it instead of dropping it);
//                     one slot, last wins. Dispatched by
//                     View1._dispatchQueuedEvent once the roundtrip has
//                     landed, dropped by Server.reset / responseError
//   tickInFlight      the roundtrip in flight is a START_TIMER tick
//                     (actions/ViewOps) - set by View1.eB on every
//                     dispatch, cleared by a route restore
//   oTickQueuedEvent  { controller, view, args } of the FIRST event the
//                     user fired while a tick was in flight - kept instead
//                     of dropped (View1.eB): the user did not start the
//                     tick and cannot know it runs, so a click on a polling
//                     screen used to vanish whenever it met one. Dispatched
//                     by View1._dispatchQueuedEvent once the tick's response
//                     is applied, so it continues the draft that response
//                     named; a later click meets the busy guard like a
//                     second click always did. While it waits, the timer
//                     does not tick again (ViewOps). Dropped with its view,
//                     on an app switch, by Server.reset / restoreFromRoute /
//                     responseError
//   oQueuedWindow     the window requests of windowed tables that came
//                     while a roundtrip ran (WindowModel), null or
//                     { <model path of the table>: { model, slotKey, args,
//                     noBusy } } - kept and dispatched by actions/Slots
//                     (keepWindowRequest, dispatchQueuedWindows), one per
//                     table, the last one winning unless it is a request
//                     for more rows behind a kept sort or filter
//                     (WindowModel.keepRestart). Sent after oQueuedEvent
//   aRenderEvents     [{ controller, token, args }] - the events controls
//                     fired WHILE the response in process was building their
//                     view (a Storage control answering from its
//                     onAfterRendering, an afterRendering an app wired).
//                     Kept in the order they fired, whatever their wire's
//                     flags, and dispatched one per landed roundtrip by
//                     View1._dispatchQueuedEvent, ahead of oQueuedEvent.
//                     Until 2026-11 such an event was sent at once on the
//                     first roundtrip (which was not busy) and dropped on
//                     every later one
//   renderEventChain  how many of them went out in a row with no other
//                     event in between - what ends an app that answers a
//                     render event with a view that fires it again
//                     (View1.RENDER_EVENT_CHAIN_MAX)
//   oSentModel        the JSON model whose edited-path set the in-flight
//                     request carried; its own _z2ui5ChangedPaths is cleared
//                     once that request wins (Server), so a stale response
//                     never clears newer edits and edits made in a DIFFERENT
//                     model (e.g. a popover) are never shipped against this one
//
// Control / helper state
//   timers            single pending backend timer (actions/ViewOps)
//   timerRepeat       the repeating START_TIMER (its fifth argument), null
//                     or { controller, timerKey, event, delay, noBusy }:
//                     armed again after every applied response
//                     (ViewOps.resumeRepeatTimer, from View1.
//                     _processAfterRendering). Ended by STOP_TIMER, by a
//                     START_TIMER without the flag, an app switch (View1),
//                     Server.reset / restoreFromRoute / responseError (the
//                     overlay's Retry takes it up again), and the
//                     component's exit (Context.destroy). The backend's
//                     declarative timer (client->timer_set) is this one,
//                     sent whenever the app gets the screen
//   shortcuts         registered keyboard shortcuts, normalized combo ->
//                     scope -> { event, controller }, the scope being a view
//                     slot key or "" for unscoped (actions/Shortcuts). Dispatch takes the innermost OPEN
//                     scope, so a popover-local shortcut shadows the page one
//                     the way a UI5 CommandExecution in dependents does;
//                     an app switch resets it, the document listener stays
//   lastScrolled      last scrolled element per slot (ScrollFocus.onScrollCapture)
//   odataClients      every OData client the FRAMEWORK created for the MAIN
//                     view - the switch-mode default model (actions/Slots
//                     displayView) and every SET_ODATA_MODEL client, named
//                     or not (actions/ViewOps). A model is no aggregation,
//                     so none of them dies with the view: the next MAIN
//                     rebuild destroys the whole set (actions/Slots
//                     displayMain) and every display/replace path removes
//                     what it destroyed itself. Nothing an APP put on a
//                     view is ever in here, so nothing app-owned is touched
//   viewSizeLimits    per-slot model size limits (actions/ViewOps)
//   treeStates        tree binding state per slot/tree_id across rebuilds (Tree control)
//   tableStates       filters/sorters per slot/tableId across rebuilds (UITableExt)
//   websocketStates   the reconnect budget per URL across rebuilds -
//                     { failedAttempts, nextAllowedAt } (Websocket control)
//   lastError         the last fatal error shown by ErrorView (title/text/
//                     onRetry), so a details view can re-show it
//   onBeforeRoundtrip, onAfterRoundtrip, onAfterRendering, onRoundtripEnd,
//   onBeforeEventFrontend, onErrorDetails  callback arrays, see
//                     Lib.registerCallback. onErrorDetails is the extension
//                     point behind the fatal-error overlay's Details action:
//                     ErrorView runs whatever registered and hides the button
//                     when nothing did (devtools/DevTools.js registers
//                     the in-app developer tools there)
sap.ui.define([], () => {
  "use strict";

  // Fresh defaults for every field. Collections start out as empty
  // containers so consumers can use them without existence checks. Called
  // once per component by Context.create, and again by Context.destroy so
  // a dead context releases what it held.
  function createState() {
    return {
      // Configuration
      endpoint: null,
      url: null,
      oConfig: {},
      ccResourceRoot: null,
      cccResourceRoot: null,
      endpointPrefix: null,
      nodePath: null,
      ownsPage: false,

      // Views / controllers / UI5 objects
      oApp: null,
      oOwnerComponent: null,
      oDeviceModel: null,
      oView: null,
      oViewNest: null,
      oViewNest2: null,
      oViewPopup: null,
      oViewPopover: null,
      oController: null,
      oControllerNest: null,
      oControllerNest2: null,
      oControllerPopup: null,
      oControllerPopover: null,
      slotXml: {},
      slotApp: {},
      slotToken: {},
      oLaunchpad: null,

      // Page transitions of the MAIN view (see the inventory above)
      mainArrival: "",
      mainInstance: "",
      mainTransition: null,
      mainLeaving: null,

      // Roundtrip state
      oBody: null,
      oResponse: null,
      renderedApp: null,
      responseData: null,
      contextId: null,
      isBusy: false,
      terminated: false,
      oQueuedEvent: null,
      tickInFlight: false,
      oTickQueuedEvent: null,
      oQueuedWindow: null,
      aRenderEvents: [],
      renderEventChain: 0,
      oSentModel: null,
      lastRequestBytes: null,
      lastRoundtripMs: null,
      lastMainDisplayOptions: null,

      // Hash-based app routing (UI5 Router style, opt-in per app via
      // follow_up_action( cs_event-hash_routing )).
      // Owned by core/Router.js - see there for the route format and how the
      // hash is split between the FLP shell and the app.
      //  navRouting  once the running app enabled routing, the URL hash mirrors
      //              the current app as a bookmarkable route and browser
      //              Back/Forward navigate between apps via the hash.
      //  navMode        routing mode (z2ui5_if_client=>cs_nav_mode): 'KEEP' keeps
      //                 the app state (draft id in the route '#/app/<CLASS>/
      //                 <DRAFT>', restored on Back/Forward), 'FRESH' routes by
      //                 class only ('#/app/<CLASS>', always a fresh start).
      //  currentApp     class name of the app currently rendered.
      //  currentDraftId server draft id reflected in the current route - the
      //                 app-state id in KEEP, null in FRESH. The routing guard
      //                 compares an incoming hash route's draft id against it so
      //                 our own hash writes do not re-trigger a navigation, and
      //                 (KEEP) browser Back/Forward restore the exact draft.
      //  navFromHash    the pending roundtrip was triggered by a browser
      //                 Back/Forward (or manual hash edit) via the router, so
      //                 the resulting render must NOT rewrite the hash: the
      //                 browser is at a non-top history position and rewriting
      //                 there drops the forward entries (Forward would break).
      //  navDirection   which way that browser navigation went - "back",
      //                 "forward", or "" when the route is nowhere on this
      //                 page load's trail (a manual edit, a bookmark). Set
      //                 and cleared together with navFromHash; the MAIN
      //                 display of the restore reads it (actions/Slots), a
      //                 "back" plays the page being left out in reverse.
      //  hashEvent      app-owned hash routing (routing OFF): the backend
      //                 event name the app registered via
      //                 cs_event-hash_attach_changed (Router.applyHashEvent,
      //                 the setHashEvent nav option). While registered the
      //                 hash belongs to the app: hash_set pushes
      //                 through the HashChanger and a hash change the app
      //                 did not write itself round-trips this event on the
      //                 current MAIN controller; the per-response cleanup
      //                 leaves the hash alone. Dies with the app switch.
      //  appHash        the app hash last written or dispatched under that
      //                 listener - the echo guard, mirroring what
      //                 currentDraftId does for the draft routes.
      //  pendingAppHash a hash change that arrived while a roundtrip was in
      //                 flight (the busy guard would have dropped its
      //                 event); the roundtrip's end dispatches it
      //                 (Router.dispatchPendingAppHash). null = nothing
      //                 parked.
      navRouting: false,
      navMode: null,
      currentApp: null,
      currentDraftId: null,
      navFromHash: false,
      navDirection: "",
      hashEvent: null,
      appHash: "",
      pendingAppHash: null,
      // How many app hashes this PAGE LOAD has pushed (listener, legacy and
      // KEEP-suffix pushes alike) and the browser still stands in front of -
      // a Back lowers it, a Forward raises it again (Router.onHashChanged).
      // Router.navBack's stand-in for UI5's History.getPreviousHash(): zero
      // means no in-app history entry to consume (a cold deep link, or every
      // pushed entry already stepped back over), so a fallback replaces.
      hashPushCount: 0,

      // Control / helper state. The records keyed by a value that comes off
      // the wire - a timer key, a shortcut combo, a view key, a tree id -
      // are prototype-less: on a plain object `record["constructor"]`
      // answers Object.prototype's function and `record["__proto__"] = x`
      // writes into the prototype itself, so a malformed key was a wrong
      // answer or a write into every object of the page instead of a miss.
      // Same reason the dispatch tables in core/FrontendAction.js and
      // core/actions/ControlCall.js are built with Object.create(null).
      // (The error log is not here: Lib.logError's ring is page-wide.)
      timers: Object.create(null),
      timerRepeat: null,
      // the response's own follow-up actions are running (FrontendAction.
      // runCustom) - a START_TIMER / STOP_TIMER outside of them was wired
      // in a view and ran without a roundtrip
      inResponseActions: false,
      // such a wired START_TIMER / STOP_TIMER took the timer slot over: the
      // next request says so (S_FRONT.TIMER_TAKEN), and the backend drops
      // the declaration of timer_set( ) it would otherwise think is running.
      // A generation (0 = nothing to report): counted up by every takeover
      // (actions/ViewOps markTimerTaken), back to 0 only once a request that
      // carried the current one won (Server._confirmTimerTaken)
      timerTaken: 0,
      shortcuts: Object.create(null),
      lastScrolled: {},
      odataClients: new Set(),
      viewSizeLimits: Object.create(null),
      treeStates: Object.create(null),
      tableStates: Object.create(null),
      websocketStates: Object.create(null),
      lastError: null,

      // Callback arrays (see Lib.registerCallback / Lib.runCallbacks)
      onBeforeRoundtrip: [],
      onAfterRoundtrip: [],
      onAfterRendering: [],
      // the one-shot waiters of Lib.afterRoundtrip: run when a roundtrip
      // ends (View1) - apart from onAfterRendering, whose hooks (the
      // recorder, the companion controls) belong to a render
      onRoundtripEnd: [],
      onBeforeEventFrontend: [],
      onErrorDetails: [],
    };
  }

  // The fields that describe the COMPONENT rather than the app running in
  // it: its configuration, the shell's UI5 objects, the launchpad services
  // and the callback arrays other modules registered into (the developer
  // tools among them). Everything else belongs to the app - including the
  // five View1 controllers, which a restart replaces so that whatever the
  // app before them left waiting reads its controller as gone
  // (Lib.isControllerAlive).
  const COMPONENT_FIELDS = new Set([
    "endpoint",
    "url",
    "oConfig",
    "ccResourceRoot",
    "cccResourceRoot",
    "endpointPrefix",
    "nodePath",
    "ownsPage",
    "oApp",
    "oOwnerComponent",
    "oDeviceModel",
    "oLaunchpad",
    "onBeforeRoundtrip",
    "onAfterRoundtrip",
    "onAfterRendering",
    "onBeforeEventFrontend",
    "onErrorDetails",
  ]);

  // Every field of the app back to its default, IN PLACE - the state object
  // stays the one every module holds - for the restart of an embedded app
  // (Context.resetApp). A field added to createState( ) above starts over
  // with the app unless COMPONENT_FIELDS names it.
  function resetApp(state) {
    const fresh = createState();
    for (const key of Object.keys(fresh)) {
      if (!COMPONENT_FIELDS.has(key)) state[key] = fresh[key];
    }
  }

  return { createState, resetApp, COMPONENT_FIELDS };
});
