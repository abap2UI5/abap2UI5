// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { specContext, bindContext, withBusy } = require("./loadLibModule");

// Tests the location cadence of Server.roundtrip: ORIGIN/PATHNAME/SEARCH are
// session-constant, so the backend stores them with the draft
// (z2ui5_cl_ui5_handler=>session_merge) and event roundtrips omit them. They
// still travel with every app-start-shaped request (no draft id) - the
// backend parses ?app_start= from SEARCH only there, and a route restore
// (Back/Forward) is exactly such a request. HASH carries the live routing
// state and goes out every time.

function loadServer(stateOverrides = {}) {
  const bodies = [];
  const cancels = [];
  // the cadence latch lives in core/Session.js - load the real module (a
  // fresh instance per test, so each test starts with an unsent location)
  const { module: Session } = loadModule("core/Session.js", {
    deps: {
      "sap/ui/Device": {
        system: {},
        browser: {},
        os: {},
        support: {},
        orientation: {},
        resize: {},
      },
      "z2ui5/core/Lib": { deriveSystemType: () => "" },
    },
    sandbox: {
      window: {
        location: {
          origin: "https://host",
          pathname: "/sap/bc/z2ui5",
          search: "?app_start=Z_MY_APP",
        },
      },
    },
  });
  // one context for both modules: Session keeps its latches on ctx.session,
  // Server reads the config off ctx.state
  const ctx = specContext({ oConfig: {}, ...stateOverrides });
  const { module: ServerModule } = loadModule("core/Server.js", {
    deps: {
      "z2ui5/core/Session": Session,
      "z2ui5/core/ScrollFocus": {
        getFocusInfo: () => undefined,
        getScrollInfo: () => undefined,
      },
      // restoreFromRoute hands the timer cancel to the shared helper - the
      // stub only records that it was asked (Lib's own spec proves it clears)
      "z2ui5/core/Lib": withBusy({
        cancelPendingTimers: () => cancels.push("cancelPendingTimers"),
      }, { show: () => {}, hide: () => {} }),
    },
    sandbox: {
      window: {
        location: {
          origin: "https://host",
          pathname: "/sap/bc/z2ui5",
          search: "?app_start=Z_MY_APP",
          hash: "#/route",
        },
      },
    },
  });
  // Capture what roundtrip hands to the HTTP layer instead of fetching. The
  // real readHttp confirms the request's token once the response wins its
  // stale guard - do the same here, so the latches advance exactly as they do
  // in the browser. `drop` simulates a request that never got there.
  let drop = false;
  ServerModule.readHttp = (_ctx, oBody, token, timerCarried) => {
    bodies.push(oBody);
    if (!drop) {
      Session.confirmSent(ctx, token);
      // the real confirm of the timer takeover, as readHttp calls it
      ServerModule._confirmTimerTaken(ctx, timerCarried);
    }
  };
  const Server = bindContext(ServerModule, ctx, [
    "roundtrip",
    "restoreFromRoute",
  ]);
  const dropNext = (v = true) => {
    drop = v;
  };
  return { Server, ServerModule, bodies, dropNext, cancels, ctx };
}

test("the first roundtrip carries the location, an event roundtrip omits it", () => {
  const { Server, bodies } = loadServer();

  Server.roundtrip({});
  Server.roundtrip({ ID: "DRAFT1" });

  expect(bodies[0].S_FRONT.ORIGIN).toBe("https://host");
  expect(bodies[0].S_FRONT.PATHNAME).toBe("/sap/bc/z2ui5");
  expect(bodies[0].S_FRONT.SEARCH).toBe("?app_start=Z_MY_APP");
  expect(bodies[1].S_FRONT.ORIGIN).toBeUndefined();
  expect(bodies[1].S_FRONT.PATHNAME).toBeUndefined();
  expect(bodies[1].S_FRONT.SEARCH).toBeUndefined();
  // the hash stays live on every request
  expect(bodies[0].S_FRONT.HASH).toBe("#/route");
  expect(bodies[1].S_FRONT.HASH).toBe("#/route");
});

