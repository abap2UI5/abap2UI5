// @ts-check
// Loaded via ./fixtures so the ui5-1.71 project can pin the UI5 build the
// browser-level tests below boot with; the request-level tests are
// bootstrap-independent and run unchanged in every project.
const { test, expect } = require("./fixtures");
const { pageComponentId } = require("./pageComponent");

// End-to-end coverage of the abap2UI5 roundtrip against the transpiled
// backend (node/srv/express.mjs): the POST wire contract (request parsing,
// app dispatch, draft persistence and session chaining) plus the UI5 shell
// booting in a real browser and issuing the initial roundtrip.
//
// The transpiled backend renders backend-built view XML since the
// interface-attribute access in check_on_init went through a typed
// variable (see the comment there) - the historical "never returns view
// XML" limitation is gone, and the tests below assert the full cycle:
// initial view XML, then an event roundtrip whose model delta is
// applied before on_event and answered with the message box.

const HELLO_WORLD = "Z2UI5_CL_UI5_APP_HI_WORLD";

function frontBody(sFront) {
  return {
    value: {
      S_FRONT: {
        ORIGIN: "http://localhost:3000",
        PATHNAME: "/",
        SEARCH: "",
        ...sFront,
      },
    },
  };
}

test("starts an app via app_start and answers with a draft id", async ({
  request,
}) => {
  const res = await request.post("/", {
    data: frontBody({ SEARCH: "?app_start=z2ui5_cl_ui5_app_hi_world" }),
  });

  expect(res.status()).toBe(200);
  expect(res.headers()["content-type"]).toMatch(/^application\/json\b/i);
  expect(res.headers()["cache-control"]).toContain("no-store");
  const body = await res.json();
  expect(body.S_FRONT.APP).toBe(HELLO_WORLD);
  expect(body.S_FRONT.ID).toMatch(/^[0-9A-F]{32}$/);
  expect(body).toHaveProperty("MODEL");
});

test("chains the session draft across roundtrips", async ({ request }) => {
  const first = await (
    await request.post("/", {
      data: frontBody({ SEARCH: "?app_start=z2ui5_cl_ui5_app_hi_world" }),
    })
  ).json();

  // A follow-up roundtrip referencing the draft id restores the same app
  // from the draft table and answers with a fresh draft id.
  const second = await (
    await request.post("/", { data: frontBody({ ID: first.S_FRONT.ID }) })
  ).json();

  expect(second.S_FRONT.APP).toBe(HELLO_WORLD);
  expect(second.S_FRONT.ID).toMatch(/^[0-9A-F]{32}$/);
  expect(second.S_FRONT.ID).not.toBe(first.S_FRONT.ID);
});

// The view XML of a response, read from the slot's entry of its VIEWS
// section: "MAIN": { "XML": "<xml>", "OPT": {...}? }.
function displayedXml(body, slot = "MAIN") {
  return body.S_FRONT?.VIEWS?.[slot]?.XML;
}

// The message-box APP action of a response:
// ["MESSAGE_BOX","<type>","<text>",{...}?] in ACTIONS.
function messageBoxText(body) {
  for (const item of body.S_FRONT?.ACTIONS ?? []) {
    const args = Array.isArray(item) ? item : [];
    if (args[0] === "MESSAGE_BOX") return args[2];
  }
  return undefined;
}

test("returns the backend-built view XML on app start", async ({ request }) => {
  const body = await (
    await request.post("/", {
      data: frontBody({ SEARCH: "?app_start=z2ui5_cl_ui5_app_hi_world" }),
    })
  ).json();

  const xml = displayedXml(body);
  expect(xml).toContain("<mvc:View");
  expect(xml).toContain('value="{/NAME}"');
  expect(xml).toContain("BUTTON_POST");
  // the bound attribute is seeded in the model
  expect(body.MODEL).toHaveProperty("NAME");
});

