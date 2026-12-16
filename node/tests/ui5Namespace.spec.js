// @ts-check
const { test, expect } = require("@playwright/test");
const path = require("path");
const vm = require("vm");
const { execFileSync } = require("child_process");

// A renamed installation's UI5 identity (tools/app2abap/ui5-namespace.js):
// the rename (npm run rename, build-rename.yaml) regenerates the frontend
// under a namespace of its own (.github/scripts/rename-frontend.mjs), so two
// installations of different versions can share one page - a Fiori
// launchpad session - without sharing a module. The specs run the texts the
// generator builds for a renamed installation (buildTexts with
// ui5Namespace), the way the browser would run them: the bundle script in
// a sandbox, its modules' factories called. What they prove: nothing of the
// original's identity is left, and an app's view that names the custom
// controls the way every app writes them (xmlns z2ui5.cc,
// z2ui5/model/formatter) is mapped onto the renamed modules - which the
// renamed bundles define. The launchpad itself (two installations in one
// session on a system) is not covered here.

const TOOLS = path.join(__dirname, "..", "..", "tools", "app2abap");
const GEN = require(path.join(TOOLS, "trans2abap.js"));
const NS = require(path.join(TOOLS, "ui5-namespace.js"));
const { loadLib } = require("./loadLibModule");

const RENAMED = "zmyui5";

// buildTexts reads the embed control from its pinned checkout (tools/deps,
// node/setup/fetch-deps.mjs), which generateFrontend materialises itself
// and buildTexts does not - a job without `npm run deps` (test_unit_js)
// has none. The same call the generator makes: a no-op of a few
// milliseconds where the checkout is at its pin.
const FETCH_DEPS = path.join(__dirname, "..", "setup", "fetch-deps.mjs");
// ...and once per run: the file's tests stay in one worker, so no two
// processes reset the same checkout at the same time
test.describe.configure({ mode: "default" });
let depsFetched = false;
function ensureDeps() {
  if (depsFetched) return;
  execFileSync(process.execPath, [FETCH_DEPS], {
    stdio: ["ignore", "ignore", "inherit"],
  });
  depsFetched = true;
}

// the texts once per worker - minifying the frontend takes a few seconds
/** @type {Promise<any> | undefined} */
let renamedTexts;
/** @type {Promise<any> | undefined} */
let originalTexts;
const renamed = () => {
  ensureDeps();
  return (renamedTexts ??= GEN.buildTexts({ ui5Namespace: RENAMED }));
};
const original = () => {
  ensureDeps();
  return (originalTexts ??= GEN.buildTexts());
};

// Runs a bundle script as the browser would and answers what it
// registered: the preload entries by module id, and the modules it DEFINED
// itself (the tail's embed module, the cc bundle's marker).
function runBundle(text) {
  /** @type {Record<string, any>} */
  const preloaded = {};
  /** @type {Record<string, any>} */
  const defined = {};
  const sandbox = {
    document: { currentScript: { src: "https://host/sap/bc/x?z2ui5-bundle" } },
    sap: {
      ui: {
        require: Object.assign(() => undefined, {
          preload: (/** @type {Record<string, any>} */ entries) =>
            Object.assign(preloaded, entries),
        }),
        define: (/** @type {string} */ name, /** @type {any} */ factory) => {
          defined[name] = typeof factory === "function" ? factory() : factory;
        },
      },
    },
  };
  vm.runInNewContext(text, sandbox);
  return { preloaded, defined };
}

// One preloaded module's sap.ui.define, without running it: its
// dependency list and its factory.
function moduleOf(entry) {
  /** @type {{ deps: string[], factory: Function } | undefined} */
  let found;
  const sandbox = {
    sap: {
      ui: {
        define: (/** @type {any} */ deps, /** @type {any} */ factory) => {
          found = { deps, factory };
        },
      },
    },
  };
  vm.runInNewContext(`(${entry.toString()})()`, sandbox);
  if (!found) throw new Error("the entry defines no module");
  return found;
}

