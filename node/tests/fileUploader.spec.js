// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { loadLib, classEnv } = require("./loadLibModule");

// cc/FileUploader.js: wraps sap.ui.unified.FileUploader plus an optional
// Upload button; the chosen file is read as a base64 data URL into `value`
// and handed to the backend via the `upload` event. Under test: the two
// modes (button vs. direct upload), the pending-file plumbing through the
// real CcLib.readFileAsDataURL, and the destroyed-guard of that read.

// FileReader stub for the REAL CcLib.readFileAsDataURL: records instances so
// a spec can finish the read by hand (or never, for the destroy case).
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

function load() {
  const { readers, FakeFileReader } = makeFileReaderStub();
  // The real Lib (readFileAsDataURL, isDestroyed) with the FileReader global
  // stubbed inside Lib's own module sandbox.
  const { Lib, state } = loadLib({ FileReader: FakeFileReader });

  class Button {
    constructor(settings) {
      this.settings = settings;
      this.enabled = settings.enabled;
      this.text = settings.text;
      this.destroyed = false;
    }
    setEnabled(v) {
      this.enabled = v;
    }
    setText(v) {
      this.text = v;
    }
    destroy() {
      this.destroyed = true;
    }
  }
  class InnerUploader {
    constructor(settings) {
      this.settings = settings;
    }
    getProperty(name) {
      return this.settings[name];
    }
  }
  // The per-render property sync (_syncControls) pushes every value through
  // the UI5 setters; the stub routes them back into `settings`.
  for (const name of [
    "tooltip",
    "icon",
    "iconOnly",
    "buttonOnly",
    "buttonText",
    "style",
    "fileType",
    "visible",
    "multiple",
    "enabled",
    "value",
    "placeholder",
    "maximumFileSize",
  ]) {
    const setter = `set${name[0].toUpperCase()}${name.slice(1)}`;
    InnerUploader.prototype[setter] = function (v) {
      this.settings[name] = v;
    };
  }
  class HBox {
    constructor() {
      this.items = [];
      this.destroyed = false;
    }
    addItem(item) {
      this.items.push(item);
      return this;
    }
    destroy() {
      this.destroyed = true;
    }
  }

  const { module: FileUploaderDef } = loadModule("cc/FileUploader.js", {
    deps: {
      "z2ui5/core/Env": classEnv,
      "sap/ui/core/Control": { extend: (_name, def) => def },
      "sap/m/Button": Button,
      "sap/ui/unified/FileUploader": InnerUploader,
      "sap/m/HBox": HBox,
      "z2ui5/core/Lib": Lib,
    },
  });

  function makeInstance(props = {}) {
    const inst = Object.create(FileUploaderDef);
    inst._props = {
      value: "",
      path: "",
      fileType: "",
      placeholder: "",
      buttonText: "",
      style: "",
      uploadButtonText: "Upload",
      enabled: true,
      icon: "sap-icon://browse-folder",
      iconOnly: false,
      buttonOnly: false,
      multiple: false,
      visible: true,
      checkDirectUpload: false,
      maximumFileSize: 0,
      ...props,
    };
    inst.getProperty = (k) => inst._props[k];
    // records whether a write suppressed the re-render (third argument)
    inst._quiet = {};
    inst.setProperty = (k, v, quiet) => {
      inst._quiet[k] = quiet === true;
      return (inst._props[k] = v);
    };
    inst.setAggregation = (k, v) => {
      inst[k] = v;
      v.parent = inst;
    };
    // the tooltip is NOT a property of this control: it is the aggregation
    // every Element carries, read through the inherited string accessor
    inst._tooltip = props.tooltip ?? "";
    inst.getTooltip_AsString = () => inst._tooltip;
    inst.uploads = 0;
    inst.fireUpload = () => inst.uploads++;
    inst._destroyed = false;
    inst.isDestroyed = () => inst._destroyed;
    return inst;
  }

  const render = (inst) =>
    FileUploaderDef.renderer.render({ openStart() {}, openEnd() {}, renderControl() {}, close() {} }, inst);

  // A change/uploadComplete event as the inner FileUploader fires it.
  const changeEvent = (uploader, file) => ({
    getParameter: (name) => (name === "files" ? (file ? [file] : []) : null),
    getSource: () => uploader,
  });

  return {
    FileUploaderDef,
    makeInstance,
    render,
    changeEvent,
    readers,
    state,
  };
}

