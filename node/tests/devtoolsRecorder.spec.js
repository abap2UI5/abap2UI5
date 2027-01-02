// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { loadLib } = require("./loadLibModule");

// Tests the real implementation shipped in
// bundle/webapp/devtools/Recorder.js (loaded via a stubbed sap.ui.define).
// The recorder observes the framework from the outside - through the
// onAfterRendering callback array of its component context and the
// browser's Resource Timing API - so the harness below builds one spec
// context with the real core/Lib on it (the callback arrays are the
// shipped ones) and stubs the Resource Timing surface, nothing else.

const PAGE_URL = "https://sap.example.com/ui5/index.html";
const BACKEND_PATH = "/sap/z2ui5";
const BACKEND_URL = "https://sap.example.com/sap/z2ui5";

function loadRecorder({ storage = {} } = {}) {
  // The one spec context: its state carries the callback arrays the
  // recorder registers into (the real Lib.registerCallback) and the
  // request/response the render hook reads.
  const { Lib, ctx, state } = loadLib({
    state: { responseData: null, oBody: null, url: BACKEND_PATH },
  });

  // Resource Timing double: `entries` is what getEntriesByName returns and
  // `deliver()` is what the PerformanceObserver hands over, so the ordering
  // of the two sources can be exercised independently.
  const entries = [];
  // what the observer holds but has not delivered yet - takeRecords( )
  // hands it over synchronously and empties it
  const queued = [];
  let observerCallback = null;
  const clock = { value: 0 };

  const performanceStub = {
    now: () => clock.value,
    // a fixed page time origin, so a mark converts to a known wall-clock time
    timeOrigin: Date.UTC(2026, 0, 1, 12, 0, 0),
    getEntriesByName: (name) => entries.filter((e) => e.name === name),
  };

  class PerformanceObserverStub {
    constructor(callback) {
      observerCallback = callback;
    }
    observe() {}
    takeRecords() {
      return queued.splice(0);
    }
    disconnect() {
      observerCallback = null;
    }
  }

  const sessionStorage = {
    getItem: (key) => (key in storage ? storage[key] : null),
    setItem: (key, value) => {
      storage[key] = value;
    },
    removeItem: (key) => {
      delete storage[key];
    },
  };

  const windowListeners = {};
  const windowStub = {
    location: { href: PAGE_URL },
    sessionStorage,
    // the history is written away on pagehide so it survives a reload
    addEventListener: (type, fn) => {
      windowListeners[type] = fn;
    },
    removeEventListener: (type) => {
      delete windowListeners[type];
    },
  };

  const { module } = loadModule("devtools/Recorder.js", {
    // devtools/Persist.js (the sessionStorage access) is loaded for real:
    // every other dependency is stubbed below, so autoLoad reaches only
    // that
    autoLoad: true,
    deps: {
      "z2ui5/core/Lib": Lib,
    },
    sandbox: {
      window: windowStub,
      performance: performanceStub,
      PerformanceObserver: PerformanceObserverStub,
    },
  });

  // Append a finished backend request to the Resource Timing buffer.
  function addEntry({ start, end, bytes = 0 }) {
    entries.push({
      name: BACKEND_URL,
      startTime: start,
      responseEnd: end,
      decodedBodySize: bytes,
    });
  }

  // A finished backend request the full resource buffer dropped: only the
  // observer has it, queued for its next callback task.
  function queueForObserver({ start, end, bytes = 0 }) {
    queued.push({
      name: BACKEND_URL,
      startTime: start,
      responseEnd: end,
      decodedBodySize: bytes,
    });
  }

  // Hand the buffered entries to the observer, the way the browser does
  // when its callback task runs.
  function deliverToObserver() {
    if (observerCallback) observerCallback({ getEntries: () => entries });
  }

  function fireAfterRendering() {
    for (const fn of state.onAfterRendering || []) fn();
  }

  // What the tools show of the records - devtools/History.js, loaded for
  // real on THIS recorder (and the real Format and Diff), so the specs
  // below read the text the way the History and diff tabs do.
  const History = loadModule("devtools/History.js", {
    autoLoad: true,
    deps: { "z2ui5/core/Lib": Lib, "z2ui5/devtools/Recorder": module },
    sandbox: { window: windowStub },
  }).module;

  return {
    Recorder: module,
    History,
    ctx,
    state,
    clock,
    storage,
    // Lib.logError's ring, page-wide - what the render hook logs into
    logged: Lib.errors,
    addEntry,
    queueForObserver,
    queued,
    deliverToObserver,
    fireAfterRendering,
    pagehide: () => windowListeners.pagehide?.(),
  };
}

// A response as Server.readHttp parks it in ctx.state.responseData.
function fakeResponse({
  id = "draft-new",
  app = "ZCL_APP",
  views = {},
  custom = [],
  model = undefined,
} = {}) {
  return {
    S_FRONT: { ID: id, APP: app, VIEWS: views, ACTIONS: custom },
    MODEL: model,
  };
}

