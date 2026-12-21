// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { specContext, withBusy } = require("./loadLibModule");

// Tests Server.readHttp request sequencing (last-write-wins). Only the newest
// dispatched request may commit its result; a slower older response is dropped
// so it can never overwrite a newer view/caret/session id. The busy guard
// keeps one roundtrip in flight at a time, so the sequencing earns its keep on
// the paths that bypass it - a Back/Forward restore, and reset( ), which bumps
// the sequence on a teardown so the old session's response is not adopted by
// the new one.

function defer() {
  let resolve, reject;
  const promise = new Promise((res, rej) => {
    resolve = res;
    reject = rej;
  });
  return { promise, resolve, reject };
}

function okResponse(id) {
  return {
    ok: true,
    headers: { get: () => null },
    json: async () => ({ S_FRONT: { ID: id }, MODEL: {} }),
  };
}

// Fake AbortController that records whether it was aborted, so the specs can
// assert that a superseded request's fetch is actually cancelled.
class FakeAbortController {
  constructor() {
    this.aborted = false;
    this.signal = { aborted: false };
  }
  abort() {
    this.aborted = true;
    this.signal.aborted = true;
  }
}

function load({ timers = null, slots = {} } = {}) {
  const fetchCalls = [];
  const logged = [];
  const successes = [];
  const errors = [];
  const controllers = [];
  // the request bookkeeping is per component: ctx.server carries the
  // sequence and the fetches in flight, ctx.state the session fields
  const ctx = specContext({ oSentModel: null, url: "/url" });
  const appState = { state: ctx.state };

  const { module: Server } = loadModule("core/Server.js", {
    deps: {
      "z2ui5/core/Lib": withBusy({
        isValidContextId: () => false,
        byteLength: (s) => s.length,
        lazyByteLength: (s) => () => s.length,
        logError: (m) => logged.push(m),
      }),
      "z2ui5/core/ViewSlots": slots,
      "z2ui5/core/Session": { confirmSent: () => {} },
      "z2ui5/core/ErrorView": { reset: () => {} },
    },
    sandbox: {
      AbortController: class extends FakeAbortController {
        constructor() {
          super();
          controllers.push(this);
        }
      },
      fetch: (_url, opts) => {
        const d = defer();
        d.signal = opts?.signal;
        fetchCalls.push(d);
        return d.promise;
      },
      // a spec that owns the clock hands its timers in (reset's wait)
      ...(timers
        ? {
            setTimeout: (fn, ms) => timers.push({ fn, ms }) - 1,
            clearTimeout: (id) => {
              if (timers[id]) timers[id].cleared = true;
            },
          }
        : {}),
    },
  });

  // Spy on the commit handlers instead of running the real render.
  Server.responseSuccess = (_ctx, r) => successes.push(r);
  Server.responseError = (_ctx, m) => errors.push(m);

  return {
    Server,
    ctx,
    fetchCalls,
    successes,
    errors,
    controllers,
    appState,
    logged,
  };
}

// Let queued microtasks (the awaits inside readHttp) run.
const flush = () => new Promise((r) => setTimeout(r, 0));

test("drops the older response when a newer request went out (older resolves first)", async () => {
  const { Server, ctx, fetchCalls, successes } = load();

  const pA = Server.readHttp(ctx, {}); // seq 1
  const pB = Server.readHttp(ctx, {}); // seq 2 -> newest

  fetchCalls[0].resolve(okResponse("A")); // older resolves first
  await flush();
  fetchCalls[1].resolve(okResponse("B"));
  await Promise.all([pA, pB]);

  expect(successes).toHaveLength(1);
  expect(successes[0].ID).toBe("B");
});

test("drops the older response when the newer one resolves first", async () => {
  const { Server, ctx, fetchCalls, successes } = load();

  const pA = Server.readHttp(ctx, {}); // seq 1
  const pB = Server.readHttp(ctx, {}); // seq 2 -> newest

  fetchCalls[1].resolve(okResponse("B")); // newest resolves first
  await flush();
  fetchCalls[0].resolve(okResponse("A")); // stale, must be ignored
  await Promise.all([pA, pB]);

  expect(successes).toHaveLength(1);
  expect(successes[0].ID).toBe("B");
});

