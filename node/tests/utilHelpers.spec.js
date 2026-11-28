// @ts-check
const { test, expect } = require("@playwright/test");
const { loadLib, loadCcLib, loadEnv } = require("./loadLibModule");

// Tests the security and session helpers shipped in bundle/webapp/core/Lib.js.
// The module is loaded via a stubbed sap.ui.define (see loadLibModule.js),
// with window.location.origin anchored to http://localhost:3000.

const ORIGIN = "http://localhost:3000";

test.describe("isControllerAlive (slot-controller liveness)", () => {
  test("alive while the current state owns the controller, dead after a reset", () => {
    // a sap.ui.core.mvc.Controller carries no destroyed flag on any release
    // and the slot controllers are never destroyed - the one thing that ends
    // their life is Context.destroy( ), which rebuilds the state they were
    // in. A controller carries its context (App.controller), and being one
    // of that context's live slot controllers is the test.
    const main = { eB() {} };
    const popup = { eB() {} };
    const state = { oController: main, oControllerPopup: popup };
    const { Lib, ctx } = loadLib({ state });
    main.ctx = ctx;
    popup.ctx = ctx;
    expect(Lib.isControllerAlive(main)).toBe(true);
    expect(Lib.isControllerAlive(popup)).toBe(true);
    // a stray object that only LOOKS like a controller is not alive - with
    // or without a context
    expect(Lib.isControllerAlive({ eB() {} })).toBe(false);
    expect(Lib.isControllerAlive({ eB() {}, ctx })).toBe(false);
    expect(Lib.isControllerAlive(null)).toBe(false);
    expect(Lib.isControllerAlive(undefined)).toBe(false);
    // FLP teardown / re-launch: a fresh set is registered, the old one is dead
    state.oController = { eB() {}, ctx };
    state.oControllerPopup = null;
    expect(Lib.isControllerAlive(main)).toBe(false);
    expect(Lib.isControllerAlive(popup)).toBe(false);
    expect(Lib.isControllerAlive(state.oController)).toBe(true);
    // ... and a dead context ends every controller of it
    ctx.alive = false;
    expect(Lib.isControllerAlive(state.oController)).toBe(false);
  });

  test("isDestroyed cannot tell - a controller without any flag reads alive", () => {
    const { Lib } = loadLib();
    expect(Lib.isDestroyed({ eB() {} })).toBe(false);
  });
});

test.describe("afterRoundtrip (one value per roundtrip)", () => {
  test("runs right away when no roundtrip is in flight", () => {
    const state = { isBusy: false, onRoundtripEnd: [] };
    const { Lib } = loadLib({ state });
    let ran = 0;
    Lib.afterRoundtrip({}, () => ran++);
    expect(ran).toBe(1);
    expect(state.onRoundtripEnd).toEqual([]);
  });

  test("waits for the roundtrip to land, once, and unhooks itself", () => {
    const state = { isBusy: true, onRoundtripEnd: [] };
    const { Lib } = loadLib({ state });
    let ran = 0;
    Lib.afterRoundtrip({}, () => ran++);
    expect(ran).toBe(0);
    expect(state.onRoundtripEnd).toHaveLength(1);
    // the roundtrip lands (View1 runs the hooks)
    for (const fn of state.onRoundtripEnd) fn();
    expect(ran).toBe(1);
    expect(state.onRoundtripEnd).toEqual([]);
  });

  test("a destroyed owner is not called, and the wait can be cancelled", () => {
    const state = { isBusy: true, onRoundtripEnd: [] };
    const { Lib } = loadLib({ state });
    let ran = 0;
    const owner = { bIsDestroyed: false };
    Lib.afterRoundtrip(owner, () => ran++);
    owner.bIsDestroyed = true;
    for (const fn of state.onRoundtripEnd) fn();
    expect(ran).toBe(0);
    expect(state.onRoundtripEnd).toEqual([]);

    const cancel = Lib.afterRoundtrip({}, () => ran++);
    cancel();
    expect(state.onRoundtripEnd).toEqual([]);
  });
});

test.describe("fireWhenIdle (a control's late event)", () => {
  const tick = () => new Promise((r) => setTimeout(r, 0));
  // View1 runs the roundtrip-end hooks, THEN clears the busy flag
  const land = (state) => {
    for (const fn of [...state.onRoundtripEnd]) fn();
    state.isBusy = false;
  };

  test("fires right away when no roundtrip is in flight", () => {
    const { CcLib } = loadCcLib({ state: { isBusy: false } });
    let fired = 0;
    CcLib.fireWhenIdle({}, () => fired++);
    expect(fired).toBe(1);
  });

  test("waits for the roundtrip in flight, and one started meanwhile", async () => {
    const state = { isBusy: true };
    const { CcLib } = loadCcLib({ state });
    let fired = 0;
    CcLib.fireWhenIdle({}, () => fired++);
    expect(fired).toBe(0);
    // the hooks run while the busy flag is still set - one macrotask later
    // it is clear
    for (const fn of [...state.onRoundtripEnd]) fn();
    expect(fired).toBe(0);
    // ... but another roundtrip started in between: wait for that one too
    state.isBusy = true;
    await tick();
    expect(fired).toBe(0);
    land(state);
    await tick();
    expect(fired).toBe(1);
  });

  test("a destroyed owner gets nothing, and the wait can be cancelled", async () => {
    const state = { isBusy: true };
    const { CcLib } = loadCcLib({ state });
    let fired = 0;
    const owner = { bIsDestroyed: false };
    CcLib.fireWhenIdle(owner, () => fired++);
    const cancel = CcLib.fireWhenIdle({}, () => fired++);
    owner.bIsDestroyed = true;
    cancel();
    land(state);
    await tick();
    expect(fired).toBe(0);
    expect(state.onRoundtripEnd).toEqual([]);
  });
});

