// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { specContext, withSpecController, loadLib } = require("./loadLibModule");

// Tests the frontend action handlers (CONTROL_GLOBAL / CONTROL_BY_ID,
// BINDING_CALL, variants, KEYBOARD_SHORTCUT, SET_FOCUS, timers, ...) through
// the real FrontendAction.js merge of the core/actions/* modules (loaded via
// a stubbed sap.ui.define). The focus is the whitelist boundary and the
// argument casting.

// `requires` seeds the sap.ui.require stub for targets that resolve their
// global LAZILY by module id (ICON_POOL, THEMING), which the array form below
// does not cover. `deps` replaces a dependency the composition would
// otherwise load for real (the focus guard of core/ScrollFocus.js, say).
function load({ sandbox, requires = {}, deps: extraDeps = {}, renderLater } = {}) {
  const calls = [];
  const errors = [];
  const rec =
    (name) =>
    (...a) =>
      calls.push([name, ...a]);
  const MessageToast = { show: rec("toast.show") };
  const MessageBox = {
    show: rec("box.show"),
    alert: rec("box.alert"),
    confirm: rec("box.confirm"),
    information: rec("box.information"),
    warning: rec("box.warning"),
    error: rec("box.error"),
    success: rec("box.success"),
  };
  const BusyIndicator = { show: rec("busy.show"), hide: rec("busy.hide") };
  const Theming = { setTheme: rec("theme.set") };
  const Popup = { setWithinArea: rec("popup.setWithinArea") };
  const controls = {};
  const views = {};
  // the slot registry takes the context first (core/ViewSlots.js); the
  // stub ignores it - the spec runs in ONE context, see specCtx below
  const ViewSlots = {
    destroy: (_ctx, key) => calls.push(["slots.destroy", key]),
    resolveById: (_ctx, id) => controls[id] || null,
    byId: (_ctx, _key, id) => controls[id] || null,
    getView: (_ctx, key) => views[key] || null,
    // no slot controllers here: a slot-scoped shortcut then dispatches on
    // the controller that registered it (shortcuts.spec.js holds the rest)
    getController: () => undefined,
    // the framework model of a view: the fixtures carry it as __tracked
    trackedModel: (view) => view?.__tracked,
    // ... and the one a handler-queued action reads: the spec runs in one
    // context with no recorded slot owners, so the real resolver would
    // fall back to the calling controller's view exactly like this
    // (viewSlots.spec.js holds the slot resolution)
    responseModel: (_ctx, c) => {
      const v = c?.getView?.();
      return v?.__tracked ?? v?.getModel?.();
    },
  };
  // whenRendered runs its callback once the control is in the DOM; the real
  // one defers to onAfterRendering when it is not. The stub runs it straight
  // away (the specs treat the anchor as already rendered).
  const Router = { sync: (_ctx, ...a) => calls.push(["router.sync", ...a]) };
  // The one context of this spec. Every handler reads the state off the
  // calling controller's `ctx`; withSpecController below hands the
  // controllers the specs pass (null, a fixture) this context. AppState
  // keeps its old shape for the specs that read the state through it.
  const specCtx = specContext({ onBeforeEventFrontend: [], shortcuts: {} });
  const AppState = { state: specCtx.state };
  // the shipped busy pair, on the spec's context and BusyIndicator stub:
  // BUSY_INDICATOR goes through it (the global on a page the component
  // owns, the component's own area on a host's page)
  const busyLib = loadLib({ ctx: specCtx, busyIndicator: BusyIndicator }).Lib;
  const Lib = {
    logError: (m) => errors.push(m),
    showBusy: busyLib.showBusy,
    hideBusy: busyLib.hideBusy,
    runCallbacks: () => {},
    toText: (val) => (val == null ? "" : String(val)),
    // the shipped parser, not a copy: SET_FOCUS reads its selection with it
    toCaretIndex: loadLib().Lib.toCaretIndex,
    // shipped as well: SET_FOCUS asks them where the caret of the field is
    isTextInput: loadLib().Lib.isTextInput,
    readCaret: loadLib().Lib.readCaret,
    // the shipped parser: runCustom resolves a handler-queued `${/X}` with it
    bindingPathOf: loadLib().Lib.bindingPathOf,
    whenRendered: (control, _owner, fn) => {
      if (renderLater) renderLater.push(fn);
      else fn();
    },
    // the shipped helper's shape: a one-shot onAfterRendering delegate on
    // the control, removed when it fired (SET_FOCUS's retry sits on it)
    onNextRendering: (control, fn) => {
      const delegate = {
        onAfterRendering: () => {
          control.removeEventDelegate(delegate);
          fn();
        },
      };
      control.addEventDelegate(delegate);
    },
    // the shipped helper's shape: run now when idle, else once after the
    // roundtrip in flight rendered (START_TIMER's busy tick waits on it);
    // returns the cancel
    afterRoundtrip: (_owner, fn) => {
      if (!AppState.state.isBusy) {
        fn();
        return () => {};
      }
      const waiting = (AppState.state.onRoundtripEnd ??= []);
      const once = () => {
        waiting.splice(waiting.indexOf(once), 1);
        fn();
      };
      waiting.push(once);
      return () => {
        const i = waiting.indexOf(once);
        if (i >= 0) waiting.splice(i, 1);
      };
    },
    // the shipped helper: eB right away when idle, else once the roundtrip
    // in flight ended (afterRoundtrip above), one macrotask later
    dispatchWhenIdle(oController, args) {
      const fire = () => {
        if (!Lib.isControllerAlive(oController)) return;
        if (oController.ctx?.state?.isBusy) {
          Lib.afterRoundtrip(oController, () => setTimeout(fire, 0));
          return;
        }
        oController.eB(...args);
      };
      fire();
    },
    cancelTimer: (handle) => {
      if (typeof handle === "function") handle();
      else clearTimeout(handle);
    },
    isDestroyed: (o) => Boolean(o?.isDestroyed && o.isDestroyed()),
    // the controller fixtures answer their own liveness (see START_TIMER);
    // the many specs that pass no controller at all run as "alive"
    isControllerAlive: (o) => !(o?.isDestroyed && o.isDestroyed()),
    // same shape as the real validator (core/Lib.js): empty and malformed
    // values are unsafe, data:/blob:/http(s) pass - relative URLs resolve
    isSafeDownloadURL: (url) => {
      if (!url) return false;
      try {
        const p = new URL(url, "http://localhost:3000");
        return ["data:", "blob:", "http:", "https:"].includes(p.protocol);
      } catch {
        return false;
      }
    },
  };
  function Filter(path, operator, value1, value2) {
    Object.assign(this, { path, operator, value1, value2 });
  }
  function Sorter(path, descending, group) {
    Object.assign(this, { path, descending, group });
  }
  const FilterOperator = new Proxy({}, { get: (_t, op) => op });
  const { module, sandbox: ctx } = loadModule("core/FrontendAction.js", {
    // the domain modules under core/actions/ load for real - this spec
    // exercises the composed dispatch exactly as it ships. MessageToast is
    // not a define-dependency any more (lazy require, Popup.Dock capture
    // order) - the stub arrives through the seeded sap.ui.require below.
    autoLoad: true,
    sandbox: {
      ...(sandbox || {}),
      sap: {
        ui: {
          require: Object.assign(
            (vDep, fnCb) => {
              if (
                Array.isArray(vDep) &&
                vDep[0] === "sap/m/MessageToast" &&
                fnCb
              )
                fnCb(MessageToast);
              if (typeof vDep === "string") return requires[vDep] ?? null;
              return null;
            },
            // the real one roots a module path against the UI5 resource base;
            // a recognizable prefix is all an assertion needs
            { toUrl: (sPath) => `/resources/${sPath}` },
          ),
        },
      },
    },
    deps: {
      "sap/m/MessageBox": MessageBox,
      "sap/ui/core/BusyIndicator": BusyIndicator,
      "sap/ui/core/Popup": Popup,
      "sap/ui/core/Theming": Theming,
      "sap/ui/model/odata/v2/ODataModel": function () {},
      "sap/ui/model/Filter": Filter,
      "sap/ui/model/FilterOperator": FilterOperator,
      "sap/ui/model/Sorter": Sorter,
      "sap/m/library": {},
      "sap/ui/util/Storage": function () {},
      "z2ui5/core/Router": Router,
      "z2ui5/core/Lib": Lib,
      "z2ui5/core/ViewSlots": ViewSlots,
      ...extraDeps,
    },
  });
  const { carrying } = withSpecController({}, specCtx);
  const FrontendAction = {
    ...module,
    execute: (oController, args) => module.execute(carrying(oController), args),
    runCustom: (item, oController) =>
      module.runCustom(item, carrying(oController)),
  };
  return {
    FrontendAction,
    specCtx,
    carrying,
    calls,
    errors,
    controls,
    views,
    AppState,
    Popup,
    ctx,
  };
}

test.describe("CONTROL_GLOBAL (global objects)", () => {
  test("calls a whitelisted global method with its param", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_TOAST",
      "show",
      "Saved!",
    ]);
    expect(calls).toEqual([["toast.show", "Saved!"]]);
  });

  test("composes a toast from a template + client-resolved extras", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_TOAST",
      "show",
      "Action triggered on item: {0}",
      "Franchise Store",
    ]);
    expect(calls).toEqual([
      ["toast.show", "Action triggered on item: Franchise Store"],
    ]);
  });

  test("substitutes a value-first template ({0} ...) and multiple placeholders", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_TOAST",
      "show",
      "{0} selected at {1}",
      "Item A",
      "10:30",
    ]);
    expect(calls).toEqual([["toast.show", "Item A selected at 10:30"]]);
  });

  test("leaves an out-of-range placeholder untouched", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_TOAST",
      "show",
      "{0} and {1}",
      "only-one",
    ]);
    expect(calls).toEqual([["toast.show", "only-one and {1}"]]);
  });

  test("an options object rides as the last argument", () => {
    // client->message_toast_display( ) sends the full option set. The backend
    // embeds it as real JSON, so it arrives as an OBJECT while every template
    // value is a string - that is what tells the two apart, no marker needed.
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_TOAST",
      "show",
      "Saved!",
      { duration: 250, class: "myCls" },
    ]);
    // `class` is no MessageToast option - it is stripped here and applied to
    // the toast's DOM node instead (see actions/ControlCall showToast)
    expect(calls).toEqual([["toast.show", "Saved!", { duration: 250 }]]);
  });

  // the backend embeds an argument that parses as JSON as an object or array
  // (get_event_client_ajson) - a text that happens to do so is still the text
  test("a text that reads as JSON is shown as the text", () => {
    const { FrontendAction, calls } = load();
    const toast = (...a) =>
      FrontendAction.execute(null, ["MESSAGE_TOAST", "show", ...a]);
    toast(["A", "B"]);
    toast({ a: 1 });
    toast({ a: 1 }, { duration: 250 });
    toast("Selected: {0}", ["A"]);
    expect(calls).toEqual([
      ["toast.show", '["A","B"]'],
      ["toast.show", '{"a":1}'],
      ["toast.show", '{"a":1}', { duration: 250 }],
      ["toast.show", 'Selected: ["A"]'],
    ]);
  });

  test("a template and an options object survive each other", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_TOAST",
      "show",
      "{0} saved",
      "Item A",
      { duration: 250 },
    ]);
    expect(calls).toEqual([["toast.show", "Item A saved", { duration: 250 }]]);
  });

  test("the box type is the method, and it takes options too", () => {
    const { FrontendAction, calls } = load();
    const ebCalls = [];
    const oController = { eB: (...a) => ebCalls.push(a) };
    FrontendAction.execute(oController, [
      "CONTROL_GLOBAL",
      "MESSAGE_BOX",
      "confirm",
      "Delete?",
      { onClose: "ANSWERED" },
    ]);
    expect(calls).toHaveLength(1);
    const [name, text, opts] = calls[0];
    expect([name, text]).toEqual(["box.confirm", "Delete?"]);
    // the ONCLOSE event name was turned into the callback that round-trips
    // the pressed action through eB (outside the event array - see
    // actions/ControlCall showBox)
    opts.onClose("OK");
    expect(ebCalls).toEqual([[["ANSWERED"], "OK"]]);
  });

  // The answer runs on the MAIN controller, and MAIN is the caller's while
  // a popup app answers: it names the app that showed the box, which
  // View1.eB holds against the app answering (ViewSlots.foreignApp) - the
  // popup app's "Delete?" reaches the popup app
  test("a box's answer names the app that showed it", () => {
    const { FrontendAction, calls, AppState } = load();
    const ebCalls = [];
    const oController = { eB: (...a) => ebCalls.push(a) };
    AppState.state.oResponse = { APP: "ZCL_POP" };
    FrontendAction.execute(oController, [
      "CONTROL_GLOBAL",
      "MESSAGE_BOX",
      "confirm",
      "Delete?",
      { onClose: "ANSWERED" },
    ]);
    // a later response of another app does not change whose answer it is
    AppState.state.oResponse = { APP: "ZCL_CALLER" };
    calls[0][2].onClose("OK");
    expect(ebCalls).toEqual([[["ANSWERED", { app: "ZCL_POP" }], "OK"]]);
  });

  // MessageBox hands title and action texts to its Dialog and Buttons as
  // settings, which UI5 reads as binding syntax: braces are escaped for it,
  // and the pressed action goes back to the backend as it was sent
  test("a box title and action texts with braces are escaped, the action reported raw", () => {
    const { FrontendAction, calls } = load();
    const ebCalls = [];
    const oController = { eB: (...a) => ebCalls.push(a) };
    FrontendAction.execute(oController, [
      "CONTROL_GLOBAL",
      "MESSAGE_BOX",
      "show",
      "Deleted",
      {
        title: "Price {net",
        actions: ["Keep {all}", "OK"],
        emphasizedAction: "Keep {all}",
        onClose: "ANSWERED",
      },
    ]);
    const [, , opts] = calls[0];
    expect(opts.title).toBe("Price \\{net");
    expect(opts.actions).toEqual(["Keep \\{all\\}", "OK"]);
    expect(opts.emphasizedAction).toBe("Keep \\{all\\}");
    opts.onClose("Keep \\{all\\}");
    opts.onClose("OK");
    expect(ebCalls).toEqual([
      [["ANSWERED"], "Keep {all}"],
      [["ANSWERED"], "OK"],
    ]);
  });

  // the user answers a box while another roundtrip runs (a timer poll, a
  // click): eB's busy guard dropped the answer - it waits for that roundtrip
  test("a box answered during another roundtrip is sent once it lands", async () => {
    const { FrontendAction, calls, AppState } = load();
    AppState.state.onRoundtripEnd = [];
    const ebCalls = [];
    const oController = {
      ctx: { state: AppState.state },
      eB: (...a) => ebCalls.push(a),
    };
    FrontendAction.execute(oController, [
      "CONTROL_GLOBAL",
      "MESSAGE_BOX",
      "confirm",
      "Delete?",
      { onClose: "ANSWERED" },
    ]);
    const [, , opts] = calls[0];

    AppState.state.isBusy = true;
    opts.onClose("OK");
    expect(ebCalls).toEqual([]);

    AppState.state.isBusy = false;
    for (const fn of [...AppState.state.onRoundtripEnd]) fn();
    await new Promise((resolve) => setTimeout(resolve, 0));
    expect(ebCalls).toEqual([[["ANSWERED"], "OK"]]);
  });

  test("ROUTER is no action: a response says its URL intent in NAV", () => {
    // until protocol 3 the router call travelled as ["ROUTER","sync",{...}]
    // in the action list. View1 syncs the URL once per response from the
    // NAV section now, and the target is gone with its last writer - a view
    // wire or a follow-up action naming it reaches nothing
    const { FrontendAction, calls, errors } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "ROUTER",
      "sync",
      { setNavRouting: "KEEP", checkNavAppCall: true, id: "DRAFT1" },
    ]);
    FrontendAction.execute(null, ["ROUTER", "sync", { id: "DRAFT1" }]);
    expect(calls).toEqual([]);
    expect(errors).toEqual([
      "CONTROL_GLOBAL: 'ROUTER.sync' not allowed",
      "FrontendAction: unknown action 'ROUTER'",
    ]);
  });

  test("an unlisted box type is rejected rather than shown", () => {
    const { FrontendAction, calls, errors } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_BOX",
      "notAMethod",
      "x",
    ]);
    expect(calls).toEqual([]);
    expect(errors[0]).toContain("not allowed");
  });

  test("MessageBox variants also accept a template", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_BOX",
      "error",
      "Upload of {0} failed",
      "report.pdf",
    ]);
    expect(calls).toEqual([["box.error", "Upload of report.pdf failed"]]);
  });

  test("a lone string is passed through unchanged (no template parsing)", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_TOAST",
      "show",
      "100% {done}",
    ]);
    expect(calls).toEqual([["toast.show", "100% {done}"]]);
  });

  test("a conditional placeholder {N?a:b} picks by truthiness of the value", () => {
    const { FrontendAction, calls } = load();
    // toggle pressed -> "Pressed", not pressed -> "Unpressed" (080 shape)
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_TOAST",
      "show",
      "{0} {1?Pressed:Unpressed}",
      "__button0",
      "true",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_TOAST",
      "show",
      "{0} {1?Pressed:Unpressed}",
      "__button0",
      "false",
    ]);
    expect(calls).toEqual([
      ["toast.show", "__button0 Pressed"],
      ["toast.show", "__button0 Unpressed"],
    ]);
  });

  test("conditional treats empty/0/null as falsy", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "MESSAGE_TOAST",
      "show",
      "{0?on:off}",
      "",
    ]);
    expect(calls).toEqual([["toast.show", "off"]]);
  });

  test("casts int args (BusyIndicator.show(0))", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "BUSY_INDICATOR",
      "show",
      "0",
    ]);
    expect(calls).toEqual([["busy.show", 0]]);
  });

  test("BusyIndicator.show without a delay leaves UI5's default, hide hides", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, ["CONTROL_GLOBAL", "BUSY_INDICATOR", "show"]);
    FrontendAction.execute(null, ["CONTROL_GLOBAL", "BUSY_INDICATOR", "hide"]);
    expect(calls).toEqual([["busy.show", undefined], ["busy.hide"]]);
  });

  test("on a host's page BUSY_INDICATOR covers the component's area, never the host's page", () => {
    // embedded (ownsPage false): the global indicator blocked the host's
    // whole page, and its hide( ) took down an indicator the host had raised
    const { FrontendAction, calls, specCtx } = load();
    const root = {
      setBusyIndicatorDelay: (d) => calls.push(["root.delay", d]),
      setBusy: (b) => calls.push(["root.busy", b]),
      isDestroyed: () => false,
    };
    specCtx.state.ownsPage = false;
    specCtx.state.oApp = root;
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "BUSY_INDICATOR",
      "show",
      "250",
    ]);
    FrontendAction.execute(null, ["CONTROL_GLOBAL", "BUSY_INDICATOR", "hide"]);
    expect(calls).toEqual([
      ["root.delay", 250],
      ["root.busy", true],
      ["root.busy", false],
    ]);
  });

  test("POPUP.setWithinArea resolves a control id and hands over the CONTROL", () => {
    // sap/ui/core/Popup is a hard dependency now (loading it registers the
    // Popup.Dock enum MessageToast's dock validation needs)
    const { FrontendAction, calls, controls } = load();
    const area = { id: "withinArea" };
    controls.withinArea = area;
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "POPUP",
      "setWithinArea",
      "withinArea",
    ]);
    // the control, not its DOM node: Popup dereferences it when a popup opens,
    // so the area survives a re-render in between
    expect(calls).toEqual([["popup.setWithinArea", area]]);
  });

  test("POPUP.setWithinArea releases the area on an empty argument", () => {
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "POPUP",
      "setWithinArea",
      "",
    ]);
    expect(calls).toEqual([["popup.setWithinArea", null]]);
  });

  test("POPUP.setWithinArea releases the area when the wire dropped the empty argument", () => {
    // the backend trims a trailing empty t_arg entry: the call arrives with
    // no argument at all and must still carry an explicit null
    const { FrontendAction, calls } = load();
    FrontendAction.execute(null, ["CONTROL_GLOBAL", "POPUP", "setWithinArea"]);
    expect(calls).toEqual([["popup.setWithinArea", null]]);
  });

  test("POPUP.setWithinArea reports an older runtime instead of throwing", () => {
    const { FrontendAction, calls, errors, Popup } = load();
    // UI5 1.71 has sap/ui/core/Popup but not setWithinArea (@since 1.89)
    delete Popup.setWithinArea;
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "POPUP",
      "setWithinArea",
      "withinArea",
    ]);
    expect(calls).toHaveLength(0);
    expect(errors).toEqual([
      "CONTROL_GLOBAL: 'POPUP.setWithinArea' not available",
    ]);
  });

  test("rejects a non-whitelisted object or method", () => {
    const { FrontendAction, calls, errors } = load();
    FrontendAction.execute(null, ["CONTROL_GLOBAL", "WINDOW", "close"]);
    FrontendAction.execute(null, ["CONTROL_GLOBAL", "THEMING", "destroy"]);
    expect(calls).toHaveLength(0);
    expect(errors).toHaveLength(2);
  });

  // sap/ui/core/InvisibleMessage (@since 1.78) is loaded at the call with
  // the ASYNC require: nothing else loads it, so a synchronous probe
  // answered undefined on every release. The stub answers the array form
  // the way the loader does - the module, or the errback on 1.71's 404 -
  // and records whether the synchronous form was asked at all.
  function withInvisibleMessage(ctx, IM) {
    const syncAsked = [];
    const base = ctx.sap.ui.require;
    ctx.sap.ui.require = Object.assign(
      (vDep, fnOk, fnErr) => {
        if (Array.isArray(vDep) && vDep[0] === "sap/ui/core/InvisibleMessage") {
          if (IM) setTimeout(() => fnOk(IM), 0);
          else setTimeout(() => fnErr(new Error("404")), 0);
          return undefined;
        }
        if (vDep === "sap/ui/core/InvisibleMessage") syncAsked.push(vDep);
        return base(vDep, fnOk, fnErr);
      },
      { toUrl: base.toUrl },
    );
    return syncAsked;
  }

  test("INVISIBLE_MESSAGE.announce loads the module and goes through the singleton", async () => {
    const { FrontendAction, calls, errors, ctx } = load();
    const announced = [];
    const instance = { announce: (...a) => announced.push(a) };
    // not loaded yet: a synchronous sap.ui.require( id ) would answer
    // undefined here - the async load is what finds it
    const syncAsked = withInvisibleMessage(ctx, {
      getInstance: () => instance,
    });
    const pending = FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "INVISIBLE_MESSAGE",
      "announce",
      "New Information Bar of type Warning",
      "Assertive",
    ]);
    // the load is asynchronous: nothing announced yet
    expect(announced).toEqual([]);
    await pending;
    expect(announced).toEqual([
      ["New Information Bar of type Warning", "Assertive"],
    ]);
    expect(syncAsked).toEqual([]);
    expect(calls).toHaveLength(0);
    expect(errors).toEqual([]);
  });

  test("INVISIBLE_MESSAGE through its own wire name loads it as well", async () => {
    const { FrontendAction, ctx } = load();
    const announced = [];
    withInvisibleMessage(ctx, {
      getInstance: () => ({ announce: (...a) => announced.push(a) }),
    });
    await FrontendAction.execute(null, [
      "INVISIBLE_MESSAGE",
      "announce",
      "hello",
    ]);
    expect(announced).toEqual([["hello"]]);
  });

  test("INVISIBLE_MESSAGE reports an older runtime instead of throwing", async () => {
    const { FrontendAction, errors, ctx } = load();
    // @since 1.78 - on 1.71 the async load fails (the module is not there)
    withInvisibleMessage(ctx, null);
    const pending = FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "INVISIBLE_MESSAGE",
      "announce",
      "hello",
    ]);
    // resolves (the promise comes from the module's realm, so it is awaited
    // rather than matched with `.resolves`) - a 404 is logged, never thrown
    expect(await pending).toBeUndefined();
    expect(errors).toEqual([
      "CONTROL_GLOBAL: 'INVISIBLE_MESSAGE.announce' not available",
    ]);
  });

  test("INVISIBLE_MESSAGE logs a throwing announce instead of rejecting", async () => {
    const { FrontendAction, errors, ctx } = load();
    withInvisibleMessage(ctx, {
      getInstance: () => ({
        announce: () => {
          throw new Error("boom");
        },
      }),
    });
    await FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "INVISIBLE_MESSAGE",
      "announce",
      "hello",
    ]);
    expect(errors).toEqual([
      "CONTROL_GLOBAL: 'INVISIBLE_MESSAGE.announce' failed",
    ]);
  });

  test("VIEW_SLOTS destroy closes the slot of the calling component", () => {
    // the view slots are the framework's own registry, not a UI5 global -
    // the wired popup close (cs_event-popup_close) is the one call a view
    // makes on it, with or without the CONTROL_GLOBAL prefix
    // - and ViewSlots.destroy takes the component's context first, which
    // the target's hook reads off the calling controller
    const seen = [];
    const { FrontendAction, specCtx } = load({
      deps: {
        "z2ui5/core/ViewSlots": {
          destroy: (ctx, key) => seen.push([ctx, key]),
        },
      },
    });
    const oController = {};
    FrontendAction.execute(oController, [
      "CONTROL_GLOBAL",
      "VIEW_SLOTS",
      "destroy",
      "POPUP",
    ]);
    FrontendAction.execute(oController, ["VIEW_SLOTS", "destroy", "POPOVER"]);
    expect(seen).toEqual([
      [specCtx, "POPUP"],
      [specCtx, "POPOVER"],
    ]);
  });

  test("VIEW_SLOTS display and updateModel are no actions any more", () => {
    // a response displays through its VIEWS section and pushes its model
    // by carrying one (View1) - both were action targets until protocol 3
    // and stayed whitelisted without a writer. A view wire must not be
    // able to build a slot from a string it names, or to fan the last
    // response's model out again
    const { FrontendAction, calls, errors } = load();
    FrontendAction.execute({}, [
      "CONTROL_GLOBAL",
      "VIEW_SLOTS",
      "display",
      "POPOVER",
      "<Popover/>",
      { openById: "btn1" },
    ]);
    FrontendAction.execute({}, ["CONTROL_GLOBAL", "VIEW_SLOTS", "updateModel"]);
    expect(calls).toEqual([]);
    expect(errors).toEqual([
      "CONTROL_GLOBAL: 'VIEW_SLOTS.display' not allowed",
      "CONTROL_GLOBAL: 'VIEW_SLOTS.updateModel' not allowed",
    ]);
  });

  test("an unlisted VIEW_SLOTS method is rejected", () => {
    const { FrontendAction, errors } = load();
    FrontendAction.execute({}, [
      "CONTROL_GLOBAL",
      "VIEW_SLOTS",
      "wipe",
      "POPUP",
    ]);
    expect(errors[0]).toContain("not allowed");
  });

  test("FORMATTING.setCustomCurrencies parses its JSON payload", () => {
    const { FrontendAction, ctx } = load();
    const set = [];
    // the module id is asserted, not assumed: this stub answered
    // "sap/ui/core/Formatting" until 2026-08-23 - a module no UI5 release has -
    // so the test passed while every real call resolved to undefined and did
    // nothing. A stub that mirrors the code under test proves only that the two
    // agree.
    ctx.sap.ui.require = (name) =>
      name === "sap/base/i18n/Formatting"
        ? { setCustomCurrencies: (v) => set.push(v) }
        : null;
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "FORMATTING",
      "setCustomCurrencies",
      '{"BGN4":{"digits":4},"WWWW":{"digits":5}}',
    ]);
    expect(set).toEqual([{ BGN4: { digits: 4 }, WWWW: { digits: 5 } }]);
  });

  test("FORMATTING asks for the module id UI5 actually ships", () => {
    const { FrontendAction, ctx } = load();
    const asked = [];
    ctx.sap.ui.require = (name) => {
      asked.push(name);
      return { setCustomCurrencies: () => {} };
    };
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "FORMATTING",
      "setCustomCurrencies",
      "{}",
    ]);
    // sap/base/i18n/Formatting is the one Formatting module in OpenUI5 and the
    // one Core.js loads; sap/ui/core/Formatting does not exist
    expect(asked).toContain("sap/base/i18n/Formatting");
  });

  test("a trailing object stays an ARGUMENT on a non-message target", () => {
    // the options extraction applies to a `display` target only - everywhere
    // else a trailing object is a declared argument kind and must reach the
    // method as one
    const { FrontendAction, ctx } = load();
    const added = [];
    ctx.sap.ui.require = (name) =>
      name === "sap/base/i18n/Formatting"
        ? { addCustomCurrencies: (...a) => added.push(a) }
        : null;
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "FORMATTING",
      "addCustomCurrencies",
      { BGN4: { digits: 4 } },
    ]);
    expect(added).toEqual([[{ BGN4: { digits: 4 } }]]);
  });
});

