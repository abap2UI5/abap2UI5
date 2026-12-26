// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { loadLib, withSpecController } = require("./loadLibModule");

// Tests the URL-shaped handlers of core/actions/Browser.js - the actions
// that can navigate away or hand data out of the app, through the REAL
// Lib validators (loadLibModule), so what is pinned here is the shipped
// guard chain, not a stub's opinion of it:
//   DOWNLOAD_B64_FILE  protocol guard, active data: MIME block, filename
//                      sanitizer, active file extension block, a
//                      cross-origin URL in a tab of its own, the
//                      attach-click-remove anchor dance
//   OPEN_NEW_TAB       same-origin guard, opened with noopener,noreferrer
//   URLHELPER          CR/LF header-injection block (message texts exempt),
//                      REDIRECT protocol
//                      guard (external http/https allowed, schemes not)
//   LOCATION_RELOAD    same-origin guard before the navigation
//   SYSTEM_LOGOUT      the launchpad logout, the BSP terminate iframe with
//                      its load / safety-net finish, the ICF logoff fallback
//   PLAY_AUDIO         protocol guard, a rejected play( ) caught into the log
//   SET_FAVICON        URL guard, which <link> is written (the one the page
//                      has, never a second), a page that is not the
//                      component's left alone
// `pathname` is the page's path (a BSP path switches SYSTEM_LOGOUT to the
// iframe terminate), `oLaunchpad` the launchpad record of the context,
// `head` the <link> elements the page starts with.
function load({ pathname = "/sap/z2ui5", oLaunchpad = null, head = [], storageRefuses = false } = {}) {
  // The real Lib: its sandbox origin anchors the same-origin checks.
  const { Lib, state: libState, ctx } = loadLib({ state: { oLaunchpad } });

  const boxErrors = [];
  const urlHelperCalls = [];
  const anchors = [];
  const frames = [];
  const bodyOps = [];
  const opened = [];
  const timers = [];
  const audios = [];

  const historyBacks = [];
  const navBacks = [];
  const stores = [];
  const links = head;
  const createdLinks = [];
  const documentStub = {
    head: {
      // ~= matches one entry of the whitespace-separated rel list, which
      // is the selector SET_FAVICON uses.
      querySelector: (sel) => {
        expect(sel).toBe('link[rel~="icon"]');
        return (
          links.find((l) => String(l.rel).split(/\s+/).includes("icon")) ?? null
        );
      },
      // appendChild is on the same head object the action queried.
      appendChild: (el) => links.push(el),
    },
    createElement: (tag) => {
      if (tag === "link") {
        const link = { tagName: "LINK", rel: "", href: "" };
        createdLinks.push(link);
        return link;
      }
      const el = {
        tagName: tag.toUpperCase(),
        href: "",
        src: "",
        style: {},
        download: undefined,
        clicks: 0,
        listeners: {},
        removed: false,
        click() {
          this.clicks += 1;
        },
        addEventListener(type, fn) {
          this.listeners[type] = fn;
        },
        remove() {
          this.removed = true;
        },
      };
      if (tag === "a") anchors.push(el);
      if (tag === "iframe") frames.push(el);
      return el;
    },
    body: {
      appendChild: (el) => bodyOps.push(["append", el]),
      removeChild: (el) => bodyOps.push(["remove", el]),
    },
  };
  const location = { origin: "http://localhost:3000", pathname, href: "" };
  // what a play( ) answers is decided per test (playResult), so both the
  // autoplay-policy rejection and the synchronous throw are reachable
  let playResult = () => Promise.resolve();
  class Audio {
    constructor(src) {
      this.src = src;
      audios.push(this);
    }
    play() {
      return playResult(this);
    }
  }

  const { module: Browser } = loadModule("core/actions/Browser.js", {
    deps: {
      "sap/m/MessageBox": { error: (msg) => boxErrors.push(msg) },
      "sap/m/library": {
        URLHelper: {
          redirect: (...a) => urlHelperCalls.push(["redirect", ...a]),
          triggerEmail: (...a) => urlHelperCalls.push(["triggerEmail", ...a]),
          triggerSms: (...a) => urlHelperCalls.push(["triggerSms", ...a]),
          triggerTel: (...a) => urlHelperCalls.push(["triggerTel", ...a]),
          // the URI builders as 1.71 has them, reduced to what the specs
          // read: every field encoded, the number cut to its digits
          normalizeEmail: (email, subject, body, cc, bcc) => {
            const q = [];
            if (subject) q.push(`subject=${encodeURIComponent(subject)}`);
            if (body) q.push(`body=${encodeURIComponent(body)}`);
            if (bcc) q.push(`bcc=${encodeURIComponent(bcc)}`);
            if (cc) q.push(`cc=${encodeURIComponent(cc)}`);
            return `mailto:${email ? encodeURIComponent(email) : ""}${
              q.length ? `?${q.join("&")}` : ""
            }`;
          },
          normalizeSms: (tel) =>
            `sms:${typeof tel === "string" ? tel.replace(/[^0-9+*#]/g, "") : ""}`,
        },
      },
      // Records what STORE_DATA built and wrote; Type mirrors the two
      // members sap/ui/util/Storage really carries.
      "sap/ui/util/Storage": Object.assign(
        class {
          constructor(storageType, prefix) {
            stores.push({ storageType, prefix, ops: [] });
            this._ops = stores[stores.length - 1].ops;
          }
          put(key, value) {
            this._ops.push(["put", key, value]);
            return !storageRefuses;
          }
          remove(key) {
            this._ops.push(["remove", key]);
          }
        },
        { Type: { local: "local", session: "session" } },
      ),
      "z2ui5/core/Router": {
        navBack: (_ctx, fallback) => navBacks.push(fallback),
      },
      "z2ui5/core/Lib": Lib,
      // STORE_DATA resolves a model-path payload the way SET_SIZE_LIMIT
      // does - through the TRACKED framework model when there is one
      "z2ui5/core/ViewSlots": {
        trackedModel: (owner) => owner?.__tracked,
        responseModel: (_ctx, c) => {
          const v = c?.getView?.();
          return v?.__tracked ?? v?.getModel?.();
        },
      },
    },
    sandbox: {
      document: documentStub,
      Audio,
      // the 1.5 s safety net of the BSP terminate is recorded, not waited for
      setTimeout: (fn, ms) => {
        timers.push({ fn, ms });
        return timers.length;
      },
      window: {
        // same origin the real Lib resolves against (loadLibModule)
        location,
        history: { back: () => historyBacks.push(1) },
        // a browser answers null for a "noopener" open - there is no
        // window handle to reach back to, which is the point
        open: (url, target, features) => {
          opened.push({ url, target, features });
          return null;
        },
      },
    },
  });

  return {
    // the handlers read the context off the calling controller; the
    // specs' bare fixtures get the spec's one
    handlers: withSpecController(Browser.handlers, ctx).handlers,
    stores,
    historyBacks,
    navBacks,
    anchors,
    frames,
    bodyOps,
    opened,
    boxErrors,
    urlHelperCalls,
    location,
    timers,
    audios,
    links,
    createdLinks,
    setPlayResult: (fn) => {
      playResult = fn;
    },
    errors: () => (libState.errors || []).map((e) => e.message),
    Lib,
    ctx,
    document: documentStub,
  };
}