test("button mode renders uploader + Upload button, disabled while no file", () => {
  const { makeInstance, render } = load();
  const inst = makeInstance();

  render(inst);

  expect(inst._oHBox.items).toEqual([inst.oFileUploader, inst.oUploadButton]);
  expect(inst._content).toBe(inst._oHBox);
  expect(inst._oHBox.parent).toBe(inst);
  expect(inst.oFileUploader.settings.uploadOnChange).toBe(false);
  expect(inst.oUploadButton.enabled).toBe(false);
});

// A string in a UI5 settings object is read as binding syntax: an
// uploadButtonText with braces became a binding (and an unbalanced { threw
// out of the Button constructor). The text goes through the setter only.
test("the upload button text is set through the setter, never as a setting", () => {
  const { makeInstance, render } = load();
  const inst = makeInstance({ uploadButtonText: "Upload {file} \\ now" });

  render(inst);

  expect(inst.oUploadButton.settings).not.toHaveProperty("text");
  expect(inst.oUploadButton.text).toBe("Upload {file} \\ now");
});

test("renderer supplies its own DOM root for property invalidation", () => {
  const { makeInstance, FileUploaderDef } = load();
  const inst = makeInstance();
  const calls = [];
  FileUploaderDef.renderer.render({
    openStart: (tag, control) => calls.push(["openStart", tag, control]),
    openEnd: () => calls.push(["openEnd"]),
    renderControl: (control) => calls.push(["renderControl", control]),
    close: (tag) => calls.push(["close", tag]),
  }, inst);
  expect(calls).toEqual([
    ["openStart", "div", inst],
    ["openEnd"],
    ["renderControl", inst._content],
    ["close", "div"],
  ]);
});

test("selecting a file stores the path and enables the Upload button", () => {
  const { makeInstance, render, changeEvent } = load();
  const inst = makeInstance();
  render(inst);

  inst.oFileUploader.settings.value = "photo.png";
  inst.oFileUploader.settings.change(
    changeEvent(inst.oFileUploader, { name: "photo.png" }),
  );

  expect(inst._props.path).toBe("photo.png");
  expect(inst.oUploadButton.enabled).toBe(true);
});

test("clearing the selection disables the Upload button again", () => {
  const { makeInstance, render, changeEvent } = load();
  const inst = makeInstance();
  render(inst);

  inst.oFileUploader.settings.value = "";
  inst.oFileUploader.settings.change(changeEvent(inst.oFileUploader, null));

  expect(inst.oUploadButton.enabled).toBe(false);
});

test("pressing Upload reads the pending file and fires upload with the data URL", () => {
  const { makeInstance, render, changeEvent, readers } = load();
  const inst = makeInstance();
  render(inst);

  inst.oFileUploader.settings.value = "doc.txt";
  inst.oFileUploader.settings.change(
    changeEvent(inst.oFileUploader, { name: "doc.txt" }),
  );
  inst.oUploadButton.settings.press();
  readers[0].finish();

  expect(inst._props.value).toBe("data:mock;base64,doc.txt");
  expect(inst.uploads).toBe(1);
  // the renderer draws nothing from `value`: written without invalidating
  expect(inst._quiet.value).toBe(true);
});

