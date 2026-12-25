import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { references } from "../../tools/app-benchmark/conditions.mjs";
import { diagnostic, compilerReason } from "../../tools/app-benchmark/feedback.mjs";
import { tasks } from "../../tools/app-benchmark/cases.mjs";
import { extensionTasks } from "../../tools/app-benchmark/extension.mjs";
import { compare, suiteId, summarize } from "../../tools/app-benchmark/score.mjs";

const runner = fileURLToPath(new URL("../../tools/app-benchmark/run.mjs", import.meta.url));
const run = (...args) => spawnSync(process.execPath, [runner, ...args], { encoding: "utf8" });
const success = { compiled: true, rendered: true, passed: true, tokens: 100 };
const wrong = { ...success, passed: false };
const broken = { compiled: false, rendered: false, passed: false, lint: { rules: ["obsolete-binder"] } };
const row = (id, ...attempts) => ({ id, attempts });

test("prompts resolve to the plugin cases and name unambiguous ABAP source files", () => {
  const result = run("--prompts");
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(JSON.parse(result.stdout), tasks());
  for (const task of tasks()) {
    assert.ok(task.prompt.includes("sap.m.Page"));
    assert.equal(task.classes.length, ["two-apps", "nav-keep-state"].includes(task.id) ? 2 : 1);
    for (const name of task.classes) assert.match(name, /^zcl_eval_\w+$/);
  }
  assert.equal(run("--case", "unknown", "--prompts").status, 2);
  assert.equal(run("--input", ".", "--label", "test", "--attempts", "0").status, 2);
});

test("missing and broken submissions stay in the denominator, absent usage is unknown", () => {
  const rows = [row("a", success), row("b", wrong, success), row("c", broken), row("d")];
  assert.deepEqual(summarize(rows), {
    tasks: 4, submitted: 3, firstCompile: 2, firstRender: 2, firstPass: 1, firstPassWithoutErrors: 0, passed: 2,
    firstPassRate: 0.25, passRate: 0.5, meanRepairsToPass: 0.5, obsoleteApiTasks: 1,
    tasksWithTokenCounts: 2, meanTokens: 150,
  });
  const none = summarize([row("a", broken, wrong)]);
  assert.equal(none.meanTokens, null);
  assert.equal(none.meanRepairsToPass, null);
});

test("release comparison names gains and regressions even at the same pass rate", () => {
  const suite = suiteId(tasks(), "ui5");
  const baseline = { schema: 1, suite, limit: 2, rows: [row("a", success), row("b", broken)] };
  const report = { ...baseline, rows: [row("a", wrong), row("b", wrong, success)] };
  assert.deepEqual(compare(report, baseline), { improved: ["b"], regressed: ["a"], firstPassDelta: -1 });
  assert.throws(() => compare(report, { ...baseline, limit: 1 }));
  assert.throws(() => compare(report, { ...baseline, suite: suiteId(tasks(), "other") }));
  assert.notEqual(suite, suiteId(tasks().slice(1), "ui5"));
});

test("the extension suite's id follows the file its browser checks live in", () => {
  // the task JSON carries no check( ) - the file does, and it is extension.mjs
  const selected = extensionTasks();
  const plain = file => createHash("sha256").update(JSON.stringify({ tasks: selected, ui5: "ui5" }))
    .update(readFileSync(new URL("../../tools/app-benchmark/" + file, import.meta.url))).digest("hex");
  assert.equal(suiteId(selected, "ui5"), plain("extension.mjs"));
  assert.notEqual(suiteId(selected, "ui5"), plain("cases.mjs"));
});