test("applies the model delta before on_event and answers the event", async ({
  request,
}) => {
  const first = await (
    await request.post("/", {
      data: frontBody({ SEARCH: "?app_start=z2ui5_cl_ui5_app_hi_world" }),
    })
  ).json();

  // fire the hello-world button event, shipping the edited input value as
  // the model delta - the backend must apply it to the app object
  // BEFORE on_event runs and answer with the message box
  const second = await (
    await request.post("/", {
      data: {
        value: {
          MODEL: { NAME: "Roundtrip" },
          S_FRONT: {
            ORIGIN: "http://localhost:3000",
            PATHNAME: "/",
            SEARCH: "",
            ID: first.S_FRONT.ID,
            EVENT: "BUTTON_POST",
          },
        },
      },
    })
  ).json();

  expect(messageBoxText(second)).toBe("Your name is Roundtrip");
  // an event roundtrip without view_display must not resend the view
  expect(displayedXml(second)).toBeUndefined();
});

test("rejects a broken request body with a framework error", async ({
  request,
}) => {
  const res = await request.post("/", { data: "no json at all" });

  // The single top-level catch in z2ui5_cl_ui5_http_handler=>_main turns the
  // parse failure into a 500 carrying the full exception dump, so the frontend
  // shows the real reason instead of the generic SAP ICF 500 page: a header
  // line naming the framework and version, the message, and one block per
  // entry of the previous chain.
  expect(res.status()).toBe(500);
  expect(res.headers()["content-type"]).toMatch(/^text\/plain\b/i);
  expect(res.headers()["cache-control"]).toContain("no-store");
  const body = await res.text();
  expect(body).toContain("abap2UI5");
  expect(body).toContain("Json parsing error");
  expect(body).toContain("exception chain");
});

test("boots the UI5 shell in the browser and issues the initial roundtrip", async ({
  page,
}) => {
  const responsePromise = page.waitForResponse(
    (r) => r.request().method() === "POST",
  );
  await page.goto("/?app_start=z2ui5_cl_ui5_app_hi_world");

  const response = await responsePromise;
  expect(response.status()).toBe(200);
  const body = await response.json();
  expect(body.S_FRONT.APP).toBe(HELLO_WORLD);
  expect(body.S_FRONT.ID).toMatch(/^[0-9A-F]{32}$/);
});

test("renders the view, posts the input value and shows the message box", async ({
  page,
}) => {
  await page.goto("/?app_start=z2ui5_cl_ui5_app_hi_world");

  // the backend-built view really renders in the shell
  const input = page.locator("input").first();
  await input.waitFor();
  await input.fill("Browser");
  await page.getByRole("button", { name: "Post" }).click();

  // BUTTON_POST answers with message_box_display - a real dialog opens
  await expect(page.getByText("Your name is Browser")).toBeVisible();
});

test("ships only the edited path as the event roundtrip's MODEL delta, within budget", async ({
  page,
}) => {
  // The delta-transfer contract as a test: View1.eB collects the edited model
  // paths and Lib.buildDeltaFromPaths turns them into the request MODEL, so an
  // event roundtrip must carry ONLY what the user changed - never the full
  // view model (see the wire-format docs in bundle/webapp/core/Server.js).
  await page.goto("/?app_start=z2ui5_cl_ui5_app_hi_world");

  const input = page.locator("input").first();
  await input.waitFor();
  await input.fill("Payload");

  const requestPromise = page.waitForRequest((r) => r.method() === "POST");
  await page.getByRole("button", { name: "Post" }).click();
  const request = await requestPromise;

  const body = JSON.parse(request.postData() ?? "{}");
  // exactly the one edited path, with the edited value - no other attribute
  // may ride along (a second key here means the delta collection regressed
  // into a full-model push)
  expect(body.value.MODEL).toEqual({ NAME: "Payload" });

  // ... and a byte budget on top, so the contract stays measurable when the
  // app under test grows more bound attributes. Measured 2026-09-01: the
  // MODEL part is 18 bytes, the whole POST body 380 bytes (S_FRONT rides
  // along with hash/config). 256 is generous headroom for wire-format
  // changes and still an order of magnitude under any full-model push of a
  // real app.
  const modelBytes = Buffer.byteLength(
    JSON.stringify(body.value.MODEL),
    "utf8",
  );
  expect(modelBytes).toBeLessThan(256);
});

