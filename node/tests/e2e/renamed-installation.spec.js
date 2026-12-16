// @ts-check
// Two installations of abap2UI5 on ONE page: the original (z2ui5) and a
// renamed one, the way a Fiori launchpad session holds the apps of two
// installations of different versions. A renamed installation is generated
// under a UI5 namespace of its own (tools/app2abap/ui5-namespace.js,
// .github/scripts/rename-frontend.mjs) - its modules zmyui5/core/*, its
// component zmyui5.Component, its controls zmyui5.cc.* - so the UI5 loader,
// which holds ONE module per name for the whole page, gives each
// installation its own frontend instead of running the second on the
// first's.
//
// The page is the original's (its GET page, app zcl_tst_cc, whose views
// carry a custom control written the way every app writes it:
// xmlns:z2ui5="z2ui5.cc"). The renamed installation's bundle and custom
// controls bundle are the texts the generator builds for it
// (buildTexts({ ui5Namespace })), served from this origin through a route -
// the transpiled backend serves the original's - and its app is started
// through the renamed bundle's own embed module (zmyui5/embed), the call
// its embed control makes. Both run the same app against the same backend:
// the renamed frontend maps the app's z2ui5.cc onto zmyui5.cc and renders
// the control out of its OWN custom controls bundle.
//
// What it does not cover: a real launchpad (two BSPs, two target mappings,
// two backends of different versions) - that needs a system.
const path = require("path");
const { execFileSync } = require("child_process");
const { test, expect } = require("./fixtures");
const { appSettled } = require("./pageComponent");

const GEN = require(
  path.join(__dirname, "..", "..", "..", "tools", "app2abap", "trans2abap.js"),
);

const RENAMED = "zmyui5";
const BUNDLE_PATH = "/zmyui5-bundle.js";
const APP = "zcl_tst_cc";

/** @type {Promise<any> | undefined} */
let texts;
// buildTexts reads the embed control from its pinned checkout, which only
// the generator materialises itself (node/setup/fetch-deps.mjs - a no-op
// where it is at its pin)
const renamedTexts = () => {
  if (!texts) {
    execFileSync(
      process.execPath,
      [path.join(__dirname, "..", "..", "setup", "fetch-deps.mjs")],
      { stdio: ["ignore", "ignore", "inherit"] },
    );
    texts = GEN.buildTexts({ ui5Namespace: RENAMED });
  }
  return texts;
};

// the renamed installation's node, on this origin: its bundle, and its
// custom controls bundle (core/CustomControls asks the URL the bundle came
// from, ?z2ui5-bundle=cc&z2ui5-version=<its digest>)
async function serveRenamed(page, nodePath) {
  const { bundleText, ccText, ccHash } = await renamedTexts();
  const asked = [];
  await page.route(
    (url) => url.pathname === BUNDLE_PATH,
    (route) => {
      const url = new URL(route.request().url());
      asked.push(url.search);
      const cc = url.searchParams.get("z2ui5-bundle") === "cc";
      if (cc && url.searchParams.get("z2ui5-version") !== ccHash) {
        return route.fulfill({ status: 404, body: "wrong version" });
      }
      return route.fulfill({
        contentType: "application/javascript",
        body: cc
          ? ccText
          : bundleText.replace(GEN.NODE_PATH_TOKEN, () => nodePath),
      });
    },
  );
  return asked;
}