test("a superseded request's network error is swallowed (no overlay)", async () => {
  const { Server, ctx, fetchCalls, successes, errors } = load();

  const pA = Server.readHttp(ctx, {}); // seq 1
  const pB = Server.readHttp(ctx, {}); // seq 2 -> newest

  fetchCalls[0].reject(new Error("boom")); // stale request fails
  await flush();
  fetchCalls[1].resolve(okResponse("B"));
  await Promise.all([pA, pB]);

  expect(errors).toHaveLength(0); // stale failure not surfaced
  expect(successes).toHaveLength(1);
  expect(successes[0].ID).toBe("B");
});

test("dispatching a newer request aborts the older one still in flight", async () => {
  const { Server, ctx, fetchCalls, controllers } = load();

  const pA = Server.readHttp(ctx, {}); // seq 1, controller[0]
  expect(controllers[0].aborted).toBe(false);

  const pB = Server.readHttp(ctx, {}); // seq 2 -> aborts the older request
  expect(controllers[0].aborted).toBe(true); // A's fetch cancelled
  expect(controllers[1].aborted).toBe(false); // B stays live

  // A's fetch rejects with the abort; the stale guard swallows it silently.
  fetchCalls[0].reject(
    Object.assign(new Error("aborted"), { name: "AbortError" }),
  );
  fetchCalls[1].resolve(okResponse("B"));
  await Promise.all([pA, pB]);
});

test("reset() makes the in-flight request stale BEFORE aborting it, so the abort is no timeout", async () => {
  const { Server, ctx, fetchCalls, errors, controllers } = load();

  const pA = Server.readHttp(ctx, {}); // seq 1, controller[0]
  Server.reset(ctx); // the FLP teardown
  expect(controllers[0].aborted).toBe(true);

  // the aborted fetch rejects like a timeout would - a stale request's
  // rejection is swallowed, it used to open the fatal timeout dialog over
  // the app that was starting
  fetchCalls[0].reject(
    Object.assign(new Error("aborted"), { name: "AbortError" }),
  );
  await pA;
  expect(errors).toHaveLength(0);
});

test("a superseded response keeps the pending delta paths so the newest request carries them", async () => {
  const { Server, ctx, fetchCalls, successes, appState } = load();
  // The model whose edits the in-flight request carried. Its own path set
  // must survive a stale response and only be cleared by the winning one.
  const oModel = {
    _z2ui5ChangedPaths: new Set(["/PRODUCT"]),
    // the snapshot eB writes for every path it ships - without one the path
    // never went out and the winning response has nothing of it to clear
    _z2ui5SentValues: new Map([["/PRODUCT", "P1"]]),
    getProperty: () => "P1",
  };
  appState.state.oSentModel = oModel;

  const pA = Server.readHttp(ctx, {}); // seq 1 - carried /PRODUCT
  const pB = Server.readHttp(ctx, {}); // seq 2 - newest (also carried it, rebuilt)

  // The older response arrives but is stale: it must NOT clear the delta,
  // otherwise the edit would be lost once the newer request wins.
  fetchCalls[0].resolve(okResponse("A"));
  await flush();
  expect(oModel._z2ui5ChangedPaths.size).toBe(1); // untouched, still pending
  expect(appState.state.oSentModel).toBe(oModel);

  // Only the newest response commits and clears the sent model's delta.
  fetchCalls[1].resolve(okResponse("B"));
  await Promise.all([pA, pB]);
  expect(successes).toHaveLength(1);
  expect(oModel._z2ui5ChangedPaths.size).toBe(0);
  expect(appState.state.oSentModel).toBeNull();
});

test("the single response commits in the default (non-parallel) case", async () => {
  const { Server, ctx, fetchCalls, successes } = load();

  const p = Server.readHttp(ctx, {}); // seq 1, nothing newer
  fetchCalls[0].resolve(okResponse("only"));
  await p;

  expect(successes).toHaveLength(1);
  expect(successes[0].ID).toBe("only");
});

