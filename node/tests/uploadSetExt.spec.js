// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { loadLib, classEnv } = require("./loadLibModule");

// cc/UploadSetExt.js: invisible companion of a sap.m.upload.UploadSet that
// reads every added file as a base64 data URL into bindable properties.
// Under test: the register/claim lifecycle (attach exactly once via the real
// CcLib.claimOnce, unregister on exit), the file read plumbing, and the
// "log, never throw" guard around the attach calls.
function makeFileReaderStub() {
  const readers = [];
  class FakeFileReader {
    constructor() {
      readers.push(this);
    }
    readAsDataURL(file) {
      this.file = file;
    }
    finish() {
      this.result = "data:mock;base64," + this.file.name;
      this.onload();
    }
    // the browser's own failure mode for a file that is picked but cannot be
    // read (NotReadableError: moved, unmounted, permission withdrawn)
    fail() {
      this.error = new Error("NotReadableError");
      this.onerror();
    }
  }
  return { readers, FakeFileReader };
}

function load({ uploadSet } = {}) {
  const { readers, FakeFileReader } = makeFileReaderStub();
  // The real Lib and cc/lib: registerCallback/claimOnce/readFileAsDataURL are the
  // shipped ones; the shared state object is observable via the `state` loadLib returns.
  const { Lib, state } = loadLib({ FileReader: FakeFileReader });
  const errors = [];
  Lib.logError = (m) => errors.push(m);

  const { module: UploadSetExtDef } = loadModule("cc/UploadSetExt.js", {
    deps: {
      "z2ui5/core/Env": classEnv,
      "sap/ui/core/Control": { extend: (_name, def) => def },
      "z2ui5/core/Lib": Lib,
      "z2ui5/core/ViewSlots": { byIdOfOwner: () => uploadSet ?? null },
      // the control itself reads no state: Lib's hooks and afterRoundtrip
      // resolve its context (the spec's one) and answer from `state`, the
      // isBusy the multi-select spec toggles
    },
  });

  function makeInstance() {
    const inst = Object.create(UploadSetExtDef);
    // the read queue is created on the first file (CcLib.readFilesInTurn), so
    // there is nothing for the tests to set up by hand any more
    inst._props = {
      uploadSetId: "upSet",
      fileData: "",
      fileName: "",
      mediaType: "",
      fileSize: "",
      removedFileName: "",
      checkInit: false,
    };
    inst.getProperty = (k) => inst._props[k];
    inst.setProperty = (k, v) => (inst._props[k] = v);
    inst.changes = 0;
    inst.removes = 0;
    inst.fireChange = () => inst.changes++;
    inst.fireRemove = () => inst.removes++;
    inst._destroyed = false;
    inst.isDestroyed = () => inst._destroyed;
    return inst;
  }

  return { makeInstance, readers, errors, state };
}

// An UploadSet stub recording the attached handlers.
function uploadSetStub() {
  return {
    added: [],
    removed: [],
    attachAfterItemAdded(fn) {
      this.added.push(fn);
    },
    attachAfterItemRemoved(fn) {
      this.removed.push(fn);
    },
  };
}

const itemEvent = (item) => ({
  getParameter: (name) => (name === "item" ? item : null),
});

test("init registers the onAfterRendering hook, exit removes it", () => {
  const { makeInstance, state } = load();
  const inst = makeInstance();

  inst.init();
  expect(state.onAfterRendering).toHaveLength(1);

  inst.exit();
  expect(state.onAfterRendering).toHaveLength(0);
});

test("setControl claims the target exactly once", () => {
  const target = uploadSetStub();
  const { makeInstance } = load({ uploadSet: target });
  const inst = makeInstance();
  inst.init();

  // the hook fires once per roundtrip - the handlers must not stack up
  inst.setControl();
  inst.setControl();

  expect(inst._props.checkInit).toBe(true);
  expect(target.added).toHaveLength(1);
  expect(target.removed).toHaveLength(1);
});

