// @ts-check
// Loads the real bundle/webapp/core/Lib.js (and, via loadEnv, core/Env.js on
// top of it) through the generic loadModule helper (stubbed
// sap.ui.define), so the specs exercise the shipped implementation instead
// of a copy that could silently drift from the production code.
const { loadModule, SPEC_LIB } = require("./loadModule");

// The context a spec's Lib runs in. The frontend state is per component
// (core/Context.js); a spec gets ONE context, built with the real
// AppState.createState( ) defaults plus the fields it seeds, and a Context
// stub whose `of( )` answers that one context for every anchor - the way the
// one component of a page owns every control in it. `state` is that
// context's state, the object the spec seeded (so its later writes are
// seen), `ctx` the context itself for the helpers that take one.
function specContext(seed = {}) {
  const { module: AppState } = loadModule("core/AppState.js");
  // the seed object IS the state - the spec keeps its own reference and
  // reads its later writes off it - filled up with the defaults it left out
  const state = seed;
  // a spec's page is the app's unless it says otherwise - the state's own
  // default is a host's page (Component.init sets what the host handed over)
  if (!("ownsPage" in state)) state.ownsPage = true;
  for (const [key, value] of Object.entries(AppState.createState())) {
    if (!(key in state)) state[key] = value;
  }
  return {
    component: null,
    id: "",
    alive: true,
    state,
    server: {
      requestSeq: 0,
      inflight: new Set(),
      viewBuild: null,
      csrfToken: "",
    },
    session: {
      configSent: false,
      ui5Sent: false,
      liveSent: "",
      pending: null,
      locationSent: false,
    },
    router: {
      navigate: null,
      startRoute: null,
      hashListener: null,
      trail: [],
      trailPos: -1,
    },
    shortcuts: { listener: null },
    variants: { activeInits: new Set() },
    scroll: { target: undefined, ui5El: undefined, slotKey: undefined },
    focus: { userInside: false, listener: null },
    errorView: { title: "", details: "", options: {}, dialog: null },
    devtools: {},
  };
}

// The Context stub around one spec context: every anchor resolves to it,
// runAsOwner runs the function plainly (no component), the rest is inert.
function contextStub(ctx) {
  return {
    of: () => ctx,
    create: () => ctx,
    destroy: (c) => {
      c.alive = false;
    },
    registerView: () => {},
    runAsOwner: (_c, fn) => fn(),
  };
}

// The Env of a module that DEFINES a class: every one hands its class to
// Env.ownClass (core/Env.js), which takes UI5's global export of it off on
// a host's page. The specs run on no host's page, where the class goes
// back unchanged - so does it here.
const classEnv = {
  ownClass: (Class) => Class,
  dropClassGlobals: () => {},
  // a view build asks Env for the view's library preloads first
  // (actions/Slots); the specs composed on this stub build no real view
  loadViewLibraries: async () => {},
};

// `busyIndicator` stands in for sap/ui/core/BusyIndicator, which Lib's
// showBusy / hideBusy drive on a page the component owns - inert unless a
// spec records the calls.
function loadLib(overrides = {}) {
  const {
    state: seed = {},
    ctx: given,
    busyIndicator = { show() {}, hide() {} },
    ...rest
  } = overrides;
  const ctx = given || specContext(seed);
  const { module, sandbox } = loadModule("core/Lib.js", {
    deps: {
      "sap/ui/core/BusyIndicator": busyIndicator,
      "z2ui5/core/Context": contextStub(ctx),
    },
    sandbox: {
      // window.location.origin anchors relative URL resolution.
      window: { location: { origin: "http://localhost:3000" } },
      ...rest,
    },
  });
  // the controls' helper module (cc/lib.js) is built on this same stub when
  // a control spec loads it with this Lib (loadModule)
  module[SPEC_LIB] = { Context: contextStub(ctx), sandbox };
  // Lib.logError's ring is page-wide (Lib.errors), not a state field any
  // more; the specs that read the log off the state keep doing so through
  // this alias of the very same array.
  Object.defineProperty(ctx.state, "errors", {
    value: module.errors,
    enumerable: false,
    configurable: true,
  });
  return {
    Lib: module,
    sandbox,
    state: ctx.state,
    ctx,
    Context: contextStub(ctx),
  };
}