test.describe("an action the dispatch does not know", () => {
  test("an unknown action is reported, not dropped silently", () => {
    const { FrontendAction, errors } = load();
    FrontendAction.execute(null, ["NO_SUCH_ACTION"]);
    expect(errors).toHaveLength(1);
    expect(errors[0]).toContain("unknown action 'NO_SUCH_ACTION'");
  });
});

/* An icon collection outside the default SAP-icons font resolves only after
 * IconPool.registerFont. A normal UI5 app does that in its Component's init;
 * an abap2UI5 app has no Component, and IconPool is a module singleton no
 * other target could reach - so the URI rendered no glyph, silently. */
test.describe("ICON_POOL (registering an icon collection)", () => {
  function withIconPool() {
    const fonts = [];
    const { FrontendAction, errors } = load({
      requires: {
        "sap/ui/core/IconPool": { registerFont: (cfg) => fonts.push(cfg) },
      },
    });
    return { FrontendAction, fonts, errors };
  }

  test("registers the collection, resolving the module path to a URL", () => {
    const { FrontendAction, fonts } = withIconPool();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "ICON_POOL",
      "registerFont",
      "SAP-icons-TNT",
      "sap/tnt/themes/base/fonts/",
    ]);
    expect(fonts.length).toEqual(1);
    expect(fonts[0].fontFamily).toEqual("SAP-icons-TNT");
    // toUrl turned the module path into something rooted, not passed raw
    expect(fonts[0].fontURI).not.toEqual("sap/tnt/themes/base/fonts/");
    expect(fonts[0].fontURI).toContain("sap/tnt/themes/base/fonts/");
  });

  test("an absolute URL is passed through untouched", () => {
    const { FrontendAction, fonts } = withIconPool();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "ICON_POOL",
      "registerFont",
      "MyFont",
      "https://example.org/fonts/",
    ]);
    expect(fonts[0].fontURI).toEqual("https://example.org/fonts/");
  });

  test("the same collection is registered once, not on every roundtrip", () => {
    const { FrontendAction, fonts } = withIconPool();
    const call = () =>
      FrontendAction.execute(null, [
        "CONTROL_GLOBAL",
        "ICON_POOL",
        "registerFont",
        "SAP-icons-TNT",
        "sap/tnt/themes/base/fonts/",
      ]);
    call();
    call();
    call();
    expect(fonts.length).toEqual(1);
  });

  test("a missing fontURI is reported instead of registering a broken font", () => {
    const { FrontendAction, fonts, errors } = withIconPool();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "ICON_POOL",
      "registerFont",
      "SAP-icons-TNT",
    ]);
    expect(fonts.length).toEqual(0);
    expect(errors.join(" ")).toContain("fontURI");
  });

  // A release without the module never reaches the hook at all: the
  // CONTROL_GLOBAL dispatch resolves the target first and refuses the call.
  // That is why the hook takes the resolved IconPool as an argument instead
  // of requiring it a second time to re-check what was already checked.
  test("a UI5 without the module is refused by the dispatch itself", () => {
    // no `requires` entry: the lazy require answers null
    const { FrontendAction, errors } = load();
    FrontendAction.execute(null, [
      "CONTROL_GLOBAL",
      "ICON_POOL",
      "registerFont",
      "SAP-icons-TNT",
      "sap/tnt/themes/base/fonts/",
    ]);
    expect(errors).toEqual([
      "CONTROL_GLOBAL: 'ICON_POOL.registerFont' not available",
    ]);
  });
});