// UploadSet's instantUpload (default true) POSTs every added file to
// uploadUrl right after afterItemAdded (1.71.82 _processNewFileObjects). An
// upload set read through this companion has no endpoint: the file went to
// "null" relative to the page for nothing and the item ended as failed.
test("the claim switches instantUpload off on a target without an endpoint", () => {
  const settings = (over) => ({
    ...uploadSetStub(),
    instant: true,
    getInstantUpload() {
      return this.instant;
    },
    setInstantUpload(v) {
      this.instant = v;
      return this;
    },
    getUploadUrl: () => null,
    getUploader: () => null,
    ...over,
  });
  const claim = (target) => {
    const { makeInstance } = load({ uploadSet: target });
    const inst = makeInstance();
    inst.init();
    inst.setControl();
    return target;
  };

  expect(claim(settings()).instant).toBe(false);
  // an app that uploads somewhere keeps doing so
  expect(claim(settings({ getUploadUrl: () => "/upload" })).instant).toBe(true);
  expect(claim(settings({ getUploader: () => ({}) })).instant).toBe(true);
});

test("an unresolved target leaves the claim open for a later render", () => {
  const { makeInstance } = load({ uploadSet: null });
  const inst = makeInstance();
  inst.init();

  inst.setControl();

  expect(inst._props.checkInit).toBe(false);
});

test("a throwing attach is logged, never thrown", () => {
  const { makeInstance, errors } = load({
    uploadSet: {
      attachAfterItemAdded() {
        throw new Error("no such event");
      },
    },
  });
  const inst = makeInstance();
  inst.init();

  inst.setControl();

  expect(errors.some((m) => m.includes("setControl: setup failed"))).toBe(true);
  // the line names the target, so a view with two companions tells them apart
  expect(errors.some((m) => m.includes("uploadSetId 'upSet'"))).toBe(true);
});

test("an item that cannot hand over its file is reported, not silently skipped", () => {
  const { makeInstance, readers, errors } = load();
  const inst = makeInstance();

  inst.onItemAdded(itemEvent({}));
  expect(readers).toHaveLength(0);
  expect(errors.some((m) => m.includes("has no getFileObject"))).toBe(true);

  // an event without an item, or an item without a file, is nothing to report
  const before = errors.length;
  inst.onItemAdded(itemEvent({ getFileObject: () => undefined }));
  expect(errors).toHaveLength(before);
});

test("an added file lands in the bindable properties and fires change", () => {
  const { makeInstance, readers } = load();
  const inst = makeInstance();
  const file = { name: "report.pdf", type: "application/pdf", size: 1234 };

  inst.onItemAdded(itemEvent({ getFileObject: () => file }));
  readers[0].finish();

  expect(inst._props.fileData).toBe("data:mock;base64,report.pdf");
  expect(inst._props.fileName).toBe("report.pdf");
  expect(inst._props.mediaType).toBe("application/pdf");
  expect(inst._props.fileSize).toBe("1234");
  expect(inst.changes).toBe(1);
});

// UploadSet adds a dropped file whatever its type: it marks the item (the
// restrictions are checked before afterItemAdded, 1.71 to 1.154), fires
// fileTypeMismatch and never uploads it - the companion read it all the same.
test("a file the upload set restricts is not read", () => {
  const { makeInstance, readers, errors } = load();
  const inst = makeInstance();
  const added = (name, restricted) =>
    inst.onItemAdded(
      itemEvent({
        getFileObject: () => ({ name, type: "", size: 1 }),
        isRestricted: () => restricted,
      }),
    );

  added("setup.exe", true);
  expect(readers).toHaveLength(0);
  expect(errors.some((m) => m.includes("'setup.exe'"))).toBe(true);

  added("report.pdf", false);
  expect(readers.map((r) => r.file.name)).toEqual(["report.pdf"]);
});

