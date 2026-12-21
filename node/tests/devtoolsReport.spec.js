// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { specContext } = require("./loadLibModule");

// Tests the real implementation shipped in bundle/webapp/devtools/Report.js -
// the bug report the developer tools produce, assembled from the tab
// registry (loaded for real here, so the two are tested as they ship).
//
// The regression that motivated the rebuild: the export used to carry its
// own hand-written section list, in its own order, with its own titles -
// "ROUNDTRIP HISTORY", "PREVIOUS REQUEST" - none of which named a tab. Its
// own truncation hint then told the reader to "open the ROUNDTRIP HISTORY
// tab", which does not exist. Section titles now come from the registry.

function fakeXmlView(viewContent, data) {
  return {
    mProperties: viewContent === undefined ? {} : { viewContent },
    getProperty(name) {
      throw new Error(`Property "${name}" does not exist in Element`);
    },
    getModel: () => (data ? { getData: () => data } : undefined),
  };
}

function loadReport({
  views = {},
  slotXml = {},
  responseData = null,
  oBody = null,
  lastError = null,
  recording = false,
  copied = [],
  logged = [],
  sandbox = {},
} = {}) {
  // the component context the report is about (core/Context.js) - the
  // builders take it first and the registry renders its state
  const ctx = specContext({ responseData, oBody, lastError });
  const { module } = loadModule("devtools/Report.js", {
    autoLoad: true,
    deps: {
      "z2ui5/core/Lib": {
        copyToClipboard: (text) => copied.push(text),
        logError: (message, e) => logged.push({ message, e }),
        isDestroyed: () => false,
      },
      "z2ui5/core/ViewSlots": {
        getView: (_ctx, key) => views[key],
        getViewXml: (_ctx, key) => slotXml[key],
      // mirrors core/ViewSlots.trackedModel: the framework model is the
      // DEFAULT one, or the named "http" one in switch mode. devtools/Tabs.js
      // resolves the model tabs through it
      trackedModel: (owner) => {
        const isOurs = (m) => (m?._z2ui5Tracked ? m : undefined);
        if (!owner?.getModel) return undefined;
        return isOurs(owner.getModel()) ?? isOurs(owner.getModel("http"));
      },
      },
      "z2ui5/devtools/Inspect": {
        formatOverview: () => "OVERVIEW REPORT",
        formatError: () =>
          lastError
            ? `${lastError.title}\n\n${lastError.text}`
            : "(no fatal error captured this session)",
        formatLog: () => "LOG REPORT",
        formatActions: () => "ACTIONS REPORT",
        formatRegistry: () => "REGISTRY REPORT",
        formatEnvironment: () => "ENV REPORT",
        formatBindings: () => "BINDINGS REPORT",
      },
      "z2ui5/devtools/Picker": { lastReport: () => "" },
      "z2ui5/devtools/Recorder": {
        isRecordingPayloads: () => recording,
      },
      "z2ui5/devtools/History": {
        formatHistory: () => "ROUNDTRIP TABLE",
        formatModelDiff: () => "~ /NAME",
        formatViewDiff: () => "~ <Input/>",
        exportJson: () => "{}",
      },
    },
    sandbox: {
      DOMParser: class {
        parseFromString() {
          return {};
        }
      },
      ...sandbox,
    },
  });
  return { Report: module, ctx, copied, logged };
}

