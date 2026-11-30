// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { specContext, contextStub, bindContext } = require("./loadLibModule");

// core/actions/Slots.js - the view-slot actions, i.e. everything a
// backend response does to the five view slots. Under test here: the entry
// point `action( )` and the shape of its arguments. The options object is
// OPTIONAL on the wire (a display that needs none carries no fourth
// argument at all), and every slot has to survive that - MAIN used to be
// the only one that did, while the popover read `mOptions.openById` and the
// nested display destructured `mOptions` right away.
// `byIdBySlot`: per-slot answers of ViewSlots.byId (key -> control), for
// the lookups that depend on which slot is asked; `byId` answers every slot
// `controller`: what ViewSlots.getController answers for every slot - the
// way a windowed list's request leaves a slot's model (_z2ui5WindowSend)
function load({
  resolveById = null,
  byId = null,
  byIdBySlot = null,
  controller = null,
  // the views ViewSlots.getView answers per slot key - none unless a spec
  // fills it (the window requests ask whether their table is still there)
  openViews = {},
  // what core/CustomControls.ensure answers for a view - by default the
  // controls are simply there; a spec hands in a pending or a rejected load
  ensureControls = async () => {},
} = {}) {
  const errors = [];
  // the order in which a display asks for what the view needs and builds
  // it: "controls", "preload" (the fragment's modules, UI5 1.71), "build"
  const order = [];
  const destroyed = [];
  const setViews = [];
  const opened = [];
  // the options every XMLView.create was called with
  const created = [];
  // what ViewSlots.getController answers - a spec swaps it (setController)
  // the way an in-place restart starts over with new controllers
  let currentController = controller;

  class JSONModel {
    constructor(data) {
      this.data = data;
    }
    attachPropertyChange() {}
    setSizeLimit() {}
    setData(data) {
      this.data = data;
    }
    getData() {
      return this.data;
    }
    destroy() {}
  }
  // the one static of core/WindowModel the slots call: the real merge of
  // two window requests of one table is windowModel.spec.js's - here a
  // marker shows that it was asked, and with what
  JSONModel.keepRestart = (args, kept) => [...args, { kept }];

  const fragment = {
    destroyed: false,
    setModel(oModel) {
      fragment.model = oModel;
    },
    destroy() {
      fragment.destroyed = true;
    },
    open() {
      opened.push("POPUP");
    },
    openBy(control) {
      opened.push(control);
    },
  };

  const view = {
    destroyed: false,
    setModel() {},
    destroy() {
      view.destroyed = true;
    },
  };

  const oApp = {
    pages: [],
    removeAllPages() {
      oApp.pages = [];
    },
    insertPage(page) {
      oApp.pages.push(page);
    },
  };

  // the slots work on the component's context; the request stamp the
  // display guards compare against is ctx.server.requestSeq
  const ctx = specContext({
    oApp,
    oResponse: { APP: "ZCL_APP", OVIEWMODEL: { A: 1 } },
  });
  ctx.server.requestSeq = 7;
  const state = ctx.state;

  const { module } = loadModule("core/actions/Slots.js", {
    deps: {
      "sap/ui/core/mvc/XMLView": {
        create: (opts) => {
          order.push("build");
          created.push(opts);
          return Promise.resolve(view);
        },
      },
      "sap/ui/core/Fragment": {
        load: () => {
          order.push("build");
          return Promise.resolve(fragment);
        },
      },
      "sap/ui/model/json/JSONModel": JSONModel,
      // the framework model of a slot (actions/Slots) - a JSONModel with
      // the windowed list binding, the same stub stands in for it
      "z2ui5/core/WindowModel": JSONModel,
      "sap/ui/model/odata/v2/ODataModel": class {},
      "z2ui5/core/Context": contextStub(ctx),
      "z2ui5/core/Lib": {
        logError: (m) => errors.push(m),
        // no view in this spec uses XML templating (Slots.templatePreprocessors)
        usesXmlTemplating: () => false,
        isAlive: () => true,
        isControllerAlive: (c) => Boolean(c),
        isRootModelSlot: (key) => ["MAIN", "NEST", "NEST2"].includes(key),
        effectiveSizeLimit: () => undefined,
        whenRendered: (control, _owner, fn) => fn(control),
      },
      "z2ui5/core/Env": {
        preloadFragmentModules: async () => {
          order.push("preload");
        },
        loadViewLibraries: async () => {},
      },
      "z2ui5/core/CustomControls": {
        ensure: (c, xml) => {
          order.push("controls");
          return ensureControls(c, xml);
        },
      },
      "z2ui5/core/ViewSlots": {
        // the real module prefixes with the owner component; no owner here
        ownId: (_ctx, id) => id,
        fragmentIdOf: (_ctx, slot) => slot.fragmentId,
        slots: [
          { key: "MAIN", ownsModel: true },
          { key: "POPUP", ownsModel: true },
        ],
        destroy: (_ctx, key) => destroyed.push(key),
        // the MAIN display empties its slot without destroying (the old
        // page stays up while the new one is built); nothing is open here
        detach: () => undefined,
        setView: (_ctx, key, oView, xml) => setViews.push({ key, oView, xml }),
        getController: () => currentController,
        getView: (_ctx, key) => openViews[key] ?? null,
        getViewApp: () => undefined,
        getViewXml: () => "",
        trackedModel: () => undefined,
        resolveById: () => resolveById,
        byId: (_ctx, key) => (byIdBySlot ? byIdBySlot[key] : byId),
      },
    },
  });
  const Slots = bindContext(module, ctx, ["action", "dispatchQueuedWindows"]);

  return {
    Slots,
    ctx,
    state,
    errors,
    destroyed,
    setViews,
    opened,
    fragment,
    view,
    order,
    created,
    setController: (c) => {
      currentController = c;
    },
  };
}

