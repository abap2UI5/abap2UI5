// Run the same adapter twice, once without and once with the checkout's app guidance.
// Saved answer trees can be replayed instead. Never start a model implicitly.
import fs from "node:fs";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";

const string = { type: "string" };
function pair() {
  const { values } = parseArgs({ options: {
    suite: string, input: string, label: string, case: string, attempts: string, adapter: string, out: string,
  } });
  if (!values.input || !values.label || !values.out) throw new Error("Supply --input, --label and --out");
  if (fs.existsSync(values.out)) throw new Error("Choose a new report directory");
  if (values.adapter) fs.mkdirSync(values.input);
  const conditions = ["unaided", "guided"];
  if (!values.adapter) {
    for (const key of conditions) {
      if (!fs.statSync(path.join(values.input, key)).isDirectory()) throw new Error("Missing " + key);
    }
  }
  fs.mkdirSync(values.out);
  const report = key => path.join(values.out, key + ".json");
  const results = {};
  for (const key of conditions) {
    const args = [fileURLToPath(new URL("run.mjs", import.meta.url)),
      "--condition", key, "--input", path.join(values.input, key),
      "--label", values.label + " " + key, "--out", report(key)];
    for (const option of ["suite", "adapter", "case", "attempts"]) {
      if (values[option] !== undefined) args.push("--" + option, values[option]);
    }
    if (key === "guided") args.push("--baseline", report("unaided"));
    const child = spawnSync(process.execPath, args, { stdio: ["ignore", "ignore", "inherit"] });
    if (child.error) throw child.error;
    if (![0, 1].includes(child.status) || !fs.existsSync(report(key))) throw new Error(key + " run aborted");
    const result = JSON.parse(fs.readFileSync(report(key), "utf8"));
    results[key] = result.summary;
    if (result.comparison) results.comparison = result.comparison;
    if (child.status === 1) process.exitCode = 1;
  }
  console.log(JSON.stringify(results, null, 2));
}
try {
  pair();
} catch (error) {
  console.error(error.message);
  process.exitCode = 2;
}
