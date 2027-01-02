// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const {
  loadLib,
  specContext,
  contextStub,
  classEnv,
  withBusy,
} = require("./loadLibModule");

// Tests the two event-side helpers on View1.controller that the backend binds
// into a view attribute:
//  - eBP: the roundtrip that first cancels the control's built-in default
//    (client->_event with s_ctrl-check_prevent_default), the only way to reach
//    oEvent.preventDefault() - a follow-up action from the response runs long
//    after the control acted on its own default
//  - textPath: the ancestor-text breadcrumb of a control resolved in an event
//    argument (`$controller.textPath(${$parameters>/item})`), a control-tree
//    walk that no binding path can express
// plus the response-side behavior that lives on the same controller:
//  - the updateModel fan-out over the open model-owning slots
//  - _processAfterRendering (stale-response guards, implicit teardown)

// The shipped owner rule of the slots (ViewSlots.foreignApp): it reads the
// context's own records (state.slotApp, state.oResponse.APP), so the stubbed
// registries below hand it on as it is
const { foreignApp } = loadModule("core/ViewSlots.js").module;

// Every View1 controller carries its component's context (`ctx`, set by
// App.controller); the specs give the controller definition the spec's one
// context, the way the app gives each instance the component's.
function loadController(extraDeps) {
  const { Lib, ctx } = loadLib();
  const { module: ctrl } = loadModule("controller/View1.controller.js", {
    deps: {
      "z2ui5/core/Env": classEnv,
      "sap/ui/core/mvc/Controller": { extend: (name, methods) => methods },
      "sap/ui/core/routing/HashChanger": { getInstance: () => ({}) },
      "z2ui5/core/Lib": withBusy(Lib),
      ...(extraDeps || {}),
    },
  });
  ctrl.ctx = ctx;
  return ctrl;
}

// A controller whose ViewSlots is a stub, plus the console errors Lib wrote.
// slotById/slotValue are about resolving across SLOTS, so the slot table is
// the thing under test and has to be substitutable. Named ...Stub because the
// response-side block further down already owns `withSlots` for the OPEN-slot
// fixture, which is a different thing entirely.
function withSlotStub(byId, resolveById) {
  const errors = [];
  const { Lib, ctx } = loadLib();
  const realLogError = Lib.logError;
  Lib.logError = (...args) => errors.push(args[0]);
  const { module: controller } = loadModule("controller/View1.controller.js", {
    deps: {
      "z2ui5/core/Env": classEnv,
      "sap/ui/core/mvc/Controller": { extend: (name, methods) => methods },
      "sap/ui/core/routing/HashChanger": { getInstance: () => ({}) },
      "z2ui5/core/Lib": withBusy(Lib),
      // the slot registry takes the context first; the stubs ignore it
      "z2ui5/core/ViewSlots": {
        byId: (_ctx, ...a) => (byId || (() => undefined))(...a),
        resolveById: (_ctx, ...a) => (resolveById || (() => null))(...a),
      },
    },
  });
  controller.ctx = ctx;
  return { controller, errors, restore: () => (Lib.logError = realLogError) };
}

// the controller with eB replaced by a recorder: eBP's contract is "cancel the
// default, then round-trip exactly like eB"
function withRecordedEB() {
  const sent = [];
  const controller = Object.create(loadController());
  controller.eB = (...args) => sent.push(args);
  return { controller, sent };
}

// A MODEL key in the response IS the model push: no updateModel action
// travels on the wire - View1 dispatches ONE updateModel naming no slot, and
// actions/Slots fans it out over the open model-owning slots itself.
// Asserting the dispatch alone is not enough - what matters is that the data
// actually lands in every open slot and in none of the others.
// `slotApps` names the app each open slot was filled by and `responseApp` the
// app the response belongs to - the pair the cross-app guard reads. Left out,
// both are undefined and the guard stays out of the way, which is also the
// real behaviour for a slot no response has claimed.
// `builtFrom` names the open slots whose model was built from THIS response
// (Slots.createViewModel stamps the response's token on it - the token, so
// the model does not keep the record and its data alive) - the push must
// leave those alone, they hold the data already.
function withSlots(
  openKeys,
  model,
  { slotApps = {}, responseApp, builtFrom = [] } = {},
) {
  const applied = [];
  const errors = [];
  const views = {};
  const oResponse = { OVIEWMODEL: model, APP: responseApp, TOKEN: {} };
  for (const key of openKeys) {
    // each open slot carries its own framework-owned (tracked) model; a
    // push must land as setData on exactly that model
    const tracked = {
      _z2ui5Tracked: true,
      setData: (data) => applied.push({ key, data }),
    };
    if (builtFrom.includes(key)) tracked._z2ui5BuiltFrom = oResponse.TOKEN;
    views[key] = { getModel: (name) => (name ? undefined : tracked) };
  }
  const ViewSlots = {
    slots: [
      { key: "MAIN", ownsModel: true },
      { key: "NEST" },
      { key: "NEST2" },
      { key: "POPUP", ownsModel: true },
      { key: "POPOVER", ownsModel: true },
    ],
    getView: (_ctx, key) => views[key],
    getViewApp: (_ctx, key) => slotApps[key],
    destroy: () => {},
    // mirrors the real resolver (core/ViewSlots.js): only a model
    // carrying the _z2ui5Tracked marker is the framework's
    trackedModel: (owner) => {
      const isOurs = (m) => (m?._z2ui5Tracked ? m : undefined);
      if (!owner?.getModel) return undefined;
      return isOurs(owner.getModel()) ?? isOurs(owner.getModel("http"));
    },
  };
  const ctx = specContext({ oResponse });
  const { module: SlotsModule } = loadModule("core/actions/Slots.js", {
    deps: {
      // no view in these specs names a custom control
      "z2ui5/core/CustomControls": { ensure: async () => {} },
      "z2ui5/core/Env": classEnv,
      "z2ui5/core/Context": contextStub(ctx),
      "z2ui5/core/Lib": {
        logError: (m) => errors.push(m),
        // no view in these specs uses XML templating (Slots.templatePreprocessors)
        usesXmlTemplating: () => false,
        mapAppNamespace: (xml) => xml,
        effectiveSizeLimit: () => undefined,
        // the root slots share one model, a standalone slot gets a copy
        // (Slots.dataForSlot) - the shipped helper's answer, as a stub
        isRootModelSlot: (k) => k === "MAIN" || k === "NEST" || k === "NEST2",
      },
      "z2ui5/core/ViewSlots": ViewSlots,
    },
  });
  // the action takes the context first; bound to the spec's one
  const Slots = {
    action: (...a) => SlotsModule.action(ctx, ...a),
  };
  return { Slots, applied, views, errors };
}

test.describe("updateModel (one dispatch, every open model slot)", () => {
  test("pushes into each OPEN slot that owns a model", () => {
    const model = { A: 1 };
    const { Slots, applied } = withSlots(["MAIN", "POPOVER"], model);
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied).toEqual([
      { key: "MAIN", data: model },
      { key: "POPOVER", data: model },
    ]);
  });

  test("a standalone slot binds a COPY of the data, MAIN the object itself", () => {
    // JSONModel copies in neither its constructor nor setData( ), so MAIN
    // and a dialog used to share one oData - MAIN's restored unsent edits
    // showed up in the dialog, and a dialog edit changed MAIN's data behind
    // its bindings (Slots.dataForSlot)
    const model = { A: 1, T: [{ X: "row" }] };
    const { Slots, applied } = withSlots(["MAIN", "POPUP"], model);
    Slots.action("updateModel", undefined, undefined, {});
    const main = applied.find((a) => a.key === "MAIN").data;
    const popup = applied.find((a) => a.key === "POPUP").data;
    expect(main).toBe(model);
    expect(popup).not.toBe(model);
    expect(popup).toEqual(model);
    expect(popup.T).not.toBe(model.T);
  });

  test("skips the nested slots - they inherit MAIN's model", () => {
    const { Slots, applied } = withSlots(["MAIN", "NEST", "NEST2"], {});
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied.map((a) => a.key)).toEqual(["MAIN"]);
  });

  test("a closed slot is simply not pushed to", () => {
    const { Slots, applied } = withSlots([], {});
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied).toEqual([]);
  });

  test("a slot built from this response is not pushed to again", () => {
    // the backend ships MODEL with every display; the model a display just
    // built from it holds the data already - pushing it again was a full
    // binding sweep on MAIN and a second whole-model clone per dialog open
    const model = { A: 1 };
    const { Slots, applied } = withSlots(["MAIN", "POPUP"], model, {
      builtFrom: ["MAIN", "POPUP"],
    });
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied).toEqual([]);
  });

  test("a slot built from an EARLIER response is still pushed to", () => {
    // a popup left open across a roundtrip that rebuilt no view: its model
    // came from the previous response and needs this one's data
    const model = { A: 2 };
    const { Slots, applied, views } = withSlots(["MAIN", "POPUP"], model, {
      builtFrom: ["MAIN"],
    });
    // the token of that earlier response
    views.POPUP.getModel()._z2ui5BuiltFrom = {};
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied.map((a) => a.key)).toEqual(["POPUP"]);
  });

  test("a slot's unsent edits survive the push and stay pending", () => {
    // the winning request shipped MAIN's edits (its set is cleared before
    // the push - Server.readHttp); the popup's typed value is still pending
    // and must not be overwritten by the backend's stale copy
    const response = { name: "old", count: 1 };
    const { Slots, views } = withSlots(["MAIN", "POPUP"], response);
    const popup = views.POPUP.getModel();
    let data = { name: "typed", count: 1 };
    popup._z2ui5ChangedPaths = new Set(["/name"]);
    popup.getProperty = (path) => data[path.slice(1)];
    popup.getData = () => data;
    popup.setData = (next) => (data = { ...next });
    const set = [];
    popup.setProperty = (path, value) => {
      set.push([path, value]);
      data[path.slice(1)] = value;
    };

    Slots.action("updateModel", undefined, undefined, {});

    expect(data).toEqual({ name: "typed", count: 1 });
    expect(set).toEqual([["/name", "typed"]]);
    // still pending - the popup's own next roundtrip ships it
    expect([...popup._z2ui5ChangedPaths]).toEqual(["/name"]);
  });

  // An unsent edit addressed by a table ROW INDEX names a position, not a
  // record. A popover of the same app that deleted row 1 answers with the
  // table shifted: re-applied, the value typed into row 3 landed in another
  // record's row and went out as that record's change with MAIN's next
  // event. A table whose number of rows changed drops the edit.
  test.describe("an unsent row edit across a push that reshaped its table", () => {
    // MAIN's model with the user's pending edits, as the change tracker
    // leaves it (actions/Slots trackChanges)
    function mainWithEdits(response, typed, paths) {
      const harness = withSlots(["MAIN"], response);
      const main = harness.views.MAIN.getModel();
      let data = typed;
      const resolve = (root, path) =>
        path
          .split("/")
          .filter(Boolean)
          .reduce((node, seg) => (node == null ? undefined : node[seg]), root);
      main._z2ui5ChangedPaths = new Set(paths);
      main.getData = () => data;
      main.getProperty = (path) => resolve(data, path);
      main.setData = (next) => (data = JSON.parse(JSON.stringify(next)));
      const set = [];
      main.setProperty = (path, value) => {
        set.push([path, value]);
        const segs = path.split("/").filter(Boolean);
        const last = segs.pop();
        resolve(data, segs.join("/"))[last] = value;
      };
      return { ...harness, main, set, data: () => data };
    }
    const rows = (...names) => names.map((N) => ({ N, F: "" }));

    test("a row of a table that lost a row is not re-applied, and is dropped", () => {
      const typed = { T: rows("a", "b", "c", "d"), NAME: "x" };
      typed.T[3].F = "typed into d";
      // the backend deleted row 1 - "d" is row 2 now, row 3 is gone
      const { Slots, main, set, data, errors } = mainWithEdits(
        { T: rows("a", "c", "d"), NAME: "x" },
        typed,
        ["/T/3/F"],
      );

      Slots.action("updateModel", undefined, undefined, {});

      expect(set).toEqual([]);
      expect(data().T.map((r) => r.F)).toEqual(["", "", ""]);
      expect([...main._z2ui5ChangedPaths]).toEqual([]);
      expect(errors).toEqual([
        "updateModel: the unsent edit of /T/3/F in MAIN is discarded - the response changed the number of rows of /T, so row 3 is no longer the row it was typed into",
      ]);
    });

    test("a table that grew drops it the same way - row 1 is another record", () => {
      const typed = { T: rows("a", "b") };
      typed.T[1].F = "typed into b";
      const { Slots, main, set } = mainWithEdits(
        { T: rows("new", "a", "b") },
        typed,
        ["/T/1/F"],
      );

      Slots.action("updateModel", undefined, undefined, {});

      expect(set).toEqual([]);
      expect([...main._z2ui5ChangedPaths]).toEqual([]);
    });

    test("a table of the same length keeps the edit, and so does a field outside it", () => {
      const typed = { T: rows("a", "b"), S: { NAME: "typed name" } };
      typed.T[1].F = "typed into b";
      const { Slots, main, set, data, errors } = mainWithEdits(
        { T: rows("a", "b"), S: { NAME: "old" } },
        typed,
        ["/T/1/F", "/S/NAME"],
      );

      Slots.action("updateModel", undefined, undefined, {});

      expect(set).toEqual([
        ["/T/1/F", "typed into b"],
        ["/S/NAME", "typed name"],
      ]);
      expect(data().T[1].F).toBe("typed into b");
      expect([...main._z2ui5ChangedPaths]).toEqual(["/T/1/F", "/S/NAME"]);
      expect(errors).toEqual([]);
    });

    test("a nested row is still checked below an unchanged outer table", () => {
      const typed = { T: [{ CHILD: rows("a", "b"), NAME: "typed" }] };
      const { Slots, main, set } = mainWithEdits(
        { T: [{ CHILD: rows("a"), NAME: "old" }] },
        typed,
        ["/T/0/CHILD/1/F", "/T/0/NAME"],
      );
      Slots.action("updateModel", undefined, undefined, {});
      expect(set).toEqual([["/T/0/NAME", "typed"]]);
      expect([...main._z2ui5ChangedPaths]).toEqual(["/T/0/NAME"]);
    });

    test("only the edits into the reshaped table go - the rest stay pending", () => {
      const typed = { T: rows("a", "b", "c"), NAME: "typed name" };
      typed.T[2].F = "typed into c";
      const { Slots, main, set } = mainWithEdits(
        { T: rows("b", "c"), NAME: "old" },
        typed,
        ["/T/2/F", "/NAME"],
      );

      Slots.action("updateModel", undefined, undefined, {});

      expect(set).toEqual([["/NAME", "typed name"]]);
      expect([...main._z2ui5ChangedPaths]).toEqual(["/NAME"]);
    });

    test("a table the response no longer carries drops its row edits", () => {
      const typed = { T: rows("a") };
      typed.T[0].F = "typed";
      const { Slots, main } = mainWithEdits({ OTHER: 1 }, typed, ["/T/0/F"]);

      Slots.action("updateModel", undefined, undefined, {});

      expect([...main._z2ui5ChangedPaths]).toEqual([]);
    });
  });

  // A response carries the model of ONE app. An app called only to open a
  // dialog (nav_app_call to a popup app) displays no main view, so MAIN still
  // holds the CALLER's view - and the callee's model does not contain the
  // caller's binding paths at all. Pushing it there emptied the screen behind
  // the dialog.
  test("skips a slot the response's app did not fill", () => {
    const model = { MS_ROW: { A: 1 } };
    const { Slots, applied } = withSlots(["MAIN", "POPUP"], model, {
      slotApps: { MAIN: "ZCL_LIST", POPUP: "ZCL_LIST_POPUP" },
      responseApp: "ZCL_LIST_POPUP",
    });
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied).toEqual([{ key: "POPUP", data: model }]);
  });

  test("pushes into every slot the responding app itself filled", () => {
    const model = { MT_TAB: [] };
    const { Slots, applied } = withSlots(["MAIN", "POPUP"], model, {
      slotApps: { MAIN: "ZCL_LIST", POPUP: "ZCL_LIST" },
      responseApp: "ZCL_LIST",
    });
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied.map((a) => a.key)).toEqual(["MAIN", "POPUP"]);
  });

  test("a slot with no recorded owner keeps the unconditional push", () => {
    const { Slots, applied } = withSlots(
      ["MAIN"],
      {},
      {
        responseApp: "ZCL_LIST_POPUP",
      },
    );
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied.map((a) => a.key)).toEqual(["MAIN"]);
  });

  // the same guard for a POPOVER: a called app that opens one over the
  // caller's screen owns that slot and nothing else
  test("a popover opened by a called app is the only slot it pushes to", () => {
    const model = { MS_ROW: { A: 1 } };
    const { Slots, applied } = withSlots(["MAIN", "POPOVER"], model, {
      slotApps: { MAIN: "ZCL_LIST", POPOVER: "ZCL_LIST_POPUP" },
      responseApp: "ZCL_LIST_POPUP",
    });
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied).toEqual([{ key: "POPOVER", data: model }]);
  });

  // the nested slots inherit MAIN's model and belong to whoever filled
  // MAIN - a popup app's response leaves them alone with it
  test("nested slots stay with the caller while a popup app answers", () => {
    const model = { MS_ROW: { A: 1 } };
    const { Slots, applied } = withSlots(
      ["MAIN", "NEST", "NEST2", "POPUP"],
      model,
      {
        slotApps: {
          MAIN: "ZCL_LIST",
          NEST: "ZCL_LIST",
          POPUP: "ZCL_LIST_POPUP",
        },
        responseApp: "ZCL_LIST_POPUP",
      },
    );
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied).toEqual([{ key: "POPUP", data: model }]);
  });

  // a called app that takes the screen (displays MAIN itself) owns MAIN
  // from then on - the record follows the display, so its pushes land
  test("a called app that displayed MAIN pushes into it", () => {
    const model = { MT_DETAIL: [] };
    const { Slots, applied } = withSlots(["MAIN"], model, {
      slotApps: { MAIN: "ZCL_DETAIL" },
      responseApp: "ZCL_DETAIL",
    });
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied).toEqual([{ key: "MAIN", data: model }]);
  });

  // ...and the caller's response after nav_app_leave, when it re-displayed
  // MAIN, is pushed the same way: the record carries the caller again while
  // the popup the callee left open (a self-closing dialog) is not touched
  test("after a leave the caller owns MAIN again and only MAIN", () => {
    const model = { MT_TAB: [1, 2, 3] };
    const { Slots, applied } = withSlots(["MAIN", "POPUP"], model, {
      slotApps: { MAIN: "ZCL_LIST", POPUP: "ZCL_LIST_POPUP" },
      responseApp: "ZCL_LIST",
    });
    Slots.action("updateModel", undefined, undefined, {});
    expect(applied).toEqual([{ key: "MAIN", data: model }]);
  });
});

