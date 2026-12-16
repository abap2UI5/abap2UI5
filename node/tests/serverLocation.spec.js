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
  ServerModule.readHttp = (_ctx, oBody, token) => {
    bodies.push(oBody);
    if (!drop) Session.confirmSent(ctx, token);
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
});

// The location is the host's too. The backend reads the start app and the
// app's start parameters out of SEARCH (request_app_start,
// client->get_start_param) and check_launchpad_active out of PATHNAME and
// SEARCH, so a host page "?app_start=Z_MY_APP" - or a launchpad path - would
// reach the embedded app as its own. Nothing of the page URL travels: not on
// the first roundtrip, not on an app-start-shaped one (the area's app comes
// from the component data), and no latch is left behind that a later
// roundtrip would have to clear.
test("an embedded component does not report the host's location", () => {
  const { Server, bodies, ctx } = loadServer({ ownsPage: false });

  Server.roundtrip({});
  Server.roundtrip({ ID: "DRAFT1" });
  Server.roundtrip({});

  for (const body of bodies) {
    expect(body.S_FRONT.ORIGIN).toBeUndefined();
    expect(body.S_FRONT.PATHNAME).toBeUndefined();
    expect(body.S_FRONT.SEARCH).toBeUndefined();
  }
  expect(ctx.session.locationSent).toBeFalsy();
});

// A host that handed the hash back (state.ownsPage) routes by nothing - a
// route in the hash is the app's own again, and a reload restores it.
test("an embedded component the host handed the hash to reports it", () => {
  const { Server, bodies } = loadServer({ ownsPage: true });

  Server.roundtrip({});
  Server.roundtrip({ ID: "DRAFT1" });

  expect(bodies[0].S_FRONT.HASH).toBe("#/route");
  expect(bodies[1].S_FRONT.HASH).toBe("#/route");
  // and the location with it - the page is the app's
  expect(bodies[0].S_FRONT.ORIGIN).toBe("https://host");
  expect(bodies[0].S_FRONT.PATHNAME).toBe("/sap/bc/z2ui5");
  expect(bodies[0].S_FRONT.SEARCH).toBe("?app_start=Z_MY_APP");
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

// A START_TIMER / STOP_TIMER wired in a view takes the timer slot over
// without a roundtrip, and the request after it says nothing about it:
// protocol 3 (revision 0.9) has no field for it - schema/request.schema.json
// closes S_FRONT, and the frontend suite's ui5.timer-stop validates the POST
// against it. Only a tick is marked (TIMER).
test("a request carries no timer field beyond TIMER", () => {
  const { Server, bodies } = loadServer();

  Server.roundtrip({ ID: "DRAFT1" });

  expect(Object.keys(bodies[0].S_FRONT).filter((k) => k.startsWith("TIMER"))).toEqual([]);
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