test("does not append a dangling '#' to the URL after app start", async ({
  page,
}) => {
  // Regression: with the manifest routing gone, nothing initialized the
  // HashChanger's hasher singleton anymore, so the app-state cleanup in
  // Router.sync (replaceHash(""), run once per response by View1's
  // after-render phase) rewrote every started app's URL to ".../path#".
  // Component.init now initializes the HashChanger explicitly.
  const responsePromise = page.waitForResponse(
    (r) => r.request().method() === "POST",
  );
  await page.goto("/?app_start=z2ui5_cl_ui5_app_hi_world");
  await responsePromise;

  // Router.sync runs right after the system actions of
  // _processAfterRendering, which flags the response as processed right
  // before that phase - wait for the flag plus a settle tick so the
  // (synchronous) hash rewrite, if any, has happened before asserting.
  // The response sits on the page component's context (Component.init
  // creates it; the component is the one the page's embed control runs).
  const componentId = await pageComponentId(page);
  await page.waitForFunction((id) => {
    const Component = window.sap?.ui?.require?.("sap/ui/core/Component");
    if (!Component) return false;
    const component = Component.getComponentById
      ? Component.getComponentById(id)
      : Component.get(id);
    return component?.ctx?.state.oResponse?._processed === true;
  }, componentId);
  await page.waitForTimeout(100);

  expect(page.url()).not.toContain("#");
});

test("the page asks for the frontend by its version, and the browser may keep it", async ({
  page,
}) => {
  // The GET page tells its control the version of the frontend it serves
  // (componentData.bundle -> bundleVersion), the control asks for the bundle
  // by it, and the backend lets the browser keep that answer: a start costs
  // no request for the frontend once it is cached. Without the version - a
  // host that does not know it - the bundle is revalidated on every load.
  const bundle = page.waitForResponse((r) => r.url().includes("z2ui5-bundle="));
  await page.goto("/");
  const response = await bundle;
  expect(response.status()).toBe(200);
  expect(new URL(response.url()).searchParams.get("z2ui5-bundle")).toMatch(
    /^[0-9a-f]{16}$/,
  );
  expect(response.headers()["cache-control"]).toBe(
    "private, max-age=31536000, immutable",
  );

  const plain = await page.request.get("/?z2ui5-bundle");
  expect(plain.headers()["cache-control"]).toBe("private, no-cache");
});

test("legacy and mismatched model bases get the complete model", async ({
  request,
}) => {
  let body = await (
    await request.post("/", {
      data: frontBody({ SEARCH: "?app_start=zcl_tst_delta" }),
    })
  ).json();
  for (const base of [undefined, "stale"]) {
    body = await (
      await request.post("/", {
        data: frontBody({
          ID: body.S_FRONT.ID,
          EVENT: "NEXT",
          MODEL_BASE: base,
        }),
      })
    ).json();
    expect(body.MODEL_PATCH).toBeUndefined();
    expect(body.MODEL.ROWS).toHaveLength(10000);
  }
  expect(body.MODEL.STATUS).toBe(2);
});

test("a server without patch support gets the original protocol 3 request", async ({
  page,
}) => {
  await page.route("http://localhost:3000/**", async (route) => {
    if (route.request().method() !== "POST") return route.fallback();
    const response = await route.fetch();
    const headers = { ...response.headers() };
    delete headers["x-abap2ui5-patch"];
    await route.fulfill({ response, headers });
  });
  await page.goto("/?app_start=zcl_tst_delta");
  await expect(page.getByText("Item 1", { exact: true })).toBeVisible();
  const posted = page.waitForResponse((r) => r.request().method() === "POST");
  await page.getByRole("button", { name: "Increment" }).click();
  const response = await posted;
  expect(response.request().headers()["x-abap2ui5-patch"]).toBeUndefined();
  const front = response.request().postDataJSON().value.S_FRONT;
  expect(front).not.toHaveProperty("MODEL_BASE");
  expect(front).not.toHaveProperty("CELL_PATCH");
  const body = await response.json();
  expect(body.MODEL_PATCH).toBeUndefined();
  expect(body.MODEL.ROWS).toHaveLength(10000);
  await expect(page.getByText("Count 1")).toBeVisible();
});

