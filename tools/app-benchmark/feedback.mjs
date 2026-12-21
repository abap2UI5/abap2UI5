import { readFileSync } from "node:fs";

const rules = JSON.parse(readFileSync(new URL("../../docs/agents/ai-rules.json", import.meta.url), "utf8"));
const hints = new Map(rules.flatMap(entry => entry.rules.map(key => [key, entry])));

export function diagnostic(file, finding) {
  const { type: rule, line, severity, message } = finding;
  const entry = hints.get(rule);
  // A removed method can have many replacements. Resolve its actual name
  // through the migration catalog instead of suggesting _bind for all of them.
  const migrate = rule === "removed-api" || rule === "obsolete-binder";
  return { file, line, severity, rule, message, guidance: entry?.id,
    example: migrate ? undefined : entry?.correct,
    reference: "https://abap2ui5.github.io/linter/#" + rule + "-example",
    recipe: migrate ? "node tools/agent-data.mjs migrate" : entry ? "node tools/agent-data.mjs source row-actions" : undefined };
}

export function compilerReason(output) {
  const lines = output.split(/\r?\n/).filter(line => !/^\s+at /.test(line));
  const diagnostics = lines.filter(line => /\.abap:\d+|^Error:/.test(line));
  return (diagnostics.length ? diagnostics.join("\n").slice(0, 1800) : lines.join("\n").trim().slice(-1800))
    || "Transpilation failed";
}