test.describe("isDestroyed (async-continuation guard, 1.71 floor)", () => {
  const { Lib } = loadLib();

  test("prefers the isDestroyed() method where the release has it", () => {
    expect(Lib.isDestroyed({ isDestroyed: () => true })).toBe(true);
    // the method (@since 1.93) wins over a stray flag
    expect(
      Lib.isDestroyed({ isDestroyed: () => false, bIsDestroyed: true }),
    ).toBe(false);
  });

  test("falls back to the bIsDestroyed flag on the 1.71 floor", () => {
    // ManagedObject#isDestroyed() is absent there - without the fallback a
    // destroyed control would read "alive" and the guards would misfire
    expect(Lib.isDestroyed({ bIsDestroyed: true })).toBe(true);
    expect(Lib.isDestroyed({})).toBe(false);
    expect(Lib.isDestroyed(null)).toBe(false);
  });
});

test.describe("isValidRedirectURL (same-origin http/https only)", () => {
  const { Lib } = loadLib();

  test("accepts a relative URL", () => {
    expect(Lib.isValidRedirectURL("/sap/bc/ui5_ui5/index.html")).toBe(true);
  });

  test("accepts an absolute same-origin URL", () => {
    expect(Lib.isValidRedirectURL(`${ORIGIN}/path?x=1#frag`)).toBe(true);
  });

  test("blocks a different origin", () => {
    expect(Lib.isValidRedirectURL("https://evil.example.com/")).toBe(false);
  });

  test("blocks a different port on the same host", () => {
    expect(Lib.isValidRedirectURL("http://localhost:8080/")).toBe(false);
  });

  test("blocks javascript: URLs", () => {
    expect(Lib.isValidRedirectURL("javascript:alert(1)")).toBe(false);
  });

  test("blocks data: URLs", () => {
    expect(Lib.isValidRedirectURL("data:text/html,<b>x</b>")).toBe(false);
  });

  test("rejects empty and missing input", () => {
    expect(Lib.isValidRedirectURL("")).toBe(false);
    expect(Lib.isValidRedirectURL(undefined)).toBe(false);
    expect(Lib.isValidRedirectURL(null)).toBe(false);
  });
});

test.describe("isSafeRedirectProtocol (cross-origin allowed, http/https only)", () => {
  const { Lib } = loadLib();

  test("accepts a cross-origin https URL", () => {
    expect(Lib.isSafeRedirectProtocol("https://example.com/page")).toBe(true);
  });

  test("accepts a relative URL", () => {
    expect(Lib.isSafeRedirectProtocol("/local/path")).toBe(true);
  });

  test("blocks javascript: URLs", () => {
    expect(Lib.isSafeRedirectProtocol("javascript:alert(1)")).toBe(false);
  });

  test("blocks vbscript: URLs", () => {
    expect(Lib.isSafeRedirectProtocol("vbscript:msgbox(1)")).toBe(false);
  });

  test("blocks data: URLs", () => {
    expect(Lib.isSafeRedirectProtocol("data:text/html,<b>x</b>")).toBe(false);
  });
});

test.describe("isSafeDownloadURL (data/blob/http/https)", () => {
  const { Lib } = loadLib();

  test("accepts data: URLs", () => {
    expect(Lib.isSafeDownloadURL("data:image/png;base64,AAAA")).toBe(true);
  });

  test("accepts blob: URLs", () => {
    expect(Lib.isSafeDownloadURL(`blob:${ORIGIN}/123-456`)).toBe(true);
  });

  test("accepts http(s) and relative URLs", () => {
    expect(Lib.isSafeDownloadURL("https://example.com/file.pdf")).toBe(true);
    expect(Lib.isSafeDownloadURL("/files/report.pdf")).toBe(true);
  });

  test("blocks javascript: URLs", () => {
    expect(Lib.isSafeDownloadURL("javascript:alert(1)")).toBe(false);
  });

  test("rejects empty input", () => {
    expect(Lib.isSafeDownloadURL("")).toBe(false);
  });
});

test.describe("isValidContextId", () => {
  const { Lib } = loadLib();

  test("accepts a real session id", () => {
    expect(Lib.isValidContextId("SID:ANON:ldai1abc_ABC_00:xyz")).toBe(true);
  });

  test("rejects the empty string", () => {
    expect(Lib.isValidContextId("")).toBe(false);
  });

  test('rejects the literal string "undefined"', () => {
    expect(Lib.isValidContextId("undefined")).toBe(false);
  });

  test("rejects non-string values", () => {
    expect(Lib.isValidContextId(undefined)).toBe(false);
    expect(Lib.isValidContextId(null)).toBe(false);
    expect(Lib.isValidContextId(42)).toBe(false);
  });
});