test.describe("CONTROL_BY_ID", () => {
  test("resolves the control and casts the args", () => {
    const { FrontendAction, calls, controls } = load();
    controls.myTable = { scrollToIndex: (i) => calls.push(["scroll", i]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "myTable",
      "",
      "scrollToIndex",
      "42",
    ]);
    expect(calls).toEqual([["scroll", 42]]);
  });

  // sap.m.Tree and sap.ui.table.TreeTable both expand/collapse by INDEX, and
  // only the table hands indices over (getSelectedIndices). The m.Tree route
  // is getSelectedItems() + indexOfItem() - a loop, and a loop in an event
  // argument needs a JS callback the UI5 expression grammar cannot parse at
  // all, so the app has no spelling for this without the synthetic method.
  test("expandSelected maps an m.Tree selection to indices", () => {
    const { FrontendAction, calls, controls } = load();
    const items = [{ k: "a" }, { k: "b" }, { k: "c" }];
    controls.myTree = {
      getSelectedItems: () => [items[2], items[0]],
      indexOfItem: (o) => items.indexOf(o),
      expand: (i) => calls.push(["expand", i]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "myTree",
      "",
      "expandSelected",
    ]);
    expect(calls).toEqual([["expand", [2, 0]]]);
  });

  test("collapseSelected reads a TreeTable's indices directly", () => {
    const { FrontendAction, calls, controls } = load();
    controls.myTable = {
      getSelectedIndices: () => [1, 4],
      collapse: (i) => calls.push(["collapse", i]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "myTable",
      "",
      "collapseSelected",
    ]);
    expect(calls).toEqual([["collapse", [1, 4]]]);
  });

  // an index of -1 means the tree no longer holds that item; expand(-1) is not
  // a smaller mistake than expand(undefined)
  test("expandSelected drops an item the tree no longer holds", () => {
    const { FrontendAction, calls, controls } = load();
    const kept = { k: "a" };
    controls.myTree = {
      getSelectedItems: () => [kept, { k: "gone" }],
      indexOfItem: (o) => (o === kept ? 0 : -1),
      expand: (i) => calls.push(["expand", i]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "myTree",
      "",
      "expandSelected",
    ]);
    expect(calls).toEqual([["expand", [0]]]);
  });

  // nothing selected is not an error - and not a re-render of a tree the user
  // did not touch either
  test("expandSelected on an empty selection calls nothing", () => {
    const { FrontendAction, calls, controls, errors } = load();
    controls.myTree = {
      getSelectedItems: () => [],
      indexOfItem: () => -1,
      expand: (i) => calls.push(["expand", i]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "myTree",
      "",
      "expandSelected",
    ]);
    expect(calls).toEqual([]);
    expect(errors).toEqual([]);
  });

  test("expandSelected on a control with no selection says so", () => {
    const { FrontendAction, calls, controls, errors } = load();
    controls.notATree = { expand: (i) => calls.push(["expand", i]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "notATree",
      "",
      "expandSelected",
    ]);
    expect(calls).toEqual([]);
    expect(errors.join(" ")).toContain("no selection");
  });

  // sap.m.p13n.SelectionPanel/SortPanel/GroupPanel take their items through
  // setP13nData() only - the panels expose no bindable aggregation for them -
  // so seeding a p13n popup used to need hand-written custom JS. The `object`
  // arg kind carries the whole item list as one JSON payload.
  test("casts the setP13nData payload from JSON (p13n panels)", () => {
    const { FrontendAction, calls, controls } = load();
    controls.columnsPanel = {
      setP13nData: (data) => calls.push(["setP13nData", data]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "columnsPanel",
      "",
      "setP13nData",
      '[{"name":"key1","label":"City","visible":true}]',
    ]);
    expect(calls).toEqual([
      ["setP13nData", [{ name: "key1", label: "City", visible: true }]],
    ]);
  });

  // A control CLONED from an aggregation template has no id the backend can
  // spell: UI5 mints it as `<templateId>-<parentId>-<index>` and the parent id
  // carries the runtime view prefix (measured: `v1--tpl-v1--car-0`). So an
  // aggregation item is addressed positionally - "<id>/<aggregation>/<index>" -
  // which is the UI5 controller idiom oCarousel.getPages()[i] no id-based call
  // can express (sap.m.sample.ComparisonPattern, app 012).
  // An id that did not resolve was reported as "'<method>' not callable" -
  // which sent the reader looking for a wrong method name when the id was
  // the problem (a typo, a closed popup's control, an unrendered view).
  test("an id that resolves to no control says so, naming the view", () => {
    const { FrontendAction, errors } = load();
    FrontendAction.execute(null, ["CONTROL_BY_ID", "nope", "POPUP", "setText"]);
    FrontendAction.execute(null, ["CONTROL_BY_ID", "nope", "", "setText"]);
    expect(errors).toEqual([
      "CONTROL_BY_ID: no control 'nope' in view 'POPUP' - 'setText' not called",
      "CONTROL_BY_ID: no control 'nope' - 'setText' not called",
    ]);
  });

  test.describe("aggregation-item addressing", () => {
    function carousel(calls, controls) {
      const pages = [{ id: "p0" }, { id: "p1" }, { id: "p2" }];
      controls.car = {
        getAggregation: (name) => (name === "pages" ? pages : null),
        setActivePage: (p) => calls.push(["setActivePage", p]),
      };
      return pages;
    }

    test("resolves the Nth item of an aggregation", () => {
      const { FrontendAction, calls, controls } = load();
      const pages = carousel(calls, controls);
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        "car",
        "",
        "setActivePage",
        "car/pages/2",
      ]);
      expect(calls).toEqual([["setActivePage", pages[2]]]);
    });

    test("index 0 is an item, not an empty argument", () => {
      const { FrontendAction, calls, controls } = load();
      const pages = carousel(calls, controls);
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        "car",
        "",
        "setActivePage",
        "car/pages/0",
      ]);
      expect(calls).toEqual([["setActivePage", pages[0]]]);
    });

    /* castArgAuto has to map ""/" " to false - that is the ABAP boolean
     * contract - which used to leave the EMPTY STRING unspellable on the
     * unlisted-method path. UI5 does not reject a boolean for a string
     * property, it casts it, so setText("") arrived as setText(false) and
     * rendered the word "false". The declared property type settles it now. */
    function labelled(calls, controls, type) {
      controls.lbl = {
        getMetadata: () => ({ getAllProperties: () => ({ text: { type } }) }),
        setText: (v) => calls.push(["setText", v]),
        setVisible: (v) => calls.push(["setVisible", v]),
      };
    }

    test("an empty argument reaches a string property AS the empty string", () => {
      const { FrontendAction, calls, controls } = load();
      labelled(calls, controls, "string");
      FrontendAction.execute(null, ["CONTROL_BY_ID", "lbl", "", "setText", ""]);
      expect(calls).toEqual([["setText", ""]]);
    });

    test("a text that reads as JSON reaches a string property as the text", () => {
      const { FrontendAction, calls, controls } = load();
      labelled(calls, controls, "string");
      const setText = (v) =>
        FrontendAction.execute(null, ["CONTROL_BY_ID", "lbl", "", "setText", v]);
      setText({ a: 1 });
      setText(["A"]);
      expect(calls).toEqual([
        ["setText", '{"a":1}'],
        ["setText", '["A"]'],
      ]);
    });

    /* The PRIMITIVE type decides, not the declared name: ManagedObject casts
     * a boolean to text only for the type named exactly "string" - every
     * string-DERIVED type (sap.ui.core.CSSSize, URI, ID, CSSColor) is
     * validated as it is. So `setWidth("")` inferred to `false` threw
     * '"false" is of type boolean, expected sap.ui.core.CSSSize', and
     * `setSrc("")` passed URI validation as the relative path "false". */
    function typed(calls, controls, name, primitive) {
      const prop = {
        type: name,
        getType: () => ({
          getPrimitiveType: () => ({ getName: () => primitive }),
        }),
      };
      controls.img = {
        getMetadata: () => ({
          getAllProperties: () => ({ width: prop, src: prop }),
        }),
        setWidth: (v) => calls.push(["setWidth", v]),
        setSrc: (v) => calls.push(["setSrc", v]),
      };
    }

    test("an empty argument reaches a string-DERIVED property as the empty string", () => {
      const { FrontendAction, calls, controls } = load();
      typed(calls, controls, "sap.ui.core.CSSSize", "string");
      FrontendAction.execute(null, ["CONTROL_BY_ID", "img", "", "setWidth", ""]);
      FrontendAction.execute(null, ["CONTROL_BY_ID", "img", "", "setSrc", "X"]);
      expect(calls).toEqual([
        ["setWidth", ""],
        ["setSrc", "X"],
      ]);
    });

    test("a non-string primitive keeps the boolean inference", () => {
      const { FrontendAction, calls, controls } = load();
      typed(calls, controls, "sap.ui.core.Percentage", "int");
      FrontendAction.execute(null, ["CONTROL_BY_ID", "img", "", "setWidth", ""]);
      expect(calls).toEqual([["setWidth", false]]);
    });

    test("a string property keeps 'X' and 'true' as text, not as booleans", () => {
      const { FrontendAction, calls, controls } = load();
      labelled(calls, controls, "string");
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        "lbl",
        "",
        "setText",
        "X",
      ]);
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        "lbl",
        "",
        "setText",
        "true",
      ]);
      expect(calls).toEqual([
        ["setText", "X"],
        ["setText", "true"],
      ]);
    });

    test("the ABAP boolean contract is untouched where the property is not a string", () => {
      const { FrontendAction, calls, controls } = load();
      labelled(calls, controls, "string");
      // setVisible is not declared in the property map, so nothing overrides
      // the inference: "X" is still true and "" still false
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        "lbl",
        "",
        "setVisible",
        "X",
      ]);
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        "lbl",
        "",
        "setVisible",
        " ",
      ]);
      expect(calls).toEqual([
        ["setVisible", true],
        ["setVisible", false],
      ]);
    });

    test("a plain id still resolves exactly as before", () => {
      // toDetail, not to: `to` takes the pageId kind now (see the
      // page-id navigation describe below), and this test is about the
      // plain-id vs "<id>/<aggregation>/<index>" resolution forms, which
      // both kinds share.
      const { FrontendAction, calls, controls } = load();
      const page2 = { id: "page2" };
      controls.page2 = page2;
      controls.SplitApp = {
        toDetail: (ctrl) => calls.push(["toDetail", ctrl]),
      };
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        "SplitApp",
        "",
        "toDetail",
        "page2",
      ]);
      expect(calls).toEqual([["toDetail", page2]]);
    });

    test("an out-of-range index is reported, not silently passed as undefined", () => {
      const { FrontendAction, calls, errors, controls } = load();
      carousel(calls, controls);
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        "car",
        "",
        "setActivePage",
        "car/pages/9",
      ]);
      expect(calls).toEqual([["setActivePage", null]]);
      expect(errors.join(" ")).toContain("3 item(s)");
    });

    test("a single-valued aggregation is refused", () => {
      const { FrontendAction, calls, errors, controls } = load();
      carousel(calls, controls);
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        "car",
        "",
        "setActivePage",
        "car/footer/0",
      ]);
      expect(errors.join(" ")).toContain("no multiple aggregation");
    });

    test("an unknown owner control is reported", () => {
      const { FrontendAction, errors, controls } = load();
      controls.car = { setActivePage: () => {} };
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        "car",
        "",
        "setActivePage",
        "nosuch/pages/0",
      ]);
      expect(errors.join(" ")).toContain("nosuch");
    });
  });

  test("rejects a framework-hostile method (destroy is on the denylist)", () => {
    const { FrontendAction, calls, errors, controls } = load();
    controls.x = { destroy: () => calls.push(["destroy"]) };
    FrontendAction.execute(null, ["CONTROL_BY_ID", "x", "", "destroy"]);
    expect(calls).toHaveLength(0);
    expect(errors).toHaveLength(1);
  });

  // UI5 calls these itself: a second init( ) builds a control's inner
  // controls again, a rendering hook runs against a DOM that did not render
  test("rejects the lifecycle hooks (init/onBeforeRendering/onAfterRendering)", () => {
    const { FrontendAction, calls, errors, controls } = load();
    const hooks = ["init", "onBeforeRendering", "onAfterRendering"];
    controls.x = {};
    for (const m of hooks) controls.x[m] = () => calls.push([m]);
    for (const m of hooks) {
      FrontendAction.execute(null, ["CONTROL_BY_ID", "x", "", m]);
    }
    expect(calls).toHaveLength(0);
    expect(errors).toHaveLength(3);
  });

  test("rejects other denied methods (setModel/setParent/bindProperty/attachPress)", () => {
    const { FrontendAction, calls, errors, controls } = load();
    controls.x = {
      setModel: () => calls.push(["setModel"]),
      setParent: () => calls.push(["setParent"]),
      bindProperty: () => calls.push(["bindProperty"]),
      attachPress: () => calls.push(["attachPress"]),
    };
    for (const m of ["setModel", "setParent", "bindProperty", "attachPress"]) {
      FrontendAction.execute(null, ["CONTROL_BY_ID", "x", "", m]);
    }
    expect(calls).toHaveLength(0);
    expect(errors).toHaveLength(4);
  });

  test("rejects the GENERIC reflection mutators by exact name", () => {
    const { FrontendAction, calls, errors, controls } = load();
    const generic = [
      "setAggregation",
      "addAggregation",
      "insertAggregation",
      "removeAggregation",
      "removeAllAggregation",
      "destroyAggregation",
      "setAssociation",
      "addAssociation",
      "removeAssociation",
      "removeAllAssociation",
    ];
    controls.x = {};
    for (const m of generic) controls.x[m] = () => calls.push([m]);
    for (const m of generic) {
      FrontendAction.execute(null, ["CONTROL_BY_ID", "x", "", m, "items"]);
    }
    expect(calls).toHaveLength(0);
    expect(errors).toHaveLength(generic.length);
  });

  test("but the NAMED per-aggregation mutators that share their prefix are allowed", () => {
    const { FrontendAction, calls, errors, controls } = load();
    // the deny entries are "removeAllAggregation"/"destroy"/... by exact name,
    // so these keep working: they detach or destroy children the control owns,
    // the same footprint the long-allowed removeItem has (app 307's
    // Calendar.removeAllSelectedDates has no bindable alternative - the
    // control writes the user's selection into that aggregation itself).
    const named = [
      "removeAllSelectedDates",
      "removeAllItems",
      "removeAllContent",
      "destroySpecialDates",
      "destroyItems",
      "removeItem",
    ];
    controls.cal = {};
    for (const m of named) controls.cal[m] = () => calls.push([m]);
    for (const m of named) {
      FrontendAction.execute(null, ["CONTROL_BY_ID", "cal", "", m]);
    }
    expect(calls).toEqual(named.map((m) => [m]));
    expect(errors).toHaveLength(0);
  });

  test("calls an unlisted but safe public method (generalized allowlist)", () => {
    const { FrontendAction, calls, controls } = load();
    // enablePostButton is NOT in CONTROL_METHODS, but it is a public, non-denied
    // setter on a core control -> callable without whitelisting it (app 236).
    controls.feed = {
      enablePostButton: (b) => calls.push(["enablePostButton", b]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "feed",
      "",
      "enablePostButton",
      "X",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "feed",
      "",
      "enablePostButton",
      " ",
    ]);
    expect(calls).toEqual([
      ["enablePostButton", true],
      ["enablePostButton", false],
    ]);
  });

  test("infers arg types for an unlisted method (X/space->bool, else string)", () => {
    const { FrontendAction, calls, controls } = load();
    controls.c = {
      setValueState: (...a) => calls.push(["setValueState", ...a]),
    };
    // a genuine string arg passes through; only the ABAP bool tokens convert
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "c",
      "",
      "setValueState",
      "Error",
    ]);
    expect(calls).toEqual([["setValueState", "Error"]]);
  });

  test("a listed method still wins over inference (explicit kinds)", () => {
    const { FrontendAction, calls, controls } = load();
    // setHiddenInPopin is listed as ["object"] -> arg is JSON.parsed, not left a string
    controls.t = {
      setHiddenInPopin: (a) => calls.push(["setHiddenInPopin", a]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "t",
      "",
      "setHiddenInPopin",
      '["High"]',
    ]);
    expect(calls).toEqual([["setHiddenInPopin", ["High"]]]);
  });

  test("setSticky receives its ARRAY, not the raw string", () => {
    const { FrontendAction, calls, controls } = load();
    // without the ["object"] kind the inference would hand over a string and
    // sap.m.ListBase would reject it
    controls.tab = { setSticky: (a) => calls.push(["setSticky", a]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "tab",
      "",
      "setSticky",
      '["ColumnHeaders","HeaderToolbar"]',
    ]);
    expect(calls).toEqual([["setSticky", ["ColumnHeaders", "HeaderToolbar"]]]);
  });

  // an argument that is no JSON is logged and the method is NOT called: an
  // empty object in its place made sap.m.ListBase fail a second time, with a
  // type error that named no argument
  test("a malformed object argument skips the call", () => {
    const { FrontendAction, calls, errors, controls } = load();
    controls.tab = { setSticky: (a) => calls.push(["setSticky", a]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "tab",
      "",
      "setSticky",
      "[ColumnHeaders",
    ]);
    expect(calls).toEqual([]);
    expect(errors.join(" ")).toContain("malformed object argument");
  });

  test("setSelectedSection clears the association on an EMPTY argument", () => {
    const { FrontendAction, calls, controls } = load();
    const goals = { id: "goals" };
    controls.goals = goals;
    controls.opl = {
      setSelectedSection: (a) => calls.push(["setSelectedSection", a]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "opl",
      "",
      "setSelectedSection",
      "goals",
    ]);
    // empty -> null, NOT the `false` the inference path would produce
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "opl",
      "",
      "setSelectedSection",
      "",
    ]);
    expect(calls).toEqual([
      ["setSelectedSection", goals],
      ["setSelectedSection", null],
    ]);
  });

  test("setSelectedSection still clears when the wire dropped the trailing empty arg", () => {
    const { FrontendAction, calls, controls } = load();
    controls.opl = {
      setSelectedSection: (...a) => calls.push(["setSelectedSection", ...a]),
    };
    // get_t_arg drops a TRAILING empty t_arg entry, so the action arrives with
    // no argument at all - a nullable kind is padded so the call is explicit
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "opl",
      "",
      "setSelectedSection",
    ]);
    expect(calls).toEqual([["setSelectedSection", null]]);
  });

  test("css writes a whitelisted declaration onto the control's DOM node", () => {
    const { FrontendAction, controls } = load();
    const set = [];
    controls.page = {
      getDomRef: () => ({ style: { setProperty: (p, v) => set.push([p, v]) } }),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "page",
      "",
      "css",
      "width",
      "60%",
    ]);
    expect(set).toEqual([["width", "60%"]]);
  });

  test("css rejects a property outside the whitelist and a control with no DOM ref", () => {
    const { FrontendAction, controls, errors } = load();
    const set = [];
    controls.page = {
      getDomRef: () => ({ style: { setProperty: (p, v) => set.push([p, v]) } }),
    };
    controls.hidden = { getDomRef: () => null };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "page",
      "",
      "css",
      "position",
      "absolute",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "hidden",
      "",
      "css",
      "width",
      "60%",
    ]);
    expect(set).toHaveLength(0);
    expect(errors).toHaveLength(2);
  });

  test("open/close without args stay true no-arg calls (popup-mode PDFViewer, Dialog)", () => {
    const { FrontendAction, calls, controls } = load();
    controls.pdfViewer = {
      open: (...a) => calls.push(["open", a.length]),
      close: (...a) => calls.push(["close", a.length]),
    };
    FrontendAction.execute(null, ["CONTROL_BY_ID", "pdfViewer", "", "open"]);
    FrontendAction.execute(null, ["CONTROL_BY_ID", "pdfViewer", "", "close"]);
    expect(calls).toEqual([
      ["open", 0],
      ["close", 0],
    ]);
  });

  test("open passes the optional page key through (ViewSettingsDialog)", () => {
    const { FrontendAction, calls, controls } = load();
    controls.vsd = { open: (page) => calls.push(["open", page]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "vsd",
      "",
      "open",
      "filter",
    ]);
    expect(calls).toEqual([["open", "filter"]]);
  });

  test("to passes the optional transitionName (NavContainer animation)", () => {
    // the first argument is the RESOLVED page's id (the pageId kind - see
    // the page-id navigation describe at the end of this file); only the
    // trailing transitionName is under test here
    const { FrontendAction, calls, controls } = load();
    const page2 = { getId: () => "v1--page2" };
    controls.page2 = page2;
    controls.NavCon = { to: (...a) => calls.push(["to", ...a]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "NavCon",
      "",
      "to",
      "page2",
      "fade",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "NavCon",
      "",
      "to",
      "page2",
    ]);
    expect(calls).toEqual([
      ["to", "v1--page2", "fade"],
      ["to", "v1--page2"],
    ]);
  });

  test("goToStep resolves the step and casts the focus flag (Wizard)", () => {
    const { FrontendAction, calls, controls } = load();
    const step2 = { id: "STEP2" };
    controls.STEP2 = step2;
    controls.wiz = { goToStep: (s, b) => calls.push(["goToStep", s, b]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "wiz",
      "",
      "goToStep",
      "STEP2",
      "X",
    ]);
    expect(calls).toEqual([["goToStep", step2, true]]);
  });

  test("openBy anchors to the resolved control (not its DOM ref)", () => {
    // Every sap.m openBy accepts a control, and MessagePopover.openBy needs
    // one (it dereferences getParent()), so the anchor is the control itself.
    const { FrontendAction, calls, controls } = load();
    const anchor = { getDomRef: () => ({ tagName: "BUTTON" }) };
    controls.anchorBtn = anchor;
    controls.HiddenDP = { openBy: (ref) => calls.push(["openBy", ref]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "HiddenDP",
      "",
      "openBy",
      "anchorBtn",
    ]);
    expect(calls).toEqual([["openBy", anchor]]);
  });

  test("openBy anchors to the control even when it is not rendered yet", () => {
    const { FrontendAction, calls, controls } = load();
    const anchor = { getDomRef: () => null };
    controls.anchorBtn = anchor;
    controls.HiddenDP = { openBy: (ref) => calls.push(["openBy", ref]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "HiddenDP",
      "",
      "openBy",
      "anchorBtn",
    ]);
    expect(calls).toEqual([["openBy", anchor]]);
  });

  test("toggleBy opens the control anchored to the control when closed", () => {
    const { FrontendAction, calls, controls } = load();
    const anchor = { getDomRef: () => ({ tagName: "BUTTON" }) };
    controls.anchorBtn = anchor;
    controls.theMenu = {
      isOpen: () => false,
      openBy: (ref) => calls.push(["openBy", ref]),
      close: () => calls.push(["close"]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "theMenu",
      "",
      "toggleBy",
      "anchorBtn",
    ]);
    expect(calls).toEqual([["openBy", anchor]]);
  });

  test("toggleBy closes the control when it is already open", () => {
    const { FrontendAction, calls, controls } = load();
    controls.anchorBtn = { getDomRef: () => ({}) };
    controls.theMenu = {
      isOpen: () => true,
      openBy: (ref) => calls.push(["openBy", ref]),
      close: () => calls.push(["close"]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "theMenu",
      "",
      "toggleBy",
      "anchorBtn",
    ]);
    expect(calls).toEqual([["close"]]);
  });

  // The anchored opens are the one CONTROL_BY_ID path that can run a whole
  // roundtrip later (the anchor renders when the response that made it
  // visible lands), so they carry the same liveness guard as the timer tick
  // and the SET_FOCUS retry. Lib.whenRendered's own `owner` guard cannot
  // supply it: it asks isDestroyed( ), which a controller never answers.
  test("an anchored open whose app died in between opens nothing", () => {
    const { FrontendAction, calls, controls } = load();
    controls.anchorBtn = { getDomRef: () => ({}) };
    controls.theMenu = {
      isOpen: () => false,
      openBy: (ref) => calls.push(["openBy", ref]),
      close: () => calls.push(["close"]),
    };
    const dead = { isDestroyed: () => true };
    FrontendAction.execute(dead, [
      "CONTROL_BY_ID",
      "theMenu",
      "",
      "toggleBy",
      "anchorBtn",
    ]);
    FrontendAction.execute(dead, [
      "CONTROL_BY_ID",
      "theMenu",
      "",
      "openBy",
      "anchorBtn",
    ]);
    expect(calls).toEqual([]);
  });

  // The pseudo-method table is prototype-less (Object.create(null)): its keys
  // come off the wire, and a plain object would answer for every name
  // Object.prototype carries - `toString` would have been dispatched as a
  // pseudo-method instead of falling through to the control's own method.
  test("a wire name Object.prototype carries is no pseudo-method", () => {
    const { FrontendAction, calls, controls } = load();
    controls.thing = { toString: () => calls.push(["toString"]) };
    FrontendAction.execute(null, ["CONTROL_BY_ID", "thing", "", "toString"]);
    expect(calls).toEqual([["toString"]]);
  });

  // The target resolves through the same helper the `controlId` argument kind
  // uses, so an aggregation item addresses a TARGET too - it used to be a
  // re-implementation that only understood a plain id.
  test("an aggregation item can be the target of the call", () => {
    const { FrontendAction, calls, controls } = load();
    const page = { focus: () => calls.push(["focus"]) };
    controls.carousel = {
      getAggregation: (name) => (name === "pages" ? [{}, page] : null),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "carousel/pages/1",
      "",
      "focus",
    ]);
    expect(calls).toEqual([["focus"]]);
  });

  test("setActivePage resolves the page control (Carousel)", () => {
    const { FrontendAction, calls, controls } = load();
    const page2 = { id: "carPage2" };
    controls.carPage2 = page2;
    controls.carousel = {
      setActivePage: (p) => calls.push(["setActivePage", p]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "carousel",
      "",
      "setActivePage",
      "carPage2",
    ]);
    expect(calls).toEqual([["setActivePage", page2]]);
  });

  test("discardProgress/setNextStep resolve their controlId arg (wizard)", () => {
    const { FrontendAction, calls, controls } = load();
    const step2 = { id: "STEP2" };
    const step22 = { id: "STEP22" };
    controls.STEP2 = step2;
    controls.STEP22 = step22;
    controls.wiz = { discardProgress: (s) => calls.push(["discard", s]) };
    step2.setNextStep = (s) => calls.push(["next", s]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "wiz",
      "",
      "discardProgress",
      "STEP2",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "STEP2",
      "",
      "setNextStep",
      "STEP22",
    ]);
    expect(calls).toEqual([
      ["discard", step2],
      ["next", step22],
    ]);
  });

  /* Without a CONTROL_METHODS entry setCurrentStep took the unlisted-method
     path, which hands the RAW literal over. sap.m.Wizard then does
     `Element.getElementById(vStepId)` against a _pageStack of PREFIXED ids,
     finds nothing, and logs "The given step could not be set as current step."
     while doing nothing - a silent no-op, no wrong target and no exception.
     Reported from samples-controls app 101, whose port reproduces the
     original's setCurrentStep( ProductInfoStep ) on a failed validation. Same
     shape as the backToPage/pageId gap closed in #2670. */
  test("setCurrentStep resolves its controlId arg (wizard)", () => {
    const { FrontendAction, calls, controls } = load();
    const step2 = { id: "STEP2" };
    controls.STEP2 = step2;
    controls.wiz = { setCurrentStep: (s) => calls.push(["current", s]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "wiz",
      "",
      "setCurrentStep",
      "STEP2",
    ]);
    // the CONTROL, not the string the backend sent
    expect(calls).toEqual([["current", step2]]);
  });

  test("setExpanded casts the ABAP bool ('X'/'')", () => {
    const { FrontendAction, calls, controls } = load();
    controls.panel = { setExpanded: (b) => calls.push(["expand", b]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "panel",
      "",
      "setExpanded",
      "X",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "panel",
      "",
      "setExpanded",
      "",
    ]);
    expect(calls).toEqual([
      ["expand", true],
      ["expand", false],
    ]);
  });

  test("add/remove/toggleStyleClass pass the class name through", () => {
    const { FrontendAction, calls, controls } = load();
    controls.dlg = {
      addStyleClass: (c) => calls.push(["add", c]),
      removeStyleClass: (c) => calls.push(["remove", c]),
      toggleStyleClass: (c) => calls.push(["toggle", c]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "dlg",
      "",
      "addStyleClass",
      "myClass",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "dlg",
      "",
      "removeStyleClass",
      "myClass",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "dlg",
      "",
      "toggleStyleClass",
      "myClass",
    ]);
    expect(calls).toEqual([
      ["add", "myClass"],
      ["remove", "myClass"],
      ["toggle", "myClass"],
    ]);
  });

  test("toDetail/toMaster resolve their page control (SplitApp/SplitContainer)", () => {
    const { FrontendAction, calls, controls } = load();
    const detail = { id: "detailDetail" };
    const master = { id: "master2" };
    controls.detailDetail = detail;
    controls.master2 = master;
    controls.split = {
      toDetail: (p) => calls.push(["toDetail", p]),
      toMaster: (p) => calls.push(["toMaster", p]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "split",
      "",
      "toDetail",
      "detailDetail",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "split",
      "",
      "toMaster",
      "master2",
    ]);
    expect(calls).toEqual([
      ["toDetail", detail],
      ["toMaster", master],
    ]);
  });

  // their second argument is the transition, as it is `to`'s: declared with
  // one kind, castArgs cut it off
  test("toDetail/toMaster keep the transition name", () => {
    const { FrontendAction, calls, controls } = load();
    const detail = { id: "detailDetail" };
    controls.detailDetail = detail;
    controls.split = {
      toDetail: (...a) => calls.push(["toDetail", ...a]),
      toMaster: (...a) => calls.push(["toMaster", ...a]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "split",
      "",
      "toDetail",
      "detailDetail",
      "flip",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "split",
      "",
      "toMaster",
      "detailDetail",
    ]);
    expect(calls).toEqual([
      ["toDetail", detail, "flip"],
      ["toMaster", detail],
    ]);
  });

  test("backDetail/backMaster stay no-arg calls (SplitApp/SplitContainer)", () => {
    const { FrontendAction, calls, controls } = load();
    controls.split = {
      backDetail: (...a) => calls.push(["backDetail", a.length]),
      backMaster: (...a) => calls.push(["backMaster", a.length]),
    };
    FrontendAction.execute(null, ["CONTROL_BY_ID", "split", "", "backDetail"]);
    FrontendAction.execute(null, ["CONTROL_BY_ID", "split", "", "backMaster"]);
    expect(calls).toEqual([
      ["backDetail", 0],
      ["backMaster", 0],
    ]);
  });

  test("setMode passes the SplitAppMode string through", () => {
    const { FrontendAction, calls, controls } = load();
    controls.split = { setMode: (m) => calls.push(["setMode", m]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "split",
      "",
      "setMode",
      "StretchCompressMode",
    ]);
    expect(calls).toEqual([["setMode", "StretchCompressMode"]]);
  });

  test("navigateBack stays a no-arg call (QuickView/QuickViewCard)", () => {
    const { FrontendAction, calls, controls } = load();
    controls.qv = {
      navigateBack: (...a) => calls.push(["navigateBack", a.length]),
    };
    FrontendAction.execute(null, ["CONTROL_BY_ID", "qv", "", "navigateBack"]);
    expect(calls).toEqual([["navigateBack", 0]]);
  });
});