test("destroy and updateModel need no options at all", () => {
  const { Slots, destroyed } = load();
  expect(Slots.action("destroy", "POPUP")).toBe(undefined);
  expect(destroyed).toEqual(["POPUP"]);
  expect(Slots.action("updateModel")).toBe(undefined);
});

test("a MAIN display without options remembers an empty set of them", async () => {
  const { Slots, state, setViews } = load();
  await Slots.action("display", "MAIN", "<mvc:View/>");

  expect(state.lastMainDisplayOptions).toEqual({});
  expect(setViews.map((entry) => entry.key)).toEqual(["MAIN"]);
});

test("a POPOVER display without options reports the missing anchor", async () => {
  // the openBy control is read OFF the options - without them this used to
  // die on a TypeError instead of the handled "anchor not found"
  const { Slots, errors, fragment } = load();
  await Slots.action("display", "POPOVER", "<Popover/>");

  expect(errors.some((m) => m.includes("openBy control"))).toBe(true);
  expect(fragment.destroyed).toBe(true);
});

test("a POPOVER display opens on the anchor the options name", async () => {
  const anchor = { id: "btn" };
  const { Slots, opened, setViews } = load({ resolveById: anchor });
  await Slots.action("display", "POPOVER", "<Popover/>", { openById: "btn" });

  expect(setViews.map((entry) => entry.key)).toEqual(["POPOVER"]);
  expect(opened).toEqual([anchor]);
});

test("a model remembers the response it was built from by its token", async () => {
  // the mark is what lets the same response's model push skip the slot it
  // just filled (updateModelIfRequired) - an identity, compared and never
  // read. It used to be the response record: the whole model and the view
  // XML, kept reachable by the popup's model for as long as the popup
  // stood, although the model binds a copy of its own
  const { Slots, state, fragment } = load();
  state.oResponse = {
    APP: "ZCL_APP",
    OVIEWMODEL: { ROWS: [1, 2, 3] },
    TOKEN: {},
  };
  await Slots.action("display", "POPUP", "<Dialog/>");

  expect(fragment.model._z2ui5BuiltFrom).toBe(state.oResponse.TOKEN);
  expect(fragment.model._z2ui5BuiltFrom).not.toBe(state.oResponse);
  expect(fragment.model.data).toEqual({ ROWS: [1, 2, 3] });
});