test("with multiple, every selected file is read - one after the other", () => {
  const { makeInstance, render, readers, state } = load();
  const inst = makeInstance({ multiple: true });
  render(inst);
  const files = [{ name: "a.txt" }, { name: "b.txt" }, { name: "c.txt" }];
  // the upload event starts a roundtrip - what View1.eB does synchronously
  inst.fireUpload = () => {
    inst.uploads++;
    state.isBusy = true;
  };

  inst.oFileUploader.settings.value = "a.txt";
  inst.oFileUploader.settings.change({
    getParameter: (name) => (name === "files" ? files : null),
    getSource: () => inst.oFileUploader,
  });
  inst.oUploadButton.settings.press();

  // only files[0] was ever read before; now the rest wait in the queue
  expect(readers).toHaveLength(1);
  readers[0].finish();
  expect(inst._props.value).toBe("data:mock;base64,a.txt");
  expect(inst.uploads).toBe(1);
  expect(readers).toHaveLength(1);

  // the roundtrip lands: the next file follows
  state.isBusy = false;
  for (const fn of [...(state.onRoundtripEnd ?? [])]) fn();
  readers[1].finish();
  expect(inst._props.value).toBe("data:mock;base64,b.txt");
  state.isBusy = false;
  for (const fn of [...(state.onRoundtripEnd ?? [])]) fn();
  readers[2].finish();
  expect(inst._props.value).toBe("data:mock;base64,c.txt");
  expect(inst.uploads).toBe(3);
});

// Direct upload used to set the inner control's uploadOnChange, which with
// no uploadUrl POSTed every selected file to the PAGE's URL and read it only
// on that request's uploadComplete. The inner control uploads nothing now:
// the selection is read on change, as the button would read it.
test("direct-upload mode renders no button and reads on change, posting nothing", () => {
  const { makeInstance, render, changeEvent, readers } = load();
  const inst = makeInstance({ checkDirectUpload: true });
  render(inst);

  expect(inst.oUploadButton).toBe(null);
  expect(inst.oFileUploader.settings.uploadOnChange).toBe(false);
  expect(inst.oFileUploader.settings.uploadComplete).toBeUndefined();

  inst.oFileUploader.settings.value = "auto.bin";
  inst.oFileUploader.settings.change(
    changeEvent(inst.oFileUploader, { name: "auto.bin" }),
  );
  expect(readers).toHaveLength(1);
  readers[0].finish();

  expect(inst._props.path).toBe("auto.bin");
  expect(inst._props.value).toBe("data:mock;base64,auto.bin");
  expect(inst.uploads).toBe(1);
});

test("a read finishing after destroy neither writes value nor fires upload", () => {
  const { makeInstance, render, changeEvent, readers } = load();
  const inst = makeInstance();
  render(inst);
  inst.oFileUploader.settings.value = "late.txt";
  inst.oFileUploader.settings.change(
    changeEvent(inst.oFileUploader, { name: "late.txt" }),
  );
  inst.oUploadButton.settings.press();

  // torn down while the FileReader was busy (real Lib owner guard)
  inst._destroyed = true;
  readers[0].finish();

  expect(inst._props.value).toBe("");
  expect(inst.uploads).toBe(0);
});

// Create-once (the cc/CameraPicture pattern): the renderer must NOT rebuild
// the inner controls on every pass - that threw away the inner file input's
// selection and focus on every roundtrip that re-rendered the view.
test("re-rendering keeps the control set and syncs the new property values", () => {
  const { makeInstance, render } = load();
  const inst = makeInstance();
  render(inst);
  const firstBox = inst._oHBox;
  const firstUploader = inst.oFileUploader;

  inst._tooltip = "changed";
  render(inst);

  expect(inst._oHBox).toBe(firstBox);
  expect(firstBox.destroyed).toBe(false);
  expect(inst.oFileUploader).toBe(firstUploader);
  // ... but the property values still reach the inner control per render
  expect(firstUploader.settings.tooltip).toBe("changed");
});

