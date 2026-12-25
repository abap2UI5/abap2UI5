#!/usr/bin/env node
/*
 * run-verify — `npm run verify` with the reporting semantics of run-gates.
 *
 * verify used to be thirteen `&&`-chained npm scripts, which is exactly the
 * shape run-gates.mjs was written to end: fix one failure, re-run the whole
 * chain, discover the next. The CHECK members are independent of each other,
 * so they all run and every failure is reported in one pass — and since they
 * are independent they also run CONCURRENTLY, with the same buffered worker
 * pool run-gates uses: output is collected per child and printed after the
 * join in declaration order, so a run reads identically to the serial version
 * while the wall time is the longest member instead of the sum. The BUILD
 * members are a pipeline (downport feeds transpile feeds the unit suite) and
 * stay sequential with an abort on the first failure — a transpile over a
 * broken downport reports garbage, not a second finding.
 *
 * One prerequisite is hoisted out of the pool: `npm run deps`. Three of the
 * checks lint against the pinned dependency checkouts in node/deps/, and only
 * `check` fetches them itself — run concurrently, check:cloud could read a
 * half-materialized clone. Fetched once up front it is a ~50ms no-op for
 * everyone downstream (fetch-deps re-runs idempotently).
 *
 * `--full` is `npm run verify:full`: the same run plus the frontend gates —
 * the ui5lint zero-error gate (check:ui5), the type check (check:types), the
 * bundle's ESLint and the Prettier check — which need
 * bundle/node_modules. The runner HOISTS that install out of the pool in --full
 * mode only, the way it hoists `npm run deps`, because both members need it
 * and a concurrent install twice over is not a thing.
 *
 * That is not the same as "the default run does not install the app
 * toolchain", which this paragraph used to claim: `check:app2abap` is a
 * BUILD member in both modes and its first command is the same
 * ensure-bundle-deps.mjs, because the drift gate regenerates src/01/03 through
 * `npm --prefix bundle run format`. So a default `verify` on a checkout without
 * bundle/node_modules still installs it — later, from inside that gate, and only
 * when it is missing.
 *
 * Each member is still the command a developer reruns on its own; the report
 * names it. The npm wrapper cost is irrelevant here — the members are
 * seconds to minutes each.
 */
import { spawn, spawnSync } from "node:child_process";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const SCRIPTS = path.dirname(fileURLToPath(import.meta.url));
const full = process.argv.includes("--full");

// On Windows `npm` is `npm.cmd`, and Node refuses to spawn a .cmd without a
// shell (EINVAL since 22, ENOENT before) - so the runner around the portable
// downport-fix.mjs could not itself run there. Loud, never a false pass: the
// spawn fails before any member starts.
const WIN = process.platform === "win32";
const NPM = WIN ? "npm.cmd" : "npm";
// ...and only a .cmd gets one: through the shell the arguments are joined
// unquoted, so a path with a blank (the checkout under a user name with
// one) fell apart - quoted there, as node/setup/transpile.mjs does; node
// itself is spawned without a shell.
const spawnOpts = (cmd) => ({ cwd: ROOT, shell: WIN && /\.cmd$/i.test(cmd) });
const spawnArgs = (argv) =>
  spawnOpts(argv[0]).shell ? argv.slice(1).map((a) => `"${a}"`) : argv.slice(1);

// independent checks: all of them run concurrently, failures are collected.
// `cmd` is what a developer types to rerun one on its own.
const CHECKS = [
  "check",
  "gates",
  "check:abap2ui5",
  "check:eslint",
  "check:cloud",
  "check:service",
].map((script) => ({ cmd: `npm run ${script}`, argv: [NPM, "run", script] }));