test("a nested display without options reports the missing parent", async () => {
  // id / methodInsert are destructured from the options
  const { Slots, errors, view } = load();
  await Slots.action("display", "NEST", "<mvc:View/>");

  expect(errors.some((m) => m.includes("parent control"))).toBe(true);
  expect(view.destroyed).toBe(true);
});

test("a superseded display is dropped before anything is torn down", () => {
  const { Slots, destroyed } = load();
  // seq 1 against Server._requestSeq 7: a newer request owns the slots
  expect(Slots.action("display", "POPUP", "<Dialog/>", {}, 1)).toBe(undefined);
  expect(destroyed).toEqual([]);
});

// An in-place restart (Component._restartApp, the error overlay's Restart)
// keeps the context and the app control, and starts over with new
// controllers. A MAIN build of the app that ended, still awaiting its
// libraries or controls, must not land over the restarted app: it is
// discarded, and it never wires the new controller to its view.
test("a MAIN build of an app restarted meanwhile is discarded", async () => {
  const oldController = { name: "old" };
  let arrive;
  const h = load({
    controller: oldController,
    ensureControls: () =>
      new Promise((resolve) => {
        arrive = resolve;
      }),
  });
  const done = h.Slots.action("display", "MAIN", "<mvc:View/>");
  await new Promise((resolve) => setImmediate(resolve));
  // the restart: new controllers, the same context and app control
  h.setController({ name: "new" });
  arrive();
  await done;
  expect(h.created.map((opts) => opts.controller)).toEqual([oldController]);
  expect(h.view.destroyed).toBe(true);
  expect(h.setViews).toEqual([]);
});

test("a MAIN build whose controller is still the slot's lands", async () => {
  const h = load({ controller: { name: "same" } });
  await h.Slots.action("display", "MAIN", "<mvc:View/>");
  expect(h.view.destroyed).toBe(false);
  expect(h.setViews.map((entry) => entry.key)).toEqual(["MAIN"]);
});

// The frontend's custom controls are a bundle of their own, loaded when a
// view names one (core/CustomControls.js). Every build waits for that load
// - a view built before its controls are registered asks the loader for
// cc/<Name>.js, and the node answers every GET with the page - and a load
// that fails fails the display: the rejection reaches the error overlay
// (View1._processAfterRendering) instead of a view without its control.
test.describe("a display waits for the custom controls its view names", () => {
  const VIEW = '<mvc:View xmlns:z2ui5="z2ui5.cc"><z2ui5:Dirty/></mvc:View>';
  const displays = [
    ["MAIN", {}],
    ["NEST", { id: "panel", methodInsert: "addContent" }],
    ["NEST2", { id: "panel", methodInsert: "addContent" }],
    ["POPUP", {}],
    ["POPOVER", { openById: "btn" }],
  ];

  for (const [slot, options] of displays) {
    test(`${slot}: asked with the view's XML, and the build starts only once they are in`, async () => {
      let arrive;
      const asked = [];
      const h = load({
        resolveById: { id: "btn" },
        byId: { addContent() {} },
        ensureControls: (ctx, xml) => {
          asked.push({ ctx, xml });
          return new Promise((resolve) => {
            arrive = resolve;
          });
        },
      });
      const done = h.Slots.action("display", slot, VIEW, options);
      await new Promise((resolve) => setImmediate(resolve));
      // the context (its endpoint is where the bundle comes from) and the
      // text the decision is taken from
      expect(asked).toEqual([{ ctx: h.ctx, xml: VIEW }]);
      expect(h.order).toEqual(["controls"]);
      expect(h.setViews).toEqual([]);
      arrive();
      await done;
      // a fragment's control modules are required (UI5 1.71) only after
      // the bundle registered them
      expect(h.order).toEqual(
        slot === "POPUP" || slot === "POPOVER"
          ? ["controls", "preload", "build"]
          : ["controls", "build"],
      );
      expect(h.setViews.map((entry) => entry.key)).toEqual([slot]);
    });

    test(`${slot}: a bundle that cannot be loaded fails the display, nothing is built`, async () => {
      const h = load({
        resolveById: { id: "btn" },
        byId: { addContent() {} },
        ensureControls: () =>
          Promise.reject(new Error("the custom controls could not be loaded")),
      });
      const failure = await h.Slots.action("display", slot, VIEW, options).then(
        () => null,
        (e) => e,
      );
      expect(failure?.message).toBe("the custom controls could not be loaded");
      expect(h.order).toEqual(["controls"]);
      expect(h.setViews).toEqual([]);
    });
  }

  test("a failed display does not block the next one", async () => {
    let fail = true;
    const h = load({
      ensureControls: () =>
        fail ? Promise.reject(new Error("offline")) : Promise.resolve(),
    });
    const failure = await h.Slots.action("display", "MAIN", VIEW).then(
      () => null,
      (e) => e,
    );
    expect(failure?.message).toBe("offline");
    fail = false;
    await h.Slots.action("display", "MAIN", VIEW);
    expect(h.setViews.map((entry) => entry.key)).toEqual(["MAIN"]);
  });
});