// Embedded (state.embedded), the hash is the host's route - "#/route"
// here. The backend lets a hash route win over the app a start names
// (z2ui5_cl_ui5_handler=>request_json_to_abap), so a host route that
// read like "#/app/<CLASS>" would start that class instead of the host's
// app_start.
test("an embedded component does not report the host's hash", () => {
  const { Server, bodies } = loadServer({ ownsPage: false });

  Server.roundtrip({});
  Server.roundtrip({ ID: "DRAFT1" });

  expect(bodies[0].S_FRONT.HASH).toBeUndefined();
  expect(bodies[1].S_FRONT.HASH).toBeUndefined();
  // the location is not the hash - it still travels on its own cadence
  expect(bodies[0].S_FRONT.ORIGIN).toBe("https://host");
  expect(bodies[1].S_FRONT.ORIGIN).toBeUndefined();
});

// A host that handed the hash back (state.ownsPage) routes by nothing - a
// route in the hash is the app's own again, and a reload restores it.
test("an embedded component the host handed the hash to reports it", () => {
  const { Server, bodies } = loadServer({ ownsPage: true });

  Server.roundtrip({});
  Server.roundtrip({ ID: "DRAFT1" });

  expect(bodies[0].S_FRONT.HASH).toBe("#/route");
  expect(bodies[1].S_FRONT.HASH).toBe("#/route");
});

test("an app-start-shaped request re-sends the location (route restore)", () => {
  const { Server, bodies } = loadServer();

  Server.roundtrip({ ID: "DRAFT1" });
  // Back/Forward restore: empty body, no draft id - the backend takes the
  // first-start path and needs SEARCH/HASH to resolve the target
  Server.roundtrip({});

  expect(bodies[0].S_FRONT.ORIGIN).toBe("https://host");
  expect(bodies[1].S_FRONT.ORIGIN).toBe("https://host");
  expect(bodies[1].S_FRONT.SEARCH).toBe("?app_start=Z_MY_APP");
});

test("a dropped request does not latch the location - the next one re-sends it", () => {
  const { Server, bodies, dropNext } = loadServer();

  // an app started FROM a draft id: the location travels on a request that
  // already carries that id, so the app-start-shaped re-send does not apply
  dropNext();
  Server.roundtrip({ ID: "DRAFT1" });
  dropNext(false);
  Server.roundtrip({ ID: "DRAFT1" });

  expect(bodies[0].S_FRONT.ORIGIN).toBe("https://host");
  // the first request never reached the backend, so the second still carries it
  expect(bodies[1].S_FRONT.ORIGIN).toBe("https://host");
  expect(bodies[1].S_FRONT.PATHNAME).toBe("/sap/bc/z2ui5");

  Server.roundtrip({ ID: "DRAFT1" });
  expect(bodies[2].S_FRONT.ORIGIN).toBeUndefined();
});

// A restore is a new roundtrip, so the timers armed by the screen being left
// go with it - the same cancel View1.eB does before its own dispatch. This
// path had none, so a poll armed one Back ago kept ticking its old event into
// the app the restore had just brought up.
test("the Back/Forward restore cancels the timers of the screen it leaves", () => {
  const { Server, bodies, cancels } = loadServer();

  Server.restoreFromRoute();

  expect(cancels).toEqual(["cancelPendingTimers"]);
  // and it is still the app-start-shaped request the backend resolves the
  // route from
  expect(bodies).toHaveLength(1);
  expect(bodies[0].ID).toBeUndefined();
});

// The previous roundtrip's duration as the browser measured it
// (Server.readHttp, serverReadHttp.spec.js) travels with the next request
// for the backend's roundtrip monitor - and is left off until there is one.
test("the previous roundtrip's duration travels as MS_CLIENT_PREV", () => {
  const { Server, bodies } = loadServer();

  Server.roundtrip({});
  expect(bodies[0].S_FRONT.MS_CLIENT_PREV).toBeUndefined();

  const measured = loadServer({ lastRoundtripMs: 312 });
  measured.Server.roundtrip({ ID: "DRAFT1" });
  expect(measured.bodies[0].S_FRONT.MS_CLIENT_PREV).toBe(312);
});

// A START_TIMER / STOP_TIMER wired in a view took the timer slot over
// without a roundtrip (actions/ViewOps markTimerTaken): the next request
// says so once, and the backend drops the timer_set( ) declaration it
// believes runs.
test("a wired timer takeover travels once as TIMER_TAKEN", () => {
  const { Server, bodies, ctx } = loadServer({ timerTaken: 1 });

  Server.roundtrip({ ID: "DRAFT1" });
  Server.roundtrip({ ID: "DRAFT1" });

  expect(bodies[0].S_FRONT.TIMER_TAKEN).toBe(true);
  expect(bodies[1].S_FRONT.TIMER_TAKEN).toBeUndefined();
  expect(ctx.state.timerTaken).toBe(0);
});