function fakeRequest({ event = "SAVE", id = "draft-prev", model } = {}) {
  const body = { S_FRONT: { EVENT: event, ID: id } };
  if (model !== undefined) body.MODEL = model;
  return body;
}

test.describe("Tier 1 - metadata", () => {
  test("records one roundtrip with timing, sizes and action counts", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);

    h.state.oBody = fakeRequest({ event: "SAVE" });
    h.state.responseData = fakeResponse({
      views: { MAIN: { XML: "<View/>" }, POPUP: { DESTROY: true } },
      custom: ["c"],
    });
    h.addEntry({ start: 100, end: 180, bytes: 2048 });
    h.clock.value = 200;
    h.fireAfterRendering();

    const [record] = h.Recorder.getRecords(h.ctx);
    expect(record.seq).toBe(1);
    expect(record.event).toBe("SAVE");
    expect(record.idSent).toBe("draft-prev");
    expect(record.idReceived).toBe("draft-new");
    expect(record.app).toBe("ZCL_APP");
    expect(record.backendMs).toBe(80);
    expect(record.renderMs).toBe(20);
    expect(record.totalMs).toBe(100);
    expect(record.respBytes).toBe(2048);
    expect(record.viewCount).toBe(2);
    expect(record.actionCount).toBe(1);
    expect(record.rendered).toBe(true);
  });

  test("measures the serialized request size", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    const body = fakeRequest({ model: { NAME: "abc" } });
    h.state.oBody = body;
    h.state.responseData = fakeResponse();
    h.fireAfterRendering();

    const [record] = h.Recorder.getRecords(h.ctx);
    expect(record.reqBytes).toBe(JSON.stringify({ value: body }).length);
  });

  // Server.readHttp parks the measure of the body it sent as a FUNCTION
  // (Lib.lazyByteLength) - the count is a copy of the body and is paid
  // here, on the first call, never on the request's own way out
  test("takes the request size from the lazy measure Server parked", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    let calls = 0;
    h.state.lastRequestBytes = () => {
      calls += 1;
      return 4711;
    };
    h.state.oBody = fakeRequest({ model: { NAME: "abc" } });
    h.state.responseData = fakeResponse();
    h.fireAfterRendering();

    const [record] = h.Recorder.getRecords(h.ctx);
    expect(record.reqBytes).toBe(4711);
    expect(calls).toBe(1);
  });

  test("keeps no payloads unless recording is switched on", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse({ model: { A: 1 } });
    h.fireAfterRendering();

    const [record] = h.Recorder.getRecords(h.ctx);
    expect(h.Recorder.isRecordingPayloads()).toBe(false);
    expect(record.request).toBe(null);
    expect(record.response).toBe(null);
  });

  test("records a roundtrip even without any Resource Timing entry", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.state.oBody = fakeRequest({ event: "REFRESH" });
    h.state.responseData = fakeResponse();
    h.fireAfterRendering();

    const [record] = h.Recorder.getRecords(h.ctx);
    expect(record.event).toBe("REFRESH");
    expect(record.backendMs).toBe(null);
    expect(record.respBytes).toBe(null);
    expect(record.rendered).toBe(true);
  });

  test("caps the ring at MAX_RECORDS and keeps the running numbers", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    const max = h.Recorder._internals.MAX_RECORDS;
    for (let i = 0; i < max + 5; i++) {
      h.state.oBody = fakeRequest({ event: `E${i}` });
      h.state.responseData = fakeResponse();
      h.fireAfterRendering();
    }
    const list = h.Recorder.getRecords(h.ctx);
    expect(list.length).toBe(max);
    // the ring dropped the first five, so numbering starts at 6
    expect(list[0].seq).toBe(6);
    expect(list[list.length - 1].seq).toBe(max + 5);
  });
});