test.describe("withSapClient", () => {
  const { Lib } = loadLib();
  const PAGE = `${ORIGIN}/sap/bc/ui2/flp?sap-client=100#Z2UI5-display`;
  const PAGE_NO_CLIENT = `${ORIGIN}/sap/bc/ui2/flp#Z2UI5-display`;

  test("adds the client of the page URL to a relative URL, which stays relative", () => {
    expect(Lib.withSapClient("/sap/bc/z2ui5", PAGE)).toBe(
      "/sap/bc/z2ui5?sap-client=100",
    );
  });

  test("the page URL's client wins over the shell's", () => {
    expect(Lib.withSapClient("/sap/bc/z2ui5", PAGE, "200")).toBe(
      "/sap/bc/z2ui5?sap-client=100",
    );
  });

  test("falls back to the shell's client", () => {
    expect(Lib.withSapClient("/sap/bc/z2ui5", PAGE_NO_CLIENT, "200")).toBe(
      "/sap/bc/z2ui5?sap-client=200",
    );
  });

  test("appends to an existing query and keeps the fragment behind it", () => {
    expect(Lib.withSapClient("/sap/bc/z2ui5?a=1#/x?y=2", PAGE)).toBe(
      "/sap/bc/z2ui5?a=1&sap-client=100#/x?y=2",
    );
    expect(Lib.withSapClient("/sap/bc/z2ui5?#h", PAGE)).toBe(
      "/sap/bc/z2ui5?sap-client=100#h",
    );
  });

  test("an absolute URL of the page's origin keeps its origin", () => {
    expect(
      Lib.withSapClient(
        `${ORIGIN}/sap/bc/z2ui5?app_start=x`,
        PAGE_NO_CLIENT,
        "200",
      ),
    ).toBe(`${ORIGIN}/sap/bc/z2ui5?app_start=x&sap-client=200`);
  });

  test("leaves a URL that names a client alone", () => {
    expect(Lib.withSapClient("/sap/bc/z2ui5?sap-client=300", PAGE)).toBe(
      "/sap/bc/z2ui5?sap-client=300",
    );
  });

  test("leaves a URL on another origin alone", () => {
    const other = "https://other.example/sap/bc/z2ui5";
    expect(Lib.withSapClient(other, PAGE, "200")).toBe(other);
  });

  test("leaves the URL alone when no client is known", () => {
    expect(Lib.withSapClient("/sap/bc/z2ui5", PAGE_NO_CLIENT)).toBe(
      "/sap/bc/z2ui5",
    );
  });

  test("takes only three digits for a client", () => {
    for (const client of ["", "1", "1000", "abc", "10&x=1", 100, null]) {
      expect(Lib.withSapClient("/sap/bc/z2ui5", PAGE_NO_CLIENT, client)).toBe(
        "/sap/bc/z2ui5",
      );
    }
    expect(
      Lib.withSapClient(
        "/sap/bc/z2ui5",
        `${ORIGIN}/flp?sap-client=1%260`,
        "200",
      ),
    ).toBe("/sap/bc/z2ui5");
  });

  test("hands back what is no URL as it came", () => {
    expect(Lib.withSapClient(undefined, PAGE)).toBeUndefined();
    expect(Lib.withSapClient("", PAGE)).toBe("");
    expect(Lib.withSapClient("/sap/bc/z2ui5", "no page url", "200")).toBe(
      "/sap/bc/z2ui5",
    );
  });
});

test.describe("toText", () => {
  const { Lib } = loadLib();

  test("returns the empty string for null and undefined", () => {
    expect(Lib.toText(null)).toBe("");
    expect(Lib.toText(undefined)).toBe("");
  });

  test("stringifies other values, keeping falsy 0 and false", () => {
    expect(Lib.toText(0)).toBe("0");
    expect(Lib.toText(false)).toBe("false");
    expect(Lib.toText("abc")).toBe("abc");
  });
});

test.describe("toCaretIndex", () => {
  const { Lib } = loadLib();

  test("reads a number or a numeric string as a non-negative integer", () => {
    expect(Lib.toCaretIndex("4")).toBe(4);
    expect(Lib.toCaretIndex(3)).toBe(3);
    expect(Lib.toCaretIndex(" 2 ")).toBe(2);
    expect(Lib.toCaretIndex("2.9")).toBe(2);
    expect(Lib.toCaretIndex("-5")).toBe(0);
  });

  test("answers null for a value that names no position", () => {
    expect(Lib.toCaretIndex(null)).toBeNull();
    expect(Lib.toCaretIndex(undefined)).toBeNull();
    expect(Lib.toCaretIndex("")).toBeNull();
    expect(Lib.toCaretIndex("  ")).toBeNull();
    expect(Lib.toCaretIndex("abc")).toBeNull();
    expect(Lib.toCaretIndex("Infinity")).toBeNull();
  });
});

test.describe("modelPathOf", () => {
  const { Lib } = loadLib();

  test("reads the three spellings of a model path", () => {
    expect(Lib.modelPathOf("${/S_DATA}")).toBe("/S_DATA");
    expect(Lib.modelPathOf("{/S_DATA}")).toBe("/S_DATA");
    expect(Lib.modelPathOf(" /S_DATA/NAME ")).toBe("/S_DATA/NAME");
  });

  // with switch_default_model, _bind( ) renders `{http>/S_DATA}`: the
  // framework model is the named one, and the path on it is the same
  test("drops the http> model name of switch mode", () => {
    expect(Lib.modelPathOf("${http>/S_DATA}")).toBe("/S_DATA");
    expect(Lib.modelPathOf("{http>/S_DATA}")).toBe("/S_DATA");
    expect(Lib.modelPathOf("http>/S_DATA")).toBe("/S_DATA");
    expect(Lib.modelPathOf("{other>/S_DATA}")).toBeNull();
  });

  test("answers null for anything that names no path", () => {
    expect(Lib.modelPathOf("S_DATA")).toBeNull();
    expect(Lib.modelPathOf("{ URL: 'https://x' }")).toBeNull();
    expect(Lib.modelPathOf("")).toBeNull();
    expect(Lib.modelPathOf(undefined)).toBeNull();
    expect(Lib.modelPathOf({ URL: "x" })).toBeNull();
  });
});