test.describe("eBP (roundtrip with preventDefault)", () => {
  test("cancels the default and forwards the unchanged eB payload", () => {
    const { controller, sent } = withRecordedEB();
    let prevented = false;
    const oEvent = { preventDefault: () => (prevented = true) };
    // the flag form: the backend sends the constant true as the condition
    controller.eBP(oEvent, true, ["ITEM_PRESS"], "__item0");
    expect(prevented).toBe(true);
    expect(sent).toEqual([[["ITEM_PRESS"], "__item0"]]);
  });

  test("still round-trips when no event object arrives", () => {
    const { controller, sent } = withRecordedEB();
    controller.eBP(undefined, true, ["ITEM_PRESS"]);
    expect(sent).toEqual([[["ITEM_PRESS"]]]);
  });

  test("does not call a non-function preventDefault", () => {
    const { controller, sent } = withRecordedEB();
    controller.eBP({ preventDefault: "not a function" }, true, ["ITEM_PRESS"]);
    expect(sent).toEqual([[["ITEM_PRESS"]]]);
  });

  // s_ctrl-prevent_default_expr: the condition is an expression UI5 resolves
  // per firing, so ONE wire can veto one row/column and let the rest through.
  // Whatever it resolves to, the event is always sent - the backend stays in
  // charge, exactly as with the flag.
  test("a falsy condition lets the control's default through", () => {
    const { controller, sent } = withRecordedEB();
    let prevented = false;
    const oEvent = { preventDefault: () => (prevented = true) };
    controller.eBP(oEvent, false, ["COLUMN_RESIZE"], "100px");
    expect(prevented).toBe(false);
    expect(sent).toEqual([[["COLUMN_RESIZE"], "100px"]]);
  });

  test("the same wire vetoes or not, per firing", () => {
    const { controller, sent } = withRecordedEB();
    const fire = (bVeto) => {
      let prevented = false;
      controller.eBP({ preventDefault: () => (prevented = true) }, bVeto, [
        "COLUMN_RESIZE",
      ]);
      return prevented;
    };
    expect(fire(true)).toBe(true);
    expect(fire(false)).toBe(false);
    // both firings round-tripped with an identical payload
    expect(sent).toEqual([[["COLUMN_RESIZE"]], [["COLUMN_RESIZE"]]]);
  });
});

test.describe("textPath (ancestor-text breadcrumb)", () => {
  test("joins the pressed item's text with its ancestors'", () => {
    const controller = loadController();
    const menu = { getParent: () => null }; // sap.m.Menu - no getText
    const parent = { getText: () => "Create New Site", getParent: () => menu };
    const item = { getText: () => "Official Store", getParent: () => parent };
    expect(controller.textPath(item)).toBe("Create New Site > Official Store");
    expect(controller.textPath(item, " | ")).toBe(
      "Create New Site | Official Store",
    );
  });
});

