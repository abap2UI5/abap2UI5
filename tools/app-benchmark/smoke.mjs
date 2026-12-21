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
    file("run.mjs"), "--adapter", file("smoke-adapter.mjs"), "--case", "hello-app",
    "--attempts", "2", "--input", path.join(dir, "answers"), "--label", "harness self-test",
  ], { stdio: ["ignore", "pipe", "inherit"] }));
  assert.equal(report.summary.firstCompile, 1);
  assert.equal(report.summary.firstRender, 1);
  assert.equal(report.summary.firstPass, 0);
  assert.equal(report.summary.passed, 1);
  assert.equal(report.summary.meanRepairsToPass, 1);
  console.log("Benchmark smoke test passed");
} finally {
  fs.rmSync(dir, { recursive: true, force: true });
}
