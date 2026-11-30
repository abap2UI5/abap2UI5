// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { loadLib, withSpecController } = require("./loadLibModule");

// Tests the handlers of core/actions/Launchpad.js - the actions against the
// SAP Fiori Launchpad shell. The launchpad services are injected at component
// start via AppState.state.oLaunchpad, so a spec can hand in a stub navigator
// and shell service and pin:
//   CROSS_APP_NAV_TO_PREV_APP  the backToPreviousApp forward, and the no-op
//                              with a log line outside the FLP
//   CROSS_APP_NAV_TO_EXT       hrefForExternal composition, the toExternal
//                              shell-hash navigation, and the EXT redirect
//                              through the REAL Lib.isValidRedirectURL guard
//   SET_TITLE_LAUNCHPAD        setTitle via ShellUIService, the deliberately
//                              silent absence (the service resolves async and
//                              can legitimately still be unset inside the FLP:
//                              the title is kept as pendingTitle and set by
//                              Component._initLaunchpad once it is there),
//                              a throwing or rejecting setTitle caught
//                              into the log, and none for a component that
//                              does not own the page (embedded), with a log
//                              line
//   SET_APP_FULL_WIDTH         setApplicationFullWidth with the flag read from
//                              the argument - on ShellUIService from UI5 1.133,
//                              on the deprecated AppConfiguration before - the
//                              module required late when the
//                              first roundtrip outran component start, a
//                              silent no-op outside the FLP, a throwing call
//                              caught into the log
function load({
  oLaunchpad,
  href = "http://localhost:3000/sap/z2ui5",
  sap,
} = {}) {
  // The real Lib: its sandbox origin (http://localhost:3000, loadLibModule)
  // anchors the same-origin check of the EXT redirect.
  // the handlers read the launchpad services off the calling controller's
  // context; the spec's one context carries them
  const { Lib, state: libState, ctx } = loadLib({ state: { oLaunchpad } });

  const redirects = [];

  const { module: Launchpad } = loadModule("core/actions/Launchpad.js", {
    deps: {
      "sap/m/library": {
        URLHelper: {
          redirect: (...a) => redirects.push(a),
        },
      },
      "z2ui5/core/Lib": Lib,
      // the params of a handler-queued action arrive as a MODEL PATH and
      // are read from the TRACKED framework model, as STORE_DATA reads its
      // payload (browserActions spec)
      "z2ui5/core/ViewSlots": {
        trackedModel: (owner) => owner?.__tracked,
        responseModel: (_ctx, c) => {
          const v = c?.getView?.();
          return v?.__tracked ?? v?.getModel?.();
        },
      },
    },
    sandbox: {
      window: { location: { href } },
      ...(sap ? { sap } : {}),
    },
  });

  return {
    handlers: withSpecController(Launchpad.handlers, ctx).handlers,
    redirects,
    state: libState,
    errors: () => (libState.errors || []).map((e) => e.message),
  };
}

test.describe("CROSS_APP_NAV_TO_PREV_APP", () => {
  test("forwards to the navigator's backToPreviousApp", () => {
    const calls = [];
    const { handlers, errors } = load({
      oLaunchpad: {
        CrossAppNavigator: { backToPreviousApp: () => calls.push(1) },
      },
    });

    handlers.CROSS_APP_NAV_TO_PREV_APP({}, ["CROSS_APP_NAV_TO_PREV_APP"]);

    expect(calls).toEqual([1]);
    expect(errors()).toEqual([]);
  });

  test("outside the FLP it no-ops with a log line, never throws", () => {
    const { handlers, errors } = load();

    handlers.CROSS_APP_NAV_TO_PREV_APP({}, ["CROSS_APP_NAV_TO_PREV_APP"]);

    expect(errors()).toContain("CrossAppNav: not running inside Launchpad");
  });
});

