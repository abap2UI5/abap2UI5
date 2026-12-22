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
  if (["declarative", "declarative-repair", "semantic"].includes(condition)) {
    return { "app.md": readFileSync(new URL("../../docs/agents/declarative.md", import.meta.url), "utf8") +
      "\nReturn one JSON object in app.json in the current directory. Use exactly task.classes in order." +
      (condition !== "declarative" ? "\nIf previous.issue exists, correct previous.input using the hint and task. Preserve unrelated fields." : "") };
  }
  if (condition === "unaided") return {};
  if (condition !== "guided") throw new Error("Expected unaided, guided, declarative, declarative-repair or semantic");
  return Object.fromEntries(files.map(file => [file, readFileSync(new URL("../../" + file, import.meta.url), "utf8")]));
}
