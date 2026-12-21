// Compare two transpiled checkouts containing ZCL_TST_DELTA in isolated
// processes. Each needs npm run downport && npm run auto_transpile and
// Playwright Chromium. From a writable results directory run
// node /path/to/pairedRoundtrip.bench.mjs /path/to/base /path/to/head
// Writes four HP-*.json files. Times are inclusive milliseconds. Each
// cycle alternates which checkout goes first. Discard three warmups.
// Change cell / Increment measure pointerdown to a DOM text change.
// Idle / Tail have no visible change, so measure fetch through JSON decode.
/* global window, document, sap, MutationObserver, requestAnimationFrame */
import { join } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { createRequire } from "node:module";
import { readFileSync, writeFileSync } from "node:fs";
import { fork } from "node:child_process";
import { once } from "node:events";
async function compare() {
  if (process.argv.length !== 4)
    throw Error("Pass the baseline checkout and new checkout directories");
  for (const mode of ["normal", "sticky"]) {
    const children = process.argv
      .slice(2)
      .map((cwd, i) =>
        fork(
          fileURLToPath(import.meta.url),
          ["10000", mode, i ? "after" : "before"],
          { cwd, env: { ...process.env, BENCH_OUTPUT: process.cwd() } },
        ),
      );
    const exits = children.map((c) => once(c, "exit"));
    const queues = children.map((c) => {
      const messages = [],
        waiting = [];
      c.on("message", (m) => {
        if (waiting.length) waiting.shift()(m);
        else messages.push(m);
      });
      return () =>
        messages.length
          ? Promise.resolve(messages.shift())
          : new Promise((resolve) => waiting.push(resolve));
    });
    const fail = new Promise((_, reject) =>
      children.forEach((c) =>
        c.on("exit", (code) => {
          if (code !== 0) reject(Error("Worker exit " + code));
        }),
      ),
    );
    async function run() {
      for (let cycle = 0; cycle < 15; cycle++) {
        for (let event = 0; event < 4; event++) {
          const a = cycle % 2;
          for (const i of [a, 1 - a]) {
            if ((await queues[i]()) !== "ready") throw Error("Expected ready");
            const done = queues[i]();
            children[i].send("go");
            if ((await done) !== "done") throw Error("Expected done");
          }
        }
        console.log(mode, cycle + 1);
      }
      await Promise.all(exits);
      for (const stage of ["before", "after"]) {
        const samples = JSON.parse(
          readFileSync("HP-" + stage + "-" + mode + ".json", "utf8"),
        );
        const median = (values) => {
          values.sort((a, b) => a - b);
          const mid = values.length / 2;
          return ((values[mid - 1] + values[mid]) / 2).toFixed(2);
        };
        for (const event of new Set(samples.map((s) => s.event))) {
          const data = samples.filter((s) => s.event === event);
          const duration = (r) =>
            event === "Idle" || event === "Tail" ? r.http : r.visible;
          console.log(stage, mode, event, {
            total: median(data.map(duration)),
            xml: median(data.map((r) => r.xml_stringify || 0)),
            excludingXml: median(
              data.map((r) => duration(r) - (r.xml_stringify || 0)),
            ),
            bytes: median(data.map((r) => r.bytes)),
          });
        }
      }
    }
    try {
      await Promise.race([run(), fail]);
    } finally {
      for (const child of children) if (child.exitCode === null) child.kill();
    }
  }
}
async function worker() {
  const root = pathToFileURL(process.cwd() + "/");
  const { chromium } = createRequire(new URL("package.json", root))(
    "playwright",
  );
  const { serve } = await import(new URL("node/srv/host.mjs", root));
  let scenario;
  const now = () => performance.now();
  const count = Number(process.argv[2] || 10000);
  if (!Number.isInteger(count) || count < 8 || count > 10000)
    throw Error("Use 8 to 10000 rows");
  const sticky = process.argv[3] === "sticky";
  let initial = true,
    sample = {};
  const runs = [];
  const timers = {
    handler:
      "main main_begin request_json_to_abap main_process main_end main_end_save response_abap_to_json main_end_reuse",
    action: "factory_by_frontend",
    app_cont:
      "db_load db_save model_update model_snapshot all_xml_stringify all_xml_parse model_json_stringify",
    serializer: "xml_of xml_of_stored narrow",
    util_context: "xml_stringify",
    srv_mdl_out: "main_snapshot main_changes json_cells main_json_stringify",
    zcl_tst_delta: "z2ui5_if_app$main",
  };
  for (const [part, names] of Object.entries(timers)) {
    const name = part.startsWith("zcl") ? part : "z2ui5_cl_ui5_" + part;
    const cls = (
      await import(new URL("node/output/project/" + name + ".clas.mjs", root))
    )[name];
    for (const key of names.split(" ")) {
      const obj = Object.hasOwn(cls, key) ? cls : cls.prototype;
      const fn = obj[key];
      if (!fn) throw Error(key);
      obj[key] = async function (...args) {
        const t = now();
        try {
          const result = await fn.apply(this, args);
          if (part === "zcl_tst_delta" && this.rows.array().length > count)
            this.rows.array().splice(count);
          if (part === "zcl_tst_delta" && sticky && initial) {
            initial = false;
            await args[0].client.get().z2ui5_if_client$set_session_stateful();
          }
          // The baseline has no Tail button. Use the same idle event on both
          // revisions and change the final row in the test fixture only.
          if (part === "zcl_tst_delta" && scenario === "Tail") {
            const field = this.rows.array()[count - 1].get().name;
            field.set(field.get() === "changed" ? "restored" : "changed");
          }
          if (key === "xml_stringify")
            sample.xmlBytes = Buffer.byteLength(result.get());
          return result;
        } finally {
          sample[key] = (sample[key] || 0) + now() - t;
        }
      };
    }
  }
  const server = await serve({ port: 0 });
  const url = "http://127.0.0.1:" + server.address().port + "/";
  server.prependListener("request", (req, res) => {
    if (req.method !== "POST") return;
    sample = {};
    const s = sample,
      t = now();
    res.once("finish", () => (s.server = now() - t));
  });
  const browser = await chromium.launch();
  try {
    const page = await browser.newPage();
    await page.route(url + "**", async (r) => {
      if (r.request().resourceType() !== "document") return r.continue();
      const res = await r.fetch();
      await r.fulfill({
        response: res,
        body: (await res.text())
          .replace(
            "https://sdk.openui5.org/resources/sap-ui-cachebuster/sap-ui-core.js",
            "https://sdk.openui5.org/1.144.0/resources/sap-ui-core.js",
          )
          .replace(
            /https:\/\/[^"']+?\/resources\/sap-ui-core.js/,
            "https://sdk.openui5.org/1.144.0/resources/sap-ui-core.js",
          ),
      });
    });
    await page.addInitScript(() => {
      const orig = window.fetch;
      window.fetch = async (...args) => {
        if (args[1]?.method?.toUpperCase() !== "POST") return orig(...args);
        const p = (window.mark = { fetch: performance.now() });
        const res = await orig(...args);
        p.headers = performance.now();
        const json = res.json.bind(res);
        res.json = async () => {
          const v = await json();
          p.json = performance.now();
          return v;
        };
        return res;
      };
      document.addEventListener(
        "pointerdown",
        () => (window.start = performance.now()),
        true,
      );
    });
    await page.goto(url + "?app_start=zcl_tst_delta");
    await page.getByText("Item 1", { exact: true }).waitFor();
    console.log("UI5", await page.evaluate(() => sap.ui.version));
    await page.evaluate(() => {
      const p = sap.ui.model.json.JSONModel.prototype,
        set = p.setData;
      p.setData = function (...a) {
        if (!a[0]?.ROWS) return set.apply(this, a);
        const s = window.mark;
        s.begin = performance.now();
        try {
          return set.apply(this, a);
        } finally {
          s.end = performance.now();
        }
      };
      new MutationObserver(() => {
        const m = window.mark;
        if (
          m?.json &&
          !m.dom &&
          document.body.innerText.includes(window.expected)
        ) {
          m.dom = performance.now();
          requestAnimationFrame(() => (m.frame = performance.now()));
        }
      }).observe(document.body, {
        subtree: true,
        characterData: true,
        childList: true,
      });
    });
    let i = 0,
      n = 0;
    for (let j = 0; j < 15; j++) {
      for (const event of ["Change cell", "Increment", "Idle", "Tail"]) {
        scenario = event;
        if (process.send) {
          await new Promise((resolve) => {
            process.once("message", resolve);
            process.send("ready");
          });
        }
        const expected =
          event === "Change cell"
            ? ++i % 2
              ? "One"
              : "Two"
            : event === "Increment"
              ? "Count " + ++n
              : "";
        await page.evaluate((x) => {
          window.expected = x;
          window.mark = null;
        }, expected);
        const posted = page.waitForResponse(
          (r) => r.request().method() === "POST",
        );
        await page
          .getByRole("button", {
            name: event === "Tail" ? "Idle" : event,
            exact: true,
          })
          .click();
        const res = await posted;
        const data = await res.json();
        sample.bytes = Buffer.byteLength(JSON.stringify(data));
        if (!sticky && event === "Change cell" && !data.MODEL_PATCH?.CELLS)
          throw Error("missing cells");
        if (expected)
          await page.waitForFunction(() => window.mark?.frame, null, {
            timeout: 4000,
          });
        else await page.waitForTimeout(40);
        const m = await page.evaluate(() => ({
          ...window.mark,
          start: window.start,
        }));
        const run = {
          event,
          ...sample,
          pre: m.fetch - m.start,
          http: m.json - m.fetch,
          body: m.json - m.headers,
          dispatch: m.begin - m.json,
          setData: m.end - m.begin,
          render: m.dom - m.end,
          visible: m.dom - m.start,
          frame: m.frame - m.start,
        };
        if (event === "Tail") {
          const name =
            data.MODEL_PATCH?.CELLS?.ROWS?.SET?.[0]?.[2] ??
            data.MODEL?.ROWS?.[count - 1]?.NAME;
          if (name !== (j % 2 ? "restored" : "changed"))
            throw Error("wrong final row");
        }
        process.send("done");
        if (j >= 3) runs.push(run);
      }
    }
    writeFileSync(
      join(
        process.env.BENCH_OUTPUT,
        "HP-" + process.argv[4] + (sticky ? "-sticky" : "-normal") + ".json",
      ),
      JSON.stringify(runs, null, 2),
    );
  } finally {
    await browser.close();
    server.close();
    server.closeAllConnections();
  }
}
if (process.send) await worker();
else await compare();