test.describe("network pairing", () => {
  test("a request that never rendered is kept as its own row", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    // an aborted / failed roundtrip: observed on the wire, no render
    h.addEntry({ start: 10, end: 20, bytes: 64 });
    h.deliverToObserver();
    // far enough past UNPAIRED_FLUSH_MS that no render can still be coming
    h.clock.value = 10000;

    const list = h.Recorder.getRecords(h.ctx);
    expect(list.length).toBe(1);
    expect(list[0].rendered).toBe(false);
    expect(list[0].backendMs).toBe(10);
    expect(list[0].respBytes).toBe(64);
    // stamped with the time the request went OUT (origin + its start mark),
    // not with the time of the flush seconds later
    expect(list[0].ts).toBe("2026-01-01T12:00:00.010Z");
    expect(h.History.formatHistory(h.ctx)).toContain("(no render)");
  });

  // The flush appends, but the roundtrip it records happened BEFORE the
  // renders written since - it takes its place in time, so the history reads
  // in the order things happened
  test("a flushed unrendered row sorts by its own time, not by the flush", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.addEntry({ start: 10, end: 20, bytes: 64 }); // fails, never renders
    h.deliverToObserver();
    h.addEntry({ start: 30, end: 40, bytes: 64 });
    h.deliverToObserver();
    h.clock.value = 45;
    h.fireAfterRendering(); // pairs with the second, flushes the first
    h.addEntry({ start: 50, end: 60, bytes: 64 });
    h.deliverToObserver();
    h.clock.value = 65;
    h.fireAfterRendering();

    const list = h.Recorder.getRecords(h.ctx);
    expect(list.map((r) => r.rendered)).toEqual([false, true, true]);
    expect(list.map((r) => r.ts)).toEqual([...list.map((r) => r.ts)].sort());
  });

  test("pairs the render with the request that finished before it", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    // an older, superseded request plus the one that actually rendered
    h.addEntry({ start: 10, end: 20, bytes: 10 });
    h.addEntry({ start: 100, end: 150, bytes: 500 });
    h.state.oBody = fakeRequest({ event: "GO" });
    h.state.responseData = fakeResponse();
    h.clock.value = 170;
    h.fireAfterRendering();

    const list = h.Recorder.getRecords(h.ctx);
    expect(list.length).toBe(2);
    // the superseded one is flushed first, keeping the timeline in order
    expect(list[0].rendered).toBe(false);
    expect(list[1].event).toBe("GO");
    expect(list[1].backendMs).toBe(50);
    expect(list[1].renderMs).toBe(20);
  });

  test("does not consume the same entry twice from both sources", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.addEntry({ start: 100, end: 150, bytes: 500 });
    // observer delivers first, then the render path sweeps synchronously
    h.deliverToObserver();
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse();
    h.clock.value = 160;
    h.fireAfterRendering();

    const list = h.Recorder.getRecords(h.ctx);
    expect(list.length).toBe(1);
    expect(list[0].rendered).toBe(true);
    expect(list[0].backendMs).toBe(50);
  });
});

// Once the browser's resource buffer is full, a new entry reaches the
// observer alone - in a callback task that runs AFTER the render. The render
// found nothing, and the entry was later flushed as a roundtrip that never
// rendered: a failure that did not happen.
test.describe("a full resource buffer", () => {
  test("the render takes its entry from the observer's queue", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.queueForObserver({ start: 100, end: 150, bytes: 500 });
    h.state.oBody = fakeRequest({ event: "GO" });
    h.state.responseData = fakeResponse();
    h.clock.value = 170;
    h.fireAfterRendering();
    expect(h.queued.length).toBe(0);

    // long after, when the history is read: still the one rendered row
    h.clock.value = 60000;
    const list = h.Recorder.getRecords(h.ctx);
    expect(list.length).toBe(1);
    expect(list[0].rendered).toBe(true);
    expect(list[0].event).toBe("GO");
    expect(list[0].backendMs).toBe(50);
    expect(list[0].respBytes).toBe(500);
  });

  test("an entry both sources hold is taken once, in the order of the requests", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    // the buffer still had the older one, the queue has both
    h.addEntry({ start: 10, end: 20, bytes: 10 });
    h.queueForObserver({ start: 10, end: 20, bytes: 10 });
    h.queueForObserver({ start: 100, end: 150, bytes: 500 });
    h.state.oBody = fakeRequest({ event: "GO" });
    h.state.responseData = fakeResponse();
    h.clock.value = 170;
    h.fireAfterRendering();
    const list = h.Recorder.getRecords(h.ctx);
    expect(list.map((r) => r.rendered)).toEqual([false, true]);
    expect(list[1].backendMs).toBe(50);
  });
});

