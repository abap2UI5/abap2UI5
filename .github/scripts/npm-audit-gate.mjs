#!/usr/bin/env node
/*
 * npm-audit-gate — the advisories the dependency trees already carry, judged
 * against a list that says why each one is still there.
 *
 * dependency-review.yaml judges what a pull request ADDS to the tree, and
 * says nothing about what was already in it. That is the right shape for a
 * pull-request gate, and it has a hole exactly where `npm audit` looks: an
 * advisory published for a package the lockfile has carried for a year
 * fails no pull request, because no pull request added it. Until this gate
 * existed nothing ran `npm audit` here at all - the root tree had four high
 * advisories and bundle/ six, all in the UI5 build tooling, and nothing said so.
 *
 * A plain `npm audit --audit-level=high` would say so every Monday and be
 * red until @ui5/project moves, which trains everyone to click past it - the
 * same failure dependency-review.yaml's threshold comment describes. So the
 * known advisories are ACCEPTED below, each with the reason it can stay, and
 * the gate fails on two things only:
 *
 *   - a high or critical advisory that is NOT on the list: new, so somebody
 *     has to look at it and either fix it or write down why not
 *   - an ACCEPTED entry the audit no longer reports for that tree: the fix
 *     arrived, so the entry goes - the list only shrinks on its own accord,
 *     an accepted advisory cannot outlive the reason it was accepted for
 *
 * Every lockfile is read: the root one and bundle/package-lock.json, which
 * is where the UI5 linter and Prettier come from. `npm audit`
 * needs no node_modules - it
 * sends the lockfile to the registry's bulk advisory endpoint - which is
 * why the workflow around this runs no install.
 *
 * When the registry is not reachable the run SAYS SO and passes, the way
 * the other gates that read over the network do (shared-file-gate,
 * scripts-gate): a gate must not go red because a host is unreachable, and
 * it must not claim to have verified something it did not. npm-audit.yaml
 * runs it where the registry is reachable.
 *
 *   node .github/scripts/npm-audit-gate.mjs        (npm run check:audit)
 */
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { join } from "node:path";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));

/* the dependency trees; "" is the repository root. app_source - the page
 * app, which the branch `cloud` ships as its Fiori project - has no lockfile
 * while the control it names (@abap2ui5/embed-control 0.4.0) is not on npm;
 * it joins this list with its lockfile */
const TREES = ["", "bundle"];

/* what the gate fails on - moderate and below stay out for the reason
 * dependency-review.yaml gives for its own threshold */
const LEVELS = new Set(["high", "critical"]);

/* Advisories at or above the threshold that are known and accepted. Keyed by
 * the GHSA id `npm audit` reports; `trees` names the lockfile(s) that carry
 * it, so an advisory fixed in one tree and not the other is noticed. Every
 * entry needs the reason, so an entry cannot become a silent hole - and the
 * reason has to name why the fix is not simply taken. */
const ACCEPTED = new Map([
  ["GHSA-w4pp-8pjf-rmxw", {
    trees: ["bundle"],
    reason: "pacote: DoS via addGitSha. Reached only through @ui5/linter -> @ui5/project, "
      + "lint-time and fed by the lockfile, never by user input. Still there with "
      + "@ui5/linter 1.23.10 / @ui5/project 4.1.0; waits for @ui5/project to move its pacote range",
  }],
  ["GHSA-52v5-jr5w-gjxr", {
    trees: ["bundle"],
    reason: "sigstore: certificateOIDs constraints not enforced. Same chain (@ui5/project -> "
      + "pacote -> sigstore); the provenance verification it weakens is not something the "
      + "build relies on - the lockfile pins by integrity hash. Same fix path as above",
  }],
  // tar 7: extraction flaws (symlink escapes, PAX parsing, memory exhaustion).
  // Measured 2026-12-07: with bundle/node_modules/tar removed, check:ui5 runs
  // through unchanged over bundle/ and app_source/ - ui5lint never loads tar
  ...[
    "GHSA-25mm-r35j-6hgm", "GHSA-343g-5v7x-x325", "GHSA-3wwj-8j6r-q339",
    "GHSA-4pf9-5fpx-xmr6", "GHSA-5qxq-cgm8-6j7r", "GHSA-6wwr-g865-f46r",
    "GHSA-72fp-85cc-g945", "GHSA-7c32-79xj-j3jp", "GHSA-9239-v992-p74f",
    "GHSA-98v3-7xjr-fg83", "GHSA-9hmx-4f52-v64x", "GHSA-ffhw-4r4q-5cwv",
    "GHSA-gvrf-jx37-rjv5", "GHSA-hqgx-p3r3-2cfg", "GHSA-jmj2-9c5q-vw73",
    "GHSA-mhqm-9wj8-w7r4", "GHSA-mpg7-vg3p-wc3m", "GHSA-qv2w-fc3h-pm27",
    "GHSA-rgjp-p5j7-w36x", "GHSA-wpwg-r92p-fjjh", "GHSA-xm6h-2993-3ch9",
  ].map((id) => [id, {
    trees: ["bundle"],
    reason: "tar 7, through @ui5/linter -> @ui5/project (pacote, cacache, node-gyp) only, and "
      + "not loaded by ui5lint: the gate runs the same with tar removed from node_modules. "
      + "Fixed only in tar 8, a rewrite outside the ^7.4.3 that pacote 19, cacache 19 and "
      + "node-gyp 11 declare - an override would run them on an API they were not written "
      + "for. Waits for @ui5/project (4.1.0, latest) to move to versions on tar 8",
  }]),
]);