test.describe("deriveUi5Namespace", () => {
  test("a customer name is its own namespace, with or without its underscore", () => {
    expect(NS.deriveUi5Namespace("zmyui5")).toBe("zmyui5");
    expect(NS.deriveUi5Namespace("ZMYUI5_")).toBe("zmyui5");
    expect(NS.deriveUi5Namespace("znamespace")).toBe("znamespace");
  });

  test("a registered namespace gets ns in front - never the original, never a digit first", () => {
    expect(NS.deriveUi5Namespace("/ca2ui5/")).toBe("nsca2ui5");
    expect(NS.deriveUi5Namespace("#ca2ui5#")).toBe("nsca2ui5");
    expect(NS.deriveUi5Namespace("/z2ui5/")).toBe("nsz2ui5");
    expect(NS.deriveUi5Namespace("/1abc/")).toBe("ns1abc");
  });

  test("the original's name is the original namespace", () => {
    expect(NS.deriveUi5Namespace("z2ui5")).toBe("z2ui5");
    expect(NS.deriveUi5Namespace("z2ui5_")).toBe("z2ui5");
  });

  test("anything else is refused", () => {
    expect(() => NS.deriveUi5Namespace("")).toThrow();
    expect(() => NS.deriveUi5Namespace("/a/b/")).toThrow();
    expect(() => NS.deriveUi5Namespace("zabcdefghijk")).toThrow();
  });
});

test.describe("renameUi5Text", () => {
  test("is the identity for the original namespace", () => {
    const text = `"z2ui5/core/Lib" "z2ui5.Component" "z2ui5" window.z2ui5`;
    expect(NS.renameUi5Text(text, "z2ui5")).toBe(text);
  });

  test("rewrites the quoted names of the identity, and nothing else", () => {
    const text = [
      `sap.ui.define(["z2ui5/core/Lib"], 1)`,
      `UIComponent.extend('z2ui5.Component')`,
      "`z2ui5.cc.Dirty`",
      `{"id": "z2ui5", "z2ui5-display": {"semanticObject": "z2ui5"}}`,
      `{"abap2ui5.page": "./", "viewName": "abap2ui5.page.view.Main"}`,
      `const g = window.z2ui5;`,
    ].join("\n");
    expect(NS.renameUi5Text(text, "zmyui5")).toBe(
      [
        `sap.ui.define(["zmyui5/core/Lib"], 1)`,
        `UIComponent.extend('zmyui5.Component')`,
        "`zmyui5.cc.Dirty`",
        `{"id": "zmyui5", "zmyui5-display": {"semanticObject": "zmyui5"}}`,
        `{"zmyui5.page": "./", "viewName": "zmyui5.page.view.Main"}`,
        `const g = window.zmyui5;`,
      ].join("\n"),
    );
  });

  test("leaves what is not the identity: URL parameters, sibling BSPs, ABAP names, CSS classes, paths, prose", () => {
    const text = [
      `"z2ui5-bundle" "z2ui5-version" "z2ui5_cci" "z2ui5_cl_ui5_http_get"`,
      `"z2ui5ErrorDialog" "/sap/bc/z2ui5" "./thirdparty/z2ui5/embed/"`,
      `// the z2ui5/core modules`,
      `/(["'])z2ui5([./])(cc|model)(?=[./"'])/g`,
    ].join("\n");
    expect(NS.renameUi5Text(text, "zmyui5")).toBe(text);
  });

  test("refuses a namespace that is no UI5 name", () => {
    expect(() => NS.renameUi5Text("x", "/ca2ui5/")).toThrow();
    expect(() => NS.renameUi5Text("x", "1abc")).toThrow();
  });
});