test.describe("Tier 2 - payloads", () => {
  test("retains request and response once switched on", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.Recorder.setRecordingPayloads(h.ctx, true);
    expect(h.Recorder.isRecordingPayloads()).toBe(true);

    const body = fakeRequest();
    const response = fakeResponse({ model: { A: 1 } });
    h.state.oBody = body;
    h.state.responseData = response;
    h.fireAfterRendering();

    const [record] = h.Recorder.getRecords(h.ctx);
    // plain references, no clone - see the module header
    expect(record.request).toBe(body);
    expect(record.response).toBe(response);
  });

  test("the flag survives in sessionStorage", () => {
    const storage = {};
    const h = loadRecorder({ storage });
    h.Recorder.setRecordingPayloads(h.ctx, true);
    expect(storage[h.Recorder._internals.PAYLOAD_FLAG_KEY]).toBe("X");

    // a fresh module instance (page reload) sees the same flag
    const h2 = loadRecorder({ storage });
    expect(h2.Recorder.isRecordingPayloads()).toBe(true);
  });

  test("switching off drops what was already retained", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.Recorder.setRecordingPayloads(h.ctx, true);
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse({ model: { A: 1 } });
    h.fireAfterRendering();
    expect(h.Recorder.getRecords(h.ctx)[0].response).not.toBe(null);

    h.Recorder.setRecordingPayloads(h.ctx, false);
    const [record] = h.Recorder.getRecords(h.ctx);
    expect(record.request).toBe(null);
    expect(record.response).toBe(null);
    // the metadata row survives the payload drop
    expect(record.rendered).toBe(true);
  });

  test("evicts the oldest payloads when the byte budget is exceeded", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.Recorder.setRecordingPayloads(h.ctx, true);
    const budget = h.Recorder._internals.PAYLOAD_BUDGET_BYTES;
    // three roundtrips of ~60% of the budget each: the first must go
    const chunk = Math.round(budget * 0.6);
    for (let i = 0; i < 3; i++) {
      h.state.oBody = fakeRequest({ event: `E${i}` });
      h.state.responseData = fakeResponse({ model: { A: i } });
      h.addEntry({ start: i * 100, end: i * 100 + 10, bytes: chunk });
      h.clock.value = i * 100 + 20;
      h.fireAfterRendering();
    }
    const list = h.Recorder.getRecords(h.ctx);
    expect(list[0].response).toBe(null);
    expect(list[0].payloadEvicted).toBe(true);
    // the newest is always kept
    expect(list[list.length - 1].response).not.toBe(null);
    expect(h.History.formatHistory(h.ctx)).toContain("evicted");
  });

  test("a response Resource Timing cannot size still counts against the budget", () => {
    const storage = {};
    const h = loadRecorder({ storage });
    h.Recorder.install(h.ctx);
    h.Recorder.setRecordingPayloads(h.ctx, true);
    const budget = h.Recorder._internals.PAYLOAD_BUDGET_BYTES;
    // no Resource Timing entry at all (none paired, or a cross-origin
    // backend reporting decodedBodySize 0): respBytes stays unknown, and
    // three responses of ~60% of the budget each used to count as nothing
    const big = "x".repeat(Math.round(budget * 0.6));
    for (let i = 0; i < 3; i++) {
      h.state.oBody = fakeRequest({ event: `E${i}` });
      h.state.responseData = fakeResponse({ model: { BIG: big, I: i } });
      h.fireAfterRendering();
    }
    const list = h.Recorder.getRecords(h.ctx);
    // the size shown stays the browser's - unknown
    expect(list[0].respBytes).toBe(null);
    expect(list[0].response).toBe(null);
    expect(list[0].payloadEvicted).toBe(true);
    expect(list[list.length - 1].response).not.toBe(null);
    // the measure is budget bookkeeping, not carried into the next load
    h.pagehide();
    const stored = Object.values(storage).find((v) => v.includes('"seq"'));
    expect(stored).toBeTruthy();
    expect(stored).not.toContain("respPayloadBytes");
  });

  test("a response is not measured with payload recording off", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse({ model: { A: 1 } });
    h.fireAfterRendering();
    expect(h.Recorder.getRecords(h.ctx)[0].respPayloadBytes).toBe(null);
  });
});

test.describe("model diff", () => {
  function recordTwo(h, modelA, modelB) {
    h.Recorder.setRecordingPayloads(h.ctx, true);
    h.state.oBody = fakeRequest({ event: "FIRST" });
    h.state.responseData = fakeResponse({ model: modelA });
    h.fireAfterRendering();
    h.state.oBody = fakeRequest({ event: "SECOND" });
    h.state.responseData = fakeResponse({ model: modelB });
    h.fireAfterRendering();
  }

  test("reports changed, added and removed paths", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    recordTwo(
      h,
      { NAME: "old", GONE: 1, KEEP: "same" },
      { NAME: "new", ADDED: 2, KEEP: "same" },
    );
    const diff = h.History.formatModelDiff(h.ctx);
    expect(diff).toContain("~ /NAME");
    expect(diff).toContain("before: old");
    expect(diff).toContain("after:  new");
    expect(diff).toContain("+ /ADDED");
    expect(diff).toContain("- /GONE");
    expect(diff).not.toContain("/KEEP");
  });

  test("walks into table rows", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    recordTwo(
      h,
      { TAB: [{ COL: "a" }, { COL: "b" }] },
      { TAB: [{ COL: "a" }, { COL: "z" }] },
    );
    const diff = h.History.formatModelDiff(h.ctx);
    expect(diff).toContain("~ /TAB/1/COL");
    expect(diff).toContain("after:  z");
  });

  test("a MODEL_PATCH response is shown as what it changed", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    recordTwo(h, { NAME: "a" }, { NAME: "b" });
    h.state.oBody = fakeRequest({ event: "THIRD" });
    h.state.responseData = {
      ...fakeResponse(),
      MODEL_PATCH: {
        BASE_ID: "draft-new",
        SET: { TITLE: "patched", PASSWORD: "hunter2" },
        CELLS: { TAB: { LENGTH: 2, SET: [[1, "COL", "z"]] } },
      },
    };
    h.fireAfterRendering();
    const diff = h.History.formatModelDiff(h.ctx);
    expect(diff).toContain("THIRD");
    expect(diff).toContain("~ /TITLE");
    expect(diff).toContain("after:  patched");
    expect(diff).toContain("~ /TAB/1/COL");
    expect(diff).toContain("after:  z");
    // not the older pair, and no secret
    expect(diff).not.toContain("/NAME");
    expect(diff).toContain("~ /PASSWORD");
    expect(diff).not.toContain("hunter2");
  });

  test("a response without a MODEL changed nothing - it is not compared", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    recordTwo(h, { NAME: "a" }, { NAME: "b" });
    h.state.oBody = fakeRequest({ event: "THIRD" });
    h.state.responseData = fakeResponse();
    h.fireAfterRendering();
    const diff = h.History.formatModelDiff(h.ctx);
    expect(diff).toContain("~ /NAME");
    expect(diff).not.toContain("- /");
  });

  test("says so when both responses carry the same model", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    recordTwo(h, { A: 1 }, { A: 1 });
    expect(h.History.formatModelDiff(h.ctx)).toContain("identical MODEL");
  });

  test("explains what to do when payload recording is off", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse({ model: { A: 1 } });
    h.fireAfterRendering();
    expect(h.History.formatModelDiff(h.ctx)).toContain("needs payload recording");
  });

  test("explains what to do with only one recorded response", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.Recorder.setRecordingPayloads(h.ctx, true);
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse({ model: { A: 1 } });
    h.fireAfterRendering();
    expect(h.History.formatModelDiff(h.ctx)).toContain("needs two");
  });
});