test("an original and a renamed installation run side by side on one page, each on its own modules", async ({
  page,
}) => {
  test.setTimeout(120_000);
  const errors = [];
  page.on("pageerror", (e) => errors.push(String(e)));
  const moduleFetches = [];
  page.on("request", (request) => {
    // a module of either frontend asked of the server as a file of its own
    // - what must never happen: both come as bundles
    const { pathname } = new URL(request.url());
    if (/^\/(z2ui5|zmyui5)\//.test(pathname)) moduleFetches.push(pathname);
  });

  // the original's node path, as its own bundle carries it
  const original = await (await page.request.get("/?z2ui5-bundle")).text();
  const nodePath = /nodePath:"([^"]*)"/.exec(original)?.[1] ?? "/";
  const asked = await serveRenamed(page, nodePath);

  // cc=main: the app's first MAIN view carries the control. The app reads
  // it from the page's location, which only a component that owns the page
  // sends (core/Server) - the original's here; the renamed one, embedded,
  // gets its control through the app's button below
  await page.goto(`/?app_start=${APP}&cc=main`);
  await appSettled(page);

  // the renamed installation: its bundle, and its app through its embed
  // module - next to the original's, on the same page
  const renamedId = await page.evaluate(
    ([src, app]) =>
      new Promise((resolve, reject) => {
        const host = document.createElement("div");
        host.id = "renamed-host";
        host.style.height = "50%";
        document.body.appendChild(host);
        const script = document.createElement("script");
        script.src = src;
        script.onerror = () => reject(new Error("bundle not loaded"));
        script.onload = () =>
          setTimeout(() => {
            const sap = /** @type {any} */ (window).sap;
            const embed = sap.ui.require("zmyui5/embed");
            if (!embed) return reject(new Error("no zmyui5/embed module"));
            embed
              .create({ endpoint: "/", app })
              .then((/** @type {any} */ container) => {
                container.placeAt(host);
                resolve(container.getComponent());
              }, reject);
          }, 0);
        document.head.appendChild(script);
      }),
    [BUNDLE_PATH, APP],
  );

  // the renamed component has built its main view
  await page.waitForFunction((id) => {
    const Component = /** @type {any} */ (window).sap.ui.require(
      "sap/ui/core/Component",
    );
    const component = Component.getComponentById
      ? Component.getComponentById(id)
      : Component.get(id);
    const state = component?.ctx?.state;
    return Boolean(state?.oView) && !state.isBusy;
  }, renamedId);

  // the renamed installation's app: a roundtrip event of the renamed
  // frontend, and a MAIN view with the control in answer
  await page
    .locator("#renamed-host")
    .getByRole("button", { name: "main view with a control" })
    .click();

  // both MAIN views carry the custom control - one per installation
  await expect(page.locator('input[inputmode="numeric"]')).toHaveCount(2, {
    timeout: 30_000,
  });

  const facts = await page.evaluate((id) => {
    const sap = /** @type {any} */ (window).sap;
    const Component = sap.ui.require("sap/ui/core/Component");
    const Element = sap.ui.require("sap/ui/core/Element");
    const byId = (/** @type {string} */ elementId) =>
      Element?.getElementById
        ? Element.getElementById(elementId)
        : sap.ui.getCore().byId(elementId);
    const component = Component.getComponentById
      ? Component.getComponentById(id)
      : Component.get(id);
    // the class of the control that renders each numeric input
    const controls = [
      ...document.querySelectorAll('input[inputmode="numeric"]'),
    ].map((input) => {
      const control = byId(input.id.replace(/-inner$/, ""));
      return {
        inRenamed: Boolean(input.closest("#renamed-host")),
        name: control?.getMetadata().getName(),
      };
    });
    return {
      component: component.getMetadata().getName(),
      originalLib: Boolean(sap.ui.require("z2ui5/core/Lib")),
      renamedLib: Boolean(sap.ui.require("zmyui5/core/Lib")),
      sameLib:
        sap.ui.require("z2ui5/core/Lib") === sap.ui.require("zmyui5/core/Lib"),
      renamedNamespace: sap.ui.require("zmyui5/core/Lib")?.NAMESPACE,
      originalNamespace: sap.ui.require("z2ui5/core/Lib")?.NAMESPACE,
      controls,
    };
  }, renamedId);

  expect(facts.component).toBe("zmyui5.Component");
  expect(facts.originalLib).toBe(true);
  expect(facts.renamedLib).toBe(true);
  expect(facts.sameLib).toBe(false);
  expect(facts.originalNamespace).toBe("z2ui5");
  expect(facts.renamedNamespace).toBe("zmyui5");
  expect(facts.controls).toEqual(
    expect.arrayContaining([
      { inRenamed: false, name: "z2ui5.cc.InputExt" },
      { inRenamed: true, name: "zmyui5.cc.InputExt" },
    ]),
  );
  // the renamed frontend asked ITS node for its controls, under its digest
  expect(asked.some((search) => /z2ui5-bundle=cc/.test(search))).toBe(true);
  expect(moduleFetches).toEqual([]);
  expect(errors).toEqual([]);
});