// The winning request's clear is value-aware: View1.eB snapshots the value of
// every path it ships (_z2ui5SentValues), and Server._clearSentPaths clears a
// path only while the model still holds that value. What was typed while the
// request was in flight - a path re-edited since it went out, or one edited
// for the first time - stays pending and travels with the next roundtrip; the
// event a check_queue_last wire kept meanwhile is exactly that roundtrip.
test("the winning response keeps the paths edited while it was in flight", async () => {
  const { Server, ctx, fetchCalls, appState } = load();
  const values = { VALUE: "abc", QTY: 2, NAME: "x" };
  const oModel = {
    _z2ui5ChangedPaths: new Set(["/VALUE", "/QTY", "/NAME"]),
    // shipped: VALUE as "a", QTY as 2; NAME was edited during the flight
    _z2ui5SentValues: new Map([
      ["/VALUE", "a"],
      ["/QTY", 2],
    ]),
    getProperty: (path) => values[path.slice(1)],
  };
  appState.state.oSentModel = oModel;

  const p = Server.readHttp(ctx, {});
  fetchCalls[0].resolve(okResponse("A"));
  await p;

  // QTY reached the backend as the model still holds it; VALUE was re-edited
  // since it went out and NAME never went out at all
  expect(Array.from(oModel._z2ui5ChangedPaths).sort()).toEqual([
    "/NAME",
    "/VALUE",
  ]);
  expect(oModel._z2ui5SentValues).toBeNull();
  expect(appState.state.oSentModel).toBeNull();
});

// The same guarantee for the roundtrip that ships NOTHING - the common one: a
// button press on a screen nothing has been typed into yet, a timer tick, a
// shortcut, a Back/Forward restore. eB writes a snapshot only when it builds
// a delta, so an ABSENT one says "this request carried nothing of this
// model", and everything the set holds when the response lands was edited
// WHILE it was in flight (a Switch flipped, a CheckBox ticked under the busy
// indicator). Clearing it dropped those edits twice over - out of the next
// delta, and out of the model, because the response's own push only re-applies
// what is still pending.
test("a roundtrip that shipped no delta clears nothing - it carried nothing", async () => {
  const { Server, ctx, fetchCalls, appState } = load();
  const oModel = {
    // edited while the request was in flight; no _z2ui5SentValues, because
    // the set was empty when eB dispatched
    _z2ui5ChangedPaths: new Set(["/ACTIVE"]),
    getProperty: () => true,
  };
  appState.state.oSentModel = oModel;

  const p = Server.readHttp(ctx, {});
  fetchCalls[0].resolve(okResponse("A"));
  await p;

  expect(Array.from(oModel._z2ui5ChangedPaths)).toEqual(["/ACTIVE"]);
  expect(appState.state.oSentModel).toBeNull();
});

// The view-build chain survives the teardown: a MAIN build already running
// (actions/Slots, displayView) finishes before the next app's first build
// starts - nulled, an in-place restart started its build beside the stale
// one, which then landed over the restarted app. A rejected build does not
// block the chain.
test("reset() keeps the view-build chain, so the next build waits for one still running", async () => {
  const { Server, ctx } = load();
  const running = defer();
  ctx.server.viewBuild = running.promise;
  Server.reset(ctx);
  let next = false;
  Promise.resolve(ctx.server.viewBuild).then(() => {
    next = true;
  });
  await flush();
  expect(next).toBe(false);
  running.reject(new Error("the stale build failed"));
  await flush();
  expect(next).toBe(true);
});

