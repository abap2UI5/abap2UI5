// Offline lookup. Read the checked-in references directly so there is no
// separate index to refresh when an API or a guide section changes.
import { readFileSync } from "node:fs";

const [topic, key, ...extra] = process.argv.slice(2);
const usage = [
  "node tools/agent.mjs guide [section]   List chapters or print one (e.g. 2)",
  "node tools/agent.mjs api [method]      List client methods or print one (e.g. _bind)",
  "node tools/agent.mjs compile app.json [--repair] [--requirements prompt.txt|expected.json] [--out src | --check]   Read - for stdin",
  "node tools/agent.mjs scaffold --class zcl_app --features table,search,popup,delete [--out src]",
  "node tools/agent.mjs context --features table,crud [--budget 5000] [--json]",
  "node tools/agent.mjs recipe [name]      List business recipes or print one contract",
  "node tools/agent.mjs component [sap.m.Table]",
].join("\n");

if (topic === "compile") {
  try {
    const { checkContract } = await import("./agent/contract.mjs");
    const { writeClasses } = await import("./agent/cli.mjs");
    const { parseArgs } = await import("node:util");
    const { values: { repair, check, out, requirements: file } } = parseArgs({
      args: extra, options: {
        repair: { type: "boolean" }, check: { type: "boolean" },
        requirements: { type: "string" }, out: { type: "string" },
      },
    });
    if (!key || (check && out !== undefined) || out === "" || file === "") throw new Error(usage);
    let requirements;
    if (file) {
      const content = readFileSync(file, "utf8");
      requirements = /\.json$/i.test(file) ? JSON.parse(content) : content;
    }
    const { files, changes, spec, requirements: report } = checkContract(JSON.parse(readFileSync(key === "-" ? 0 : key, "utf8")), { repair, requirements });
    const result = check ? { classes: Object.keys(files) } : writeClasses(files, out ?? "src");
    if (report) result.requirements = report;
    console.log(JSON.stringify(repair ? { ...result, changes, spec } : result));
  } catch (error) {
    console.error(JSON.stringify({ error: error.message, issue: error.issue }));
    process.exitCode = 2;
  }
} else if (topic === "recipe" && !extra.length) {
  const all = JSON.parse(readFileSync(new URL("../docs/agents/business-recipes.json", import.meta.url)));
  if (key && !Object.hasOwn(all, key)) {
    console.error("Unknown recipe. Run node tools/agent.mjs recipe");
    process.exitCode = 1;
  } else console.log(JSON.stringify(key ? all[key].contract :
    Object.entries(all).map(([id, r]) => ({ id, features: r.features, class: r.contract.classes[0], goal: r.goal })), null, 2));
} else if (["context", "scaffold", "component"].includes(topic)) {
  try {
    const { run } = await import("./agent/cli.mjs");
    await run(topic, process.argv.slice(3));
  } catch (error) {
    console.error(error.message + "\n" + usage);
    process.exitCode = 1;
  }
} else if (extra.length || (topic && !["guide", "api", "--help"].includes(topic)) ||
    (topic === "--help" && key !== undefined)) {
  console.error(usage);
  process.exitCode = 1;
} else if (!topic || topic === "--help") {
  console.log(usage);
} else {
  const guide = topic === "guide";
  const file = guide ? "building-apps.md" : "client-api.md";
  const source = readFileSync(new URL("../docs/agents/" + file, import.meta.url), "utf8");
  const heading = guide ? /^## (\d+)\. .+$/gm : /^### `(\w+)`$/gm;
  const entries = [...source.matchAll(heading)];
  if (!entries.length) throw new Error("Missing headings in " + file);
  const index = entries.findIndex(entry => entry[1] === key?.toLowerCase());
  if (key === undefined) {
    console.log(entries.map(entry => guide ? entry[0].slice(3) : entry[1]).join("\n"));
  } else if (index < 0) {
    console.error("Unknown " + topic + " entry. List choices with node tools/agent.mjs " + topic);
    process.exitCode = 1;
  } else {
    // up to the next entry - or, for the last one, up to the next section:
    // what follows the method list (obsolete names, constants) is not its
    const start = entries[index].index;
    const body = start + entries[index][0].length;
    const section = source.slice(body).search(/^## /m);
    const end = entries[index + 1]?.index ?? (section < 0 ? undefined : body + section);
    console.log(source.slice(start, end).trimEnd());
  }
}
