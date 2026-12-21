// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");

// model/models.js builds the shared `device>` model every view slot carries.
// It wraps the LIVE sap.ui.Device object, which mutates itself on resize and
// rotation - but a JSONModel only notifies its bindings when told, so without
// the handlers the model builds, a {device>/resize/width} binding renders the
// width at load time and never moves again.
//
// These specs pin the two properties that makes: the handlers are attached to
// Device's own change sources, and /media/range - the one path a live
// breakpoint branch can bind, since Device.media exposes methods only - is
// seeded before the first render and rewritten on every change.

function loadModels({ range = "Desktop" } = {}) {
  const handlers = { resize: [], orientation: [], media: [] };
  const Device = {
    resize: { width: 1400, height: 900, attachHandler: (fn) => handlers.resize.push(fn) },
    orientation: { landscape: true, portrait: false, attachHandler: (fn) => handlers.orientation.push(fn) },
    system: { phone: false, tablet: false, desktop: true },
    media: {
      current: range,
      rangeSets: [],
      hasRangeSet(name) { return this.rangeSets.includes(name); },
      initRangeSet(name) { this.rangeSets.push(name); },
      getCurrentRange() { return { name: this.media_current ?? this.current }; },
      attachHandler: (fn) => handlers.media.push(fn),
    },
  };

  const set = {};
  let refreshed = 0;
  const oModel = {
    setDefaultBindingMode(mode) { this.mode = mode; },
    // as JSONModel.setProperty does it (1.71 and current): the write is
    // followed by one unforced sweep over every binding - the handler needs
    // no second one of its own
    setProperty(path, value) { set[path] = value; this.checkUpdate(false); },
    // refresh(true) on top of it used to force a change on every device>
    // binding per resize frame
    checkUpdate() { refreshed += 1; },
    refresh() { throw new Error("refresh(true) forces every device> binding"); },
  };

  const { module: models } = loadModule("model/models.js", {
    deps: {
      "sap/ui/model/json/JSONModel": function () { return oModel; },
      "sap/ui/Device": Device,
    },
  });
  return { models, Device, handlers, oModel, set, refreshed: () => refreshed };
}

test.describe("createDeviceModel", () => {
  test("stays a read-only model over the live Device object", () => {
    const { models, oModel } = loadModels();
    const m = models.createDeviceModel();
    expect(m).toBe(oModel);
    expect(oModel.mode).toBe("OneWay");
  });

  test("seeds /media/range before the first render", () => {
    const { models, set, refreshed } = loadModels({ range: "Desktop" });
    models.createDeviceModel();
    // Device.media has no bindable property, so the current range name is
    // published onto the model - and it must already be there on first paint
    expect(set["/media/range"]).toBe("Desktop");
    expect(refreshed()).toBe(1);
  });

  test("initialises the Std range set the bindings read", () => {
    const { models, Device } = loadModels();
    models.createDeviceModel();
    expect(Device.media.rangeSets).toEqual(["Std"]);
  });

  test("leaves an already initialised range set alone", () => {
    const { models, Device } = loadModels();
    // "Std" is UI5's predefined set - whoever touched Device.media first has
    // usually initialised it, and initialising it again logs "Range set Std
    // has already been initialized" into every app start
    Device.media.rangeSets.push("Std");
    models.createDeviceModel();
    expect(Device.media.rangeSets).toEqual(["Std"]);
  });

  test("refreshes on resize, rotation and a range change", () => {
    const { models, handlers, refreshed } = loadModels();
    models.createDeviceModel();
    expect(handlers.resize).toHaveLength(1);
    expect(handlers.orientation).toHaveLength(1);
    expect(handlers.media).toHaveLength(1);

    const before = refreshed();
    handlers.resize[0]();
    handlers.orientation[0]();
    handlers.media[0]();
    // three changes, three notifications - a binding that was stale before
    // this change now moves with the viewport
    expect(refreshed()).toBe(before + 3);
  });

  test("rewrites /media/range when the breakpoint changes", () => {
    const { models, Device, handlers, set } = loadModels({ range: "Desktop" });
    models.createDeviceModel();
    expect(set["/media/range"]).toBe("Desktop");

    Device.media.current = "Phone";
    handlers.resize[0]();
    expect(set["/media/range"]).toBe("Phone");
  });

  test("survives a runtime with no current range", () => {
    const { models, Device, set } = loadModels();
    Device.media.getCurrentRange = () => null;
    models.createDeviceModel();
    expect(set["/media/range"]).toBe("");
  });
});

test("destroy detaches only that model's three Device listeners across relaunches", () => {
  const listeners = new Set();
  const destroyed = [];
  function source(range) {
    return {
      attachHandler(fn, ctx, name) {
        expect(name).toBe(range);
        listeners.add({ fn, ctx, name, source: this });
      },
      detachHandler(fn, ctx, name) {
        for (const entry of listeners) {
          if (entry.source === this && entry.fn === fn && entry.ctx === ctx && entry.name === name)
            listeners.delete(entry);
        }
      },
    };
  }
  const Device = {
    resize: source(undefined),
    orientation: source(undefined),
    media: Object.assign(source("Std"), {
      hasRangeSet: () => true,
      getCurrentRange: () => ({ name: "Desktop" }),
    }),
  };
  class Model {
    updates = 0;
    setDefaultBindingMode() {}
    setProperty() { this.updates++; }
    destroy() { destroyed.push(this); }
  }
  const { module: models } = loadModule("model/models.js", {
    deps: { "sap/ui/model/json/JSONModel": Model, "sap/ui/Device": Device },
  });
  const host = models.createDeviceModel();
  for (let i = 0; i < 3; i++) {
    const guest = models.createDeviceModel();
    expect(listeners.size).toBe(6);
    guest.destroy();
    expect(destroyed[i]).toBe(guest);
    expect(listeners.size).toBe(3);
    for (const entry of listeners) entry.fn();
    expect(guest.updates).toBe(1);
  }
  expect(host.updates).toBe(10);
  host.destroy();
  expect(listeners.size).toBe(0);
  expect(destroyed).toHaveLength(4);
});