// `tooltip` is an aggregation of every sap.ui.core.Element, with the
// inherited setTooltip/getTooltip on the prototype - a PROPERTY of that name
// never gets an accessor of its own (ManagedObjectMetadata.generateAccessors
// skips names the prototype has), so the XML value landed in the aggregation
// while the sync read getProperty("tooltip") and forwarded "" forever. The
// same for `visible`, which sap.ui.core.Control already declares.
test("tooltip and visible are not redeclared as properties - they are inherited", () => {
  const { makeInstance, render } = load();
  const inst = makeInstance({ tooltip: "from the aggregation" });
  const FileUploaderDef = Object.getPrototypeOf(inst);

  expect(FileUploaderDef.metadata.properties.tooltip).toBeUndefined();
  expect(FileUploaderDef.metadata.properties.visible).toBeUndefined();

  render(inst);
  expect(inst.oFileUploader.settings.tooltip).toBe("from the aggregation");
});

// checkDirectUpload changes the STRUCTURE (upload button yes/no) - toggling
// it is the one case that rebuilds, destroying the previous set.
test("toggling checkDirectUpload rebuilds the control set", () => {
  const { makeInstance, render } = load();
  const inst = makeInstance();
  render(inst);
  const firstBox = inst._oHBox;
  expect(inst.oUploadButton).not.toBe(null);

  inst._props.checkDirectUpload = true;
  render(inst);

  expect(firstBox.destroyed).toBe(true);
  expect(inst._oHBox).not.toBe(firstBox);
  expect(inst.oUploadButton).toBe(null);
  expect(inst.oFileUploader.settings.uploadOnChange).toBe(false);
});

test("exit() destroys the owned HBox; before any render it is a no-op", () => {
  const { makeInstance, render } = load();
  const inst = makeInstance();
  render(inst);
  const box = inst._oHBox;

  inst.exit();
  expect(box.destroyed).toBe(true);

  makeInstance().exit();
});

// The sequential read queue is CcLib.readFilesInTurn now (cc/UploadSetExt uses
// the same one). Two things it owes the control: a file that cannot be read
// must not take the rest of the selection down with it, and the selection
// must be read exactly once.
test("a file the reader cannot read does not stall the ones behind it", () => {
  const { makeInstance, render, readers, state } = load();
  const inst = makeInstance({ multiple: true });
  render(inst);
  const files = [{ name: "locked.txt" }, { name: "ok.txt" }];
  inst.fireUpload = () => {
    inst.uploads++;
    state.isBusy = true;
  };

  inst.oFileUploader.settings.change({
    getParameter: (name) => (name === "files" ? files : null),
    getSource: () => inst.oFileUploader,
  });
  inst.oUploadButton.settings.press();

  // the first read fails: nothing is uploaded, and the failure is reported
  readers[0].fail();
  expect(inst.uploads).toBe(0);
  // logError writes into the shared state (the real Lib's own log)
  expect(state.errors.map((e) => e.message)).toEqual([
    "FileUploader: FileReader failed",
  ]);
  // ... and the queue moves on right away - no roundtrip was started, so
  // there is none to wait for
  expect(readers).toHaveLength(2);
  readers[1].finish();
  expect(inst._props.value).toBe("data:mock;base64,ok.txt");
  expect(inst.uploads).toBe(1);
});

// The picked files used to stay remembered after the press, so pressing
// Upload again without picking anything queued the identical set a second
// time and every file reached the backend twice.
test("pressing Upload twice does not queue the same selection twice", () => {
  const { makeInstance, render, changeEvent, readers } = load();
  const inst = makeInstance();
  render(inst);

  inst.oFileUploader.settings.value = "doc.txt";
  inst.oFileUploader.settings.change(
    changeEvent(inst.oFileUploader, { name: "doc.txt" }),
  );
  inst.oUploadButton.settings.press();
  readers[0].finish();
  expect(inst.oUploadButton.enabled).toBe(false);
  render(inst);
  expect(inst.oUploadButton.enabled).toBe(false);
  inst.oUploadButton.settings.press();

  expect(readers).toHaveLength(1);
  expect(inst.uploads).toBe(1);
});