test.describe("lifecycle", () => {
  test("install is idempotent and registers exactly one hook", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.Recorder.install(h.ctx);
    expect(h.state.onAfterRendering.length).toBe(1);
  });

  test("uninstall unregisters the hook and clears the history", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse();
    h.fireAfterRendering();
    expect(h.Recorder.getRecords(h.ctx).length).toBe(1);

    h.Recorder.uninstall(h.ctx);
    expect(h.state.onAfterRendering.length).toBe(0);
    expect(h.Recorder.getRecords(h.ctx).length).toBe(0);
    expect(h.ctx.devtools.recorder).toBe(null);
  });

  // Two z2ui5 components on one page: each context records its own
  // roundtrips through its own render hook, and uninstalling one leaves
  // the other's history and hook alone.
  test("two contexts record independently, and one uninstall leaves the other", () => {
    const h = loadRecorder();
    const other = loadLib({
      state: { responseData: null, oBody: null, url: BACKEND_PATH },
    });
    h.Recorder.install(h.ctx);
    h.Recorder.install(other.ctx);
    expect(h.ctx.devtools.recorder).not.toBe(other.ctx.devtools.recorder);

    h.state.oBody = fakeRequest({ event: "MINE" });
    h.state.responseData = fakeResponse();
    h.fireAfterRendering();
    other.state.oBody = fakeRequest({ event: "THEIRS" });
    other.state.responseData = fakeResponse();
    for (const fn of other.state.onAfterRendering) fn();
    for (const fn of other.state.onAfterRendering) fn();

    expect(h.Recorder.getRecords(h.ctx).map((r) => r.event)).toEqual(["MINE"]);
    expect(h.Recorder.getRecords(other.ctx).map((r) => r.event)).toEqual([
      "THEIRS",
      "THEIRS",
    ]);

    h.Recorder.uninstall(other.ctx);
    expect(other.state.onAfterRendering.length).toBe(0);
    expect(h.Recorder.getRecords(other.ctx)).toEqual([]);
    expect(h.state.onAfterRendering.length).toBe(1);
    expect(h.Recorder.getRecords(h.ctx).length).toBe(1);
  });

  // Resource Timing is page-wide and both components talk to one endpoint:
  // the roundtrip of the one is no failed roundtrip of the other.
  test("a request another context rendered is no unrendered roundtrip", () => {
    const h = loadRecorder();
    const other = loadLib({
      state: { responseData: null, oBody: null, url: BACKEND_PATH },
    });
    h.Recorder.install(h.ctx);
    h.Recorder.install(other.ctx);
    const roundtrip = (state, start) => {
      h.addEntry({ start, end: start + 100 });
      h.clock.value = start + 150;
      state.oBody = fakeRequest();
      state.responseData = fakeResponse();
      for (const fn of state.onAfterRendering) fn();
    };
    roundtrip(h.state, 1000);
    roundtrip(h.state, 2000);
    roundtrip(other.state, 3000);
    h.clock.value = 20000;
    h.deliverToObserver();
    expect(h.Recorder.getRecords(h.ctx).map((r) => r.rendered)).toEqual([
      true,
      true,
    ]);
    const [own, ...rest] = h.Recorder.getRecords(other.ctx);
    expect(rest).toEqual([]);
    expect(own.rendered).toBe(true);
    expect(own.backendMs).toBe(100);
  });

  test("a re-launch does not replay the rendered requests of the app before", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.addEntry({ start: 1000, end: 1100 });
    h.clock.value = 1150;
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse();
    h.fireAfterRendering();
    h.Recorder.uninstall(h.ctx);

    h.Recorder.install(h.ctx);
    // what `buffered: true` hands the new observer
    h.deliverToObserver();
    h.addEntry({ start: 9000, end: 9100 });
    h.clock.value = 9150;
    h.fireAfterRendering();
    expect(h.Recorder.getRecords(h.ctx).map((r) => r.rendered)).toEqual([true]);
  });

  test("a throwing state never propagates out of the hook", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    // a body that cannot be serialized must not take the roundtrip down
    const circular = { S_FRONT: { EVENT: "X", ID: "1" } };
    circular.self = circular;
    h.state.oBody = circular;
    h.state.responseData = fakeResponse();
    h.fireAfterRendering();

    const [record] = h.Recorder.getRecords(h.ctx);
    expect(record.event).toBe("X");
    expect(record.reqBytes).toBe(null);
  });
});