test.describe("buildExport", () => {
  test("concatenates the available (non-empty) sections", () => {
    const { Report, ctx } = loadReport({
      lastError: { title: "App Terminated", text: "backend dump" },
    });
    const out = Report.buildExport(ctx);
    expect(out).toContain("===== ERROR =====");
    expect(out).toContain("App Terminated");
    expect(out).toContain("backend dump");
    expect(out).toContain("===== LOG =====");
  });

  test("omits the ERROR section when no fatal error was captured", () => {
    const { Report, ctx } = loadReport();
    const out = Report.buildExport(ctx);
    expect(out).not.toContain("===== ERROR =====");
    expect(out).toContain("===== LOG =====");
  });

  test("leads with the environment - it is what a reader needs first", () => {
    const { Report, ctx } = loadReport({
      lastError: { title: "x", text: "y" },
    });
    const out = Report.buildExport(ctx);
    expect(out.indexOf("===== ENVIRONMENT =====")).toBe(0);
    expect(out.indexOf("===== ENVIRONMENT =====")).toBeLessThan(
      out.indexOf("===== ERROR ====="),
    );
  });

  test("carries the roundtrip history under the name of its tab", () => {
    // Not "ROUNDTRIP HISTORY": the section title is the tab's, so the
    // truncation hint ("open the ... tab") points at something real.
    const { Report, ctx } = loadReport();
    const out = Report.buildExport(ctx, "");
    expect(out).toContain("===== HISTORY =====");
    expect(out).toContain("ROUNDTRIP TABLE");
  });

  test("the diffs only travel when payloads were actually recorded", () => {
    const off = loadReport();
    expect(off.Report.buildExport(off.ctx, "")).not.toContain(
      "===== MODEL DIFF =====",
    );
    const withOn = loadReport({ recording: true });
    const on = withOn.Report.buildExport(withOn.ctx, "");
    expect(on).toContain("===== MODEL DIFF =====");
    expect(on).toContain("~ /NAME");
  });

  test("includes the ABAP SOURCE section when a class source is passed", () => {
    const { Report, ctx } = loadReport();
    const out = Report.buildExport(ctx, "CLASS zcl_demo DEFINITION.");
    expect(out).toContain("===== ABAP SOURCE =====");
    expect(out).toContain("CLASS zcl_demo DEFINITION.");
  });

  test("omits it when the source could not be fetched", () => {
    const { Report, ctx } = loadReport();
    expect(Report.buildExport(ctx, "")).not.toContain(
      "===== ABAP SOURCE =====",
    );
  });

  test("a slot torn down without a roundtrip exports nothing for it", () => {
    // ViewSlots.destroy cleared both the live view and the recorded XML
    const { Report, ctx } = loadReport({ views: {}, slotXml: {} });
    expect(Report.buildExport(ctx, "")).not.toContain("POPUP");
  });

  test("a filled popup exports its XML and its model", () => {
    const { Report, ctx } = loadReport({
      views: { POPUP: fakeXmlView("<Dialog/>", { PNAME: "y" }) },
    });
    const out = Report.buildExport(ctx, "");
    expect(out).toContain("===== POPUP =====");
    expect(out).toContain("===== POPUP MODEL =====");
  });

  test("truncates a huge section and names it as the section it is", () => {
    // The hint names the SECTION, not a tab: for a View & Data sub-view a
    // section title is "POPUP MODEL" or "VIEW BINDINGS" - a slot plus an
    // aspect, which no tab is called.
    const { Report, ctx } = loadReport({
      lastError: { title: "T", text: "x".repeat(150000) },
    });
    const out = Report.buildExport(ctx);
    expect(out).toContain(
      "more characters - the developer tools show the full ERROR content",
    );
  });
});

test.describe("buildMarkdown", () => {
  test("wraps each section in a collapsed details block", () => {
    const { Report, ctx } = loadReport();
    const md = Report.buildMarkdown(ctx, "");
    expect(md).toContain("## abap2UI5 - Developer Tools export");
    expect(md).toContain("<summary>LOG</summary>");
    expect(md).toContain("```text");
    expect(md).toContain("</details>");
  });

  test("leaves the environment section open - it is read first", () => {
    const { Report, ctx } = loadReport();
    const md = Report.buildMarkdown(ctx, "");
    expect(md).toContain("<details open>");
    expect(md).toContain("<summary>ENVIRONMENT</summary>");
  });

  test("fences the ABAP source as abap", () => {
    const { Report, ctx } = loadReport();
    const md = Report.buildMarkdown(ctx, "CLASS zcl_demo DEFINITION.");
    expect(md).toContain("<summary>ABAP SOURCE</summary>");
    expect(md).toContain("```abap");
  });

  test("a body with backtick runs of its own gets a longer fence", () => {
    const { Report, ctx } = loadReport();
    // a line of three backticks used to close the block mid-section, and
    // the rest of the report rendered as Markdown
    const source = "DATA(x) = |a|.\n```\n`````\nCLASS zcl_demo DEFINITION.";
    const md = Report.buildMarkdown(ctx, source);
    const lines = md.split("\n");
    const open = lines.indexOf("``````abap");
    expect(open).toBeGreaterThan(-1);
    // the body travels whole, and the same six backticks close it
    expect(lines.slice(open + 1, open + 5).join("\n")).toBe(source);
    expect(lines[open + 5]).toBe("``````");
  });

  test("a body without backticks keeps the three-backtick fence", () => {
    const { Report, ctx } = loadReport();
    const md = Report.buildMarkdown(ctx, "CLASS zcl_demo DEFINITION.");
    expect(md).toContain("```abap\nCLASS zcl_demo DEFINITION.\n```\n");
  });
});

