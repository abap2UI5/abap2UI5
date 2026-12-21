import fs from "node:fs";
import { examples, generate } from "./apps.mjs";

export const golden = Object.entries(examples).map(([id, features]) => {
  const name = "zcl_demo_" + id.replaceAll("-", "_");
  return { id, name, features, dir: new URL("../../examples/golden/" + id + "/src/", import.meta.url) };
});

export function snapshots(write = false) {
  for (const { id, name, features, dir } of golden) {
    if (write) fs.mkdirSync(dir, { recursive: true });
    const files = [];
    for (const [key, source] of Object.entries(generate(name, features))) {
      const file = key + ".clas.abap";
      files.push(file);
      if (write) fs.writeFileSync(new URL(file, dir), source);
      else if (fs.readFileSync(new URL(file, dir), "utf8") !== source) throw new Error("Regenerate " + id);
    }
    if (fs.readdirSync(dir).sort().join() !== files.sort().join()) throw new Error("Unexpected files in " + id);
  }
}
