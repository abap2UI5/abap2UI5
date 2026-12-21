// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { loadLib, classEnv } = require("./loadLibModule");

// cc/Websocket.js: keeps a WebSocket to an ABAP push channel open and hands
// every inbound message to the backend. The contract under test:
//   - "delegate, never decide" (AGENTS.md rule 10): every failure is logged
//     via Lib.logError and reported through the `error` EVENT - the control
//     never throws and never surfaces UI of its own.
//   - destroyed-guards: a socket callback or the drain timer firing after the
//     control was torn down must be a silent no-op.
//   - the busy queue: while a roundtrip is in flight (state.isBusy of the
//     control's component context) nothing is delivered; items queue and
//     drain one per retry, in order. A control in no component (Context.of
//     answers null) is never waiting on a roundtrip.
//   - the give-up budget: every way a connection can fail to become usable
//     counts against MAX_CONNECT_ATTEMPTS, so no failure mode reconnects
//     forever (see CONNECT_STABLE_MS in the control).
function load({
  isBusy = false,
  origin = "https://host.example",
  context = true,
} = {}) {
  const errors = [];
  // The real Lib so isDestroyed/renderInvisibleSpan/afterRoundtrip are the
  // shipped ones; only logError is replaced to capture the messages. Lib
  // and the control share ONE context (and its state), the way they do in
  // the app - afterRoundtrip decides on the same isBusy the control's
  // drain sees. `state` is that context's state, seeded with isBusy.
  const lib = loadLib({ state: { isBusy } });
  const { state, Context } = lib;
  const Lib = { ...lib.Lib, logError: (m) => errors.push(m) };
  const sockets = [];
  let failConstruct = false;
  class FakeWebSocket {
    constructor(url) {
      if (failConstruct) throw new Error("constructor rejected");
      this.url = url;
      this.closed = false;
      sockets.push(this);
    }
    close() {
      this.closed = true;
    }
  }
  // Deterministic clock: the control measures how long a socket stayed
  // open (CONNECT_STABLE_MS), so the spec owns Date.now() and moves it by
  // hand - a real clock would make "the socket lived long enough" a race.
  let clock = 0;
  // Deterministic timers: the drain's deferral (setTimeout 0) is captured
  // and run by hand.
  const timers = [];
  let nextTimerId = 1;
  const runTimers = () => {
    const due = timers.splice(0);
    for (const t of due) t.fn();
  };
  // The roundtrip landing, as View1 runs it: the roundtrip-end hooks
  // (where afterRoundtrip calls back) BEFORE the busy flag clears
  const landRoundtrip = () => {
    Lib.runCallbacks(state.onRoundtripEnd);
    state.isBusy = false;
  };
  const { module: Websocket } = loadModule("cc/Websocket.js", {
    deps: {
      "z2ui5/core/Env": classEnv,
      "sap/ui/core/Control": {
        extend(_name, def) {
          function Ctrl() {}
          Object.assign(Ctrl.prototype, def);
          return Ctrl;
        },
      },
      "z2ui5/core/Lib": Lib,
      "z2ui5/core/Context": context ? Context : { ...Context, of: () => null },
    },
    sandbox: {
      WebSocket: FakeWebSocket,
      location: { origin },
      Date: { now: () => clock },
      setTimeout: (fn) => {
        const id = nextTimerId++;
        timers.push({ id, fn });
        return id;
      },
      clearTimeout: (id) => {
        const at = timers.findIndex((t) => t.id === id);
        if (at !== -1) timers.splice(at, 1);
      },
    },
  });

  function makeInstance(props = {}) {
    const inst = new Websocket();
    inst._props = {
      path: "",
      value: "",
      checkActive: true,
      checkRepeat: true,
      ...props,
    };
    inst.getProperty = (k) => inst._props[k];
    inst.setProperty = (k, v) => (inst._props[k] = v);
    inst.received = [];
    inst.errorEvents = [];
    inst.fireReceived = () => inst.received.push(inst._props.value);
    inst.fireError = (p) => inst.errorEvents.push(p);
    inst._destroyed = false;
    inst.isDestroyed = () => inst._destroyed;
    inst.init();
    return inst;
  }

  return {
    makeInstance,
    sockets,
    errors,
    state,
    runTimers,
    landRoundtrip,
    timers,
    setFailConstruct: (v) => (failConstruct = v),
    advanceClock: (ms) => (clock += ms),
  };
}

