import { readFileSync } from "node:fs";
import { encode } from "gpt-tokenizer/encoding/o200k_base";
import { generate, resolveFeatures } from "./apps.mjs";
import { control } from "./control.mjs";

const data = file => JSON.parse(readFileSync(new URL("../../docs/agents/" + file + ".json", import.meta.url), "utf8"));
const client = data("app-api").z2ui5_if_client;
const rules = data("ai-rules");
export const countTokens = text => encode(text).length;

export function context(features, name = "zcl_example", limit = 5000, detailClass) {
  const flags = resolveFeatures(features);
  const sources = generate(name, features, detailClass);
  const source = Object.values(sources).join("\n");
  const calls = [...new Set([...source.matchAll(/client->(\w+)\(/g)].map(m => m[1]))];
  const api = calls.map(key => {
    const method = client[key];
    if (!method || method.obsolete) throw new Error("Unsupported API " + key);
    const params = method.parameters.map(p => p.name + (p.optional ? "?" : ""));
    return key + "( " + params.join(" ") + " )";
  });
  const selected = rules.filter(rule => rule.appliesTo.some(k => k === "*" || flags.includes(k)));
  const controls = [...new Set([...source.matchAll(/(?:ele|tag)\( (?:n = )?`(\w+)`(?: ns = `(\w+)`)?/g)]
    .filter(m => !m[2] && /^[A-Z]/.test(m[1])).map(m => "sap.m." + m[1]))];
  const files = Object.fromEntries(Object.entries(sources).map(([key, code]) => [key + ".clas.abap", code]));
  const content = [
    "Adapt this working abap2UI5 starter. Preserve its dispatcher. Keep bound state public. Use the requested names and data.",
    ...(flags.includes("navigation")
      ? ["Write one file per class. Copy only the ABAP between each pair of file markers. Never append the next class."]
      : []),
    "Plan each requested action: exact control type and ID, clickable target, handler, state change and visible result. Remove unrelated demo fields. Include every action even if absent below.",
    "Use lowercase local identifiers, one class per file, no file markers. For formatted results bind a public string and recompute it on every change. Use Link for clickable text.",
    "For migrations preserve original data, wording, types and actions. Check cancel, repeated input, duplicates and return paths.",
    "API (? means optional)", ...api,
    "Rules", ...selected.map(r => r.id + " " + r.rule),
    ...Object.entries(files).map(([file, code]) => "* BEGIN FILE " + file + "\n" + code + "* END FILE " + file),
  ].join("\n");
  const tokens = countTokens(content);
  if (!Number.isSafeInteger(limit) || limit < 1 || tokens > limit) {
    throw new Error("Context needs " + tokens + " o200k_base tokens. Narrow --features or increase --budget.");
  }
  return { features: flags, controls, api: calls, rules: selected.map(r => r.id), encoding: "o200k_base", tokens, content, files };
}

// Select whole snippets from the generated browser-tested classes, keeping
// UI5 metadata in the installed snapshot instead of copying event lists.
const snippets = {
  Table: ["table-search", "DATA(grid)", "client->view_display", "Bind items. Match columns and cells in order."],
  Select: ["form", "DATA(options)", "page->tag( `Button`", "Declare xmlns:core on View. Bind selectedKey and supply core:Item keys."],
  DatePicker: ["form", "page->tag( `DatePicker`", "DATA(options)", "Bind value to a string. Keep the date format consistent."],
  CheckBox: ["form", "page->tag( `CheckBox`", "page->tag( `DatePicker`", "Bind selected to abap_bool."],
  Button: ["hello", "page->tag( `Button`", "client->view_display", "Handle the same event name on the server."],
  Input: ["hello", "page->tag( `Input`", "page->tag( `Button`", "Bind value to a public attribute."],
  SearchField: ["table-search", "page->tag( `SearchField`", "DATA(grid)", "Search a separate unfiltered catalog."],
  Dialog: ["popup-details", "DATA(fragment)", "client->popup_display", "Start with a fresh builder root. Send the fragment to popup_display."],
  ObjectNumber: ["dashboard", "page->tag( `ObjectNumber`", "page->tag( `Button`", "Bind number and set the display unit."],
};

export async function component(key) {
  if (!key) return Object.keys(snippets).map(k => "sap.m." + k);
  const local = key.slice(6);
  if (!key.startsWith("sap.m.") || !Object.hasOwn(snippets, local)) throw new Error("List available controls with component");
  const [starter, start, end, guidance] = snippets[local];
  const { zcl_example: code } = generate("zcl_example", starter);
  const from = code.indexOf(start);
  const to = code.indexOf(end, from);
  if (from < 0 || to < 0) throw new Error("Stale snippet for " + key);
  const meta = await control(key);
  return { name: key, starter, guidance, snippet: code.slice(from, to).trimEnd(),
    since: meta.since ?? null, snapshot: meta.ui5Version, defaultAggregation: meta.defaultAggregation,
    aggregations: Object.keys(meta.aggregations ?? {}), events: Object.keys(meta.events ?? {}),
    properties: Object.fromEntries(Object.entries(meta.properties ?? {}).filter(([property]) =>
      code.slice(from, to).includes("`" + property + "`"))) };
}