test.describe("LOCATION_RELOAD", () => {
  test("a same-origin URL is navigated to", () => {
    const { handlers, location, boxErrors } = load();
    handlers.LOCATION_RELOAD(null, ["LOCATION_RELOAD", "/sap/z2ui5?app=x"]);
    expect(location.href).toBe("/sap/z2ui5?app=x");
    expect(boxErrors).toEqual([]);
  });

  test("a cross-origin or javascript: URL is refused with a MessageBox", () => {
    const { handlers, location, boxErrors } = load();
    handlers.LOCATION_RELOAD(null, [
      "LOCATION_RELOAD",
      "https://evil.example/",
    ]);
    handlers.LOCATION_RELOAD(null, ["LOCATION_RELOAD", "javascript:alert(1)"]);
    expect(location.href).toBe("");
    expect(boxErrors).toHaveLength(2);
    expect(boxErrors[0]).toContain("Invalid redirect URL");
  });
});

test.describe("SYSTEM_LOGOUT", () => {
  test("outside a BSP path it goes straight to the ICF logoff", () => {
    const { handlers, location, frames } = load();
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT"]);
    expect(frames).toEqual([]);
    expect(location.href).toBe("/sap/public/bc/icf/logoff");
  });

  test("an explicit same-origin logout URL replaces the ICF one", () => {
    const { handlers, location } = load();
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT", "/sap/bc/logoff?x=1"]);
    expect(location.href).toBe("/sap/bc/logoff?x=1");
  });

  test("a cross-origin logout URL is refused with a MessageBox", () => {
    const { handlers, location, boxErrors } = load();
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT", "https://evil.example/out"]);
    expect(location.href).toBe("");
    expect(boxErrors[0]).toContain("Invalid logout URL");
  });

  test("inside the launchpad its own logout wins when no URL is given", () => {
    const logouts = [];
    const { handlers, location } = load({
      oLaunchpad: { Container: { logout: () => logouts.push(1) } },
    });
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT"]);
    expect(logouts).toEqual([1]);
    expect(location.href).toBe("");

    // an EXPLICIT URL is the app's decision and bypasses the shell; an
    // empty string is "no URL" for both branches
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT", ""]);
    expect(logouts).toEqual([1, 1]);
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT", "/sap/bc/logoff"]);
    expect(logouts).toEqual([1, 1]);
    expect(location.href).toBe("/sap/bc/logoff");
  });

  test("a throwing launchpad logout falls back to the redirect", () => {
    const { handlers, location, errors } = load({
      oLaunchpad: {
        Container: {
          logout: () => {
            throw new Error("shell gone");
          },
        },
      },
    });
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT"]);
    expect(errors()).toContain("SYSTEM_LOGOUT: ushell logout failed");
    expect(location.href).toBe("/sap/public/bc/icf/logoff");
  });

  // Hosted as a BSP application the ICF logoff alone leaves the stateful
  // BSP context alive: a hidden iframe first hits the BSP path with
  // ?sap-sessioncmd=logoff, and the redirect follows its load
  test("on a BSP path the terminate iframe loads first, then the redirect", () => {
    const { handlers, location, frames, bodyOps, timers } = load({
      pathname: "/sap/bc/bsp/sap/z2ui5/index.html",
    });
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT"]);

    expect(frames).toHaveLength(1);
    const frame = frames[0];
    expect(frame.src).toBe(
      "/sap/bc/bsp/sap/z2ui5/index.html?sap-sessioncmd=logoff",
    );
    expect(frame.style.display).toBe("none");
    expect(bodyOps).toEqual([["append", frame]]);
    // nothing navigates before the terminate answered
    expect(location.href).toBe("");
    expect(timers.map((t) => t.ms)).toEqual([1500]);

    frame.listeners.load();
    expect(frame.removed).toBe(true);
    expect(location.href).toBe("/sap/public/bc/icf/logoff");

    // the safety net firing afterwards is a no-op: one finish
    location.href = "";
    timers[0].fn();
    expect(location.href).toBe("");
  });

  test("the safety net redirects when the terminate never answers", () => {
    const { handlers, location, frames, timers } = load({
      pathname: "/sap/bc/bsp/sap/z2ui5/index.html",
    });
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT", "/sap/bc/logoff"]);
    expect(location.href).toBe("");

    timers[0].fn();
    expect(frames[0].removed).toBe(true);
    expect(location.href).toBe("/sap/bc/logoff");
    // ... and the late load event is the same no-op
    location.href = "";
    frames[0].listeners.load();
    expect(location.href).toBe("");
  });

  test("a refused logout URL still removes the iframe - no leak per attempt", () => {
    const { handlers, location, frames, boxErrors } = load({
      pathname: "/sap/bc/bsp/sap/z2ui5/index.html",
    });
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT", "https://evil.example/out"]);
    frames[0].listeners.load();
    expect(frames[0].removed).toBe(true);
    expect(location.href).toBe("");
    expect(boxErrors[0]).toContain("Invalid logout URL");
  });

  test("an iframe the document refuses is logged and the redirect still runs", () => {
    const env = load({ pathname: "/sap/bc/bsp/sap/z2ui5/index.html" });
    const { handlers, location, errors } = env;
    // body.appendChild throws (a document torn down mid-logout)
    env.bodyOps.push = () => {
      throw new Error("no body");
    };
    handlers.SYSTEM_LOGOUT({}, ["SYSTEM_LOGOUT"]);
    expect(errors()).toContain("SYSTEM_LOGOUT: BSP terminate iframe failed");
    expect(location.href).toBe("/sap/public/bc/icf/logoff");
  });
});