test.describe("BINDING_CALL", () => {
  function withListBinding(controls, calls) {
    const binding = {
      filter: (f) => calls.push(["filter", f]),
      sort: (s) => calls.push(["sort", s]),
    };
    controls.idList = {
      getBinding: (agg) => (agg === "items" ? binding : null),
    };
    return binding;
  }

  test("filter builds a Filter from path/operator/value", () => {
    const { FrontendAction, calls, controls } = load();
    withListBinding(controls, calls);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "filter",
      "NAME",
      "Contains",
      "Pro",
    ]);
    expect(calls).toHaveLength(1);
    const [name, filters] = calls[0];
    expect(name).toBe("filter");
    expect(filters).toHaveLength(1);
    expect(filters[0]).toMatchObject({
      path: "NAME",
      operator: "Contains",
      value1: "Pro",
    });
  });

  test("a searched text that reads as JSON filters by the text", () => {
    const { FrontendAction, calls, controls } = load();
    withListBinding(controls, calls);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "filter",
      "NAME",
      "Contains",
      [1],
    ]);
    expect(calls[0][1][0]).toMatchObject({ value1: "[1]" });
  });

  test("no filter values clears the filter (emptied search field)", () => {
    const { FrontendAction, calls, controls } = load();
    withListBinding(controls, calls);
    // the backend arg serializer trims trailing empties, so the cleared-query
    // call arrives without the value argument at all
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "filter",
      "NAME",
      "Contains",
    ]);
    expect(calls).toEqual([["filter", []]]);
  });

  test("a one-sided BT range (empty value1, set value2) is NOT cleared", () => {
    const { FrontendAction, calls, controls } = load();
    withListBinding(controls, calls);
    // empty value1 arrives as an '' placeholder because value2 follows it
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "filter",
      "PRICE",
      "BT",
      "",
      "100",
    ]);
    expect(calls).toHaveLength(1);
    const [name, filters] = calls[0];
    expect(name).toBe("filter");
    expect(filters[0]).toMatchObject({
      path: "PRICE",
      operator: "BT",
      value1: "",
      value2: "100",
    });
  });

  test("rejects a non-whitelisted operator or method", () => {
    const { FrontendAction, calls, errors, controls } = load();
    withListBinding(controls, calls);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "filter",
      "NAME",
      "Any",
      "x",
    ]);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "refresh",
    ]);
    expect(calls).toHaveLength(0);
    expect(errors).toHaveLength(2);
  });

  test("sort builds a Sorter and casts the ABAP bools", () => {
    const { FrontendAction, calls, controls } = load();
    withListBinding(controls, calls);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "sort",
      "NAME",
      "X",
    ]);
    expect(calls).toHaveLength(1);
    const [name, sorters] = calls[0];
    expect(name).toBe("sort");
    expect(sorters[0]).toMatchObject({
      path: "NAME",
      descending: true,
      group: false,
    });
  });

  test("sort with an empty path clears the sort instead of building a Sorter", () => {
    const { FrontendAction, calls, controls, errors } = load();
    withListBinding(controls, calls);
    // the backend drops a trailing empty t_arg entry: no path at all
    FrontendAction.execute(null, ["BINDING_CALL", "idList", "items", "sort"]);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "sort",
      "",
      "X",
    ]);
    expect(calls).toEqual([
      ["sort", undefined],
      ["sort", undefined],
    ]);
    expect(errors).toHaveLength(0);
  });

  test("compound groups JSON builds AND-of-ORs (FacetFilter shape)", () => {
    const { FrontendAction, calls, controls } = load();
    withListBinding(controls, calls);
    const json = JSON.stringify([
      [
        ["CATEGORY", "EQ", "Accessories"],
        ["CATEGORY", "EQ", "Laptops"],
      ],
      [["SUPPLIER_NAME", "EQ", "Technocom"]],
    ]);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "filter",
      json,
    ]);
    expect(calls).toHaveLength(1);
    const [name, filters] = calls[0];
    expect(name).toBe("filter");
    expect(filters).toHaveLength(1);
    const root = filters[0]; // mock Filter stores (aFilters, bAnd) as (path, operator)
    expect(root.operator).toBe(true); // AND across groups
    expect(root.path).toHaveLength(2);
    expect(root.path[0].operator).toBe(false); // OR inside the group
    expect(root.path[0].path).toHaveLength(2);
    expect(root.path[0].path[0]).toMatchObject({
      path: "CATEGORY",
      operator: "EQ",
      value1: "Accessories",
    });
    expect(root.path[1].path[0]).toMatchObject({
      path: "SUPPLIER_NAME",
      operator: "EQ",
      value1: "Technocom",
    });
  });

  test("empty compound groups clear the filter; empty inner groups are skipped", () => {
    const { FrontendAction, calls, controls } = load();
    withListBinding(controls, calls);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "filter",
      "[]",
    ]);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "filter",
      "[[],[]]",
    ]);
    expect(calls).toEqual([
      ["filter", []],
      ["filter", []],
    ]);
  });

  test("compound groups reject bad operators and malformed JSON", () => {
    const { FrontendAction, calls, errors, controls } = load();
    withListBinding(controls, calls);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "filter",
      JSON.stringify([[["NAME", "DROP TABLE", "x"]]]),
    ]);
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "idList",
      "items",
      "filter",
      "[not json",
    ]);
    expect(calls).toHaveLength(0);
    expect(errors).toHaveLength(2);
  });

  test("logs when the control or binding is missing", () => {
    const { FrontendAction, calls, errors } = load();
    FrontendAction.execute(null, [
      "BINDING_CALL",
      "nope",
      "items",
      "filter",
      "NAME",
      "Contains",
      "x",
    ]);
    expect(calls).toHaveLength(0);
    expect(errors).toHaveLength(1);
  });
});

test.describe("BIND_ELEMENT", () => {
  test("element-binds the slot view to <path>/<index>", () => {
    const { FrontendAction, views } = load();
    const bound = [];
    views.POPOVER = { bindElement: (p) => bound.push(p) };
    FrontendAction.execute(null, [
      "BIND_ELEMENT",
      "POPOVER",
      "5",
      "/T_PRODUCTS",
    ]);
    expect(bound).toEqual(["/T_PRODUCTS/5"]);
  });

  test("strips braces from the binding path (client->_bind form)", () => {
    const { FrontendAction, views } = load();
    const bound = [];
    views.POPOVER = { bindElement: (p) => bound.push(p) };
    FrontendAction.execute(null, ["BIND_ELEMENT", "POPOVER", "2", "{/MT_TAB}"]);
    expect(bound).toEqual(["/MT_TAB/2"]);
  });

  // An empty index bound the view to "/T_PRODUCTS/" - the TABLE, so every
  // relative binding of the popup resolved to nothing - and a non-integer
  // one to a row that cannot exist; both without a word.
  for (const index of ["", undefined, "abc", "1.5", "-1", " ", null]) {
    test(`refuses the row index ${JSON.stringify(index)} with a log line`, () => {
      const { FrontendAction, views, errors } = load();
      const bound = [];
      views.POPOVER = { bindElement: (p) => bound.push(p) };
      FrontendAction.execute(null, [
        "BIND_ELEMENT",
        "POPOVER",
        index,
        "/T_PRODUCTS",
      ]);
      expect(bound).toEqual([]);
      expect(
        errors.some((e) =>
          String(e).includes("is no row index of '/T_PRODUCTS'"),
        ),
      ).toBe(true);
    });
  }

  test("takes a numeric index - a bound one, resolved", () => {
    const { FrontendAction, views, errors } = load();
    const bound = [];
    views.POPOVER = { bindElement: (p) => bound.push(p) };
    FrontendAction.execute(null, ["BIND_ELEMENT", "POPOVER", 0, "/T"]);
    FrontendAction.execute(null, ["BIND_ELEMENT", "POPOVER", " 3 ", "/T"]);
    expect(bound).toEqual(["/T/0", "/T/3"]);
    expect(errors).toEqual([]);
  });

  test("strips the $ of the ${ client->_bind( ) } spelling from the path", () => {
    // the backend strips only the braces of the table binding, so
    // |${ client->_bind( t ) }| arrived as "$/T_PRODUCTS"
    const { FrontendAction, views } = load();
    const bound = [];
    views.POPOVER = { bindElement: (p) => bound.push(p) };
    FrontendAction.execute(null, [
      "BIND_ELEMENT",
      "POPOVER",
      "1",
      "$/T_PRODUCTS",
    ]);
    expect(bound).toEqual(["/T_PRODUCTS/1"]);
  });

  test("logs and no-ops when the slot view is missing", () => {
    const { FrontendAction, errors } = load();
    FrontendAction.execute(null, [
      "BIND_ELEMENT",
      "POPOVER",
      "5",
      "/T_PRODUCTS",
    ]);
    expect(errors.some((e) => String(e).includes("no view for slot"))).toBe(
      true,
    );
  });
});

test.describe("SMART_VARIANT_INIT (sap.ui.comp variant management)", () => {
  // A SmartVariantManagement stub: records initialise() calls, reports the
  // controls that registered so far and their wrappers' initialised state.
  function svm(registeredIds, initialisedIds = []) {
    const initialised = [];
    return {
      _oPersoControl: null,
      initialised,
      // sap.ui.comp's own setter: anchors the control AND creates the control
      // promise initialise() checks - a page variant never gets this call
      setPersControler(control) {
        this._oPersoControl = control;
        this._oControlPromise = {};
      },
      getPersonalizableControls: () =>
        registeredIds.map((id) => ({ getControl: () => id })),
      _getControlWrapper: (control) =>
        registeredIds.includes(control?.id)
          ? { bInitialized: initialisedIds.includes(control.id) }
          : null,
      initialise: (fn, control) => initialised.push(control),
    };
  }

  test("anchors the perso control the app named", () => {
    const { FrontendAction, controls } = load();
    const oSVM = svm(["smartFilterBar"]);
    controls.pageVariantId = oSVM;
    controls.smartFilterBar = { id: "smartFilterBar" };
    FrontendAction.execute(null, [
      "SMART_VARIANT_INIT",
      "pageVariantId",
      "smartFilterBar",
    ]);
    expect(oSVM._oPersoControl).toEqual({ id: "smartFilterBar" });
    // the setter, not the field: it also creates the control promise
    expect(oSVM._oControlPromise).toBeTruthy();
  });

  test("falls back to the field when the runtime has no setter", () => {
    const { FrontendAction, controls } = load();
    const oSVM = svm(["smartFilterBar"]);
    delete oSVM.setPersControler;
    controls.pageVariantId = oSVM;
    controls.smartFilterBar = { id: "smartFilterBar" };
    FrontendAction.execute(null, [
      "SMART_VARIANT_INIT",
      "pageVariantId",
      "smartFilterBar",
    ]);
    expect(oSVM._oPersoControl).toEqual({ id: "smartFilterBar" });
  });

  test("initialises a registered control that nobody initialised yet", () => {
    const { FrontendAction, controls } = load();
    const oSVM = svm(["smartFilterBar"]);
    controls.pageVariantId = oSVM;
    controls.smartFilterBar = { id: "smartFilterBar" };
    FrontendAction.execute(null, [
      "SMART_VARIANT_INIT",
      "pageVariantId",
      "smartFilterBar",
    ]);
    expect(oSVM.initialised).toEqual([{ id: "smartFilterBar" }]);
  });

  test("does not re-initialise a control that already ran", () => {
    const { FrontendAction, controls } = load();
    // wrapper already initialised: sap.ui.comp answers a second call with
    // "initialise on ... already executed" - the anchor is all that is left to do
    const oSVM = svm(["smartFilterBar"], ["smartFilterBar"]);
    controls.pageVariantId = oSVM;
    controls.smartFilterBar = { id: "smartFilterBar" };
    FrontendAction.execute(null, [
      "SMART_VARIANT_INIT",
      "pageVariantId",
      "smartFilterBar",
    ]);
    expect(oSVM.initialised).toEqual([]);
    expect(oSVM._oPersoControl).toEqual({ id: "smartFilterBar" });
  });

  test("anchors before the control has registered, initialises after", async () => {
    const { FrontendAction, controls } = load();
    // nothing registered yet - the anchor still has to be placed, because the
    // control's own initialise() aborts without it and marks itself as done
    const registered = [];
    const oSVM = svm(registered);
    controls.pageVariantId = oSVM;
    controls.smartFilterBar = { id: "smartFilterBar" };
    FrontendAction.execute(null, [
      "SMART_VARIANT_INIT",
      "pageVariantId",
      "smartFilterBar",
    ]);
    expect(oSVM._oPersoControl).toEqual({ id: "smartFilterBar" });
    expect(oSVM.initialised).toEqual([]);
    // the control registers a moment later (its metadata arrived) - the
    // pending wait picks that up and starts the load flow nobody else would
    registered.push("smartFilterBar");
    // Poll for the outcome instead of sleeping a fixed 250ms. The retry runs
    // on a real 100ms timer, and a fixed wait was the only wall-clock
    // dependency in this suite: with `retries: 0` and `fullyParallel: true`
    // (node/playwright-unit.config.js) a loaded runner turns a missed deadline
    // into a hard failure rather than a slow pass. This returns as soon as the
    // load flow has run, and only waits longer when the machine is busy.
    await expect.poll(() => oSVM.initialised.length, { timeout: 5000 }).toBe(1);
    expect(oSVM.initialised).toEqual([{ id: "smartFilterBar" }]);
  });

  test("leaves a perso control the runtime set itself untouched", () => {
    const { FrontendAction, controls } = load();
    const oSVM = svm(["smartFilterBar"]);
    const own = { id: "set-by-runtime" };
    oSVM._oPersoControl = own;
    controls.pageVariantId = oSVM;
    controls.smartFilterBar = { id: "smartFilterBar" };
    FrontendAction.execute(null, [
      "SMART_VARIANT_INIT",
      "pageVariantId",
      "smartFilterBar",
    ]);
    expect(oSVM._oPersoControl).toBe(own);
  });

  test("falls back to the first registered control when none is named", () => {
    const { FrontendAction, controls } = load();
    const oSVM = svm(["smartTable"]);
    controls.pageVariantId = oSVM;
    controls.smartTable = { id: "smartTable" };
    FrontendAction.execute(null, ["SMART_VARIANT_INIT", "pageVariantId"]);
    expect(oSVM._oPersoControl).toEqual({ id: "smartTable" });
  });

  test("logs an error when the id is not a SmartVariantManagement", () => {
    const { FrontendAction, controls, errors } = load();
    controls.pageVariantId = { id: "not-a-variant-control" };
    controls.smartFilterBar = { id: "smartFilterBar" };
    FrontendAction.execute(null, [
      "SMART_VARIANT_INIT",
      "pageVariantId",
      "smartFilterBar",
    ]);
    expect(errors.length).toBe(1);
    expect(errors[0]).toContain("no SmartVariantManagement");
  });

  // The once-per-key guard lives on the CONTEXT (ctx.variants.activeInits),
  // not in the module: control ids repeat across components, so a
  // module-wide set made two z2ui5.Component instances on one page share
  // one wait chain - the second component's init returned as a duplicate
  // of the first's, and its variant management stayed un-anchored for the
  // five seconds that chain polled.
  test("two components keep their own wait chains for the same ids", () => {
    const ctxA = specContext();
    const ctxB = specContext();
    const oSVM = svm(["smartFilterBar"]);
    const controlsOf = new Map([
      // A's view is still building: nothing resolves, its chain polls
      [ctxA, {}],
      [ctxB, { pageVariantId: oSVM, smartFilterBar: { id: "smartFilterBar" } }],
    ]);
    const { module: Variants } = loadModule("core/actions/Variants.js", {
      deps: {
        "z2ui5/core/Lib": {
          logError: () => {},
          isDestroyed: () => false,
          isControllerAlive: (c) => c.ctx.alive,
        },
        "z2ui5/core/ViewSlots": {
          resolveById: (ctx, id) => controlsOf.get(ctx)?.[id] || null,
        },
      },
    });
    const args = ["SMART_VARIANT_INIT", "pageVariantId", "smartFilterBar"];

    Variants.handlers.SMART_VARIANT_INIT({ ctx: ctxA }, args);
    expect(ctxA.variants.activeInits.has("pageVariantId|smartFilterBar")).toBe(
      true,
    );

    Variants.handlers.SMART_VARIANT_INIT({ ctx: ctxB }, args);
    // B's chain ran to its terminal state right away - the anchor is placed
    // and the key released - although A's chain holds the same key
    expect(oSVM._oPersoControl).toEqual({ id: "smartFilterBar" });
    expect(ctxB.variants.activeInits.size).toBe(0);
    expect(ctxA.variants.activeInits.size).toBe(1);
    // end A's poll: a dead context finishes the chain on its next tick
    ctxA.alive = false;
  });

  test("a controller without a context is logged, never registered", () => {
    const errors = [];
    const { module: Variants } = loadModule("core/actions/Variants.js", {
      deps: {
        "z2ui5/core/Lib": { logError: (m) => errors.push(m) },
        "z2ui5/core/ViewSlots": {},
      },
    });
    Variants.handlers.SMART_VARIANT_INIT(null, ["SMART_VARIANT_INIT", "v"]);
    Variants.handlers.FILTER_BAR_VARIANT_INIT(null, [
      "FILTER_BAR_VARIANT_INIT",
      "v",
      "bar",
    ]);
    expect(errors).toEqual([
      "SMART_VARIANT_INIT: no context to register in",
      "FILTER_BAR_VARIANT_INIT: no context to register in",
    ]);
  });
});

