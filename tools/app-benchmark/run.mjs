import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { checkContract } from "../agent/contract.mjs";
import { writeClasses } from "../agent/cli.mjs";
import { execFileSync } from "node:child_process";
import { parseArgs } from "node:util";
import { fileURLToPath } from "node:url";
import { references } from "./conditions.mjs";
import { focused } from "./focused.mjs";
import { extensionTasks } from "./extension.mjs";
import { blindTasks } from "./blind.mjs";
import { transferTasks } from "./transfer.mjs";
import { tasks } from "./cases.mjs";
import { grade, launch, ui5 } from "./grade.mjs";
import { compare, suiteId, summarize } from "./score.mjs";

const root = fileURLToPath(new URL("../../", import.meta.url));
const json = file => JSON.parse(fs.readFileSync(file, "utf8"));
const print = data => JSON.stringify(data, null, 2) + "\n";
const string = { type: "string" };

// Grade a fresh build of the JSON. Ignore pre-existing ABAP in the answer folder.
async function gradeSpec(browser, task, dir, options) {
  const file = path.join(dir, "app.json");
  const invalid = reason => ({ generated: false, compiled: false, rendered: false, passed: false, reason });
  let files, fd, changes, input, requirements;
  try {
    const { O_RDONLY, O_NOFOLLOW, O_NONBLOCK } = fs.constants;
    fd = fs.openSync(file, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    if (!fs.fstatSync(fd).isFile()) return invalid("Expected a regular app.json file");
    input = JSON.parse(fs.readFileSync(fd, "utf8"));
    ({ files, changes, requirements } = checkContract(input, options));
  } catch (error) {
    return { ...invalid(error.code === "ENOENT" ? "Missing app.json" : error.message),
      ...(error.issue && { issue: error.issue, input }) };
  } finally {
    if (fd !== undefined) fs.closeSync(fd);
  }
  if (JSON.stringify(Object.keys(files)) !== JSON.stringify(task.classes)) {
    return { ...invalid("Wrong class manifest"), input,
      issue: { field: "classes", hint: "Use exactly task.classes in order." } };
  }
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "app-json-"));
  try {
    writeClasses(files, path.join(tmp, "src"));
    return { generated: true, changes, requirements, ...await grade(browser, task, tmp) };
  } finally { fs.rmSync(tmp, { recursive: true, force: true }); }
}

async function run() {
  const { values } = parseArgs({ options: {
    prompts: { type: "boolean" }, case: string, input: string, adapter: string,
    suite: string, condition: string, attempts: string, label: string, baseline: string, out: string,
  } });
  const suite = values.suite ?? "standard";
  // "all" is the historical 16-task comparison. Blind prompts require explicit opt-in.
  const suites = { standard: tasks, transfer: transferTasks, all: () => [...tasks(), ...transferTasks()], extension: extensionTasks, blind: blindTasks };
  if (!Object.hasOwn(suites, suite)) throw new Error("Expected standard, transfer, extension, all or blind");
  const pool = suites[suite]();
  const selected = pool.filter(t => values.case === undefined || values.case === t.id);
  if (!selected.length) throw new Error("Unknown case. Use --prompts for the list.");
  if (values.prompts) {
    process.stdout.write(print(selected));
    return;
  }
  if (!values.input || !values.label) throw new Error("Supply --input <folder> --label <model/setup> or --prompts");
  const limit = Number(values.attempts ?? 1);
  if (!Number.isSafeInteger(limit) || limit < 1 || limit > 10) throw new Error("Use 1 to 10 attempts");
  if (suite === "blind" && limit !== 1) throw new Error("Blind cases allow one attempt only");
  const input = path.resolve(values.input);
  const compact = values.condition === "focused";
  const context = !compact && values.condition ? references(values.condition) : undefined;
  const report = {
    condition: values.condition,
    schema: 1, label: values.label, suite: suiteId(selected, ui5), limit, ui5,
    revision: execFileSync("git", ["rev-parse", "HEAD"], { cwd: root, encoding: "utf8" }).trim(),
    framework: json(path.join(root, "package.json")).version,
    rows: selected.map(t => ({ id: t.id, attempts: [] })),
  };
  const baseline = values.baseline && json(values.baseline);
  if (baseline) compare(report, baseline); // reject incompatible runs before a paid adapter starts
  if (values.out && fs.existsSync(values.out)) throw new Error("Choose a new report file");
  if (values.adapter) fs.mkdirSync(input); // never overwrite earlier model answers
  else if (!fs.statSync(input).isDirectory()) throw new Error("Expected an input directory");

  const semantic = values.condition === "semantic";
  const repair = semantic || values.condition === "declarative-repair";
  const evaluate = repair || values.condition === "declarative"
    ? (browser, task, dir) => gradeSpec(browser, task, dir, { repair, requirements: semantic ? task.prompt : undefined }) : grade;
  const browser = await launch();
  try {
    for (const [index, task] of selected.entries()) {
      const row = report.rows[index];
      const pack = compact ? await focused(task) : undefined;
      if (pack) row.referenceTokens = pack.tokens;
      for (let attempt = 1; attempt <= limit; attempt++) {
        const dir = path.join(input, task.id, String(attempt));
        if (values.adapter) {
          fs.mkdirSync(path.join(dir, "src"), { recursive: true });
          execFileSync(process.execPath, [path.resolve(values.adapter)], {
            cwd: dir, timeout: 1200000, stdio: ["pipe", "ignore", "inherit"],
            input: print({ task, attempt, condition: values.condition, references: pack ? { "starter.txt": pack.content } : context, previous: row.attempts.at(-1) ?? null }),
          });
        } else if (!fs.existsSync(dir)) break;
        const usage = path.join(dir, "usage.json");
        const tokens = fs.existsSync(usage) ? json(usage).tokens : null;
        if (tokens !== null && (!Number.isSafeInteger(tokens) || tokens < 0)) throw new Error("Invalid token count in " + usage);
        const result = await evaluate(browser, task, dir);
        row.attempts.push({ ...result, tokens });
        console.error(task.id, attempt, result.passed ? "PASS" : result.reason);
        if (result.passed) break;
      }
      if (!row.attempts.length) console.error(task.id, "MISSING");
      // An adapter may save a second snapshot before receiving any browser
      // feedback. Grade it separately. Never let it replace the raw answer.
      const checked = path.join(input, task.id, "1", "preflight");
      if (row.attempts.length && fs.existsSync(checked)) row.preflight = await evaluate(browser, task, checked);
    }
  } finally {
    await browser.close();
  }
  report.summary = summarize(report.rows);
  if (baseline) report.comparison = compare(report, baseline);
  if (values.out) fs.writeFileSync(values.out, print(report), { flag: "wx" });
  process.stdout.write(print(report));
  if (report.summary.passed !== selected.length) process.exitCode = 1;
}

run().catch(error => {
  console.error(error.message);
  process.exitCode = 2;
});