test.describe("PLAY_AUDIO", () => {
  test("a same-origin, a cross-origin http(s) and a data: source play", () => {
    const { handlers, audios, errors } = load();
    handlers.PLAY_AUDIO(null, ["PLAY_AUDIO", "/sounds/ping.mp3"]);
    handlers.PLAY_AUDIO(null, ["PLAY_AUDIO", "https://cdn.example/ping.mp3"]);
    handlers.PLAY_AUDIO(null, ["PLAY_AUDIO", "data:audio/mp3;base64,QQ=="]);
    expect(audios.map((a) => a.src)).toEqual([
      "/sounds/ping.mp3",
      "https://cdn.example/ping.mp3",
      "data:audio/mp3;base64,QQ==",
    ]);
    expect(errors()).toEqual([]);
  });

  test("an active scheme and an empty source are blocked before any Audio exists", () => {
    const { handlers, audios, errors } = load();
    handlers.PLAY_AUDIO(null, ["PLAY_AUDIO", "javascript:alert(1)"]);
    handlers.PLAY_AUDIO(null, ["PLAY_AUDIO", ""]);
    expect(audios).toEqual([]);
    expect(
      errors().filter((m) => m === "PLAY_AUDIO: blocked unsafe audio URL"),
    ).toHaveLength(2);
  });

  test("a play( ) rejected by the autoplay policy is logged, never unhandled", async () => {
    const { handlers, errors, setPlayResult } = load();
    setPlayResult(() => Promise.reject(new Error("NotAllowedError")));
    handlers.PLAY_AUDIO(null, ["PLAY_AUDIO", "/sounds/ping.mp3"]);
    await new Promise((r) => setTimeout(r, 0));
    expect(errors()).toContain("PLAY_AUDIO: failed for '/sounds/ping.mp3'");
  });

  test("a play( ) that throws synchronously is logged the same way", () => {
    const { handlers, errors, setPlayResult } = load();
    setPlayResult(() => {
      throw new Error("no audio device");
    });
    handlers.PLAY_AUDIO(null, ["PLAY_AUDIO", "/sounds/ping.mp3"]);
    expect(errors()).toContain("PLAY_AUDIO: failed for '/sounds/ping.mp3'");
  });

  test("a play( ) that answers nothing (an old engine) is fine", () => {
    const { handlers, errors, setPlayResult } = load();
    setPlayResult(() => undefined);
    handlers.PLAY_AUDIO(null, ["PLAY_AUDIO", "/sounds/ping.mp3"]);
    expect(errors()).toEqual([]);
  });
});

test.describe("HASH_BACK", () => {
  test("hands the back decision to the router, nothing else", () => {
    // the app-side onNavBack of a UI5 router app's back button: Router.navBack
    // owns the whole go(-1)-or-fallback decision (only the router touches the
    // hash), this handler only forwards
    const { handlers, navBacks, historyBacks, opened, boxErrors } = load();
    handlers.HASH_BACK({}, ["HASH_BACK"]);
    expect(navBacks).toEqual([undefined]);
    expect(historyBacks).toEqual([]);
    expect(opened).toEqual([]);
    expect(boxErrors).toEqual([]);
  });

  test("the optional fallback hash travels along", () => {
    const { handlers, navBacks } = load();
    handlers.HASH_BACK({}, ["HASH_BACK", "/home"]);
    expect(navBacks).toEqual(["/home"]);
  });
});