test.describe("history rendering", () => {
  test("renders an empty history without a table", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    const text = h.History.formatHistory(h.ctx);
    expect(text).toContain("no roundtrip recorded yet");
    expect(text).toContain("Payload recording: OFF");
  });

  test("renders one row per roundtrip with the event name", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.state.oBody = fakeRequest({ event: "BUTTON_SAVE" });
    h.state.responseData = fakeResponse();
    h.fireAfterRendering();
    const text = h.History.formatHistory(h.ctx);
    expect(text).toContain("BUTTON_SAVE");
    expect(text).toContain("TOTAL");
  });

  test("summarises the timings so one slow event stands out", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    const rt = (event, start, end, bytes) => {
      h.state.oBody = fakeRequest({ event });
      h.state.responseData = fakeResponse();
      h.addEntry({ start, end, bytes });
      h.clock.value = end + 5;
      h.fireAfterRendering();
    };
    rt("FAST_A", 0, 20, 100);
    rt("SLOW", 100, 1100, 900000);
    rt("FAST_B", 2000, 2020, 100);

    const text = h.History.formatHistory(h.ctx);
    expect(text).toContain("Summary");
    // avg over 20/1000/20 ms
    expect(text).toContain("avg 347 ms over 3 roundtrip(s)");
    expect(text).toContain("slowest #2 SLOW at 1000 ms");
    expect(text).toContain("largest #2 SLOW");
  });

  test("the summary counts the roundtrips that never rendered", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.state.oBody = fakeRequest({ event: "OK" });
    h.state.responseData = fakeResponse();
    h.addEntry({ start: 0, end: 10, bytes: 10 });
    h.clock.value = 20;
    h.fireAfterRendering();
    // a roundtrip observed on the wire that never rendered
    h.addEntry({ start: 100, end: 110, bytes: 10 });
    h.deliverToObserver();
    h.clock.value = 20000;

    expect(h.History.formatHistory(h.ctx)).toContain(
      "1 roundtrip(s) never reached the render phase",
    );
  });

  test("labels the app start roundtrip, which carries no event", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.state.oBody = {};
    h.state.responseData = fakeResponse();
    h.fireAfterRendering();
    expect(h.History.formatHistory(h.ctx)).toContain("(start)");
  });
});

test.describe("surviving a page reload", () => {
  test("writes nothing away for a user the error details are hidden from", () => {
    const storage = {};
    const first = loadRecorder({ storage });
    first.Recorder.install(first.ctx);
    first.state.oBody = fakeRequest({ event: "HIDDEN" });
    first.state.responseData = fakeResponse();
    first.fireAfterRendering();
    first.state.errorDetailsHidden = true;
    first.pagehide();

    const second = loadRecorder({ storage });
    second.Recorder.install(second.ctx);
    expect(second.Recorder.getRecords(second.ctx).length).toBe(0);
  });

  test("writes the metadata away on pagehide and reads it back", () => {
    const storage = {};
    const first = loadRecorder({ storage });
    first.Recorder.install(first.ctx);
    first.state.oBody = fakeRequest({ event: "BEFORE_RELOAD" });
    first.state.responseData = fakeResponse();
    first.fireAfterRendering();
    first.pagehide();

    // a fresh module instance, as after the reload
    const second = loadRecorder({ storage });
    second.Recorder.install(second.ctx);
    const list = second.Recorder.getRecords(second.ctx);
    expect(list.length).toBe(1);
    expect(list[0].event).toBe("BEFORE_RELOAD");
    expect(list[0].previousLoad).toBe(true);
    const text = second.History.formatHistory(second.ctx);
    expect(text).toContain("PREVIOUS page");
    // the '*' footnote appears only on such a session, and it must not land
    // between the two halves of the sentence above it
    const lines = text.split("\n");
    const first_half = lines.findIndex((line) => line.includes("ACT ="));
    expect(lines[first_half + 1]).toContain("(error response");
    expect(lines[first_half + 2]).toContain("A '*' after the number");
  });

  test("the roundtrip that never rendered travels too", () => {
    // it fails, the user presses F5: that one is what the history is for
    const storage = {};
    const first = loadRecorder({ storage });
    first.Recorder.install(first.ctx);
    first.addEntry({ start: 10, end: 20, bytes: 64 });
    first.pagehide();

    const second = loadRecorder({ storage });
    second.Recorder.install(second.ctx);
    const list = second.Recorder.getRecords(second.ctx);
    expect(list.length).toBe(1);
    expect(list[0].previousLoad).toBe(true);
  });

  test("payloads never travel - only the metadata does", () => {
    const storage = {};
    const first = loadRecorder({ storage });
    first.Recorder.install(first.ctx);
    first.Recorder.setRecordingPayloads(first.ctx, true);
    first.state.oBody = fakeRequest();
    first.state.responseData = fakeResponse({ model: { A: 1 } });
    first.fireAfterRendering();
    first.pagehide();

    const second = loadRecorder({ storage });
    second.Recorder.install(second.ctx);
    const [record] = second.Recorder.getRecords(second.ctx);
    expect(record.response).toBe(undefined);
    expect(record.rendered).toBe(true);
  });

  test("numbering continues after the restored records", () => {
    const storage = {};
    const first = loadRecorder({ storage });
    first.Recorder.install(first.ctx);
    for (let i = 0; i < 3; i++) {
      first.state.oBody = fakeRequest({ event: `E${i}` });
      first.state.responseData = fakeResponse();
      first.fireAfterRendering();
    }
    first.pagehide();

    const second = loadRecorder({ storage });
    second.Recorder.install(second.ctx);
    second.state.oBody = fakeRequest({ event: "AFTER" });
    second.state.responseData = fakeResponse();
    second.fireAfterRendering();
    const list = second.Recorder.getRecords(second.ctx);
    expect(list[list.length - 1].seq).toBe(4);
  });

  test("the stored entry is consumed, not replayed on every load", () => {
    const storage = {};
    const first = loadRecorder({ storage });
    first.Recorder.install(first.ctx);
    first.state.oBody = fakeRequest();
    first.state.responseData = fakeResponse();
    first.fireAfterRendering();
    first.pagehide();

    const second = loadRecorder({ storage });
    second.Recorder.install(second.ctx);
    const third = loadRecorder({ storage });
    third.Recorder.install(third.ctx);
    expect(third.Recorder.getRecords(third.ctx).length).toBe(0);
  });
});

