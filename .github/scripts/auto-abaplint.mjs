#!/usr/bin/env node
/*
 * auto-abaplint - the house format, applied (npm run auto_abaplint).
 *
 * `abaplint --fix` applies the quick fixes of EVERY enabled rule, and only the
 * formatting rules below may be applied unattended. Until 2026-12-14 that was
 * a config of its own, .github/abaplint/auto_abaplint_fix.jsonc, holding these
 * rules alone; since abaplint 2.120.136 `--fix-rules a,b` applies the fixes of
 * the named rules only (abaplint/abaplint#4954), so the rules live in the
 * configs that also GATE them - abaplint.jsonc (src/00 - src/02, npm run
 * check) and .github/abaplint/abap_service.jsonc (the handler in src/03/01,
 * npm run check:service) - and the list is here, once.
 *
 * A key that is not a rule enabled in the config is an error in abaplint, so
 * a rule switched off there, or renamed upstream, fails this run instead of
 * silently formatting less.
 */
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));

export const FORMAT_RULES = [
  "align_parameters",
  "align_type_expressions",
  "colon_missing_space",
  "contains_tab",
  "double_space",
  "in_statement_indentation",
  "indentation",
  "keyword_case",
  "line_break_multiple_parameters",
  "line_only_punc",
  "max_one_method_parameter_per_line",
  "sequential_blank",
  "space_before_colon",
  "space_before_dot",
  "whitespace_end",
  "xml_bom",
];

const CONFIGS = ["abaplint.jsonc", ".github/abaplint/abap_service.jsonc"];

let failed = 0;
for (const config of CONFIGS) {
  console.log(`auto-abaplint: ${config}`);
  const run = spawnSync("npx", ["abaplint", config, "--fix-rules", FORMAT_RULES.join(",")], {
    cwd: ROOT,
    stdio: "inherit",
    shell: process.platform === "win32",
  });
  if (run.status !== 0) failed++;
}
process.exit(failed ? 1 : 0);