test.describe("_processAfterRendering (action-free responses)", () => {
  // A response that changes no slot and carries no URL intent is the COMMON
  // case - it must still get its model push, its hash sync and the
  // after-render hooks.
  function loadForAfterRendering() {
    // the request stamp lives on Server: a spec bumps it to dispatch a newer
    // request mid-phase, which is what "superseded" means BEFORE that
    // request's own response has landed
    const renderErrors = [];
    const server = {
      responseError: () => {},
      showRenderError: (_ctx, e, title) => renderErrors.push({ e, title }),
    };
    const logged = [];
    const pushes = [];
    // the VIEWS entries as they were applied: "display MAIN", "destroy POPUP"
    const applied = [];
    const syncs = [];
    const hooks = [];
    const destroys = [];
    const busy = [];
    const pendingHash = [];
    const customs = [];
    // the request stamp lives on the context (ctx.server.requestSeq): a
    // spec bumps it to dispatch a newer request mid-phase
    const ctx = specContext({
      onAfterRendering: [() => hooks.push("ran")],
      isBusy: true,
    });
    ctx.server.requestSeq = 1;
    const state = ctx.state;
    // mutable: a spec tears the app down mid-phase (reset / FLP re-launch),
    // which is the OTHER way this response's screen can be gone
    const app = { alive: true };
    const { module: ctrl } = loadModule("controller/View1.controller.js", {
      deps: {
        "z2ui5/core/Env": classEnv,
        "sap/ui/core/mvc/Controller": { extend: (name, methods) => methods },
        "sap/m/MessageBox": {},
        "z2ui5/core/Server": server,
        "z2ui5/core/Lib": withBusy({
          cancelPendingTimers: (c) => {
            for (const key of Object.keys(c.state.timers)) {
              delete c.state.timers[key];
            }
          },
          isDestroyed: () => false,
          isControllerAlive: () => app.alive,
          runCallbacks: (arr) => (arr || []).forEach((f) => f()),
          logError: (m) => logged.push(m),
        }, { hide: () => busy.push("hide") }),
        "z2ui5/core/FrontendAction": {
          // hands an action's result back - a promise for the async
          // ones (SET_ODATA_MODEL), which the runner awaits
          runCustom: (item) => {
            customs.push(item);
            return hooks.onRunCustom?.(item);
          },
          // the repeating timer's re-arm (actions/ViewOps), recorded with
          // the busy state it met
          resumeRepeatTimer: () =>
            customs.push(["RESUME_REPEAT", state.isBusy]),
        },
        "z2ui5/core/actions/Slots": {
          // the model push names no slot; a VIEWS entry does. A spec may
          // replace the response while an entry is applied, the way a
          // parallel request does while a view is still building
          action: (_ctx, method, key) => {
            if (method === "updateModel") {
              pushes.push(method);
              return undefined;
            }
            applied.push(`${method} ${key}`);
            return hooks.onRunSystem?.();
          },
        },
        "z2ui5/core/ViewSlots": {
          // the order the VIEWS entries are applied in
          slots: ["MAIN", "NEST", "NEST2", "POPUP", "POPOVER"].map((key) => ({
            key,
          })),
          destroy: (_ctx, key) => destroys.push(key),
          // no slot views here: a hand-built queued event carries none,
          // and the view check of _dispatchQueuedEvent compares equal
          keyOfController: () => "MAIN",
          getView: () => undefined,
          // who filled a slot, as the real one records it on the state
          getViewApp: (_ctx, key) => state.slotApp[key],
        },
        "z2ui5/core/Router": {
          sync: (_ctx, o) => syncs.push(o),
          dispatchPendingAppHash: () => pendingHash.push("delivered"),
        },
      },
    });
    ctrl.ctx = ctx;
    return {
      ctrl,
      ctx,
      state,
      server,
      pushes,
      applied,
      syncs,
      hooks,
      destroys,
      busy,
      pendingHash,
      customs,
      app,
      renderErrors,
      logged,
    };
  }

  // The app-owned hash listener (cs_event-hash_attach_changed) belongs to
  // the app that registered it: the backend keeps no record of it and the
  // client interface promises it dies with the app switch - but only
  // AppState.reset( ), the component teardown, ever cleared it. So app A's
  // listener kept dispatching A's event name into app B on every Back /
  // hash edit, and Router.sync skipped B's app-state URL upkeep meanwhile.
  test("a response naming another app drops the leaving app's hash listener", async () => {
    const { ctrl, state, destroys } = loadForAfterRendering();
    state.renderedApp = "Z2UI5_CL_APP_A";
    state.slotApp.MAIN = "Z2UI5_CL_APP_A";
    state.shortcuts = { "ctrl+s": {} };
    state.viewSizeLimits = { MAIN: 20 };
    state.tableStates = { TABLE1: { filters: [] } };
    state.hashEvent = "NAV";
    state.appHash = "/page2";
    state.pendingAppHash = "/page3";
    // ... and the keystroke a check_queue_last wire of app A kept while
    // the roundtrip that switched to B was in flight: dispatched after
    // this response it went out under B's draft id, an event B never
    // registered
    const queuedDispatches = [];
    state.oQueuedEvent = {
      controller: { eB: (...a) => queuedDispatches.push(a) },
      args: [["LIVE_CHANGE", { queueLast: true }], "abc"],
    };
    // the switch REPLACES the page: B displays its own main view
    state.oResponse = {
      ID: "D2",
      APP: "Z2UI5_CL_APP_B",
      MODELPRESENT: false,
      VIEWS: { MAIN: { XML: "<View/>" } },
    };

    await ctrl._processAfterRendering(1);

    expect(state.renderedApp).toBe("Z2UI5_CL_APP_B");
    expect(state.shortcuts).toEqual({});
    expect(state.viewSizeLimits).toEqual({});
    expect(state.tableStates).toEqual({});
    expect(state.hashEvent).toBe(null);
    expect(state.appHash).toBe("");
    expect(state.pendingAppHash).toBe(null);
    expect(state.oQueuedEvent).toBe(null);
    expect(queuedDispatches).toEqual([]);
    // the standalone slots are NOT torn down on the name: the backend
    // states their teardown for the hop, as VIEWS entries
    expect(destroys).toEqual([]);
  });

  // The counterpart of the drop above: the state an app owns goes with its
  // PAGE, not with the name on the response. An app called only to open a
  // dialog (nav_app_call to a popup app, the shape every z2ui5_cl_pop_*
  // has) answers under its own name twice - the popup_display, then the
  // nav_app_leave back - while MAIN keeps the caller's view. Resetting on
  // the name alone left the caller, once the dialog closed, with its
  // shortcuts dead, its hash listener gone, its tree snapshots lost and
  // its tables capped by the default size limit.
  test("a popup-app hop keeps the caller's app-scoped state", async () => {
    const { ctrl, state, destroys } = loadForAfterRendering();
    const seed = () => {
      state.shortcuts = { "ctrl+s": {} };
      state.viewSizeLimits = { MAIN: 500 };
      state.tableStates = { TABLE1: { filters: [] } };
      state.treeStates = { TREE1: { expanded: [1] } };
      state.hashEvent = "NAV";
      state.appHash = "/page2";
      state.pendingAppHash = "/page3";
    };
    const unchanged = () => {
      expect(state.shortcuts).toEqual({ "ctrl+s": {} });
      expect(state.viewSizeLimits).toEqual({ MAIN: 500 });
      expect(state.tableStates).toEqual({ TABLE1: { filters: [] } });
      expect(state.treeStates).toEqual({ TREE1: { expanded: [1] } });
      expect(state.hashEvent).toBe("NAV");
      expect(state.appHash).toBe("/page2");
      expect(state.pendingAppHash).toBe("/page3");
    };
    state.renderedApp = "Z2UI5_CL_APP_A";
    state.slotApp.MAIN = "Z2UI5_CL_APP_A";
    seed();

    // 1: the popup app answers with its dialog only - MAIN stays A's
    state.oResponse = {
      ID: "D2",
      APP: "Z2UI5_CL_POP_CONFIRM",
      MODELPRESENT: false,
      VIEWS: { POPUP: { XML: "<Dialog/>" } },
    };
    await ctrl._processAfterRendering(1);
    expect(state.renderedApp).toBe("Z2UI5_CL_POP_CONFIRM");
    unchanged();
    // the APP switch tears nothing down by itself
    expect(destroys).toEqual([]);

    // 2: the nav_app_leave back - A answers again, with no MAIN display
    state.oResponse = { ID: "D3", APP: "Z2UI5_CL_APP_A", MODELPRESENT: false };
    await ctrl._processAfterRendering(2);
    expect(state.renderedApp).toBe("Z2UI5_CL_APP_A");
    unchanged();
    // ... and neither does the switch back: the popup app's dialog goes
    // with the teardown the backend sends for that hop
    expect(destroys).toEqual([]);
  });

  test("a called app that displays MAIN later resets the state on that response", async () => {
    // the delayed shape: B's first response opens a dialog only, its second
    // takes the page - the reset follows the page
    const { ctrl, state } = loadForAfterRendering();
    state.renderedApp = "Z2UI5_CL_APP_A";
    state.slotApp.MAIN = "Z2UI5_CL_APP_A";
    state.shortcuts = { "ctrl+s": {} };
    state.hashEvent = "NAV";
    state.oResponse = {
      ID: "D2",
      APP: "Z2UI5_CL_APP_B",
      VIEWS: { POPUP: { XML: "<Dialog/>" } },
    };
    await ctrl._processAfterRendering(1);
    expect(state.shortcuts).toEqual({ "ctrl+s": {} });
    expect(state.hashEvent).toBe("NAV");

    state.oResponse = {
      ID: "D3",
      APP: "Z2UI5_CL_APP_B",
      VIEWS: { MAIN: { XML: "<View/>" } },
    };
    await ctrl._processAfterRendering(2);
    expect(state.shortcuts).toEqual({});
    expect(state.hashEvent).toBe(null);
  });

  test("a same-app response still dispatches the queued event", async () => {
    // the counterpart: the drop is about the app SWITCH, not about every
    // response - a roundtrip of the same app hands the kept keystroke on
    const { ctrl, state } = loadForAfterRendering();
    state.renderedApp = "Z2UI5_CL_APP_A";
    const queuedDispatches = [];
    state.oQueuedEvent = {
      controller: { eB: (...a) => queuedDispatches.push(a) },
      args: [["LIVE_CHANGE"], "abc"],
    };
    state.oResponse = { ID: "D2", APP: "Z2UI5_CL_APP_A", MODELPRESENT: false };

    await ctrl._processAfterRendering(1);

    expect(state.oQueuedEvent).toBe(null);
    expect(queuedDispatches).toEqual([[["LIVE_CHANGE"], "abc"]]);
  });

  // FrontendAction.execute promises that a failing handler is logged, never
  // thrown - and kept it for the synchronous ones only. An async action
  // (SET_ODATA_MODEL loading its client) that REJECTED escaped the await in
  // _runPendingActions: the actions behind it never ran, the queued event
  // and the parked hash were skipped, and a screen that had rendered fine
  // ended in the fatal "App Terminated" overlay plus an unhandled rejection.
  test("a rejected async follow-up action is logged and the rest still runs", async () => {
    const { ctrl, state, hooks, customs, logged, renderErrors, pendingHash } =
      loadForAfterRendering();
    const queuedDispatches = [];
    state.oQueuedEvent = {
      controller: { eB: (...a) => queuedDispatches.push(a) },
      args: [["LIVE_CHANGE"], "abc"],
    };
    state.oResponse = {
      ID: "D1",
      _pendingActions: [
        ["SET_ODATA_MODEL", "/svc"],
        ["SET_FOCUS", "inp"],
      ],
    };
    hooks.onRunCustom = (item) =>
      item[0] === "SET_ODATA_MODEL"
        ? Promise.reject(new Error("datajs 404"))
        : undefined;

    await ctrl._processAfterRendering(1);

    expect(customs).toEqual([
      ["SET_ODATA_MODEL", "/svc"],
      ["SET_FOCUS", "inp"],
    ]);
    expect(
      logged.some((m) => m.includes("async action 'SET_ODATA_MODEL' failed")),
    ).toBe(true);
    expect(renderErrors).toEqual([]);
    expect(queuedDispatches).toEqual([[["LIVE_CHANGE"], "abc"]]);
    expect(pendingHash).toEqual(["delivered"]);
    expect(state.isBusy).toBe(false);
  });

  // An await in _runPendingActions is a window a newer response can land
  // in: from then on the screen is the newer one's, and the remaining
  // actions of the older response - a SET_FOCUS here - acted on it.
  test("the follow-up actions stop when a newer response lands during an async one", async () => {
    const { ctrl, state, hooks, customs } = loadForAfterRendering();
    const older = {
      ID: "D1",
      _pendingActions: [
        ["SET_ODATA_MODEL", "/svc"],
        ["SET_FOCUS", "inp"],
      ],
    };
    state.oResponse = older;
    hooks.onRunCustom = (item) => {
      if (item[0] !== "SET_ODATA_MODEL") return undefined;
      // the newer response lands while the client loads
      return Promise.resolve().then(() => {
        state.oResponse = { ID: "D2" };
      });
    };

    await ctrl._processAfterRendering(1);

    expect(customs).toEqual([["SET_ODATA_MODEL", "/svc"]]);
  });

  test("a request merely dispatched during an async action lets the rest run", async () => {
    // the newer REQUEST is in flight, its response has not landed: the
    // screen is still this response's, and so are its actions
    const { ctrl, ctx, state, hooks, customs } = loadForAfterRendering();
    state.oResponse = {
      ID: "D1",
      _pendingActions: [
        ["SET_ODATA_MODEL", "/svc"],
        ["SET_FOCUS", "inp"],
      ],
    };
    hooks.onRunCustom = (item) => {
      if (item[0] !== "SET_ODATA_MODEL") return undefined;
      return Promise.resolve().then(() => {
        ctx.server.requestSeq = 2;
      });
    };

    await ctrl._processAfterRendering(1);

    expect(customs).toEqual([
      ["SET_ODATA_MODEL", "/svc"],
      ["SET_FOCUS", "inp"],
    ]);
  });

  // A page transition of the MAIN view (view_display( transition ),
  // actions/Slots) still moving when the response's follow-up actions are
  // due: they wait for it - a SET_FOCUS belongs to the page as it will
  // stand, and the NavContainer's autofocus at the end of the move would
  // take the focus back from an earlier one. The busy state does NOT wait:
  // the new page takes input while it comes in.
  test("the follow-up actions wait for the page transition in flight", async () => {
    const { ctrl, state, customs, busy } = loadForAfterRendering();
    let endMove;
    state.mainTransition = new Promise((resolve) => {
      endMove = resolve;
    });
    state.oResponse = { ID: "D1", _pendingActions: [["SET_FOCUS", "inp"]] };

    const done = ctrl._processAfterRendering(1);
    for (let i = 0; i < 5; i += 1) await Promise.resolve();
    expect(busy).toEqual(["hide"]);
    expect(customs).toEqual([]);

    endMove();
    await done;
    expect(customs).toEqual([["SET_FOCUS", "inp"]]);
  });

  // The display phase of a response a newer REQUEST superseded (a
  // Back/Forward restore mid-build) may well fail - a slot the restore tore
  // down, a duplicate id - and that failure is the newer request's to own,
  // as Server.readHttp swallows a stale request's own. It used to raise the
  // fatal overlay over the screen the restore's response was building, and
  // the overlay ends the app. Busy stays with the newer request, exactly as
  // for a superseded response that did not throw.
  test("a superseded response's failed build raises no overlay", async () => {
    const { ctrl, ctx, state, hooks, busy, renderErrors, logged, customs } =
      loadForAfterRendering();
    state.oResponse = {
      ID: "D1",
      VIEWS: { MAIN: { XML: "<View/>" } },
      _pendingActions: [["TOAST"]],
    };
    hooks.onRunSystem = () => {
      ctx.server.requestSeq = 2;
      throw new Error("adding element with duplicate id 'popupId'");
    };

    await ctrl._processAfterRendering(1);

    expect(renderErrors).toEqual([]);
    expect(logged.some((m) => m.includes("unexpected error"))).toBe(true);
    expect(busy).toEqual([]);
    expect(state.isBusy).toBe(true);
    // merely superseded, not replaced: the screen is still this one's, so
    // its own follow-up actions run as for the non-throwing case above
    expect(customs).toEqual([["TOAST"]]);
  });

  test("the winning response's failed build still raises the overlay", async () => {
    const { ctrl, state, hooks, busy, renderErrors } = loadForAfterRendering();
    state.oResponse = { ID: "D1", VIEWS: { MAIN: { XML: "<View/>" } } };
    const boom = new Error("view XML broken");
    hooks.onRunSystem = () => {
      throw boom;
    };

    await ctrl._processAfterRendering(1);

    expect(renderErrors).toEqual([
      { e: boom, title: "Unexpected Error Occurred - App Terminated" },
    ]);
    expect(busy).toEqual(["hide"]);
    expect(state.isBusy).toBe(false);
  });

  // A repeating START_TIMER (its fifth argument) is armed again once a
  // response is applied - last, after the follow-up actions and the queued
  // dispatches, and only while the app is not busy again
  // (frontendAction.spec.js holds the re-arm itself).
  test.describe("the repeating timer", () => {
    test("is armed again last, after the follow-up actions", async () => {
      const { ctrl, state, customs } = loadForAfterRendering();
      state.renderedApp = "Z2UI5_CL_APP_A";
      state.timerRepeat = { event: "POLL", delay: 1000 };
      state.oResponse = {
        ID: "D2",
        APP: "Z2UI5_CL_APP_A",
        _pendingActions: [["TOAST"]],
      };

      await ctrl._processAfterRendering(1);

      expect(customs).toEqual([["TOAST"], ["RESUME_REPEAT", false]]);
    });

    test("is not asked for when none repeats - a one-shot app is untouched", async () => {
      const { ctrl, state, customs } = loadForAfterRendering();
      state.renderedApp = "Z2UI5_CL_APP_A";
      state.oResponse = { ID: "D2", APP: "Z2UI5_CL_APP_A" };

      await ctrl._processAfterRendering(1);

      expect(customs).toEqual([]);
    });

    test("ends with an app switch", async () => {
      const { ctrl, state, customs } = loadForAfterRendering();
      state.renderedApp = "Z2UI5_CL_APP_A";
      state.timerRepeat = { event: "POLL", delay: 1000 };
      state.oResponse = { ID: "D2", APP: "Z2UI5_CL_APP_B" };

      await ctrl._processAfterRendering(1);

      expect(state.timerRepeat).toBe(null);
      expect(customs).toEqual([]);
    });

    test("is not armed after a failed build", async () => {
      const { ctrl, state, hooks, customs } = loadForAfterRendering();
      state.renderedApp = "Z2UI5_CL_APP_A";
      state.timerRepeat = { event: "POLL", delay: 1000 };
      state.oResponse = {
        ID: "D2",
        APP: "Z2UI5_CL_APP_A",
        VIEWS: { MAIN: { XML: "<View/>" } },
      };
      hooks.onRunSystem = () => {
        throw new Error("view XML broken");
      };

      await ctrl._processAfterRendering(1);

      expect(customs).toEqual([]);
    });
  });

  // A START_TIMER among the follow-up actions of a screen the user has left
  // with a browser Back: Server.restoreFromRoute cancelled that screen's
  // timers when the restore went out, and the actions ran only afterwards -
  // they had waited for the page transition, or the views had still been
  // loading. The timer, and the repeat it asked for, end with the screen.
  test.describe("a timer armed after a Back/Forward restore went out", () => {
    const startTimer = (state) => (item) => {
      if (item[0] !== "START_TIMER") return;
      state.timers.main = { armed: true };
      state.timerRepeat = { event: "POLL", delay: 1000 };
    };
    const response = () => ({
      ID: "D1",
      VIEWS: { MAIN: { XML: "<View/>" } },
      _pendingActions: [["START_TIMER", "POLL", "1000", "", "X"]],
    });
    // what restoreFromRoute does to the records this module reads
    const restore = (ctx, state) => {
      state.timers = {};
      state.timerRepeat = null;
      state.isBusy = true;
      ctx.server.requestSeq = 2;
      ctx.server.restoreSeq = 2;
    };

    test("while the page transition was still moving", async () => {
      const { ctrl, ctx, state, hooks, customs } = loadForAfterRendering();
      let endMove;
      state.mainTransition = new Promise((resolve) => {
        endMove = resolve;
      });
      state.oResponse = response();
      hooks.onRunCustom = startTimer(state);

      const done = ctrl._processAfterRendering(1);
      for (let i = 0; i < 5; i += 1) await Promise.resolve();
      restore(ctx, state);
      endMove();
      await done;

      expect(customs[0][0]).toBe("START_TIMER");
      expect(state.timers).toEqual({});
      expect(state.timerRepeat).toBe(null);
    });

    test("while the views were still loading", async () => {
      const { ctrl, ctx, state, hooks, customs } = loadForAfterRendering();
      state.oResponse = response();
      hooks.onRunSystem = () => restore(ctx, state);
      hooks.onRunCustom = startTimer(state);

      await ctrl._processAfterRendering(1);

      expect(customs[0][0]).toBe("START_TIMER");
      expect(state.timers).toEqual({});
      expect(state.timerRepeat).toBe(null);
    });

    test("is kept when an ordinary event superseded the response", async () => {
      const { ctrl, ctx, state, hooks } = loadForAfterRendering();
      state.oResponse = response();
      hooks.onRunSystem = () => {
        ctx.server.requestSeq = 2;
      };
      hooks.onRunCustom = startTimer(state);

      await ctrl._processAfterRendering(1);

      expect(Object.keys(state.timers)).toEqual(["main"]);
      expect(state.timerRepeat).toEqual({ event: "POLL", delay: 1000 });
    });
  });

  test("after the overlay of a failed build nothing of the response runs any more", async () => {
    const { ctrl, state, hooks, pendingHash, customs, renderErrors } =
      loadForAfterRendering();
    // a START_TIMER among the follow-up actions would tick roundtrips under
    // the overlay, a parked hash change would send one
    state.oResponse = {
      ID: "D1",
      VIEWS: { MAIN: { XML: "<View/>" } },
      _pendingActions: [["START_TIMER", "TICK", "1000"]],
    };
    hooks.onRunSystem = () => {
      throw new Error("view XML broken");
    };

    await ctrl._processAfterRendering(1);

    expect(renderErrors.length).toBe(1);
    expect(customs).toEqual([]);
    expect(pendingHash).toEqual([]);
  });

  test("a REPLACED response leaves busy, custom JS and the parked hash to the newer one", async () => {
    const { ctrl, state, pushes, syncs, hooks, busy, pendingHash, customs } =
      loadForAfterRendering();
    state.oResponse = {
      ID: "D1",
      MODELPRESENT: true,
      VIEWS: { MAIN: { XML: "<View/>" } },
      _pendingActions: [["TOAST"]],
    };
    // a newer request replaces the response while this one's system
    // actions are still running
    hooks.onRunSystem = () => {
      state.oResponse = { ID: "D2", MODELPRESENT: false };
    };

    await ctrl._processAfterRendering(1);

    // nothing of this response reached the screen ...
    expect(pushes).toEqual([]);
    expect(syncs).toEqual([]);
    // ... and it did not end the busy state the newer request relies on,
    // ran no custom JS and delivered no parked hash - the newer response does.
    // The custom JS is ASSERTED, not only claimed in the title: the newer
    // response has LANDED here, so the screen this one queued its actions for
    // is gone. (The stamp-only case below is the other half of the pair.)
    expect(busy).toEqual([]);
    expect(state.isBusy).toBe(true);
    expect(pendingHash).toEqual([]);
    expect(customs).toEqual([]);
  });

  // The display phase stops on the request STAMP, the phase-2 guard used to
  // ask the response RECORD - and the record only flips once the newer
  // request's response lands. In between (a Back/Forward restore is exactly
  // that window) a response whose system actions were cut short still ran
  // phase 2: it ended the busy state the restore relies on and let Router.sync
  // consume the restore's navFromHash flag. ONE stamp answers both phases.
  test("a response cut short by a newer REQUEST stops before phase 2", async () => {
    const {
      ctrl,
      ctx,
      state,
      pushes,
      syncs,
      hooks,
      busy,
      pendingHash,
      customs,
    } = loadForAfterRendering();
    state.oResponse = {
      ID: "D1",
      MODELPRESENT: true,
      VIEWS: { MAIN: { XML: "<View/>" } },
      _pendingActions: [["TOAST"]],
    };
    // the restore dispatches its request while the system actions run - the
    // response record still points at THIS response, only the stamp moved
    hooks.onRunSystem = () => {
      ctx.server.requestSeq = 2;
    };

    await ctrl._processAfterRendering(1);

    expect(state.oResponse.ID).toBe("D1");
    expect(pushes).toEqual([]);
    expect(syncs).toEqual([]);
    expect(busy).toEqual([]);
    expect(state.isBusy).toBe(true);
    expect(pendingHash).toEqual([]);
    // ... but its OWN follow-up actions still ran: the newer request is
    // merely DISPATCHED, so the screen they were queued for is still the one
    // on display, and nothing else will ever run them - the superseding
    // request answers with its own ACTIONS. This is what the app's first
    // roundtrip lost every time a control fired an event while the initial
    // view rendered (samples-controls 350: ICON_POOL registerFont; 534:
    // eight Wizard setNextStep calls).
    expect(customs).toEqual([["TOAST"]]);
  });

  // The app torn down mid-phase is the other half of "the screen is gone":
  // there is no screen left to act on, so the queued actions are dropped -
  // the case the stamp-only test above must NOT be confused with.
  test("an app torn down mid-phase runs no follow-up actions", async () => {
    const { ctrl, state, hooks, busy, customs, app } = loadForAfterRendering();
    state.oResponse = {
      ID: "D1",
      VIEWS: { MAIN: { XML: "<View/>" } },
      _pendingActions: [["TOAST"]],
    };
    hooks.onRunSystem = () => {
      app.alive = false;
    };

    await ctrl._processAfterRendering(1);

    expect(busy).toEqual([]);
    expect(state.isBusy).toBe(true);
    expect(customs).toEqual([]);
  });

  // the same stamp is what the onAfterRendering entry falls back to, so a
  // response processed without one is never read as superseded
  test("no stamp handed in: the newest request is the response's own", async () => {
    const { ctrl, state, syncs, busy } = loadForAfterRendering();
    state.oResponse = { ID: "D1", VIEWS: { MAIN: { XML: "<View/>" } } };

    await ctrl._processAfterRendering();

    expect(syncs).toEqual([{ id: "D1" }]);
    expect(busy).toEqual(["hide"]);
  });

  test("the winning response ends the busy state and delivers the parked hash", async () => {
    const { ctrl, state, busy, pendingHash } = loadForAfterRendering();
    state.oResponse = { ID: "D1", MODELPRESENT: false };

    await ctrl._processAfterRendering(1);

    expect(busy).toEqual(["hide"]);
    expect(state.isBusy).toBe(false);
    expect(pendingHash).toEqual(["delivered"]);
  });

  test("no actions at all: model push, router sync and hooks still run", async () => {
    const { ctrl, state, pushes, syncs, hooks } = loadForAfterRendering();
    state.oResponse = { ID: "D1", MODELPRESENT: true };

    await ctrl._processAfterRendering(1);

    expect(pushes).toEqual(["updateModel"]);
    expect(syncs).toEqual([{ id: "D1" }]);
    expect(hooks).toEqual(["ran"]);
  });

  test("no MODEL key: nothing is pushed, the sync still runs", async () => {
    const { ctrl, state, pushes, syncs } = loadForAfterRendering();
    state.oResponse = { ID: "D2", MODELPRESENT: false };

    await ctrl._processAfterRendering(1);

    expect(pushes).toEqual([]);
    expect(syncs).toEqual([{ id: "D2" }]);
  });

  test("an APP switch tears no slot down by itself - the VIEWS entries do", async () => {
    const { ctrl, state, destroys, applied } = loadForAfterRendering();
    state.oResponse = { ID: "D1", APP: "Z2UI5_CL_A" };
    await ctrl._processAfterRendering(1);

    // switch to another class: until protocol 3 the frontend took POPUP
    // and POPOVER down on the name; the backend states it for every hop now
    state.oResponse = {
      ID: "D2",
      APP: "Z2UI5_CL_B",
      VIEWS: { POPUP: { DESTROY: true }, POPOVER: { DESTROY: true } },
    };
    await ctrl._processAfterRendering(1);
    expect(destroys).toEqual([]);
    expect(applied).toEqual(["destroy POPUP", "destroy POPOVER"]);

    // a switch whose response names no slot leaves every slot alone
    state.oResponse = { ID: "D3", APP: "Z2UI5_CL_C" };
    await ctrl._processAfterRendering(1);
    expect(applied).toEqual(["destroy POPUP", "destroy POPOVER"]);
  });

  test("the VIEWS entries are applied MAIN first, whatever order they arrive in", async () => {
    const { ctrl, state, applied } = loadForAfterRendering();
    state.oResponse = {
      ID: "D1",
      APP: "Z2UI5_CL_A",
      VIEWS: {
        POPOVER: { XML: "<Popover/>", OPT: { openById: "btn" } },
        POPUP: { DESTROY: true },
        NEST2: { XML: "<Nest2/>" },
        NEST: { XML: "<Nest/>" },
        MAIN: { XML: "<View/>" },
      },
    };

    await ctrl._processAfterRendering(1);

    expect(applied).toEqual([
      "display MAIN",
      "display NEST",
      "display NEST2",
      "destroy POPUP",
      "display POPOVER",
    ]);
  });

  test("the NAV section's options reach the one per-response sync", async () => {
    const { ctrl, state, syncs } = loadForAfterRendering();
    // the sync injects the response id next to them
    state.oResponse = { ID: "D3", NAV: { setNavRouting: "KEEP" } };

    await ctrl._processAfterRendering(1);

    expect(syncs).toEqual([{ setNavRouting: "KEEP", id: "D3" }]);
  });
});

