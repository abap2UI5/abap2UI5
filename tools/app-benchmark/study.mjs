// Repeated trials use fresh input directories. Never turn a replay into a model
// invocation unless an adapter and an explicit run count were supplied.
import fs from "node:fs";
import path from "node:path";
import { parseArgs } from "node:util";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { aggregate } from "./score.mjs";

const string = { type: "string" };
function study() {
  const { values } = parseArgs({ options: {
    input: string, out: string, label: string, runs: string, condition: string, suite: string,
    case: string, adapter: string, attempts: string,
  } });
  if (!values.input || !values.out || !values.label) throw new Error("Supply --input, --label and --out");
  if (values.adapter && !values.runs) throw new Error("Specify --runs explicitly before using an adapter");
  const count = Number(values.runs ?? 5);
  if (!Number.isSafeInteger(count) || count < 1 || count > 100) throw new Error("Expected 1 to 100 runs");
  const inputs = Array.from({ length: count }, (_, i) => path.join(values.input, String(i + 1)));
  if (values.adapter) fs.mkdirSync(values.input);
  else for (const dir of inputs) {
    if (!fs.statSync(dir).isDirectory()) throw new Error("Expected a directory at " + dir);
  }
  fs.mkdirSync(values.out);
  const reports = inputs.map((input, i) => {
    const file = path.join(values.out, (i + 1) + ".json");
    const args = [fileURLToPath(new URL("run.mjs", import.meta.url)),
      "--input", input, "--out", file, "--label", values.label,
      "--condition", values.condition ?? "focused", "--suite", values.suite ?? "all"];
    for (const key of ["adapter", "case", "attempts"]) if (values[key] !== undefined) args.push("--" + key, values[key]);
    const child = spawnSync(process.execPath, args, { stdio: ["ignore", "ignore", "inherit"] });
    if (child.error) throw child.error;
    if (![0, 1].includes(child.status) || !fs.existsSync(file)) throw new Error("Trial failed to run: " + input);
    if (child.status === 1) process.exitCode = 1;
    return JSON.parse(fs.readFileSync(file, "utf8"));
  });
  const result = JSON.stringify(aggregate(reports), null, 2) + "\n";
  fs.writeFileSync(path.join(values.out, "summary.json"), result, { flag: "wx" });
  process.stdout.write(result);
}

try {
  study();
} catch (error) {
  console.error(error.message);
  process.exitCode = 2;
}