test.describe("CROSS_APP_NAV_TO_EXT", () => {
  test("navigates via toExternal with the hrefForExternal shell hash", () => {
    const hrefArgs = [];
    const toExternalArgs = [];
    const { handlers, redirects, errors } = load({
      oLaunchpad: {
        CrossAppNavigator: {
          hrefForExternal: (o) => {
            hrefArgs.push(o);
            return "#Other-app?p=1";
          },
          toExternal: (o) => toExternalArgs.push(o),
        },
      },
    });

    handlers.CROSS_APP_NAV_TO_EXT({}, [
      "CROSS_APP_NAV_TO_EXT",
      { semanticObject: "Other", action: "app" },
      { p: "1" },
    ]);

    // target and params travel into hrefForExternal exactly as sent
    expect(hrefArgs).toEqual([
      {
        target: { semanticObject: "Other", action: "app" },
        params: { p: "1" },
      },
    ]);
    // the composed hash goes to the shell as a shellHash target
    expect(toExternalArgs).toEqual([
      { target: { shellHash: "#Other-app?p=1" } },
    ]);
    expect(redirects).toEqual([]);
    expect(errors()).toEqual([]);
  });

  test("EXT mode replaces the location, keeping the host before the hash", () => {
    const { handlers, redirects, errors } = load({
      href: "http://localhost:3000/sap/z2ui5#Old-app",
      oLaunchpad: {
        CrossAppNavigator: {
          hrefForExternal: () => "#Other-app",
          toExternal: () => {
            throw new Error("EXT must not go through toExternal");
          },
        },
      },
    });

    handlers.CROSS_APP_NAV_TO_EXT({}, [
      "CROSS_APP_NAV_TO_EXT",
      "Other-app",
      undefined,
      "EXT",
    ]);

    // base is the page without its old hash; true = no history entry
    expect(redirects).toEqual([["http://localhost:3000/sap/z2ui5#Other-app", true]]);
    expect(errors()).toEqual([]);
  });

  test("EXT mode refuses a URL the real Lib validator rejects", () => {
    // the base is same-origin by construction in the browser; the guard
    // still runs, so a foreign page context cannot smuggle a redirect out
    const { handlers, redirects, errors } = load({
      href: "https://evil.example/page",
      oLaunchpad: {
        CrossAppNavigator: {
          hrefForExternal: () => "#Other-app",
          toExternal: () => {},
        },
      },
    });

    handlers.CROSS_APP_NAV_TO_EXT({}, [
      "CROSS_APP_NAV_TO_EXT",
      "Other-app",
      undefined,
      "EXT",
    ]);

    expect(redirects).toEqual([]);
    expect(errors()).toContain(
      "CrossAppNav EXT: unsafe redirect URL 'https://evil.example/page#Other-app'",
    );
  });

  // The handover form samples-stack documents is
  //   t_arg = ( `{ semanticObject: ... }` ) ( `$` && client->_bind( nav_params ) )
  // Wired in a VIEW, UI5 evaluates `${/NAV_PARAMS}` when the view is built
  // and the handler receives the structure. Queued from a HANDLER the action
  // is data (ACTIONS) and the very same argument arrives as the literal
  // string - which went into hrefForExternal as `params`, so the receiving
  // app started without its startup parameters and nothing said why.
  function navigator() {
    const hrefArgs = [];
    const toExternalArgs = [];
    return {
      hrefArgs,
      toExternalArgs,
      CrossAppNavigator: {
        hrefForExternal: (o) => {
          hrefArgs.push(o);
          return "#Other-app";
        },
        toExternal: (o) => toExternalArgs.push(o),
      },
    };
  }

  function viewWithModel(data) {
    const model = { getProperty: (path) => data[path] };
    const view = { __tracked: model };
    return { getView: () => view };
  }

  for (const spelling of ["${/NAV_PARAMS}", "{/NAV_PARAMS}", "/NAV_PARAMS"]) {
    test(`params given as the model path '${spelling}' are read from the model`, () => {
      const nav = navigator();
      const { handlers, errors } = load({ oLaunchpad: nav });

      handlers.CROSS_APP_NAV_TO_EXT(
        viewWithModel({ "/NAV_PARAMS": { PRODUCT: "P1", QUANTITY: "3" } }),
        [
          "CROSS_APP_NAV_TO_EXT",
          { semanticObject: "Other", action: "app" },
          spelling,
        ],
      );

      expect(nav.hrefArgs).toEqual([
        {
          target: { semanticObject: "Other", action: "app" },
          params: { PRODUCT: "P1", QUANTITY: "3" },
        },
      ]);
      expect(nav.toExternalArgs).toHaveLength(1);
      expect(errors()).toEqual([]);
    });
  }

  test("a model path with nothing bound is reported and does not navigate", () => {
    const nav = navigator();
    const { handlers, errors } = load({ oLaunchpad: nav });

    handlers.CROSS_APP_NAV_TO_EXT(viewWithModel({}), [
      "CROSS_APP_NAV_TO_EXT",
      { semanticObject: "Other", action: "app" },
      "${/NAV_PARAMS}",
    ]);

    expect(nav.hrefArgs).toEqual([]);
    expect(nav.toExternalArgs).toEqual([]);
    expect(errors()).toContain(
      "CROSS_APP_NAV_TO_EXT: nothing bound at the model path '/NAV_PARAMS' (params)",
    );
  });

  // The target is read like the params: a bound { semanticObject, action }
  // structure works from a view wire and, as a model path, from a handler.
  for (const spelling of ["{/S_TARGET}", "/S_TARGET"]) {
    test(`a target given as the model path '${spelling}' is read from the model`, () => {
      const nav = navigator();
      const { handlers, errors } = load({ oLaunchpad: nav });

      handlers.CROSS_APP_NAV_TO_EXT(
        viewWithModel({
          "/S_TARGET": { semanticObject: "Other", action: "app" },
        }),
        ["CROSS_APP_NAV_TO_EXT", spelling],
      );

      expect(nav.hrefArgs).toEqual([
        {
          target: { semanticObject: "Other", action: "app" },
          params: undefined,
        },
      ]);
      expect(nav.toExternalArgs).toHaveLength(1);
      expect(errors()).toEqual([]);
    });
  }

  // samples-stack wires the target as the JS object literal
  // `{ semanticObject: "...", action: "display" }`, which UI5 evaluates on a
  // view wire. Queued from a handler it is no JSON, arrived as the STRING,
  // and the shell navigated to a hash composed from nothing.
  test("an object-literal target queued from a handler is refused with the JSON hint", () => {
    const nav = navigator();
    const { handlers, redirects, errors } = load({ oLaunchpad: nav });

    handlers.CROSS_APP_NAV_TO_EXT(viewWithModel({}), [
      "CROSS_APP_NAV_TO_EXT",
      '{ semanticObject: "Z2UI5_CL_LP_SAMPLE_04",  action: "display" }',
      "",
      "EXT",
    ]);

    expect(nav.hrefArgs).toEqual([]);
    expect(nav.toExternalArgs).toEqual([]);
    expect(redirects).toEqual([]);
    expect(errors().some((m) => m.includes("spell it as JSON"))).toBe(true);
  });

  test("a target path with nothing bound is reported and does not navigate", () => {
    const nav = navigator();
    const { handlers, errors } = load({ oLaunchpad: nav });

    handlers.CROSS_APP_NAV_TO_EXT(viewWithModel({}), [
      "CROSS_APP_NAV_TO_EXT",
      "{/S_TARGET}",
    ]);

    expect(nav.hrefArgs).toEqual([]);
    expect(errors()).toContain(
      "CROSS_APP_NAV_TO_EXT: nothing bound at the model path '/S_TARGET' (target)",
    );
  });

  test("the empty params placeholder in front of EXT means no params", () => {
    const nav = navigator();
    const { handlers, redirects, errors } = load({ oLaunchpad: nav });

    handlers.CROSS_APP_NAV_TO_EXT({}, [
      "CROSS_APP_NAV_TO_EXT",
      { semanticObject: "Other", action: "app" },
      "",
      "EXT",
    ]);

    expect(nav.hrefArgs).toEqual([
      { target: { semanticObject: "Other", action: "app" }, params: undefined },
    ]);
    expect(redirects).toHaveLength(1);
    expect(errors()).toEqual([]);
  });

  test("a navigator that throws is caught into the log, never up", () => {
    const { handlers, errors } = load({
      oLaunchpad: {
        CrossAppNavigator: {
          hrefForExternal: () => {
            throw new Error("boom");
          },
        },
      },
    });

    handlers.CROSS_APP_NAV_TO_EXT({}, ["CROSS_APP_NAV_TO_EXT", "X-y"]);

    expect(errors()).toContain("CrossAppNav: callback failed");
  });

  test("outside the FLP it no-ops with a log line", () => {
    const { handlers, redirects, errors } = load();

    handlers.CROSS_APP_NAV_TO_EXT({}, ["CROSS_APP_NAV_TO_EXT", "X-y"]);

    expect(redirects).toEqual([]);
    expect(errors()).toContain("CrossAppNav: not running inside Launchpad");
  });
});