test.describe("bindingPathOf", () => {
  const { Lib } = loadLib();

  test("reads the expression-binding spelling a view wire evaluates", () => {
    expect(Lib.bindingPathOf("${/S_DATA}")).toBe("/S_DATA");
    expect(Lib.bindingPathOf(" ${ /T_TAB/0/NAME } ")).toBe("/T_TAB/0/NAME");
    expect(Lib.bindingPathOf("${http>/MV_X}")).toBe("/MV_X");
  });

  test("answers null for every other spelling - those are text", () => {
    // a URL, a hash, a _bind( ) without $, relative and event-parameter
    // bindings, a binding inside text, an expression
    for (const raw of [
      "/S_DATA",
      "{/S_DATA}",
      "${S_DATA}",
      "${$parameters>/value}",
      "${other>/X}",
      "x ${/S_DATA}",
      "${/A} === 'b'",
      "${/A}${/B}",
      "",
      undefined,
      { A: 1 },
    ]) {
      expect(Lib.bindingPathOf(raw)).toBeNull();
    }
  });
});

test.describe("deriveSystemType", () => {
  const { Lib } = loadLib();

  test("maps each device flag to its label, phone winning first", () => {
    expect(Lib.deriveSystemType({ phone: true, tablet: true })).toBe("phone");
    expect(Lib.deriveSystemType({ tablet: true })).toBe("tablet");
    expect(Lib.deriveSystemType({ combi: true })).toBe("combi");
  });

  test("falls back to desktop for no flags or a missing object", () => {
    expect(Lib.deriveSystemType({ desktop: true })).toBe("desktop");
    expect(Lib.deriveSystemType({})).toBe("desktop");
    expect(Lib.deriveSystemType(undefined)).toBe("desktop");
  });
});

test.describe("runCallbacks", () => {
  test("calls every callback with the given arguments", () => {
    const { Lib } = loadLib();
    const calls = [];
    Lib.runCallbacks(
      [
        (a, b) => calls.push(["one", a, b]),
        null,
        (a) => calls.push(["two", a]),
      ],
      1,
      2,
    );
    expect(calls).toEqual([
      ["one", 1, 2],
      ["two", 1],
    ]);
  });

  test("a throwing callback is logged and does not stop the others", () => {
    const { Lib, state } = loadLib();
    const calls = [];
    Lib.runCallbacks([
      () => {
        throw new Error("boom");
      },
      () => calls.push("ok"),
    ]);
    expect(calls).toEqual(["ok"]);
    expect(state.errors[0].error.message).toBe("boom");
  });

  test("tolerates a missing callback array", () => {
    const { Lib } = loadLib();
    expect(() => Lib.runCallbacks(undefined)).not.toThrow();
  });
});

test.describe("logError", () => {
  test("caps the error log at 100 entries, dropping the oldest", () => {
    const { Lib, state } = loadLib();
    for (let i = 0; i < 150; i++) Lib.logError(`error ${i}`);
    expect(state.errors.length).toBe(100);
    expect(state.errors[0].message).toBe("error 50");
    expect(state.errors[99].message).toBe("error 149");
  });

  test("stores the error object only when one was passed", () => {
    const { Lib, state } = loadLib();
    Lib.logError("plain message");
    Lib.logError("with error", new Error("boom"));
    expect(state.errors[0]).not.toHaveProperty("error");
    expect(state.errors[1].error.message).toBe("boom");
    expect(state.errors[1].ts).toBeTruthy();
  });

  // The ring is read by the developer tools alone; every entry is also
  // mirrored into sap/base/Log as a WARNING under the component "z2ui5", so
  // the browser console (at sap-ui-logLevel=WARNING or in debug mode) and
  // the support assistant see what used to be invisible without the tools.
  // Resolved with the probing require at call time: sap/base/Log is no
  // define dependency of Lib, and these specs run without UI5.
  test("mirrors every entry into sap/base/Log under the component z2ui5", () => {
    const warnings = [];
    const Log = { warning: (...a) => warnings.push(a) };
    const { Lib, state } = loadLib({
      sap: {
        ui: { require: (id) => (id === "sap/base/Log" ? Log : undefined) },
      },
    });

    Lib.logError("plain message");
    Lib.logError("with error", new Error("boom"));
    Lib.logError("with a string", "detail text");

    expect(state.errors).toHaveLength(3);
    expect(warnings).toHaveLength(3);
    expect(warnings[0]).toEqual(["plain message", undefined, "z2ui5"]);
    expect(warnings[1][0]).toBe("with error");
    expect(warnings[1][1]).toContain("boom");
    expect(warnings[1][2]).toBe("z2ui5");
    expect(warnings[2]).toEqual(["with a string", "detail text", "z2ui5"]);
  });

  test("a missing or broken UI5 log never costs the entry or the caller", () => {
    // no sap.ui.require at all (these specs, a bare bootstrap)
    const bare = loadLib();
    expect(() => bare.Lib.logError("no ui5")).not.toThrow();
    expect(bare.state.errors.map((e) => e.message)).toEqual(["no ui5"]);

    // a require that throws, and a Log without warning( )
    const throwing = loadLib({
      sap: {
        ui: {
          require: () => {
            throw new Error("loader broken");
          },
        },
      },
    });
    expect(() => throwing.Lib.logError("broken loader")).not.toThrow();
    expect(throwing.state.errors.map((e) => e.message)).toEqual([
      "broken loader",
    ]);

    const noWarning = loadLib({ sap: { ui: { require: () => ({}) } } });
    expect(() => noWarning.Lib.logError("no warning")).not.toThrow();
    expect(noWarning.state.errors.map((e) => e.message)).toEqual([
      "no warning",
    ]);
  });
});