// same for the direct-upload path: a change that carries no new selection
// (the inner control fires one when its value is cleared) reads nothing
test("a second change without a new selection does not re-read the file", () => {
  const { makeInstance, render, changeEvent, readers } = load();
  const inst = makeInstance({ checkDirectUpload: true });
  render(inst);

  inst.oFileUploader.settings.value = "auto.bin";
  inst.oFileUploader.settings.change(
    changeEvent(inst.oFileUploader, { name: "auto.bin" }),
  );
  readers[0].finish();
  inst.oFileUploader.settings.change(changeEvent(inst.oFileUploader, null));

  expect(readers).toHaveLength(1);
  expect(inst.uploads).toBe(1);
});

test("a file over maximumFileSize is not read - it is reported, the others go on", () => {
  const { makeInstance, render, readers } = load();
  const inst = makeInstance({ multiple: true, maximumFileSize: 1 });
  const exceeded = [];
  inst.fireFileSizeExceed = (p) => exceeded.push(p);
  render(inst);
  // the limit reaches the inner control too, in its own unit (MB)
  expect(inst.oFileUploader.settings.maximumFileSize).toBe(1);

  const files = [
    { name: "big.mp4", size: 400 * 1024 * 1024 },
    { name: "small.txt", size: 10 },
  ];
  inst.oFileUploader.settings.value = "big.mp4";
  inst.oFileUploader.settings.change({
    getParameter: (name) => (name === "files" ? files : null),
    getSource: () => inst.oFileUploader,
  });
  inst.oUploadButton.settings.press();

  expect(exceeded).toEqual([{ fileName: "big.mp4", fileSize: 400 }]);
  expect(readers).toHaveLength(1);
  readers[0].finish();
  expect(inst._props.value).toBe("data:mock;base64,small.txt");
});

// The inner control enforces maximumFileSize itself: it fires its own
// fileSizeExceed and no change, so the wrapper only hears of the file
// through the forwarded event.
test("the inner control's fileSizeExceed is forwarded as this control's", () => {
  const { makeInstance, render } = load();
  const inst = makeInstance({ maximumFileSize: 1 });
  const exceeded = [];
  inst.fireFileSizeExceed = (p) => exceeded.push(p);
  render(inst);

  inst.oFileUploader.settings.fileSizeExceed({
    getParameter: (name) => ({ fileName: "big.mp4", fileSize: 400 })[name],
  });

  expect(exceeded).toEqual([{ fileName: "big.mp4", fileSize: 400 }]);
});

// The same for fileType: the inner control rejects a file of another
// ending itself (resets the input, fires typeMissmatch and no change) - the
// selection vanished and the app heard nothing.
test("the inner control's typeMissmatch is forwarded as this control's", () => {
  const { makeInstance, render } = load();
  const inst = makeInstance({ fileType: "csv" });
  const mismatched = [];
  inst.fireTypeMissmatch = (p) => mismatched.push(p);
  render(inst);

  inst.oFileUploader.settings.typeMissmatch({
    getParameter: (name) => ({ fileName: "data.xlsx", fileType: "xlsx" })[name],
  });
  inst.oFileUploader.settings.typeMissmatch({
    getParameter: (name) =>
      ({ fileName: "a.bin", mimeType: "application/octet-stream" })[name],
  });

  expect(mismatched).toEqual([
    { fileName: "data.xlsx", fileType: "xlsx", mimeType: "" },
    { fileName: "a.bin", fileType: "", mimeType: "application/octet-stream" },
  ]);
});

