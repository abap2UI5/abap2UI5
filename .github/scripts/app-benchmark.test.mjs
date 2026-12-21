import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { references } from "../../tools/app-benchmark/conditions.mjs";
import { diagnostic, compilerReason } from "../../tools/app-benchmark/feedback.mjs";
import { tasks } from "../../tools/app-benchmark/cases.mjs";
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