// The control filters of a list binding, release-independently: the public
// getFilters("Control") since 1.96, the private aFilters member before it -
// and never "Application", which answers the app's own binding filters.
test.describe("controlFilters", () => {
  test("asks getFilters for the CONTROL filters where the binding has it", () => {
    const { Env } = loadEnv();
    const control = [{ sPath: "NAME" }];
    const binding = {
      aFilters: control,
      getFilters: (type) => (type === "Control" ? control : []),
    };
    expect(Env.controlFilters(binding)).toBe(control);
  });

  test("falls back to the private aFilters on a release without getFilters", () => {
    const { Env } = loadEnv();
    const control = [{ sPath: "NAME" }];
    expect(Env.controlFilters({ aFilters: control })).toBe(control);
  });

  test("answers undefined without a binding", () => {
    const { Env } = loadEnv();
    expect(Env.controlFilters(null)).toBeUndefined();
    expect(Env.controlFilters(undefined)).toBeUndefined();
  });
});

test.describe("getElementById", () => {
  const el = { id: "btn1" };

  test("resolves a known control id to its element", () => {
    const { Env } = loadEnv({ elements: { btn1: el } });
    expect(Env.getElementById("btn1")).toBe(el);
  });

  test("returns null for an empty or unknown id", () => {
    const { Env } = loadEnv({ elements: { btn1: el } });
    expect(Env.getElementById("")).toBeNull();
    expect(Env.getElementById(undefined)).toBeNull();
    expect(Env.getElementById("missing")).toBeNull();
  });
});

test.describe("getMessaging (version-independent messaging facade)", () => {
  test("prefers the sap/ui/core/Messaging module when loaded", () => {
    const { Env, sandbox } = loadEnv();
    const Messaging = { getMessageModel: () => ({}), registerObject: () => {} };
    sandbox.sap.ui.require = (name) =>
      name === "sap/ui/core/Messaging" ? Messaging : undefined;
    sandbox.sap.ui.getCore = () => {
      throw new Error("must not fall back when Messaging exists");
    };
    expect(Env.getMessaging()).toBe(Messaging);
  });

  test("falls back to the MessageManager singleton on older releases", () => {
    const { Env, sandbox } = loadEnv();
    const mm = { getMessageModel: () => ({}) };
    sandbox.sap.ui.require = () => undefined;
    sandbox.sap.ui.getCore = () => ({ getMessageManager: () => mm });
    expect(Env.getMessaging()).toBe(mm);
  });

  test("returns null when neither API exists (bare bootstrap)", () => {
    const { Env, sandbox } = loadEnv();
    sandbox.sap.ui.require = () => undefined;
    expect(Env.getMessaging()).toBeNull();
  });
});

test.describe("hasMessagingModule (warm-load gate for sap/ui/core/Messaging)", () => {
  test("true from 1.118 on", () => {
    const { Env, sandbox } = loadEnv();
    sandbox.sap.ui.version = "1.142.0";
    expect(Env.hasMessagingModule()).toBe(true);
  });

  test("false below 1.118, where the module would 404", () => {
    const { Env, sandbox } = loadEnv();
    sandbox.sap.ui.version = "1.71.0";
    expect(Env.hasMessagingModule()).toBe(false);
  });

  // The legacy-free (UI5 2.x) build drops the sap.ui.version global, so the
  // probe reads undefined on a 1.142 runtime. Answering "false" there would
  // switch off the warm-load on the one build whose ONLY messaging API is
  // sap/ui/core/Messaging - message> model and handleValidation would go
  // silently dead. An unreadable version therefore means "modern".
  test("true when the version global is absent (legacy-free build)", () => {
    const { Env, sandbox } = loadEnv();
    delete sandbox.sap.ui.version;
    expect(Env.hasMessagingModule()).toBe(true);
  });

  test("true when the version is unparsable", () => {
    const { Env, sandbox } = loadEnv();
    sandbox.sap.ui.version = "not-a-version";
    expect(Env.hasMessagingModule()).toBe(true);
  });
});