// The write half of the browser-storage pair; the read half is the
// cc/Storage control (node/tests/storage.spec.js). Both resolve the type
// the same way, which is the point: a write that lands in another store
// than the read is a value nobody ever sees again.
test.describe("STORE_DATA", () => {
  test("the type is matched case-insensitively", () => {
    const { handlers, stores } = load();
    handlers.STORE_DATA(null, [
      "STORE_DATA",
      { TYPE: "LOCAL", PREFIX: "p", KEY: "k", VALUE: "v" },
    ]);
    expect(stores).toHaveLength(1);
    expect(stores[0].storageType).toBe("local");
    expect(stores[0].ops).toEqual([["put", "k", "v"]]);
  });

  test("an unknown type is logged and written to the session store", () => {
    const { handlers, stores, errors } = load();
    handlers.STORE_DATA(null, [
      "STORE_DATA",
      { TYPE: "cookie", PREFIX: "p", KEY: "k", VALUE: "v" },
    ]);
    expect(stores[0].storageType).toBe("session");
    expect(errors().some((m) => m.includes("unknown type 'cookie'"))).toBe(
      true,
    );
  });

  test("a write the browser refuses is logged", () => {
    const { handlers, errors } = load({ storageRefuses: true });
    handlers.STORE_DATA(null, [
      "STORE_DATA",
      { TYPE: "local", PREFIX: "p", KEY: "k", VALUE: "v" },
    ]);
    expect(errors().some((m) => m.includes("refused key 'k'"))).toBe(true);
  });

  test("an empty value removes the key instead of storing it", () => {
    const { handlers, stores, errors } = load();
    handlers.STORE_DATA(null, [
      "STORE_DATA",
      { TYPE: "session", PREFIX: "p", KEY: "k", VALUE: "" },
    ]);
    expect(stores[0].ops).toEqual([["remove", "k"]]);
    expect(errors()).toEqual([]);
  });

  // A follow-up action queued from a HANDLER carries the payload as the model
  // PATH of the structure: ACTIONS is pure data, so the `${/S_STORAGE}` that
  // a view wire has UI5 resolve at view-build time arrives here as a literal
  // string. Before it was read as a path, every field destructured to
  // undefined and the write was a silent no-op - the samples-controls
  // Shopping Cart demo wrote its cart on every change and stored nothing.
  const controllerWithModel = (data, tracked) => {
    const model = { getProperty: (path) => data[path] };
    const view = { getModel: () => (tracked ? undefined : model) };
    if (tracked) view.__tracked = model;
    return { getView: () => view };
  };

  for (const raw of ["${/S_STORAGE}", "{/S_STORAGE}", "/S_STORAGE"]) {
    test(`the payload '${raw}' is resolved against the view model`, () => {
      const { handlers, stores, errors } = load();
      const oController = controllerWithModel({
        "/S_STORAGE": {
          TYPE: "local",
          PREFIX: "",
          KEY: "CART",
          VALUE: { A: 1 },
        },
      });
      handlers.STORE_DATA(oController, ["STORE_DATA", raw]);
      expect(stores).toHaveLength(1);
      expect(stores[0].storageType).toBe("local");
      expect(stores[0].ops).toEqual([["put", "CART", { A: 1 }]]);
      expect(errors()).toEqual([]);
    });
  }

  // switch_default_model: _bind( ) renders {http>/S_STORAGE} and the
  // framework model is the named one - the payload was refused as "neither
  // a payload nor a model path" and the cart stored nothing
  for (const raw of ["{http>/S_STORAGE}", "${http>/S_STORAGE}"]) {
    test(`the switch-mode payload '${raw}' is read from the tracked model`, () => {
      const { handlers, stores, errors } = load();
      const oController = controllerWithModel(
        {
          "/S_STORAGE": { TYPE: "local", PREFIX: "", KEY: "CART", VALUE: "v" },
        },
        true,
      );
      handlers.STORE_DATA(oController, ["STORE_DATA", raw]);
      expect(stores[0].ops).toEqual([["put", "CART", "v"]]);
      expect(errors()).toEqual([]);
    });
  }

  test("the TRACKED model wins over the default one", () => {
    const { handlers, stores } = load();
    const oController = controllerWithModel(
      { "/S_STORAGE": { TYPE: "local", PREFIX: "", KEY: "CART", VALUE: "v" } },
      true,
    );
    handlers.STORE_DATA(oController, ["STORE_DATA", "${/S_STORAGE}"]);
    expect(stores[0].ops).toEqual([["put", "CART", "v"]]);
  });

  test("a string that is no model path is logged, not written", () => {
    const { handlers, stores, errors } = load();
    handlers.STORE_DATA(controllerWithModel({}), ["STORE_DATA", "S_STORAGE"]);
    expect(stores).toEqual([]);
    expect(
      errors().some((m) => m.includes("is neither a payload nor a model path")),
    ).toBe(true);
  });

  test("a path with nothing bound under it is logged, not written", () => {
    const { handlers, stores, errors } = load();
    handlers.STORE_DATA(controllerWithModel({}), ["STORE_DATA", "${/NOPE}"]);
    expect(stores).toEqual([]);
    expect(
      errors().some((m) => m.includes("nothing bound at the model path")),
    ).toBe(true);
  });
});