test("model patches keep rows across a no-op and echo edits with a changed table", async ({
  page,
}) => {
  test.setTimeout(90000);
  await page.goto("/?app_start=zcl_tst_delta");
  async function press(name) {
    const posted = page.waitForResponse((r) => r.request().method() === "POST");
    await page.getByRole("button", { name }).click();
    const response = await posted;
    const sent = response.request().postDataJSON().value;
    expect(sent.S_FRONT).not.toHaveProperty("MODEL_BASE");
    expect(sent.S_FRONT).not.toHaveProperty("CELL_PATCH");
    expect(response.request().headers()["x-abap2ui5-patch"]).toBe("cells");
    const body = await response.json();
    expect(body.MODEL).toBeUndefined();
    if (name !== "Idle")
      expect(body.MODEL_PATCH?.BASE_ID).toBe(sent.S_FRONT.ID);
    return { sent, patch: body.MODEL_PATCH };
  }
  await expect(page.getByText("Item 1", { exact: true })).toBeVisible();
  expect((await press("Idle")).patch).toBeUndefined();
  expect((await press("Increment")).patch.SET).toEqual({ STATUS: 1 });
  await expect(page.getByText("Count 1")).toBeVisible();
  await expect(page.getByText("Item 1", { exact: true })).toBeVisible();
  await page.getByRole("textbox").fill("abc");
  const { sent, patch } = await press("Change row");
  expect(sent.MODEL).toEqual({ NOTE: "abc" });
  expect(patch.SET.NOTE).toBe("abc");
  expect(patch.SET.ROWS).toBeUndefined();
  expect(patch.CELLS.ROWS).toEqual({
    LENGTH: 10000,
    SET: [[0, "NAME", "Changed abc"]],
  });
  expect(patch.SET.STATUS).toBeUndefined();
  await expect(page.getByText("Changed abc")).toBeVisible();
  const cell = (await press("Change cell")).patch;
  expect(cell.SET).toEqual({});
  expect(cell.CELLS.ROWS.SET).toEqual([[0, "NAME", "One"]]);
  await expect(page.getByText("One", { exact: true })).toBeVisible();
  const grown = (await press("Grow")).patch;
  expect(grown.CELLS).toBeUndefined();
  expect(grown.SET.ROWS).toHaveLength(10001);
  await expect(page.getByText("Count 1")).toBeVisible();
});

test("root-only clients receive the entire changed table", async ({
  request,
}) => {
  const first = await (
    await request.post("/", {
      data: frontBody({ SEARCH: "?app_start=zcl_tst_delta" }),
    })
  ).json();
  const id = first.S_FRONT.ID;
  const body = await (
    await request.post("/", {
      data: frontBody({ ID: id, MODEL_BASE: id, EVENT: "CELL" }),
    })
  ).json();
  expect(body.MODEL_PATCH.CELLS).toBeUndefined();
  expect(body.MODEL_PATCH.SET.ROWS).toHaveLength(10000);
  expect(body.MODEL_PATCH.SET.ROWS[0].NAME).toBe("One");
});

test("submitted tables and large updates stay complete", async ({
  request,
}) => {
  const start = await (
    await request.post("/", {
      data: frontBody({ SEARCH: "?app_start=zcl_tst_delta" }),
    })
  ).json();
  let id = start.S_FRONT.ID;
  for (const event of ["CELL", "BULK"]) {
    const data = frontBody({
      ID: id,
      MODEL_BASE: id,
      CELL_PATCH: true,
      EVENT: event,
    });
    if (event === "CELL")
      Object.assign(data.value, {
        MODEL: { ROWS: { __delta: { 1: { QUANTITY: 42 } } } },
      });
    const body = await (await request.post("/", { data })).json();
    expect(body.MODEL_PATCH.CELLS).toBeUndefined();
    const rows = body.MODEL_PATCH.SET.ROWS;
    expect(rows).toHaveLength(10000);
    expect(rows[0].NAME).toBe("One");
    expect(rows[1].QUANTITY).toBe(event === "CELL" ? 42 : 0);
    id = body.S_FRONT.ID;
  }
});