// UI5 1.71 to 1.82 process a fragment synchronously and eval every control
// module that is not loaded yet - refused by the default CSP, which has no
// 'unsafe-eval'. The popup and popover loads require those modules first.
test.describe("fragment control preload (UI5 1.71 to 1.82)", () => {
  const XML =
    '<core:FragmentDefinition xmlns:core="sap.ui.core" xmlns="sap.m" ' +
    'xmlns:l=\'sap.ui.layout\' xmlns:t="sap.ui.table" xmlns:z2ui5="z2ui5.cc">' +
    '<Dialog title="x"><content><l:VerticalLayout><Text text="a"/></l:VerticalLayout>' +
    '<t:Table><t:columns><t:Column><Label text="c"/><t:template><Text text="v"/>' +
    "</t:template></t:Column></t:columns></t:Table><z2ui5:Dirty/></content>" +
    "<buttons><Button/></buttons></Dialog></core:FragmentDefinition>";

  test("gated to the releases whose fragment processing is synchronous", () => {
    const { Env, sandbox } = loadEnv();
    for (const [version, sync] of [
      ["1.71.81", true],
      ["1.82.2", true],
      ["1.84.0", false],
      ["1.120.50", false],
      ["2.0.0", false],
    ]) {
      sandbox.sap.ui.version = version;
      expect(Env.fragmentLoadsSync(), version).toBe(sync);
    }
    delete sandbox.sap.ui.version;
    expect(Env.fragmentLoadsSync()).toBe(false);
  });

  test("maps every control element to its module, skipping aggregations", () => {
    const { Env } = loadEnv();
    expect(Env.fragmentControlModules(XML).sort()).toEqual([
      "sap/m/Button",
      "sap/m/Dialog",
      "sap/m/Label",
      "sap/m/Text",
      "sap/ui/layout/VerticalLayout",
      "sap/ui/table/Column",
      "sap/ui/table/Table",
      "z2ui5/cc/Dirty",
    ]);
  });

  test("requires them asynchronously on 1.71 to 1.82", async () => {
    const { Env, sandbox } = loadEnv();
    sandbox.sap.ui.version = "1.71.81";
    const required = [];
    sandbox.sap.ui.require = (modules, onLoad) => {
      required.push(...modules);
      onLoad();
    };
    await Env.preloadFragmentModules(XML);
    expect(required).toContain("sap/ui/table/Table");
  });

  test("does nothing from 1.84 on", async () => {
    const { Env, sandbox } = loadEnv();
    sandbox.sap.ui.version = "1.120.50";
    sandbox.sap.ui.require = () => {
      throw new Error("must not be reached");
    };
    await Env.preloadFragmentModules(XML);
  });

  test("a module that fails to load is logged, never thrown", async () => {
    const { Env, sandbox, state } = loadEnv({ state: { errors: [] } });
    sandbox.sap.ui.version = "1.71.81";
    sandbox.sap.ui.require = (_modules, _onLoad, onError) =>
      onError(new Error("404"));
    await Env.preloadFragmentModules(XML);
    expect(state.errors.length).toBe(1);
  });
});

// Env.loadViewLibraries - the libraries a view names, loaded as preload
// bundles before the view is built (actions/Slots): one request per
// library instead of one per control. Each xmlns is mapped to the library
// of the distribution it lies under (sap-ui-version.json, through
// sap/ui/VersionInfo), a library loaded already is skipped, the rest go
// through sap/ui/core/Lib.load from 1.118 on and the core's loadLibraries
// before - and what was tried is remembered for the page.
test.describe("loadViewLibraries (library preloads of a view)", () => {
  const VIEW = `<mvc:View xmlns="sap.m" xmlns:mvc="sap.ui.core.mvc"
    xmlns:core="sap.ui.core" xmlns:t="sap.ui.table" xmlns:f="sap.ui.layout.form"
    xmlns:z2ui5="z2ui5.cc" xmlns:cd="http://schemas.sap.com/sapui5/extension/sap.ui.core.CustomData/1"
    xmlns:tpl="http://schemas.sap.com/sapui5/extension/sap.ui.core.template/1">
    <t:Table/><f:SimpleForm/><z2ui5:Dirty/></mvc:View>`;
  const LIBRARIES = [
    "sap.m",
    "sap.ui.core",
    "sap.ui.layout",
    "sap.ui.table",
    "sap.uxap",
  ];
  const versionInfo = (libraries = LIBRARIES) => ({
    load: async () => ({
      version: "1.144.0",
      libraries: libraries.map((name) => ({ name })),
    }),
  });

  // the modern loader: sap/ui/core/Lib with all( ) and load( )
  function modern(loaded = ["sap.m", "sap.ui.core"], failing = []) {
    const loads = [];
    const Library = {
      all: () => Object.fromEntries(loaded.map((name) => [name, {}])),
      load: ({ name }) => {
        loads.push(name);
        if (failing.includes(name)) return Promise.reject(new Error("404"));
        loaded.push(name);
        return Promise.resolve({});
      },
    };
    return {
      loads,
      sap: {
        ui: {
          require: (id) => (id === "sap/ui/core/Lib" ? Library : undefined),
        },
      },
    };
  }

  test("reads the dotted xmlns namespaces of a view, not the frontend's own", () => {
    const { Env } = loadEnv();
    expect(Env.viewNamespaces(VIEW).sort()).toEqual([
      "sap.m",
      "sap.ui.core",
      "sap.ui.core.mvc",
      "sap.ui.layout.form",
      "sap.ui.table",
    ]);
    expect(Env.viewNamespaces("")).toEqual([]);
    expect(Env.viewNamespaces(undefined)).toEqual([]);
  });

  test("loads the libraries the view names and nothing loaded already", async () => {
    const ui = modern();
    const { Env } = loadEnv({ versionInfo: versionInfo(), sap: ui.sap });
    await Env.loadViewLibraries(VIEW);
    // sap.ui.layout.form is a namespace OF sap.ui.layout; sap.ui.core.mvc
    // lies under a loaded library
    expect(ui.loads.sort()).toEqual(["sap.ui.layout", "sap.ui.table"]);
  });

  test("asks once per page: a second view with the same namespaces loads nothing", async () => {
    const ui = modern();
    const { Env } = loadEnv({ versionInfo: versionInfo(), sap: ui.sap });
    await Env.loadViewLibraries(VIEW);
    await Env.loadViewLibraries(VIEW);
    await Env.loadViewLibraries(
      `<mvc:View xmlns:t="sap.ui.table"><t:Table/></mvc:View>`,
    );
    expect(ui.loads).toHaveLength(2);
    // a namespace of another library is asked - and that library loaded
    await Env.loadViewLibraries(
      `<core:FragmentDefinition xmlns:uxap="sap.uxap"/>`,
    );
    expect(ui.loads).toContain("sap.uxap");
  });

  // The library of a namespace used to be recorded before its load had
  // finished: a second view naming it meanwhile skipped the wait and was
  // built against a library whose preload had not arrived
  test("a second view during the load waits for the load in flight", async () => {
    let finish;
    const loads = [];
    const Library = {
      all: () => ({ "sap.m": {}, "sap.ui.core": {} }),
      load: ({ name }) => {
        loads.push(name);
        return new Promise((resolve) => {
          finish = resolve;
        });
      },
    };
    const sap = {
      ui: { require: (id) => (id === "sap/ui/core/Lib" ? Library : undefined) },
    };
    const { Env } = loadEnv({ versionInfo: versionInfo(), sap });
    const TABLE = `<mvc:View xmlns:t="sap.ui.table"><t:Table/></mvc:View>`;
    const done = [];
    const first = Env.loadViewLibraries(TABLE).then(() => done.push("first"));
    // let the first call reach the load itself
    await new Promise((resolve) => setTimeout(resolve, 0));
    expect(typeof finish).toBe("function");
    const second = Env.loadViewLibraries(TABLE).then(() => done.push("second"));
    await new Promise((resolve) => setTimeout(resolve, 0));
    expect(loads).toEqual(["sap.ui.table"]);
    expect(done).toEqual([]);
    finish({});
    await Promise.all([first, second]);
    expect(done.sort()).toEqual(["first", "second"]);
    expect(loads).toEqual(["sap.ui.table"]);
  });

  test("a namespace in no library of the distribution is left to the view", async () => {
    const ui = modern();
    const { Env } = loadEnv({ versionInfo: versionInfo(), sap: ui.sap });
    await Env.loadViewLibraries(
      `<mvc:View xmlns:my="my.custom.lib"><my:Thing/></mvc:View>`,
    );
    expect(ui.loads).toEqual([]);
  });

  test("without a version info the namespace itself is tried, and a failure is swallowed", async () => {
    const ui = modern([], ["sap.ui.layout.form"]);
    const { Env, state } = loadEnv({ state: { errors: [] }, sap: ui.sap });
    await Env.loadViewLibraries(VIEW);
    expect(ui.loads.sort()).toEqual([
      "sap.m",
      "sap.ui.core",
      "sap.ui.core.mvc",
      "sap.ui.layout.form",
      "sap.ui.table",
    ]);
    expect(state.errors).toEqual([]);
    // tried once - not again
    await Env.loadViewLibraries(VIEW);
    expect(ui.loads).toHaveLength(5);
  });

  test("falls back to the core's loadLibraries on the 1.71 floor", async () => {
    const loads = [];
    const sap = {
      ui: {
        require: () => undefined,
        getCore: () => ({
          getLoadedLibraries: () => ({ "sap.m": {}, "sap.ui.core": {} }),
          loadLibraries: (names, options) => {
            loads.push([names, options]);
            return Promise.resolve();
          },
        }),
      },
    };
    const { Env } = loadEnv({ versionInfo: versionInfo(), sap });
    await Env.loadViewLibraries(VIEW);
    expect(loads.sort()).toEqual([
      [["sap.ui.layout"], { async: true }],
      [["sap.ui.table"], { async: true }],
    ]);
  });

  test("a bare bootstrap without a loader API does nothing and never throws", async () => {
    const { Env } = loadEnv({ sap: { ui: { require: () => undefined } } });
    await Env.loadViewLibraries(VIEW);
  });
});