test.describe("DOWNLOAD_B64_FILE", () => {
  test("a javascript: URL is blocked before any anchor exists", () => {
    const { handlers, anchors, errors } = load();

    handlers.DOWNLOAD_B64_FILE(null, [
      "DOWNLOAD_B64_FILE",
      "javascript:alert(1)",
      "x.txt",
    ]);

    expect(anchors).toHaveLength(0);
    expect(errors()).toContain("DOWNLOAD_B64_FILE: blocked unsafe URL");
  });

  // data: passes the protocol guard on purpose (generated downloads), so
  // the MIME block is the line of defense against a drive-by: active HTML
  // behind an attacker-chosen .html filename.
  test("an active data: MIME type (text/html) is blocked", () => {
    const { handlers, anchors, errors } = load();

    handlers.DOWNLOAD_B64_FILE(null, [
      "DOWNLOAD_B64_FILE",
      "data:text/html;base64,PHNjcmlwdD4=",
      "invoice.html",
    ]);

    expect(anchors).toHaveLength(0);
    expect(errors()).toContain(
      "DOWNLOAD_B64_FILE: blocked active data: MIME type",
    );
  });

  // the browser reads the URL after the URL parser and the data: URL
  // processor have dropped whitespace - so does the guard
  for (const url of [
    " data:text/html;base64,PHNjcmlwdD4=",
    "da\tta:text/html;base64,PHNjcmlwdD4=",
    "data: text/html;base64,PHNjcmlwdD4=",
  ]) {
    test(`an active data: MIME type is blocked in the spelling ${JSON.stringify(url)}`, () => {
      const { handlers, anchors, errors } = load();

      handlers.DOWNLOAD_B64_FILE(null, [
        "DOWNLOAD_B64_FILE",
        url,
        "invoice.html",
      ]);

      expect(anchors).toHaveLength(0);
      expect(errors()).toContain(
        "DOWNLOAD_B64_FILE: blocked active data: MIME type",
      );
    });
  }

  test("an octet-stream data: URL downloads via attach, click, remove", () => {
    const { handlers, anchors, bodyOps } = load();
    const url = "data:application/octet-stream;base64,QQ==";

    handlers.DOWNLOAD_B64_FILE(null, ["DOWNLOAD_B64_FILE", url, "report.pdf"]);

    expect(anchors).toHaveLength(1);
    const a = anchors[0];
    expect(a.href).toBe(url);
    expect(a.download).toBe("report.pdf");
    expect(a.clicks).toBe(1);
    // Firefox only honours the click while the anchor is in the document
    expect(bodyOps).toEqual([
      ["append", a],
      ["remove", a],
    ]);
  });

  test("the filename sanitizer neutralizes path separators and control chars", () => {
    const { handlers, anchors } = load();

    handlers.DOWNLOAD_B64_FILE(null, [
      "DOWNLOAD_B64_FILE",
      "data:application/pdf;base64,QQ==",
      'a\\b/c:d*e?f"g<h>i|jk.txt',
    ]);

    expect(anchors[0].download).toBe("a_b_c_d_e_f_g_h_i_j_k.txt");
  });

  // the extension, not the data: MIME type, decides how the OS opens the
  // saved file - an octet-stream holding HTML saved as .html / .hta passed
  // the MIME guard
  for (const name of [
    "invoice.html",
    "invoice.HTM",
    "x.hta",
    "page.xhtml",
    "logo.svg",
    "archive.mhtml",
    // trailing dots and blanks are stripped by Firefox and by Windows
    "invoice.html.",
    "x.hta. .",
  ]) {
    test(`an active file extension is blocked: ${name}`, () => {
      const { handlers, anchors, errors } = load();

      handlers.DOWNLOAD_B64_FILE(null, [
        "DOWNLOAD_B64_FILE",
        "data:application/octet-stream;base64,PHNjcmlwdD4=",
        name,
      ]);

      expect(anchors).toHaveLength(0);
      expect(errors()).toContain(
        "DOWNLOAD_B64_FILE: blocked active file extension",
      );
    });
  }

  test("an extension that merely starts like an active one passes", () => {
    const { handlers, anchors } = load();

    handlers.DOWNLOAD_B64_FILE(null, [
      "DOWNLOAD_B64_FILE",
      "data:application/octet-stream;base64,QQ==",
      "notes.html.txt",
    ]);

    expect(anchors).toHaveLength(1);
    expect(anchors[0].download).toBe("notes.html.txt");
  });

  test("a cross-origin http(s) URL goes to a tab of its own, never this one", () => {
    // a browser ignores `download` across origins and navigates - in this
    // tab, the top-level redirect LOCATION_RELOAD refuses
    const { handlers, anchors } = load();

    handlers.DOWNLOAD_B64_FILE(null, [
      "DOWNLOAD_B64_FILE",
      "https://files.example.com/report.pdf",
      "report.pdf",
    ]);

    expect(anchors).toHaveLength(1);
    expect(anchors[0].clicks).toBe(1);
    expect(anchors[0].target).toBe("_blank");
    expect(anchors[0].rel).toBe("noopener noreferrer");
  });

  test("a same-origin URL and a data: URL download in place", () => {
    const { handlers, anchors } = load();

    handlers.DOWNLOAD_B64_FILE(null, [
      "DOWNLOAD_B64_FILE",
      "/sap/z2ui5/file?id=1",
      "report.pdf",
    ]);
    handlers.DOWNLOAD_B64_FILE(null, [
      "DOWNLOAD_B64_FILE",
      "data:application/pdf;base64,QQ==",
      "report.pdf",
    ]);

    expect(anchors).toHaveLength(2);
    expect(anchors[0].target).toBeUndefined();
    expect(anchors[1].target).toBeUndefined();
  });

  test("a missing filename becomes '', never the string 'undefined'", () => {
    const { handlers, anchors } = load();

    handlers.DOWNLOAD_B64_FILE(null, [
      "DOWNLOAD_B64_FILE",
      "data:application/pdf;base64,QQ==",
    ]);

    expect(anchors[0].download).toBe("");
  });
});

test.describe("OPEN_NEW_TAB", () => {
  test("a same-origin URL opens in _blank with noopener and noreferrer", () => {
    const { handlers, opened, boxErrors } = load();

    expect(() =>
      handlers.OPEN_NEW_TAB(null, ["OPEN_NEW_TAB", "/sap/z2ui5?app=demo"]),
    ).not.toThrow();

    expect(boxErrors).toHaveLength(0);
    expect(opened).toHaveLength(1);
    expect(opened[0].url).toBe("/sap/z2ui5?app=demo");
    expect(opened[0].target).toBe("_blank");
    // the new tab must not be able to reach back via window.opener, and
    // must not learn this page's URL (the draft id rides in its hash) -
    // both are the browser's job through the features string, and the
    // null the browser then returns is not touched
    expect(opened[0].features).toBe("noopener,noreferrer");
  });

  test("a cross-origin URL is refused with a MessageBox, nothing opens", () => {
    const { handlers, opened, boxErrors } = load();

    handlers.OPEN_NEW_TAB(null, ["OPEN_NEW_TAB", "https://evil.example/x"]);

    expect(opened).toHaveLength(0);
    expect(boxErrors).toHaveLength(1);
    expect(boxErrors[0]).toContain("Invalid URL");
  });

  test("a javascript: URL is refused the same way", () => {
    const { handlers, opened, boxErrors } = load();

    handlers.OPEN_NEW_TAB(null, ["OPEN_NEW_TAB", "javascript:alert(1)"]);

    expect(opened).toHaveLength(0);
    expect(boxErrors).toHaveLength(1);
  });
});