// A new roundtrip overrides every pending backend timer, and EVERY path that
// starts one owes that cancel: View1.eB had the loop written out and
// Server.restoreFromRoute (the Back/Forward restore) had nothing at all, so a
// poll armed one screen back kept ticking into the restored app. One helper -
// Lib.cancelPendingTimers - and it is the shipped one that runs here.
test.describe("eB cancels the pending timers before it dispatches", () => {
  function loadForDispatch() {
    const cleared = [];
    const { Lib, state, ctx } = loadLib({
      clearTimeout: (handle) => cleared.push(handle),
    });
    const bodies = [];
    const { module: ctrl } = loadModule("controller/View1.controller.js", {
      deps: {
        "z2ui5/core/Env": classEnv,
        "sap/ui/core/mvc/Controller": { extend: (name, methods) => methods },
        "sap/m/MessageBox": { alert: () => {} },
        "z2ui5/core/Server": { roundtrip: (_ctx, oBody) => bodies.push(oBody) },
        "z2ui5/core/Lib": withBusy(Lib, { show: () => {}, hide: () => {} }),
        "z2ui5/core/FrontendAction": {},
        "z2ui5/core/actions/Slots": {},
        // no slot owns this controller: _pickModelForRoundtrip bails out and
        // the request carries no model delta, which is not what is under test
        "z2ui5/core/ViewSlots": {
          keyOfController: () => undefined,
          foreignApp,
        },
        "z2ui5/core/Router": {},
      },
      sandbox: { navigator: { onLine: true } },
    });
    ctrl.ctx = ctx;
    return { ctrl, state, cleared, bodies };
  }

  test("every armed timer is cleared and forgotten", () => {
    const { ctrl, state, cleared, bodies } = loadForDispatch();
    state.timers = { START_TIMER: 7, POLL: 9 };

    ctrl.eB(["SAVE", false]);

    expect(cleared).toEqual([7, 9]);
    expect(state.timers).toEqual({});
    expect(bodies).toHaveLength(1);
  });

  test("no timer armed: the dispatch is unaffected", () => {
    const { ctrl, state, cleared, bodies } = loadForDispatch();

    ctrl.eB(["SAVE", false]);

    expect(cleared).toEqual([]);
    expect(state.timers).toEqual({});
    expect(bodies).toHaveLength(1);
  });

  // After the fatal overlay (Server.responseError sets state.terminated)
  // the app has ended: isBusy is false under the overlay, so a shortcut, a
  // timer or a control calling eB on its own used to send a roundtrip for
  // the broken session anyway
  test("nothing goes out under the fatal overlay", () => {
    const { ctrl, state, bodies } = loadForDispatch();
    state.terminated = true;

    ctrl.eB(["SAVE", false]);

    expect(bodies).toHaveLength(0);
    expect(state.isBusy).toBe(false);
  });

  // A wire hand-written as eB('SAVE') used to be destructured character by
  // character: the event went out as "S", the flags read from the letters,
  // and the backend answered with nothing an app could recognise. There is
  // no event to send - say so and stop.
  test("a first argument that is no event array is logged, not sent", () => {
    const { ctrl, state, bodies } = loadForDispatch();

    ctrl.eB("SAVE");
    ctrl.eB();

    expect(bodies).toEqual([]);
    expect(state.isBusy).toBe(false);
    expect(state.errors.map((e) => e.message)).toEqual([
      'eB: the first argument must be the event array, got "SAVE"',
      "eB: the first argument must be the event array, got undefined",
    ]);
  });

  // `.eB($event)` or a control as the first argument: the guard's own
  // JSON.stringify threw on the circular graph, so the event handler died
  // with a TypeError instead of the log entry the guard exists for
  test("a circular first argument is described, the guard does not throw", () => {
    const { ctrl, state, bodies } = loadForDispatch();
    const event = { oSource: null };
    event.oSource = { event };

    expect(() => ctrl.eB(event)).not.toThrow();

    expect(bodies).toEqual([]);
    expect(state.errors.map((e) => e.message)).toEqual([
      "eB: the first argument must be the event array, got an object that is no JSON ([object Object])",
    ]);
  });

  // the drop-on-busy path returns BEFORE the cancel: the roundtrip in flight
  // still owns those timers, and clearing them here would silence a poll the
  // response is about to re-arm
  test("an event dropped by the busy guard cancels nothing", () => {
    const { ctrl, state, cleared, bodies } = loadForDispatch();
    state.timers = { START_TIMER: 7 };
    state.isBusy = true;

    ctrl.eB(["SAVE", false]);

    expect(cleared).toEqual([]);
    expect(state.timers).toEqual({ START_TIMER: 7 });
    expect(bodies).toEqual([]);
  });
});