test.describe("SET_TITLE_LAUNCHPAD", () => {
  test("hands the title text to ShellUIService.setTitle", () => {
    const titles = [];
    const { handlers, errors } = load({
      oLaunchpad: {
        ShellUIService: { setTitle: (t) => titles.push(t) },
      },
    });

    handlers.SET_TITLE_LAUNCHPAD({}, ["SET_TITLE_LAUNCHPAD", "My App"]);

    expect(titles).toEqual(["My App"]);
    expect(errors()).toEqual([]);
  });

  test("a missing shell service is a SILENT no-op", () => {
    // deliberate asymmetry to the cross-app-nav handlers: ShellUIService
    // resolves asynchronously and can legitimately still be unset inside
    // the FLP, so absence is not an error worth logging
    const { handlers, errors } = load();

    handlers.SET_TITLE_LAUNCHPAD({}, ["SET_TITLE_LAUNCHPAD", "My App"]);

    expect(errors()).toEqual([]);
  });

  test("a title before the shell service is kept for the component to set", () => {
    // Lib.setShellTitle: the first response of a launch can outrun the
    // asynchronous ShellUIService (Component._initLaunchpad sets it then)
    const oLaunchpad = {};
    const { handlers, errors } = load({ oLaunchpad });

    handlers.SET_TITLE_LAUNCHPAD({}, ["SET_TITLE_LAUNCHPAD", "My App"]);

    expect(oLaunchpad.pendingTitle).toBe("My App");
    expect(errors()).toEqual([]);
  });

  test("an embedded component that does not own the page sets no shell title and logs", () => {
    // the shell title is the page's, as SET_TITLE treats it: a component in
    // a Fiori elements app (or one of several on a page) leaves it to its
    // host - SET_TITLE_LAUNCHPAD overwrote the host's title until 2026-11
    const titles = [];
    const oLaunchpad = {
      ShellUIService: { setTitle: (t) => titles.push(t) },
    };
    const { handlers, state, errors } = load({ oLaunchpad });
    state.ownsPage = false;

    handlers.SET_TITLE_LAUNCHPAD({}, ["SET_TITLE_LAUNCHPAD", "My App"]);

    expect(titles).toEqual([]);
    expect(errors()).toContain(
      "SET_TITLE_LAUNCHPAD: the shell title is the page's - 'My App' is not set. The component does not own the page (embedded, ownsPage); its host titles the shell",
    );
  });

  test("an embedded component keeps no title for the shell service either", () => {
    // no pendingTitle for Component._initLaunchpad to set once the service
    // resolves - the refusal does not wait for the service
    const oLaunchpad = {};
    const { handlers, state } = load({ oLaunchpad });
    state.ownsPage = false;

    handlers.SET_TITLE_LAUNCHPAD({}, ["SET_TITLE_LAUNCHPAD", "My App"]);

    expect("pendingTitle" in oLaunchpad).toBe(false);
  });

  test("a throwing setTitle lands in the error log", () => {
    const { handlers, errors } = load({
      oLaunchpad: {
        ShellUIService: {
          setTitle: () => {
            throw new Error("shell says no");
          },
        },
      },
    });

    handlers.SET_TITLE_LAUNCHPAD({}, ["SET_TITLE_LAUNCHPAD", "My App"]);

    expect(errors()).toContain(
      "SET_TITLE_LAUNCHPAD: ShellUIService.setTitle failed",
    );
  });

  test("a rejecting setTitle lands in the error log, not as an unhandled rejection", async () => {
    const { handlers, errors } = load({
      oLaunchpad: {
        ShellUIService: {
          setTitle: () => Promise.reject(new Error("shell says no")),
        },
      },
    });

    handlers.SET_TITLE_LAUNCHPAD({}, ["SET_TITLE_LAUNCHPAD", "My App"]);
    // the rejection is delivered asynchronously
    await new Promise((resolve) => setTimeout(resolve, 0));

    expect(errors()).toContain(
      "SET_TITLE_LAUNCHPAD: ShellUIService.setTitle failed",
    );
  });
});