test.describe("FILTER_BAR_VARIANT_INIT (classic FilterBar + variant management)", () => {
  const MODULE = "sap/ui/comp/smartvariants/PersonalizableInfo";

  function PersonalizableInfo(settings) {
    Object.assign(this, settings);
  }

  // one filter field: the FilterGroupItem and the input it wraps
  function field(name, value) {
    let changeHandler = null;
    const control = {
      getValue: () => value,
      setValue: (v) => (value = v),
      attachChange: (fn) => (changeHandler = fn),
      fireChange: (oEvent) => changeHandler && changeHandler(oEvent),
    };
    return {
      getName: () => name,
      getGroupName: () => "group1",
      getControl: () => control,
      control,
    };
  }

  function filterBar(fields) {
    return {
      registered: {},
      fired: [],
      getAllFilterItems: () => fields,
      getFilterGroupItems: () => fields,
      determineControlByName: (fieldName) =>
        fields.find((f) => f.getName() === fieldName)?.getControl() || null,
      registerFetchData(fn) {
        this.registered.fetch = fn;
      },
      registerApplyData(fn) {
        this.registered.apply = fn;
      },
      registerGetFiltersWithValues(fn) {
        this.registered.withValues = fn;
      },
      fireFilterChange(oEvent) {
        this.fired.push(oEvent);
      },
    };
  }

  function svm() {
    return {
      _oPersoControl: null,
      added: [],
      modified: [],
      initialised: [],
      addPersonalizableControl(info) {
        this.added.push(info);
      },
      setPersControler(control) {
        this._oPersoControl = control;
      },
      currentVariantSetModified(flag) {
        this.modified.push(flag);
      },
      _getControlWrapper: () => ({ bInitialized: false }),
      initialise(fn, control) {
        this.initialised.push(control);
        fn();
      },
    };
  }

  // wires a SmartVariantManagement and a FilterBar with PersonalizableInfo
  // already loaded (the synchronous sap.ui.require path)
  function wire(fields) {
    const ctxLoad = load();
    ctxLoad.ctx.sap.ui.require = (name) =>
      name === MODULE ? PersonalizableInfo : null;
    const oSVM = svm();
    const oFilterBar = filterBar(fields);
    ctxLoad.controls.svm = oSVM;
    ctxLoad.controls.fbar = oFilterBar;
    ctxLoad.FrontendAction.execute(null, [
      "FILTER_BAR_VARIANT_INIT",
      "svm",
      "fbar",
    ]);
    return { ...ctxLoad, oSVM, oFilterBar };
  }

  test("adds the PersonalizableInfo the variant management needs", () => {
    const { oSVM, oFilterBar } = wire([field("PRODUCT", "table")]);
    expect(oSVM.added.length).toBe(1);
    expect(oSVM.added[0]).toMatchObject({
      type: "filterBar",
      keyName: "persistencyKey",
      control: oFilterBar,
    });
    // and anchors the bar, so saving a variant reaches sap.ui.fl
    expect(oSVM._oPersoControl).toBe(oFilterBar);
    expect(oSVM.initialised).toEqual([oFilterBar]);
    // the load flow's callback drops the "*" the restored values would leave
    expect(oSVM.modified).toEqual([false]);
  });

  test("fetchData collects group, field and value of every filter", () => {
    const { oFilterBar } = wire([
      field("PRODUCT", "table"),
      field("QUANTITY", ""),
    ]);
    expect(oFilterBar.registered.fetch()).toEqual([
      { groupName: "group1", fieldName: "PRODUCT", fieldData: "table" },
      { groupName: "group1", fieldName: "QUANTITY", fieldData: "" },
    ]);
  });

  test("applyData writes a stored variant back into the filter controls", () => {
    const fields = [field("PRODUCT", ""), field("QUANTITY", "")];
    const { oFilterBar } = wire(fields);
    oFilterBar.registered.apply([
      { groupName: "group1", fieldName: "PRODUCT", fieldData: "chair" },
      { groupName: "group1", fieldName: "QUANTITY", fieldData: "123" },
    ]);
    expect(fields.map((f) => f.getControl().getValue())).toEqual([
      "chair",
      "123",
    ]);
  });

  test("getFiltersWithValues reports only the filled filters", () => {
    const fields = [field("PRODUCT", "table"), field("QUANTITY", "")];
    const { oFilterBar } = wire(fields);
    expect(oFilterBar.registered.withValues()).toEqual([fields[0]]);
  });

  test("getFiltersWithValues counts a filled basic-group filterItem as well", () => {
    const groupItems = [field("PRODUCT", ""), field("QUANTITY", "")];
    const basic = field("SEARCH", "chair");
    const ctxLoad = load();
    ctxLoad.ctx.sap.ui.require = (name) =>
      name === MODULE ? PersonalizableInfo : null;
    const oFilterBar = filterBar([...groupItems, basic]);
    // getFilterGroupItems( ) does not return the `filterItems` aggregation
    oFilterBar.getFilterGroupItems = () => groupItems;
    ctxLoad.controls.svm = svm();
    ctxLoad.controls.fbar = oFilterBar;
    ctxLoad.FrontendAction.execute(null, [
      "FILTER_BAR_VARIANT_INIT",
      "svm",
      "fbar",
    ]);
    expect(oFilterBar.registered.withValues()).toEqual([basic]);
  });

  test("a filter change marks the variant modified and refreshes the bar", () => {
    const fields = [field("PRODUCT", "table")];
    const { oSVM, oFilterBar } = wire(fields);
    const oEvent = { id: "change" };
    fields[0].control.fireChange(oEvent);
    expect(oSVM.modified).toEqual([false, true]);
    expect(oFilterBar.fired).toEqual([oEvent]);
  });

  test("does not wire the same bar a second time", () => {
    const { FrontendAction, oSVM } = wire([field("PRODUCT", "table")]);
    FrontendAction.execute(null, ["FILTER_BAR_VARIANT_INIT", "svm", "fbar"]);
    expect(oSVM.added.length).toBe(1);
  });

  test("waits for sap.ui.comp when PersonalizableInfo is not loaded yet", () => {
    const { FrontendAction, controls, ctx } = load();
    let pending = null;
    ctx.sap.ui.require = (name, callback) => {
      if (Array.isArray(name)) {
        pending = callback;
        return undefined;
      }
      return null;
    };
    const oSVM = svm();
    const oFilterBar = filterBar([field("PRODUCT", "table")]);
    controls.svm = oSVM;
    controls.fbar = oFilterBar;
    FrontendAction.execute(null, ["FILTER_BAR_VARIANT_INIT", "svm", "fbar"]);
    // the callbacks are in place immediately, only the variant control waits
    expect(typeof oFilterBar.registered.fetch).toBe("function");
    expect(oSVM.added.length).toBe(0);
    pending(PersonalizableInfo);
    expect(oSVM.added.length).toBe(1);
  });

  test("a view replaced while sap.ui.comp loads is left alone", () => {
    const { FrontendAction, controls, ctx, errors } = load();
    let pending = null;
    ctx.sap.ui.require = (name, callback) => {
      if (Array.isArray(name)) {
        pending = callback;
        return undefined;
      }
      return null;
    };
    const oSVM = svm();
    const oFilterBar = filterBar([field("PRODUCT", "table")]);
    controls.svm = oSVM;
    controls.fbar = oFilterBar;
    FrontendAction.execute(null, ["FILTER_BAR_VARIANT_INIT", "svm", "fbar"]);
    // the roundtrip that replaced the view destroyed the variant management
    oSVM.addPersonalizableControl = () => {
      throw new Error("destroyed");
    };
    oSVM.isDestroyed = () => true;
    pending(PersonalizableInfo);
    expect(oSVM.added.length).toBe(0);
    expect(oSVM._oPersoControl).toBe(null);
    expect(errors).toEqual([]);
  });

  test("logs when the named control is not a FilterBar", () => {
    const { FrontendAction, controls, errors } = load();
    controls.svm = svm();
    controls.fbar = { id: "not-a-filter-bar" };
    FrontendAction.execute(null, ["FILTER_BAR_VARIANT_INIT", "svm", "fbar"]);
    expect(errors.length).toBe(1);
    expect(errors[0]).toContain("no FilterBar");
  });

  test("logs when the named id is not a SmartVariantManagement", () => {
    const { FrontendAction, controls, errors } = load();
    controls.svm = { id: "not-a-variant-control" };
    controls.fbar = filterBar([field("PRODUCT", "table")]);
    FrontendAction.execute(null, ["FILTER_BAR_VARIANT_INIT", "svm", "fbar"]);
    expect(errors.length).toBe(1);
    expect(errors[0]).toContain("no SmartVariantManagement");
  });
});

test.describe("CONTROL_BY_ID setAsyncURLHandler (MessagePopover URL policy)", () => {
  // the control takes a live callback, so the wire carries a POLICY NAME and
  // the client installs the matching built-in validator
  function popover() {
    let handler = null;
    return {
      setAsyncURLHandler: (fn) => (handler = fn),
      ask: (url) => {
        let result = null;
        handler({ url, id: "msg1", promise: { resolve: (r) => (result = r) } });
        return result;
      },
    };
  }

  test("RELATIVE_ONLY allows in-app links and blocks absolute ones", () => {
    const { FrontendAction, controls } = load();
    const oPopover = popover();
    controls.messagePopover = oPopover;
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "messagePopover",
      "",
      "setAsyncURLHandler",
      "RELATIVE_ONLY",
    ]);
    expect(oPopover.ask("#/details")).toEqual({ allowed: true, id: "msg1" });
    expect(oPopover.ask("/sap/opu/x")).toEqual({ allowed: true, id: "msg1" });
    expect(oPopover.ask("http://example.com")).toEqual({
      allowed: false,
      id: "msg1",
    });
    expect(oPopover.ask("//example.com")).toEqual({
      allowed: false,
      id: "msg1",
    });
    expect(oPopover.ask("mailto:a@b.c")).toEqual({
      allowed: false,
      id: "msg1",
    });
    // what the browser's URL parser reads as leaving, whatever the spelling:
    // a backslash is a slash to it, a leading control character and a line
    // break inside the scheme are dropped
    for (const url of [
      "/\\evil.com/x",
      "\\\\evil.com",
      "\x01https://evil.com",
      "java\nscript:alert(1)",
    ]) {
      expect(oPopover.ask(url).allowed).toBe(false);
    }
    expect(oPopover.ask("?q=1").allowed).toBe(true);
  });

  test("ALLOW_ALL and DENY_ALL are unconditional", () => {
    const { FrontendAction, controls } = load();
    const oAll = popover();
    const oNone = popover();
    controls.allPopover = oAll;
    controls.nonePopover = oNone;
    const call = (id, policy) =>
      FrontendAction.execute(null, [
        "CONTROL_BY_ID",
        id,
        "",
        "setAsyncURLHandler",
        policy,
      ]);
    call("allPopover", "ALLOW_ALL");
    call("nonePopover", "DENY_ALL");
    expect(oAll.ask("http://example.com").allowed).toBe(true);
    expect(oNone.ask("#/details").allowed).toBe(false);
  });

  test("rejects an unknown policy and leaves the control untouched", () => {
    const { FrontendAction, controls, errors } = load();
    let installed = false;
    controls.messagePopover = {
      setAsyncURLHandler: () => (installed = true),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "messagePopover",
      "",
      "setAsyncURLHandler",
      "TRUST_EVERYTHING",
    ]);
    expect(installed).toBe(false);
    expect(errors[0]).toContain("unknown URL policy");
  });

  test("logs an error when the control has no setAsyncURLHandler", () => {
    const { FrontendAction, controls, errors } = load();
    controls.notAPopover = {};
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "notAPopover",
      "",
      "setAsyncURLHandler",
      "ALLOW_ALL",
    ]);
    expect(errors[0]).toContain("not callable");
  });

  test("a method name Object.prototype carries is not callable on a control", () => {
    const { FrontendAction, errors, controls } = load();
    let constructed = 0;
    class Victim {
      constructor() {
        constructed += 1;
      }
    }
    controls.victim = new Victim();
    FrontendAction.execute(null, ["CONTROL_BY_ID", "victim", "", "constructor"]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "victim",
      "",
      "hasOwnProperty",
      "x",
    ]);
    expect(errors).toHaveLength(2);
    expect(errors[0]).toContain("'constructor' not callable");
    expect(constructed).toBe(1);
  });
});

test.describe("KEYBOARD_SHORTCUT (key combination -> backend event)", () => {
  test("a combo that spells a prototype property is refused, never written onto Object.prototype", () => {
    const { FrontendAction, errors } = load();
    FrontendAction.execute(null, ["KEYBOARD_SHORTCUT", "__proto__", "EVT", "MAIN"]);
    expect(errors[0]).toContain("is not a key combination");
    // the registration used to reach shortcuts.__proto__ = Object.prototype
    // and write the scope there - visible on every object of the page
    expect("MAIN" in {}).toBe(false);
    FrontendAction.execute(null, ["KEYBOARD_SHORTCUT", "constructor", "EVT", "MAIN"]);
    expect(errors).toHaveLength(2);
  });

  // a minimal document that records the keydown listener the action installs
  // (and lets it be taken off again - reset( ) is what does that)
  function docStub() {
    const listeners = [];
    return {
      document: {
        addEventListener: (type, fn) => {
          if (type === "keydown") listeners.push(fn);
        },
        removeEventListener: (type, fn) => {
          const i = type === "keydown" ? listeners.indexOf(fn) : -1;
          if (i >= 0) listeners.splice(i, 1);
        },
      },
      press: (key, mods = {}) => {
        let prevented = false;
        const oEvent = {
          key,
          ctrlKey: false,
          shiftKey: false,
          altKey: false,
          metaKey: false,
          ...mods,
          preventDefault: () => (prevented = true),
        };
        for (const fn of listeners) fn(oEvent);
        return prevented;
      },
      count: () => listeners.length,
    };
  }

  function loadWithDoc() {
    const doc = docStub();
    const ctx = load({ sandbox: { document: doc.document } });
    const fired = [];
    const oController = { eB: (args) => fired.push(args) };
    return { ...ctx, doc, fired, oController };
  }

  // A shortcut scoped to a view slot shadows the unscoped one while that slot
  // is OPEN - the abap2UI5 equivalent of a UI5 CommandExecution sitting in a
  // Popover's dependents, which shadows the page-level one for the same
  // command (sap.ui.core.sample.Commands). `views` is ViewSlots' open-slot
  // map: a key present there means the slot is showing.
  test.describe("scope", () => {
    test("the scoped registration wins while its slot is open", () => {
      const { FrontendAction, doc, fired, views, oController } = loadWithDoc();
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SAVE",
      ]);
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SAVE_POPOVER",
        "POPOVER",
      ]);

      // popover closed -> the page-level command
      expect(doc.press("s", { ctrlKey: true })).toBe(true);
      expect(fired).toEqual([["SAVE"]]);

      // popover open -> its own command shadows it
      views.POPOVER = {};
      expect(doc.press("s", { ctrlKey: true })).toBe(true);
      expect(fired).toEqual([["SAVE"], ["SAVE_POPOVER"]]);

      // and back again when it closes
      delete views.POPOVER;
      doc.press("s", { ctrlKey: true });
      expect(fired).toEqual([["SAVE"], ["SAVE_POPOVER"], ["SAVE"]]);
    });

    test("the innermost open slot wins", () => {
      const { FrontendAction, doc, fired, views, oController } = loadWithDoc();
      for (const [event, scope] of [
        ["SAVE", ""],
        ["SAVE_NEST", "NEST"],
        ["SAVE_POPOVER", "POPOVER"],
      ]) {
        FrontendAction.execute(
          oController,
          ["KEYBOARD_SHORTCUT", "Ctrl+S", event, scope].filter(
            (a, i) => i < 3 || a,
          ),
        );
      }
      views.NEST = {};
      views.POPOVER = {};
      doc.press("s", { ctrlKey: true });
      expect(fired).toEqual([["SAVE_POPOVER"]]);
    });

    test("a scoped registration with no open slot falls back to the unscoped one", () => {
      const { FrontendAction, doc, fired, oController } = loadWithDoc();
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SAVE",
      ]);
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SAVE_POPUP",
        "POPUP",
      ]);
      expect(doc.press("s", { ctrlKey: true })).toBe(true);
      expect(fired).toEqual([["SAVE"]]);
    });

    test("unregistering one scope leaves the other alone", () => {
      const { FrontendAction, doc, fired, views, oController } = loadWithDoc();
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SAVE",
      ]);
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SAVE_POPOVER",
        "POPOVER",
      ]);
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "",
        "POPOVER",
      ]);
      views.POPOVER = {};
      expect(doc.press("s", { ctrlKey: true })).toBe(true);
      expect(fired).toEqual([["SAVE"]]);
    });

    test("removing the last scope stops swallowing the browser default", () => {
      const { FrontendAction, doc, fired, oController } = loadWithDoc();
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SAVE",
      ]);
      FrontendAction.execute(oController, ["KEYBOARD_SHORTCUT", "Ctrl+S", ""]);
      // Ctrl+S must save the PAGE again, not silently do nothing
      expect(doc.press("s", { ctrlKey: true })).toBe(false);
      expect(fired).toEqual([]);
    });

    // The shape the demo kit's Commands sample actually uses: the Popover is a
    // CONTROL declared in the view's dependents and opened with openBy, so it
    // never enters a framework slot. A control id is therefore a scope too,
    // active while that control is open.
    test("a control-id scope wins while that control is open", () => {
      const { FrontendAction, doc, fired, controls, oController } =
        loadWithDoc();
      let open = false;
      controls.popoverCommand = { isOpen: () => open };
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SAVE",
      ]);
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "PSAVE",
        "popoverCommand",
      ]);

      doc.press("s", { ctrlKey: true }); // closed -> the page command
      open = true;
      doc.press("s", { ctrlKey: true }); // open -> the popover's own
      open = false;
      doc.press("s", { ctrlKey: true }); // closed again
      expect(fired).toEqual([["SAVE"], ["PSAVE"], ["SAVE"]]);
    });

    test("a control scope beats a slot scope - it is the more specific statement", () => {
      const { FrontendAction, doc, fired, controls, views, oController } =
        loadWithDoc();
      controls.dlg = { isOpen: () => true };
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SAVE",
      ]);
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SLOT",
        "POPOVER",
      ]);
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "CTRL",
        "dlg",
      ]);
      views.POPOVER = {};
      doc.press("s", { ctrlKey: true });
      expect(fired).toEqual([["CTRL"]]);
    });

    test("a control scope whose control is gone falls back to the unscoped one", () => {
      const { FrontendAction, doc, fired, oController } = loadWithDoc();
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "SAVE",
      ]);
      FrontendAction.execute(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        "PSAVE",
        "nosuchcontrol",
      ]);
      expect(doc.press("s", { ctrlKey: true })).toBe(true);
      expect(fired).toEqual([["SAVE"]]);
    });
  });

  test("fires the registered event and swallows the browser default", () => {
    const { FrontendAction, doc, fired, oController } = loadWithDoc();
    FrontendAction.execute(oController, [
      "KEYBOARD_SHORTCUT",
      "Ctrl+S",
      "SAVE",
    ]);
    expect(doc.press("s", { ctrlKey: true })).toBe(true);
    expect(fired).toEqual([["SAVE"]]);
  });

  test("ignores a combination that was not registered", () => {
    const { FrontendAction, doc, fired, oController } = loadWithDoc();
    FrontendAction.execute(oController, [
      "KEYBOARD_SHORTCUT",
      "Ctrl+S",
      "SAVE",
    ]);
    expect(doc.press("s")).toBe(false);
    expect(doc.press("d", { ctrlKey: true })).toBe(false);
    expect(doc.press("s", { ctrlKey: true, shiftKey: true })).toBe(false);
    expect(fired).toEqual([]);
  });

  test("normalizes modifier order, case and aliases", () => {
    const { FrontendAction, doc, fired, oController } = loadWithDoc();
    FrontendAction.execute(oController, [
      "KEYBOARD_SHORTCUT",
      "shift + CONTROL + D",
      "DELETE",
    ]);
    expect(doc.press("d", { ctrlKey: true, shiftKey: true })).toBe(true);
    expect(fired).toEqual([["DELETE"]]);
  });

  test("binds a function key without modifiers", () => {
    const { FrontendAction, doc, fired, oController } = loadWithDoc();
    FrontendAction.execute(oController, ["KEYBOARD_SHORTCUT", "F2", "EDIT"]);
    expect(doc.press("F2")).toBe(true);
    expect(fired).toEqual([["EDIT"]]);
  });

  test("re-registering rebinds, an empty event name removes", () => {
    const { FrontendAction, doc, fired, oController } = loadWithDoc();
    FrontendAction.execute(oController, [
      "KEYBOARD_SHORTCUT",
      "Ctrl+S",
      "SAVE",
    ]);
    FrontendAction.execute(oController, [
      "KEYBOARD_SHORTCUT",
      "Ctrl+S",
      "SAVE_AS",
    ]);
    expect(doc.press("s", { ctrlKey: true })).toBe(true);
    expect(fired).toEqual([["SAVE_AS"]]);
    FrontendAction.execute(oController, ["KEYBOARD_SHORTCUT", "Ctrl+S", ""]);
    expect(doc.press("s", { ctrlKey: true })).toBe(false);
    expect(fired).toEqual([["SAVE_AS"]]);
    // one listener for any number of registrations
    expect(doc.count()).toBe(1);
  });

  // The listener used to be MODULE state and outlived the component that
  // installed it: on an FLP re-launch the page stays alive, and the dead
  // listener kept running a registry lookup per keystroke of whatever came
  // next for the rest of the session. It lives on the context now
  // (ctx.shortcuts.listener), and Component.exit( ) calls reset(ctx) - see
  // componentUnload.spec.js for that half.
  test("reset() takes the listener off document, and a later registration installs a fresh one", () => {
    const doc = docStub();
    const fired = [];
    const shortcutCtx = specContext({ shortcuts: {} });
    const oController = { eB: (args) => fired.push(args), ctx: shortcutCtx };
    const { module: Shortcuts } = loadModule("core/actions/Shortcuts.js", {
      sandbox: { document: doc.document },
      deps: {
        "z2ui5/core/Lib": {
          logError: () => {},
          isControllerAlive: () => true,
        },
        "z2ui5/core/ViewSlots": { getView: () => null, resolveById: () => null },
      },
    });
    const register = (event) =>
      Shortcuts.handlers.KEYBOARD_SHORTCUT(oController, [
        "KEYBOARD_SHORTCUT",
        "Ctrl+S",
        event,
      ]);

    register("SAVE");
    expect(doc.count()).toBe(1);
    expect(doc.press("s", { ctrlKey: true })).toBe(true);

    // the component is torn down
    Shortcuts.reset(shortcutCtx);
    expect(doc.count()).toBe(0);
    expect(doc.press("s", { ctrlKey: true })).toBe(false);
    expect(fired).toEqual([["SAVE"]]);

    // ...and the next app registering a shortcut gets a listener of its own,
    // which the `if (ctx.shortcuts.listener) return` guard only allows
    // because reset( ) put the field back
    register("SAVE");
    expect(doc.count()).toBe(1);
    expect(doc.press("s", { ctrlKey: true })).toBe(true);
    expect(fired).toEqual([["SAVE"], ["SAVE"]]);

    // idempotent - a second teardown has nothing left to take off
    Shortcuts.reset(shortcutCtx);
    Shortcuts.reset(shortcutCtx);
    expect(doc.count()).toBe(0);
  });

  test("a bare modifier press is no shortcut", () => {
    const { FrontendAction, doc, fired, oController } = loadWithDoc();
    FrontendAction.execute(oController, [
      "KEYBOARD_SHORTCUT",
      "Ctrl+S",
      "SAVE",
    ]);
    expect(doc.press("Control", { ctrlKey: true })).toBe(false);
    expect(fired).toEqual([]);
  });

  test("rejects a combination that names no key", () => {
    const { FrontendAction, errors, oController } = loadWithDoc();
    FrontendAction.execute(oController, ["KEYBOARD_SHORTCUT", "Ctrl+", "SAVE"]);
    expect(errors[0]).toContain("names no key");
  });
});

