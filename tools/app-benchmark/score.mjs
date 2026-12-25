import { blind } from "./blind.mjs";
import { extension } from "./extension.mjs";
import { transfer } from "./transfer.mjs";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";

// A changed prompt or browser criterion makes the old score incomparable.
// Leave the framework revision out deliberately. Comparing releases is the point.
export function suiteId(tasks, ui5) {
  const hash = createHash("sha256").update(JSON.stringify({ tasks, ui5 }));
  if (tasks.some(t => Object.hasOwn(blind, t.id))) hash.update(readFileSync(new URL("./blind.mjs", import.meta.url)));
  if (tasks.some(t => Object.hasOwn(extension, t.id))) hash.update(readFileSync(new URL("./extension.mjs", import.meta.url)));
  if (tasks.some(t => !Object.hasOwn(transfer, t.id) && !Object.hasOwn(blind, t.id) && !Object.hasOwn(extension, t.id))) hash.update(readFileSync(new URL("./cases.mjs", import.meta.url)));
  if (tasks.some(t => Object.hasOwn(transfer, t.id))) hash.update(readFileSync(new URL("./transfer.mjs", import.meta.url)));
  return hash.digest("hex");
}

export function summarize(rows) {
  const submitted = rows.filter(r => r.attempts.length);
  const successful = rows.filter(r => r.attempts.at(-1)?.passed);
  const mean = values => values.length ? values.reduce((a, b) => a + b, 0) / values.length : null;
  const usage = submitted.filter(r => r.attempts.every(a => a.tokens != null));
  const first = key => rows.filter(r => r.attempts[0]?.[key]).length;
  return {
    tasks: rows.length,
    submitted: submitted.length,
    firstCompile: first("compiled"),
    firstRender: first("rendered"),
    firstPass: first("passed"),
    firstPassWithoutErrors: rows.filter(r => r.attempts[0]?.passed && r.attempts[0].lint?.errors === 0).length,
    passed: successful.length,
    firstPassRate: first("passed") / rows.length,
    passRate: successful.length / rows.length,
    meanRepairsToPass: mean(successful.map(r => r.attempts.length - 1)),
    obsoleteApiTasks: submitted.filter(r => r.attempts.some(a =>
      a.lint?.rules.some(rule => /^(obsolete-|removed-api$)/.test(rule)))).length,
    tasksWithTokenCounts: usage.length,
    meanTokens: mean(usage.map(r => r.attempts.reduce((sum, a) => sum + a.tokens, 0))),
  };
}

export function compare(report, baseline) {
  if (report.suite !== baseline.suite || report.schema !== baseline.schema ||
      report.limit !== baseline.limit || report.rows.length !== baseline.rows.length) {
    throw new Error("Baseline must use the same tasks, browser checks, UI5 build and attempt limit");
  }
  const changes = { improved: [], regressed: [], firstPassDelta: 0 };
  for (const [i, row] of report.rows.entries()) {
    const old = baseline.rows[i];
    if (row.id !== old.id) throw new Error("Baseline task mismatch");
    const now = Boolean(row.attempts.at(-1)?.passed);
    const before = Boolean(old.attempts.at(-1)?.passed);
    if (now !== before) changes[now ? "improved" : "regressed"].push(row.id);
    changes.firstPassDelta += Number(Boolean(row.attempts[0]?.passed)) - Number(Boolean(old.attempts[0]?.passed));
  }
  return changes;
}

export function aggregate(reports) {
  if (!reports.length) throw new Error("No benchmark trials");
  const base = reports[0];
  for (const report of reports) {
    if (report.condition !== base.condition || report.revision !== base.revision) {
      throw new Error("Do not pool different revisions or conditions");
    }
    compare(report, base);
  }
  const rows = reports.flatMap(report => report.rows);
  const tokens = rows.map(r => r.referenceTokens).filter(Number.isInteger);
  const checked = rows.filter(r => r.preflight);
  return {
    label: base.label, condition: base.condition, revision: base.revision, suite: base.suite, runs: reports.length,
    totals: summarize(rows),
    references: { measured: tokens.length, max: tokens.length ? Math.max(...tokens) : null,
      mean: tokens.length ? tokens.reduce((sum, n) => sum + n, 0) / tokens.length : null },
    afterPreflight: { submitted: checked.length, passed: checked.filter(r => r.preflight.passed).length },
    tasks: base.rows.map(r => ({ id: r.id, ...summarize(rows.filter(row => row.id === r.id)) })),
  };
}