test.describe("SET_APP_FULL_WIDTH", () => {
  function appConfiguration() {
    const widths = [];
    return {
      widths,
      AppConfiguration: { setApplicationFullWidth: (w) => widths.push(w) },
    };
  }

  test("ShellUIService's setApplicationFullWidth (UI5 1.133+) wins over the deprecated AppConfiguration", () => {
    const viaShell = [];
    const { widths, AppConfiguration } = appConfiguration();
    const { handlers, errors } = load({
      oLaunchpad: {
        AppConfiguration,
        ShellUIService: {
          setTitle: () => {},
          setApplicationFullWidth: (w) => viaShell.push(w),
        },
      },
    });

    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH", "X"]);
    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH"]);

    expect(viaShell).toEqual([true, false]);
    expect(widths).toEqual([]);
    expect(errors()).toEqual([]);
  });

  test("a ShellUIService without setApplicationFullWidth (before 1.133) falls back to AppConfiguration", () => {
    const { widths, AppConfiguration } = appConfiguration();
    const { handlers } = load({
      oLaunchpad: { AppConfiguration, ShellUIService: { setTitle: () => {} } },
    });

    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH", "X"]);

    expect(widths).toEqual([true]);
  });

  test("full width for X or true", () => {
    const { widths, AppConfiguration } = appConfiguration();
    const { handlers, errors } = load({ oLaunchpad: { AppConfiguration } });

    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH", "X"]);
    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH", "true"]);

    expect(widths).toEqual([true, true]);
    expect(errors()).toEqual([]);
  });

  test("no argument (abap_false: the backend drops a trailing empty one) or false gives the letterbox back", () => {
    const { widths, AppConfiguration } = appConfiguration();
    const { handlers } = load({ oLaunchpad: { AppConfiguration } });

    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH"]);
    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH", ""]);
    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH", "false"]);

    expect(widths).toEqual([false, false, false]);
  });

  test("requires AppConfiguration itself when component start has not set it yet", () => {
    // the module is required asynchronously at component start; an app that
    // asks in its first roundtrip can be faster
    const { widths, AppConfiguration } = appConfiguration();
    const required = [];
    const { handlers, errors } = load({
      oLaunchpad: {},
      sap: {
        ui: {
          require: (names, ok) => {
            required.push(...names);
            ok(AppConfiguration);
          },
        },
      },
    });

    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH", "X"]);

    expect(required).toEqual(["sap/ushell/services/AppConfiguration"]);
    expect(widths).toEqual([true]);
    expect(errors()).toEqual([]);
  });

  test("outside the FLP it is a SILENT no-op", () => {
    // like SET_TITLE_LAUNCHPAD: without a shell there is no letterbox
    const { handlers, errors } = load();

    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH", "X"]);

    expect(errors()).toEqual([]);
  });

  test("a throwing setApplicationFullWidth lands in the error log", () => {
    const { handlers, errors } = load({
      oLaunchpad: {
        AppConfiguration: {
          setApplicationFullWidth: () => {
            throw new Error("shell says no");
          },
        },
      },
    });

    handlers.SET_APP_FULL_WIDTH({}, ["SET_APP_FULL_WIDTH", "X"]);

    expect(errors()).toContain(
      "SET_APP_FULL_WIDTH: setApplicationFullWidth failed",
    );
  });
});