test.describe("a MAIN display takes the standalone slots with it", () => {
  // A new main view is a new screen: POPUP and POPOVER live OUTSIDE the MAIN
  // control tree, so nothing else closes them - a dialog of the previous
  // screen would float on top of the new one. The backend relies on this and
  // sends no teardown for them next to a MAIN display.
  function loadSlots(requestSeq) {
    const destroyed = [];
    const pages = [];
    const oView = { destroy: () => {} };
    function JSONModel() {
      this.attachPropertyChange = () => {};
      this.destroy = () => {};
      this.setSizeLimit = () => {};
    }
    const ctx = specContext({
      // the shipped default - displayMain empties it on every rebuild
      oApp: {
        removeAllPages: () => {},
        insertPage: (v) => pages.push(v),
      },
    });
    ctx.server.requestSeq = requestSeq;
    const { module: SlotsModule } = loadModule("core/actions/Slots.js", {
      deps: {
        // no view in these specs names a custom control
        "z2ui5/core/CustomControls": { ensure: async () => {} },
        "z2ui5/core/Env": classEnv,
        "sap/ui/core/mvc/XMLView": { create: async () => oView },
        "sap/ui/model/json/JSONModel": JSONModel,
        "z2ui5/core/Context": contextStub(ctx),
        "z2ui5/core/Lib": {
          usesXmlTemplating: () => false,
          mapAppNamespace: (xml) => xml,
          effectiveSizeLimit: () => undefined,
          isRootModelSlot: (k) => k === "MAIN" || k === "NEST" || k === "NEST2",
          isAlive: () => true,
          logError: () => {},
        },
        "z2ui5/core/ViewSlots": {
          // the real module prefixes with the owner component; no owner here
          ownId: (_ctx, id) => id,
          fragmentIdOf: (_ctx, slot) => slot.fragmentId,
          slots: [],
          getView: () => undefined,
          getViewApp: () => undefined,
          getController: () => undefined,
          setView: () => {},
          destroy: (_ctx, key) => destroyed.push(key),
          // MAIN leaves its slot without a destroy: the old page stays up
          // while the new one is built (actions/Slots swapAlone)
          detach: (_ctx, key) => {
            destroyed.push(`${key}:detached`);
            return undefined;
          },
        },
      },
    });
    const Slots = { action: (...a) => SlotsModule.action(ctx, ...a) };
    return { Slots, destroyed, pages, oView };
  }

  test("displaying MAIN empties MAIN and destroys POPUP and POPOVER", async () => {
    const { Slots, destroyed, pages, oView } = loadSlots(1);

    await Slots.action("display", "MAIN", "<View/>", {}, 1);

    expect(destroyed).toEqual(["MAIN:detached", "POPUP", "POPOVER"]);
    // the teardown is part of the build, not something that replaced it
    expect(pages).toEqual([oView]);
  });

  test("displaying a POPUP leaves the other slots alone", async () => {
    const { Slots, destroyed } = loadSlots(1);

    // every display tears its OWN slot down first - it replaces it - but
    // only MAIN stands for a whole new screen
    await Slots.action("display", "POPUP", "<Dialog/>", {}, 1).catch(() => {});

    expect(destroyed).toEqual(["POPUP"]);
  });

  test("a superseded MAIN display tears nothing down", async () => {
    const { Slots, destroyed } = loadSlots(2);

    // a newer parallel request already claimed the screen: this build is
    // dropped before the teardown, so it cannot close a popup the newer
    // response opened
    await Slots.action("display", "MAIN", "<View/>", {}, 1);

    expect(destroyed).toEqual([]);
  });
});

test.describe("framework-created OData clients die with the MAIN view", () => {
  // A model is no aggregation, so it does NOT die with the view it sits on.
  // The framework builds OData clients in two places - the switch-mode
  // default model of a MAIN display (actions/Slots) and SET_ODATA_MODEL
  // (actions/ViewOps) - and both record theirs in ONE inventory
  // (AppState.state.odataClients) that the next MAIN rebuild empties. The
  // rebuild used to inspect the default model alone, so a NAMED
  // SET_ODATA_MODEL client survived its view and the next re-issue found
  // nothing to destroy. The two modules are loaded on one shared state
  // object here because that is the only place the leak is visible.
  function loadODataOwnership() {
    const clients = [];
    const destroyed = [];
    class ODataModel {
      constructor({ serviceUrl }) {
        this.serviceUrl = serviceUrl;
        clients.push(this);
      }
      setSizeLimit() {}
      destroy() {
        destroyed.push(this);
      }
    }
    function JSONModel() {
      this.attachPropertyChange = () => {};
      this.setSizeLimit = () => {};
      this.destroy = () => {};
    }
    function makeView(id) {
      const models = {};
      return {
        getId: () => id,
        getModel: (name) => models[name],
        setModel: (model, name) => {
          models[name] = model;
        },
        // rendered - so the page a swap replaces leaves at once
        getDomRef: () => ({ style: {} }),
        destroy: () => {},
      };
    }
    const odataCtx = specContext({
      oResponse: { OVIEWMODEL: { A: 1 }, APP: "ZCL_APP" },
      oApp: { removeAllPages: () => {}, insertPage: () => {} },
    });
    const state = odataCtx.state;
    const openSlots = { MAIN: makeView("mainView") };
    // the client is loaded on first use through Lib.requireODataModel,
    // which probes sap.ui.require( id ) - seeded here, so the stub is
    // handed back synchronously, as a loaded module would be
    const sandbox = {
      sap: {
        ui: {
          require: (id) =>
            id === "sap/ui/model/odata/v2/ODataModel" ? ODataModel : undefined,
        },
      },
    };
    const shared = {
      "z2ui5/core/Lib": {
        // no view in these specs uses XML templating (Slots.templatePreprocessors)
        usesXmlTemplating: () => false,
        mapAppNamespace: (xml) => xml,
        effectiveSizeLimit: () => undefined,
        isRootModelSlot: (k) => k === "MAIN",
        isAlive: () => true,
        isControllerAlive: () => true,
        logError: () => {},
        requireODataModel: () => Promise.resolve(ODataModel),
        // the views above are rendered: the callback runs at once
        whenRendered: (control, _owner, fn) => fn(control),
      },
      "z2ui5/core/ViewSlots": {
        // the real module prefixes with the owner component; no owner here
        ownId: (_ctx, id) => id,
        fragmentIdOf: (_ctx, slot) => slot.fragmentId,
        slots: [{ key: "MAIN", ownsModel: true }],
        getView: (_ctx, key) => openSlots[key],
        getViewApp: () => undefined,
        getController: () => undefined,
        setView: (_ctx, key, view) => (openSlots[key] = view),
        destroy: (_ctx, key) => delete openSlots[key],
        detach: (_ctx, key) => {
          const view = openSlots[key];
          delete openSlots[key];
          return view;
        },
        trackedModel: () => undefined,
      },
      "z2ui5/core/Context": contextStub(odataCtx),
    };
    const { module: SlotsModule } = loadModule("core/actions/Slots.js", {
      deps: {
        // no view in these specs names a custom control
        "z2ui5/core/CustomControls": { ensure: async () => {} },
        "z2ui5/core/Env": classEnv,
        ...shared,
        "sap/ui/core/mvc/XMLView": {
          // as UI5 does it: the `models` config lands as the DEFAULT model
          // of the new view - which is where the switch-mode OData client
          // ends up
          create: async (cfg) => {
            const view = makeView("mainView");
            if (cfg.models) view.setModel(cfg.models);
            return view;
          },
        },
        "sap/ui/core/Fragment": {},
        "sap/ui/model/json/JSONModel": JSONModel,
      },
    });
    const Slots = { action: (...a) => SlotsModule.action(odataCtx, ...a) };
    const { module: ViewOps } = loadModule("core/actions/ViewOps.js", {
      deps: shared,
      sandbox,
    });
    return {
      Slots,
      ViewOps,
      ctx: odataCtx,
      state,
      clients,
      destroyed,
      openSlots,
    };
  }

  // SET_ODATA_MODEL is async since the client loads on first use - awaited,
  // as the custom-action runner awaits it. The handler reads the context
  // off the calling controller.
  const setOData = (ViewOps, ctx, url, name) =>
    ViewOps.handlers.SET_ODATA_MODEL({ ctx }, ["SET_ODATA_MODEL", url, name]);

  test("a NAMED SET_ODATA_MODEL client is destroyed on the next MAIN rebuild", async () => {
    const { Slots, ViewOps, ctx, clients, destroyed } = loadODataOwnership();

    await setOData(ViewOps, ctx, "/sap/opu/odata/sap/ORDERS/", "orders");
    expect(clients).toHaveLength(1);

    await Slots.action("display", "MAIN", "<View/>", {}, undefined);

    expect(destroyed).toEqual([clients[0]]);
  });

  test("the switch-mode default client is destroyed on the next MAIN rebuild", async () => {
    const { Slots, clients, destroyed } = loadODataOwnership();

    await Slots.action(
      "display",
      "MAIN",
      "<View/>",
      { switchDefaultModelPath: "/sap/opu/odata/sap/MAIN/" },
      undefined,
    );
    expect(clients).toHaveLength(1);

    await Slots.action("display", "MAIN", "<View/>", {}, undefined);

    expect(destroyed).toEqual([clients[0]]);
  });

  test("a re-issue destroys the client it replaces, an app's own model never", async () => {
    const { ViewOps, ctx, state, clients, destroyed, openSlots } =
      loadODataOwnership();
    // a model the app itself put on the view is in no inventory
    const appOwned = { destroy: () => destroyed.push(appOwned) };
    openSlots.MAIN.setModel(appOwned, "app");

    await setOData(ViewOps, ctx, "/svc/one/", "orders");
    await setOData(ViewOps, ctx, "/svc/two/", "orders");
    expect(destroyed).toEqual([clients[0]]);

    await setOData(ViewOps, ctx, "/svc/three/", "app");
    expect(destroyed).toEqual([clients[0]]);
    expect(state.odataClients.size).toBe(2);
  });

  test("an UNNAMED client moves the tracked JSON model to 'http' instead of replacing it", async () => {
    // setModel( client, undefined ) took the default slot from MAIN's
    // tracked model: trackedModel found nothing, no delta went out, and the
    // next push replaced the client with a fresh JSON model
    const { ViewOps, ctx, clients, destroyed, openSlots } =
      loadODataOwnership();
    const tracked = { _z2ui5Tracked: true, destroy: () => {} };
    openSlots.MAIN.setModel(tracked, undefined);

    await setOData(ViewOps, ctx, "/svc/default/", "");

    expect(openSlots.MAIN.getModel()).toBe(clients[0]);
    expect(openSlots.MAIN.getModel("http")).toBe(tracked);
    expect(destroyed).toEqual([]);

    // a second unnamed client replaces the first, the JSON model stays put
    await setOData(ViewOps, ctx, "/svc/default2/", "");
    expect(openSlots.MAIN.getModel()).toBe(clients[1]);
    expect(openSlots.MAIN.getModel("http")).toBe(tracked);
    expect(destroyed).toEqual([clients[0]]);
  });

  test("a NAMED client leaves the default model where it is", async () => {
    const { ViewOps, ctx, openSlots } = loadODataOwnership();
    const tracked = { _z2ui5Tracked: true, destroy: () => {} };
    openSlots.MAIN.setModel(tracked, undefined);

    await setOData(ViewOps, ctx, "/svc/named/", "orders");

    expect(openSlots.MAIN.getModel()).toBe(tracked);
    expect(openSlots.MAIN.getModel("http")).toBeUndefined();
  });

  test("a component that went while the client class loaded gets no client", async () => {
    // the await of Lib.requireODataModel: a client built and recorded after
    // the teardown sat in the rebuilt state's inventory, which no teardown
    // empties any more - $metadata request, caches and queues included
    const { ViewOps, ctx, state, clients } = loadODataOwnership();
    const pending = setOData(ViewOps, ctx, "/svc/late/", "orders");
    ctx.alive = false;
    await pending;
    expect(clients).toHaveLength(0);
    expect(state.odataClients.size).toBe(0);
  });

  test("a MAIN view replaced while the client class loaded gets no client", async () => {
    const { ViewOps, ctx, clients, openSlots } = loadODataOwnership();
    const pending = setOData(ViewOps, ctx, "/svc/late/", "orders");
    openSlots.MAIN = { getModel: () => undefined, setModel: () => {} };
    await pending;
    expect(clients).toHaveLength(0);
  });
});