test.describe("openDialog", () => {
  // sap.m stand-ins that hand the built dialog back to the spec
  function dialogHarness() {
    const built = { area: null, buttons: [] };
    class TextArea {
      constructor() {
        this.value = "";
        built.area = this;
      }
      setValue(v) {
        this.value = v;
      }
      getValue() {
        return this.value;
      }
    }
    class Button {
      constructor(settings) {
        this.settings = settings;
        this.text = settings.text;
        built.buttons.push(this);
      }
      getText() {
        return this.text;
      }
      setText(t) {
        this.text = t;
      }
      press() {
        return this.settings.press({ getSource: () => this });
      }
    }
    class Dialog {
      open() {}
      close() {}
      destroy() {}
    }
    const downloads = [];
    const sandbox = {
      sap: {
        ui: { require: (_names, cb) => cb(Dialog, TextArea, Button) },
      },
      // the label restore and the URL release must not outlive the spec
      setTimeout: () => 0,
      clearTimeout: () => {},
      Blob: class {
        constructor(parts) {
          downloads.push(parts.join(""));
        }
      },
      URL: { createObjectURL: () => "blob:x", revokeObjectURL: () => {} },
      document: {
        createElement: () => ({ click() {}, remove() {} }),
        body: { appendChild() {} },
      },
    };
    const button = (text) => built.buttons.find((b) => b.text === text);
    return { built, sandbox, downloads, button };
  }

  test("Copy and Download Report take what the area holds, edits included", async () => {
    const h = dialogHarness();
    const copied = [];
    const logged = [];
    const { Report, ctx } = loadReport({ copied, logged, sandbox: h.sandbox });
    Report.openDialog(ctx, "ZCL_DEMO", "");
    // seeded with the export ...
    expect(h.built.area.getValue()).toContain("ENV REPORT");
    // ... and edited by the developer before it leaves the browser
    h.built.area.setValue("only what I chose to send");

    await h.button("Copy").press();
    expect(copied).toEqual(["only what I chose to send"]);

    h.button("Download Report").press();
    expect(h.downloads).toEqual(["only what I chose to send"]);
    expect(logged).toEqual([]);
  });
});

test.describe("issueUrl", () => {
  // the report does not travel in the URL - only the form and the hint
  // where the clipboard goes
  test("names the bug report form and where the report is pasted", () => {
    const { Report } = loadReport();
    const url = Report.issueUrl();
    expect(url).toContain("https://github.com/abap2UI5/abap2UI5/issues/new?");
    expect(url).toContain("template=bug_report.yml");
    expect(url).toContain("context=Paste%20the%20copied%20report%20here");
    expect(url.length).toBeLessThan(400);
  });
});