test.describe("URLHELPER", () => {
  // mailto:/sms:/tel: targets go to URLHelper as-is; a CR/LF smuggled into
  // a recipient or subject can inject extra headers in some mail clients.
  test("a CR/LF in any parameter blocks the call before URLHelper", () => {
    const { handlers, urlHelperCalls, errors } = load();

    handlers.URLHELPER(null, [
      "URLHELPER",
      "TRIGGER_EMAIL",
      { EMAIL: "a@b.c", SUBJECT: "hi\r\nBcc: everyone@evil.example" },
    ]);

    expect(urlHelperCalls).toHaveLength(0);
    expect(errors()).toContain("URLHELPER: blocked CR/LF in parameters");
  });

  test("TRIGGER_EMAIL builds the mailto: of the params and keeps NEW_WINDOW", () => {
    const { handlers, urlHelperCalls } = load();

    handlers.URLHELPER(null, [
      "URLHELPER",
      "TRIGGER_EMAIL",
      {
        EMAIL: "a@b.c",
        SUBJECT: "report",
        BODY: "see attachment",
        CC: "c@b.c",
        BCC: "d@b.c",
        NEW_WINDOW: true,
      },
    ]);

    // through redirect( ) and not triggerEmail( ): 1.71's triggerEmail has
    // no NEW_WINDOW
    expect(urlHelperCalls).toEqual([
      [
        "redirect",
        "mailto:a%40b.c?subject=report&body=see%20attachment&bcc=d%40b.c&cc=c%40b.c",
        true,
      ],
    ]);
  });

  // a mail with a second paragraph is the normal case: its line breaks go
  // out percent-encoded and end no header
  test("a multi-line BODY is sent, not blocked", () => {
    const { handlers, urlHelperCalls, errors } = load();

    handlers.URLHELPER(null, [
      "URLHELPER",
      "TRIGGER_EMAIL",
      { EMAIL: "a@b.c", BODY: "Dear X,\n\nplease see below" },
    ]);

    expect(errors()).toEqual([]);
    expect(urlHelperCalls).toEqual([
      [
        "redirect",
        "mailto:a%40b.c?body=Dear%20X%2C%0A%0Aplease%20see%20below",
        false,
      ],
    ]);
  });

  // triggerSms takes the number alone on every release: TEXT and NEW_WINDOW
  // were dropped
  test("TRIGGER_SMS carries TEXT as the body and keeps NEW_WINDOW", () => {
    const { handlers, urlHelperCalls, errors } = load();

    handlers.URLHELPER(null, [
      "URLHELPER",
      "TRIGGER_SMS",
      { TEL: "+49 (171) 123", TEXT: "on my way\nsee you", NEW_WINDOW: true },
    ]);
    handlers.URLHELPER(null, ["URLHELPER", "TRIGGER_SMS", { TEL: "110" }]);

    expect(errors()).toEqual([]);
    expect(urlHelperCalls).toEqual([
      ["redirect", "sms:+49171123?body=on%20my%20way%0D%0Asee%20you", true],
      ["redirect", "sms:110", false],
    ]);
  });

  test("a CR/LF in the number of an SMS still blocks the call", () => {
    const { handlers, urlHelperCalls, errors } = load();

    handlers.URLHELPER(null, [
      "URLHELPER",
      "TRIGGER_SMS",
      { TEL: "110\r\n", TEXT: "x" },
    ]);

    expect(urlHelperCalls).toHaveLength(0);
    expect(errors()).toContain("URLHELPER: blocked CR/LF in parameters");
  });

  test("REDIRECT to an external https target is allowed", () => {
    const { handlers, urlHelperCalls, boxErrors } = load();

    handlers.URLHELPER(null, [
      "URLHELPER",
      "REDIRECT",
      { URL: "https://help.sap.com/abap2ui5" },
    ]);

    expect(boxErrors).toHaveLength(0);
    expect(urlHelperCalls).toEqual([
      ["redirect", "https://help.sap.com/abap2ui5", false],
    ]);
  });

  // URLHelper.redirect( url, true ) opens the window without noopener on
  // 1.71 - 1.83, and the target may be another origin: it would get
  // window.opener and could navigate this tab
  test("REDIRECT into a new window severs the opener", () => {
    const { handlers, urlHelperCalls, opened } = load();

    handlers.URLHELPER(null, [
      "URLHELPER",
      "REDIRECT",
      { URL: "https://help.sap.com/abap2ui5", NEW_WINDOW: true },
    ]);

    expect(urlHelperCalls).toEqual([]);
    expect(opened).toEqual([
      {
        url: "https://help.sap.com/abap2ui5",
        target: "_blank",
        features: "noopener,noreferrer",
      },
    ]);
  });

  test("REDIRECT with a javascript: URL is refused with a MessageBox", () => {
    const { handlers, urlHelperCalls, boxErrors } = load();

    handlers.URLHELPER(null, [
      "URLHELPER",
      "REDIRECT",

      { URL: "javascript:alert(1)" },
    ]);

    expect(urlHelperCalls).toHaveLength(0);
    expect(boxErrors).toHaveLength(1);
    expect(boxErrors[0]).toContain("Only http/https protocols are allowed");
  });

  test("an unknown sub-action is a silent no-op", () => {
    const { handlers, urlHelperCalls, boxErrors } = load();

    handlers.URLHELPER(null, ["URLHELPER", "TRIGGER_FAX", { TEL: "1" }]);

    expect(urlHelperCalls).toHaveLength(0);
    expect(boxErrors).toHaveLength(0);
  });

  // The samples wire `( `TRIGGER_EMAIL` ) ( |${ client->_bind( email ) }| )`
  // into a press, where UI5 resolves the binding when the view is built. The
  // same call queued from a HANDLER is data (ACTIONS): the params arrive as
  // the model path, every field read undefined - an empty mailto: opened, a
  // REDIRECT answered "Invalid redirect URL" for a URL the app had bound.
  // Read as a path, the way STORE_DATA reads its payload.
  const controllerWithModel = (data) => {
    const model = { getProperty: (path) => data[path] };
    return { getView: () => ({ __tracked: model }) };
  };

  test("params given as a model path are read from the view model", () => {
    const { handlers, urlHelperCalls, boxErrors, errors } = load();

    handlers.URLHELPER(
      controllerWithModel({ "/EMAIL": { EMAIL: "a@b.c", SUBJECT: "hi" } }),
      ["URLHELPER", "TRIGGER_EMAIL", "${/EMAIL}"],
    );
    handlers.URLHELPER(
      controllerWithModel({ "/URL": { URL: "https://help.sap.com" } }),
      ["URLHELPER", "REDIRECT", "{/URL}"],
    );

    expect(urlHelperCalls).toEqual([
      ["redirect", "mailto:a%40b.c?subject=hi", false],
      ["redirect", "https://help.sap.com", false],
    ]);
    expect(boxErrors).toEqual([]);
    expect(errors()).toEqual([]);
  });

  test("params that are neither an object nor a model path are logged, not run", () => {
    const { handlers, urlHelperCalls, boxErrors, errors } = load();

    // the object-LITERAL spelling a view wire takes, queued from a handler:
    // no JSON, so it arrives as the text
    handlers.URLHELPER(controllerWithModel({}), [
      "URLHELPER",
      "REDIRECT",
      "{ URL: 'https://help.sap.com', NEW_WINDOW: true }",
    ]);
    handlers.URLHELPER(controllerWithModel({}), [
      "URLHELPER",
      "TRIGGER_TEL",
      "${/NOPE}",
    ]);

    expect(urlHelperCalls).toEqual([]);
    expect(boxErrors).toEqual([]);
    expect(
      errors().some((m) => m.includes("is neither a payload nor a model path")),
    ).toBe(true);
    expect(
      errors().some((m) =>
        m.includes("URLHELPER: nothing bound at the model path '/NOPE'"),
      ),
    ).toBe(true);
  });
});

