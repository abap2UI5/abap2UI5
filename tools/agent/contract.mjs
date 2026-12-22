import { compile, ContractError } from "./declarative.mjs";
import { checkRequirements } from "./requirements.mjs";

const hints = new Map([
  ["classes", "Use distinct lowercase global Z/Y class names in the requested order."],
  ["kind", "Choose form, lookup, navigate, sum, balance, counter or table."],
  ["id or next", "Use an input ID and one forward label per additional class. Back is implicit. For clickable records use table with link, rows and any required search column."],
  ["rows", "Match each row to columns. Use strings or integers. A pick column adds checkboxes automatically."],
  ["detail class", "Use one class, or two with a visible link column."],
  ["quantity and toast", "Supply quantity and toast together. Use {total} for the sum."],
  ["required field", "Each required ID must exist in fields."],
  ["email", "Name a field whose type is input."],
  ["lookup", "Supply an input ID and options as [code, name] string pairs."],
]);

// Work on a private copy. Publish edits only if the entire result compiles.
function normalize(o) {
  const changes = [];
  function replace(field, value, reason) {
    changes.push({ field, reason });
    if (value === undefined) delete o[field];
    else o[field] = value;
  }
  if (typeof o.classes === "string") replace("classes", [o.classes], "Wrap the single class");
  if (Array.isArray(o.classes) && o.classes.every(c => typeof c === "string" && /^[a-z0-9_]+$/i.test(c))) {
    const names = o.classes.map(c => c.toLowerCase());
    if (names.some((c, i) => c !== o.classes[i])) replace("classes", names, "Use lowercase ABAP filenames");
  }
  if (o.kind === "form") {
    if (o.errorButton === "Close") replace("errorButton", undefined, "Close is built in");
    if (typeof o.required === "string") replace("required", [o.required], "Wrap the single field ID");
  }
  if (o.kind === "navigate" && o.classes?.length === 2 && typeof o.next === "string") {
    replace("next", [o.next], "Wrap the single forward label");
  }
  if (o.kind === "table") {
    for (const key of ["search", "sort", "pick", "quantity", "link"]) {
      if (typeof o[key] === "string" && /^(0|[1-9][0-9]?)$/.test(o[key])) {
        replace(key, Number(o[key]), "Use a numeric column index");
      }
    }
    // Never renumber referenced columns or discard an actual selection.
    const last = Array.isArray(o.columns) ? o.columns.length - 1 : -1;
    if (last > 0 && o.columns[last] === "Selected" && Object.hasOwn(o, "pick") &&
        Array.isArray(o.rows) && o.rows.every(r => Array.isArray(r) && r.length === last + 1 && r[last] === false)) {
      replace("columns", o.columns.slice(0, last), "Pick supplies the selection column");
      replace("rows", o.rows.map(r => r.slice(0, last)), "Pick initializes selection to false");
    }
  }
  return changes;
}

export function checkContract(input, { repair = false, requirements } = {}) {
  let spec = input;
  let changes = [];
  if (repair && input && typeof input === "object" && !Array.isArray(input)) {
    spec = { ...input };
    changes = normalize(spec);
  }
  try {
    const report = requirements === undefined ? {} : { requirements: checkRequirements(spec ?? {}, requirements) };
    return { spec, changes, files: compile(spec), ...report };
  } catch (error) {
    if (!(error instanceof ContractError)) throw error;
    error.issue.hint ??= hints.get(error.issue.field) ?? "Check this field against docs/agents/declarative.md.";
    throw error;
  }
}