// The mark is confirm-gated like the session latches: a request that is
// aborted or superseded (a Back/Forward restore aborts the one in flight)
// never told the backend, so the next request carries it again.
test("a timer takeover survives a request that never got there", () => {
  const { Server, bodies, dropNext, ctx } = loadServer({ timerTaken: 1 });

  dropNext();
  Server.roundtrip({ ID: "DRAFT1" });
  expect(ctx.state.timerTaken).toBe(1);
  dropNext(false);
  Server.roundtrip({});
  Server.roundtrip({ ID: "DRAFT1" });

  expect(bodies[0].S_FRONT.TIMER_TAKEN).toBe(true);
  expect(bodies[1].S_FRONT.TIMER_TAKEN).toBe(true);
  expect(bodies[2].S_FRONT.TIMER_TAKEN).toBeUndefined();
});

// A takeover made while the request reporting the previous one is in
// flight is a new generation: that request's success leaves it pending.
test("a takeover made while its report was in flight still travels", () => {
  const { Server, ServerModule, ctx } = loadServer({ timerTaken: 1 });
  // hold each request: built now, its success confirmed by the spec
  const sent = [];
  ServerModule.readHttp = (_ctx, oBody, _token, timerCarried) =>
    sent.push({ oBody, timerCarried });

  Server.roundtrip({ ID: "DRAFT1" });
  ctx.state.timerTaken += 1; // markTimerTaken while it is in flight
  ServerModule._confirmTimerTaken(ctx, sent[0].timerCarried);
  expect(ctx.state.timerTaken).toBe(2);

  Server.roundtrip({ ID: "DRAFT1" });
  expect(sent[1].oBody.S_FRONT.TIMER_TAKEN).toBe(true);
  ServerModule._confirmTimerTaken(ctx, sent[1].timerCarried);
  expect(ctx.state.timerTaken).toBe(0);
});

// What the hash asks an app start to restore travels PARSED: the router is
// the one reader of the hash's structure (Router.startRoute, handed over on
// ctx.router by Router.init), and the backend takes the values as they are.
test.describe("the route of an app start (S_FRONT.ROUTE)", () => {
  test("a request without a draft id carries what the router read", () => {
    const { Server, bodies, ctx } = loadServer();
    ctx.router.startRoute = () => ({ APP: "ZCL_X", DRAFT: "ABC123" });

    Server.roundtrip({});

    expect(bodies[0].S_FRONT.ROUTE).toEqual({ APP: "ZCL_X", DRAFT: "ABC123" });
    // the raw hash still travels - an app reads it
    expect(bodies[0].S_FRONT.HASH).toBe("#/route");
  });

  test("a draft an app start of this page failed with is left out", () => {
    // the overlay's Restart re-reads the same hash: the route's class starts
    // fresh instead of failing on the same draft again (readHttp marks it)
    const { Server, bodies, ctx } = loadServer();
    ctx.router.startRoute = () => ({ APP: "ZCL_X", DRAFT: "ABC123" });
    ctx.router.failedDraft = "ABC123";

    Server.roundtrip({});
    expect(bodies[0].S_FRONT.ROUTE).toEqual({ APP: "ZCL_X" });

    // another draft in the hash (a Back/Forward to another state) is asked for
    ctx.router.startRoute = () => ({ APP: "ZCL_X", DRAFT: "OTHER" });
    Server.roundtrip({});
    expect(bodies[1].S_FRONT.ROUTE).toEqual({ APP: "ZCL_X", DRAFT: "OTHER" });
  });

  test("an event roundtrip carries none - the draft id says where it continues", () => {
    const { Server, bodies, ctx } = loadServer();
    ctx.router.startRoute = () => ({ APP: "ZCL_X" });

    Server.roundtrip({ ID: "DRAFT1" });

    expect(bodies[0].S_FRONT.ROUTE).toBeUndefined();
  });

  test("a hash that names nothing, and a host's page, leave the key off", () => {
    const named = loadServer();
    named.ctx.router.startRoute = () => null;
    named.Server.roundtrip({});
    expect(named.bodies[0].S_FRONT.ROUTE).toBeUndefined();

    // on a host's page Router.init hands over no reader at all
    const embedded = loadServer();
    embedded.Server.roundtrip({});
    expect(embedded.bodies[0].S_FRONT.ROUTE).toBeUndefined();
  });
});