// An argument that parses as JSON arrives as an object - copied as is,
// writeText( ) put "[object Object]" on the clipboard
test("CLIPBOARD_COPY of a JSON argument copies the JSON text", () => {
  const { handlers, Lib } = load();
  const copied = [];
  Lib.copyToClipboard = (v) => copied.push(v);

  handlers.CLIPBOARD_COPY(null, ["CLIPBOARD_COPY", { id: 1, name: "x" }]);
  handlers.CLIPBOARD_COPY(null, ["CLIPBOARD_COPY", ["a", "b"]]);
  handlers.CLIPBOARD_COPY(null, ["CLIPBOARD_COPY", "plain text"]);

  expect(copied).toEqual(['{"id":1,"name":"x"}', '["a","b"]', "plain text"]);
});

// An empty text arrives as no argument (the backend trims trailing empty
// args) - writeText( undefined ) copied the literal "undefined"
test("CLIPBOARD_COPY of an empty text copies the empty string", () => {
  const { handlers, Lib } = load();
  const copied = [];
  Lib.copyToClipboard = (v) => copied.push(v);

  handlers.CLIPBOARD_COPY(null, ["CLIPBOARD_COPY"]);
  handlers.CLIPBOARD_COPY(null, ["CLIPBOARD_COPY", null]);
  handlers.CLIPBOARD_COPY(null, ["CLIPBOARD_COPY", ""]);

  expect(copied).toEqual(["", "", ""]);
});

// The document title names the PAGE: a component that owns it sets it, an
// embedded one the host did not hand the page to (state.ownsPage false,
// Component.init) leaves the host's title as it is. SET_FAVICON asks the
// same (below).
test("SET_TITLE sets the title only for a component that owns the page", () => {
  const { handlers, ctx, document } = load();
  document.title = "Host";

  handlers.SET_TITLE(null, ["SET_TITLE", "App"]);
  expect(document.title).toBe("App");

  ctx.state.ownsPage = false;
  handlers.SET_TITLE(null, ["SET_TITLE", "Other"]);
  expect(document.title).toBe("App");
});