// ... but a build that never settles held the chain for good: the Restart
// (an in-place restart runs reset( )) waited behind it and showed nothing.
// The wait gives up after RESET_BUILD_WAIT_MS, logged; the stale build's
// result is still discarded by displayView's controller check.
test("reset() waits for a hung build only so long - then the next build goes on", async () => {
  const timers = [];
  const { Server, ctx, logged } = load({ timers });
  ctx.server.viewBuild = new Promise(() => {}); // never settles
  Server.reset(ctx);
  let next = false;
  Promise.resolve(ctx.server.viewBuild).then(() => {
    next = true;
  });
  await flush();
  expect(next).toBe(false);
  expect(timers).toHaveLength(1);
  expect(timers[0].ms).toBe(10000);
  timers[0].fn();
  await flush();
  expect(next).toBe(true);
  expect(logged).toHaveLength(1);
  expect(logged[0]).toContain("did not finish within 10 seconds");
});

test("reset() with a build that settles in time clears its wait and logs nothing", async () => {
  const timers = [];
  const { Server, ctx, logged } = load({ timers });
  const running = defer();
  ctx.server.viewBuild = running.promise;
  Server.reset(ctx);
  running.resolve();
  await flush();
  await flush();
  expect(timers[0].cleared).toBe(true);
  expect(logged).toEqual([]);
});

test("reset() drops a queued event, so it never lands in the next app", () => {
  const { Server, ctx, appState } = load();
  appState.state.oQueuedEvent = { controller: {}, args: [["LIVE_CHANGE"]] };

  Server.reset(ctx); // the FLP teardown

  expect(appState.state.oQueuedEvent).toBeNull();
});

// A Back/Forward restore replaces the screen the queued keystroke was typed
// into: dispatched after the restore's response, it went out under the
// restored draft id - the old screen's event into the app the restore
// brought up. Same drop as reset( ) and responseError, third path.
test("restoreFromRoute() drops a queued event - the restore replaces its screen", () => {
  const roundtrips = [];
  const cancelled = [];
  const ctx = specContext({
    oQueuedEvent: { controller: {}, args: [["LIVE_CHANGE"]] },
  });
  const { module: Server } = loadModule("core/Server.js", {
    deps: {
      "z2ui5/core/Lib": withBusy({ cancelPendingTimers: (c) => cancelled.push(c) }, { show: () => {}, hide: () => {} }),
    },
  });
  Server.roundtrip = (_ctx, body) => roundtrips.push(body);

  Server.restoreFromRoute(ctx);

  expect(ctx.state.oQueuedEvent).toBeNull();
  expect(ctx.state.isBusy).toBe(true);
  expect(cancelled).toEqual([ctx]);
  expect(roundtrips).toEqual([{}]);
});

test("responseError drops a queued event - the overlay ends the app", () => {
  // the real responseError, not the spy load() installs
  const shown = [];
  const ctx = specContext({ isBusy: true, oQueuedEvent: { args: [] } });
  const appState = { state: ctx.state };
  const { module: Server } = loadModule("core/Server.js", {
    deps: {
      "z2ui5/core/Lib": withBusy({}),
      "z2ui5/core/ErrorView": {
        show: (_ctx, e) => shown.push(e),
        reset: () => {},
      },
    },
  });

  Server.responseError(ctx, "HTTP 500");

  expect(shown).toEqual(["HTTP 500"]);
  expect(appState.state.isBusy).toBe(false);
  expect(appState.state.oQueuedEvent).toBeNull();
  // the app has ended: eB, a restore and an app hash change turn away
  expect(appState.state.terminated).toBe(true);
});

test("restoreFromRoute() sends nothing under the fatal overlay", () => {
  const roundtrips = [];
  const ctx = specContext({ terminated: true });
  const { module: Server } = loadModule("core/Server.js", {
    deps: { "z2ui5/core/Lib": withBusy({ cancelPendingTimers: () => {} }) },
  });
  Server.roundtrip = (_ctx, body) => roundtrips.push(body);

  Server.restoreFromRoute(ctx);

  expect(roundtrips).toEqual([]);
  expect(ctx.state.isBusy).toBe(false);
});