test("resolves a relative APC path against the page origin as wss", () => {
  const { makeInstance, sockets } = load({ origin: "https://host.example" });
  const inst = makeInstance({ path: "/sap/bc/apc/sap/demo" });

  inst.onAfterRendering();

  expect(sockets).toHaveLength(1);
  expect(sockets[0].url).toBe("wss://host.example/sap/bc/apc/sap/demo");
});

test("an http origin resolves to ws, a missing leading slash is added", () => {
  const { makeInstance, sockets } = load({ origin: "http://localhost:3000" });
  makeInstance({ path: "apc/demo" }).onAfterRendering();

  expect(sockets[0].url).toBe("ws://localhost:3000/apc/demo");
});

test("a path of the system goes where the endpoint is - another origin, a proxy prefix", () => {
  // an embedded component whose backend is on another origin
  const other = load({ origin: "https://host.example" });
  other.state.endpointPrefix = "https://sap.example:44300";
  other.makeInstance({ path: "/sap/bc/apc/sap/demo" }).onAfterRendering();
  expect(other.sockets[0].url).toBe("wss://sap.example:44300/sap/bc/apc/sap/demo");

  // the page's origin behind a proxy that puts a prefix in front
  const proxied = load({ origin: "https://host.example" });
  proxied.state.endpointPrefix = "/backend";
  proxied.makeInstance({ path: "/sap/bc/apc/sap/demo" }).onAfterRendering();
  expect(proxied.sockets[0].url).toBe("wss://host.example/backend/sap/bc/apc/sap/demo");
});

test("a full ws:// or wss:// URL is taken as is", () => {
  const { makeInstance, sockets } = load();
  makeInstance({ path: "wss://other.host/channel" }).onAfterRendering();

  expect(sockets[0].url).toBe("wss://other.host/channel");
});

test("no path or checkActive=false opens no connection", () => {
  const { makeInstance, sockets } = load();
  makeInstance({ path: "" }).onAfterRendering();
  makeInstance({ path: "/apc", checkActive: false }).onAfterRendering();

  expect(sockets).toHaveLength(0);
});

test("checkActive switched back on clears the give-up", () => {
  const { makeInstance, sockets, advanceClock } = load();
  const inst = makeInstance({ path: "/apc" });

  // five failed attempts: the control gives up on this endpoint
  for (let i = 0; i < 5; i++) {
    advanceClock(60000);
    inst.onAfterRendering();
    sockets[sockets.length - 1].onclose({ code: 1006, reason: "" });
  }
  advanceClock(60000);
  inst.onAfterRendering();
  expect(sockets).toHaveLength(5);

  // the ICF node was activated meanwhile and the app asks again by
  // toggling checkActive - the contract names it next to a path change,
  // and it used to do nothing
  inst._props.checkActive = false;
  advanceClock(60000);
  inst.onAfterRendering();
  inst._props.checkActive = true;
  advanceClock(60000);
  inst.onAfterRendering();
  expect(sockets).toHaveLength(6);
});

test("toggling checkActive off closes, back on reconnects", () => {
  const { makeInstance, sockets } = load();
  const inst = makeInstance({ path: "/apc" });

  inst.onAfterRendering();
  expect(sockets).toHaveLength(1);

  inst._props.checkActive = false;
  inst.onAfterRendering();
  expect(sockets[0].closed).toBe(true);

  inst._props.checkActive = true;
  inst.onAfterRendering();
  expect(sockets).toHaveLength(2);
});

test("a rebound path drops the old connection and opens the new one", () => {
  const { makeInstance, sockets } = load();
  const inst = makeInstance({ path: "/apc/one" });
  inst.onAfterRendering();

  inst._props.path = "/apc/two";
  inst.onAfterRendering();

  expect(sockets[0].closed).toBe(true);
  expect(sockets[1].url).toBe("wss://host.example/apc/two");
});

