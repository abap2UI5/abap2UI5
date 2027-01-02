sap.ui.define(
  [
    "sap/ui/VersionInfo",
    "z2ui5/core/Lib",
    "z2ui5/core/Session",
    "z2ui5/core/ScrollFocus",
    "z2ui5/core/ViewSlots",
    "z2ui5/core/ErrorView",
  ],
  (VersionInfo, Lib, Session, ScrollFocus, ViewSlots, ErrorView) => {
    "use strict";

    // Last-resort client-side timeout for backend roundtrips. Infrastructure
    // timeouts (ICM, web dispatcher, proxies) usually fire much earlier and
    // surface as a regular error response; this backstop only ensures that a
    // completely hung connection cannot leave the busy indicator spinning
    // forever.
    const REQUEST_TIMEOUT_MS = 600000;

    // How long a reset( ) lets the next app's first build wait for a view
    // build of the app being torn down (see reset). Far above a library
    // preload on a slow line, far below "the Restart did nothing".
    const RESET_BUILD_WAIT_MS = 10000;

    // The kept view-build chain of reset( ): settles when the running build
    // does (a rejection included) or after RESET_BUILD_WAIT_MS, whichever
    // comes first. No chain - nothing ever built - stays none.
    function keepBuildChain(chain) {
      if (!chain) return chain;
      let timer;
      /** @type {Promise<void>} */
      const giveUp = new Promise((resolve) => {
        timer = setTimeout(() => {
          Lib.logError(
            "Server: a view build of the previous app did not finish within " +
              RESET_BUILD_WAIT_MS / 1000 +
              " seconds - the next build no longer waits for it",
          );
          resolve();
        }, RESET_BUILD_WAIT_MS);
      });
      const settled = Promise.resolve(chain)
        .catch(() => {})
        .then(() => clearTimeout(timer));
      return Promise.race([settled, giveUp]);
    }

    // What the overlay adds when the request most likely reached the backend
    // and no Retry is offered (a 504, the timeout above - readHttp, oRetry).
    const MAY_HAVE_RUN =
      "The backend may still have processed the action. Restart the app and " +
      "check its result before you do it again.";

    // What a 410 says: the backend no longer has the draft the request
    // continued from - expired (the exit's draft_exp_time_in_hours, 4 by
    // default), cleaned up, or written by another logon. The routine end of
    // every session left idle, not a defect, so no dump and no Retry
    // (re-sending the same draft id gets the same answer): the way on is a
    // fresh start. z2ui5_cl_ui5_http_handler=>_error_response answers it
    const SESSION_EXPIRED =
      "Session expired - restart the app. The state of the previous step is " +
      "no longer on the server: it expired, was cleaned up, or belongs to " +
      "another logon. What was entered in the last step is lost.";

    // The busy overlay of a roundtrip - the global BusyIndicator or the
    // component's own area (Lib.showBusy, shared with View1.controller.js,
    // the other half of the busy protocol). Resolved per call, not
    // destructured at load: the specs hand this module a Lib of their own.
    const showBusy = (ctx, delay) => Lib.showBusy(ctx, delay);
    const hideBusy = (ctx) => Lib.hideBusy(ctx);

    // Roundtrip lifecycle (spans this file and View1.controller.js):
    //   1. View1.eB(...)              builds the request body with the model
    //                                 delta and hands it to roundtrip(oBody)
    //   2. Server.roundtrip(oBody)    adds S_FRONT (device/focus/scroll info)
    //   3. Server.readHttp(oBody)     POSTs { value: oBody }, parses the JSON
    //   4. Server.responseSuccess()   adopts the response, parks its
    //                                 follow-up actions and starts phase 5 -
    //                                 no view work of its own
    //   5. View1._processAfterRendering()  applies VIEWS (the MAIN rebuild,
    //      nested views, popups), pushes the model, syncs the URL with NAV,
    //      then runs the app's ACTIONS once rendering is done
    // The request body travels through the steps as a parameter; it is
    // mirrored to ctx.state.oBody so onBeforeRoundtrip hooks and the
    // developer tools can inspect it. Only the response side still crosses
    // an async boundary (the rendering) via ctx.state.oResponse; the app
    // follow-up actions travel on the response record itself
    // (_pendingActions). Every method takes the component's context first
    // (core/Context.js): the state and the request bookkeeping below
    // (`ctx.server`) are per component.
    //
    // Wire format - request (POST body; ARGUMENTS is folded into
    // S_FRONT before sending, empty fields are removed):
    //   { "value": {
    //       "MODEL": {                     // view model delta
    //         "NAME": "new value",         //   scalar: full attribute
    //         "TAB": { "__delta": { "0": { "COL1": "new cell" } } }
    //       },
    //       "S_FRONT": {
    //         "ID": "<draft id of the previous response>",
    //         "EVENT": "SAVE",             // event name
    //         "T_EVENT_ARG": ["arg1"],     // further event arguments
    //         "HASH": "#...",              // live routing state, every request
    //         "ROUTE": { "APP": "ZCL_X", "DRAFT": "<id>" },
    //                                      // what the hash asks an app start to
    //                                      // restore, parsed (Router.startRoute).
    //                                      // Only on a request without ID
    //         "TIMER": true,               // a START_TIMER tick - only then; an
    //                                      // unchanged tick may be answered
    //                                      // with the ID it continued
    //         "MS_CLIENT_PREV": 312,       // the previous roundtrip's duration
    //                                      // as the browser saw it, in ms -
    //                                      // for the backend's roundtrip
    //                                      // monitor (readHttp measures it)
    //         "ORIGIN": "https://host", "PATHNAME": "/sap/...", "SEARCH": "?p=1",
    //                                      // session-constant location: only on
    //                                      // app-start-shaped requests and the
    //                                      // page load's first roundtrip - and
    //                                      // only on a page the component owns
    //                                      // (state.ownsPage), like HASH
    //         "CONFIG": { "S_UI5": {...}, "S_DEVICE": {...},
    //                     "S_FOCUS": {...}, "S_SCROLL": {...},
    //                     "ComponentData": {...} }
    //   } } }
    //
    // Wire format - response (protocol 3). S_FRONT says what the screen IS
    // after the roundtrip - VIEWS, NAV - and what to DO on it - ACTIONS.
    // Each of the three is absent when it says nothing.
    //   { "S_FRONT": {
    //       "ID": "<new draft id>",        // sent back with the next request
    //       "APP": "<app class name>",     // rendered app, for the router
    //       "PROTOCOL": 3,                 // the wire the backend speaks;
    //                                      // a mismatch is reported, not ignored
    //       "HIDE_ERROR_DETAILS": true,    // only when the exit set
    //                                      // check_hide_error_details: the
    //                                      // error dialog shows no technical
    //                                      // text (state.errorDetailsHidden)
    //       // one entry per slot the roundtrip changes: a display with its
    //       // XML and options, or a teardown. Applied by View1 in ITS order
    //       // (MAIN, NEST, NEST2, POPUP, POPOVER) - the backend sorts nothing
    //       "VIEWS": {
    //         "MAIN":    { "XML": "<mvc:View .../>", "OPT": { "transition": "slide" } },
    //         "POPOVER": { "XML": "<Popover/>", "OPT": { "openById": "btn" } },
    //         "POPUP":   { "DESTROY": true }
    //       },
    //       // the URL intent, the options of Router.sync - only when the
    //       // roundtrip carries one; View1 syncs the URL once per response
    //       // either way
    //       "NAV": { "setNavRouting": "KEEP" },
    //       // what the app queued, run last, once the DOM exists
    //       "ACTIONS": [["SET_FOCUS","id1"]]
    //     },
    //     "MODEL": { "NAME": ..., ... }    // full JSON view model, becomes
    //   }                                  // the view's binding model. Absent
    //                                      // when nothing bound changed.
    //
    // After server opt-in, X-Abap2UI5-Patch offers the live MAIN
    // model for S_FRONT.ID. Only then may MODEL be replaced by
    // MODEL_PATCH: { BASE_ID, SET: { ...complete top-level values } }.
    // An old server never advertises support. An old client never makes one.
    //
    // Until protocol 3 VIEWS and NAV travelled as a second action list,
    // S_ACTION.T_SYSTEM (["VIEW_SLOTS","display","MAIN",...],
    // ["ROUTER","sync",{...}]), next to the app's list S_ACTION.T_CUSTOM.
    //
    // Inspect live payloads via the developer tools (Ctrl+F12): "Request"
    // and "Response".
    return {
      // The wire version this build speaks, compared against the PROTOCOL the
      // backend stamps on every response (z2ui5_if_ui5_types=>c_protocol).
      // Raise BOTH in the change that breaks the wire - they ship together,
      // and the number exists for the pairings where they do not.
      PROTOCOL: 3,

      // The per-component request bookkeeping is `ctx.server`:
      //   requestSeq  monotonic id stamped on every dispatched request (see
      //               readHttp). It lets a response tell whether a newer
      //               request has since gone out, so only the newest result
      //               is committed and stale ones are dropped - a
      //               Back/Forward restore and reset( )'s teardown bump both
      //               land here
      //   restoreSeq  the stamp of the last Back/Forward restore. A response
      //               a restore superseded still runs its follow-up actions
      //               (View1), but a timer it arms there would tick its old
      //               event into the app the restore brings up - the restore
      //               cancelled the timers when it went out, before those
      //               actions ran - so View1 cancels them again after them
      //   inflight    the requests still in flight, each with its abort
      //               and its timeout (_openRequest). A newly dispatched
      //               request aborts them all - it supersedes them, so
      //               there is no point letting the backend finish work
      //               whose response would be dropped
      //   viewBuild   chain that serializes the displays under a FIXED id -
      //               the MAIN rebuild and the two fragment slots (see
      //               actions/Slots.chainBuild): XMLView.create and
      //               Fragment.load({ id }) claim the id synchronously, so
      //               two overlapping builds would throw "duplicate id"
      //   csrfToken   the X-CSRF-Token a token layer in front of the backend
      //               (an SAP approuter, a Gateway) handed out, sent with
      //               every POST. Empty until a layer asks for one - most
      //               systems have none, and never do (see readHttp)

      endSession(ctx) {
        if (!Lib.isValidContextId(ctx.state.contextId)) return;
        // Best-effort notify the backend that the session ends. Errors are
        // intentionally swallowed: the browser tab is closing anyway.
        fetch(ctx.state.url, {
          method: "HEAD",
          keepalive: true,
          headers: {
            "sap-terminate": "session",
            "sap-contextid": ctx.state.contextId,
            "sap-contextid-accept": "header",
          },
        }).catch(() => {});
        ctx.state.contextId = null;
      },

      // Drop the request bookkeeping on a component teardown. Both fields
      // used to be module-scoped, so on an FLP re-launch they outlived the
      // component that started them:
      //   inflight - the old fetch resolves into the NEW session. isStale( )
      //     does not catch it, because the sequence was module state too and
      //     no newer request has gone out yet, so the response is adopted:
      //     its sap-contextid becomes the new session's, then
      //     responseSuccess reaches for the MAIN controller, finds null, and
      //     the app that just started shows the fatal "App Terminated"
      //     overlay.
      //   viewBuild - a queued rebuild continuation calls removeAllPages( )
      //     on an oApp the teardown has since cleared. It is not dropped,
      //     though - see the reset below.
      // The context is per component now, so the next launch cannot inherit
      // either - the teardown still bumps and aborts, for a continuation of
      // THIS context that is still awaiting.
      reset(ctx) {
        // stale FIRST, abort second: the aborted fetch rejects with an
        // AbortError that lands in readHttp's catch, and only a sequence the
        // request no longer holds makes isStale( ) swallow it there. Without
        // the bump the teardown's own abort was reported as a client-side
        // timeout - BusyIndicator.hide( ) over the next app, isBusy false on
        // the state just rebuilt, and the fatal "No backend response within
        // N seconds" dialog with a Retry that re-sent the dead session's body
        ctx.server.requestSeq += 1;
        this._abortInflight(ctx);
        // The build chain is KEPT, not dropped: a MAIN build already past
        // its supersession check (actions/Slots, displayView) is still
        // awaiting its libraries or XMLView.create, and an in-place restart
        // (Component._restartApp) keeps the context - a null here let the
        // restarted app's first build start beside it, and the stale build
        // landed over the restarted app. Chained, the next build waits for
        // it, and displayView discards it (the MAIN controller it was built
        // for is gone). The queued builds behind it read the bumped
        // sequence and skip; a rejection never blocks the chain.
        //
        // ... but not for ever: a build that never settles (a library
        // load or an XMLView.create that hangs) held the chain, and with it
        // the restarted app's first build - Restart, the overlay's way out
        // of exactly such a state, showed nothing at all. The wait is raced
        // against RESET_BUILD_WAIT_MS and logged when it gives up; the
        // stale build's result is still discarded when it does land
        // (displayView's controller check), it only no longer blocks.
        ctx.server.viewBuild = keepBuildChain(ctx.server.viewBuild);
        // a keystroke a check_queue_last wire kept for the app being torn
        // down must never be dispatched into the next one - nor a click
        // held back by a timer tick, nor an event fired while a view was
        // being built
        Lib.dropQueuedEvents(ctx.state);
        // ... nor a repeating timer of it (actions/ViewOps)
        ctx.state.timerRepeat = null;
        // the error overlay's record is the same kind of survivor - the
        // last error dump stays referenced across the teardown otherwise
        ErrorView.reset(ctx);
      },

      // Restore the app state a matched hash route points at. Wired into
      // core/Router by Component.js and called when the browser Back/Forward
      // buttons (or a manual URL edit / bookmark) select a different route.
      // An empty body (no ID) makes the backend take the first-start path,
      // with the target class + draft the request names as its ROUTE
      // (roundtrip below, Router.startRoute).
      restoreFromRoute(ctx) {
        // Not under the fatal overlay: a Back/Forward (or a hash a host
        // wrote) would send a roundtrip behind it and answer with a second
        // overlay or a screen the user cannot reach - the overlay's own
        // Retry / Restart are the way out (responseError, state.terminated)
        if (ctx.state.terminated) return;
        // Participate in the normal busy protocol: without it the app looks
        // idle during the restore, and an ordinary click would dispatch a
        // request that aborts the Back/Forward navigation without any
        // feedback. _processAfterRendering / responseError clear it again.
        ctx.state.isBusy = true;
        // no tick: a click that meets the restore is dropped as before
        ctx.state.tickInFlight = false;
        showBusy(ctx, 0);
        // A restore is a new roundtrip like any other, so the timers armed by
        // the screen being left go with it (View1.eB does the same before its
        // dispatch) - a poll armed one Back ago otherwise kept ticking its
        // old event into the app the restore just brought up.
        Lib.cancelPendingTimers(ctx);
        // ... a repeating one included: it is not armed again after the
        // restore's response (actions/ViewOps resumeRepeatTimer) - the
        // restored screen arms its own
        ctx.state.timerRepeat = null;
        // ... and so does the event a check_queue_last wire kept for the
        // screen being left: it was typed into a view the restore replaces,
        // and dispatching it after the restore's response would send the
        // old app's event under the restored draft id (reset( ) and
        // responseError drop it for the same reason)
        Lib.dropQueuedEvents(ctx.state);
        this.roundtrip(ctx, {});
        // readHttp stamped the restore synchronously, before its first await
        ctx.server.restoreSeq = ctx.server.requestSeq;
      },

      roundtrip(ctx, oBody = {}) {
        const state = ctx.state;

        // Keep the shared record in sync (developer tools "Request",
        // app hooks); the parameter stays the working object. Calls without
        // a body (initial roundtrip, route changes) start from scratch.
        state.oBody = oBody;

        // Pick the first event argument (event name) safely.
        const eventName = oBody.ARGUMENTS?.[0]?.[0];

        const oConfig = state.oConfig;
        // the session-constant block travels once per page load and the
        // live device fields only when they changed (core/Session.js);
        // focus and scroll are per roundtrip by nature (core/ScrollFocus.js)
        const config = {
          ...Session.config(ctx, oConfig, oBody.ID),
          S_FOCUS: ScrollFocus.getFocusInfo(ctx),
          S_SCROLL: ScrollFocus.getScrollInfo(ctx),
        };
        oBody.S_FRONT = {
          ID: oBody.ID,
          EVENT: eventName,
          // the hash is NOT session-constant - it carries the live routing
          // state (route restore, app-state bookmarks) on every request.
          // Not on a host's page: the hash is the host's route there, and
          // one that reads like "#/app/<CLASS>" would start that class
          // instead of the app the host asked for. On a page handed to the
          // app (state.ownsPage) a route in it is the app's own: a reload
          // restores it
          HASH: state.ownsPage ? window.location.hash : "",
        };
        const sFront = oBody.S_FRONT;
        // a START_TIMER tick (View1.eB) - the backend may answer it with
        // the draft it continued when the app changed nothing
        if (oBody.TIMER) sFront.TIMER = true;
        delete oBody.TIMER;
        // A request that names no draft starts an app, and what the hash
        // asks it to restore - a route's class and draft, the draft of an
        // app-state link - travels PARSED, as ROUTE: the router is the one
        // reader of the hash's structure (core/Router.js startRoute), the
        // backend takes the three values as they are. The raw HASH above
        // still travels with every request - an app reads it
        // (client->get( )-s_config-hash). No ROUTE when the hash names none.
        if (!oBody.ID) {
          const route = ctx.router?.startRoute?.();
          // a draft this page already failed to start from (readHttp) is
          // not asked for again: the route's class starts fresh. Without
          // it a draft that exists but no longer restores (the app class
          // changed its layout) answered the overlay's Restart - which
          // re-reads the same hash - with the same error, for as long as
          // the draft lived
          if (route?.DRAFT && route.DRAFT === ctx.router?.failedDraft) {
            delete route.DRAFT;
          }
          if (route) sFront.ROUTE = route;
        }
        // an all-empty CONFIG is left off entirely
        if (Object.values(config).some((v) => v !== undefined)) {
          sFront.CONFIG = config;
        }

        // The previous roundtrip's duration as this browser measured it
        // (readHttp), for the backend's roundtrip monitor
        // (z2ui5_if_ui5_monitor) - left off until one was measured.
        if (state.lastRoundtripMs) {
          sFront.MS_CLIENT_PREV = state.lastRoundtripMs;
        }

        // The page location travels on its own session cadence - the latch
        // lives with the rest of the once-per-page-load state in
        // core/Session.js. An event roundtrip gets null, and Object.assign
        // with null adds nothing.
        //
        // Not on a host's page, for the reason HASH is not: ORIGIN,
        // PATHNAME and SEARCH describe the page, and the page is the host's.
        // The backend reads the start app (?app_start=) and the app's start
        // parameters (client->get_start_param) out of SEARCH and derives
        // check_launchpad_active from PATHNAME/SEARCH, so the host's query
        // would reach the app as its own - the parameters of the host are
        // not its area's (core/Embed.js withHostStart says the same). The
        // app gets its class and parameters from the component data
        // (startupParameters) instead. On a page handed to the app
        // (state.ownsPage) the location is the app's again and travels as
        // before. The backend has always accepted a request without the
        // three (z2ui5_cl_ui5_handler=>session_merge).
        if (state.ownsPage) {
          Object.assign(sFront, Session.location(ctx, oBody.ID));
        }

        // The first argument was the event name (already stored as EVENT),
        // the remaining entries are the actual event arguments.
        if (oBody.ARGUMENTS) oBody.ARGUMENTS.shift();
        sFront.T_EVENT_ARG = oBody.ARGUMENTS;

        delete oBody.ID;
        delete oBody.ARGUMENTS;

        // Remove empty / undefined fields so the backend request stays small
        // and these keys are not present in the JSON sent over the wire.
        if (!sFront.T_EVENT_ARG?.length) delete sFront.T_EVENT_ARG;
        if (sFront.SEARCH === "") delete sFront.SEARCH;
        if (!sFront.HASH) delete sFront.HASH;
        if (!oBody.MODEL) delete oBody.MODEL;

        // the session block's confirmation token rides with THIS request -
        // a retry re-sends the same body and confirms the same token
        this.readHttp(ctx, oBody, Session.takePending(ctx));
      },

      // The abort of ONE request: one AbortController, whose signal guards
      // everything the request awaits - the POST, a CSRF token fetch and
      // the re-send behind it, the body reads - and the two things that
      // fire it. The timer below is the client-side timeout; a request
      // that supersedes this one, or the component's teardown, is the
      // other (_abortInflight). `timedOut` tells them apart, which the
      // rejection cannot - both arrive as the same AbortError: a timeout
      // is reported with a Retry, a superseded request is silent (isStale
      // in readHttp). close( ) is the request settling, whatever came of
      // it, and releases the timer.
      //
      // Until 2026-11 this was three code paths for the one job:
      // AbortSignal.timeout and AbortSignal.any where the browser has them
      // (2022 / 2024), a manual controller with forwarding listeners where
      // not - so which one ran depended on the browser, the two reported
      // the timeout under different error names, and with
      // AbortSignal.timeout nothing could release the timer: every
      // finished request left one behind for ten minutes. AbortController
      // and setTimeout are in every browser this frontend runs in.
      _openRequest(ctx, ms) {
        const controller = new AbortController();
        const request = {
          signal: controller.signal,
          timedOut: false,
          abort: () => controller.abort(),
        };
        const timer = setTimeout(() => {
          request.timedOut = true;
          controller.abort();
        }, ms);
        request.close = () => {
          clearTimeout(timer);
          ctx.server.inflight.delete(request);
        };
        ctx.server.inflight.add(request);
        return request;
      },

      // Abort every still-in-flight request. Called when a newer request is
      // dispatched: the older fetches reject with AbortError, which the
      // isStale guard in readHttp's catch swallows silently. Closed first -
      // a request nobody waits for any more has no timeout left to report,
      // and its timer must not stay behind when its fetch never settles.
      _abortInflight(ctx) {
        // a copy: close( ) takes the request out of the set
        for (const request of [...ctx.server.inflight]) {
          request.close();
          request.abort();
        }
      },

      // Never use a dialog's independent edits as a baseline for MAIN.
      // Check again when the response arrives, before acknowledging edits.
      _patchModel(ctx, id, app) {
        const model = ctx.state.oSentModel;
        if (!id || !app || model?._z2ui5ModelBase !== id) return;
        if (ctx.state.oResponse?.ID !== id || ctx.state.oResponse.APP !== app)
          return;
        if (
          ViewSlots.getViewApp(ctx, "MAIN") !== app ||
          ViewSlots.getView(ctx, "POPUP") ||
          ViewSlots.getView(ctx, "POPOVER")
        )
          return;
        if (ViewSlots.trackedModel(ViewSlots.getView(ctx, "MAIN")) === model)
          return model;
      },

      // The usual slot update still owns pending edits, size limits and
      // UI5 binding notifications. A shallow root copy retains unchanged
      // tables and replaces every SET member in full, including nulls.
      _responseModel(ctx, request, response, plan) {
        const patch = response.MODEL_PATCH;
        if (patch === undefined) return response.MODEL;
        const id = request.id;
        const front = response.S_FRONT;
        const model = this._patchModel(ctx, id, front.APP);
        if (
          !model ||
          !request.patch ||
          patch?.BASE_ID !== id ||
          !front.ID ||
          front.VIEWS ||
          front.NAV ||
          response.MODEL !== undefined ||
          !patch.SET ||
          typeof patch.SET !== "object" ||
          Array.isArray(patch.SET)
        ) {
          throw new Error(
            "Invalid MODEL_PATCH or stale model base. Restart the app to reload its model.",
          );
        }
        const next = { ...model.getData(), ...patch.SET };
        // Stage sparse writes until the winning response reaches MAIN.
        // List bindings need a fresh array for their change detection.
        if (
          plan &&
          !model._z2ui5ChangedPaths?.size &&
          !front.ACTIONS &&
          typeof model.getBindings === "function"
        ) {
          plan.tables = [];
          plan.roots = Object.keys(patch.SET);
        }
        if (patch.CELLS !== undefined) {
          if (
            request.patch !== "cells" ||
            !patch.CELLS ||
            typeof patch.CELLS !== "object" ||
            Array.isArray(patch.CELLS)
          )
            throw new Error("Invalid MODEL_PATCH.CELLS");
          for (const [name, delta] of Object.entries(patch.CELLS)) {
            if (Object.prototype.hasOwnProperty.call(patch.SET, name))
              throw new Error("Conflicting MODEL_PATCH roots");
            next[name] = this._patchTable(
              next[name],
              delta,
              plan?.tables,
              name,
            );
          }
        }
        return next;
      },

      // Stage each touched row once. A later invalid tuple
      // must leave the entire live model and its pending edits untouched.
      _patchTable(rows, delta, tables, name) {
        if (
          !Array.isArray(rows) ||
          rows.length !== delta?.LENGTH ||
          !Array.isArray(delta.SET) ||
          !delta.SET.length
        )
          throw new Error("Invalid MODEL_PATCH table");
        const next = tables ? rows : rows.slice();
        const edits = new Map();
        for (const cell of delta.SET) {
          if (!Array.isArray(cell) || cell.length !== 3)
            throw new Error("Invalid MODEL_PATCH tuple");
          const [index, column, value] = cell;
          const row = rows[index];
          if (
            !Number.isInteger(index) ||
            index < 0 ||
            index >= rows.length ||
            !row ||
            typeof row !== "object" ||
            Array.isArray(row) ||
            typeof column !== "string" ||
            !Object.prototype.hasOwnProperty.call(row, column) ||
            (value !== null && typeof value === "object")
          )
            throw new Error("Invalid MODEL_PATCH cell");
          if (!edits.has(index)) edits.set(index, { ...row });
          edits.get(index)[column] = value;
        }
        if (tables) tables.push({ name, edits, cells: delta.SET });
        else for (const [index, row] of edits) next[index] = row;
        return next;
      },

      async readHttp(ctx, oBody, sessionCarried) {
        // A network blip or a gateway answering for an unreachable backend
        // (502/503) may mean the request never reached the server, so the
        // error overlay offers a retry that re-sends the exact same request
        // body instead of forcing a full app restart. Not after a 504 or
        // the client timeout (reportTimeout): there the backend very likely
        // got the request and may still commit it, and a Retry re-sends the
        // draft the event started from - the backend has no way to tell the
        // second run from the first, so a posting would be posted twice.
        // Re-arm the busy state first - responseError cleared it, and an
        // unguarded click during the retry would abort it silently.
        // The browser-navigation marks this request goes out under
        // (Router.onHashChanged sets them before a restore): a Retry
        // re-sends THIS request, so it gets these back - a Back/Forward
        // under the overlay must not leave marks a restore never consumed
        // (the Retry's render would take itself for that restore and leave
        // the URL on the entry Back went to), and a retried restore keeps
        // its own.
        const navMarks = {
          fromHash: ctx.state.navFromHash,
          direction: ctx.state.navDirection,
        };
        const oRetry = {
          onRetry: () => {
            // One shot. The closure travels on ctx.state.lastError (ErrorView
            // records it there for the developer tools' Error view), which
            // outlives the overlay: pressed a second time - the popup's
            // Retry and then the devtools' one, or the devtools' one after
            // the retried roundtrip came back fine - it re-sent the OLD body
            // with the OLD draft id, and the backend ran the event twice.
            // A retry that fails again records a new closure (a new
            // readHttp, a new oRetry), so nothing is lost by refusing here.
            if (oRetry.used) return;
            // a component that ended in the meantime has no request to
            // repeat: its state was rebuilt (state.url is null), and a retry
            // would POST the old body to ".../null"
            if (!ctx.alive) return;
            oRetry.used = true;
            if (ctx.state.lastError?.onRetry === oRetry.onRetry) {
              ctx.state.lastError.onRetry = null;
            }
            // the overlay's own way back: the app is live again
            // (responseError set the flag)
            ctx.state.terminated = false;
            ctx.state.navFromHash = navMarks.fromHash;
            ctx.state.navDirection = navMarks.direction;
            ctx.state.isBusy = true;
            showBusy(ctx, 0);
            // the repeating timer the overlay ended (responseError) goes on
            // with the retried roundtrip: it re-sends the same draft id, and
            // the backend does not send a running timer again
            // (z2ui5_cl_ui5_handler=>main_end_timer), so without it a poll
            // was lost after every successful Retry. Armed again once the
            // response is applied, as after any roundtrip; a response of
            // another app drops it (View1)
            if (oRetry.timerRepeat) {
              ctx.state.timerRepeat = oRetry.timerRepeat;
              oRetry.timerRepeat = null;
            }
            this.readHttp(ctx, oBody, sessionCarried);
          },
          // set by responseError: the repeating timer it ended
          timerRepeat: null,
          // set by the first onRetry call - see there
          used: false,
        };
        // The timeout covers the body reads as well as the fetch: once it
        // fires, response.text( ) / .json( ) reject with the abort too, and
        // their catches below would report "Invalid JSON response" or "could
        // not read error body" - no word of a timeout. So each of them asks
        // the request whether it timed out first and reports it the same way
        // as the fetch's own catch. Without a Retry: after this long the
        // backend has the request and may well have run it (see oRetry).
        const reportTimeout = () =>
          this.responseError(
            ctx,
            `No backend response within ${REQUEST_TIMEOUT_MS / 1000} seconds - request aborted. ${MAY_HAVE_RUN}`,
          );

        // Stamp this request and treat its response as stale once a newer
        // request has been dispatched: only the newest may commit its result,
        // so a slow older response never overwrites a newer view, caret or
        // session id. The busy guard keeps one roundtrip in flight at a time,
        // so the stamp earns its keep on the paths that bypass it - a
        // Back/Forward restore, and reset( ), which bumps the sequence on a
        // teardown so the old session's response is not adopted by the new
        // one. The check is repeated before every state mutation because the
        // body reads below (text/json) each yield the event loop, giving a
        // newer request the chance to supersede this one mid-parse.
        const seq = ++ctx.server.requestSeq;
        const isStale = () => seq !== ctx.server.requestSeq;

        // Cancel any request still in flight - this one supersedes them.
        this._abortInflight(ctx);
        // when the body went out - see lastRoundtripMs below
        let sentAt;
        // The body is serialized BEFORE the network try below, whose catch
        // reads every failure as the network's: an event argument that is no
        // plain data - `$event`, a binding context, any object holding a
        // control - makes JSON.stringify throw on its circular graph, and
        // that TypeError used to be reported as "Network error: Converting
        // circular structure to JSON" with a Retry that re-sent the same
        // unserializable body and failed the same way, forever. Nothing went
        // out, so there is nothing to retry: the wire is what to fix.
        // Keep the offer local to this POST, including its CSRF retry.
        // Protocol 3 closes the JSON request to additional properties.
        const id = oBody.S_FRONT?.ID;
        const previous = ctx.state.oResponse;
        const patch =
          previous?._patchSupport && this._patchModel(ctx, id, previous.APP)
            ? "cells"
            : undefined;
        let body;
        try {
          body = JSON.stringify({ value: oBody });
        } catch (e) {
          this.responseError(
            ctx,
            `The request could not be serialized - an event argument is no plain data (${e.message})`,
          );
          return;
        }
        // This request's own abort, so a later one can cancel it, and its
        // timeout (_openRequest) - opened only now: a body that never goes
        // out has nothing to abort and nothing to wait for.
        const request = this._openRequest(ctx, REQUEST_TIMEOUT_MS);
        const { signal } = request;
        try {
          // Step 1: send the request.
          let response;
          try {
            // one shared measure, not recorder code: whoever wants the
            // request size (the devtools recorder does) reads it here
            // instead of serializing the body a second time - in bytes, as
            // the response size next to it is. Lazy: the count is a full
            // copy of the body (Lib.byteLength), paid only when something
            // asks - the recorder, once this roundtrip has rendered, so
            // not here between the event and the POST, and not at all for
            // a request that never gets that far (Lib.lazyByteLength)
            ctx.state.lastRequestBytes = Lib.lazyByteLength(body);
            sentAt = Date.now();
            response = await this._post(ctx, body, signal, patch);
            // A CSRF token layer in front of the backend - an SAP approuter
            // route with csrfProtection, a Gateway - refused the request for
            // want of a token: fetch one and send the same body once more,
            // the handshake UI5's OData models do. Nothing is fetched before
            // a layer asks, so a system without one never sees an extra
            // request, and the body goes out again at most once, so a token
            // the layer keeps refusing ends in the error overlay below
            // instead of a loop. Sending it again is safe: the layer refuses
            // BEFORE it forwards anything, the backend never saw the first
            // attempt. Same stamp, same signal - it is still this request.
            if (
              this._csrfTokenRequired(response) &&
              (await this._fetchCsrfToken(ctx, signal)) &&
              !isStale()
            ) {
              response = await this._post(ctx, body, signal, patch);
            }
          } catch (e) {
            // A superseded request that fails is not the user's concern - the
            // newer request owns the outcome, so swallow it without an overlay.
            if (isStale()) return;
            // asked of the request, not of the error's name: an abort that
            // is neither this timeout nor a supersede (a stale one returned
            // above) is the browser's own - a page being left - and reads
            // as the network failure it is
            if (request.timedOut) {
              reportTimeout();
            } else {
              // fetch rejects with a TypeError when no answer could be read
              // at all ("Failed to fetch", "NetworkError when attempting to
              // fetch resource.", "Load failed" - one per browser), and the
              // browser deliberately says no more than that: a CORS refusal
              // and a redirect to a logon page on another origin look the
              // same from here. Name the usual causes, so the user has
              // something to check before pressing Retry.
              const hint =
                e.name === "TypeError"
                  ? " - the backend could not be reached. Common causes: an expired " +
                    "logon session redirecting to another origin (SSO), a CORS rule, " +
                    "or the backend being offline."
                  : "";
              // what a user without the details is told instead
              // (ErrorView.plainText), and the icon that says it without a
              // word
              oRetry.summary =
                "No connection to the server. Check the network and retry.";
              oRetry.icon = "sap-icon://disconnected";
              this.responseError(
                ctx,
                `Network error: ${e.message}${hint}`,
                undefined,
                oRetry,
              );
            }
            return;
          }
          // A newer request went out while this one was in flight - drop it
          // whole: no session id adoption, no error overlay, no render.
          if (isStale()) return;
          // Keep the last valid session id; a response without the header
          // (returns null) must not wipe an established session.
          const contextId = response.headers.get("sap-contextid");
          if (Lib.isValidContextId(contextId)) {
            ctx.state.contextId = contextId;
          }

          // Step 2: if the HTTP status is not 2xx, treat the body as error
          // text.
          if (!response.ok) {
            let text;
            try {
              text = await response.text();
            } catch {
              if (isStale()) return;
              if (request.timedOut) {
                reportTimeout();
                return;
              }
              text = `HTTP ${response.status}: could not read error body`;
            }
            if (isStale()) return;
            // An empty error body would render an empty overlay - fall back
            // to the status code so the user sees at least what failed.
            // A 502/503 is the gateway or the dispatcher answering for a
            // backend that did not - a restart or a queue that is full - and
            // the request may well not have reached it, which is the case
            // Retry exists for. A 504 is the gateway giving up on a backend
            // that HAS the request: the work process runs on and commits, so
            // no Retry (see oRetry) and a word on why. A 500 is the backend
            // itself (a dump), and re-sending the same body would only dump
            // again.
            const status = response.status;
            const fallback = `HTTP ${status}`;
            // an app start that asked for a route's draft and failed: the
            // next start of this page (the overlay's Restart) leaves that
            // draft out (roundtrip). On ctx.router, which a restart keeps.
            // The app-start test reads S_FRONT.ID: roundtrip deleted
            // oBody.ID before the request went out, so `!oBody.ID` was
            // true for every request, an event roundtrip's included.
            // Only for an answer that says the start ITSELF failed - a 4xx
            // or the backend's own 500 (a dump while restoring). A 502, 503
            // or 504 is the gateway or the dispatcher, transient and not
            // about the draft: marked, the Retry or Restart after a backend
            // restart started the route's class fresh and the draft the
            // link stood for was lost for good.
            const draftFailed =
              (status >= 400 && status < 500) || status === 500;
            if (
              draftFailed &&
              !oBody.S_FRONT?.ID &&
              oBody.S_FRONT?.ROUTE?.DRAFT &&
              ctx.router
            ) {
              ctx.router.failedDraft = oBody.S_FRONT.ROUTE.DRAFT;
            }
            if (status === 410) {
              // the summary is what stays of it when the user exit hides the
              // error details (ErrorView.plainText)
              this.responseError(ctx, SESSION_EXPIRED, undefined, {
                summary: SESSION_EXPIRED,
              });
              return;
            }
            this.responseError(
              ctx,
              status === 504
                ? `${text || fallback} - ${MAY_HAVE_RUN}`
                : text || fallback,
              undefined,
              status === 502 || status === 503 ? oRetry : undefined,
            );
            return;
          }

          // Step 3: parse the JSON body.
          let responseData;
          try {
            responseData = await response.json();
          } catch (e) {
            if (isStale()) return;
            if (request.timedOut) {
              reportTimeout();
              return;
            }
            // A 2xx HTML page where the JSON belongs is no broken backend but
            // somebody else answering: a logon page after the session expired
            // (the ICF form logon, an SSO layer), a proxy's or portal's own
            // page. The parser's "Unexpected token '<'" told the user nothing
            // they could act on.
            const type = response.headers.get("content-type") || "";
            if (type.toLowerCase().includes("text/html")) {
              this.responseError(
                ctx,
                "The server answered with an HTML page instead of the app's data - " +
                  "usually a logon page after the session expired, or the page of a " +
                  "proxy in between. Restart the app, logging on again if asked.",
              );
              return;
            }
            this.responseError(ctx, `Invalid JSON response: ${e.message}`);
            return;
          }
          // Last check before committing: a newer request may have arrived
          // while the body was being parsed.
          if (isStale()) return;
          // Valid JSON, but not an abap2UI5 answer: something else owns the
          // URL - another service on the same ICF path, a proxy or gateway
          // route answering with its own JSON. Say where to look.
          if (!responseData?.S_FRONT) {
            this.responseError(
              ctx,
              "Invalid response: missing S_FRONT - the URL probably does not reach " +
                "the abap2UI5 handler. Check that the ICF service (or route) of this " +
                "page calls z2ui5_cl_ui5_http_handler.",
            );
            return;
          }
          // The wire this build speaks. The backend stamps its own into every
          // response (z2ui5_if_ui5_types=>c_protocol); a mismatch means the two
          // halves were not shipped together and the rest of this handler would
          // read keys the other side does not write - which renders an empty
          // page and reports nothing. Say so instead.
          //
          // A response WITHOUT the field is a backend older than the field
          // itself and is let through: it cannot be told apart from one that is
          // merely older, and refusing it would break every pairing that works
          // today. Only a number that is present and different is a mismatch.
          if (
            responseData.S_FRONT.PROTOCOL !== undefined &&
            responseData.S_FRONT.PROTOCOL !== this.PROTOCOL
          ) {
            this.responseError(
              ctx,
              "Protocol mismatch: this frontend speaks " +
                this.PROTOCOL +
                ", the backend answered " +
                responseData.S_FRONT.PROTOCOL +
                ". Update whichever of the two is older - they ship together.",
            );
            return;
          }

          // What the exit says about error details, for the next error
          // dialog (core/ErrorView.js). Every response answers it anew - a
          // missing key is "show" - so a switch in the exit takes effect
          // with the next roundtrip.
          ctx.state.errorDetailsHidden =
            responseData.S_FRONT.HIDE_ERROR_DETAILS === true;

          // A malformed patch must not acknowledge edits or replay an
          // event that the backend may already have executed.
          let modelData;
          const plan = {};
          try {
            modelData = this._responseModel(
              ctx,
              { id, patch },
              responseData,
              plan,
            );
          } catch (error) {
            this.responseError(ctx, error.message);
            return;
          }
          // Step 4: hand the parsed response to the success handler.
          ctx.state.responseData = responseData;
          // This request won, so the session block / live device values it
          // carried have reached the backend - only now do the send latches
          // advance (core/Session.js). A dropped request re-sends instead.
          Session.confirmSent(ctx, sessionCarried);
          // The duration of this roundtrip as the browser saw it - from the
          // POST to the parsed response: the network and the backend, not
          // the rendering that follows. The NEXT request carries it to the
          // backend (MS_CLIENT_PREV, see roundtrip), whose roundtrip monitor
          // cannot measure what happens outside the server. A retried request
          // is measured from its last attempt.
          ctx.state.lastRoundtripMs = Date.now() - sentAt;
          // This request won (it passed the stale guard above), so the edits
          // it carried have reached the backend - clear exactly the model it
          // shipped. A stale response returns before this point and clears
          // nothing, so a slower older response can never wipe newer edits;
          // and edits made in a different model stay pending for their own
          // roundtrip.
          // A no-op can advance the draft without a push. After an edit
          // without a server echo wait for the next full model instead.
          if (
            modelData === undefined &&
            patch &&
            !oBody.MODEL &&
            !responseData.S_FRONT.VIEWS &&
            !responseData.S_FRONT.NAV
          ) {
            const base = this._patchModel(
              ctx,
              oBody.S_FRONT.ID,
              responseData.S_FRONT.APP,
            );
            if (base) base._z2ui5ModelBase = responseData.S_FRONT.ID;
          }
          this._clearSentPaths(ctx.state.oSentModel);
          ctx.state.oSentModel = null;
          this.responseSuccess(
            ctx,
            {
              ID: responseData.S_FRONT.ID,
              // what the slots show after this roundtrip, where the URL
              // stands, and what the app asked the frontend to do - the
              // three sections of S_FRONT (see the wire format above)
              VIEWS: responseData.S_FRONT.VIEWS,
              NAV: responseData.S_FRONT.NAV,
              ACTIONS: responseData.S_FRONT.ACTIONS,
              // A response whose model did not change carries no MODEL key
              // at all; every consumer downstream sees the empty object it
              // used to be sent explicitly.
              OVIEWMODEL: modelData ?? {},
              _patchSupport:
                response.headers.get("x-abap2ui5-patch") === "cells",
              _patchPlan: plan.tables ? plan : undefined,
              // A MODEL key in the response IS the model push: View1 pushes
              // it into every open model-owning slot after the system
              // actions ran - no updateModel action travels for it.
              MODELPRESENT: modelData !== undefined,
              // Class name of the rendered app - used by the hash router to
              // keep the URL route "#/app/<CLASS>" in sync (View1).
              APP: responseData.S_FRONT.APP,
              // What stands for this record wherever something has to
              // remember WHICH response it came from: a slot its view was
              // built by (ViewSlots.setView), a model built from its data
              // (actions/Slots createViewModel), an event kept while it
              // was processed (View1.eB). All of them only ever compare,
              // and they used to keep the record itself for it - the whole
              // model and every view XML of the response, reachable for as
              // long as the view lived, although the model is replaced by
              // the next push. An object of its own, compared by identity;
              // the request stamp inside is for whoever reads a state dump.
              TOKEN: Object.freeze({ seq }),
            },
            seq,
          );
        } catch (e) {
          // readHttp is fire-and-forget (roundtrip/onRetry never await it), so
          // anything thrown between the inner try/catches - header handling,
          // session bookkeeping, the success handler - would otherwise reject
          // this promise silently: busy indicator spinning forever, no overlay.
          // A superseded request stays silent; the newer one owns the outcome.
          if (!isStale()) this.responseError(ctx, e);
        } finally {
          // settled, whatever came of it: out of the requests in flight,
          // and the timeout's timer with it
          request.close();
        }
      },

      // One POST of the roundtrip body - split off so the CSRF re-send in
      // readHttp builds its headers the same way.
      _post(ctx, body, signal, patch) {
        // Only forward "sap-contextid" once we actually own a valid
        // session id - otherwise omit the header entirely (never send ""
        // or "undefined"; see isValidContextId).
        const headers = {
          "Content-Type": "application/json",
          "sap-contextid-accept": "header",
        };
        if (patch) headers["X-Abap2UI5-Patch"] = patch;
        if (Lib.isValidContextId(ctx.state.contextId)) {
          headers["sap-contextid"] = ctx.state.contextId;
        }
        // the token a layer in front handed out (see _fetchCsrfToken) - no
        // header at all while none did
        if (ctx.server.csrfToken) {
          headers["X-CSRF-Token"] = ctx.server.csrfToken;
        }
        return fetch(ctx.state.url, {
          method: "POST",
          headers,
          body,
          signal,
        });
      },

      // A token layer's refusal: 403 with "X-CSRF-Token: Required", what an
      // SAP approuter and a Gateway answer a modifying request without a
      // valid token. The framework's own CSRF gate (the Origin check in
      // z2ui5_cl_ui5_http_handler) answers a 403 WITHOUT that header, and
      // that one is final - no token would change its mind.
      _csrfTokenRequired(response) {
        const value = response.headers.get("x-csrf-token") || "";
        return (
          response.status === 403 && value.trim().toLowerCase() === "required"
        );
      },

      // Ask the token layer for a token: HEAD with "X-CSRF-Token: Fetch",
      // the token comes back in the same header, and is sent with every POST
      // from then on (ctx.server.csrfToken). A HEAD because it is the
      // standard fetch, and the layer forwards it to the backend after
      // setting its token - z2ui5_cl_ui5_http_handler ends a stateful
      // session only on the HEAD that carries sap-terminate (endSession),
      // so this one leaves it running. Answers whether a token arrived and
      // never throws: without one, the refusal that asked for it is
      // reported as it is. The token of an earlier fetch is dropped first -
      // the layer just refused it.
      async _fetchCsrfToken(ctx, signal) {
        ctx.server.csrfToken = "";
        try {
          const response = await fetch(ctx.state.url, {
            method: "HEAD",
            headers: { "X-CSRF-Token": "Fetch" },
            signal,
          });
          const token = (response.headers.get("x-csrf-token") || "").trim();
          const lower = token.toLowerCase();
          if (
            response.ok &&
            token &&
            lower !== "required" &&
            lower !== "fetch"
          ) {
            ctx.server.csrfToken = token;
          }
        } catch (e) {
          // an abort - a newer request, or the timeout backstop - is no
          // failure of the fetch itself; anything else is worth a log line
          if (e?.name !== "AbortError") {
            Lib.logError("_fetchCsrfToken: token fetch failed", e);
          }
        }
        return ctx.server.csrfToken !== "";
      },

      // The edits a winning request carried are done with; the ones made
      // WHILE it was in flight are not. View1.eB snapshots the value of every
      // path it ships (_z2ui5SentValues), so a path is cleared only when the
      // model still holds the value that went out: a path first edited during
      // the flight, or re-edited since it was sent (the keystrokes typed under
      // a running liveChange roundtrip - the very edits a check_queue_last
      // wire's queued event has to carry), stays pending and travels with the
      // next roundtrip. Clearing the whole set - what this did before - lost
      // those edits twice over: the delta no longer named them, and the
      // response's model push (actions/Slots updateModel) only re-applies what
      // is pending, so the backend's stale value overwrote the field.
      //
      // NO snapshot means the request shipped NO delta at all: eB writes one
      // whenever (and only when) it builds oBody.MODEL, so an absent map is
      // "this roundtrip carried nothing of this model", not "it carried
      // everything". Clearing the set there lost the very same edits one
      // roundtrip earlier - the model-free roundtrip is the COMMON one (a
      // button press on a screen nothing has been typed into yet, a timer
      // tick, a shortcut, a hash restore), and a Switch flipped or a
      // CheckBox ticked while it was in flight was dropped from the delta
      // and then reverted by the response's own model push.
      _clearSentPaths(oModel) {
        const pending = oModel?._z2ui5ChangedPaths;
        if (!pending) return;
        const sentValues = oModel._z2ui5SentValues;
        oModel._z2ui5SentValues = null;
        if (!sentValues) return;
        // Edits made during the request can dwarf the sent snapshot.
        // Visit the smaller set, checking membership in the other one.
        if (sentValues.size < pending.size) {
          for (const [path, value] of sentValues) {
            if (pending.has(path) && value === oModel.getProperty(path)) {
              pending.delete(path);
            }
          }
          return;
        }
        for (const path of Array.from(pending)) {
          if (
            sentValues.has(path) &&
            sentValues.get(path) === oModel.getProperty(path)
          ) {
            pending.delete(path);
          }
        }
      },

      async responseSuccess(ctx, response, reqSeq) {
        const oController = ViewSlots.getController(ctx, "MAIN");
        try {
          ctx.state.oResponse = response;

          // The backend can send follow-up actions to run after the response.
          // Each entry is a real JSON array ["EVENT", ...args] - pure data,
          // see FrontendAction.runCustom. They are stashed
          // here and executed at the end of _processAfterRendering, i.e. once
          // the (possibly freshly built) view is actually rendered. Running
          // them earlier would break render-dependent actions such as
          // SET_FOCUS on the initial view, where the target control does not
          // exist in the DOM yet.
          // carried on the response record, not on shared state: with
          // parallel responses a single global would let the older render
          // consume the newer response's actions (and lose its own)
          response._pendingActions = response.ACTIONS || null;

          // Nothing slot-specific happens here - the views are applied by
          // _processAfterRendering, which is started unconditionally: the
          // MAIN view's own onAfterRendering used to be what triggered it
          // after a rebuild, and it cannot be, once the rebuild is part of
          // what it does. It stays harmless - _processAfterRendering marks
          // the response as processed before the first view, so the render
          // it causes finds nothing left to do. The request stamp rides
          // along so the display guards compare against THIS response's
          // request, not whatever is newest by the time processing starts.
          // Awaited so a rejection that escapes _processAfterRendering (its
          // own catch handles everything inside the try) still lands in the
          // catch below instead of an unhandled rejection.
          await oController._processAfterRendering(reqSeq);
        } catch (e) {
          hideBusy(ctx);
          ctx.state.isBusy = false;
          Lib.logError("responseSuccess: unexpected error", e);
          this.showRenderError(ctx, e);
        }
      },

      // Route a render/view-load failure to the right overlay: an openui5
      // script-load error gets the SDK hint (_checkSDKcompatibility), every
      // other failure the fatal-error overlay. Shared by the catch above and
      // View1._processAfterRendering's catch - the render phase is where a
      // view actually fails to load a sap.com module, so without this hook
      // there the SDK hint was unreachable (View1 caught the error first and
      // showed only the generic overlay).
      showRenderError(ctx, e, title) {
        const msg = e?.message || "";
        if (msg.includes("openui5") && msg.includes("script load error")) {
          this._checkSDKcompatibility(ctx, e);
        } else {
          this.responseError(ctx, e, title);
        }
      },

      // A view failed to load a sap.com module: when the page runs on
      // openui5 (instead of SAPUI5), tell the user which module is missing
      // so they know to switch SDKs; otherwise show the original error.
      async _checkSDKcompatibility(ctx, err) {
        let gav;
        try {
          const info = await VersionInfo.load();
          gav = info.gav;
        } catch (e) {
          // Could not determine the SDK - never swallow the original failure:
          // fall back to the fatal-error overlay with the underlying error so
          // every error case still surfaces one error popup.
          Lib.logError("_checkSDKcompatibility: VersionInfo.load failed", e);
          this.responseError(ctx, err);
          return;
        }
        if (!gav?.includes("com.sap.ui5")) {
          // UI5 loader errors do not expose a stable module field; fall back
          // to the quoted module path in the message so the hint stays useful
          // instead of printing "module: undefined".
          const moduleMatch = /['"]([\w./-]+)['"]/.exec(err?.message || "");
          const missingModule =
            err?._modules || moduleMatch?.[1] || "the requested module";
          this.responseError(
            ctx,
            `openui5 SDK is loaded, module: ${missingModule} is not available in openui5`,
          );
          return;
        }
        this.responseError(ctx, err);
      },

      // Terminate the roundtrip in an unrecoverable state: clear the busy
      // state and show the fatal-error overlay (core/ErrorView). `response`
      // may be a string or an Error object; `title` overrides the default
      // header text; `oOptions.onRetry` adds a Retry action to the overlay
      // (used for a network failure or a 502/503, where the request may never
      // have reached the server).
      responseError(ctx, response, title, oOptions) {
        hideBusy(ctx);
        ctx.state.isBusy = false;
        // The overlay below ends the app: every further request is the
        // overlay's own Retry / Restart. isBusy is false again (the overlay
        // is modal, nothing should look stuck), so it is this flag that
        // turns the other doors away - a keyboard shortcut, a Back/Forward,
        // a control calling eB on its own (a timer, a websocket message):
        // View1.eB, restoreFromRoute and Router.dispatchAppHashChange ask
        // it. Cleared by the Retry (readHttp's onRetry) and by a restart,
        // which resets the whole app state (AppState.resetApp) or reloads.
        ctx.state.terminated = true;
        // A keystroke a check_queue_last wire kept for the roundtrip that
        // just failed is dropped, not dispatched - it would re-send the
        // failing value under the overlay and answer with a second one.
        Lib.dropQueuedEvents(ctx.state);
        // ... and a repeating timer ends: it would tick roundtrips under the
        // overlay. Only then is the slot cleared here - a one-shot timer is
        // left as it always was (the roundtrip that failed cancelled it when
        // it went out).
        // A Retry re-sends the failed request (readHttp's onRetry) and gets
        // it back - the overlay's other way out restarts the app.
        if (ctx.state.timerRepeat) {
          if (typeof oOptions?.onRetry === "function") {
            oOptions.timerRepeat = ctx.state.timerRepeat;
          }
          ctx.state.timerRepeat = null;
          Lib.cancelPendingTimers(ctx);
        }
        ErrorView.show(ctx, response, title, oOptions);
      },
    };
  },
);