test.describe("eB busy guard with check_queue_last (queued last event)", () => {
  // The wire of client->_event( s_ctrl-check_queue_last ): the event array
  // carries the flag in the options object behind the name
  // (z2ui5_cl_ui5_srv_event=>get_event).
  const QUEUED = ["LIVE_CHANGE", { queueLast: true }];
  const PLAIN = ["PRESS"];

  // One harness for BOTH sides of the slot: eB (the write side - the busy
  // guard that keeps instead of drops) and _processAfterRendering (the
  // read side - the dispatch once the roundtrip landed), on the same
  // controller, with a model whose edits the dispatch has to carry.
  function loadForQueue() {
    const roundtrips = [];
    const busy = [];
    const pendingHash = [];
    const logged = [];
    const ctx = specContext();
    ctx.server.requestSeq = 1;
    const state = ctx.state;
    const values = { VALUE: "" };
    const model = {
      _z2ui5ChangedPaths: new Set(),
      getData: () => values,
      getProperty: (path) => values[path.slice(1)],
    };
    const app = { alive: true };
    // the view showing in the controller's slot - replaced or closed by a
    // response, the spec swaps it
    // `key` the slot of the controller - the slot whose owner eB asks
    const slot = { view: {}, key: "MAIN" };
    const { module: ctrl } = loadModule("controller/View1.controller.js", {
      deps: {
        "z2ui5/core/Env": classEnv,
        "sap/ui/core/mvc/Controller": { extend: (name, methods) => methods },
        "sap/m/MessageBox": {},
        "z2ui5/core/Server": {
          responseError: () => {},
          roundtrip: (_ctx, body) => roundtrips.push(body),
        },
        "z2ui5/core/Lib": withBusy({
          isDestroyed: () => false,
          isControllerAlive: (c) => app.alive && c === ctrl,
          runCallbacks: (arr) => (arr || []).forEach((f) => f()),
          logError: (m) => logged.push(m),
          cancelPendingTimers: () => {},
          // the shipped helper returns a fresh array and leaves plain data
          // alone - which is all a queued event holds
          normalizeEventArgs: (args) => args.slice(),
          // the real reader of the wire's flags, minus its log line
          eventOptions: (aEvent) => {
            const opt = aEvent?.[1];
            const set = opt !== null && typeof opt === "object" ? opt : {};
            return {
              useMainModel: Boolean(set.useMainModel),
              queueLast: Boolean(set.queueLast),
              noBusy: Boolean(set.noBusy),
              timer: Boolean(set.timer),
              app: set.app,
            };
          },
          buildDeltaFromPaths: (paths, data) => {
            const delta = {};
            for (const p of paths) delta[p.slice(1)] = data[p.slice(1)];
            return delta;
          },
          isRootModelSlot: () => true,
        }, {
          show: (delay) => busy.push(delay === 0 ? "show(0)" : "show"),
          hide: () => busy.push("hide"),
        }),
        "z2ui5/core/FrontendAction": {
          runCustom: () => {},
        },
        "z2ui5/core/actions/Slots": {
          action: () => {},
          resolveTrackedModel: () => model,
        },
        "z2ui5/core/ViewSlots": {
          keyOfController: () => slot.key,
          foreignApp,
          getView: () => slot.view,
          // the response that built the view in the slot, as its token
          // (ViewSlots.setView)
          getViewToken: () => slot.token,
          destroy: () => {},
        },
        "z2ui5/core/Router": {
          sync: () => {},
          dispatchPendingAppHash: () => pendingHash.push("delivered"),
        },
      },
      sandbox: { navigator: { onLine: true } },
    });
    ctrl.ctx = ctx;
    // typing into the bound field: the control writes the model and the
    // change tracker (actions/Slots trackChanges) records the path
    const type = (text) => {
      values.VALUE = text;
      model._z2ui5ChangedPaths.add("/VALUE");
    };
    return {
      ctrl,
      state,
      roundtrips,
      busy,
      pendingHash,
      model,
      type,
      app,
      slot,
      logged,
    };
  }

  test("an opt-in burst sends only the final value and drops a replaced view", async () => {
    const h = loadForQueue();
    const wire = ["SEARCH", { debounceMs: 15 }];
    for (let i = 0; i < 10; i++) h.ctrl.eB(wire, String(i));
    expect(h.roundtrips).toHaveLength(0);
    await expect.poll(() => h.roundtrips.length).toBe(1);
    expect(h.roundtrips[0].ARGUMENTS[1]).toBe("9");
    h.state.isBusy = false;
    h.ctrl.eB(wire, "stale");
    h.slot.view = {};
    await new Promise(resolve => setTimeout(resolve, 40));
    expect(h.roundtrips).toHaveLength(1);
    expect(h.state.debouncedEvents.size).toBe(0);
  });

  test("the sent snapshot keeps every path and its value at dispatch", () => {
    const { ctrl, model, type } = loadForQueue();
    type("first");
    model._z2ui5ChangedPaths.add("/MISSING");
    ctrl.eB(PLAIN);
    type("later");
    expect([...model._z2ui5SentValues]).toEqual([
      ["/VALUE", "first"],
      ["/MISSING", undefined],
    ]);
  });

  // An event a control fires WHILE the response in process builds its view
  // - a Storage control answering from its onAfterRendering, an
  // afterRendering an app wired - is no click on a screen being replaced.
  // Measured in Chromium before this was written: such an event reached the
  // backend on the first roundtrip (which was not busy, and whose response
  // it superseded) and was dropped on every later one.
  test.describe("an event fired while its view is being built", () => {
    // the response in process, and the slot's view built by it
    function building(h) {
      h.state.isBusy = true;
      h.state.oResponse = { ID: "D1", _processing: true, TOKEN: {} };
      h.slot.token = h.state.oResponse.TOKEN;
    }

    test("is kept, whatever its wire's flags, and raises no overlay", () => {
      const h = loadForQueue();
      building(h);

      h.ctrl.eB(PLAIN, "stored value");

      expect(h.roundtrips).toEqual([]);
      expect(h.state.aRenderEvents).toHaveLength(1);
      expect(h.state.aRenderEvents[0].args).toEqual([PLAIN, "stored value"]);
      expect(h.busy).toEqual([]);
    });

    test("a click on a view the response did not build is dropped as before", () => {
      const h = loadForQueue();
      building(h);
      // the slot still shows the view of an EARLIER response
      h.slot.token = {};

      h.ctrl.eB(PLAIN);

      expect(h.state.aRenderEvents).toEqual([]);
      expect(h.roundtrips).toEqual([]);
      expect(h.busy).toEqual(["show(0)"]);
    });

    test("outside the processing of a response nothing is kept", () => {
      const h = loadForQueue();
      building(h);
      // the request is still in flight: no response is being processed
      h.state.oResponse = { ID: "D0", TOKEN: {} };
      h.slot.token = h.state.oResponse.TOKEN;

      h.ctrl.eB(PLAIN);

      expect(h.state.aRenderEvents).toEqual([]);
    });

    test("the kept events go out one per landed roundtrip, in the order they fired", async () => {
      const h = loadForQueue();
      building(h);
      h.ctrl.eB(["FIRST"]);
      h.ctrl.eB(["SECOND"]);
      h.state.oResponse._processing = false;
      h.state.oResponse._processed = false;

      await h.ctrl._processAfterRendering(1);

      // the first one is the roundtrip in flight now, the second waits
      expect(h.roundtrips.map((b) => b.ARGUMENTS[0][0])).toEqual(["FIRST"]);
      expect(h.state.isBusy).toBe(true);
      expect(h.state.aRenderEvents).toHaveLength(1);

      h.state.oResponse = { ID: "D2" };
      await h.ctrl._processAfterRendering(1);

      expect(h.roundtrips.map((b) => b.ARGUMENTS[0][0])).toEqual([
        "FIRST",
        "SECOND",
      ]);
      expect(h.state.aRenderEvents).toEqual([]);
    });

    // The finally of _processAfterRendering clears the busy state before it
    // awaits a page transition and the follow-up actions; a click or a
    // Websocket push can start a roundtrip in that window. The kept event
    // met eB's busy guard with nothing being built any more and was dropped
    // under the overlay.
    test("a roundtrip that started meanwhile keeps them for its own end", () => {
      const h = loadForQueue();
      building(h);
      h.ctrl.eB(["KEPT"]);
      h.state.oResponse._processing = false;
      // another roundtrip is in flight already
      h.state.isBusy = true;

      h.ctrl._dispatchQueuedEvent();

      expect(h.roundtrips).toEqual([]);
      expect(h.busy).toEqual([]);
      expect(h.state.aRenderEvents).toHaveLength(1);

      // that roundtrip has landed: the event goes out now
      h.state.isBusy = false;
      h.ctrl._dispatchQueuedEvent();

      expect(h.roundtrips.map((b) => b.ARGUMENTS[0][0])).toEqual(["KEPT"]);
      expect(h.state.aRenderEvents).toEqual([]);
    });

    test("a control that fires before its view has reached the slot is kept too", () => {
      const h = loadForQueue();
      building(h);
      // XMLView.create is still building: the slot holds no view at all,
      // so this cannot be a click on a screen being replaced
      h.slot.view = undefined;
      h.slot.token = undefined;

      h.ctrl.eB(["EARLY"]);

      expect(h.state.aRenderEvents).toHaveLength(1);
    });

    test("a kept event whose view is gone by then is not sent", async () => {
      const h = loadForQueue();
      building(h);
      h.ctrl.eB(["FIRST"]);
      // a later response replaced the view the event came from
      h.slot.token = {};
      h.state.oResponse._processed = false;

      await h.ctrl._processAfterRendering(1);

      expect(h.roundtrips).toEqual([]);
      expect(h.state.aRenderEvents).toEqual([]);
    });

    test("an unbroken run of them ends at the limit - a view that fires on every build", async () => {
      const h = loadForQueue();
      building(h);
      h.ctrl.eB(["LOOP"]);
      h.state.renderEventChain = 25;
      h.state.oResponse._processed = false;

      await h.ctrl._processAfterRendering(1);

      expect(h.roundtrips).toEqual([]);
      expect(h.state.aRenderEvents).toEqual([]);
    });

    test("any other event ends the run", () => {
      const h = loadForQueue();
      h.state.renderEventChain = 7;

      h.ctrl.eB(PLAIN);

      expect(h.roundtrips).toHaveLength(1);
      expect(h.state.renderEventChain).toBe(0);
    });

    test("a response of another app drops what the leaving app's view fired", async () => {
      const h = loadForQueue();
      building(h);
      h.state.renderedApp = "Z2UI5_CL_APP_A";
      h.ctrl.eB(["FIRST"]);

      h.state.oResponse = { ID: "D2", APP: "Z2UI5_CL_APP_B" };
      await h.ctrl._processAfterRendering(1);

      expect(h.roundtrips).toEqual([]);
      expect(h.state.aRenderEvents).toEqual([]);
    });
  });

  test("a queued wire fired while busy keeps the LAST event only, and shows the indicator", () => {
    const { ctrl, state, roundtrips, busy } = loadForQueue();
    state.isBusy = true;

    ctrl.eB(QUEUED, "a");
    ctrl.eB(QUEUED, "ab");
    ctrl.eB(QUEUED, "abc");

    expect(roundtrips).toEqual([]);
    expect(state.oQueuedEvent.controller).toBe(ctrl);
    expect(state.oQueuedEvent.args).toEqual([QUEUED, "abc"]);
    // the same steady overlay a dropped click shows, once per firing
    expect(busy).toEqual(["show(0)", "show(0)", "show(0)"]);
  });

  test("a wire without the flag is dropped as before", () => {
    const { ctrl, state, roundtrips, busy } = loadForQueue();
    state.isBusy = true;

    ctrl.eB(PLAIN);

    expect(roundtrips).toEqual([]);
    expect(state.oQueuedEvent).toBeNull();
    expect(busy).toEqual(["show(0)"]);
  });

  test("the queued event is dispatched through eB once the response has landed", async () => {
    const { ctrl, state, roundtrips, pendingHash, type } = loadForQueue();

    // keystroke 1 goes out at once ...
    type("a");
    ctrl.eB(QUEUED, "a");
    expect(roundtrips).toHaveLength(1);
    expect(roundtrips[0].MODEL).toEqual({ VALUE: "a" });
    expect(state.isBusy).toBe(true);

    // ... keystrokes 2 and 3 meet the roundtrip in flight
    type("ab");
    ctrl.eB(QUEUED, "ab");
    type("abc");
    ctrl.eB(QUEUED, "abc");
    expect(roundtrips).toHaveLength(1);

    // the response lands: the winning request's clear keeps /VALUE pending,
    // because the model no longer holds the value that went out (the
    // Server side of that rule is serverRequestSeq.spec.js)
    state.oResponse = { ID: "D1", MODELPRESENT: false };
    await ctrl._processAfterRendering(1);

    // the last keystroke went out as a roundtrip of its own, carrying the
    // control's current value both as its argument and in the model delta
    expect(roundtrips).toHaveLength(2);
    expect(roundtrips[1].ARGUMENTS).toEqual([QUEUED, "abc"]);
    expect(roundtrips[1].MODEL).toEqual({ VALUE: "abc" });
    expect(state.oQueuedEvent).toBeNull();
    // one roundtrip in flight at a time: the app is busy again ...
    expect(state.isBusy).toBe(true);
    // ... and the parked hash was still offered to the router (which
    // re-parks it while busy)
    expect(pendingHash).toEqual(["delivered"]);
  });

  test("the queued event's own dispatch is not swallowed by the guard", async () => {
    const { ctrl, state, roundtrips } = loadForQueue();
    state.isBusy = true;
    ctrl.eB(QUEUED, "abc");

    state.oResponse = { ID: "D1", MODELPRESENT: false };
    await ctrl._processAfterRendering(1);

    expect(roundtrips).toHaveLength(1);
    expect(roundtrips[0].ARGUMENTS).toEqual([QUEUED, "abc"]);
  });

  test("a superseded response leaves the queued event to the newer request", async () => {
    const { ctrl, state, roundtrips } = loadForQueue();
    state.isBusy = true;
    ctrl.eB(QUEUED, "abc");

    // a newer request went out while this response's actions ran
    state.oResponse = { ID: "D1", MODELPRESENT: false };
    await ctrl._processAfterRendering(0);

    expect(roundtrips).toEqual([]);
    expect(state.oQueuedEvent.args).toEqual([QUEUED, "abc"]);
    expect(state.isBusy).toBe(true);
  });

  test("a queued event whose controller is gone is dropped, not dispatched", async () => {
    const { ctrl, state, roundtrips } = loadForQueue();
    state.isBusy = true;
    ctrl.eB(QUEUED, "abc");
    // the popup the keystroke was typed into was closed by the response
    state.oQueuedEvent.controller = { eB: () => roundtrips.push("dead") };

    state.oResponse = { ID: "D1", MODELPRESENT: false };
    await ctrl._processAfterRendering(1);

    expect(roundtrips).toEqual([]);
    expect(state.oQueuedEvent).toBeNull();
  });

  // The slot controllers outlive the popup they serve: a popup the response
  // closed still has a live controller. The VIEW the event was typed into
  // decides - closed, or replaced by another, the keystroke is dropped.
  test("a queued event whose view the response closed is dropped", async () => {
    const { ctrl, state, roundtrips, slot } = loadForQueue();
    state.isBusy = true;
    ctrl.eB(QUEUED, "abc");
    slot.view = null;

    state.oResponse = { ID: "D1", MODELPRESENT: false };
    await ctrl._processAfterRendering(1);

    expect(roundtrips).toEqual([]);
    expect(state.oQueuedEvent).toBeNull();
  });

  test("a flag written by POSITION is not read any more - the event is dropped like a click", () => {
    const { ctrl, state, roundtrips } = loadForQueue();
    state.isBusy = true;

    // the shape of protocol 2: queueLast at [4]. Read as a wire without a
    // flag (Lib.eventOptions says so in the log), so the busy guard drops it
    ctrl.eB(["LIVE_CHANGE", false, false, false, true], "abc");

    expect(roundtrips).toEqual([]);
    expect(state.oQueuedEvent).toBeNull();
  });

  // ------------------------------------------------------------------
  // check_no_busy - the same wire, with the overlay left down. What is
  // suppressed is ONLY the two BusyIndicator.show calls; the roundtrip,
  // the busy state, the guard and the queue behave exactly as above.
  // ------------------------------------------------------------------
  // the same options object - and only the flag that is set travels
  const SILENT = ["LIVE_CHANGE", { noBusy: true }];
  const SILENT_QUEUED = ["LIVE_CHANGE", { queueLast: true, noBusy: true }];

  test("a check_no_busy wire round-trips without raising the indicator", () => {
    const { ctrl, state, roundtrips, busy, type } = loadForQueue();

    type("a");
    ctrl.eB(SILENT, "a");

    // the request went out and the app IS busy - only the overlay stayed down
    expect(roundtrips).toHaveLength(1);
    expect(roundtrips[0].MODEL).toEqual({ VALUE: "a" });
    expect(state.isBusy).toBe(true);
    expect(busy).toEqual([]);
  });

  test("a check_no_busy wire that meets a roundtrip in flight shows nothing", () => {
    const { ctrl, state, busy } = loadForQueue();
    state.isBusy = true;

    // the show(0) of the busy guard is the one this flag is really about:
    // every keystroke typed during a roundtrip raised the overlay instantly
    ctrl.eB(SILENT_QUEUED, "ab");
    ctrl.eB(SILENT_QUEUED, "abc");

    expect(busy).toEqual([]);
    // suppressed, not exempted: the keystroke is still kept, last wins
    expect(state.oQueuedEvent.args).toEqual([SILENT_QUEUED, "abc"]);
  });

  test("the flag travels with the queued event - its own dispatch is silent too", async () => {
    const { ctrl, state, roundtrips, busy } = loadForQueue();
    state.isBusy = true;
    ctrl.eB(SILENT_QUEUED, "abc");

    state.oResponse = { ID: "D1", MODELPRESENT: false };
    await ctrl._processAfterRendering(1);

    expect(roundtrips).toHaveLength(1);
    expect(roundtrips[0].ARGUMENTS).toEqual([SILENT_QUEUED, "abc"]);
    // the response's own hide, and no show from the re-dispatch behind it
    expect(busy).toEqual(["hide"]);
  });

  test("a PLAIN wire dropped during a silent roundtrip still gets its overlay", () => {
    const { ctrl, busy, type } = loadForQueue();

    type("a");
    ctrl.eB(SILENT, "a");
    expect(busy).toEqual([]);

    // the flag is per WIRE, not per roundtrip: a click dropped while the
    // silent roundtrip runs needs the feedback the click always got
    ctrl.eB(PLAIN);
    expect(busy).toEqual(["show(0)"]);
  });

  // START_TIMER's tick is the other producer of noBusy: armed with its
  // optional third argument (abap_true), actions/ViewOps dispatches this
  // array, the tick's own mark next to the flag. frontendAction.spec.js
  // pins that the handler emits exactly this.
  const SILENT_TICK = ["TICK", { noBusy: true, timer: true }];
  const TICK = ["TICK", { noBusy: false, timer: true }];

  test("a no-busy START_TIMER tick round-trips without raising the indicator", () => {
    const { ctrl, state, roundtrips, busy } = loadForQueue();

    ctrl.eB(SILENT_TICK);

    // a real roundtrip, the app busy - only the overlay stayed down, and
    // the reserved [2] still switches nothing
    expect(roundtrips).toHaveLength(1);
    expect(state.isBusy).toBe(true);
    expect(busy).toEqual([]);
  });

  test("a plain START_TIMER tick raises the indicator as it always did", () => {
    const { ctrl, busy } = loadForQueue();

    ctrl.eB(TICK);

    expect(busy).toEqual(["show"]);
  });

  test("a tick says so on the wire, an event does not", () => {
    const { ctrl, state, roundtrips } = loadForQueue();

    ctrl.eB(SILENT_TICK);
    expect(roundtrips[0].TIMER).toBe(true);
    expect(state.tickInFlight).toBe(true);

    state.isBusy = false;
    ctrl.eB(PLAIN);
    expect(roundtrips[1].TIMER).toBeUndefined();
    expect(state.tickInFlight).toBe(false);
  });

  // A click that meets a tick in flight used to be dropped like a second
  // click on a busy app - but the user started no roundtrip and cannot see
  // the tick (a no-busy tick shows nothing at all): on a screen that polls
  // every two seconds, a click got lost at random. It is held back instead
  // and sent once the tick's response is applied, under the id that
  // response named.
  test.describe("a click during a tick", () => {
    test("is kept, the first one only, with the overlay of a dropped click", () => {
      const { ctrl, state, roundtrips, busy } = loadForQueue();
      ctrl.eB(SILENT_TICK);

      ctrl.eB(PLAIN, "first");
      ctrl.eB(PLAIN, "second");

      expect(roundtrips).toHaveLength(1);
      expect(state.oTickQueuedEvent.controller).toBe(ctrl);
      expect(state.oTickQueuedEvent.args).toEqual([PLAIN, "first"]);
      expect(state.oQueuedEvent).toBeNull();
      expect(busy).toEqual(["show(0)", "show(0)"]);
    });

    test("goes out once the tick's response is applied, under its id", async () => {
      const { ctrl, state, roundtrips } = loadForQueue();
      ctrl.eB(TICK);
      ctrl.eB(PLAIN, "clicked");

      state.oResponse = { ID: "D_TICK", MODELPRESENT: false };
      await ctrl._processAfterRendering(1);

      expect(roundtrips).toHaveLength(2);
      expect(roundtrips[1].ARGUMENTS).toEqual([PLAIN, "clicked"]);
      expect(roundtrips[1].ID).toBe("D_TICK");
      expect(roundtrips[1].TIMER).toBeUndefined();
      expect(state.oTickQueuedEvent).toBeNull();
      // the click is the roundtrip in flight now - not a tick
      expect(state.isBusy).toBe(true);
      expect(state.tickInFlight).toBe(false);
    });

    test("waits for a roundtrip that went out ahead of it", () => {
      const { ctrl, state, roundtrips } = loadForQueue();
      ctrl.eB(TICK);
      ctrl.eB(PLAIN, "clicked");

      // something else started a roundtrip first (an event a control
      // fired while the view was built): the click stays kept
      state.isBusy = true;
      state.tickInFlight = false;
      ctrl._dispatchQueuedEvent();
      expect(roundtrips).toHaveLength(1);
      expect(state.oTickQueuedEvent).not.toBeNull();

      state.isBusy = false;
      ctrl._dispatchQueuedEvent();
      expect(roundtrips).toHaveLength(2);
      expect(state.oTickQueuedEvent).toBeNull();
    });

    test("is dropped with its view - a popup the response closed", () => {
      const { ctrl, state, roundtrips, slot } = loadForQueue();
      ctrl.eB(TICK);
      ctrl.eB(PLAIN);

      slot.view = null;
      state.isBusy = false;
      ctrl._dispatchQueuedEvent();

      expect(roundtrips).toHaveLength(1);
      expect(state.oTickQueuedEvent).toBeNull();
    });

    test("a click during any other roundtrip is dropped as before", () => {
      const { ctrl, state, roundtrips, busy } = loadForQueue();
      ctrl.eB(PLAIN, "first");

      ctrl.eB(PLAIN, "second");

      expect(roundtrips).toHaveLength(1);
      expect(state.oTickQueuedEvent).toBeNull();
      expect(busy).toEqual(["show", "show(0)"]);
    });
  });

  // A request names no app, only the draft of the response it follows
  // (oBody.ID). While a popup app answers (nav_app_call to an app that opens
  // only a dialog) MAIN still shows the CALLER - and an event of the caller's
  // page went into the popup app's draft, which does not know it: lost. The
  // owner rule (ViewSlots.foreignApp) keeps it from going out at all.
  test.describe("an event of an app that is not the one answering", () => {
    // the caller filled MAIN, the popup app its dialog and answered last
    function popupAppAnswering() {
      const harness = loadForQueue();
      harness.state.slotApp.MAIN = "ZCL_CALLER";
      harness.state.slotApp.POPUP = "ZCL_POP";
      harness.state.oResponse = { ID: "D_POP", APP: "ZCL_POP" };
      return harness;
    }

    test("a MAIN event of the caller is not sent, and says why", () => {
      const { ctrl, state, roundtrips, logged, busy } = popupAppAnswering();

      ctrl.eB(PLAIN);

      expect(roundtrips).toEqual([]);
      expect(state.isBusy).toBe(false);
      expect(busy).toEqual([]);
      expect(logged).toEqual([
        "eB: the event 'PRESS' belongs to ZCL_CALLER, which is not the app answering (ZCL_POP) - not sent. It is the screen of an app that called the one answering now; its events work again once that app has returned",
      ]);
    });

    test("the popup app's own event, from the slot it filled, goes out", () => {
      const { ctrl, roundtrips, logged, slot } = popupAppAnswering();
      slot.key = "POPUP";

      ctrl.eB(PLAIN);

      expect(roundtrips).toHaveLength(1);
      expect(roundtrips[0].ID).toBe("D_POP");
      expect(logged).toEqual([]);
    });

    // a shortcut, a timer tick, a box's answer run on the MAIN controller
    // whatever app registered them - their event names the app
    test("a MAIN dispatch that names the app answering goes out", () => {
      const { ctrl, roundtrips } = popupAppAnswering();

      ctrl.eB(["POLL", { timer: true, app: "ZCL_POP" }]);

      expect(roundtrips).toHaveLength(1);
      expect(roundtrips[0].ID).toBe("D_POP");
    });

    test("a dispatch that names the caller is not sent, whatever slot runs it", () => {
      const { ctrl, roundtrips, slot } = popupAppAnswering();
      slot.key = "POPUP";

      ctrl.eB(["SAVE", { app: "ZCL_CALLER" }]);

      expect(roundtrips).toEqual([]);
    });

    // the backend tears POPUP / POPOVER down on every app switch; one a
    // response of another APP left open is left as it is, and its events
    // go out to the app answering - no rule read out of the class name
    // (protocol frontend check slots.app-change)
    test("a popup another app's response left open still sends its events", () => {
      const { ctrl, state, roundtrips, logged, slot } = loadForQueue();
      state.slotApp.MAIN = "ZCL_A";
      state.slotApp.POPUP = "ZCL_A";
      state.oResponse = { ID: "D_OTHER", APP: "ZCL_OTHER" };
      slot.key = "POPUP";

      ctrl.eB(PLAIN);

      expect(roundtrips).toHaveLength(1);
      expect(roundtrips[0].ID).toBe("D_OTHER");
      expect(logged).toEqual([]);
    });

    test("once the caller answers again its page is its own", () => {
      const { ctrl, state, roundtrips } = popupAppAnswering();
      state.oResponse = { ID: "D_BACK", APP: "ZCL_CALLER" };

      ctrl.eB(PLAIN);

      expect(roundtrips).toHaveLength(1);
      expect(roundtrips[0].ID).toBe("D_BACK");
    });

    // another APP answered and displayed nothing (protocol 3, conformance
    // check slots.app-change): no control on the page is its, and holding
    // every event back would leave the page dead - the click that could
    // take a stale popup down included
    test("an app answering that holds no slot holds back nothing", () => {
      const { ctrl, state, roundtrips, logged, slot } = loadForQueue();
      state.slotApp.MAIN = "ZCL_A";
      state.slotApp.POPUP = "ZCL_A";
      state.oResponse = { ID: "D_OTHER", APP: "ZCL_OTHER" };
      slot.key = "POPUP";

      ctrl.eB(PLAIN);

      expect(roundtrips).toHaveLength(1);
      expect(roundtrips[0].ID).toBe("D_OTHER");
      expect(logged).toEqual([]);
    });

    test("a nested view of the app answering goes out", () => {
      const { ctrl, state, roundtrips, slot } = loadForQueue();
      state.slotApp.MAIN = "ZCL_A";
      state.slotApp.NEST = "ZCL_A";
      state.oResponse = { ID: "D2", APP: "ZCL_A" };
      slot.key = "NEST";

      ctrl.eB(PLAIN);

      expect(roundtrips).toHaveLength(1);
    });

    test("an event kept while busy is asked again when it goes out", () => {
      const { ctrl, state, roundtrips, logged } = popupAppAnswering();
      // the caller's own response is in flight: its page, its event
      state.oResponse = { ID: "D_BACK", APP: "ZCL_CALLER" };
      ctrl.eB(PLAIN);
      expect(roundtrips).toHaveLength(1);
      // a click held back behind it (as a tick's would be)
      state.oTickQueuedEvent = {
        controller: ctrl,
        args: [PLAIN, "clicked during a tick"],
      };
      // ... but the popup app answered meanwhile
      state.oResponse = { ID: "D_POP2", APP: "ZCL_POP" };
      state.isBusy = false;
      ctrl._dispatchQueuedEvent();

      expect(roundtrips).toHaveLength(1);
      expect(state.oTickQueuedEvent).toBeNull();
      expect(logged).toHaveLength(1);
    });
  });
});