test.describe("START_TIMER (backend timer liveness)", () => {
  test("the fired timer dispatches only while the app is alive", () => {
    // deterministic timers: capture the callback instead of waiting it out
    const timers = [];
    const { FrontendAction, AppState } = load({
      sandbox: {
        setTimeout: (fn, ms) => {
          timers.push({ fn, ms });
          return timers.length;
        },
        clearTimeout: () => {},
      },
    });
    AppState.state.timers = {};
    const ebCalls = [];
    let destroyed = false;
    const oController = {
      isDestroyed: () => destroyed,
      eB: (a) => ebCalls.push(a),
    };

    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000"]);
    expect(timers[0].ms).toBe(1000);
    timers[0].fn();
    // alive: fired as a background event (ignore-busy flag set), slot freed
    expect(ebCalls).toEqual([["POLL", { noBusy: false, timer: true }]]);
    expect(AppState.state.timers).toEqual({});

    // re-armed, then the app is torn down (FLP close / re-launch): the
    // pending timer must not fire the old app's event into the new session
    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000"]);
    destroyed = true;
    timers[1].fn();
    expect(ebCalls).toHaveLength(1);
    expect(AppState.state.timers).toEqual({});
  });

  // the tick runs on the MAIN controller, which is the caller's while a
  // popup app answers - it names the app that armed it (View1.eB,
  // ViewSlots.foreignApp), or the popup app's poll would not be sent
  test("a tick names the app that armed it", () => {
    const timers = [];
    const { FrontendAction, AppState } = load({
      sandbox: {
        setTimeout: (fn, ms) => {
          timers.push({ fn, ms });
          return timers.length;
        },
        clearTimeout: () => {},
      },
    });
    AppState.state.timers = {};
    AppState.state.oResponse = { APP: "ZCL_POP" };
    const ebCalls = [];
    const oController = { eB: (a) => ebCalls.push(a) };

    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000"]);
    AppState.state.oResponse = { APP: "ZCL_CALLER" };
    timers[0].fn();
    expect(ebCalls).toEqual([
      ["POLL", { noBusy: false, timer: true, app: "ZCL_POP" }],
    ]);
  });

  test("a tick during a roundtrip waits for it instead of superseding it", () => {
    // a background eB while a request is in flight makes Server.readHttp
    // abort that request (newest wins) - the user's action was lost without
    // feedback. The tick waits in the same slot until the roundtrip has
    // landed, so the poll chain survives AND the request does. Event-driven:
    // the slot holds the cancel of an afterRoundtrip wait, not a retry timer
    // (a 50 ms poll used to wake the main thread twenty times a second)
    const timers = [];
    const { FrontendAction, AppState } = load({
      sandbox: {
        setTimeout: (fn, ms) => {
          timers.push({ fn, ms });
          return timers.length;
        },
        clearTimeout: () => {},
      },
    });
    AppState.state.timers = {};
    AppState.state.onRoundtripEnd = [];
    const ebCalls = [];
    const oController = { eB: (a) => ebCalls.push(a) };

    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000"]);
    AppState.state.isBusy = true;
    timers[0].fn();
    // not dispatched, no retry timer armed, the slot holds the wait
    expect(ebCalls).toEqual([]);
    expect(timers).toHaveLength(1);
    expect(typeof AppState.state.timers.START_TIMER).toBe("function");
    expect(AppState.state.onRoundtripEnd).toHaveLength(1);

    // the roundtrip landed: the tick fires on the next macrotask, as a
    // background event
    AppState.state.isBusy = false;
    for (const fn of [...AppState.state.onRoundtripEnd]) fn();
    expect(AppState.state.onRoundtripEnd).toEqual([]);
    expect(timers).toHaveLength(2);
    expect(timers[1].ms).toBe(0);
    expect(AppState.state.timers).toEqual({ START_TIMER: 2 });
    timers[1].fn();
    expect(ebCalls).toEqual([["POLL", { noBusy: false, timer: true }]]);
    expect(AppState.state.timers).toEqual({});
  });

  test("a new START_TIMER cancels a tick that is waiting for the roundtrip", () => {
    const timers = [];
    const { FrontendAction, AppState } = load({
      sandbox: {
        setTimeout: (fn, ms) => {
          timers.push({ fn, ms });
          return timers.length;
        },
        clearTimeout: () => {},
      },
    });
    AppState.state.timers = {};
    AppState.state.onRoundtripEnd = [];
    const oController = { eB: () => {} };

    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000"]);
    AppState.state.isBusy = true;
    timers[0].fn();
    expect(AppState.state.onRoundtripEnd).toHaveLength(1);

    // the slot holds a cancel function, and a replacing START_TIMER runs it:
    // the old wait must not fire the old tick on top of the new timer
    FrontendAction.execute(oController, ["START_TIMER", "POLL", "500"]);
    expect(AppState.state.onRoundtripEnd).toEqual([]);
    expect(timers).toHaveLength(2);
    expect(timers[1].ms).toBe(500);
  });

  // The optional third argument is the tick's check_no_busy: without it a
  // tick raised the global busy indicator like any roundtrip, after UI5's
  // 1 s default delay, and a poll whose backend call took longer flashed the
  // full-screen overlay (samples-controls demo_004's carousel, ticks of
  // 1.1-1.4 s against the transpiled backend). The flag travels where
  // View1.eB reads a check_no_busy wire's - the options object - and eB's side of
  // it is pinned in view1Events.spec.js.
  function loadTimer() {
    const timers = [];
    const loaded = load({
      sandbox: {
        setTimeout: (fn, ms) => {
          timers.push({ fn, ms });
          return timers.length;
        },
        clearTimeout: () => {},
      },
    });
    loaded.AppState.state.timers = {};
    loaded.AppState.state.onRoundtripEnd = [];
    const ebCalls = [];
    const oController = { eB: (a) => ebCalls.push(a) };
    return { ...loaded, timers, ebCalls, oController };
  }

  test("an ABAP-true third argument dispatches the tick with the no-busy flag", () => {
    const { FrontendAction, AppState, timers, ebCalls, oController } =
      loadTimer();

    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000", "X"]);
    expect(timers[0].ms).toBe(1000);
    timers[0].fn();

    // the flag in the options object, next to the tick's own mark
    expect(ebCalls).toEqual([["POLL", { noBusy: true, timer: true }]]);
    expect(AppState.state.timers).toEqual({});
  });

  test("the flag is read like every ABAP boolean of the call surface", () => {
    // ControlCall's own `bool` cast, borrowed: `X` (abap_true) and the
    // spellings a hand-written wire uses switch it on ...
    for (const on of ["X", "true", true]) {
      const { FrontendAction, timers, ebCalls, oController } = loadTimer();
      FrontendAction.execute(oController, ["START_TIMER", "POLL", "10", on]);
      timers[0].fn();
      expect(ebCalls).toEqual([["POLL", { noBusy: true, timer: true }]]);
    }
    // ... and everything else - abap_false, which never reaches the wire as
    // a trailing empty, among them - dispatches a tick without it
    for (const off of [[], [""], [" "], ["false"], ["-"]]) {
      const { FrontendAction, timers, ebCalls, oController } = loadTimer();
      FrontendAction.execute(oController, [
        "START_TIMER",
        "POLL",
        "10",
        ...off,
      ]);
      timers[0].fn();
      expect(ebCalls).toEqual([["POLL", { noBusy: false, timer: true }]]);
    }
  });

  test("a no-busy tick that waited for a roundtrip in flight keeps its flag", () => {
    const { FrontendAction, AppState, timers, ebCalls, oController } =
      loadTimer();

    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000", "X"]);
    AppState.state.isBusy = true;
    timers[0].fn();
    expect(ebCalls).toEqual([]);

    // the roundtrip landed: the waited tick goes out silent, not plain
    AppState.state.isBusy = false;
    for (const fn of [...AppState.state.onRoundtripEnd]) fn();
    timers[1].fn();
    expect(ebCalls).toEqual([["POLL", { noBusy: true, timer: true }]]);
  });

  test("a replacing START_TIMER decides the flag afresh", () => {
    // one slot: the armed timer is the LAST one issued, flag included - a
    // no-busy tick re-armed without the argument is a plain tick again
    const { FrontendAction, timers, ebCalls, oController } = loadTimer();

    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000", "X"]);
    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000"]);
    timers[1].fn();
    expect(ebCalls).toEqual([["POLL", { noBusy: false, timer: true }]]);
  });
  test("a tick waits while a click the previous tick held back goes out", () => {
    // View1.eB kept a click that met the last tick (oTickQueuedEvent); the
    // tick's own follow-up actions armed the timer again before the click
    // is dispatched. The tick must not go first - it waits, briefly, and
    // then finds the click's roundtrip in flight and waits for that
    const { FrontendAction, AppState, timers, ebCalls, oController } =
      loadTimer();

    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000"]);
    AppState.state.oTickQueuedEvent = { controller: oController, args: [] };
    timers[0].fn();
    expect(ebCalls).toEqual([]);
    expect(timers).toHaveLength(2);
    expect(timers[1].ms).toBe(50);
    expect(AppState.state.timers).toEqual({ START_TIMER: 2 });

    // the click went out: the tick waits for its roundtrip like for any
    AppState.state.oTickQueuedEvent = null;
    AppState.state.isBusy = true;
    timers[1].fn();
    expect(ebCalls).toEqual([]);
    expect(AppState.state.onRoundtripEnd).toHaveLength(1);

    AppState.state.isBusy = false;
    for (const fn of [...AppState.state.onRoundtripEnd]) fn();
    timers[2].fn();
    expect(ebCalls).toEqual([["POLL", { noBusy: false, timer: true }]]);
  });
});

// START_TIMER's optional FIFTH argument repeats the timer: it is armed
// again with the same event, delay and no-busy flag after every applied
// response (ViewOps.resumeRepeatTimer, which View1._processAfterRendering
// calls last - its side is pinned in view1Events.spec.js), so neither the
// app nor a user event in between has to re-arm it. STOP_TIMER ends it.
test.describe("START_TIMER repeat and STOP_TIMER", () => {
  function loadRepeat(deps) {
    const timers = [];
    const loaded = load({
      sandbox: {
        setTimeout: (fn, ms) => {
          timers.push({ fn, ms });
          return timers.length;
        },
        clearTimeout: () => {},
      },
      deps,
    });
    const state = loaded.AppState.state;
    state.timers = {};
    state.onRoundtripEnd = [];
    state.timerRepeat = null;
    const ebCalls = [];
    let destroyed = false;
    const oController = loaded.carrying({
      isDestroyed: () => destroyed,
      eB: (a) => ebCalls.push(a),
    });
    const resume = () =>
      loaded.FrontendAction.resumeRepeatTimer(oController.ctx);
    return {
      ...loaded,
      state,
      timers,
      ebCalls,
      oController,
      resume,
      destroy: () => (destroyed = true),
    };
  }

  test("a repeating timer is armed again after each applied response", () => {
    const { FrontendAction, state, timers, ebCalls, oController, resume } =
      loadRepeat();

    FrontendAction.execute(oController, [
      "START_TIMER",
      "POLL",
      "2000",
      "X",
      "X",
    ]);
    expect(state.timerRepeat).toMatchObject({
      event: "POLL",
      delay: 2000,
      noBusy: true,
      timerKey: "START_TIMER",
    });
    timers[0].fn();
    expect(ebCalls).toEqual([["POLL", { noBusy: true, timer: true }]]);
    expect(state.timers).toEqual({});

    // the tick's response is applied: the same tick is armed again
    resume();
    expect(timers).toHaveLength(2);
    expect(timers[1].ms).toBe(2000);
    timers[1].fn();
    expect(ebCalls).toHaveLength(2);
    expect(ebCalls[1]).toEqual(["POLL", { noBusy: true, timer: true }]);

    // ... as often as responses come
    resume();
    expect(timers).toHaveLength(3);
  });

  test("the repeat flag is the fifth argument - a middle empty no-busy flag stays plain", () => {
    const { FrontendAction, state, timers, ebCalls, oController } =
      loadRepeat();
    FrontendAction.execute(oController, ["START_TIMER", "POLL", "10", "", "X"]);
    expect(state.timerRepeat).toMatchObject({ noBusy: false });
    timers[0].fn();
    expect(ebCalls).toEqual([["POLL", { noBusy: false, timer: true }]]);
  });

  test("without the flag nothing is armed again (the one-shot timer as before)", () => {
    const { FrontendAction, state, timers, oController, resume } = loadRepeat();
    FrontendAction.execute(oController, ["START_TIMER", "POLL", "1000", "X"]);
    expect(state.timerRepeat).toBe(null);
    timers[0].fn();
    resume();
    expect(timers).toHaveLength(1);
  });

  test("a START_TIMER without the flag replaces a repeating one", () => {
    const { FrontendAction, state, timers, oController, resume } = loadRepeat();
    FrontendAction.execute(oController, ["START_TIMER", "A", "10", "", "X"]);
    FrontendAction.execute(oController, ["START_TIMER", "B", "20"]);
    expect(state.timerRepeat).toBe(null);
    timers[1].fn();
    resume();
    expect(timers).toHaveLength(2);
  });

  test("nothing is armed while a roundtrip is in flight, or when the slot holds a tick", () => {
    const { FrontendAction, state, timers, oController, resume } = loadRepeat();
    FrontendAction.execute(oController, ["START_TIMER", "POLL", "10", "", "X"]);
    timers[0].fn();

    // a user event (or the click the tick held back) went out right after
    // the response: its own response arms the timer
    state.isBusy = true;
    resume();
    expect(timers).toHaveLength(1);
    state.isBusy = false;

    // the response armed a tick itself (a START_TIMER among its actions)
    state.timers.START_TIMER = 99;
    resume();
    expect(timers).toHaveLength(1);
    delete state.timers.START_TIMER;

    resume();
    expect(timers).toHaveLength(2);
    expect(timers[1].ms).toBe(10);
  });

  test("STOP_TIMER cancels the pending tick and ends the repeat", () => {
    const { FrontendAction, state, timers, oController, resume } = loadRepeat();
    FrontendAction.execute(oController, ["START_TIMER", "POLL", "10", "", "X"]);
    expect(state.timers).toEqual({ START_TIMER: 1 });

    FrontendAction.execute(oController, ["STOP_TIMER"]);
    expect(state.timers).toEqual({});
    expect(state.timerRepeat).toBe(null);
    resume();
    expect(timers).toHaveLength(1);

    // nothing to stop is no error
    FrontendAction.execute(oController, ["STOP_TIMER"]);
    expect(state.timers).toEqual({});
  });

  test("STOP_TIMER also cancels a one-shot timer, and a tick waiting for a roundtrip", () => {
    const { FrontendAction, state, timers, ebCalls, oController } =
      loadRepeat();
    FrontendAction.execute(oController, ["START_TIMER", "POLL", "10"]);
    state.isBusy = true;
    timers[0].fn();
    expect(state.onRoundtripEnd).toHaveLength(1);
    FrontendAction.execute(oController, ["STOP_TIMER"]);
    expect(state.onRoundtripEnd).toEqual([]);
    expect(state.timers).toEqual({});
    expect(ebCalls).toEqual([]);
  });

  test("a gone controller hands the tick to the MAIN view's, and none ends it", () => {
    const mainCalls = [];
    let mainAlive = true;
    const main = {
      isDestroyed: () => !mainAlive,
      eB: (a) => mainCalls.push(a),
    };
    const {
      FrontendAction,
      state,
      timers,
      oController,
      resume,
      destroy,
      carrying,
    } = loadRepeat({
      "z2ui5/core/ViewSlots": {
        getController: (_ctx, key) => (key === "MAIN" ? main : undefined),
      },
    });
    carrying(main);
    FrontendAction.execute(oController, ["START_TIMER", "POLL", "10", "", "X"]);
    timers[0].fn();

    // the popup that armed it closed: the MAIN controller ticks on
    destroy();
    resume();
    timers[1].fn();
    expect(mainCalls).toEqual([["POLL", { noBusy: false, timer: true }]]);
    expect(state.timerRepeat.controller).toBe(main);

    // no live controller at all: the timer ends
    mainAlive = false;
    resume();
    expect(timers).toHaveLength(2);
    expect(state.timerRepeat).toBe(null);
  });
});