// A spec's own Lib for core/Server.js or View1.controller.js, given the
// roundtrip helpers both take from core/Lib: showBusy / hideBusy (the real
// pair, over `busyIndicator` - the stand-in for sap/ui/core/BusyIndicator
// a spec records the overlay with) and dropQueuedEvents. Set on the object
// itself, so a real Lib keeps its identity for the spec that patches it.
function withBusy(lib, busyIndicator = { show() {}, hide() {} }) {
  const { Lib: real } = loadLib({ busyIndicator });
  lib.showBusy = real.showBusy;
  lib.hideBusy = real.hideBusy;
  if (!lib.dropQueuedEvents) lib.dropQueuedEvents = real.dropQueuedEvents;
  return lib;
}

// core/Env.js - the UI5-release compatibility layer - over a real Lib that
// shares the same context. `sandbox` is ENV's module sandbox: that is where
// the probes read sap.ui.version / sap.ui.require / sap.ui.getCore, so a
// spec seeds or re-seeds those there.
function loadEnv(overrides = {}) {
  const { elements = {}, state = {}, versionInfo, ...rest } = overrides;
  const { Lib, ctx } = loadLib({ state });
  // Env.getElementById resolves control ids through sap.ui.core.Element;
  // the stub's registry lets a spec register elements to resolve.
  const Element = { getElementById: (sId) => elements[sId] || null };
  const { module, sandbox } = loadModule("core/Env.js", {
    deps: {
      "sap/ui/core/Element": Element,
      // sap/ui/VersionInfo - the distribution's library list
      // (loadViewLibraries); unstubbed it answers nothing, as a bootstrap
      // without sap-ui-version.json does
      "sap/ui/VersionInfo": versionInfo,
      "z2ui5/core/Lib": Lib,
    },
    sandbox: rest,
  });
  return { Env: module, Lib, sandbox, state: ctx.state, ctx };
}

// A module whose functions take the context FIRST, bound to one spec
// context for the names given: `bound.getView("MAIN")` calls
// `module.getView(ctx, "MAIN")`. The other exports are handed through
// unchanged, so a spec written against the pre-context signatures keeps
// reading the way it did; what the binding adds is on record in
// context.spec.js, which drives the real signatures directly. Bound with
// `this` = the module, for the modules whose methods call each other
// through `this` (core/Server.js).
function bindContext(module, ctx, names) {
  const bound = { ...module };
  for (const name of names) {
    bound[name] = (...args) => module[name].call(module, ctx, ...args);
  }
  return bound;
}

// Action handlers take the calling controller first and read the context
// off it (`oController.ctx`). The handler specs pass `null` or a bare
// fixture there; this hands every handler a controller that carries the
// spec's context - the fixture itself when it already is one (its own
// fields, such as isDestroyed, stay), else a fresh one.
function withSpecController(handlers, ctx) {
  const carrying = (oController) => {
    if (oController && typeof oController === "object") {
      if (!oController.ctx) oController.ctx = ctx;
      return oController;
    }
    return { ctx };
  };
  const wrapped = Object.create(null);
  for (const name of Object.keys(handlers)) {
    wrapped[name] = (oController, ...args) =>
      handlers[name](carrying(oController), ...args);
  }
  return { handlers: wrapped, carrying };
}

// The controls' helper module (cc/lib.js) on top of a spec's Lib, built
// where that Lib was built (its Context stub, its sandbox) - what a control
// gets from loadModule. Returns loadLib's answer plus `CcLib`.
function loadCcLib(overrides = {}) {
  const loadedLib = loadLib(overrides);
  const built = loadedLib.Lib[SPEC_LIB];
  const { module } = loadModule("cc/lib.js", {
    deps: {
      "z2ui5/core/Lib": loadedLib.Lib,
      "z2ui5/core/Context": built.Context,
    },
    sandbox: built.sandbox,
  });
  return { ...loadedLib, CcLib: module };
}

module.exports = {
  loadLib,
  loadCcLib,
  loadEnv,
  withBusy,
  specContext,
  contextStub,
  bindContext,
  withSpecController,
  classEnv,
};