// A repeating START_TIMER (actions/ViewOps) ends with the screen it polls:
// the restore and the error overlay set it back, so no response arms it
// again; the overlay also cancels its pending tick.
test("restoreFromRoute() ends a repeating timer", () => {
  const ctx = specContext({ timerRepeat: { event: "POLL", delay: 10 } });
  const { module: Server } = loadModule("core/Server.js", {
    deps: {
      "z2ui5/core/Lib": withBusy({ cancelPendingTimers: () => {} }, { show: () => {}, hide: () => {} }),
    },
  });
  Server.roundtrip = () => {};

  Server.restoreFromRoute(ctx);

  expect(ctx.state.timerRepeat).toBeNull();
});

test("responseError ends a repeating timer and cancels its tick", () => {
  const cancelled = [];
  const ctx = specContext({
    isBusy: true,
    timerRepeat: { event: "POLL", delay: 10 },
  });
  const { module: Server } = loadModule("core/Server.js", {
    deps: {
      "z2ui5/core/Lib": withBusy({ cancelPendingTimers: (c) => cancelled.push(c) }, { show: () => {}, hide: () => {} }),
      "z2ui5/core/ErrorView": { show: () => {}, reset: () => {} },
    },
  });

  Server.responseError(ctx, "HTTP 500");

  expect(ctx.state.timerRepeat).toBeNull();
  expect(cancelled).toEqual([ctx]);
});

// ... except for a Retry: it re-sends the failed request under the same
// draft id, and a declarative timer (client->timer_set) that runs is not
// sent again by the backend - the repeat the overlay ended is handed to the
// Retry and goes on once its response is applied.
test("responseError hands the repeating timer to the Retry it offers", () => {
  const ctx = specContext({
    isBusy: true,
    timerRepeat: { event: "POLL", delay: 10 },
  });
  const repeat = ctx.state.timerRepeat;
  const { module: Server } = loadModule("core/Server.js", {
    deps: {
      "z2ui5/core/Lib": withBusy({ cancelPendingTimers: () => {} }, { show: () => {}, hide: () => {} }),
      "z2ui5/core/ErrorView": { show: () => {}, reset: () => {} },
    },
  });
  // readHttp's Retry object (serverTimeout spec takes it up again)
  const oRetry = { onRetry: () => {}, timerRepeat: null };

  Server.responseError(ctx, "timeout", undefined, oRetry);

  // ended under the overlay, kept for the Retry
  expect(ctx.state.timerRepeat).toBeNull();
  expect(oRetry.timerRepeat).toBe(repeat);
});

test("an error without a Retry keeps nothing for later", () => {
  const ctx = specContext({
    isBusy: true,
    timerRepeat: { event: "POLL", delay: 10 },
  });
  const { module: Server } = loadModule("core/Server.js", {
    deps: {
      "z2ui5/core/Lib": withBusy({ cancelPendingTimers: () => {} }, { show: () => {}, hide: () => {} }),
      "z2ui5/core/ErrorView": { show: () => {}, reset: () => {} },
    },
  });
  const options = {};

  Server.responseError(ctx, "HTTP 500", undefined, options);

  expect(ctx.state.timerRepeat).toBeNull();
  expect(options).toEqual({});
});

test("responseError leaves the timer slot alone when nothing repeats", () => {
  const cancelled = [];
  const ctx = specContext({ isBusy: true });
  const { module: Server } = loadModule("core/Server.js", {
    deps: {
      "z2ui5/core/Lib": withBusy({ cancelPendingTimers: (c) => cancelled.push(c) }, { show: () => {}, hide: () => {} }),
      "z2ui5/core/ErrorView": { show: () => {}, reset: () => {} },
    },
  });

  Server.responseError(ctx, "HTTP 500");

  expect(cancelled).toEqual([]);
});

test("reset() ends a repeating timer", () => {
  const ctx = specContext({ timerRepeat: { event: "POLL", delay: 10 } });
  const { module: Server } = loadModule("core/Server.js", {
    deps: {
      "z2ui5/core/Lib": withBusy({}),
      "z2ui5/core/ErrorView": { reset: () => {} },
    },
  });
  Server._abortInflight = () => {};

  Server.reset(ctx);

  expect(ctx.state.timerRepeat).toBeNull();
});