test.describe("SET_FOCUS (focus + caret via follow-up action)", () => {
  // Minimal focus fixture: a control whose DOM accepts focus only while
  // `focusable` is true - the disabled-input case of a view_model_update that
  // re-enables a field in the same roundtrip (the control reports the new
  // state, the DOM still carries the old disabled rendering).
  function focusFixture({ focusable }) {
    const body = {};
    const doc = { body, activeElement: body };
    const inner = {};
    const applied = [];
    const delegates = [];
    let isFocusable = focusable;
    const control = {
      getDomRef: () => ({ contains: (el) => el === inner }),
      getFocusInfo: () => ({}),
      applyFocusInfo: (info) => {
        applied.push(info);
        if (isFocusable) doc.activeElement = inner;
      },
      addEventDelegate: (d) => delegates.push(d),
      removeEventDelegate: (d) => {
        const i = delegates.indexOf(d);
        if (i >= 0) delegates.splice(i, 1);
      },
    };
    return {
      doc,
      control,
      applied,
      delegates,
      inner,
      enable: () => {
        isFocusable = true;
      },
    };
  }

  function loadWithFocus(fixture) {
    const loaded = load({ sandbox: { document: fixture.doc } });
    loaded.controls.inp = fixture.control;
    return loaded;
  }

  test("applies focus + selection immediately when the DOM accepts it", () => {
    const fx = focusFixture({ focusable: true });
    const { FrontendAction } = loadWithFocus(fx);
    FrontendAction.execute(null, ["SET_FOCUS", "inp", "0", "4"]);
    expect(fx.applied).toEqual([{ selectionStart: 0, selectionEnd: 4 }]);
    expect(fx.doc.activeElement).toBe(fx.inner);
    // the focus stuck, so no retry delegate may linger on the control
    expect(fx.delegates).toEqual([]);
  });

  // a selection argument that is no number became NaN in the focus info
  test("a selection that names no position leaves the control's own", () => {
    const fx = focusFixture({ focusable: true });
    const { FrontendAction } = loadWithFocus(fx);
    FrontendAction.execute(null, ["SET_FOCUS", "inp", "abc", "3"]);
    FrontendAction.execute(null, ["SET_FOCUS", "inp", "-2", "x"]);
    expect(fx.applied).toEqual([{ selectionEnd: 3 }, { selectionStart: 0 }]);
  });

  // sap.m.SearchField is no InputBase: its applyFocusInfo restores its own
  // `cursorPos` and ignores selectionStart/-End - the caret of a search
  // field the view rebuilt sat at 0 after every search
  function searchFieldFixture(caret) {
    const fx = focusFixture({ focusable: true });
    const ranges = [];
    const field = {
      tagName: "INPUT",
      selectionStart: caret,
      selectionEnd: caret,
      setSelectionRange: (from, to) => ranges.push([from, to]),
    };
    fx.control.getDomRef = () => ({ contains: (el) => el === field });
    fx.control.getFocusDomRef = () => field;
    fx.control.applyFocusInfo = () => {
      fx.doc.activeElement = field;
    };
    return { fx, ranges };
  }

  test("places the caret itself on a text field that ignores the focus info", () => {
    const { fx, ranges } = searchFieldFixture(0);
    const { FrontendAction } = loadWithFocus(fx);
    FrontendAction.execute(null, ["SET_FOCUS", "inp", "4", "4"]);
    expect(ranges).toEqual([[4, 4]]);
  });

  test("leaves a caret alone that is where the app asked for, or not asked for", () => {
    const { fx, ranges } = searchFieldFixture(4);
    const { FrontendAction } = loadWithFocus(fx);
    FrontendAction.execute(null, ["SET_FOCUS", "inp", "4", "4"]);
    FrontendAction.execute(null, ["SET_FOCUS", "inp"]);
    expect(ranges).toEqual([]);
  });

  const tick = () => new Promise((resolve) => setTimeout(resolve, 0));

  test("re-applies after the pending re-render when the DOM refused the focus", async () => {
    const fx = focusFixture({ focusable: false });
    const { FrontendAction } = loadWithFocus(fx);
    FrontendAction.execute(null, ["SET_FOCUS", "inp", "0", "4"]);
    // first attempt hit the still-disabled DOM: focus did not move, so a
    // one-shot retry waits for the control's re-render
    expect(fx.applied).toHaveLength(1);
    expect(fx.doc.activeElement).toBe(fx.doc.body);
    expect(fx.delegates).toHaveLength(1);
    // UI5 re-renders the control with the new enabled state
    fx.enable();
    fx.delegates[0].onAfterRendering();
    // the delegate is one-shot and the retry waits out the rendering task
    expect(fx.delegates).toEqual([]);
    expect(fx.applied).toHaveLength(1);
    await tick();
    expect(fx.applied).toHaveLength(2);
    expect(fx.applied[1]).toEqual({ selectionStart: 0, selectionEnd: 4 });
    expect(fx.doc.activeElement).toBe(fx.inner);
  });

  test("wins over UI5's own focus restore of a re-rendered trigger button", async () => {
    // The press that triggered the roundtrip left the focus on the button;
    // the re-render also rebuilt the button, so AFTER the retry delegate ran
    // UI5's FocusHandler put the focus back on the button's NEW DOM node.
    const fx = focusFixture({ focusable: false });
    const { FrontendAction } = loadWithFocus(fx);
    fx.doc.activeElement = { id: "btnUnlock" };
    FrontendAction.execute(null, ["SET_FOCUS", "inp", "0", "4"]);
    expect(fx.delegates).toHaveLength(1);
    fx.enable();
    fx.delegates[0].onAfterRendering();
    // UI5 focus restore, after all onAfterRendering delegates: same control,
    // new DOM node
    fx.doc.activeElement = { id: "btnUnlock" };
    await tick();
    // the deferred retry still moves the focus into the input
    expect(fx.applied).toHaveLength(2);
    expect(fx.doc.activeElement).toBe(fx.inner);
  });

  test("does not steal a focus the user moved elsewhere in between", async () => {
    const fx = focusFixture({ focusable: false });
    const { FrontendAction } = loadWithFocus(fx);
    FrontendAction.execute(null, ["SET_FOCUS", "inp", "0", "4"]);
    expect(fx.delegates).toHaveLength(1);
    // the user focused another field before the re-render fired
    const otherField = { id: "otherField" };
    fx.doc.activeElement = otherField;
    fx.enable();
    fx.delegates[0].onAfterRendering();
    await tick();
    expect(fx.applied).toHaveLength(1);
    expect(fx.doc.activeElement).toBe(otherField);
    expect(fx.delegates).toEqual([]);
  });

  // Lib.whenRendered's own owner guard is isDestroyed( ), which cannot
  // answer for a CONTROLLER (Lib.isControllerAlive is the test, see there):
  // a focus deferred to the control's next rendering has to ask it in the
  // callback itself - the retry below it and ControlCall's anchor wait
  // did, the first apply did not, so an app torn down while its target was
  // still unrendered moved the focus once it rendered under the next app.
  test("a focus deferred to a rendering is dropped once its app is gone", () => {
    const pending = [];
    const fx = focusFixture({ focusable: true });
    const oController = { ctx: specContext(), alive: true };
    const { module: ViewOps } = loadModule("core/actions/ViewOps.js", {
      sandbox: { document: fx.doc },
      deps: {
        "z2ui5/core/Lib": {
          logError: () => {},
          isControllerAlive: (c) => c.alive,
          // the control has no DOM yet: the real helper defers to its
          // next rendering
          whenRendered: (_control, _owner, fn) => pending.push(fn),
          onNextRendering: () => {},
          toCaretIndex: loadLib().Lib.toCaretIndex,
        },
        "z2ui5/core/ViewSlots": { resolveById: () => fx.control },
        "z2ui5/core/ScrollFocus": { mayMoveFocus: () => true },
      },
    });

    ViewOps.handlers.SET_FOCUS(oController, ["SET_FOCUS", "inp", "0", "4"]);
    expect(pending).toHaveLength(1);
    expect(fx.applied).toEqual([]);

    // the app is torn down before the control renders
    oController.alive = false;
    pending[0]();
    expect(fx.applied).toEqual([]);

    // the same deferral with the app alive applies
    oController.alive = true;
    ViewOps.handlers.SET_FOCUS(oController, ["SET_FOCUS", "inp", "0", "4"]);
    pending[1]();
    expect(fx.applied).toEqual([{ selectionStart: 0, selectionEnd: 4 }]);
  });
});

// An EMBEDDED app moves the focus only while the user works in it: the page
// and its focus are the host's (core/ScrollFocus.js mayMoveFocus, whose
// decision focusGuard.spec.js pins). The two focus actions ask the guard
// right before the focus would move - SET_FOCUS when its control has
// rendered, not when the action arrived - and a refused move is no error.
test.describe("the focus actions ask the embedded focus guard", () => {
  function guard(answer) {
    const asked = [];
    return {
      asked,
      ScrollFocus: {
        mayMoveFocus: (ctx) => {
          asked.push(ctx);
          return answer();
        },
      },
    };
  }

  test("SET_FOCUS moves nothing while the guard refuses", () => {
    const body = {};
    const doc = { body, activeElement: body };
    const applied = [];
    const delegates = [];
    const control = {
      getDomRef: () => ({ contains: () => false }),
      getFocusInfo: () => ({}),
      applyFocusInfo: (info) => applied.push(info),
      addEventDelegate: (d) => delegates.push(d),
      removeEventDelegate: () => {},
    };
    let allow = false;
    const { asked, ScrollFocus } = guard(() => allow);
    const { FrontendAction, controls, errors, specCtx } = load({
      sandbox: { document: doc },
      deps: { "z2ui5/core/ScrollFocus": ScrollFocus },
    });
    controls.inp = control;
    FrontendAction.execute(null, ["SET_FOCUS", "inp", "0", "4"]);
    expect(applied).toEqual([]);
    // no retry waits for a re-render either - there is nothing to retry
    expect(delegates).toEqual([]);
    expect(errors).toEqual([]);
    expect(asked).toEqual([specCtx]);

    // the same action once the user works in the app
    allow = true;
    FrontendAction.execute(null, ["SET_FOCUS", "inp", "0", "4"]);
    expect(applied).toEqual([{ selectionStart: 0, selectionEnd: 4 }]);
  });

  test("the retry after a re-render asks the guard again", async () => {
    const body = {};
    const doc = { body, activeElement: body };
    const applied = [];
    const delegates = [];
    const control = {
      getDomRef: () => ({ contains: () => false }),
      getFocusInfo: () => ({}),
      applyFocusInfo: (info) => applied.push(info),
      addEventDelegate: (d) => delegates.push(d),
      removeEventDelegate: (d) => delegates.splice(delegates.indexOf(d), 1),
    };
    let allow = true;
    const { ScrollFocus } = guard(() => allow);
    const { FrontendAction, controls } = load({
      sandbox: { document: doc },
      deps: { "z2ui5/core/ScrollFocus": ScrollFocus },
    });
    controls.inp = control;
    FrontendAction.execute(null, ["SET_FOCUS", "inp"]);
    // the DOM refused the first attempt: a retry waits for the re-render
    expect(applied).toHaveLength(1);
    expect(delegates).toHaveLength(1);
    // ... by which time the user is in the host's page
    allow = false;
    delegates[0].onAfterRendering();
    await new Promise((resolve) => setTimeout(resolve, 0));
    expect(applied).toHaveLength(1);
  });

  test("CONTROL_BY_ID focus( ) is refused like SET_FOCUS", () => {
    let allow = false;
    const { asked, ScrollFocus } = guard(() => allow);
    const { FrontendAction, calls, controls, errors, specCtx } = load({
      deps: { "z2ui5/core/ScrollFocus": ScrollFocus },
    });
    controls.inp = { focus: () => calls.push(["focus"]) };
    FrontendAction.execute(null, ["CONTROL_BY_ID", "inp", "", "focus"]);
    expect(calls).toEqual([]);
    expect(errors).toEqual([]);
    expect(asked).toEqual([specCtx]);
    allow = true;
    FrontendAction.execute(null, ["CONTROL_BY_ID", "inp", "", "focus"]);
    expect(calls).toEqual([["focus"]]);
  });

  test("any other CONTROL_BY_ID method does not ask it", () => {
    const { asked, ScrollFocus } = guard(() => false);
    const { FrontendAction, calls, controls } = load({
      deps: { "z2ui5/core/ScrollFocus": ScrollFocus },
    });
    controls.dlg = { close: () => calls.push(["close"]) };
    FrontendAction.execute(null, ["CONTROL_BY_ID", "dlg", "", "close"]);
    expect(calls).toEqual([["close"]]);
    expect(asked).toEqual([]);
  });
});

// SET_FOCUS, SCROLL_TO and SCROLL_INTO_VIEW used to return silently when the
// id resolved to nothing, while every sibling handler of core/actions/ViewOps
// reports its own miss. Silence is the one failure an app cannot see from the
// outside: a focus that does not move and a view that does not scroll look
// exactly like a control that ignored the call.
test.describe("an unknown control id is reported, not swallowed", () => {
  for (const [action, args] of [
    ["SET_FOCUS", ["SET_FOCUS", "ghost", "0", "4"]],
    ["SCROLL_TO", ["SCROLL_TO", "ghost", "100"]],
    ["SCROLL_INTO_VIEW", ["SCROLL_INTO_VIEW", "ghost"]],
  ]) {
    test(`${action} names the action and the id`, () => {
      const { FrontendAction, errors } = load();
      FrontendAction.execute(null, args);
      expect(errors).toEqual([`${action}: no control 'ghost'`]);
    });
  }

  test("a control that DOES resolve is not reported", () => {
    const { FrontendAction, errors, controls } = load();
    controls.known = {
      getDomRef: () => null,
      getFocusInfo: () => ({}),
      applyFocusInfo: () => {},
      addEventDelegate: () => {},
      removeEventDelegate: () => {},
    };
    FrontendAction.execute(null, ["SCROLL_INTO_VIEW", "known"]);
    expect(errors).toEqual([]);
  });
});

// A response that makes a control visible through its model and scrolls to
// it meets no DOM yet: the scroll waits for the rendering, as SET_FOCUS does
test.describe("a scroll to a control not rendered yet", () => {
  for (const args of [
    ["SCROLL_INTO_VIEW", "late", "instant"],
    ["SCROLL_TO", "late", "300"],
  ]) {
    const setup = () => {
      const renderLater = [];
      const env = load({ renderLater });
      const state = { oResponse: {} };
      const scrolled = [];
      env.controls.late = {
        getDomRef: () => ({ scrollIntoView: (o) => scrolled.push(o) }),
        getScrollDelegate: () => ({ scrollTo: (...a) => scrolled.push(a) }),
      };
      env.FrontendAction.execute({ ctx: { alive: true, state } }, args);
      return { renderLater, state, scrolled };
    };

    test(`${args[0]} runs once it rendered`, () => {
      const { renderLater, scrolled } = setup();
      expect(scrolled).toEqual([]);
      renderLater.forEach((fn) => fn());
      expect(scrolled).toHaveLength(1);
    });

    test(`${args[0]} is dropped when a newer response came first`, () => {
      const { renderLater, state, scrolled } = setup();
      state.oResponse = {};
      renderLater.forEach((fn) => fn());
      expect(scrolled).toEqual([]);
    });
  }
});

test.describe("SET_FAVICON (browser tab icon)", () => {
  // Minimal <head> stub: enough to see whether the handler reuses an existing
  // icon link or appends one, which is the whole behavior worth pinning down.
  function docStub(existingRel) {
    const head = [];
    if (existingRel !== undefined) head.push({ rel: existingRel, href: "old" });
    return {
      head,
      document: {
        head: {
          querySelector: (selector) => {
            // only the one selector the handler uses
            if (selector !== 'link[rel~="icon"]') return null;
            return (
              head.find((el) => String(el.rel).split(/\s+/).includes("icon")) ||
              null
            );
          },
          appendChild: (el) => head.push(el),
        },
        createElement: () => ({ rel: "", href: "" }),
      },
    };
  }

  function loadWithDoc(existingRel) {
    const doc = docStub(existingRel);
    return { ...load({ sandbox: { document: doc.document } }), doc };
  }

  test("appends an icon link when the page has none", () => {
    const { FrontendAction, doc } = loadWithDoc();
    FrontendAction.execute(null, ["SET_FAVICON", "/icon.png"]);
    expect(doc.head).toEqual([{ rel: "icon", href: "/icon.png" }]);
  });

  test("reuses the existing link instead of appending a second one", () => {
    const { FrontendAction, doc } = loadWithDoc("icon");
    FrontendAction.execute(null, ["SET_FAVICON", "/new.png"]);
    expect(doc.head).toEqual([{ rel: "icon", href: "/new.png" }]);
  });

  test("also finds the legacy rel='shortcut icon'", () => {
    const { FrontendAction, doc } = loadWithDoc("shortcut icon");
    FrontendAction.execute(null, ["SET_FAVICON", "/new.png"]);
    expect(doc.head).toEqual([{ rel: "shortcut icon", href: "/new.png" }]);
  });

  test("a missing argument is refused - the existing link keeps its href", () => {
    const { FrontendAction, doc, errors } = loadWithDoc("icon");
    FrontendAction.execute(null, ["SET_FAVICON"]);
    // the URL validator treats an empty value as unsafe, so nothing is
    // touched (and in particular the string "undefined" is never written)
    expect(doc.head).toEqual([{ rel: "icon", href: "old" }]);
    expect(errors[0]).toContain("SET_FAVICON");
  });

  test("a javascript: URL is refused and logged", () => {
    const { FrontendAction, doc, errors } = loadWithDoc("icon");

    FrontendAction.execute(null, ["SET_FAVICON", "javascript:alert(1)"]);
    expect(doc.head).toEqual([{ rel: "icon", href: "old" }]);
    expect(errors[0]).toContain("refused unsafe URL");
  });

  test("reports a failing DOM instead of throwing", () => {
    const { FrontendAction, errors } = load({
      sandbox: {
        document: {
          head: {
            querySelector: () => {
              throw new Error("no head");
            },
          },
        },
      },
    });
    FrontendAction.execute(null, ["SET_FAVICON", "/icon.png"]);
    expect(errors[0]).toContain("SET_FAVICON");
  });
});

test.describe("SET_CONTENT_DENSITY (size of the controls)", () => {
  // a <body> with a classList - the only thing the handler touches
  function loadWithBody(initial) {
    const set = new Set(initial);
    const classList = {
      add: (c) => set.add(c),
      remove: (c) => set.delete(c),
    };
    const loaded = load({ sandbox: { document: { body: { classList } } } });
    return { ...loaded, classes: () => [...set].sort() };
  }

  test("cozy replaces the compact class of the GET page", () => {
    const { FrontendAction, classes, errors } = loadWithBody([
      "sapUiBody",
      "sapUiSizeCompact",
    ]);
    FrontendAction.execute(null, ["SET_CONTENT_DENSITY", "cozy"]);
    expect(classes()).toEqual(["sapUiBody", "sapUiSizeCozy"]);
    expect(errors).toEqual([]);
  });

  test("compact again replaces cozy", () => {
    const { FrontendAction, classes } = loadWithBody(["sapUiBody", "sapUiSizeCozy"]);
    FrontendAction.execute(null, ["SET_CONTENT_DENSITY", "COMPACT"]);
    expect(classes()).toEqual(["sapUiBody", "sapUiSizeCompact"]);
  });

  test("an unknown or missing value is logged and changes nothing", () => {
    const { FrontendAction, classes, errors } = loadWithBody([
      "sapUiBody",
      "sapUiSizeCompact",
    ]);
    FrontendAction.execute(null, ["SET_CONTENT_DENSITY", "huge"]);
    FrontendAction.execute(null, ["SET_CONTENT_DENSITY"]);
    expect(classes()).toEqual(["sapUiBody", "sapUiSizeCompact"]);
    expect(errors).toHaveLength(2);
    expect(errors[0]).toContain("SET_CONTENT_DENSITY");
  });

  test("an embedded app whose host keeps the page changes nothing", () => {
    const { FrontendAction, classes, errors, specCtx } = loadWithBody([
      "sapUiBody",
      "sapUiSizeCompact",
    ]);
    specCtx.state.ownsPage = false;
    FrontendAction.execute(null, ["SET_CONTENT_DENSITY", "cozy"]);
    expect(classes()).toEqual(["sapUiBody", "sapUiSizeCompact"]);
    expect(errors).toEqual([]);
  });

  test("reports a failing DOM instead of throwing", () => {
    const { FrontendAction, errors } = load({ sandbox: { document: {} } });
    FrontendAction.execute(null, ["SET_CONTENT_DENSITY", "cozy"]);
    expect(errors[0]).toContain("SET_CONTENT_DENSITY");
  });
});

