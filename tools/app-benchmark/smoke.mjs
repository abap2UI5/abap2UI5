import { checkCounterexamples } from "./negative.mjs";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const file = name => fileURLToPath(new URL(name, import.meta.url));
const dir = fs.mkdtempSync(path.join(os.tmpdir(), "app-benchmark-"));
try {
  const report = JSON.parse(execFileSync(process.execPath, [
    file("pair.mjs"), "--out", path.join(dir, "reports"), "--adapter", file("smoke-adapter.mjs"), "--case", "hello-app",
    "--attempts", "2", "--input", path.join(dir, "answers"), "--label", "harness self-test",
  ], { stdio: ["ignore", "pipe", "inherit"] }));
  assert.deepEqual(report.comparison, { improved: [], regressed: [], firstPassDelta: 0 });
  assert.deepEqual(report.unaided, report.guided);
  assert.equal(report.guided.firstCompile, 1);
  assert.equal(report.guided.firstRender, 1);
  assert.equal(report.guided.firstPass, 0);
  assert.equal(report.guided.passed, 1);
  assert.equal(report.guided.meanRepairsToPass, 1);
  const repaired = JSON.parse(execFileSync(process.execPath, [
    file("run.mjs"), "--condition", "declarative-repair", "--case", "hello-app",
    "--adapter", file("smoke-adapter.mjs"), "--attempts", "2",
    "--input", path.join(dir, "json"), "--label", "contract retry",
  ], { stdio: ["ignore", "pipe", "inherit"] }));
  const [first, second] = repaired.rows[0].attempts;
  assert.equal(first.generated, false);
  assert.equal(second.passed, true);
  assert.equal(second.changes[0].field, "classes");
  const semantic = JSON.parse(execFileSync(process.execPath, [
    file("run.mjs"), "--condition", "semantic", "--case", "hello-app",
    "--adapter", file("smoke-adapter.mjs"), "--attempts", "2",
    "--input", path.join(dir, "semantic"), "--label", "semantic retry",
  ], { stdio: ["ignore", "pipe", "inherit"] }));
  assert.equal(semantic.summary.firstPass, 0);
  assert.equal(semantic.summary.passed, 1);
  assert.equal(semantic.rows[0].attempts[1].requirements.mode, "partial");
  await checkCounterexamples(dir);
  console.log("Benchmark smoke test passed");
} finally {
  fs.rmSync(dir, { recursive: true, force: true });
}