if (full) {
  CHECKS.push(
    { cmd: "npm run check:ui5", argv: [NPM, "run", "check:ui5"] },
    { cmd: "npm run check:types", argv: [NPM, "run", "check:types"] },
    { cmd: "npm --prefix bundle run lint", argv: [NPM, "--prefix", "bundle", "run", "lint"] },
    // the page app (app_source) has no drift gate that would
    // reformat them, so their format is asked for here
    { cmd: "npm --prefix bundle run format:check", argv: [NPM, "--prefix", "bundle", "run", "format:check"] },
  );
}

// dependent pipeline: sequential, first failure aborts
const BUILD = [
  "downport",
  "auto_transpile",
  "unit",
  "check:js",
  "check:app2abap",
  "cloud:build",
];

const runSync = (label, argv) => {
  console.log(`\n=== ${label} ===`);
  const res = spawnSync(argv[0], spawnArgs(argv), { ...spawnOpts(argv[0]), stdio: "inherit" });
  return res.status === 0;
};

// the hoisted prerequisites (see header): deps for the abaplint members, the
// app toolchain for the --full members
if (!runSync("npm run deps", [NPM, "run", "deps"])) {
  console.error("\nverify: npm run deps failed — nothing that lints can run without the pinned checkouts");
  process.exit(1);
}
if (full && !runSync("ensure bundle/node_modules", [process.execPath, path.join(SCRIPTS, "ensure-bundle-deps.mjs")])) {
  console.error("\nverify: the app toolchain install failed — check:ui5 and the app lint need it");
  process.exit(1);
}

// run-gates' pool: bounded concurrency, per-child buffering, report in
// declaration order regardless of finish order
const CONCURRENCY = Math.min(8, Math.max(2, os.cpus().length));

function runCheck(member) {
  return new Promise((resolve) => {
    const child = spawn(member.argv[0], spawnArgs(member.argv), spawnOpts(member.argv[0]));
    /* Collect the raw chunks and decode ONCE at the end. `out += chunk`
     * decodes each Buffer on its own, and a chunk boundary can fall inside a
     * multi-byte character - abaplint's output and these gates' reports are
     * full of `—` and `·` - which then arrives as two replacement characters
     * in a report somebody has to read. */
    const chunks = [];
    const out = () => Buffer.concat(chunks).toString("utf8");
    child.stdout.on("data", (d) => { chunks.push(d); });
    child.stderr.on("data", (d) => { chunks.push(d); });
    child.on("error", (error) => resolve({ member, status: null, out: out(), error }));
    child.on("close", (status, signal) => resolve({ member, status, out: out(), signal }));
  });
}

const results = new Array(CHECKS.length);
let next = 0;
await Promise.all(
  Array.from({ length: Math.min(CONCURRENCY, CHECKS.length) }, async () => {
    for (;;) {
      const index = next++;
      if (index >= CHECKS.length) return;
      results[index] = await runCheck(CHECKS[index]);
    }
  }),
);

const failed = [];
for (const result of results) {
  console.log(`\n=== ${result.member.cmd} ===`);
  process.stdout.write(result.out ?? "");
  if (result.error) console.log(result.error.message);
  // no exit code (a signal, a spawn failure) is a failure of this runner,
  // not a clean verdict - it must not read as a pass
  if (result.status !== 0) {
    failed.push(result.member);
    if (result.status === null) {
      console.log(`(no exit code${result.signal ? `, signal ${result.signal}` : ""})`);
    }
  }
}

if (failed.length) {
  console.error(`\nverify: ${failed.length} check(s) failed — fix and rerun each on its own:`);
  for (const member of failed) console.error(`  ${member.cmd}`);
  console.error("\n(the build/test pipeline was not started on a failing tree)");
  process.exit(1);
}

for (const script of BUILD) {
  if (!runSync(`npm run ${script}`, [NPM, "run", script])) {
    console.error(`\nverify: npm run ${script} failed — the pipeline stops here (later members depend on it)`);
    process.exit(1);
  }
}

console.log(`\nverify: everything green${full ? " (full: frontend gates included)" : ""}`);