test.describe("copyMarkdown", () => {
  // The one-click path from the dialog footer: an issue body on the
  // clipboard without going through the export popup first.
  test("puts the markdown report on the clipboard and reports success", async () => {
    const { Report, ctx, copied } = loadReport();
    const result = await Report.copyMarkdown(ctx, "");
    expect(copied.length).toBe(1);
    expect(copied[0]).toContain("<summary>ENVIRONMENT</summary>");
    expect(result).toContain("Markdown");
  });

  test("a clipboard the browser refused is not reported as copied", async () => {
    const { module: Report } = loadModule("devtools/Report.js", {
      // devtools/Format.js (the shared secret test) is loaded for real
      autoLoad: true,
      deps: {
        "z2ui5/core/Lib": {
          copyToClipboard: () => Promise.resolve(false),
          logError() {},
        },
        "z2ui5/devtools/History": {},
        "z2ui5/devtools/Tabs": { exportTabs: () => [], exportTitle: () => "" },
      },
    });
    const result = await Report.copyMarkdown(specContext(), "");
    expect(result).not.toContain("copied");
    expect(result).toContain("press again");
  });

  test("a clipboard failure is reported rather than thrown", async () => {
    const { module: Report } = loadModule("devtools/Report.js", {
      // devtools/Format.js (the shared secret test) is loaded for real
      autoLoad: true,
      deps: {
        "z2ui5/core/Lib": {
          copyToClipboard: () => {
            throw new Error("no clipboard");
          },
          logError() {},
        },
        "z2ui5/devtools/History": {},
        "z2ui5/devtools/Tabs": { exportTabs: () => [], exportTitle: () => "" },
      },
    });
    expect(await Report.copyMarkdown(specContext(), "")).toContain("no clipboard");
  });
});

test.describe("exportFileName", () => {
  test("names the file after the app class", () => {
    const { Report } = loadReport();
    expect(Report.exportFileName("ZCL_DEMO", "txt")).toMatch(
      /^ZCL_DEMO_[\d-]+T[\d-]+Z\.txt$/,
    );
  });

  test("falls back when the class is unknown", () => {
    const { Report } = loadReport();
    expect(Report.exportFileName("", "json")).toMatch(/^abap2ui5_.*\.json$/);
  });
});

test.describe("redactForExport", () => {
  test("masks the session id and every value under a key that names a secret", () => {
    const { Report } = loadReport();
    const text = [
      "  sap-contextid        SID:ANON:host_ABC_00:abcdef",
      '{ "MV_USER": "alice", "MV_PASSWORD": "hunter2", "S_TOKEN": "x.y.z", "MV_AMOUNT": 12 }',
      '  "api_key": 12345,',
    ].join("\n");
    const out = Report.redactForExport(text);
    expect(out).not.toContain("SID:ANON");
    expect(out).toContain("sap-contextid        ***");
    expect(out).toContain('"MV_USER": "alice"');
    expect(out).toContain('"MV_PASSWORD": "***"');
    expect(out).toContain('"S_TOKEN": "***"');
    expect(out).toContain('"api_key": "***"');
    expect(out).toContain('"MV_AMOUNT": 12');
    expect(out).not.toContain("hunter2");
  });

  test("a JSON section is masked as a value: structures and tables below a secret name", () => {
    const { Report } = loadReport();
    const text = JSON.stringify(
      {
        MODEL: {
          MV_USER: "alice",
          S_LOGIN_PASSWORD: { VALUE: "hunter2-long", HINT: "", TRIES: 3 },
          T_API_KEY: ["k-one", "k-two"],
          T_ROWS: [{ NAME: "a", PASSWORD: "row-secret" }],
        },
        S_FRONT: { T_EVENT_ARG: ["hunter2-long", "plain"] },
      },
      null,
      2,
    );
    const out = Report.redactForExport(text);
    const parsed = JSON.parse(out);
    expect(parsed.MODEL.MV_USER).toBe("alice");
    expect(parsed.MODEL.S_LOGIN_PASSWORD).toEqual({
      VALUE: "***",
      HINT: "",
      TRIES: "***",
    });
    expect(parsed.MODEL.T_API_KEY).toEqual(["***", "***"]);
    expect(parsed.MODEL.T_ROWS).toEqual([{ NAME: "a", PASSWORD: "***" }]);
    // the same secret handed on as an event argument goes with it
    expect(parsed.S_FRONT.T_EVENT_ARG).toEqual(["***", "plain"]);
    expect(out).not.toContain("hunter2");
    expect(out).not.toContain("k-one");
    expect(out).not.toContain("row-secret");
  });

  test("an empty session id stays a dash", () => {
    const { Report } = loadReport();
    expect(Report.redactForExport("  sap-contextid        -")).toBe("  sap-contextid        -");
  });
});