test.describe("app navigation", () => {
  test("reconstructs the app hops observed in this session", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    const hop = (app, event) => {
      h.state.oBody = fakeRequest({ event });
      h.state.responseData = fakeResponse({ app });
      h.fireAfterRendering();
    };
    hop("ZCL_START", "");
    hop("ZCL_START", "SEARCH");
    hop("ZCL_DETAIL", "OPEN_ITEM");
    hop("ZCL_START", "BACK");

    const text = h.History.formatHistory(h.ctx);
    expect(text).toContain("App navigation observed this session");
    expect(text).toContain("start ZCL_START");
    expect(text).toContain("ZCL_START -> ZCL_DETAIL");
    expect(text).toContain("via OPEN_ITEM");
    expect(text).toContain("ZCL_DETAIL -> ZCL_START");
  });

  test("a session that never left one app reports no navigation", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse({ app: "ZCL_ONLY" });
    h.fireAfterRendering();
    expect(h.History.formatHistory(h.ctx)).not.toContain("App navigation");
  });
});

test.describe("view diff", () => {
  const display = (xml) => ({ MAIN: { XML: xml } });

  function recordViews(h, xmlA, xmlB) {
    h.Recorder.setRecordingPayloads(h.ctx, true);
    h.state.oBody = fakeRequest({ event: "FIRST" });
    h.state.responseData = fakeResponse({ views: display(xmlA) });
    h.fireAfterRendering();
    h.state.oBody = fakeRequest({ event: "SECOND" });
    h.state.responseData = fakeResponse({ views: display(xmlB) });
    h.fireAfterRendering();
  }

  test("reports an inserted control as an addition", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    recordViews(
      h,
      "<View><Button text='a'/><Input/></View>",
      "<View><Button text='a'/><Text text='new'/><Input/></View>",
    );
    const diff = h.History.formatViewDiff(h.ctx);
    expect(diff).toContain("+");
    expect(diff).toContain("Text text='new'");
    // the unchanged lines are not listed
    expect(diff).not.toContain("- <Input/>");
  });

  test("reports a changed attribute as a removal plus an addition", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    recordViews(
      h,
      "<View><Button text='old'/></View>",
      "<View><Button text='new'/></View>",
    );
    const diff = h.History.formatViewDiff(h.ctx);
    expect(diff).toContain("Button text='old'");
    expect(diff).toContain("Button text='new'");
  });

  test("says so when only the start of the views was compared", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    const rows = "<A/>".repeat(4100);
    recordViews(h, `<View>${rows}<B/></View>`, `<View>${rows}<C/></View>`);
    expect(h.History.formatViewDiff(h.ctx)).toContain("only the first 4000 lines");
  });

  test("says so when the two rebuilds are identical", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    recordViews(h, "<View><A/></View>", "<View><A/></View>");
    expect(h.History.formatViewDiff(h.ctx)).toContain("identical view XML");
  });

  test("a roundtrip that only pushed the model does not count", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.Recorder.setRecordingPayloads(h.ctx, true);
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse({ views: display("<View/>") });
    h.fireAfterRendering();
    // second roundtrip rebuilds nothing
    h.state.oBody = fakeRequest();
    h.state.responseData = fakeResponse({ views: {} });
    h.fireAfterRendering();
    expect(h.History.formatViewDiff(h.ctx)).toContain("needs two");
  });

  test("explains what to do when payload recording is off", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    expect(h.History.formatViewDiff(h.ctx)).toContain("needs payload recording");
  });

  test("ignores a display into another slot", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.Recorder.setRecordingPayloads(h.ctx, true);
    for (const xml of ["<Dialog a=1/>", "<Dialog a=2/>"]) {
      h.state.oBody = fakeRequest();
      h.state.responseData = fakeResponse({
        views: { POPUP: { XML: xml } },
      });
      h.fireAfterRendering();
    }
    expect(h.History.formatViewDiff(h.ctx)).toContain("needs two");
  });
});