test.describe("getTextPath (ancestor-text breadcrumb of a control)", () => {
  const { Lib } = loadLib();

  // a menu item chain: Menu > "Create New Site" > "Official Store". The Menu
  // itself has no getText, which is exactly where the walk has to stop.
  function item(text, parent) {
    return { getText: () => text, getParent: () => parent };
  }

  test("joins the item's own text with its ancestors', outermost first", () => {
    const root = { getParent: () => null }; // sap.m.Menu - no getText
    const level1 = item("Create New Site", root);
    expect(Lib.getTextPath(item("Official Store", level1))).toBe(
      "Create New Site > Official Store",
    );
  });

  test("a leaf without ancestors is just its own text", () => {
    expect(Lib.getTextPath(item("Save", { getParent: () => null }))).toBe(
      "Save",
    );
  });

  test("takes a custom separator and skips empty texts", () => {
    const top = item("A", { getParent: () => null });
    const middle = item("", top);
    expect(Lib.getTextPath(item("C", middle), " / ")).toBe("A / C");
  });

  test("returns an empty string for a control without getText", () => {
    expect(Lib.getTextPath({ getParent: () => null })).toBe("");
    expect(Lib.getTextPath(null)).toBe("");
  });

  test("survives a cyclic parent chain", () => {
    const node = { getText: () => "X", getParent: () => node };
    expect(Lib.getTextPath(node).split(" > ").length).toBe(100);
  });
});

test.describe("isTextInput / readCaret (caret capture)", () => {
  const { Lib } = loadLib();

  const field = (tagName, start, end) => ({
    tagName,
    selectionStart: start,
    selectionEnd: end,
  });

  test("recognizes input and textarea only", () => {
    expect(Lib.isTextInput(field("INPUT"))).toBe(true);
    expect(Lib.isTextInput(field("TEXTAREA"))).toBe(true);
    expect(Lib.isTextInput(field("BUTTON"))).toBe(false);
    expect(Lib.isTextInput(null)).toBe(false);
    expect(Lib.isTextInput(undefined)).toBe(false);
  });

  test("reads the caret of a text field", () => {
    expect(Lib.readCaret(field("INPUT", 2, 5))).toEqual({ start: 2, end: 5 });
    expect(Lib.readCaret(field("TEXTAREA", 0, 0))).toEqual({
      start: 0,
      end: 0,
    });
  });

  test("returns null for a non-text element", () => {
    expect(Lib.readCaret(field("BUTTON", 1, 1))).toBeNull();
    expect(Lib.readCaret(null)).toBeNull();
  });

  // A caret at 0 must stay distinguishable from "no caret" - reporting the
  // missing one as 0 would snap the cursor to the far left on restore.
  test("returns null when the field exposes no selection", () => {
    expect(Lib.readCaret(field("INPUT", null, null))).toBeNull();
    expect(Lib.readCaret(field("INPUT", undefined, undefined))).toBeNull();
  });

  test("returns null when reading the selection throws", () => {
    const hostile = {
      tagName: "INPUT",
      get selectionStart() {
        throw new Error("unsupported input type");
      },
    };
    expect(Lib.readCaret(hostile)).toBeNull();
  });
});

