import { readFileSync } from "node:fs";

const files = [
  "docs/agents/building-apps.md",
  "docs/agents/client-api.md",
  "docs/agents/app-api.json",
  "docs/agents/recipes.json",
  "docs/agents/row-actions.md",
  "node/srv/zcl_tst_row_actions.clas.abap",
];

export function references(condition) {
  if (condition === "unaided") return {};
  if (condition !== "guided") throw new Error("Expected unaided or guided");
  return Object.fromEntries(files.map(file => [file, readFileSync(new URL("../../" + file, import.meta.url), "utf8")]));
}
