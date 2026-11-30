// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { loadLib, classEnv } = require("./loadLibModule");

// cc/CameraSelector.js: a ComboBox pre-filled with the device's cameras.
// The contract under test:
//   - init() is a UI5 lifecycle listener and must not be async (AGENTS.md
//     rule 10) - it kicks off _loadCameras separately and stays sync.
//   - "log, never throw": a missing/rejecting mediaDevices API is logged
//     via Lib.logError, never surfaced or thrown.
//   - destroyed-guard: the control may be destroyed during the await; no
//     item may be added afterwards.
function load({ mediaDevices } = {}) {
  const errors = [];
  // The real Lib so isDestroyed is the shipped one; only logError is
  // replaced to capture the messages.
  const Lib = { ...loadLib().Lib, logError: (m) => errors.push(m) };

  // Base ComboBox stub: the control chains ComboBox.prototype.init.
  function ComboBoxBase() {}
  ComboBoxBase.prototype.init = function () {
    this.baseInitCalls = (this.baseInitCalls || 0) + 1;
  };
  ComboBoxBase.extend = (_name, def) => {
    function Ctrl() {}
    Ctrl.prototype = Object.create(ComboBoxBase.prototype);
    Object.assign(Ctrl.prototype, def);
    return Ctrl;
  };
  // the settings object of a real Item parses its strings as binding
  // syntax; `parsed` records whether anything came in that way
  class Item {
    constructor(settings) {
      this.key = settings?.key;
      this.text = settings?.text;
      this.parsed = settings !== undefined;
    }
    setKey(key) {
      this.key = key;
    }
    setText(text) {
      this.text = text;
    }
    getKey() {
      return this.key;
    }
    getText() {
      return this.text;
    }
  }

  const { module: CameraSelector } = loadModule("cc/CameraSelector.js", {
    deps: {
      "z2ui5/core/Env": classEnv,
      "sap/m/ComboBox": ComboBoxBase,
      "sap/ui/core/Item": Item,
      "sap/m/ComboBoxRenderer": {},
      "z2ui5/core/Lib": Lib,
    },
    sandbox: { navigator: { mediaDevices } },
  });

  function makeInstance() {
    const inst = new CameraSelector();
    inst.items = [];
    inst.addItem = (item) => inst.items.push(item);
    inst.getItems = () => inst.items;
    inst.destroyCalls = 0;
    inst.destroyItems = () => {
      inst.destroyCalls++;
      inst.items = [];
    };
    inst.selectedKey = "";
    inst.getSelectedKey = () => inst.selectedKey;
    inst.setSelectedKey = (key) => (inst.selectedKey = key);
    // ComboBoxBase.loadItems sets the flag and fires loadItems; only
    // onItemsLoaded clears it again
    inst.bProcessingLoadItemsEvent = false;
    inst.itemsLoadedCalls = 0;
    inst.onItemsLoaded = () => {
      inst.itemsLoadedCalls++;
      inst.bProcessingLoadItemsEvent = false;
    };
    inst.loadItemsHandlers = [];
    inst.attachLoadItems = (fn) => inst.loadItemsHandlers.push(fn);
    inst._destroyed = false;
    inst.isDestroyed = () => inst._destroyed;
    return inst;
  }

  return { makeInstance, errors };
}

const tick = () => new Promise((resolve) => setTimeout(resolve, 0));

test("init chains the base init synchronously and fills only video inputs", async () => {
  const { makeInstance } = load({
    mediaDevices: {
      enumerateDevices: async () => [
        { kind: "audioinput", deviceId: "mic1", label: "Microphone" },
        { kind: "videoinput", deviceId: "cam1", label: "Front Camera" },
        { kind: "videoinput", deviceId: "cam2", label: "Back Camera" },
      ],
    },
  });
  const inst = makeInstance();

  // must not return a value (an async init would return a Promise, which
  // UI5 2.x _enforceNoReturnValue treats as FUTURE FATAL)
  expect(inst.init()).toBeUndefined();
  expect(inst.baseInitCalls).toBe(1);

  await tick();
  expect(inst.items.map((i) => ({ key: i.key, text: i.text }))).toEqual([
    { key: "cam1", text: "Front Camera" },
    { key: "cam2", text: "Back Camera" },
  ]);
});

test("a missing mediaDevices API is a silent no-op", async () => {
  const { makeInstance, errors } = load({ mediaDevices: undefined });
  const inst = makeInstance();

  inst.init();
  await tick();

  expect(inst.items).toHaveLength(0);
  expect(errors).toHaveLength(0);
});

test("a rejecting enumerateDevices is logged, never thrown", async () => {
  const { makeInstance, errors } = load({
    mediaDevices: {
      enumerateDevices: async () => {
        throw new Error("not allowed");
      },
    },
  });
  const inst = makeInstance();

  inst.init();
  await tick();

  expect(inst.items).toHaveLength(0);
  expect(errors.some((m) => m.includes("enumerateDevices failed"))).toBe(true);
});

test("no items are added when the control was destroyed during the await", async () => {
  let resolveDevices;
  const { makeInstance } = load({
    mediaDevices: {
      enumerateDevices: () =>
        new Promise((resolve) => (resolveDevices = resolve)),
    },
  });
  const inst = makeInstance();
  inst.init();

  // torn down while enumerateDevices was still pending
  inst._destroyed = true;
  resolveDevices([{ kind: "videoinput", deviceId: "cam1", label: "Cam" }]);
  await tick();

  expect(inst.items).toHaveLength(0);
});