test("model patches replace complete roots and require the live negotiated base", async () => {
  const rows = [{ NAME: "one" }];
  const data = { ROWS: rows, COUNT: 1, DETAILS: { OLD: true }, NOTE: "x" };
  const model = { _z2ui5ModelBase: "a", getData: () => data };
  const { ctx, Server, fetchCalls, errors, successes } = load({
    slots: {
      getViewApp: () => "APP",
      getView: (_, key) => (key === "MAIN" ? model : null),
      trackedModel: (view) => view,
    },
  });
  ctx.state.oSentModel = model;
  ctx.state.oResponse = { ID: "a", APP: "APP" };
  const request = { id: "a", patch: "roots" };
  const response = {
    S_FRONT: { ID: "b", APP: "APP" },
    MODEL_PATCH: { BASE_ID: "a", SET: { COUNT: 0, DETAILS: {}, NOTE: null } },
  };
  const next = Server._responseModel(ctx, request, response);
  expect(next).toEqual({ ROWS: rows, COUNT: 0, DETAILS: {}, NOTE: null });
  expect(next.ROWS).toBe(rows);
  expect(data.COUNT).toBe(1);
  expect(Server._responseModel(ctx, request, { MODEL: data })).toBe(data);
  expect(() =>
    Server._responseModel(ctx, { id: "a" }, response),
  ).toThrow(/MODEL_PATCH/);
  const cells = {
    ...response,
    MODEL_PATCH: {
      ...response.MODEL_PATCH,
      CELLS: { ROWS: { LENGTH: 1, SET: [[0, "NAME", "new"]] } },
    },
  };
  expect(() => Server._responseModel(ctx, request, cells)).toThrow(/CELLS/);
  const offer = { id: "a", patch: "cells" };
  expect(Server._responseModel(ctx, offer, cells).ROWS[0].NAME).toBe("new");
  expect(rows[0].NAME).toBe("one");
  ctx.state.oResponse._patchSupport = true;
  const pending = Server.readHttp(ctx, { S_FRONT: { ID: "a" } });
  model._z2ui5ModelBase = "other";
  fetchCalls[0].resolve({ ...okResponse("b"), json: async () => response });
  await pending;
  expect(errors[0]).toContain("MODEL_PATCH");
  expect(successes).toHaveLength(0);
  expect(ctx.state.oSentModel).toBe(model);
});

test("cell patches copy only touched rows and leave the base intact on failure", () => {
  const { Server } = load();
  const rows = [
    { COUNT: 1, CHECK: true, TEXT: "old" },
    { COUNT: 2, CHECK: true, TEXT: "untouched" },
  ];
  const delta = {
    LENGTH: 2,
    SET: [[0, "COUNT", 0], [0, "CHECK", false], [0, "TEXT", ""]],
  };
  const next = Server._patchTable(rows, delta);
  expect(next[0]).toEqual({ COUNT: 0, CHECK: false, TEXT: "" });
  expect(next[1]).toBe(rows[1]);
  expect(() => Server._patchTable(rows, { ...delta, LENGTH: 3 })).toThrow();
  for (const bad of [[-1, "COUNT", 1], [2, "COUNT", 3], [0, "MISSING", true],
      [0, "TEXT"], [0, "COUNT", {}]]) {
    expect(() => Server._patchTable(rows, {
      ...delta, SET: [...delta.SET, bad],
    })).toThrow(/MODEL_PATCH/);
  }
  expect(rows[0]).toEqual({ COUNT: 1, CHECK: true, TEXT: "old" });
});

test("a small snapshot reads only paths that are still pending", () => {
  const { Server } = load();
  const reads = [];
  const model = {
    _z2ui5ChangedPaths: new Set(["/A", "/B", "/C"]),
    _z2ui5SentValues: new Map([["/A", undefined], ["/gone", 1]]),
    getProperty(path) { reads.push(path); return undefined; },
  };
  Server._clearSentPaths(model);
  expect(reads).toEqual(["/A"]);
  expect([...model._z2ui5ChangedPaths]).toEqual(["/B", "/C"]);
  expect(model._z2ui5SentValues).toBeNull();
});