test.describe("claimOnce (companion-control wiring guard)", () => {
  const { CcLib } = loadCcLib();

  const control = () => {
    const props = { checkInit: false };
    return {
      getProperty: (name) => props[name],
      setProperty: (name, value) => {
        props[name] = value;
      },
      props,
    };
  };

  test("claims on the first render that resolved a target", () => {
    const owner = control();
    expect(CcLib.claimOnce(owner, { id: "target" })).toBe(true);
    expect(owner.props.checkInit).toBe(true);
  });

  test("never claims twice - the render hook fires every roundtrip", () => {
    const owner = control();
    const target = { id: "target" };
    expect(CcLib.claimOnce(owner, target)).toBe(true);
    expect(CcLib.claimOnce(owner, target)).toBe(false);
    expect(CcLib.claimOnce(owner, target)).toBe(false);
  });

  test("does not claim while the target is still unresolved", () => {
    const owner = control();
    expect(CcLib.claimOnce(owner, null)).toBe(false);
    expect(owner.props.checkInit).toBe(false);
    // ... and still claims once the target shows up on a later render
    expect(CcLib.claimOnce(owner, { id: "target" })).toBe(true);
  });
});

// Lib.byteLength - the request size in bytes (Server.readHttp's
// lastRequestBytes, the recorder's fallback): TextEncoder in every browser
// the frontend runs in, the Blob size and the plain length for a host
// without one.
test.describe("byteLength (UTF-8 size of a string)", () => {
  // 1 + 2 + 3 + 4 bytes in 5 UTF-16 code units
  const text = "a\u00e4\u20ac\ud83d\ude00";

  test("counts UTF-8 bytes through TextEncoder", () => {
    const { Lib } = loadLib({ TextEncoder });
    expect(Lib.byteLength(text)).toBe(10);
    expect(Lib.byteLength("")).toBe(0);
  });

  test("falls back to the Blob size without TextEncoder", () => {
    const { Lib } = loadLib({ Blob });
    expect(Lib.byteLength(text)).toBe(10);
  });

  test("falls back to the length when neither exists", () => {
    const { Lib } = loadLib();
    expect(Lib.byteLength(text)).toBe(5);
  });

  // Lib.lazyByteLength - what Server.readHttp parks on the state: the
  // count is a copy of the body, so it is taken on the first call only
  test("lazyByteLength counts on the first call and remembers", () => {
    let encodes = 0;
    class CountingEncoder extends TextEncoder {
      encode(value) {
        encodes += 1;
        return super.encode(value);
      }
    }
    const { Lib } = loadLib({ TextEncoder: CountingEncoder });
    const measure = Lib.lazyByteLength(text);
    expect(encodes).toBe(0);
    expect(measure()).toBe(10);
    expect(measure()).toBe(10);
    expect(encodes).toBe(1);
  });
});

// The two roundtrip helpers core/Server.js and View1.controller.js each
// carried a copy of: the busy overlay and the drop of the events kept back.
test.describe("showBusy / hideBusy / dropQueuedEvents", () => {
  test("the global indicator on an owned page, the component's area on a host's", () => {
    const calls = [];
    const busyIndicator = {
      show: (delay) => calls.push(["show", delay]),
      hide: () => calls.push(["hide"]),
    };
    const { Lib, ctx } = loadLib({ busyIndicator });
    Lib.showBusy(ctx, 0);
    Lib.hideBusy(ctx);
    expect(calls).toEqual([["show", 0], ["hide"]]);

    const root = { calls: [], isDestroyed: () => false };
    root.setBusyIndicatorDelay = (d) => root.calls.push(["delay", d]);
    root.setBusy = (b) => root.calls.push(["busy", b]);
    ctx.state.ownsPage = false;
    ctx.state.oApp = root;
    Lib.showBusy(ctx, 0);
    Lib.hideBusy(ctx);
    expect(root.calls).toEqual([
      ["delay", 0],
      ["busy", true],
      ["busy", false],
    ]);
    expect(calls).toHaveLength(2);
  });

  test("every kind of kept event goes", () => {
    const { Lib, state } = loadLib({
      state: {
        oQueuedEvent: { args: [] },
        oTickQueuedEvent: { args: [] },
        oQueuedWindow: { "/T": {} },
        aRenderEvents: [{ args: [] }],
        timerRepeat: { event: "POLL" },
      },
    });
    Lib.dropQueuedEvents(state);
    expect(state.oQueuedEvent).toBeNull();
    expect(state.oTickQueuedEvent).toBeNull();
    expect(state.oQueuedWindow).toBeNull();
    expect(state.aRenderEvents).toEqual([]);
    // the timer is not an event: its callers decide on it
    expect(state.timerRepeat).toEqual({ event: "POLL" });
  });
});
