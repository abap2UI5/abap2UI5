// @ts-check
const { test, expect } = require("@playwright/test");
const { execFileSync, spawnSync } = require("child_process");
const fs = require("fs");
const os = require("os");
const path = require("path");
const { pathToFileURL } = require("url");

// node/setup/fetch-deps.mjs - a checkout git cannot answer for is fetched
// again. The script runs as a copy in a folder of its own, its PINS pointed
// at a local repository, so no network is needed.

const SCRIPT = path.join(__dirname, "..", "setup", "fetch-deps.mjs");
const git = (cwd, ...args) => execFileSync("git", args, { cwd, encoding: "utf8", stdio: "pipe" }).trim();

/** @type {string} */
let root;
/** @type {string} */
let lib;
/** @type {string} */
let sha;

const fetchDeps = () =>
  spawnSync(process.execPath, [path.join(root, "node", "setup", "fetch-deps.mjs")], {
    encoding: "utf8",
    env: { ...process.env, CI: "1" },
  });

test.beforeEach(() => {
  root = fs.mkdtempSync(path.join(os.tmpdir(), "a2ui5-deps-"));
  lib = path.join(root, "node", "deps", "lib");
  const upstream = path.join(root, "upstream");
  fs.mkdirSync(upstream);
  git(upstream, "init", "-q");
  fs.writeFileSync(path.join(upstream, "file.txt"), "pinned");
  git(upstream, "add", ".");
  git(upstream, "-c", "user.name=spec", "-c", "user.email=spec@localhost", "commit", "-q", "-m", "pin");
  sha = git(upstream, "rev-parse", "HEAD");
  const pins = JSON.stringify([{ name: "lib", url: pathToFileURL(upstream).href, sha }]);
  const source = fs.readFileSync(SCRIPT, "utf8");
  const copy = source.replace(/const PINS = \[[\s\S]*?\n\];/, () => `const PINS = ${pins};`);
  expect(copy).not.toBe(source);
  fs.mkdirSync(path.join(root, "node", "setup"), { recursive: true });
  fs.writeFileSync(path.join(root, "node", "setup", "fetch-deps.mjs"), copy);
});

test.afterEach(() => {
  fs.rmSync(root, { recursive: true, force: true });
});

const expectPinned = () => {
  const r = fetchDeps();
  expect(r.stderr).toBe("");
  expect(r.status).toBe(0);
  expect(git(lib, "rev-parse", "HEAD")).toBe(sha);
  expect(fs.readFileSync(path.join(lib, "file.txt"), "utf8")).toBe("pinned");
};

test("a fetch interrupted after git init is fetched again", () => {
  fs.mkdirSync(lib, { recursive: true });
  git(lib, "init", "-q");
  expectPinned();
});

test("a left-over index.lock and missing objects are fetched again", () => {
  expectPinned();
  fs.writeFileSync(path.join(lib, ".git", "index.lock"), "");
  expectPinned();
  fs.rmSync(path.join(lib, ".git", "objects"), { recursive: true, force: true });
  fs.mkdirSync(path.join(lib, ".git", "objects"));
  expectPinned();
});