// message_toast_display / message_box_display write the call bare; only a
// follow_up_action( control_global ) puts CONTROL_GLOBAL in front of it
test("records the messages of both wire forms", () => {
  const h = loadRecorder();
  h.Recorder.install(h.ctx);
  h.state.oBody = fakeRequest();
  h.state.responseData = fakeResponse({
    custom: [
      ["MESSAGE_TOAST", "show", "Saved"],
      ["CONTROL_GLOBAL", "MESSAGE_BOX", "error", "Failed"],
    ],
  });
  h.fireAfterRendering();
  const [record] = h.Recorder.getRecords(h.ctx);
  expect(record.messages).toEqual([
    { target: "MESSAGE_TOAST", method: "show", text: "Saved" },
    { target: "MESSAGE_BOX", method: "error", text: "Failed" },
  ]);
});

test.describe("secrets", () => {
  test("the model diff masks a changed secret and the secret fields of an added structure", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.Recorder.setRecordingPayloads(h.ctx, true);
    h.state.oBody = fakeRequest({ event: "FIRST" });
    h.state.responseData = fakeResponse({ model: { PASSWORD: "old-pw", NAME: "a" } });
    h.fireAfterRendering();
    h.state.oBody = fakeRequest({ event: "SECOND" });
    h.state.responseData = fakeResponse({
      model: { PASSWORD: "new-pw", NAME: "b", S_LOGIN: { USER: "u", PWD: "pw2" } },
    });
    h.fireAfterRendering();
    const diff = h.History.formatModelDiff(h.ctx);
    // still reported as a change - only its values are hidden
    expect(diff).toContain("~ /PASSWORD");
    expect(diff).toContain("+ /S_LOGIN");
    for (const secret of ["old-pw", "new-pw", "pw2"]) {
      expect(diff).not.toContain(secret);
    }
    expect(diff).toContain("after:  b");
  });

  test("the history download carries no secret, an event argument included", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.Recorder.setRecordingPayloads(h.ctx, true);
    const body = fakeRequest({ event: "LOGIN", model: { MV_PASSWORD: "hunter2" } });
    body.S_FRONT.T_EVENT_ARG = ["hunter2", "keep-me"];
    h.state.oBody = body;
    h.state.responseData = fakeResponse({ model: { MV_PASSWORD: "hunter2" } });
    h.fireAfterRendering();
    const json = h.History.exportJson(h.ctx);
    expect(json).not.toContain("hunter2");
    expect(json).toContain("keep-me");
    // the live record is untouched - the export masks a copy
    const list = h.Recorder.getRecords(h.ctx);
    expect(list[list.length - 1].request.MODEL.MV_PASSWORD).toBe("hunter2");
  });

  // A bare TOKEN in the secret test masked the token table of a
  // MultiInput and its counter, and every string equal to a secret was
  // masked anywhere - a password "EQ" hid every range option EQ.
  test("the history download keeps token tables and values equal to a short secret", () => {
    const h = loadRecorder();
    h.Recorder.install(h.ctx);
    h.Recorder.setRecordingPayloads(h.ctx, true);
    const body = fakeRequest({
      event: "LOGIN",
      model: {
        MT_TOKEN: [{ KEY: "EQ", TEXT: "1000" }],
        TOKEN_COUNT: 3,
        PLANT: "1000",
        OPTION: "EQ",
        MV_PASSWORD: "EQ",
      },
    });
    body.S_FRONT.T_EVENT_ARG = ["EQ"];
    h.state.oBody = body;
    h.state.responseData = fakeResponse({ model: { PLANT: "1000" } });
    h.fireAfterRendering();
    const { records } = JSON.parse(h.History.exportJson(h.ctx));
    const record = records[records.length - 1];
    const model = record.request.MODEL;
    expect(model.MT_TOKEN).toEqual([{ KEY: "EQ", TEXT: "1000" }]);
    expect(model.TOKEN_COUNT).toBe(3);
    expect(model.PLANT).toBe("1000");
    expect(model.OPTION).toBe("EQ");
    expect(model.MV_PASSWORD).toBe("***");
    expect(record.request.S_FRONT.T_EVENT_ARG).toEqual(["***"]);
  });
});