// CROSS_APP_NAV_GET_LINKS reads the intents of a semantic object (getLinks)
// and hands them to a backend event - the list a Fiori elements smart link
// shows in its popover. getLinks answers asynchronously, so the event is
// raised on a later tick through the controller's eB, and only while the
// controller still is the app's.
test.describe("CROSS_APP_NAV_GET_LINKS", () => {
  const LINKS = [
    {
      intent: "#BusinessPartner-display?BusinessPartner=4711&sap-app-origin-hint=",
      text: "Display Business Partner",
      subTitle: "BP",
    },
    { intent: "#BusinessPartner-manage?BusinessPartner=4711", text: "Manage" },
  ];

  function setup({ getLinks, alive = true } = {}) {
    const queries = [];
    const env = load({
      oLaunchpad: {
        CrossAppNavigator: {
          getLinks: (q) => {
            queries.push(q);
            return getLinks ? getLinks(q) : Promise.resolve(LINKS);
          },
        },
      },
    });
    const events = [];
    const oController = { eB: (...a) => events.push(a) };
    if (alive) env.state.oController = oController;
    return { ...env, queries, events, oController };
  }

  const tick = () => new Promise((resolve) => setTimeout(resolve, 0));

  test("asks getLinks and raises the event with the links as JSON", async () => {
    const { handlers, queries, events, oController, errors } = setup();

    handlers.CROSS_APP_NAV_GET_LINKS(oController, [
      "CROSS_APP_NAV_GET_LINKS",
      { semanticObject: "BusinessPartner" },
      { BusinessPartner: "4711" },
      "LINKS",
    ]);
    await tick();

    expect(queries).toEqual([
      { semanticObject: "BusinessPartner", params: { BusinessPartner: "4711" } },
    ]);
    expect(events.length).toBe(1);
    expect(events[0][0]).toEqual(["LINKS"]);
    // the hash split for CROSS_APP_NAV_TO_EXT, the shell's own sap-
    // parameters left out
    expect(JSON.parse(events[0][1])).toEqual([
      {
        intent: LINKS[0].intent,
        text: "Display Business Partner",
        subTitle: "BP",
        semanticObject: "BusinessPartner",
        action: "display",
        params: { BusinessPartner: "4711" },
      },
      {
        intent: LINKS[1].intent,
        text: "Manage",
        subTitle: "",
        semanticObject: "BusinessPartner",
        action: "manage",
        params: { BusinessPartner: "4711" },
      },
    ]);
    expect(errors()).toEqual([]);
  });

  // the result runs on the MAIN controller - it names the app that asked,
  // as a box's answer does (View1.eB, ViewSlots.foreignApp)
  test("the result names the app that asked for it", async () => {
    const { handlers, events, oController, state } = setup();
    state.oResponse = { APP: "ZCL_POP" };

    handlers.CROSS_APP_NAV_GET_LINKS(oController, [
      "CROSS_APP_NAV_GET_LINKS",
      { semanticObject: "BusinessPartner" },
      undefined,
      "LINKS",
    ]);
    state.oResponse = { APP: "ZCL_CALLER" };
    await tick();

    expect(events[0][0]).toEqual(["LINKS", { app: "ZCL_POP" }]);
  });

  // decodeURIComponent throws on a lone "%" - it took the whole answer,
  // every other link included, into the getLinks catch
  test("a parameter that is no valid percent-encoding is kept as it stands", async () => {
    const { handlers, events, oController, errors } = setup({
      getLinks: () =>
        Promise.resolve([
          { intent: "#Product-display?Discount=100%&Name=A%20B", text: "P" },
          { intent: "#Product-manage?Bad%E0=x", text: "M" },
        ]),
    });

    handlers.CROSS_APP_NAV_GET_LINKS(oController, [
      "CROSS_APP_NAV_GET_LINKS",
      { semanticObject: "Product" },
      undefined,
      "LINKS",
    ]);
    await tick();

    expect(errors()).toEqual([]);
    const links = JSON.parse(events[0][1]);
    expect(links[0].params).toEqual({ Discount: "100%", Name: "A B" });
    expect(links[1].params).toEqual({ "Bad%E0": "x" });
  });

  test("an action narrows the query, and a jQuery-style thenable is adopted", async () => {
    const { handlers, queries, events, oController } = setup({
      // CrossApplicationNavigation answers with a jQuery promise
      getLinks: () => ({ then: (ok) => ok([]) }),
    });

    handlers.CROSS_APP_NAV_GET_LINKS(oController, [
      "CROSS_APP_NAV_GET_LINKS",
      { semanticObject: "BusinessPartner", action: "display" },
      "",
      "LINKS",
    ]);
    await tick();

    expect(queries).toEqual([{ semanticObject: "BusinessPartner", action: "display" }]);
    expect(events).toEqual([[["LINKS"], "[]"]]);
  });

  test("a target without semanticObject or a missing event is refused with a log line", async () => {
    const { handlers, queries, events, oController, errors } = setup();

    handlers.CROSS_APP_NAV_GET_LINKS(oController, [
      "CROSS_APP_NAV_GET_LINKS",
      { action: "display" },
      "",
      "LINKS",
    ]);
    handlers.CROSS_APP_NAV_GET_LINKS(oController, [
      "CROSS_APP_NAV_GET_LINKS",
      { semanticObject: "BusinessPartner" },
    ]);
    await tick();

    expect(queries).toEqual([]);
    expect(events).toEqual([]);
    expect(errors()).toContain(
      "CROSS_APP_NAV_GET_LINKS: needs a target with a semanticObject and a callback event",
    );
  });

  test("a controller that is no longer the app's gets no event", async () => {
    const { handlers, events, oController } = setup({ alive: false });

    handlers.CROSS_APP_NAV_GET_LINKS(oController, [
      "CROSS_APP_NAV_GET_LINKS",
      { semanticObject: "BusinessPartner" },
      "",
      "LINKS",
    ]);
    await tick();

    expect(events).toEqual([]);
  });

  test("a failing getLinks is caught into the log", async () => {
    const { handlers, events, oController, errors } = setup({
      getLinks: () => Promise.reject(new Error("no")),
    });

    handlers.CROSS_APP_NAV_GET_LINKS(oController, [
      "CROSS_APP_NAV_GET_LINKS",
      { semanticObject: "BusinessPartner" },
      "",
      "LINKS",
    ]);
    await tick();

    expect(events).toEqual([]);
    expect(errors()).toContain("CROSS_APP_NAV_GET_LINKS: getLinks failed");
  });

  test("outside the FLP it no-ops with a log line", () => {
    const { handlers, errors } = load();

    handlers.CROSS_APP_NAV_GET_LINKS({}, [
      "CROSS_APP_NAV_GET_LINKS",
      { semanticObject: "BusinessPartner" },
      "",
      "LINKS",
    ]);

    expect(errors()).toContain("CrossAppNav: not running inside Launchpad");
  });
});