// Every display under a FIXED id goes through ONE serialized build chain
// (ctx.server.viewBuild, Slots.chainBuild): XMLView.create claims the main
// view id synchronously and Fragment.load({ id }) does the same for the two
// fragment slots, so two overlapping builds of a slot throw "duplicate id" -
// and that throw is the fatal overlay. The MAIN rebuild has been chained for
// long; the fragment slots ran unchained, so a Back/Forward restore that
// landed while a popup was still loading started a second Fragment.load
// under the same id next to the first.
test.describe("the fragment slots build through the serialized chain", () => {
  function defer() {
    let resolve;
    const promise = new Promise((res) => {
      resolve = res;
    });
    return { promise, resolve };
  }

  // Let the queued microtasks (the chain's .then steps) run.
  const flush = () => new Promise((r) => setTimeout(r, 0));

  function loadDeferred() {
    const destroyed = [];
    const setViews = [];
    const loads = [];
    const fragments = [];
    function fragment(name) {
      const f = {
        name,
        destroyed: false,
        setModel() {},
        destroy() {
          f.destroyed = true;
        },
        open() {},
      };
      fragments.push(f);
      return f;
    }
    // every slot model created, and whether it was freed - a discarded
    // build must take the model it created up front with it
    const models = [];
    class JSONModel {
      constructor() {
        this.destroyed = false;
        models.push(this);
      }
      attachPropertyChange() {}
      setSizeLimit() {}
      destroy() {
        this.destroyed = true;
      }
    }
    const ctx = specContext({
      oApp: {},
      oResponse: { APP: "ZCL_APP", OVIEWMODEL: {} },
    });
    ctx.server.requestSeq = 7;
    const { module } = loadModule("core/actions/Slots.js", {
      deps: {
        "sap/ui/core/mvc/XMLView": {},
        "sap/ui/core/Fragment": {
          load: () => {
            const d = defer();
            loads.push(d);
            return d.promise;
          },
        },
        "sap/ui/model/json/JSONModel": JSONModel,
        // the framework model of a slot (actions/Slots) - a JSONModel with
        // the windowed list binding, the same stub stands in for it
        "z2ui5/core/WindowModel": JSONModel,
        "z2ui5/core/Context": contextStub(ctx),
        "z2ui5/core/Lib": {
          logError: () => {},
          usesXmlTemplating: () => false,
          isAlive: () => true,
          isRootModelSlot: (key) => ["MAIN", "NEST", "NEST2"].includes(key),
          effectiveSizeLimit: () => undefined,
        },
        "z2ui5/core/Env": {
        preloadFragmentModules: async () => {},
        loadViewLibraries: async () => {},
      },
        "z2ui5/core/CustomControls": { ensure: async () => {} },
        "z2ui5/core/ViewSlots": {
          ownId: (_ctx, id) => id,
          slots: [],
          destroy: (_ctx, key) => destroyed.push(key),
          setView: (_ctx, key, oView) => setViews.push({ key, oView }),
          getController: () => null,
          getView: () => null,
          resolveById: () => null,
        },
      },
    });
    const Slots = bindContext(module, ctx, ["action", "dispatchQueuedWindows"]);
    return { Slots, ctx, destroyed, setViews, loads, fragment, flush, models };
  }

  test("a second popup display waits for the first fragment to load", async () => {
    const { Slots, destroyed, setViews, loads, fragment, flush } =
      loadDeferred();

    const p1 = Slots.action("display", "POPUP", "<Dialog/>", {}, 7);
    await flush();
    // the slot is replaced INSIDE the chain step, once the earlier builds
    // settled - never at action time
    expect(destroyed).toEqual(["POPUP"]);
    expect(loads).toHaveLength(1);

    const p2 = Slots.action("display", "POPUP", "<Dialog/>", {}, 7);
    await flush();
    // the second Fragment.load does not start while the first still holds
    // the fixed popup id
    expect(loads).toHaveLength(1);
    expect(destroyed).toEqual(["POPUP"]);

    loads[0].resolve(fragment("first"));
    await flush();
    expect(setViews.map((v) => v.oView.name)).toEqual(["first"]);
    expect(destroyed).toEqual(["POPUP", "POPUP"]);
    expect(loads).toHaveLength(2);

    loads[1].resolve(fragment("second"));
    await Promise.all([p1, p2]);
    expect(setViews.map((v) => v.oView.name)).toEqual(["first", "second"]);
  });

  test("a restore while a popup loads: the stale build is discarded, the restore's runs after it", async () => {
    const { Slots, ctx, destroyed, setViews, loads, fragment, flush, models } =
      loadDeferred();

    const p1 = Slots.action("display", "POPUP", "<Dialog/>", {}, 7);
    await flush();
    const staleModel = models[0];
    // the Back/Forward restore dispatches request 8 while the popup of
    // response 7 is still loading, and its response opens a popup too
    ctx.server.requestSeq = 8;
    const p2 = Slots.action("display", "POPUP", "<Dialog/>", {}, 8);
    await flush();
    expect(loads).toHaveLength(1);

    const stale = fragment("stale");
    loads[0].resolve(stale);
    await flush();
    // the superseded fragment never reaches the slot - and the model built
    // for it up front goes with it ...
    expect(stale.destroyed).toBe(true);
    expect(staleModel.destroyed).toBe(true);
    expect(setViews).toEqual([]);
    // ... and only then does the restore's build claim the id
    expect(loads).toHaveLength(2);
    loads[1].resolve(fragment("restored"));
    await Promise.all([p1, p2]);
    expect(setViews.map((v) => v.oView.name)).toEqual(["restored"]);
    expect(destroyed).toEqual(["POPUP", "POPUP"]);
    // the restore's own model stays with its fragment
    expect(models.filter((m) => !m.destroyed)).toHaveLength(1);
  });

  test("a popover display is chained the same way", async () => {
    const { Slots, destroyed, loads, flush } = loadDeferred();
    const p1 = Slots.action("display", "POPUP", "<Dialog/>", {}, 7);
    const p2 = Slots.action("display", "POPOVER", "<Popover/>", {}, 7);
    await flush();
    expect(destroyed).toEqual(["POPUP"]);
    expect(loads).toHaveLength(1);
    loads[0].resolve({ setModel() {}, destroy() {}, open() {} });
    await flush();
    expect(destroyed).toEqual(["POPUP", "POPOVER"]);
    expect(loads).toHaveLength(2);
    // the popover's anchor is not resolvable here - a handled miss, and the
    // chain stays usable for the next build either way
    loads[1].resolve({ setModel() {}, destroy() {}, openBy() {} });
    await Promise.all([p1, p2]);
  });
});