test("an inbound text message lands in `value` and fires received", () => {
  const { makeInstance, sockets } = load();
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();

  sockets[0].onmessage({ data: "PING 1" });

  expect(inst._props.value).toBe("PING 1");
  expect(inst.received).toHaveLength(1);
  // checkRepeat=true keeps the connection open
  expect(sockets[0].closed).toBe(false);
});

test("checkRepeat=false closes the connection after the first message", () => {
  const { makeInstance, sockets } = load();
  const inst = makeInstance({ path: "/apc", checkRepeat: false });
  inst.onAfterRendering();

  sockets[0].onmessage({ data: "once" });

  expect(inst.received).toHaveLength(1);
  expect(sockets[0].closed).toBe(true);
});

test("checkRepeat=false stays closed across the next re-renders", () => {
  const { makeInstance, sockets } = load();
  const inst = makeInstance({ path: "/apc", checkRepeat: false });
  inst.onAfterRendering();
  sockets[0].onmessage({ data: "once" });
  expect(sockets[0].closed).toBe(true);

  // every roundtrip re-renders; "once" used to become "once per roundtrip"
  inst.onAfterRendering();
  inst.onAfterRendering();
  expect(sockets).toHaveLength(1);

  // the app asks again: checkActive toggled, or checkRepeat back on
  inst._props.checkActive = false;
  inst.onAfterRendering();
  inst._props.checkActive = true;
  inst.onAfterRendering();
  expect(sockets).toHaveLength(2);
});

test("a non-text message is logged and ignored - never thrown", () => {
  const { makeInstance, sockets, errors } = load();
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();

  sockets[0].onmessage({ data: new ArrayBuffer(4) });

  expect(inst.received).toHaveLength(0);
  expect(errors.some((m) => m.includes("non-text message"))).toBe(true);
});

test("a throwing WebSocket constructor logs and fires the error event", () => {
  const { makeInstance, errors, setFailConstruct } = load();
  setFailConstruct(true);
  const inst = makeInstance({ path: "/apc" });

  // never throws - the failure is delegated to the backend via the event
  inst.onAfterRendering();

  expect(errors.some((m) => m.startsWith("Websocket:"))).toBe(true);
  expect(inst.errorEvents).toHaveLength(1);
  expect(inst.errorEvents[0].code).toBe("CONSTRUCT");
  expect(inst.errorEvents[0].message).toContain("wss://host.example/apc");
});

test("a throwing constructor counts against the give-up budget", () => {
  const { makeInstance, errors, setFailConstruct, advanceClock } = load();
  setFailConstruct(true);
  const inst = makeInstance({ path: "/apc" });

  // the app answers each `error` with a view-rebuilding roundtrip, so every
  // render re-enters _connect - the constructor throw used to leave the
  // counter untouched and looped one roundtrip per render forever
  for (let i = 0; i < 8; i++) {
    // past the backoff each time - what is counted is the attempts
    advanceClock(60000);
    inst.onAfterRendering();
  }

  expect(inst.errorEvents).toHaveLength(5);
  expect(inst.errorEvents.every((e) => e.code === "CONSTRUCT")).toBe(true);
  expect(errors.some((m) => m.includes("giving up"))).toBe(true);
});

test("an unrequested close is logged and reported with its close code", () => {
  const { makeInstance, sockets, errors } = load();
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();

  // handshake never completed (inactive ICF node, rejected auth, ...)
  sockets[0].onclose({ code: 1006, reason: "" });

  expect(inst.errorEvents).toHaveLength(1);
  expect(inst.errorEvents[0].code).toBe("1006");
  expect(inst.errorEvents[0].message).toContain("could not be established");
  expect(errors.some((m) => m.includes("(1006)"))).toBe(true);
});

test("a close after open reports 'was closed' and appends the reason", () => {
  const { makeInstance, sockets } = load();
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();

  sockets[0].onopen();
  sockets[0].onclose({ code: 1011, reason: "server going down" });

  expect(inst.errorEvents[0].message).toContain("was closed");
  expect(inst.errorEvents[0].message).toContain("server going down");
});