// ---------------------------------------------------------------------
// `to` and the pageId argument kind.
//
// The three containers that own a `to( )` disagree about its first
// argument. sap.m.NavContainer normalises a Control to its id
// (NavContainer.js:782), but sap.f.FlexibleColumnLayout.to
// (FlexibleColumnLayout.js:2873) and sap.m.SplitContainer.to probe their
// columns with getPage( sPageId ), which compares `aPages[i].getId() ==
// pageId` (NavContainer.js:485). A Control never equals an id string, so
// every probe missed and the trailing `else` navigated the LAST column.
// The stubs below are those three lines, so the spec fails the same way
// the real controls did if the kind ever goes back to `controlId`.
// ---------------------------------------------------------------------
function pageStub(sId) {
  return { getId: () => sId, name: sId };
}

function navContainerStub(aPages, aLog, sName) {
  const oStub = {
    getPages: () => aPages,
    // NavContainer.js:485 - the id comparison the FCL/SplitContainer probes
    // depend on
    // Reproduces NavContainer's own loose comparison; tightening it here
    // would stop the stub standing in for the control.
    // eslint-disable-next-line eqeqeq
    getPage: (pageId) => aPages.find((p) => p.getId() == pageId) || null,
    // NavContainer.js:782 - normalises a Control to its id before doing
    // anything else, which is why every plain NavContainer port worked
    to: (vPageIdOrControl, sTransitionName) => {
      const sId =
        vPageIdOrControl && typeof vPageIdOrControl.getId === "function"
          ? vPageIdOrControl.getId()
          : vPageIdOrControl;
      aLog.push([sName, sId, sTransitionName]);
      oStub._pageStack.push(sId);
    },
    // NavContainer.js:1064 + :1201 verbatim. `_backTo` normalises a CONTROL
    // (":1065 if (sRequestedPageId instanceof Control)") exactly like `to`
    // does - but nothing normalises a raw STRING, and
    // `_findClosestPreviousPageInfo` then compares
    // "info.id === sRequestedPreviousPageId" against a stack whose entries
    // were all pushed as `page.getId()`. An unprefixed literal matches no
    // entry, so the method logs and returns WITHOUT navigating.
    backToPage: (vPageIdOrControl) => {
      const sId =
        vPageIdOrControl && typeof vPageIdOrControl.getId === "function"
          ? vPageIdOrControl.getId()
          : vPageIdOrControl;
      const i = oStub._pageStack.lastIndexOf(sId, oStub._pageStack.length - 2);
      if (i < 0) {
        // the miss is silent: UI5 Log.error's and returns `this`
        aLog.push([sName, "MISSED", sId]);
        return;
      }
      oStub._pageStack.length = i + 1;
      aLog.push([sName, "back", sId]);
    },
  };
  // the initial page is on the stack before any navigation, under its
  // RENDERED id (NavContainer.js:493 `_ensurePageStackInitialized`)
  oStub._pageStack = aPages.length ? [aPages[0].getId()] : [];
  return oStub;
}

// FlexibleColumnLayout.js:2873 verbatim: begin, then mid, then the
// unconditional else.
function fclStub(oBegin, oMid, oEnd) {
  return {
    to: (sPageId, sTransitionName) => {
      if (oBegin.getPage(sPageId)) oBegin.to(sPageId, sTransitionName);
      else if (oMid.getPage(sPageId)) oMid.to(sPageId, sTransitionName);
      else oEnd.to(sPageId, sTransitionName);
    },
  };
}

test.describe("page-id navigation (CONTROL_BY_ID 'to')", () => {
  function fcl() {
    const nav = [];
    // the rendered ids carry the view prefix the backend never sees
    const products = pageStub("v1--dynamicPageId");
    const detail = pageStub("v1--midPage");
    const end = pageStub("v1--endPage");
    const begin = navContainerStub([products], nav, "begin");
    const mid = navContainerStub([detail], nav, "mid");
    const endCol = navContainerStub([end], nav, "end");
    return {
      nav,
      products,
      begin,
      mid,
      endCol,
      fcl: fclStub(begin, mid, endCol),
    };
  }

  // the defect this kind exists for, asserted on the stub itself so the
  // spec states what the framework must not hand over any more
  test("handing an FCL the CONTROL navigates the wrong column", () => {
    const { nav, products, fcl: oFcl } = fcl();
    oFcl.to(products);
    // begin and mid probe with getPage( <Control> ) and miss, so the
    // unconditional else runs the END column - which does not own the page
    // either. That is the measured symptom on samples-controls app 578:
    // "Navigation triggered to page with ID 'mainView--dynamicPageId', but
    // this page is not known/aggregated by ... fcl-endColumnNav".
    expect(nav).toEqual([["end", "v1--dynamicPageId", undefined]]);
  });

  test("a 'to' naming a begin-column page moves the BEGIN column", () => {
    const { FrontendAction, controls } = load();
    const env = fcl();
    // the backend spells the id without the view prefix; the slot resolves it
    controls.dynamicPageId = env.products;
    controls.fcl = env.fcl;
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "fcl",
      "",
      "to",
      "dynamicPageId",
    ]);
    expect(env.nav).toEqual([["begin", "v1--dynamicPageId", undefined]]);
  });

  test("the id handed over is the RESOLVED one, never the raw literal", () => {
    const { FrontendAction, calls, controls } = load();
    controls.dynamicPageId = pageStub("v1--dynamicPageId");
    controls.fcl = { to: (...a) => calls.push(["to", ...a]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "fcl",
      "",
      "to",
      "dynamicPageId",
    ]);
    expect(calls).toEqual([["to", "v1--dynamicPageId"]]);
  });

  test("the optional transition name still travels as the second argument", () => {
    const { FrontendAction, controls } = load();
    const env = fcl();
    controls.dynamicPageId = env.products;
    controls.fcl = env.fcl;
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "fcl",
      "",
      "to",
      "dynamicPageId",
      "flip",
    ]);
    expect(env.nav).toEqual([["begin", "v1--dynamicPageId", "flip"]]);
  });

  // the constraint the change was allowed under: NavContainer must observe
  // exactly what it observed before
  test("NavContainer sees the identical id it would have computed itself", () => {
    const { FrontendAction, controls } = load();
    const nav = [];
    const page2 = pageStub("v1--page2");
    controls.page2 = page2;
    controls.NavCon = navContainerStub([page2], nav, "nav");
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "NavCon",
      "",
      "to",
      "page2",
    ]);
    // what the old cast produced, run through NavContainer's own
    // normalisation - the two must be indistinguishable
    controls.NavCon.to(page2);
    expect(nav).toEqual([
      ["nav", "v1--page2", undefined],
      ["nav", "v1--page2", undefined],
    ]);
  });

  test("an aggregation item still addresses a page positionally", () => {
    const { FrontendAction, calls, controls } = load();
    const pages = [pageStub("v1--p0"), pageStub("v1--p1")];
    controls.nav = {
      getAggregation: (name) => (name === "pages" ? pages : null),
      to: (...a) => calls.push(["to", ...a]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "nav",
      "",
      "to",
      "nav/pages/1",
    ]);
    expect(calls).toEqual([["to", "v1--p1"]]);
  });

  // "must not silently swallow a miss": today the container absorbs an
  // unknown page and only UI5 logs about it
  test("a page id no control answers to is reported", () => {
    const { FrontendAction, calls, errors, controls } = load();
    controls.fcl = { to: (...a) => calls.push(["to", ...a]) };
    FrontendAction.execute(null, ["CONTROL_BY_ID", "fcl", "", "to", "nosuch"]);
    expect(errors.join(" ")).toContain("nosuch");
    // still handed over: an already-qualified id must keep working
    expect(calls).toEqual([["to", "nosuch"]]);
  });
});

/* backToPage is the SAME defect as `to`, one method along, and it was left
 * unmeasured when the `pageId` kind was introduced. Measured 2026-08-27 on
 * samples-controls app 101 against the live Node backend: after
 * `to( wizardReviewPage )` the stack reads
 * ["mainView--wizardContentPage", "mainView--wizardReviewPage"], the port's
 * "Edit" link fires backToPage("wizardContentPage"), and UI5 answers
 *
 *   Element sap.m.NavContainer#mainView--wizardNavContainer: Cannot navigate
 *   backToPage('wizardContentPage') because target page was not found among
 *   the previous pages.
 *
 * with the review page still on screen. The same call with the prefixed id
 * navigates. Unlike the FCL case there is no wrong-target symptom - it is a
 * pure no-op, which is why nothing caught it. */
test.describe("page-id navigation (CONTROL_BY_ID 'backToPage')", () => {
  function wizard() {
    const nav = [];
    // app 101's two pages, under the ids the view actually renders
    const content = pageStub("mainView--wizardContentPage");
    const review = pageStub("mainView--wizardReviewPage");
    return {
      nav,
      content,
      review,
      navCon: navContainerStub([content, review], nav, "nav"),
    };
  }

  // the defect, asserted on the stub itself
  test("a RAW unprefixed id finds no stack entry and navigates nowhere", () => {
    const { nav, navCon } = wizard();
    navCon.to("mainView--wizardReviewPage");
    navCon.backToPage("wizardContentPage");
    expect(nav).toEqual([
      ["nav", "mainView--wizardReviewPage", undefined],
      ["nav", "MISSED", "wizardContentPage"],
    ]);
  });

  test("the id handed over is the RESOLVED one, so the back leg lands", () => {
    const { FrontendAction, controls } = load();
    const env = wizard();
    // the backend spells the id without the view prefix
    controls.wizardContentPage = env.content;
    controls.nav = env.navCon;
    env.navCon.to("mainView--wizardReviewPage");
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "nav",
      "",
      "backToPage",
      "wizardContentPage",
    ]);
    expect(env.nav).toEqual([
      ["nav", "mainView--wizardReviewPage", undefined],
      ["nav", "back", "mainView--wizardContentPage"],
    ]);
    expect(env.navCon._pageStack).toEqual(["mainView--wizardContentPage"]);
  });

  test("the resolved id is what reaches the method, never the raw literal", () => {
    const { FrontendAction, calls, controls } = load();
    controls.wizardContentPage = pageStub("mainView--wizardContentPage");
    controls.nav = { backToPage: (...a) => calls.push(["backToPage", ...a]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "nav",
      "",
      "backToPage",
      "wizardContentPage",
    ]);
    expect(calls).toEqual([["backToPage", "mainView--wizardContentPage"]]);
  });

  test("an aggregation item still addresses a page positionally", () => {
    const { FrontendAction, calls, controls } = load();
    const pages = [pageStub("v1--p0"), pageStub("v1--p1")];
    controls.nav = {
      getAggregation: (name) => (name === "pages" ? pages : null),
      backToPage: (...a) => calls.push(["backToPage", ...a]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "nav",
      "",
      "backToPage",
      "nav/pages/0",
    ]);
    expect(calls).toEqual([["backToPage", "v1--p0"]]);
  });

  // same escape hatch as `to`: a port that already spells the qualified id
  // must keep working, and the miss must be named rather than swallowed
  test("a page id no control answers to is reported and still handed over", () => {
    const { FrontendAction, calls, errors, controls } = load();
    controls.nav = { backToPage: (...a) => calls.push(["backToPage", ...a]) };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "nav",
      "",
      "backToPage",
      "nosuch",
    ]);
    expect(errors.join(" ")).toContain("nosuch");
    expect(calls).toEqual([["backToPage", "nosuch"]]);
  });

  // the zero-arg back-navigation entries stay zero-arg: `back` must not
  // acquire an argument from this change
  test("plain 'back' is still zero-arg", () => {
    const { FrontendAction, calls, controls } = load();
    controls.nav = { back: (...a) => calls.push(["back", ...a]) };
    FrontendAction.execute(null, ["CONTROL_BY_ID", "nav", "", "back", "x"]);
    expect(calls).toEqual([["back"]]);
  });
});

// ---------------------------------------------------------------------
// sap.m.Button badge bounds. Both setters compare the incoming value
// against the STORED bound (Button.js:339 / :360), so two strings make
// the comparison lexicographic - "50" >= "9" is false and the value is
// dropped into an else whose only effect is a Log.warning. The stub is
// those two guards, with the 1 / 9999 Button.init writes.
// ---------------------------------------------------------------------
function badgedButtonStub(aLog) {
  const state = { min: 1, max: 9999 };
  return {
    state,
    setBadgeMinValue: (iMin) => {
      // Reproduces the control's own loose comparison, as above.
      if (
        iMin &&
        !isNaN(iMin) &&
        iMin >= 1 &&
        // eslint-disable-next-line eqeqeq
        iMin != state.min &&
        iMin <= state.max
      ) {
        state.min = iMin;
        aLog.push(["min", iMin]);
      } else aLog.push(["min-rejected", iMin]);
    },
    setBadgeMaxValue: (iMax) => {
      // As above.
      if (
        iMax &&
        !isNaN(iMax) &&
        iMax <= 9999 &&
        // eslint-disable-next-line eqeqeq
        iMax != state.max &&
        iMax >= state.min
      ) {
        state.max = iMax;
        aLog.push(["max", iMax]);
      } else aLog.push(["max-rejected", iMax]);
    },
  };
}

test.describe("badge bounds (CONTROL_BY_ID setBadgeMinValue/setBadgeMaxValue)", () => {
  // the defect, on the stub: strings are compared as strings
  test("string bounds make the Button reject a valid pair", () => {
    const log = [];
    const btn = badgedButtonStub(log);
    btn.setBadgeMinValue("9");
    btn.setBadgeMaxValue("50");
    expect(log).toEqual([
      ["min", "9"],
      ["max-rejected", "50"],
    ]);
  });

  test("min 9 / max 50 is accepted - both arrive as numbers", () => {
    const { FrontendAction, controls } = load();
    const log = [];
    controls.BadgedButton = badgedButtonStub(log);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "BadgedButton",
      "",
      "setBadgeMinValue",
      "9",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "BadgedButton",
      "",
      "setBadgeMaxValue",
      "50",
    ]);
    expect(log).toEqual([
      ["min", 9],
      ["max", 50],
    ]);
    expect(controls.BadgedButton.state).toEqual({ min: 9, max: 50 });
  });

  test("the values are numbers, not numeric strings", () => {
    const { FrontendAction, calls, controls } = load();
    controls.b = {
      setBadgeMinValue: (v) => calls.push(["min", v, typeof v]),
      setBadgeMaxValue: (v) => calls.push(["max", v, typeof v]),
    };
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "b",
      "",
      "setBadgeMinValue",
      "2",
    ]);
    FrontendAction.execute(null, [
      "CONTROL_BY_ID",
      "b",
      "",
      "setBadgeMaxValue",
      "500",
    ]);
    expect(calls).toEqual([
      ["min", 2, "number"],
      ["max", 500, "number"],
    ]);
  });
});

// ---------------------------------------------------------------------
// The same call from a HANDLER. A follow-up action queued in a handler is
// data (ACTIONS) and runs through FrontendAction.runCustom; the `${/X}`
// a view wire has evaluated by UI5 arrives there as text. Each test below
// is a call that misbehaved silently from a handler before runCustom read
// the bound value - through the real composed dispatch, end to end.
// ---------------------------------------------------------------------
test.describe("handler-queued actions with a bound argument", () => {
  // the main view's controller as View1 is one: eF dispatches into the
  // composed handlers, the view carries the framework model
  function controllerWithModel(FrontendAction, data) {
    const model = { getProperty: (path) => data[path] };
    const oController = {
      getView: () => ({ __tracked: model }),
      eF: (...args) => FrontendAction.execute(oController, args),
    };
    return oController;
  }

  test("CONTROL_GLOBAL: a toast of a bound text shows the text", () => {
    const { FrontendAction, calls } = load();
    const oController = controllerWithModel(FrontendAction, {
      "/MV_NAME": "Franchise Store",
    });
    FrontendAction.runCustom(
      ["CONTROL_GLOBAL", "MESSAGE_TOAST", "show", "Saved: {0}", "${/MV_NAME}"],
      oController,
    );
    expect(calls).toEqual([["toast.show", "Saved: Franchise Store"]]);
  });

  test("CONTROL_BY_ID: a bound structure reaches the control method as an object", () => {
    const { FrontendAction, controls } = load();
    const got = [];
    controls.p13n = { setP13nData: (o) => got.push(o) };
    const oController = controllerWithModel(FrontendAction, {
      "/S_P13N": { columns: [{ key: "A" }] },
    });
    FrontendAction.runCustom(
      ["CONTROL_BY_ID", "p13n", "", "setP13nData", "${/S_P13N}"],
      oController,
    );
    expect(got).toEqual([{ columns: [{ key: "A" }] }]);
  });

  test("BINDING_CALL: a bound search value filters for the value", () => {
    const { FrontendAction, controls } = load();
    const filtered = [];
    controls.idList = {
      getBinding: () => ({ filter: (f) => filtered.push(f) }),
    };
    const oController = controllerWithModel(FrontendAction, {
      "/MV_SEARCH": "Pro",
    });
    FrontendAction.runCustom(
      [
        "BINDING_CALL",
        "idList",
        "items",
        "filter",
        "NAME",
        "Contains",
        "${/MV_SEARCH}",
      ],
      oController,
    );
    expect(filtered).toHaveLength(1);
    expect(filtered[0][0]).toMatchObject({ path: "NAME", value1: "Pro" });
  });

  test("BINDING_CALL: a bound groups table filters - it used to CLEAR the filter", () => {
    const { FrontendAction, controls } = load();
    const filtered = [];
    controls.idList = {
      getBinding: () => ({ filter: (f) => filtered.push(f) }),
    };
    const oController = controllerWithModel(FrontendAction, {
      "/T_GROUPS": [[["NAME", "EQ", "A"]]],
    });
    FrontendAction.runCustom(
      ["BINDING_CALL", "idList", "items", "filter", "${/T_GROUPS}"],
      oController,
    );
    // one AND filter over one OR group - not filter([]), the clear
    expect(filtered).toHaveLength(1);
    expect(filtered[0]).toHaveLength(1);
    expect(filtered[0][0].path).toHaveLength(1);
  });

  test("BIND_ELEMENT: a bound row index binds that row", () => {
    const { FrontendAction, views } = load();
    const bound = [];
    views.POPUP = { bindElement: (p) => bound.push(p) };
    const oController = controllerWithModel(FrontendAction, { "/MV_IDX": 4 });
    FrontendAction.runCustom(
      ["BIND_ELEMENT", "POPUP", "${/MV_IDX}", "/T_PRODUCTS"],
      oController,
    );
    expect(bound).toEqual(["/T_PRODUCTS/4"]);
  });

  test("SET_FOCUS: a bound control id focuses that control", () => {
    const { FrontendAction, controls } = load();
    const applied = [];
    controls.inputB = {
      getFocusInfo: () => ({}),
      applyFocusInfo: (i) => applied.push(i),
      getDomRef: () => null,
      addEventDelegate: () => {},
      removeEventDelegate: () => {},
    };
    const oController = controllerWithModel(FrontendAction, {
      "/MV_FOCUS": "inputB",
    });
    FrontendAction.runCustom(["SET_FOCUS", "${/MV_FOCUS}"], oController);
    expect(applied).toHaveLength(1);
  });
});