// The nested display hands the built view to a parent control by the two
// method names the app chose (methodDestroy, methodInsert). Both are calls
// into an app's control by name, and both are guarded on their own: a
// failing teardown is logged and the insert still runs, a failing insert
// is logged and the view is released - and never a slot entry for a view
// that is not in the tree.
test("NEST2 finds a parent control inside the first nested view", async () => {
  // nest2_view_display( id = <a control of NEST> ): the nested view has no
  // id of its own, so the MAIN view's byId never resolves its controls
  const calls = [];
  const oParent = { addItem: (v) => calls.push(v) };
  const { Slots, errors, setViews, view } = load({
    byIdBySlot: { NEST: oParent },
  });

  await Slots.action("display", "NEST2", "<mvc:View/>", {
    id: "inNest",
    methodInsert: "addItem",
  });

  expect(errors).toEqual([]);
  expect(calls).toEqual([view]);
  expect(setViews.map((entry) => entry.key)).toEqual(["NEST2"]);
});

test.describe("displayNestedView: the parent's destroy and insert methods", () => {
  function parent({ destroyThrows = false, insertThrows = false } = {}) {
    const calls = [];
    return {
      calls,
      destroyItems() {
        calls.push("destroyItems");
        if (destroyThrows) throw new Error("destroy boom");
      },
      addItem(view) {
        calls.push(["addItem", view]);
        if (insertThrows) throw new Error("insert boom");
      },
    };
  }

  test("a throwing methodDestroy is logged and the insert still runs", async () => {
    const oParent = parent({ destroyThrows: true });
    const { Slots, errors, setViews, view } = load({ byId: oParent });

    await Slots.action("display", "NEST", "<mvc:View/>", {
      id: "cont",
      methodDestroy: "destroyItems",
      methodInsert: "addItem",
    });

    expect(oParent.calls).toEqual(["destroyItems", ["addItem", view]]);
    expect(
      errors.some((m) => m.includes("parent destroy method 'destroyItems' failed")),
    ).toBe(true);
    expect(setViews.map((entry) => entry.key)).toEqual(["NEST"]);
    expect(view.destroyed).toBe(false);
  });

  test("a throwing methodInsert is logged and the view is released", async () => {
    const oParent = parent({ insertThrows: true });
    const { Slots, errors, setViews, view } = load({ byId: oParent });

    await Slots.action("display", "NEST2", "<mvc:View/>", {
      id: "cont",
      methodDestroy: "destroyItems",
      methodInsert: "addItem",
    });

    expect(oParent.calls).toEqual(["destroyItems", ["addItem", view]]);
    expect(errors.some((m) => m.includes("parent insert method failed"))).toBe(
      true,
    );
    expect(setViews).toEqual([]);
    expect(view.destroyed).toBe(true);
  });

  test("an empty methodDestroy is not called at all", async () => {
    // an empty value used to reach oParent[""]( ) and throw on every render
    const oParent = parent();
    const { Slots, errors, setViews } = load({ byId: oParent });

    await Slots.action("display", "NEST", "<mvc:View/>", {
      id: "cont",
      methodDestroy: "",
      methodInsert: "addItem",
    });

    expect(oParent.calls.map((c) => (Array.isArray(c) ? c[0] : c))).toEqual([
      "addItem",
    ]);
    expect(errors).toEqual([]);
    expect(setViews.map((entry) => entry.key)).toEqual(["NEST"]);
  });
});