test("a handshake dropped at once counts as a failed attempt", () => {
  const { makeInstance, sockets, errors, runTimers, advanceClock } = load();
  const inst = makeInstance({ path: "/apc" });

  // the server completes the handshake and closes the socket right away -
  // an APC whose ON_START refuses, a proxy that cuts the connection. onopen
  // used to reset the counter, so this reconnected every 500 ms with no
  // backoff and one `error` event per drop for the life of the view
  for (let i = 0; i < 5; i++) {
    advanceClock(60000);
    inst.onAfterRendering();
    const ws = sockets[sockets.length - 1];
    ws.onopen();
    ws.onclose({ code: 1006, reason: "" });
  }

  advanceClock(60000);
  inst.onAfterRendering();
  runTimers();
  expect(sockets).toHaveLength(5);
  expect(errors.some((m) => m.includes("giving up"))).toBe(true);
});

test("a connection that stayed open hands the next attempt a clean budget", () => {
  const { makeInstance, sockets, advanceClock } = load();
  const inst = makeInstance({ path: "/apc" });

  // four dropped handshakes - one attempt left in the budget
  for (let i = 0; i < 4; i++) {
    advanceClock(60000);
    inst.onAfterRendering();
    sockets[sockets.length - 1].onclose({ code: 1006, reason: "" });
  }

  // the fifth one is a real connection: it lives well past CONNECT_STABLE_MS
  // before the server ends it
  advanceClock(60000);
  inst.onAfterRendering();
  sockets[4].onopen();
  advanceClock(30000);
  sockets[4].onclose({ code: 1006, reason: "" });

  advanceClock(60000);
  inst.onAfterRendering();
  expect(sockets).toHaveLength(6);
});

test("the first message clears the failure budget", () => {
  const { makeInstance, sockets, advanceClock } = load();
  const inst = makeInstance({ path: "/apc" });

  for (let i = 0; i < 4; i++) {
    advanceClock(60000);
    inst.onAfterRendering();
    sockets[sockets.length - 1].onclose({ code: 1006, reason: "" });
  }

  // the last attempt in the budget delivers a message - the proof the
  // handshake alone cannot give - and is dropped again right after
  advanceClock(60000);
  inst.onAfterRendering();
  sockets[4].onopen();
  sockets[4].onmessage({ data: "PING" });
  sockets[4].onclose({ code: 1006, reason: "" });

  expect(inst.received).toEqual(["PING"]);
  advanceClock(60000);
  inst.onAfterRendering();
  expect(sockets).toHaveLength(6);
});

test("exit() closes the socket and drops its handlers - no error event", () => {
  const { makeInstance, sockets } = load();
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();

  inst.exit();

  expect(sockets[0].closed).toBe(true);
  // _disconnect nulls the handlers first, so the app-requested close can
  // never masquerade as a server-side one
  expect(sockets[0].onclose).toBe(null);
  expect(sockets[0].onmessage).toBe(null);
  expect(inst.errorEvents).toHaveLength(0);
});

test("a message reaching a destroyed control is dropped", () => {
  const { makeInstance, sockets } = load();
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();

  inst._destroyed = true;
  sockets[0].onmessage({ data: "late" });

  expect(inst.received).toHaveLength(0);
  expect(inst._props.value).toBe("");
});

test("while the backend is busy nothing is delivered - the queue drains when the roundtrip lands", () => {
  const { makeInstance, sockets, state, runTimers, landRoundtrip, timers } =
    load({ isBusy: true });
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();

  sockets[0].onmessage({ data: "first" });
  sockets[0].onmessage({ data: "second" });

  // busy: queued, not delivered - and no timer polls for the flag, the
  // control waits on the roundtrip-end hook
  expect(inst.received).toHaveLength(0);
  expect(timers).toHaveLength(0);
  expect(state.onRoundtripEnd).toHaveLength(1);

  // the roundtrip lands: the hook fires while the flag is still set, the
  // deferred drain runs past the reset and delivers exactly one item
  landRoundtrip();
  expect(inst.received).toHaveLength(0);
  runTimers();
  expect(inst.received).toEqual(["first"]);
  // the fired event started no roundtrip (nothing set the flag), so the
  // next item follows on the next tick instead of waiting for one
  runTimers();
  expect(inst.received).toEqual(["first", "second"]);
});