const problems = [];
const notes = [];

/* npm audit exits 1 when it finds anything, so the exit code is not the
 * signal - the JSON is. A registry that could not be asked comes back as an
 * `error` object (ENOAUDIT, network) rather than a report. */
function audit(tree) {
  const cwd = join(ROOT, tree);
  const npm = process.platform === "win32" ? "npm.cmd" : "npm";
  const run = spawnSync(npm, ["audit", "--json"], { cwd, encoding: "utf8", shell: process.platform === "win32" });
  if (run.error) return { note: `npm could not be started: ${run.error.message}` };
  let json;
  try {
    json = JSON.parse(run.stdout);
  } catch {
    return { note: `npm audit printed no JSON (exit ${run.status})${run.stderr ? `: ${run.stderr.trim().split("\n")[0]}` : ""}` };
  }
  if (json.error) return { note: `${json.error.code ?? "error"}: ${json.error.summary ?? json.error.detail ?? "npm audit failed"}` };
  if (!json.vulnerabilities) return { note: "npm audit answered without a vulnerabilities report" };
  return { json };
}

/* the advisories behind a report: one entry per GHSA id, at the highest
 * severity it is reported with. `via` mixes advisory objects with plain
 * package names (the transitive path); only the objects carry an id. */
function advisories(json) {
  const found = new Map();
  for (const entry of Object.values(json.vulnerabilities)) {
    for (const via of entry.via ?? []) {
      if (typeof via !== "object" || !via.url) continue;
      const id = String(via.url).split("/").pop();
      if (!/^GHSA-/.test(id)) continue;
      const known = found.get(id);
      if (!known || rank(via.severity) > rank(known.severity)) {
        found.set(id, { id, severity: via.severity, name: via.name, title: via.title });
      }
    }
  }
  return found;
}

const ORDER = ["info", "low", "moderate", "high", "critical"];
const rank = (s) => ORDER.indexOf(s);

let checked = 0;
for (const tree of TREES) {
  const label = tree === "" ? "package-lock.json" : `${tree}/package-lock.json`;
  if (!existsSync(join(ROOT, tree, "package-lock.json"))) {
    problems.push(`${label}: not found - TREES names a tree without a lockfile, nothing audits it`);
    continue;
  }
  const { json, note } = audit(tree);
  if (note) { notes.push(`${label}: not checked (${note})`); continue; }
  checked++;

  const found = advisories(json);
  const above = [...found.values()].filter((a) => LEVELS.has(a.severity));
  const accepted = [...ACCEPTED].filter(([, v]) => v.trees.includes(tree)).map(([id]) => id);

  for (const a of above) {
    if (ACCEPTED.get(a.id)?.trees.includes(tree)) continue;
    problems.push(`${label}: ${a.severity} ${a.id} in ${a.name} - ${a.title}\n`
      + `    not accepted for this tree: fix it (npm audit fix, or move the dependency that pulls it in),\n`
      + `    or add it to ACCEPTED in .github/scripts/npm-audit-gate.mjs with the reason it can stay`);
  }
  for (const id of accepted) {
    if (found.has(id) && LEVELS.has(found.get(id).severity)) continue;
    problems.push(`${label}: ${id} is ACCEPTED for this tree but the audit no longer reports it at high/critical\n`
      + `    the fix arrived (or the advisory was downgraded) - drop the tree from its entry, or the entry`);
  }

  const counts = json.metadata?.vulnerabilities ?? {};
  console.log(`${label}: ${above.length} high/critical advisory(ies), ${accepted.length} accepted `
    + `(${ORDER.map((l) => `${l} ${counts[l] ?? 0}`).join(", ")})`);
  for (const a of above) {
    if (ACCEPTED.get(a.id)?.trees.includes(tree)) console.log(`  accepted ${a.severity.padEnd(8)} ${a.id}  ${a.name}`);
  }
}

for (const n of notes) console.log(`npm-audit-gate: ${n}`);

if (problems.length) {
  console.log(`\nnpm-audit-gate: ${problems.length} problem(s)\n`);
  for (const p of problems) console.log(`  ${p}\n`);
  process.exit(1);
}
if (checked === 0) {
  console.log("npm-audit-gate: nothing could be checked - the registry was not reachable; passing without a verdict");
  process.exit(0);
}
console.log(`npm-audit-gate: ${checked} of ${TREES.length} tree(s) checked, nothing above the accepted list`);
