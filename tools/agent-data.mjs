// JSON only on stdout. Read the same files that the build and linter check.
import { readFileSync } from "node:fs";

const root = new URL("../", import.meta.url);
const read = file => readFileSync(new URL(file, root), "utf8");
const catalog = name => JSON.parse(read(`docs/agents/${name}.json`));
const usage = [
  "node tools/agent-data.mjs api [method | builder.method | app.main | cs_event-name]",
  "node tools/agent-data.mjs control [sap.m.Input]",
  "node tools/agent-data.mjs migrate [name | method.parameter]",
  "node tools/agent-data.mjs recipe [id]",
  "node tools/agent-data.mjs source <id>",
  "node tools/agent-data.mjs lint <file.clas.abap>",
];

function lookup(table, key) {
  if (!Object.hasOwn(table, key)) throw new Error(`Unknown entry: ${key}`);
  return table[key];
}

function method(api, name) {
  if (name.startsWith("cs_")) return { name, value: lookup(api.constants, name) };
  const dot = name.indexOf(".");
  const owner = dot < 0 ? "client" : name.slice(0, dot);
  const key = name.slice(dot + 1);
  const object = lookup({ client: "z2ui5_if_client", builder: "z2ui5_cl_ui5_view_builder", app: "z2ui5_if_app" }, owner);
  return { object, name: key, ...lookup(api[object], key) };
}

async function control(name) {
  const { loadSnapshot, snapshotVersion } = await import("@abap2ui5/linter/properties");
  const controls = loadSnapshot();
  if (!name) return Object.keys(controls).sort();
  if (!Object.prototype.propertyIsEnumerable.call(controls, name)) throw new Error(`Unknown control: ${name}`);
  const entry = controls[name];
  let defaultAggregation;
  const members = {};
  // Walk from the subclass upward so an override keeps its own declaration.
  for (let owner = name; owner && Object.hasOwn(controls, owner); owner = controls[owner].parent) {
    defaultAggregation ??= controls[owner].defaultAggregation;
    for (const kind of ["properties", "aggregations", "associations", "events"]) {
      for (const [key, decl] of Object.entries(controls[owner][kind] ?? {})) {
        members[kind] ??= Object.create(null);
        members[kind][key] ??= { ...decl, owner };
      }
    }
  }
  return { name, parent: entry.parent, ui5Version: snapshotVersion(), since: entry.since, deprecated: entry.deprecated,
    defaultAggregation, ...members };
}

function migration(name) {
  // Resolve the installed data directory via the linter's exported schema.
  const data = new URL("deprecations.json", import.meta.resolve("@abap2ui5/linter/schema"));
  const { entries } = JSON.parse(readFileSync(data, "utf8"));
  const examples = catalog("migration-rules");
  const key = e => e.of ? `${e.of}.${e.name}` : e.name;
  if (!name) return entries.map(key).sort();
  const exact = entries.find(e => key(e) === name);
  const rule = exact ?? entries.filter(e => e.pattern && e.name.endsWith("*") &&
    /^\w+$/.test(name) && name.startsWith(e.name.slice(0, -1)))
    .sort((a, b) => b.name.length - a.name.length)[0];
  if (!rule) throw new Error(`No migration rule for ${name}`);
  const example = examples[key(rule)];
  return { ...rule, example, target: example?.method && method(catalog("app-api"), example.method) };
}

async function query(topic, key, ...extra) {
  if (extra.length || key === "") throw new Error("Invalid arguments");
  const name = key?.toLowerCase();
  switch (topic) {
    case undefined:
    case "--help": return { usage };
    case "api": {
      const api = catalog("app-api");
      return name ? method(api, name) : api;
    }
    case "lint": {
      if (!name?.endsWith(".clas.abap")) throw new Error("Supply one .clas.abap file");
      const { checkAbapSource } = await import("@abap2ui5/linter/check");
      const { diagnostic } = await import("./app-benchmark/feedback.mjs");
      const { findings } = checkAbapSource(readFileSync(key, "utf8"));
      return findings.filter(f => f.severity === "error" || f.severity === "warning")
        .map(f => diagnostic(key, f));
    }
    case "control": return control(key);
    case "migrate": return migration(name);
    case "recipe":
    case "source": {
      const recipes = catalog("recipes");
      if (topic === "recipe" && !name) return Object.entries(recipes).map(([id, r]) => ({ id, goal: r.goal }));
      const recipe = lookup(recipes, name);
      if (topic === "source") return recipe.sources.map(path => ({ path, abap: read(path) }));
      return { id: name, ...recipe, test: `npx playwright test -c node/playwright.config.js --project=chromium ${recipe.spec}` };
    }
    default: throw new Error(`Unknown topic: ${topic}`);
  }
}

try {
  console.log(JSON.stringify(await query(...process.argv.slice(2)), null, 2));
} catch (error) {
  console.error(JSON.stringify({ error: error.message, usage }));
  process.exitCode = 1;
}