// Opt in with BENCH_MODEL_DELTA=1 or BENCH_MODEL_DELTA=cells and --workers=1. Alternate
// legacy and negotiated requests on one draft, with the same interception
// cost on both paths. No machine-specific timing thresholds in CI.
if (["1", "cells"].includes(process.env.BENCH_MODEL_DELTA || "")) {
  const cells = process.env.BENCH_MODEL_DELTA === "cells";
  test("model delta benchmark", async ({ page }, testInfo) => {
    test.setTimeout(180000);
    const { gzipSync } = require("node:zlib");
    let full = true;
    await page.route("http://localhost:3000/**", async (route) => {
      if (route.request().method() !== "POST") return route.fallback();
      if (!full) return route.fallback();
      const headers = { ...route.request().headers() };
      headers["x-abap2ui5-patch"] = cells ? "roots" : undefined;
      return route.fallback({ headers });
    });
    await page.goto("/?app_start=zcl_tst_delta");
    const button = page.getByRole("button", {
      name: cells ? "Change cell" : "Increment",
    });
    await expect(button).toBeVisible();
    const samples = [];
    for (let i = 1; i <= 24; i++) {
      full = i % 4 === 1 || i % 4 === 0;
      const posted = page.waitForResponse(
        (r) => r.request().method() === "POST",
      );
      await button.evaluate((el) => {
        el.addEventListener("pointerdown", () => performance.mark("press"), {
          once: true,
        });
      });
      await button.click();
      const response = await posted;
      const expected = cells ? (i % 2 ? "One" : "Two") : "Count " + i;
      await page.waitForFunction(
        (text) => document.body.innerText.includes(text),
        expected,
        { timeout: 10000 },
      );
      const ms = await page.evaluate(() => {
        const elapsed = performance.measure("visible", "press").duration;
        performance.clearMarks("press");
        return elapsed;
      });
      const bytes = await response.body();
      const data = JSON.parse(bytes.toString());
      if (cells) {
        if (full) expect(data.MODEL_PATCH.SET.ROWS[0].NAME).toBe(expected);
        else
          expect(data.MODEL_PATCH.CELLS.ROWS.SET).toEqual([
            [0, "NAME", expected],
          ]);
      } else {
        expect(full ? data.MODEL.STATUS : data.MODEL_PATCH.SET.STATUS).toBe(i);
      }
      if (i > 4)
        samples.push({
          full,
          ms,
          bytes: bytes.length,
          gzip: gzipSync(bytes).length,
          http: response.request().timing().responseEnd,
        });
    }
    await expect(
      page.getByText(cells ? "Two" : "Item 1", { exact: true }),
    ).toBeVisible();
    console.log("DELTA_RESULT", testInfo.project.name, JSON.stringify(samples));
  });
}

if (process.env.BENCH_MODEL_DELTA === "cells") {
  test("cell delta HTTP benchmark", async ({ request }) => {
    test.setTimeout(180000);
    const first = await (
      await request.post("/", {
        data: frontBody({ SEARCH: "?app_start=zcl_tst_delta" }),
      })
    ).json();
    let id = first.S_FRONT.ID;
    const samples = [];
    for (let i = 1; i <= 24; i++) {
      const full = i % 4 === 1 || i % 4 === 0;
      const data = frontBody({
        ID: id,
        MODEL_BASE: id,
        CELL_PATCH: full ? undefined : true,
        EVENT: "CELL",
      });
      const start = performance.now();
      const response = await request.post("/", { data });
      const bytes = await response.body();
      const ms = performance.now() - start;
      const body = JSON.parse(bytes.toString());
      const patch = body.MODEL_PATCH;
      const value = full ? patch.SET.ROWS[0].NAME : patch.CELLS.ROWS.SET[0][2];
      expect(value).toBe(i % 2 ? "One" : "Two");
      id = body.S_FRONT.ID;
      if (i > 4) samples.push({ full, ms, bytes: bytes.length });
      await response.dispose();
    }
    console.log("DELTA_RESULT http", JSON.stringify(samples));
  });
}

