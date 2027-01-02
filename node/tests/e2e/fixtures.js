// @ts-check
// Shared fixture for the browser e2e specs: lets a Playwright project pin
// the UI5 build the app boots with, turning the OpenUI5 1.71 compatibility
// rules (AGENTS.md rules 12, 13, 15-18) into an executable gate instead of
// reviewer lore (see the ui5-1.71 project in ../../playwright.config.js).
//
// The backend GET page hardcodes the evergreen CDN bootstrap and the
// default theme (z2ui5_cl_ui5_user_exit=>set_config_http_get). The `ui5Src` /
// `ui5Theme` project options rewrite those attributes in the served HTML
// before it reaches the browser; UI5 derives its resource root from the
// script tag's src, so rewriting the bootstrap URL is enough - every later
// module request follows it. A project that sets neither option gets the
// page untouched. All four projects pin ui5Src now - the default legs to
// the PINNED_UI5_SRC in ../../playwright.config.js (a moving evergreen CDN
// could turn a green pull request red without any change here), the
// ui5-1.71 leg to the oldest supported release.
//
// Offline runs: when the UI5 CDN is unreachable (sandboxed environments),
// point UI5_PINNED_RESOURCES at a local OpenUI5 `resources/` directory of
// the pinned release (e.g. assembled from the @openui5/* npm packages);
// every request under the pinned bootstrap's resources/ root is then
// served from that directory instead of the network. Such a tree is
// source-only - no library-preload bundles - so the ui5loader fetches
// every module synchronously and evals it, which the framework's default
// CSP refuses (AGENTS.md rule 13). The offline run therefore adds
// 'unsafe-eval' to the served page's script-src, and ONLY then: the CDN
// legs run under the shipped CSP, which is what keeps rule 13 gated.
// The same tree's sap-ui-core.js is the DEV bootstrap, which
// document.write()s two inline scripts of its own - the built bundle the
// CDN serves runs the same two calls inside itself. The shipped policy
// allows inline script by hash only (the page's own script, see
// z2ui5_cl_ui5_http_handler=>_csp_add_script_hash), so the offline run
// lists exactly these two by hash as well, rather than putting
// 'unsafe-inline' back into the policy under test (a browser would ignore
// it next to the page's hash anyway). Identical in 1.71 and 1.144.
const crypto = require("crypto");
const fs = require("fs");
const path = require("path");
const base = require("@playwright/test");

// The exact attributes the default exit writes into the GET page - keep in
// sync with z2ui5_cl_ui5_user_exit=>set_config_http_get.
const DEFAULT_BOOTSTRAP =
  'src="https://sdk.openui5.org/resources/sap-ui-cachebuster/sap-ui-core.js"';
const DEFAULT_THEME = 'data-sap-ui-theme="sap_horizon"';

// The inline scripts the source-only dev bootstrap writes - see the header
const DEV_BOOTSTRAP_HASHES = [
  'sap.ui.requireSync("sap/ui/core/Core");',
  "sap.ui.getCore().boot && sap.ui.getCore().boot();",
]
  .map(
    (script) =>
      `'sha256-${crypto.createHash("sha256").update(script, "utf8").digest("base64")}'`,
  )
  .join(" ");

/**
 * Pin the UI5 build (and theme) a page boots with - what the `page` fixture
 * below does for every spec that takes it. A spec that shares one page
 * across its tests (browser.newPage() in a beforeAll, where no test-scoped
 * fixture is available) calls it itself, with its project's options:
 *
 *   test.beforeAll(async ({ browser }, testInfo) => {
 *     page = await browser.newPage();
 *     await pinUi5(page, testInfo.project.use);
 *     ...
 *
 * @param {import('@playwright/test').Page} page
 * @param {{ ui5Src?: string, ui5Theme?: string }} options
 * @param {string} [origin] The benchmark serves each attempt on its own loopback port.
 */
async function pinUi5(page, { ui5Src, ui5Theme } = {}, origin = "http://localhost:3000") {
  if (ui5Src) {
    // resolved: the escape guard below compares against the absolute path, so
    // a relative one answered every file with a 404
    const localResources = process.env.UI5_PINNED_RESOURCES && path.resolve(process.env.UI5_PINNED_RESOURCES);
    if (localResources) {
      const resourceBase = ui5Src.replace(/sap-ui-core\.js$/, "");
      await page.route(
        (url) => url.href.startsWith(resourceBase),
        (route) => {
          const rel = decodeURIComponent(
            route.request().url().slice(resourceBase.length).split("?")[0],
          );
          const file = path.join(localResources, rel);
          // Guard the join against escaping the resources dir, and answer
          // a missing file (library-preload.js or the built theme css of
          // a source-only tree) with a plain 404 so the ui5loader falls
          // back instead of waiting on the unreachable network.
          if (
            file.startsWith(localResources + path.sep) &&
            fs.existsSync(file)
          ) {
            return route.fulfill({ path: file });
          }
          return route.fulfill({ status: 404, body: "not found" });
        },
      );
    }
    await page.route(
      (url) => url.origin === origin,
      async (route) => {
        if (route.request().resourceType() !== "document") {
          return route.fallback();
        }
        const response = await route.fetch();
        const contentType = response.headers()["content-type"] || "";
        if (!contentType.includes("text/html")) {
          return route.fulfill({ response });
        }
        let body = await response.text();
        body = body.split(DEFAULT_BOOTSTRAP).join(`src="${ui5Src}"`);
        if (localResources) {
          // the source-only tree evals and its dev bootstrap writes two
          // inline scripts - see the header
          body = body.replace(
            "script-src 'self'",
            `script-src 'self' 'unsafe-eval' ${DEV_BOOTSTRAP_HASHES}`,
          );
        }
        if (ui5Theme) {
          body = body
            .split(DEFAULT_THEME)
            .join(`data-sap-ui-theme="${ui5Theme}"`);
        }
        return route.fulfill({ response, body });
      },
    );
  }
}

const test = base.test.extend({
  // Full URL of the sap-ui-core.js to boot instead of the evergreen CDN
  // build (project option; unset = leave the page untouched).
  ui5Src: [undefined, { option: true }],
  // Theme to boot instead of the default - sap_horizon only exists since
  // UI5 1.102, so a pinned 1.71 run needs sap_fiori_3.
  ui5Theme: [undefined, { option: true }],
  page: async ({ page, ui5Src, ui5Theme }, use) => {
    await pinUi5(page, { ui5Src, ui5Theme });
    await use(page);
  },
});

module.exports = { test, expect: base.expect, pinUi5 };