// ---------------------------------------------------------------------------
// slotById / slotValue: reaching a control in ANOTHER view slot from an event
// argument. An id is local to the view or fragment it was written in, and a
// `${...}` is a binding path, which addresses data and not controls - so
// before these two there was no way to read what a control in a dialog holds
// into the event that closes it. cs_event-image_editor_popup_close existed
// for exactly one instance of that problem and is removed with them.
// ---------------------------------------------------------------------------

test.describe("slotById (a control in a named slot)", () => {
  test("resolves in the named slot", () => {
    const editor = { id: "imageEditor" };
    const { controller, restore } = withSlotStub((slot, id) =>
      slot === "POPUP" && id === "imageEditor" ? editor : undefined,
    );
    expect(controller.slotById("POPUP", "imageEditor")).toBe(editor);
    restore();
  });

  test("the slot name is case-insensitive, like CONTROL_BY_ID and shortcuts", () => {
    const editor = { id: "imageEditor", getText: () => "t" };
    const { controller, restore } = withSlotStub((slot, id) =>
      slot === "POPUP" && id === "imageEditor" ? editor : undefined,
    );
    expect(controller.slotById("popup", "imageEditor")).toBe(editor);
    expect(controller.slotValue("Popup", "imageEditor", "getText")).toBe("t");
    restore();
  });

  test("an empty slot searches every open one, like cs_view-main", () => {
    const anywhere = { id: "x" };
    const { controller, restore } = withSlotStub(
      () => undefined,
      (id) => (id === "x" ? anywhere : null),
    );
    expect(controller.slotById("", "x")).toBe(anywhere);
    expect(controller.slotById(undefined, "x")).toBe(anywhere);
    restore();
  });

  test("a miss is null and is logged, not thrown", () => {
    const { controller, errors, restore } = withSlotStub();
    expect(controller.slotById("POPUP", "ghost")).toBe(null);
    expect(errors).toEqual(["slotById: no control 'ghost' in slot 'POPUP'"]);
    restore();
  });
});