// Inside the launchpad SET_TITLE titles the shell as well (Lib.setShellTitle),
// so an app sets one title in both environments instead of branching into
// SET_TITLE_LAUNCHPAD - and still only when the component owns the page.
test.describe("SET_TITLE inside the launchpad", () => {
  test("sets the shell title and the document title", () => {
    const shellTitles = [];
    const { handlers, document } = load({
      oLaunchpad: {
        ShellUIService: { setTitle: (t) => shellTitles.push(t) },
      },
    });

    handlers.SET_TITLE(null, ["SET_TITLE", "Stock"]);

    expect(shellTitles).toEqual(["Stock"]);
    expect(document.title).toBe("Stock");
  });

  test("a title before the shell service is kept for it", () => {
    // ShellUIService resolves asynchronously at component start - the
    // first response of a launch can outrun it; Component sets the kept
    // title once the service is there
    const oLaunchpad = {};
    const { handlers, errors } = load({ oLaunchpad });

    handlers.SET_TITLE(null, ["SET_TITLE", "Stock"]);

    expect(oLaunchpad.pendingTitle).toBe("Stock");
    expect(errors()).toEqual([]);
  });

  test("an embedded component that does not own the page titles no shell", () => {
    const shellTitles = [];
    const { handlers, ctx } = load({
      oLaunchpad: {
        ShellUIService: { setTitle: (t) => shellTitles.push(t) },
      },
    });
    ctx.state.ownsPage = false;

    handlers.SET_TITLE(null, ["SET_TITLE", "Stock"]);

    expect(shellTitles).toEqual([]);
  });

  test("SET_TITLE_LAUNCHPAD's shell title follows the same rule (Lib.setShellTitle)", () => {
    // the owner sets it, an embedded component sets none and says so in the
    // log - SET_TITLE leaves both titles alone before it gets there
    const shellTitles = [];
    const { Lib, ctx, errors } = load({
      oLaunchpad: {
        ShellUIService: { setTitle: (t) => shellTitles.push(t) },
      },
    });

    expect(Lib.setShellTitle(ctx, "Owner", "SET_TITLE_LAUNCHPAD")).toBe(true);
    ctx.state.ownsPage = false;
    expect(Lib.setShellTitle(ctx, "Guest", "SET_TITLE_LAUNCHPAD")).toBe(false);

    expect(shellTitles).toEqual(["Owner"]);
    expect(errors()).toContain(
      "SET_TITLE_LAUNCHPAD: the shell title is the page's - 'Guest' is not set. The component does not own the page (embedded, ownsPage); its host titles the shell",
    );
  });

  test("outside the launchpad only the document title changes", () => {
    const { handlers, document, errors } = load();

    handlers.SET_TITLE(null, ["SET_TITLE", "Stock"]);

    expect(document.title).toBe("Stock");
    expect(errors()).toEqual([]);
  });
});

// SET_FAVICON: the one decision in it is which <link> to write - a page
// that already declares an icon must have THAT link updated, not a second,
// competing one appended (which of two the browser honours is up to the
// browser). The rest is the URL guard (Lib.isSafeDownloadURL - active
// schemes and empty values refused) and Lib.toText, which turns an unbound
// argument into "" rather than "undefined".
test.describe("SET_FAVICON", () => {
  // rel="icon", the spelling the action creates
  test("no icon link yet: one is created as rel='icon'", () => {
    const { handlers, links, createdLinks } = load();

    handlers.SET_FAVICON(null, ["SET_FAVICON", "/img/a.ico"]);

    expect(createdLinks).toHaveLength(1);
    expect(links).toHaveLength(1);
    expect(links[0].rel).toBe("icon");
    expect(links[0].href).toBe("/img/a.ico");
  });

  test("an existing rel='shortcut icon' is updated, not duplicated", () => {
    const existing = { rel: "shortcut icon", href: "/old.ico" };
    const { handlers, links, createdLinks } = load({ head: [existing] });

    handlers.SET_FAVICON(null, ["SET_FAVICON", "/new.ico"]);

    expect(createdLinks).toHaveLength(0);
    expect(links).toEqual([existing]);
    expect(existing.href).toBe("/new.ico");
  });

  // The reason the selector is rel~="icon" rather than rel="shortcut icon":
  // a page declaring the modern spelling would otherwise keep its own link
  // and get a second one appended on every app start.
  test("the modern rel='icon' spelling is matched too", () => {
    const existing = { rel: "icon", href: "/old.png" };
    const { handlers, links } = load({ head: [existing] });

    handlers.SET_FAVICON(null, ["SET_FAVICON", "/new.png"]);

    expect(links).toHaveLength(1);
    expect(existing.href).toBe("/new.png");
  });

  test("a multi-value rel list is matched on one of its entries", () => {
    const existing = { rel: "icon shortcut", href: "/old.png" };
    const { handlers, links } = load({ head: [existing] });

    handlers.SET_FAVICON(null, ["SET_FAVICON", "/new.png"]);

    expect(links).toHaveLength(1);
    expect(existing.href).toBe("/new.png");
  });

  // A rel that only CONTAINS the word is not a match - "apple-touch-icon"
  // is a different link and must keep its own href.
  test("apple-touch-icon is not treated as the favicon link", () => {
    const other = { rel: "apple-touch-icon", href: "/touch.png" };
    const { handlers, links, createdLinks } = load({ head: [other] });

    handlers.SET_FAVICON(null, ["SET_FAVICON", "/new.ico"]);

    expect(other.href).toBe("/touch.png");
    expect(createdLinks).toHaveLength(1);
    expect(links).toHaveLength(2);
  });

  // An unbound argument must not touch the page's icon links - and in
  // particular never write the string "undefined".
  test("an unset value is refused - no link is written", () => {
    const { handlers, links, errors } = load();

    handlers.SET_FAVICON(null, ["SET_FAVICON", undefined]);

    expect(links).toHaveLength(0);
    expect(errors()).toEqual(['SET_FAVICON: refused unsafe URL ""']);
  });

  // An active scheme is refused and an existing icon link keeps its href.
  test("a javascript: URL is refused and logged", () => {
    const existing = { rel: "icon", href: "/keep.png" };
    const { handlers, links, createdLinks, errors } = load({
      head: [existing],
    });

    handlers.SET_FAVICON(null, ["SET_FAVICON", "javascript:alert(1)"]);

    expect(existing.href).toBe("/keep.png");
    expect(createdLinks).toHaveLength(0);
    expect(links).toHaveLength(1);
    expect(errors().some((m) => m.includes("refused unsafe URL"))).toBe(true);
  });

  // An embedded component that was not handed the page (state.ownsPage
  // false, Component.init) leaves the host's icon alone - the favicon names
  // the host's page, not the area the component got.
  test("a component that does not own the page writes no icon", () => {
    const existing = { rel: "icon", href: "/host.ico" };
    const { handlers, ctx, links, createdLinks } = load({ head: [existing] });
    ctx.state.ownsPage = false;

    handlers.SET_FAVICON(null, ["SET_FAVICON", "/app.ico"]);

    expect(existing.href).toBe("/host.ico");
    expect(links).toEqual([existing]);
    expect(createdLinks).toEqual([]);
  });
});