test("several files picked at once reach the backend one after the other", () => {
  const { makeInstance, readers, state } = load();
  const inst = makeInstance();
  const files = [
    { name: "a.pdf", type: "application/pdf", size: 1 },
    { name: "b.pdf", type: "application/pdf", size: 2 },
    { name: "c.pdf", type: "application/pdf", size: 3 },
  ];
  // the change starts a roundtrip: what View1.eB does synchronously
  inst.fireChange = () => {
    inst.changes++;
    state.isBusy = true;
  };

  // UploadSet fires afterItemAdded once per file, in one synchronous loop
  for (const file of files)
    inst.onItemAdded(itemEvent({ getFileObject: () => file }));

  // ONE reader at a time - the others wait in the queue
  expect(readers).toHaveLength(1);
  readers[0].finish();
  expect(inst._props.fileName).toBe("a.pdf");
  expect(inst.changes).toBe(1);
  // the roundtrip is in flight: the second file is not even read yet
  expect(readers).toHaveLength(1);

  // the roundtrip lands (View1 runs the roundtrip-end callbacks)
  state.isBusy = false;
  for (const fn of [...(state.onRoundtripEnd ?? [])]) fn();
  expect(readers).toHaveLength(2);
  readers[1].finish();
  expect(inst._props.fileName).toBe("b.pdf");
  expect(inst.changes).toBe(2);

  state.isBusy = false;
  for (const fn of [...(state.onRoundtripEnd ?? [])]) fn();
  readers[2].finish();
  expect(inst._props.fileName).toBe("c.pdf");
  expect(inst.changes).toBe(3);
  // the last roundtrip lands: the one-shot hook took itself off again
  state.isBusy = false;
  for (const fn of [...(state.onRoundtripEnd ?? [])]) fn();
  expect(state.onRoundtripEnd.filter(Boolean).length).toBe(0);

  // no roundtrip started (nothing bound to change): the next file follows
  // right away
  inst.fireChange = () => inst.changes++;
  inst.onItemAdded(itemEvent({ getFileObject: () => files[0] }));
  inst.onItemAdded(itemEvent({ getFileObject: () => files[1] }));
  readers[3].finish();
  expect(readers).toHaveLength(5);
});

test("an item without a file object is ignored", () => {
  const { makeInstance, readers } = load();
  const inst = makeInstance();

  inst.onItemAdded(itemEvent({}));
  inst.onItemAdded(itemEvent(null));

  expect(readers).toHaveLength(0);
  expect(inst.changes).toBe(0);
});

test("a read finishing after destroy writes nothing (real Lib owner guard)", () => {
  const { makeInstance, readers } = load();
  const inst = makeInstance();
  inst.onItemAdded(itemEvent({ getFileObject: () => ({ name: "late.txt" }) }));

  inst._destroyed = true;
  readers[0].finish();

  expect(inst._props.fileData).toBe("");
  expect(inst.changes).toBe(0);
});

test("a removed item reports its name and fires remove", () => {
  const { makeInstance } = load();
  const inst = makeInstance();

  inst.onItemRemoved(itemEvent({ getFileName: () => "old.txt" }));

  expect(inst._props.removedFileName).toBe("old.txt");
  expect(inst.removes).toBe(1);
});

test("a removed item without a name reports the empty string", () => {
  const { makeInstance } = load();
  const inst = makeInstance();

  inst.onItemRemoved(itemEvent(null));

  expect(inst._props.removedFileName).toBe("");
  expect(inst.removes).toBe(1);
});

// The queue is CcLib.readFilesInTurn now (cc/FileUploader uses the same one).
// A read that fails used to leave the `_reading` flag raised for good: every
// file added afterwards was queued and never read, and only rebuilding the
// view got the control going again.
test("a file the reader cannot read does not stall the ones behind it", () => {
  const { makeInstance, readers, state, errors } = load();
  const inst = makeInstance();
  const files = [
    { name: "locked.pdf", type: "application/pdf", size: 1 },
    { name: "ok.pdf", type: "application/pdf", size: 2 },
  ];
  inst.fireChange = () => {
    inst.changes++;
    state.isBusy = true;
  };

  for (const file of files)
    inst.onItemAdded(itemEvent({ getFileObject: () => file }));

  readers[0].fail();
  expect(inst.changes).toBe(0);
  expect(errors).toEqual(["UploadSetExt: FileReader failed"]);
  // no roundtrip was started, so the next file follows straight away
  expect(readers).toHaveLength(2);
  readers[1].finish();
  expect(inst._props.fileName).toBe("ok.pdf");
  expect(inst.changes).toBe(1);
});

