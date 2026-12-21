// Offline lookup. Read the checked-in references directly so there is no
// separate index to refresh when an API or a guide section changes.
import { readFileSync } from "node:fs";

const [topic, key, ...extra] = process.argv.slice(2);
const usage = [
  "node tools/agent.mjs guide [section]   List chapters or print one (e.g. 2)",
  "node tools/agent.mjs api [method]      List client methods or print one (e.g. _bind)",
].join("\n");

if (extra.length || (topic && !["guide", "api", "--help"].includes(topic)) ||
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
    console.log(source.slice(entries[index].index, entries[index + 1]?.index).trimEnd());
  }
}
