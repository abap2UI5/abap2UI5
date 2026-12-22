import { extension } from "./extension.mjs";
import { blind } from "./blind.mjs";
import { fork, spawnSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { chromium } from "@playwright/test";
import { lintRun } from "../../.github/scripts/plugin-eval.mjs";
import { transpileConfig } from "../../node/setup/transpile.mjs";
import { hostEntry } from "../../node/srv/framework.mjs";
import config from "../../node/playwright.config.js";
import fixtures from "../../node/tests/e2e/fixtures.js";
import { compilerReason, diagnostic } from "./feedback.mjs";
import { transfer } from "./transfer.mjs";
import { cases } from "./cases.mjs";

const root = fileURLToPath(new URL("../../", import.meta.url));
const node = path.join(root, "node");
const scratch = path.join(root, ".github/out");
const linter = path.join(root, "node_modules/@abap2ui5/linter/cli.mjs");
const compiler = path.join(root, "node_modules/@abaplint/transpiler-cli/abap_transpile");
export const ui5 = config.projects.find(p => p.name === "chromium").use.ui5Src;

function compile(abap, output, dir) {
  const options = transpileConfig({ cwd: root, abap, output, packageDir: node,
    core: path.join(node, "deps/open-abap-core"), shim: path.join(node, "deps/express-icf-shim") });
  const file = path.join(dir, "transpile.json");
  fs.writeFileSync(file, JSON.stringify(options));
  const result = spawnSync(process.execPath, [compiler, file], {
    cwd: root, encoding: "utf8", timeout: 120000, maxBuffer: 8 * 1024 * 1024,
  });
  if (result.error) throw result.error;
  if (result.status !== 0) return compilerReason(result.stdout + result.stderr);
  const packageName = path.relative(output, node).split(path.sep).join("/");
  for (const [name, content] of Object.entries(hostEntry({ packageName }))) {
    fs.writeFileSync(path.join(output, name), content);
  }
  return null;
}

function listen(child) {
  return new Promise((resolve, reject) => {
    const timeout = setTimeout(() => reject(new Error("Backend startup timeout")), 30000);
    child.once("message", port => { clearTimeout(timeout); resolve(port); });
    child.once("exit", code => { clearTimeout(timeout); reject(new Error("Backend exited: " + code)); });
    child.once("error", reject);
  });
}

export async function exercise(browser, task, output, result, check = (cases[task.id] ?? transfer[task.id] ?? extension[task.id] ?? blind[task.id])?.check) {
  const page = await browser.newPage({ locale: "en-US" });
  const child = fork(new URL("serve.mjs", import.meta.url), [path.join(output, "host.mjs")], {
    stdio: ["ignore", "ignore", "inherit", "ipc"],
  });
  try {
    const origin = "http://127.0.0.1:" + await listen(child);
    await fixtures.pinUi5(page, { ui5Src: ui5 }, origin);
    page.setDefaultTimeout(8000);
    await page.goto(origin + "/?app_start=" + task.classes[0], { timeout: 30000 });
    await page.waitForFunction(() => globalThis.sap?.ui?.getCore?.()?.isInitialized(), null, { timeout: 30000 });
    try {
      await page.locator(".sapMPage:visible").first().waitFor();
      result.rendered = true;
      await check(page);
      result.passed = true;
    } catch (error) {
      result.reason = error.message.slice(0, 1000);
    }
  } finally {
    if (child.exitCode === null) child.kill("SIGKILL");
    await page.close();
  }
}

export async function grade(browser, task, attempt) {
  const result = { compiled: false, rendered: false, passed: false };
  const files = [];
  for (const name of task.classes) {
    const file = name + ".clas.abap";
    const from = path.join(attempt, "src", file);
    if (!fs.lstatSync(from, { throwIfNoEntry: false })?.isFile()) {
      return { ...result, reason: "Missing " + file };
    }
    files.push(from);
  }
  return withBuild(files, (output, built) => exercise(browser, task, output, built));
}

// Stage only explicitly selected regular files. Temporary modules disappear
// after the consumer finishes, even if a browser assertion throws.
export async function withBuild(files, consume) {
  const result = { compiled: false, rendered: false, passed: false };
  fs.mkdirSync(scratch, { recursive: true });
  const dir = fs.mkdtempSync(path.join(scratch, "benchmark-"));
  try {
    const src = path.join(dir, "src");
    const output = path.join(dir, "output");
    fs.mkdirSync(src);
    for (const from of files) {
      if (!fs.lstatSync(from).isFile()) throw new Error("Expected a regular file: " + from);
      fs.copyFileSync(from, path.join(src, path.basename(from).toLowerCase()), fs.constants.COPYFILE_EXCL);
    }
    const findings = [];
    result.lint = lintRun(src, path.join(dir, "lint"), linter,
      (file, finding) => findings.push(diagnostic(path.basename(file), finding)));
    result.lint.findings = findings;
    if (result.lint.failed) throw new Error(result.lint.failed);
    if (result.lint.files !== files.length) throw new Error("Linter did not inspect every class. Split the input into smaller sets.");
    const reason = compile(src, output, dir);
    if (reason) return { ...result, reason };
    result.compiled = true;
    if (consume) await consume(output, result);
    return result;
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

export async function launch() {
  for (const file of ["downport/zcl_sicf.clas.abap", "deps/open-abap-core/src", "deps/express-icf-shim/src"]) {
    if (!fs.existsSync(path.join(node, file))) throw new Error("Run npm run downport && npm run auto_transpile first");
  }
  return chromium.launch();
}