test("an empty or undefined device list adds nothing", async () => {
  const { makeInstance, errors } = load({
    mediaDevices: { enumerateDevices: async () => undefined },
  });
  const inst = makeInstance();

  inst.init();
  await tick();

  expect(inst.items).toHaveLength(0);
  expect(errors).toHaveLength(0);
});

// Before the permission a browser lists each camera with an empty id and
// label; granting it fires no devicechange in Chromium. Read once, the list
// kept one blank entry - it is read again when the dropdown opens.
test("cameras listed before the permission are skipped, and the list is re-read on open", async () => {
  let devices = [{ kind: "videoinput", deviceId: "", label: "" }];
  const { makeInstance } = load({
    mediaDevices: { enumerateDevices: async () => devices },
  });
  const inst = makeInstance();
  inst.init();
  await tick();
  expect(inst.items).toHaveLength(0);

  // the permission was granted meanwhile (CameraPicture's getUserMedia)
  devices = [{ kind: "videoinput", deviceId: "cam1", label: "Cam {front}" }];
  for (const fn of inst.loadItemsHandlers) fn();
  await tick();
  expect(inst.items.map((i) => [i.key, i.text, i.parsed])).toEqual([
    ["cam1", "Cam {front}", false],
  ]);
});

// addItem does not answer the loadItems event the way insertItem does: the
// ComboBoxBase kept bProcessingLoadItemsEvent set for good, so loadItems
// never fired again, its queued callbacks never ran and the busy indicator
// stuck. Every read that answers a loadItems hands it back.
test("a loadItems event is answered with onItemsLoaded, whatever the read found", async () => {
  let devices = [{ kind: "videoinput", deviceId: "", label: "" }];
  let fail = false;
  const { makeInstance } = load({
    mediaDevices: {
      enumerateDevices: async () => {
        if (fail) throw new Error("not allowed");
        return devices;
      },
    },
  });
  const inst = makeInstance();
  inst.init();
  await tick();
  // init's read answered no loadItems event - nothing to hand back
  expect(inst.itemsLoadedCalls).toBe(0);

  // the dropdown opens: ComboBoxBase sets the flag and fires loadItems
  inst.bProcessingLoadItemsEvent = true;
  for (const fn of inst.loadItemsHandlers) fn();
  await tick();
  expect(inst.items).toHaveLength(0);
  expect(inst.bProcessingLoadItemsEvent).toBe(false);
  expect(inst.itemsLoadedCalls).toBe(1);

  // so the next open fires loadItems again and finds the granted camera
  devices = [{ kind: "videoinput", deviceId: "cam1", label: "Cam" }];
  inst.bProcessingLoadItemsEvent = true;
  for (const fn of inst.loadItemsHandlers) fn();
  await tick();
  expect(inst.items.map((i) => i.key)).toEqual(["cam1"]);
  expect(inst.itemsLoadedCalls).toBe(2);

  // a failing read answers it too
  fail = true;
  inst.bProcessingLoadItemsEvent = true;
  for (const fn of inst.loadItemsHandlers) fn();
  await tick();
  expect(inst.bProcessingLoadItemsEvent).toBe(false);
  expect(inst.itemsLoadedCalls).toBe(3);
});

test("a destroyed control does not answer the loadItems event", async () => {
  let resolveDevices;
  const { makeInstance } = load({
    mediaDevices: {
      enumerateDevices: () =>
        new Promise((resolve) => (resolveDevices = resolve)),
    },
  });
  const inst = makeInstance();
  inst.bProcessingLoadItemsEvent = true;
  inst.init();
  inst._destroyed = true;
  resolveDevices([{ kind: "videoinput", deviceId: "cam1", label: "Cam" }]);
  await tick();
  expect(inst.itemsLoadedCalls).toBe(0);
});

// Every open reads the list again; an unchanged list must not destroy the
// items (which clears the selected key) and build the same ones again.
test("an unchanged camera list keeps its items; a changed one is rebuilt with the selection kept", async () => {
  let devices = [
    { kind: "videoinput", deviceId: "cam1", label: "Front" },
    { kind: "videoinput", deviceId: "cam2", label: "Back" },
  ];
  const { makeInstance } = load({
    mediaDevices: { enumerateDevices: async () => devices },
  });
  const inst = makeInstance();
  inst.init();
  await tick();
  expect(inst.destroyCalls).toBe(1);
  const first = inst.items;
  inst.selectedKey = "cam2";

  for (const fn of inst.loadItemsHandlers) fn();
  await tick();
  expect(inst.destroyCalls).toBe(1);
  expect(inst.items).toBe(first);
  expect(inst.selectedKey).toBe("cam2");

  // a label that changes (e.g. after the permission) counts as a change
  devices = [
    { kind: "videoinput", deviceId: "cam1", label: "Front" },
    { kind: "videoinput", deviceId: "cam2", label: "Back (USB)" },
    { kind: "videoinput", deviceId: "cam3", label: "" },
  ];
  for (const fn of inst.loadItemsHandlers) fn();
  await tick();
  expect(inst.destroyCalls).toBe(2);
  expect(inst.items.map((i) => [i.key, i.text])).toEqual([
    ["cam1", "Front"],
    ["cam2", "Back (USB)"],
    ["cam3", "cam3"],
  ]);
  expect(inst.selectedKey).toBe("cam2");
});
