// Gate: an abaplint rule configured as an object names every option that is
// on by default, names no option the rule does not have, and is an error.
//
// Why this exists. abaplint hands a rule object to the rule as it is
// (config.ts, getEnabledRules -> rule.setConfig(object)): it is NOT merged
// with the rule's defaults. An option the object leaves out is `undefined`,
// which a rule reads as off. So
//
//   "sequential_blank": { "severity": "Warning" }
//
// is on, listed, and never reports anything - the rule compares the number of
// blank lines with `lines`, and `lines` is undefined. That entry sat in this
// repository's abaplint.jsonc, next to `prefix_is_current_class` configured
// the same way (omitMeInstanceCalls off, so `me->` was never reported), and
// in a dozen addon configurations; app-pdf-forms had empty_structure,
// check_subrc and dangerous_statement as { "exclude": [] }, three rules that
// checked nothing. Upstream: backlog/items/abaplint-rule-config-partial-options.md.
//
// What it reports, for every abaplint configuration of this repository:
//   - an option the rule turns on by default (a `true` or a number) that the
//     object does not name. Write it out - `true` or `false`, the number - or
//     configure the rule as plain `true`;
//   - an option the rule does not have. abaplint ignores it without a word:
//     four addons configure avoid_use with options of dangerous_statement;
//   - a rule name abaplint does not know;
//   - a severity other than Error. The CLI exits 1 on errors only
//     (abaplint/abaplint#3996), so a Warning never fails a pull request and
//     nobody reads the log of a green job. That includes a rule written as
//     `true` whose own default is Warning - nine rules are (stale_subrc,
//     sort_required, suspicious_loop, ...), and eight of them were `true` in
//     abaplint.jsonc, each documented as a guard that would fail the next
//     finding.
//
// Options that only narrow or name things (exclude, a pattern, a list) are
// not asked for: leaving one out does not switch the rule off. Neither is
// maxIssuesPerFile - left out, it caps nothing, which reports more, not less.
//
// The defaults are what `abaplint --default` prints with the abaplint this
// repository pins, so a new option arrives here with the version that brings
// it, and a configuration written before it is reported the day it does.
//
//   node .github/scripts/rule-options-gate.mjs        (npm run check:rule-options)

import { spawnSync } from "node:child_process";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { join, relative } from "node:path";
import { fileURLToPath } from "node:url";
import { parseJsonc } from "../shared/rename.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));

// every file in this repository that holds an abaplint rules block. The
// derived ones (downport_run.jsonc, the cloud branch's config) are written
// from these by scripts and are not committed.
const CONFIGS = [
  "abaplint.jsonc",
  ...readdirSync(join(ROOT, ".github/abaplint"))
    .filter((f) => /\.jsonc?$/.test(f) && !/(downport_run|\.probe)\./.test(f))
    .sort()
    .map((f) => `.github/abaplint/${f}`),
];

const ALWAYS_ALLOWED = new Set(["exclude", "severity"]);
// numbers whose omission reports MORE: a cap, not a threshold
const MAY_BE_OMITTED = new Set(["maxIssuesPerFile"]);

function abaplintDefaults() {
  const bin = join(ROOT, "node_modules", ".bin", process.platform === "win32" ? "abaplint.cmd" : "abaplint");
  if (!existsSync(bin)) {
    console.log("rule-options: node_modules/.bin/abaplint is missing - run `npm ci` first");
    process.exit(1);
  }
  const run = spawnSync(bin, ["--default"], { cwd: ROOT, encoding: "utf8", shell: process.platform === "win32" });
  if (run.status !== 0) {
    console.log(`rule-options: \`abaplint --default\` failed (exit ${run.status})\n${run.stderr}`);
    process.exit(1);
  }
  return JSON.parse(run.stdout.slice(run.stdout.indexOf("{"))).rules;
}

const defaults = abaplintDefaults();
const problems = [];
let rulesRead = 0;

for (const file of CONFIGS) {
  const rules = parseJsonc(readFileSync(join(ROOT, file), "utf8"), file).rules ?? {};
  for (const [key, value] of Object.entries(rules)) {
    rulesRead++;
    if (!(key in defaults)) {
      problems.push(`${file}: ${key} - abaplint has no rule of that name`);
      continue;
    }
    if (value === true && defaults[key]?.severity && defaults[key].severity !== "Error") {
      problems.push(`${file}: ${key} - \`true\` runs at the rule's default severity, ${defaults[key].severity}: write it as an object with "severity": "Error" and its options`);
    }
    if (value === null || typeof value !== "object") continue;
    const known = typeof defaults[key] === "object" ? defaults[key] : {};

    const unknown = Object.keys(value).filter((o) => !(o in known) && !ALWAYS_ALLOWED.has(o));
    if (unknown.length) {
      problems.push(`${file}: ${key} - ${unknown.join(", ")}: no option of this rule, abaplint ignores ${unknown.length === 1 ? "it" : "them"}`);
    }

    const omitted = Object.entries(known)
      .filter(([o, d]) => !ALWAYS_ALLOWED.has(o) && !MAY_BE_OMITTED.has(o) && !(o in value) && (d === true || typeof d === "number"))
      .map(([o, d]) => `${o} (default ${d})`);
    if (omitted.length) {
      problems.push(`${file}: ${key} - left out, so OFF: ${omitted.join(", ")}`);
    }

    if (value.severity !== undefined && value.severity !== "Error") {
      problems.push(`${file}: ${key} - severity ${value.severity}: the run fails on errors only, so this finding never fails a pull request`);
    }
  }
}

if (problems.length) {
  console.log(`rule-options: ${problems.length} problem(s) in ${CONFIGS.length} abaplint configuration(s)\n`);
  for (const p of problems) console.log(`  ${p}`);
  console.log("\nA rule given as an object takes the options it names and nothing else - an omitted");
  console.log("option is undefined, which the rule reads as off. Name it (true / false / the number),");
  console.log("or write the rule as plain `true`. See the header of " + relative(ROOT, fileURLToPath(import.meta.url)) + ".");
  process.exit(1);
}

console.log(`rule-options: ${rulesRead} rule entries in ${CONFIGS.length} abaplint configuration(s) - every object names its options, all errors`);