test.describe("slotValue (the null-safe read)", () => {
  test("calls the getter and hands the value over", () => {
    const editor = { getImagePngDataURL: () => "data:image/png;base64,AAA" };
    const { controller, restore } = withSlotStub((slot, id) =>
      slot === "POPUP" && id === "imageEditor" ? editor : undefined,
    );
    expect(
      controller.slotValue("POPUP", "imageEditor", "getImagePngDataURL"),
    ).toBe("data:image/png;base64,AAA");
    restore();
  });

  // the whole reason this exists beside slotById: an argument expression is
  // evaluated while UI5 dispatches the handler, so a throw there loses the
  // EVENT - the button does nothing and the app cannot tell
  test("a closed slot is the empty string, logged, never a throw", () => {
    const { controller, errors, restore } = withSlotStub();
    expect(controller.slotValue("POPUP", "ghost", "getText")).toBe("");
    expect(errors).toEqual(["slotValue: no control 'ghost' in slot 'POPUP'"]);
    restore();
  });

  test("a method the control does not have is the empty string", () => {
    const { controller, errors, restore } = withSlotStub(() => ({}));
    expect(controller.slotValue("POPUP", "x", "getNothing")).toBe("");
    expect(errors).toEqual([
      "slotValue: 'getNothing' is not a method of control 'x'",
    ]);
    restore();
  });

  test("a getter that throws is caught, not propagated", () => {
    const { controller, errors, restore } = withSlotStub(() => ({
      getBoom() {
        throw new Error("nope");
      },
    }));
    expect(controller.slotValue("POPUP", "x", "getBoom")).toBe("");
    expect(errors).toEqual(["slotValue: 'getBoom' on 'x' failed"]);
    restore();
  });

  // No arguments alone still let an argument expression call every
  // zero-argument method of a control - destroy, close, a fireXxx - outside
  // the ControlCall whitelist. Only a getter's name is called.
  test("only a getter is called - destroy, close or a fire are not", () => {
    const calls = [];
    const { controller, errors, restore } = withSlotStub(() => ({
      destroy: () => calls.push("destroy"),
      close: () => calls.push("close"),
      firePress: () => calls.push("firePress"),
      isOpen: () => true,
      hasStyleClass: () => false,
      getText: () => "t",
    }));
    expect(controller.slotValue("POPUP", "x", "destroy")).toBe("");
    expect(controller.slotValue("POPUP", "x", "close")).toBe("");
    expect(controller.slotValue("POPUP", "x", "firePress")).toBe("");
    // "get" alone, or one that only starts like a getter, is no getter
    expect(controller.slotValue("POPUP", "x", "getter")).toBe("");
    expect(calls).toEqual([]);
    expect(errors).toHaveLength(4);
    expect(errors[0]).toContain("'destroy' is no getter");

    expect(controller.slotValue("POPUP", "x", "isOpen")).toBe(true);
    expect(controller.slotValue("POPUP", "x", "hasStyleClass")).toBe(false);
    expect(controller.slotValue("POPUP", "x", "getText")).toBe("t");
    restore();
  });

  test("undefined and null come back as the empty string, not as themselves", () => {
    const { controller, restore } = withSlotStub(() => ({
      getUndef: () => undefined,
      getNull: () => null,
      getEmpty: () => "",
      getFalse: () => false,
      getZero: () => 0,
    }));
    expect(controller.slotValue("MAIN", "x", "getUndef")).toBe("");
    expect(controller.slotValue("MAIN", "x", "getNull")).toBe("");
    expect(controller.slotValue("MAIN", "x", "getEmpty")).toBe("");
    // a falsy VALUE is still a value and must travel as itself
    expect(controller.slotValue("MAIN", "x", "getFalse")).toBe(false);
    expect(controller.slotValue("MAIN", "x", "getZero")).toBe(0);
    restore();
  });
});

// _firedWhileBuilding: an event fired while a response is in process is kept
// (replayed after the swap) only when it comes from the view that response is
// building. A rebuild of MAIN empties the slot before it builds
// (ViewSlots.detach) while the old view stays on screen: a click on that one
// must be dropped like a click on any earlier response's screen, or the second
// click of a double-click runs the event again on the new screen.
test.describe("_firedWhileBuilding (the window of a MAIN rebuild)", () => {
  function loadFor(getView) {
    const { Lib, state, ctx } = loadLib();
    const { module: ctrl } = loadModule("controller/View1.controller.js", {
      deps: {
        "z2ui5/core/Env": classEnv,
        "sap/ui/core/mvc/Controller": { extend: (name, methods) => methods },
        "z2ui5/core/Lib": withBusy(Lib),
        "z2ui5/core/ViewSlots": {
          keyOfController: () => "MAIN",
          getView: () => getView(),
          getViewToken: () => "T-OLD",
          foreignApp,
        },
      },
    });
    ctrl.ctx = ctx;
    state.oResponse = { TOKEN: "T-NEW", _processing: true };
    return { ctrl, state };
  }
  const rendered = { getDomRef: () => ({}), isDestroyed: () => false };
  const destroyed = { getDomRef: () => null, isDestroyed: () => true };

  test("an empty slot whose old view is still on screen drops the click", () => {
    const { ctrl, state } = loadFor(() => null);
    state.slotLeaving = { MAIN: rendered };
    expect(ctrl._firedWhileBuilding()).toBe(false);
  });

  test("an empty slot with no view leaving keeps the event (first response, a popup opening)", () => {
    const { ctrl, state } = loadFor(() => null);
    state.slotLeaving = {};
    expect(ctrl._firedWhileBuilding()).toBe(true);
  });

  test("a leaving view already destroyed no longer counts", () => {
    const { ctrl, state } = loadFor(() => null);
    state.slotLeaving = { MAIN: destroyed };
    expect(ctrl._firedWhileBuilding()).toBe(true);
  });

  test("a filled slot still decides by its token", () => {
    const { ctrl } = loadFor(() => rendered);
    expect(ctrl._firedWhileBuilding()).toBe(false);
  });
});