test("a file added after a failed read is still read", () => {
  const { makeInstance, readers, errors } = load();
  const inst = makeInstance();

  inst.onItemAdded(
    itemEvent({ getFileObject: () => ({ name: "locked.pdf" }) }),
  );
  readers[0].fail();
  inst.onItemAdded(itemEvent({ getFileObject: () => ({ name: "later.pdf" }) }));
  readers[1].finish();

  expect(inst._props.fileName).toBe("later.pdf");
  expect(inst.changes).toBe(1);
  expect(errors).toEqual(["UploadSetExt: FileReader failed"]);
});

// exit() drops what is left of the selection and stops waiting for the
// roundtrip of the file that was reported last
test("exit() empties the queue and cancels the pending wait", () => {
  const { makeInstance, readers, state } = load();
  const inst = makeInstance();
  inst.init();
  inst.fireChange = () => {
    inst.changes++;
    state.isBusy = true;
  };
  const files = [
    { name: "a.pdf", type: "application/pdf", size: 1 },
    { name: "b.pdf", type: "application/pdf", size: 2 },
  ];
  for (const file of files)
    inst.onItemAdded(itemEvent({ getFileObject: () => file }));
  readers[0].finish();

  inst.exit();

  // the wait for the roundtrip is gone with the hook it registered ...
  expect(state.onAfterRendering).toHaveLength(0);
  expect(state.onRoundtripEnd ?? []).toHaveLength(0);
  // ... and the file still queued is never read
  expect(readers).toHaveLength(1);
});

// exit( ) takes both handlers back off the TARGET upload set - a companion
// destroyed while its target survives used to leave them on it for good.
test("exit() detaches the item handlers from the upload set", () => {
  const uploadSet = {
    ...uploadSetStub(),
    detachAfterItemAdded(fn) {
      this.added = this.added.filter((f) => f !== fn);
    },
    detachAfterItemRemoved(fn) {
      this.removed = this.removed.filter((f) => f !== fn);
    },
  };
  const { makeInstance } = load({ uploadSet });
  const inst = makeInstance();
  inst.init();
  inst.setControl();
  expect(uploadSet.added).toHaveLength(1);
  expect(uploadSet.removed).toHaveLength(1);

  inst.exit();

  expect(uploadSet.added).toHaveLength(0);
  expect(uploadSet.removed).toHaveLength(0);
});

// A file that finishes reading while ANOTHER roundtrip is in flight (a click,
// a timer tick) waits for it: its change event went straight into View1's
// busy guard and was dropped, and the next file overwrote the properties -
// three files picked, the middle one never reached the backend.
test("a file read during another roundtrip is delivered once it lands", async () => {
  const { makeInstance, readers, state } = load();
  const inst = makeInstance();
  inst.fireChange = () => {
    inst.changes++;
    state.isBusy = true;
  };

  inst.onItemAdded(
    itemEvent({ getFileObject: () => ({ name: "b.pdf", type: "x", size: 1 }) }),
  );
  // an unrelated roundtrip is running when the reader finishes
  state.isBusy = true;
  readers[0].finish();
  expect(inst.changes).toBe(0);

  // it lands: View1 runs the hooks and clears the flag
  for (const fn of [...(state.onRoundtripEnd ?? [])]) fn();
  state.isBusy = false;
  await new Promise((resolve) => setTimeout(resolve, 0));

  expect(inst.changes).toBe(1);
  expect(inst._props.fileName).toBe("b.pdf");
});

test("a file over the upload set's own maxFileSize is not read", () => {
  const { makeInstance, readers } = load();
  const inst = makeInstance();
  inst.init();
  inst._target = { getMaxFileSize: () => 1 };
  inst.onItemAdded(itemEvent({ getFileObject: () => ({ name: "big.bin", type: "x", size: 5 * 1024 * 1024 }) }));
  expect(readers).toHaveLength(0);
  inst.onItemAdded(itemEvent({ getFileObject: () => ({ name: "ok.bin", type: "x", size: 5 }) }));
  expect(readers).toHaveLength(1);
});