test.describe("a slot's model sends the window requests of its tables", () => {
  // the request's own flag - a window request never shows the overlay
  const EVENT = [undefined, { noBusy: true }];

  async function popupModel() {
    const sent = [];
    const controller = { eB: (...args) => sent.push(args) };
    const openViews = {};
    const loaded = load({ controller, openViews });
    await loaded.Slots.action("display", "POPUP", "<core:FragmentDefinition/>");
    const model = loaded.fragment.model;
    // the popup is open, and its model is the slot's
    openViews.POPUP = { getModel: () => model };
    return { ...loaded, controller, sent, model, openViews };
  }

  test("through the eB of the slot while the app is idle", async () => {
    const { model, sent, state } = await popupModel();
    model._z2ui5WindowSend(["/MT_ROWS", "100"], true);
    expect(sent).toEqual([[EVENT, "/MT_ROWS", "100"]]);
    expect(state.oQueuedWindow).toBeNull();
  });

  test("kept behind a running roundtrip, and sent once the app is idle", async () => {
    const { Slots, model, sent, state } = await popupModel();
    state.isBusy = true;

    model._z2ui5WindowSend(["/MT_ROWS", "100"], true);

    expect(sent).toEqual([]);
    expect(Object.keys(state.oQueuedWindow)).toEqual(["/MT_ROWS"]);

    // still busy: nothing goes out
    Slots.dispatchQueuedWindows();
    expect(sent).toEqual([]);

    state.isBusy = false;
    Slots.dispatchQueuedWindows();
    expect(sent).toEqual([[EVENT, "/MT_ROWS", "100"]]);
    expect(state.oQueuedWindow).toBeNull();
  });

  // Three windowed lists on one page, all asking for their rows while a
  // response renders (the window e2e): with ONE place for every table the
  // last list's request was the only one kept.
  test("the requests of two tables do not overwrite each other - one roundtrip each", async () => {
    const { Slots, model, sent, state, controller } = await popupModel();
    state.isBusy = true;
    model._z2ui5WindowSend(["/MT_ROWS", "100"], true);
    model._z2ui5WindowSend(["/MT_LIST", "20"], true);
    expect(Object.keys(state.oQueuedWindow)).toEqual(["/MT_ROWS", "/MT_LIST"]);

    // the first one is the roundtrip, the second waits for its end
    state.isBusy = false;
    controller.eB = (...args) => {
      sent.push(args);
      state.isBusy = true;
    };
    Slots.dispatchQueuedWindows();
    expect(sent).toEqual([[EVENT, "/MT_ROWS", "100"]]);
    expect(Object.keys(state.oQueuedWindow)).toEqual(["/MT_LIST"]);

    state.isBusy = false;
    Slots.dispatchQueuedWindows();
    expect(sent).toEqual([
      [EVENT, "/MT_ROWS", "100"],
      [EVENT, "/MT_LIST", "20"],
    ]);
    expect(state.oQueuedWindow).toBeNull();
  });

  test("a request waiting for the same table is weighed against the new one", async () => {
    const { model, state } = await popupModel();
    // sort( ) came while a roundtrip ran, then a request for more rows
    state.isBusy = true;
    model._z2ui5WindowSend(["/MT_ROWS", "50", "[SORT]"], true);
    model._z2ui5WindowSend(["/MT_ROWS", "100"], true);
    // what stays is WindowModel.keepRestart's answer (stubbed: both)
    expect(state.oQueuedWindow["/MT_ROWS"].args).toEqual([
      "/MT_ROWS",
      "100",
      { kept: ["/MT_ROWS", "50", "[SORT]"] },
    ]);
  });

  test("a request whose table is gone by then is dropped", async () => {
    const { Slots, model, sent, state, openViews } = await popupModel();
    state.isBusy = true;
    model._z2ui5WindowSend(["/MT_ROWS", "100"], true);

    // the response closed the popup - or put another model into the slot
    openViews.POPUP = { getModel: () => ({}) };
    state.isBusy = false;
    Slots.dispatchQueuedWindows();

    expect(sent).toEqual([]);
    expect(state.oQueuedWindow).toBeNull();
  });
});