test.describe("the texts of a renamed installation", () => {
  test.describe.configure({ timeout: 120_000 });

  test("name nothing of the original's identity", async () => {
    const texts = await renamed();
    for (const key of ["pageText", "bundleText", "devtoolsText", "ccText"]) {
      expect(NS.findOriginalIdentity(texts[key]), key).toBeNull();
      expect(texts[key], key).not.toMatch(/z2ui5\.Component|z2ui5\/core\//);
    }
  });

  test("register every module under the installation's namespace", async () => {
    const texts = await renamed();
    for (const key of ["bundleText", "devtoolsText", "ccText"]) {
      const keys = Object.keys(runBundle(texts[key]).preloaded);
      expect(keys.length, key).toBeGreaterThan(0);
      for (const id of keys) expect(id, key).toMatch(/^zmyui5\//);
    }
  });

  test("the bundle's embed module and component carry the installation's names", async () => {
    const texts = await renamed();
    const { preloaded, defined } = runBundle(texts.bundleText);
    expect(Object.keys(defined)).toEqual(["zmyui5/embed"]);
    expect(defined["zmyui5/embed"].componentName).toBe("zmyui5.embed.frontend");
    expect(preloaded["zmyui5/embed/frontend/Component.js"]).toBe(
      preloaded["zmyui5/Component.js"],
    );
    const manifest = JSON.parse(preloaded["zmyui5/manifest.json"]);
    expect(manifest["sap.app"].id).toBe("zmyui5");
    expect(manifest["sap.ui5"].rootView.viewName).toBe("zmyui5.view.App");
    const component = moduleOf(preloaded["zmyui5/Component.js"]);
    for (const dep of component.deps) expect(dep).not.toMatch(/^z2ui5\//);
  });

  test("the page's app is the component of the installation's name", async () => {
    const texts = await renamed();
    expect(texts.pageText).toContain(`UIComponent.extend("zmyui5.Component"`);
    expect(texts.pageText).toContain(`"zmyui5/manifest.json"`);
    expect(texts.pageText).toContain(`"zmyui5/embed/Container.js"`);
    expect(texts.pageText).toContain(`Control.extend("zmyui5.embed.Container"`);
    expect(texts.pageText).toContain(`sap.ui.require("zmyui5/embed")`);
    expect(texts.pageText).toContain(`"semanticObject": "zmyui5"`);
    expect(texts.pageText).toContain(`"zmyui5-display"`);
  });

  test("a view naming z2ui5.cc.X is mapped onto controls the renamed bundles define", async () => {
    const texts = await renamed();
    const { preloaded } = runBundle(texts.bundleText);
    const cc = runBundle(texts.ccText);

    // the renamed Lib, built from the renamed bundle's own text
    const libModule = moduleOf(preloaded["zmyui5/core/Lib.js"]);
    expect(libModule.deps).toContain("zmyui5/core/Context");
    const Lib = libModule.factory(
      { show() {}, hide() {} },
      { of: () => undefined },
    );
    expect(Lib.NAMESPACE).toBe("zmyui5");

    // what every app writes, untouched by the rename
    const appView =
      `<mvc:View xmlns:mvc="sap.ui.core.mvc" xmlns:z2ui5="z2ui5.cc" ` +
      `xmlns:core="sap.ui.core" core:require="{ F: 'z2ui5/model/formatter' }">` +
      `<z2ui5:Dirty isDirty="{/X}"/></mvc:View>`;
    const mapped = Lib.mapAppNamespace(appView);
    expect(mapped).toContain(`xmlns:z2ui5="zmyui5.cc"`);
    expect(mapped).toContain(`'zmyui5/model/formatter'`);

    // the custom controls are loaded for it: the renamed CustomControls
    // recognises the mapped view
    const CustomControls = moduleOf(
      preloaded["zmyui5/core/CustomControls.js"],
    ).factory();
    expect(CustomControls.namesControls(mapped)).toBe(true);

    // ... and the control the view names is the renamed bundles': UI5
    // resolves the element z2ui5:Dirty under xmlns zmyui5.cc to the
    // module zmyui5/cc/Dirty, which the cc bundle registers, under the
    // class name zmyui5.cc.Dirty
    expect(cc.defined).toHaveProperty("zmyui5/cc/bundle");
    const dirty = cc.preloaded["zmyui5/cc/Dirty.js"];
    expect(dirty).toBeDefined();
    expect(dirty.toString()).toContain(`.extend("zmyui5.cc.Dirty"`);
    // the formatter module the view requires is in the frontend bundle
    expect(preloaded["zmyui5/model/formatter.js"]).toBeDefined();
  });

  test("leaves the community controls and longer names of others alone", async () => {
    const texts = await renamed();
    const { preloaded } = runBundle(texts.bundleText);
    const Lib = moduleOf(preloaded["zmyui5/core/Lib.js"]).factory(
      { show() {}, hide() {} },
      { of: () => undefined },
    );
    const view = `<View xmlns:c="z2ui5_cci.cc" xmlns:x="z2ui5.ccx" xmlns:y="z2ui5.cc"/>`;
    expect(Lib.mapAppNamespace(view)).toBe(
      `<View xmlns:c="z2ui5_cci.cc" xmlns:x="z2ui5.ccx" xmlns:y="zmyui5.cc"/>`,
    );
  });

  test("digests are the renamed texts' own", async () => {
    const [a, b] = await Promise.all([renamed(), original()]);
    expect(a.ccHash).not.toBe(b.ccHash);
    expect(a.bundleText).toContain(`ccBundle:"${a.ccHash}"`);
  });
});

test.describe("the original installation", () => {
  test.describe.configure({ timeout: 120_000 });

  test("is generated exactly as without the option", async () => {
    const [a, b] = await Promise.all([
      original(),
      GEN.buildTexts({ ui5Namespace: "z2ui5" }),
    ]);
    for (const key of ["pageText", "bundleText", "devtoolsText", "ccText"]) {
      expect(b[key], key).toBe(a[key]);
    }
  });

  test("maps an app's view onto itself - the identity", () => {
    const { Lib } = loadLib();
    expect(Lib.NAMESPACE).toBe("z2ui5");
    const view = `<View xmlns:z2ui5="z2ui5.cc" core:require="{F:'z2ui5/model/formatter'}"/>`;
    expect(Lib.mapAppNamespace(view)).toBe(view);
    expect(Lib.mapAppNamespace(undefined)).toBeUndefined();
  });
});

// abap2UI5's own registered namespace: build-rename builds /z2ui5/ on every
// push to main. Its UI5 namespace nsz2ui5 holds the original's name as a
// suffix (nsz2ui5/core/, nsz2ui5.Component), and the rename's final check
// (ORIGINAL_LEFT in .github/scripts/rename-frontend.mjs) took that for the
// original and failed every /z2ui5/ build (2026-12-16).
test.describe("the installation /z2ui5/", () => {
  test.describe.configure({ timeout: 120_000 });

  const RENAME_FRONTEND = path.join(
    __dirname,
    "..",
    "..",
    ".github",
    "scripts",
    "rename-frontend.mjs",
  );
  /** @type {Promise<any> | undefined} */
  let check;
  const loadCheck = () =>
    (check ??= import(require("url").pathToFileURL(RENAME_FRONTEND).href));

  test("is generated under nsz2ui5, and the rename's check finds nothing of the original in it", async () => {
    const { ORIGINAL_LEFT } = await loadCheck();
    const ns = NS.deriveUi5Namespace("/z2ui5/");
    expect(ns).toBe("nsz2ui5");
    ensureDeps();
    const texts = await GEN.buildTexts({ ui5Namespace: ns });
    for (const key of ["pageText", "bundleText", "devtoolsText", "ccText"]) {
      expect(NS.findOriginalIdentity(texts[key]), key).toBeNull();
      expect(ORIGINAL_LEFT.exec(texts[key])?.[0], key).toBeUndefined();
    }
    expect(texts.pageText).toContain(`UIComponent.extend("nsz2ui5.Component"`);
    expect(texts.bundleText).toContain(`"nsz2ui5/core/Lib.js"`);
  });

  test("the check still finds the original's names, also inside a longer text", async () => {
    const { ORIGINAL_LEFT } = await loadCheck();
    for (const text of [
      `UIComponent.extend("z2ui5.Component"`,
      `sap.ui.define(["z2ui5/core/Lib"]`,
      `{"z2ui5-display": {}}`,
      `"id": "z2ui5"`,
      `"semanticObject": "z2ui5"`,
    ]) {
      expect(ORIGINAL_LEFT.test(text), text).toBe(true);
    }
    for (const text of [
      `UIComponent.extend("nsz2ui5.Component"`,
      `sap.ui.define(["nsz2ui5/core/Lib"]`,
      `{"nsz2ui5-display": {}}`,
      `"id": "nsz2ui5"`,
      `"semanticObject": "nsz2ui5"`,
    ]) {
      expect(ORIGINAL_LEFT.test(text), text).toBe(false);
    }
  });

  test("the check fails the original's own texts - it is no check that passes everything", async () => {
    const { ORIGINAL_LEFT } = await loadCheck();
    const texts = await original();
    expect(ORIGINAL_LEFT.test(texts.bundleText)).toBe(true);
    expect(ORIGINAL_LEFT.test(texts.pageText)).toBe(true);
  });
});