test("the migration prompt carries only the old ABAP class and both conditions use the same tasks", () => {
  const all = tasks();
  assert.equal(all.length, 10);
  const stock = all.find(t => t.id === "migrate-old-table");
  assert.match(stock.prompt, /CLASS zcl_eval_stock DEFINITION/);
  assert.match(stock.prompt, /_bind_edit/);
  assert.doesNotMatch(stock.prompt, /<abapGit|graders:|#!\/usr/);
  assert.deepEqual(references("unaided"), {});
  const guided = references("guided");
  assert.match(guided["docs/agents/row-actions.md"], /second root/);
  assert.match(guided["node/srv/zcl_tst_row_actions.clas.abap"], /pending_id/);
  assert.throws(() => references("other"));
  assert.equal(summarize([row("clean", { ...success, lint: { errors: 0, rules: [] } }),
    row("dirty", { ...success, lint: { errors: 1, rules: [] } })]).firstPassWithoutErrors, 1);
});

test("feedback preserves source locations, suggests a concrete fix and drops compiler stack frames", () => {
  const finding = diagnostic("app.clas.abap", { type: "second-root", severity: "error", line: 42, message: "extra root" });
  assert.equal(finding.file, "app.clas.abap");
  assert.equal(finding.line, 42);
  assert.equal(finding.message, "extra root");
  assert.match(finding.example, /DATA\(page\)/);
  assert.match(diagnostic("a", { type: "event-arg-unresolved" }).example, /\$\{ID\}/);
  const error = "Error: parser_error, app.clas.abap:42";
  assert.equal(compilerReason("Building\n" + error + "\n    at fn " + "x".repeat(3000)), error);
});

test("standard, transfer and combined suites expose only prompts, unique classes and bounded context", async () => {
  const { focused } = await import("../../tools/app-benchmark/focused.mjs");
  const extra = JSON.parse(run("--suite", "transfer", "--prompts").stdout);
  const all = JSON.parse(run("--suite", "all", "--prompts").stdout);
  assert.equal(extra.length, 6);
  assert.deepEqual(all, [...tasks(), ...extra]);
  assert.equal(new Set(all.flatMap(task => task.classes)).size, 20);
  assert.equal(run("--suite", "missing", "--prompts").status, 2);
  assert.equal(run("--case", "pick-orders", "--prompts").status, 2);
  for (const task of all) {
    assert.deepEqual(Object.keys(task).sort(), ["classes", "id", "prompt"]);
    const pack = await focused(task);
    assert.ok(pack.tokens > 0 && pack.tokens < 5000);
    assert.ok(pack.content.includes("CLASS " + task.classes[0] + " DEFINITION"));
    assert.deepEqual(Object.keys(pack.files), task.classes.slice(0, 2).map(name => name + ".clas.abap"));
    for (const [file, code] of Object.entries(pack.files)) {
      assert.equal(code.match(/^CLASS .* DEFINITION/gm).length, 1);
      assert.ok(pack.content.includes("* BEGIN FILE " + file + "\n" + code + "* END FILE " + file));
    }
    assert.doesNotMatch(pack.content, /page\.locator|\.toHaveCount/);
  }
  assert.notEqual(suiteId(all, "ui5"), suiteId(extra, "ui5"));
});

test("repeated trials separate original answers, preflight snapshots and model repairs", async () => {
  const { aggregate } = await import("../../tools/app-benchmark/score.mjs");
  const a = { suite: "s", limit: 2, rows: [{ ...row("one", wrong, success), preflight: wrong, referenceTokens: 300 }] };
  const b = { ...a, rows: [{ ...row("one", success), preflight: success, referenceTokens: 500 }] };
  const report = aggregate([a, b]);
  assert.equal(report.totals.firstPass, 1);
  assert.equal(report.totals.passed, 2);
  assert.equal(report.tasks[0].firstPassRate, 0.5);
  assert.deepEqual(report.afterPreflight, { submitted: 2, passed: 1 });
  assert.deepEqual(report.references, { measured: 2, max: 500, mean: 400 });
  assert.throws(() => aggregate([]));
  assert.throws(() => aggregate([a, { ...b, condition: "guided" }]));
  assert.throws(() => aggregate([a, { ...b, suite: "different" }]));
});

test("extension leaves the original suite intact and discloses prompts only", async () => {
  const tasks = JSON.parse(run("--suite", "extension", "--prompts").stdout);
  const { focused } = await import("../../tools/app-benchmark/focused.mjs");
  assert.equal(tasks.length, 2);
  for (const task of tasks) {
    assert.deepEqual(Object.keys(task).sort(), ["classes", "id", "prompt"]);
    assert.ok((await focused(task)).tokens < 5000);
  }
});

test("blind suite keeps 50 distinct one-shot probes out of the historical score", async () => {
  const { blind, blindTasks } = await import("../../tools/app-benchmark/blind.mjs");
  const { focused } = await import("../../tools/app-benchmark/focused.mjs");
  const group = blindTasks();
  const old = JSON.parse(run("--suite", "all", "--prompts").stdout);
  assert.deepEqual(JSON.parse(run("--suite", "blind", "--prompts").stdout), group);
  assert.equal(group.length, 50);
  assert.equal(old.length, 16);
  assert.equal(new Set([...old, ...group].map(t => t.id)).size, 66);
  assert.equal(new Set(Object.values(blind).map(t => t.prompt)).size, 50);
  const names = [...old, ...group].flatMap(t => t.classes);
  assert.equal(names.length, new Set(names).size);
  for (const task of group) {
    assert.deepEqual(Object.keys(task).sort(), ["classes", "id", "prompt"]);
    assert.equal(typeof blind[task.id].check, "function");
    for (const name of task.classes) {
      assert.match(name, /^zcl_b50_[a-z0-9_]{1,22}$/);
      assert.ok(task.prompt.includes(name));
    }
    const pack = await focused(task);
    assert.ok(pack.tokens > 0 && pack.tokens < 5000);
    assert.ok(!pack.content.includes(blind[task.id].prompt));
  }
  assert.deepEqual(JSON.parse(run("--suite", "blind", "--case", group[0].id, "--prompts").stdout), [group[0]]);
  assert.equal(run("--suite", "blind", "--case", "hello-app", "--prompts").status, 2);
  assert.match(run("--suite", "blind", "--input", ".", "--label", "demo", "--attempts", "2").stderr, /one attempt/);
  assert.notEqual(suiteId(group, "v1"), suiteId(group.slice(1), "v1"));
});