test("live sessions negotiate patches only against their prior live id", async ({
  page,
}) => {
  await page.goto("/?app_start=zcl_tst_delta");
  const press = async (name) => {
    const response = page.waitForResponse(
      (r) => r.request().method() === "POST",
    );
    await page.getByRole("button", { name, exact: true }).click();
    return (await response).json();
  };
  await expect(page.getByText("Item 1", { exact: true })).toBeVisible();
  const live = await press("Stateful");
  const first = await press("Change cell");
  expect(first.MODEL_PATCH.BASE_ID).toBe(live.S_FRONT.ID);
  expect(first.MODEL_PATCH.CELLS.ROWS.SET).toEqual([[0, "NAME", "One"]]);
  await expect(page.getByText("One", { exact: true })).toBeVisible();
  const last = await press("Tail");
  expect(last.MODEL_PATCH.CELLS.ROWS.SET).toEqual([[9999, "NAME", "Last"]]);
  await page.route("http://localhost:3000/**", (route) => {
    if (route.request().method() !== "POST") return route.fallback();
    const body = route.request().postDataJSON();
    body.value.S_FRONT.ID = live.S_FRONT.ID;
    return route.fallback({ postData: JSON.stringify(body) });
  });
  const stale = await press("Idle");
  expect(stale.MODEL_PATCH).toBeUndefined();
  expect(stale.MODEL.ROWS[9999].NAME).toBe("Last");
});

test("a debounced burst issues one roundtrip", async ({ page }) => {
  await page.goto("/?app_start=zcl_tst_delta");
  const button = page.getByRole("button", { name: "Burst" });
  await expect(button).toBeVisible();
  let posts = 0;
  page.on("request", (r) => {
    if (r.method() === "POST") posts++;
  });
  await button.evaluate((el) => {
    const button = window.sap.ui.getCore().byId(el.id);
    for (let i = 0; i < 10; i++) button.firePress();
  });
  await expect(page.getByText("Count 1", { exact: true })).toBeVisible();
  expect(posts).toBe(1);
});

// Compare both update paths on the same JSONModel and the same cell patch.
// No timing threshold. One real binding must fire per change in either mode.
if (process.env.BENCH_BINDINGS === "1") {
  test("binding sweep benchmark", async ({ page }, info) => {
    await page.goto("/?app_start=zcl_tst_delta");
    await expect(page.getByText("Item 1", { exact: true })).toBeVisible();
    const samples = await page.evaluate(() => {
      const ui = window.sap.ui;
      const Server = ui.require("z2ui5/core/Server");
      const Slots = ui.require("z2ui5/core/actions/Slots");
      const Model = ui.require("sap/ui/model/json/JSONModel");
      const model = new Model({
        ROWS: Array.from({ length: 10000 }, (_, i) => ({ NAME: String(i) })),
      });
      model._z2ui5Tracked = true;
      model._z2ui5ModelBase = "d";
      const ctx = {
        state: {
          oView: { getModel: () => model },
          oSentModel: model,
          slotApp: { MAIN: "A" },
          viewSizeLimits: {},
          oResponse: { APP: "A", ID: "d" },
        },
      };
      let events = 0;
      const bindings = Array.from({ length: 1000 }, (_, i) => {
        const b = model.bindProperty("/ROWS/" + i + "/NAME");
        b.attachChange(() => events++);
        b.initialize();
        return b;
      });
      const samples = [];
      const request = {
        id: "d", patch: "cells",
      };
      for (let i = 0; i < 24; i++) {
        const targeted = i % 4 === 1 || i % 4 === 2;
        const before = events;
        const original = model.getData().ROWS;
        const start = performance.now();
        for (let j = 0; j < 20; j++) {
          const plan = targeted ? {} : undefined;
          const response = {
            S_FRONT: { APP: "A", ID: "d" },
            MODEL_PATCH: {
              BASE_ID: "d",
              SET: {},
              CELLS: {
                ROWS: {
                  LENGTH: 10000,
                  SET: [[0, "NAME", String(i * 20 + j + 1)]],
                },
              },
            },
          };
          const next = Server._responseModel(ctx, request, response, plan);
          ctx.state.oResponse = {
            APP: "A",
            ID: "d",
            OVIEWMODEL: next,
            _patchPlan: plan?.tables ? plan : undefined,
          };
          Slots.action(ctx, "updateModel");
        }
        const ms = (performance.now() - start) / 20;
        if (events - before !== 20) throw Error("Missing binding notification");
        if (i >= 4)
          samples.push({
            targeted,
            ms,
            reused: original === model.getData().ROWS,
          });
      }
      bindings.forEach((b) => b.destroy());
      model.destroy();
      return samples;
    });
    console.log("BINDING_RESULT", info.project.name, JSON.stringify(samples));
  });
}