test("an item fired while idle is delivered without waiting for a roundtrip", () => {
  const { makeInstance, sockets, runTimers, timers } = load({ isBusy: false });
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();

  sockets[0].onmessage({ data: "now" });
  expect(inst.received).toEqual(["now"]);
  expect(timers).toHaveLength(0);
  runTimers();
  expect(inst.received).toEqual(["now"]);
});

// A control in no component (Context.of answers null) has no roundtrip to
// wait for: the busy flag of the spec's context does not apply to it, and
// the item goes out on the deferred drain - the same answer the real
// Lib.afterRoundtrip gives such a control.
test("in no component the queue never waits for a roundtrip", () => {
  const { makeInstance, sockets, state, runTimers } = load({
    isBusy: true,
    context: false,
  });
  const inst = makeInstance({ path: "/sap/bc/apc/x" });
  inst.onAfterRendering();

  sockets[0].onmessage({ data: "hello" });
  runTimers();

  expect(inst.received).toEqual(["hello"]);
  expect(state.onRoundtripEnd).toHaveLength(0);
});

test("messages and errors share the queue and keep their order", () => {
  const { makeInstance, sockets, runTimers, landRoundtrip } = load({ isBusy: true });
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();

  sockets[0].onmessage({ data: "msg" });
  sockets[0].onclose({ code: 1006, reason: "" });

  landRoundtrip();
  runTimers();
  expect(inst.received).toEqual(["msg"]);
  expect(inst.errorEvents).toHaveLength(0);
  runTimers();
  expect(inst.errorEvents).toHaveLength(1);
});

test("the deferred drain firing after destroy is a silent no-op", () => {
  const { makeInstance, sockets, runTimers, landRoundtrip } = load({ isBusy: true });
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();
  sockets[0].onmessage({ data: "late" });

  inst._destroyed = true;
  landRoundtrip();
  runTimers();

  expect(inst.received).toHaveLength(0);
});

test("exit() cancels a pending wait for the roundtrip", () => {
  const { makeInstance, sockets, state } = load({ isBusy: true });
  const inst = makeInstance({ path: "/apc" });
  inst.onAfterRendering();
  sockets[0].onmessage({ data: "queued" });
  expect(state.onRoundtripEnd).toHaveLength(1);

  inst.exit();

  expect(state.onRoundtripEnd).toHaveLength(0);
});

