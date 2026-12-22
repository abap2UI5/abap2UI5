import fs from "node:fs";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { exercise, launch, withBuild } from "../app-benchmark/grade.mjs";
import { play, validate } from "./business.mjs";

async function verify() {
  const string = { type: "string" };
  const flag = { type: "boolean" };
  const { values } = parseArgs({ options: { src: string, contract: string, linter: string, browser: flag, autofix: flag } });
  if (!values.src || !values.contract) throw new Error("Supply --src <directory> and --contract <json>");
  const src = path.resolve(values.src);
  const c = JSON.parse(fs.readFileSync(values.contract, "utf8"));
  validate(c);
  const files = c.classes.map(key => path.join(src, key + ".clas.abap"));
  const cli = values.linter ?? fileURLToPath(new URL("../../node_modules/@abap2ui5/linter/cli.mjs", import.meta.url));
  function run(args) {
    const child = spawnSync(process.execPath, [cli, ...args], { encoding: "utf8", maxBuffer: 32 * 1024 * 1024 });
    if (child.error) throw child.error;
    if (![0, 1].includes(child.status) || !child.stdout.trim()) {
      throw new Error(child.stderr.trim() + "\nUse --linter <cli.mjs> with contract and verified fix support");
    }
    return JSON.parse(child.stdout);
  }
  const check = () => run(["--contract", values.contract, src]);
  const before = check();
  const lint = run([...files, "--no-config", "--all-classes", "--profile", "agent", "--format", "agent",
    "--no-render", "--fail-on", "error", ...(values.autofix ? ["--fix-safe"] : [])]);
  const contract = values.autofix ? check() : before;
  if (lint.summary.files !== files.length) throw new Error("Incomplete linter coverage");
  const result = await withBuild(files, values.browser ? async (output, built) => {
    const browser = await launch();
    try { await exercise(browser, c, output, built, page => play(page, c)); }
    finally { await browser.close(); }
  } : undefined);
  const passed = contract.passed && !lint.summary.totals.error && result.compiled && (!values.browser || result.passed);
  console.log(JSON.stringify({ passed, compiled: result.compiled, browser: values.browser ? result.passed : null,
    reason: result.reason, contract, lint, beforeContract: values.autofix ? before : undefined }, null, 2));
  if (!passed) process.exitCode = 1;
}

verify().catch(error => {
  console.error(JSON.stringify({ error: error.message }));
  process.exitCode = 2;
});
