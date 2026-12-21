// Invisible control that keeps a WebSocket connection to an ABAP Push
// Channel (APC) open and hands every inbound message to the backend: the
// message text lands in the bound `value` property and the
// `received` event triggers the roundtrip that lets the app process it.
// Sending is deliberately NOT part of the control - an app publishes to the
// AMC channel from ABAP, so consuming a push channel needs no app JavaScript.
sap.ui.define(
  [
    "sap/ui/core/Control",
    "z2ui5/core/Lib",
    "z2ui5/core/Context",
    "z2ui5/core/Env",
    "z2ui5/cc/lib",
  ],
  (Control, Lib, Context, Env, CcLib) => {
    "use strict";

    // A roundtrip already in flight makes View1.eB DROP the event (its
    // isBusy guard), so everything the control reports is queued and
    // delivered one item per roundtrip instead of being lost in a burst -
    // the queue waits for the roundtrip to land (Lib.afterRoundtrip, see
    // _scheduleDrain) instead of polling for it. "In flight" is asked of
    // the control's own component (Context.of, state.isBusy); a control in
    // no component is never waiting on one and delivers right away, the
    // same answer Lib.afterRoundtrip gives it.

    // Reconnect policy for a connection the app did not close: exponential
    // backoff starting here, capped there, and after MAX_CONNECT_ATTEMPTS
    // consecutive failed attempts the control stops trying until the app
    // changes the path or switches checkActive off and on again - in the
    // same control or across a rebuilt view (each failure already fired `error`, so the
    // backend heard about every one). Without this, an app that answers the
    // error event with a view-rebuilding roundtrip re-entered _connect on
    // every render - an unbounded reconnect storm against an inactive ICF
    // node. A "failed attempt" is every way the connection can fail to
    // become usable, counted in _countFailure: a constructor that throws, a
    // handshake that never completes, and a socket that was closed again
    // before it proved stable - each of those was its own storm.
    const RECONNECT_BASE_MS = 500;
    const RECONNECT_MAX_MS = 30000;
    const MAX_CONNECT_ATTEMPTS = 5;
    //
    // The budget - { failedAttempts, nextAllowedAt } - is kept per URL in
    // the component's state (state.websocketStates, like the table and tree
    // states of UITableExt and Tree), not on the control: an app answering
    // `error` with a view-rebuilding roundtrip gets a NEW control on every
    // rebuild, and a budget on the instance started over each time - five
    // attempts per roundtrip, the backoff never reached, the storm the
    // give-up exists to stop. nextAllowedAt is the backoff itself: a
    // render (of this control or of its successor) inside it does not
    // connect, it waits for that moment. A control in no component keeps
    // its own record, as before.

    // How long a socket must stay open before it counts as an established
    // connection rather than a failed attempt. A completed handshake alone
    // proves nothing: an APC whose ON_START refuses the connection, and a
    // proxy that drops it, both close the socket again within milliseconds
    // - and while `onopen` reset the counter, every such drop reconnected
    // after the RECONNECT_BASE_MS minimum, with no backoff and no give-up,
    // firing one `error` event per drop for the life of the view.
    // Deliberately NOT RECONNECT_BASE_MS: at 500 ms a refusing endpoint
    // still looks healthy, which is the storm this guards against. Ten
    // seconds is far above any refuse-on-open turnaround and far below the
    // lifetime of a push channel that is actually serving.
    const CONNECT_STABLE_MS = 10000;

    // The queue is bounded like every other buffer in the frontend
    // (Lib.MAX_ERRORS, Console.MAX_ENTRIES, Recorder.MAX_RECORDS): a fast
    // APC channel against a busy backend otherwise grows it without limit,
    // one item drained per roundtrip.
    const MAX_QUEUE = 100;

    // an absolute websocket URL, and the http(s) scheme a relative path
    // is rebased from - compiled once, _resolveUrl runs on every render
    const WS_URL = /^wss?:\/\//i;
    const HTTP_SCHEME = /^http/i;

    const Websocket = Control.extend("z2ui5.cc.Websocket", {
      metadata: {
        properties: {
          // APC path ("/sap/bc/apc/sap/z2ui5_apc_smp_2"), resolved against
          // the current origin; a full ws:// or wss:// URL is taken as is.
          path: {
            type: "string",
            defaultValue: "",
          },
          // Text of the message currently reported to the backend.
          value: {
            type: "string",
            defaultValue: "",
          },
          checkActive: {
            type: "boolean",
            defaultValue: true,
          },
          // false -> close the connection after the first message.
          checkRepeat: {
            type: "boolean",
            defaultValue: true,
          },
        },
        events: {
          received: {
            allowPreventDefault: true,
            parameters: {},
          },
          // Fired when the connection could not be opened or ended without
          // the app asking for it, so a backend can react. `code` is the
          // WebSocket close code ("1006" for a handshake that never
          // completed - inactive ICF node, rejected authentication, unknown
          // APC application) or "CONSTRUCT" when the constructor itself
          // threw. The control never surfaces any UI on its own - handling
          // is delegated entirely to whoever binds this event.
          error: {
            parameters: {
              code: { type: "string" },
              message: { type: "string" },
            },
          },
        },
      },
      init() {
        this._queue = [];
        this._dropped = 0;
      },
      // Every state change (checkActive toggled, path rebound) invalidates
      // the control, so this single hook is where the connection is brought
      // in line with the properties - no setter override needed.
      onAfterRendering() {
        const url = this._resolveUrl();
        // a fresh control (a rebuilt view) has no URL yet: it takes the
        // budget its URL has in the component, it is no new target
        const rebound = this._url !== undefined && url !== this._url;
        if (url !== this._url) {
          if (rebound) this._cancelPending();
          this._disconnect();
          this._doneAfterFirst = false;
        }
        this._url = url;
        // a NEW target gets a fresh set of attempts - the give-up above
        // is about hammering the same dead endpoint
        if (rebound && url) this._resetBudget();
        const active = this.getProperty("checkActive");
        // checkActive switched off is the app taking the channel down on
        // purpose, and switching it on again is the app asking for a new
        // attempt (the ICF node was activated meanwhile) - the give-up is
        // about hammering the same dead endpoint UNASKED, and an explicit
        // deactivate/reactivate always hands back whole attempts. The reset
        // happens at the inactive render, on the URL's record in the
        // component, and not only when this instance sees the switch: an
        // app's "Reconnect" rebuilds the view with checkActive false and
        // then true, so the active render is a FRESH control whose
        // _wasInactive is undefined - checking the instance alone left the
        // give-up in place for good, the record outliving every rebuild.
        // An inactive control never connects, so resetting on every one of
        // its renders opens no storm; the storm the budget stops is a
        // control that stays ACTIVE across rebuilds, which still inherits
        // the give-up (see MAX_CONNECT_ATTEMPTS).
        if (!active && url) this._resetBudget();
        if (active && this._wasInactive) {
          if (url) this._resetBudget();
          this._doneAfterFirst = false;
        }
        this._wasInactive = !active;
        // checkRepeat back on: the app wants to listen again
        if (this.getProperty("checkRepeat")) this._doneAfterFirst = false;
        if (active) {
          this._connect();
        } else {
          this._disconnect();
        }
      },
      exit() {
        this._cancelPending();
        this._disconnect();
      },
      // Pending messages, errors and retries belong to one endpoint.
      // A one-shot socket also disconnects after receiving its message,
      // so disconnect alone must not clear a pending delivery.
      _cancelPending() {
        this._queue.length = 0;
        clearTimeout(this._drainId);
        this._cancelWait?.();
        this._cancelWait = null;
        clearTimeout(this._reconnectId);
      },
      // A path of the system, like the resource roots: rebased on what the
      // endpoint puts in front of one (state.endpointPrefix - the endpoint's
      // origin when it is not the page's, a proxy's prefix). An embedded
      // component talking to a backend on another origin, or behind a
      // proxy prefix, opened the channel on the HOST page's origin and
      // gave up after MAX_CONNECT_ATTEMPTS. Without a prefix it is the
      // page's origin, as before; an absolute ws(s):// URL is left alone.
      _resolveUrl() {
        const path = this.getProperty("path");
        if (!path) return "";
        if (WS_URL.test(path)) return path;
        const prefix = Context.of(this)?.state.endpointPrefix || "";
        const base = HTTP_SCHEME.test(prefix)
          ? prefix
          : window.location.origin + prefix;
        // https -> wss, http -> ws
        const origin = base.replace(HTTP_SCHEME, "ws");
        return path.charAt(0) === "/" ? origin + path : origin + "/" + path;
      },
      // The give-up budget of `url` (see MAX_CONNECT_ATTEMPTS): the record
      // of the component's state, or the control's own in no component.
      _budget(url) {
        const states = Context.of(this)?.state.websocketStates;
        if (!states) {
          if (this._ownBudget?.url !== url) {
            this._ownBudget = { url, failedAttempts: 0, nextAllowedAt: 0 };
          }
          return this._ownBudget;
        }
        if (!states[url]) {
          states[url] = { failedAttempts: 0, nextAllowedAt: 0 };
        }
        return states[url];
      },
      _resetBudget(url = this._url) {
        const budget = this._budget(url);
        budget.failedAttempts = 0;
        budget.nextAllowedAt = 0;
      },
      // `due` is the reconnect timer firing: its moment IS nextAllowedAt,
      // so the wait below is not asked again (a clock that runs behind the
      // timer by a millisecond would otherwise put it off once more)
      _connect(due) {
        if (this._ws || !this._url) return;
        const budget = this._budget(this._url);
        if (budget.failedAttempts >= MAX_CONNECT_ATTEMPTS) return;
        // "close after the first message" (checkRepeat = false) has to hold
        // past the next re-render: every roundtrip runs onAfterRendering,
        // and reconnecting from there turned "once" into "once per
        // roundtrip". A path change or a checkActive/checkRepeat toggle
        // (above) is what asks for the next one
        if (this._doneAfterFirst) return;
        // inside the backoff of an earlier failure - of this control or of
        // the one the rebuilt view replaced: wait for it on a timer of our
        // own (the predecessor's died with it) instead of connecting now
        const wait = budget.nextAllowedAt - Date.now();
        if (!due && wait > 0) {
          this._scheduleConnect(wait);
          return;
        }
        const url = this._url;
        let ws;
        try {
          ws = new WebSocket(url);
        } catch (err) {
          const message = "Cannot open " + url + ": " + (err.message || err);
          Lib.logError("Websocket: " + message, err);
          // A constructor that throws (mixed content on an https page, a
          // "#" in the path) is a failed attempt like a handshake that
          // never completes, and has to count as one. It used to return
          // without touching the counter, so the give-up above could never
          // trigger on this path: onAfterRendering re-entered _connect on
          // EVERY render, and an app answering the `error` event with a
          // view-rebuilding roundtrip looped one roundtrip per render for
          // the life of the view.
          this._countFailure(url);
          this._report({ kind: "error", code: "CONSTRUCT", message });
          return;
        }
        this._ws = ws;
        this._opened = false;
        this._openedAt = 0;
        ws.onopen = () => {
          if (this._ws === ws) {
            this._opened = true;
            // Only WHEN the socket opened is recorded here - the counter is
            // deliberately not reset (see CONNECT_STABLE_MS). It is cleared
            // by the first message below, the one proof the channel really
            // carries data, or by a close after a stable lifetime.
            this._openedAt = Date.now();
          }
        };
        ws.onmessage = (event) => {
          // The control may have been torn down, or replaced by a newer
          // connection, while this socket was still open.
          if (Lib.isDestroyed(this) || this._ws !== ws) return;
          if (typeof event.data !== "string") {
            Lib.logError("Websocket: ignored a non-text message");
            return;
          }
          // The channel really carries data - the proof the handshake
          // alone does not give, so the failure budget is whole again for
          // whatever drop comes next.
          this._resetBudget(url);
          if (!this.getProperty("checkRepeat")) {
            this._doneAfterFirst = true;
            this._disconnect();
          }
          this._report({ kind: "message", value: event.data });
        };
        ws.onerror = () => {
          // The WebSocket error event carries no detail by specification -
          // it is always followed by onclose, which is where the actual
          // reason (the close code) becomes available and is reported.
          Lib.logError("Websocket: connection error on " + url);
        };
        // A close the app asked for never gets here: _disconnect() drops the
        // handlers first. So every close reaching this point is one the
        // server or the network caused, and the backend should hear about it.
        ws.onclose = (event) => {
          if (this._ws !== ws) return;
          this._ws = null;
          if (Lib.isDestroyed(this)) return;
          const cause = this._opened
            ? "Connection to " + url + " was closed"
            : "Connection to " + url + " could not be established";
          const message = event.reason ? cause + ": " + event.reason : cause;
          Lib.logError("Websocket (" + event.code + "): " + message);
          // A socket that opened and was closed again right away failed just
          // as much as one that never opened - only a lifetime of at least
          // CONNECT_STABLE_MS is an established connection, and only that
          // one hands the next attempt an untouched budget.
          if (
            this._opened &&
            Date.now() - this._openedAt >= CONNECT_STABLE_MS
          ) {
            this._resetBudget(url);
          } else {
            this._countFailure(url);
          }
          this._report({
            kind: "error",
            code: String(event.code),
            message: message,
          });
          this._scheduleReconnect(url);
        };
      },
      // Count one failed attempt against the give-up budget and say so once
      // the budget is spent. The single place every door into the give-up
      // goes through (see MAX_CONNECT_ATTEMPTS) - a door that counted
      // nothing was a reconnect storm each time.
      _countFailure(url) {
        const budget = this._budget(url);
        budget.failedAttempts += 1;
        // the backoff starts with the failure, not with the timer: a
        // rebuilt view's control asks nextAllowedAt before it connects
        budget.nextAllowedAt =
          Date.now() +
          Math.min(
            RECONNECT_MAX_MS,
            RECONNECT_BASE_MS * 2 ** budget.failedAttempts,
          );
        if (budget.failedAttempts >= MAX_CONNECT_ATTEMPTS) {
          Lib.logError(
            "Websocket: " +
              MAX_CONNECT_ATTEMPTS +
              " failed connection attempts to " +
              url +
              " - giving up until the app changes the path or switches checkActive off and on again",
          );
        }
      },
      // Try again on our own timer, not only on the next render: a model-only
      // response never re-renders, and the push channel used to stay silently
      // dead until something else happened to rebuild the view.
      _scheduleReconnect(url) {
        const budget = this._budget(url);
        if (budget.failedAttempts >= MAX_CONNECT_ATTEMPTS) return;
        // the backoff _countFailure set - or the minimum after a stable
        // connection that was closed, whose budget is whole again
        this._scheduleConnect(
          Math.max(budget.nextAllowedAt - Date.now(), RECONNECT_BASE_MS),
        );
      },
      _scheduleConnect(delay) {
        clearTimeout(this._reconnectId);
        this._reconnectId = setTimeout(() => {
          if (Lib.isDestroyed(this)) return;
          if (!this.getProperty("checkActive")) return;
          this._connect(true);
        }, delay);
      },
      _disconnect() {
        const ws = this._ws;
        if (!ws) return;
        this._ws = null;
        ws.onopen = null;
        ws.onmessage = null;
        ws.onerror = null;
        ws.onclose = null;
        try {
          ws.close();
        } catch (err) {
          Lib.logError("Websocket: close failed", err);
        }
      },
      // Queue one item for the backend and start draining. Messages and
      // errors share the queue so they reach the app in the order they
      // happened - an error after three messages is reported after them.
      _report(item) {
        if (this._queue.length >= MAX_QUEUE) {
          // drop the NEW item and count it, the Console.getDropped shape -
          // reordering or silently shifting the oldest would deliver a
          // sequence the channel never sent
          this._dropped += 1;
          Lib.logError(
            "Websocket: queue full (" +
              MAX_QUEUE +
              "), dropped " +
              this._dropped +
              " item(s) so far",
          );
          return;
        }
        this._queue.push(item);
        this._drain();
      },
      // Hand the oldest queued item to the backend and round-trip once.
      // While the backend is busy nothing is consumed - the queue is retried
      // until the event can actually get through, so nothing is dropped.
      _drain() {
        if (!this._queue.length) return;
        if (Context.of(this)?.state.isBusy) {
          this._scheduleDrain();
          return;
        }
        const item = this._queue.shift();
        if (item.kind === "error") {
          this.fireError({
            code: item.code,
            message: item.message,
          });
        } else {
          this.setProperty("value", item.value, true);
          this.fireReceived();
        }
        if (this._queue.length) this._scheduleDrain();
      },
      // Wait for the roundtrip in flight to land instead of polling for it:
      // a 50 ms retry timer used to wake the main thread up to twenty times
      // a second for the whole roundtrip. Lib.afterRoundtrip calls back
      // from the roundtrip-end hooks, which View1 runs BEFORE its finally
      // clears the busy flag - a synchronous fireReceived from there would
      // be dropped by eB's busy guard again - so the drain is deferred one
      // macrotask past that (setTimeout 0). With no roundtrip in flight the
      // hook calls back right away, and the same deferral lets the event
      // the previous item fired start its roundtrip first: an event nobody
      // answers with one leaves the flag clear, and the next item follows
      // on the next tick instead of waiting for a roundtrip that never
      // comes.
      _scheduleDrain() {
        this._cancelWait?.();
        this._cancelWait = Lib.afterRoundtrip(this, () => {
          this._cancelWait = null;
          clearTimeout(this._drainId);
          this._drainId = setTimeout(() => {
            if (Lib.isDestroyed(this)) return;
            this._drain();
          }, 0);
        });
      },
      renderer: { apiVersion: 2, render: CcLib.renderInvisibleSpan },
    });
    return Env.ownClass(Websocket);
  },
);