// Component._initLaunchpad: a shell title that arrived before ShellUIService
// resolved (Lib.setShellTitle kept it as oLaunchpad.pendingTitle) is set the
// moment the service is there - the first response of a launch, the one that
// names the first screen's title, can outrun the service.
test.describe("Component._initLaunchpad", () => {
  function startLaunchpad() {
    const { Lib, ctx } = loadLib({ state: {} });
    let resolveShell;
    const shellPromise = new Promise((resolve) => {
      resolveShell = resolve;
    });
    const { module: def } = loadModule("Component.js", {
      deps: {
        "sap/ui/core/UIComponent": { extend: (_name, d) => d, prototype: {} },
        "z2ui5/core/Env": { ownClass: (Class) => Class },
        "z2ui5/core/Lib": Lib,
      },
      sandbox: {
        sap: {
          ui: {
            require: (name) => {
              if (name === "sap/ushell/Container") {
                return { getServiceAsync: () => new Promise(() => {}) };
              }
              return undefined;
            },
          },
        },
      },
    });
    const inst = Object.create(def);
    inst.ctx = ctx;
    inst.getService = () => shellPromise;
    // Lib.isAlive asks the component whether it was destroyed
    inst.isDestroyed = () => false;
    inst._initLaunchpad();
    return { ctx, resolveShell };
  }

  test("sets the title kept before the service resolved", async () => {
    const { ctx, resolveShell } = startLaunchpad();
    // what SET_TITLE / SET_TITLE_LAUNCHPAD leave while the service is still
    // on its way (Lib.setShellTitle, specs above)
    ctx.state.oLaunchpad.pendingTitle = "Stock";
    const titles = [];
    resolveShell({ setTitle: (t) => titles.push(t) });
    await new Promise((resolve) => setTimeout(resolve, 0));

    expect(titles).toEqual(["Stock"]);
    expect("pendingTitle" in ctx.state.oLaunchpad).toBe(false);
  });

  test("sets nothing when no title was kept", async () => {
    const { ctx, resolveShell } = startLaunchpad();
    const titles = [];
    resolveShell({ setTitle: (t) => titles.push(t) });
    await new Promise((resolve) => setTimeout(resolve, 0));

    expect(titles).toEqual([]);
    expect(ctx.state.oLaunchpad.ShellUIService).toBeTruthy();
  });
});
