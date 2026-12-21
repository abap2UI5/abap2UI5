import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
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