// The browser fires no change for the file the input already holds:
// choosing the same file again (after a failed upload, or the file edited
// meanwhile) did nothing at all. The inner control clears its input on
// each click with sameFilenameAllowed (a property 1.71 already has).
test("the inner uploader allows the same file name again, in both modes", () => {
  const { makeInstance, render } = load();
  for (const checkDirectUpload of [false, true]) {
    const inst = makeInstance({ checkDirectUpload });
    render(inst);
    expect(inst.oFileUploader.settings.sameFilenameAllowed).toBe(true);
    expect(inst.oFileUploader.settings.uploadOnChange).toBe(false);
  }
});

test("the metadata declares typeMissmatch next to fileSizeExceed", () => {
  const { makeInstance } = load();
  const inst = makeInstance();
  const events = Object.getPrototypeOf(inst).metadata?.events;
  expect(Object.keys(events || {})).toEqual(
    expect.arrayContaining(["fileSizeExceed", "typeMissmatch", "upload"]),
  );
});

for (const rejection of ["fileSizeExceed", "typeMissmatch"]) {
  test(`${rejection} discards a previous selection before notifying the app`, () => {
    const { makeInstance, render, changeEvent, readers } = load();
    const inst = makeInstance();
    render(inst);
    const inner = inst.oFileUploader.settings;
    inner.value = "first.txt";
    inner.change(changeEvent(inst.oFileUploader, { name: inner.value }));
    inner.value = "";
    inst.fireFileSizeExceed = inst.fireTypeMissmatch = () => {
      expect(inst._props.path).toBe("");
      expect(inst.oUploadButton.enabled).toBe(false);
    };
    inner[rejection]({ getParameter: () => "1" });
    render(inst);
    inst.oUploadButton.settings.press();
    expect(readers).toHaveLength(0);
  });
}

test("disabling the picker also blocks an already selected upload", () => {
  const { makeInstance, render, changeEvent, readers } = load();
  const inst = makeInstance();
  render(inst);
  const inner = inst.oFileUploader.settings;
  inner.value = "doc.txt";
  inner.change(changeEvent(inst.oFileUploader, { name: inner.value }));
  inst.setProperty("enabled", false);
  render(inst);
  expect(inst.oUploadButton.enabled).toBe(false);
  inst.oUploadButton.settings.press();
  expect(readers).toHaveLength(0);
  inst.setProperty("enabled", true);
  render(inst);
  expect(inst.oUploadButton.enabled).toBe(true);
  inst.oUploadButton.settings.press();
  expect(readers).toHaveLength(1);
});

test("a displayed path alone cannot enable Upload", () => {
  const { makeInstance, render } = load();
  const inst = makeInstance({ path: "previous.txt" });
  render(inst);
  expect(inst.oUploadButton.enabled).toBe(false);
});

test("a throwing upload listener does not stall the queue", () => {
  const { makeInstance, render, readers } = load();
  const inst = makeInstance({ multiple: true });
  render(inst);
  const inner = inst.oFileUploader.settings;
  inner.value = "a.txt";
  inner.change({
    getParameter: () => [{ name: "a.txt" }, { name: "b.txt" }],
    getSource: () => inst.oFileUploader,
  });
  const upload = inst.fireUpload;
  inst.fireUpload = () => {
    throw new Error("listener failed");
  };
  inst.oUploadButton.settings.press();
  expect(() => readers[0].finish()).toThrow("listener failed");
  inst.fireUpload = upload;
  expect(readers).toHaveLength(2);
  readers[1].finish();
  expect(inst.uploads).toBe(1);
  expect(inst._props.value).toBe("data:mock;base64,b.txt");
});

test("rebinding the path cannot send a different pending file", () => {
  const { makeInstance, render, readers, changeEvent } = load();
  const inst = makeInstance();
  render(inst);
  const inner = inst.oFileUploader.settings;
  inner.value = "a.txt";
  inner.change(changeEvent(inst.oFileUploader, { name: inner.value }));
  inst.setProperty("path", "b.txt");
  render(inst);
  expect(inst.oUploadButton.enabled).toBe(false);
  inst.oUploadButton.settings.press();
  expect(readers).toHaveLength(0);
});
