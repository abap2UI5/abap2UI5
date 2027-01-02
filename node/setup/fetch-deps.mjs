#!/usr/bin/env node
// Pins the three git dependencies that abaplint and the transpiler would
// otherwise clone at floating HEAD on every run (the abaplint dependency
// config and abap_transpile.json only take a URL, so the same commit could
// lint/build green today and red tomorrow because an upstream moved - an
// agent then cannot tell its own change from upstream drift).
//
// Both tools check a local folder BEFORE falling back to the URL clone, so
// this script materializes each dependency at its pinned SHA under
// node/deps/<name>/ (gitignored). It is wired into `npm run check` and
// `npm run downport`; next to a no-op (~100ms: a reset and a clean of each
// checkout, see restorePin) when everything is already at the pinned SHA.
// Without network and without node/deps the tools fall back
// to their old floating-clone behavior - LOCALLY. In CI (the CI variable is
// set) a pin that cannot be materialized fails the step instead: `check`,
// `downport` and the setup action chain on this exit code, and the fallback
// would silently lint, transpile and RUN the floating HEAD of three upstream
// repositories, which is exactly what the pins exist to prevent.
//
// A fourth pin is no lib of either tool: the embed control, which
// tools/app2abap copies into what the backend serves - in tools/deps/, see
// its entry below. The generator calls this script itself, so the copy it
// takes is always the pinned one.
//
//   node node/setup/fetch-deps.mjs                 fetch/refresh the pins
//   node node/setup/fetch-deps.mjs --print-latest  show upstream HEADs (to bump)
//
// To bump a pin: run --print-latest, replace the sha below, run the script,
// then `npm run verify` - the bump is an ordinary reviewed commit.
import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.join(path.dirname(fileURLToPath(import.meta.url)), "..", "..");
const DEPS_DIR = path.join(ROOT, "node", "deps");

const PINS = [
  {
    name: "steampunk-2305-api-intersect-702",
    url: "https://github.com/abapedia/steampunk-2305-api-intersect-702",
    sha: "cf8ca6123601e503d6aa040e6f4dfe2d374904d6",
  },
  {
    // HOLD this pin before open-abap-core#1396 (2026-12-14): from that change
    // on CALL TRANSFORMATION id raises for every object without
    // IF_SERIALIZABLE_OBJECT, and every app holding `client`
    // (Z2UI5_CL_UI5_CLIENT) fails its first roundtrip - npm run unit stops at
    // Z2UI5_CL_UI5_APP_HI_WORLD (measured 2026-12-18 on 7aae1a1). Real systems
    // serialize that app. Do not move it until backlog item
    // core-call-transformation-serializable is settled.
    name: "open-abap-core",
    url: "https://github.com/open-abap/open-abap-core",
    sha: "73e0289030c33db171ef4f5b038d8251eb26d5ed",
  },
  {
    name: "express-icf-shim",
    url: "https://github.com/open-abap/express-icf-shim",
    sha: "c1fc36026f69eb0ae7d1830d304e1e1923e9a9a3",
  },
  // The UI5 control z2ui5.embed.Container (npm @abap2ui5/embed-control).
  // Its source lives in abap2UI5-addons/embed-ui5-control; abap2UI5 carries a copy of
  // it in what it serves - the GET page's inline script (src/01/03) and the
  // BSP of src/03/02 - and tools/app2abap reads it from here
  // (packages/embed-control/src/Container.js). Not a lib of the backend, so
  // it lands in tools/deps/ rather than node/deps/, which the prebuilt
  // backend ships. Moving the pin moves the control abap2UI5 serves: bump
  // it, then `npm run app2abap` and commit what that regenerates.
  {
    name: "embed-control",
    url: "https://github.com/abap2UI5-addons/embed-ui5-control",
    sha: "2d8dd2bf9ff75fdf7a7881ec03e75ef703fe6531",
    dir: "tools/deps",
  },
];

// git with an ARGUMENT ARRAY, never a shell string: the URLs and SHAs above
// are constants today, and this stays the one spawner in the tooling that
// cannot be turned into a shell injection by a value that stops being one
const run = (args, cwd) =>
  execFileSync("git", args, { cwd, stdio: ["ignore", "pipe", "pipe"] }).toString().trim();

// A checkout at its pin is accepted only as the pinned commit's tree: reset
// to it and cleaned of everything git does not track, ignored files
// included. node/deps/ comes back from the actions cache in CI (the setup
// action), and a cache can hold a checkout somebody changed - its HEAD still
// names the pin while a file of it says something else, or a file was added
// beside them. The -c options keep the checkout's own .git/config from
// running anything while git does it (a hook, an fsmonitor command). Locally
// it throws away an edit made inside node/deps/ - which is the point: the
// pins are what lints and transpiles.
const restorePin = (dir) => {
  const safe = ["-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false"];
  run([...safe, "reset", "--quiet", "--hard", "HEAD"], dir);
  run([...safe, "clean", "-q", "-f", "-d", "-x"], dir);
  return run([...safe, "status", "--porcelain", "--ignored"], dir) === "";
};

// Whether `dir` is at the pin. A checkout git cannot answer for - an
// interrupted fetch (an init without a commit), a left-over index.lock, a
// partial cache restore - is not, and is fetched again below like a missing
// one: thrown from here it was deleted and NOT fetched, so a run with the
// network there failed in CI and linted against a floating clone locally.
const atPin = (dir, sha) => {
  try {
    return fs.existsSync(path.join(dir, ".git")) && run(["rev-parse", "HEAD"], dir) === sha && restorePin(dir);
  } catch {
    return false;
  }
};

if (process.argv.includes("--print-latest")) {
  for (const p of PINS) {
    const head = run(["ls-remote", p.url, "HEAD"]).split("\t")[0];
    const mark = head === p.sha ? "(pinned = latest)" : `(pinned: ${p.sha})`;
    console.log(`${p.name}: ${head} ${mark}`);
  }
  process.exit(0);
}

let failures = 0;
for (const p of PINS) {
  const dir = path.join(p.dir ? path.join(ROOT, p.dir) : DEPS_DIR, p.name);
  try {
    if (atPin(dir, p.sha)) continue; // already at the pin, and nothing but the pin
    fs.rmSync(dir, { recursive: true, force: true });
    fs.mkdirSync(dir, { recursive: true });
    run(["init", "--quiet"], dir);
    run(["remote", "add", "origin", p.url], dir);
    run(["fetch", "--quiet", "--depth", "1", "origin", p.sha], dir);
    run(["checkout", "--quiet", "--detach", "FETCH_HEAD"], dir);
    // what was checked out IS the pin - not whatever the remote resolved
    const head = run(["rev-parse", "HEAD"], dir);
    if (head !== p.sha) throw new Error(`checked out ${head}, the pin is ${p.sha}`);
    console.log(`fetch-deps: ${p.name} @ ${p.sha.slice(0, 12)}`);
  } catch (e) {
    // no network / fetch failed: leave nothing half-checked-out behind so the
    // tools fall back to their URL clone instead of reading a broken folder
    fs.rmSync(dir, { recursive: true, force: true });
    failures++;
    console.error(`fetch-deps: WARN could not pin ${p.name} (${String(e.message).split("\n")[0]}) - tools will fall back to a floating clone`);
  }
}
if (!failures) {
  console.log("fetch-deps: all dependencies at pinned SHAs");
} else if (process.env.CI) {
  console.error(`fetch-deps: ${failures} pin(s) could not be materialized - failing: CI must not fall back to floating clones`);
  process.exitCode = 1;
}