// The budget used to live on the control. An app answering `error` with a
// view-rebuilding roundtrip gets a NEW control on every rebuild, which
// started with a whole budget and no backoff - five attempts per
// roundtrip, never a give-up. It is kept per URL in the component's state
// (state.websocketStates) now.
test.describe("the budget outlives a rebuilt view", () => {
  test("a rebuilt control inherits the give-up of its URL", () => {
    const { makeInstance, sockets, advanceClock, state } = load();
    const first = makeInstance({ path: "/apc" });
    for (let i = 0; i < 5; i++) {
      advanceClock(60000);
      first.onAfterRendering();
      sockets[sockets.length - 1].onclose({ code: 1006, reason: "" });
    }
    first.exit();

    // the roundtrip that answered the last `error` rebuilt the view
    advanceClock(60000);
    makeInstance({ path: "/apc" }).onAfterRendering();
    expect(sockets).toHaveLength(5);
    expect(state.websocketStates["wss://host.example/apc"].failedAttempts).toBe(5);

    // another URL has a budget of its own
    makeInstance({ path: "/apc/other" }).onAfterRendering();
    expect(sockets).toHaveLength(6);
  });

  test("a rebuilt control waits out the backoff instead of connecting at once", () => {
    const { makeInstance, sockets, runTimers, timers } = load();
    const first = makeInstance({ path: "/apc" });
    first.onAfterRendering();
    sockets[0].onclose({ code: 1006, reason: "" });
    first.exit();

    const second = makeInstance({ path: "/apc" });
    second.onAfterRendering();
    // inside the backoff: no connection now, one on the control's timer
    expect(sockets).toHaveLength(1);
    expect(timers).toHaveLength(1);
    runTimers();
    expect(sockets).toHaveLength(2);
    expect(sockets[1].url).toBe("wss://host.example/apc");
  });

  // An app's Reconnect button rebuilds the view with checkActive false and
  // then true: the active render is a FRESH control, which never saw the
  // switch on its own instance. The give-up used to stay for good - the
  // record outlives every rebuild, and only the instance's _wasInactive
  // could reset it.
  test("a rebuild with checkActive off, then on, clears the give-up", () => {
    const { makeInstance, sockets, advanceClock, state } = load();
    const first = makeInstance({ path: "/apc" });
    for (let i = 0; i < 5; i++) {
      advanceClock(60000);
      first.onAfterRendering();
      sockets[sockets.length - 1].onclose({ code: 1006, reason: "" });
    }
    first.exit();

    const off = makeInstance({ path: "/apc", checkActive: false });
    off.onAfterRendering();
    off.exit();
    expect(state.websocketStates["wss://host.example/apc"].failedAttempts).toBe(0);

    advanceClock(60000);
    makeInstance({ path: "/apc", checkActive: true }).onAfterRendering();
    expect(sockets).toHaveLength(6);
  });

  test("an inactive render clears the backoff too - the next control connects at once", () => {
    const { makeInstance, sockets, timers } = load();
    const first = makeInstance({ path: "/apc" });
    first.onAfterRendering();
    sockets[0].onclose({ code: 1006, reason: "" });
    first.exit();

    makeInstance({ path: "/apc", checkActive: false }).onAfterRendering();
    makeInstance({ path: "/apc" }).onAfterRendering();
    expect(sockets).toHaveLength(2);
    expect(timers).toHaveLength(0);
  });

  test("an inactive control of another URL leaves the give-up alone", () => {
    const { makeInstance, sockets, advanceClock } = load();
    const first = makeInstance({ path: "/apc" });
    for (let i = 0; i < 5; i++) {
      advanceClock(60000);
      first.onAfterRendering();
      sockets[sockets.length - 1].onclose({ code: 1006, reason: "" });
    }
    first.exit();

    makeInstance({ path: "/apc/other", checkActive: false }).onAfterRendering();
    advanceClock(60000);
    makeInstance({ path: "/apc" }).onAfterRendering();
    expect(sockets).toHaveLength(5);
  });

  test("in no component the control keeps its own budget", () => {
    const { makeInstance, sockets, advanceClock } = load({ context: false });
    const inst = makeInstance({ path: "/apc" });
    for (let i = 0; i < 6; i++) {
      advanceClock(60000);
      inst.onAfterRendering();
      sockets[sockets.length - 1]?.onclose?.({ code: 1006, reason: "" });
    }
    expect(sockets).toHaveLength(5);
    // a second control in no component starts with a whole budget
    makeInstance({ path: "/apc" }).onAfterRendering();
    expect(sockets).toHaveLength(6);
  });
});

test("rebinding a channel does not publish queued messages under the new path", () => {
  const { makeInstance, sockets, landRoundtrip, runTimers } = load({ isBusy: true });
  const inst = makeInstance({ path: "/first" });
  inst.onAfterRendering();
  sockets[0].onmessage({ data: "old" });
  inst.setProperty("path", "/second");
  inst.onAfterRendering();
  sockets[1].onmessage({ data: "new" });
  landRoundtrip();
  runTimers();
  runTimers();
  expect(inst.received).toEqual(["new"]);
});

test("rebinding cancels a previous channel's pending error and retry", () => {
  const { makeInstance, sockets, timers, landRoundtrip, runTimers } =
    load({ isBusy: true });
  const inst = makeInstance({ path: "/first" });
  inst.onAfterRendering();
  sockets[0].onclose({ code: 1006 });
  expect(timers.length).toBeGreaterThan(0);
  inst.setProperty("path", "/second");
  inst.onAfterRendering();
  landRoundtrip();
  expect(timers).toHaveLength(0);
  runTimers();
  expect(inst.errorEvents).toEqual([]);
  expect(sockets).toHaveLength(2);
});

test("rerendering the same channel keeps a queued one-shot message", () => {
  const { makeInstance, sockets, landRoundtrip, runTimers } =
    load({ isBusy: true });
  const inst = makeInstance({ path: "/first", checkRepeat: false });
  inst.onAfterRendering();
  sockets[0].onmessage({ data: "only" });
  inst.onAfterRendering();
  landRoundtrip();
  runTimers();
  expect(inst.received).toEqual(["only"]);
  expect(sockets).toHaveLength(1);
});
