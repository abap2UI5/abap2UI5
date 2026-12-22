import { blind } from "./blind.mjs";
// Feature selection is explicit. No expected output, assertion or test data
// is included in the references.
const features = {
  "stock-limit": "calculation", "ticket-cycle": "table,edit",
  "hello-app": "hello", "form-save": "form", "table-search": "table-search",
  "delete-confirm": "table,delete", "row-popup": "table,popup,clickable", "two-apps": "table,navigation,clickable",
  "value-help": "lookup", "duplicate-delete": "table,delete", "nav-keep-state": "table,search,navigation,clickable",
  "migrate-old-table": "table,edit,popup", "order-total": "calculation", "customer-validation": "form",
  "pick-orders": "table,search,sort,multiselect", "nested-return": "navigation", "undo-change": "table,crud,undo",
  "migrate-counter": "dashboard",
};

export async function focused(task) {
  const { context } = await import("../agent/context.mjs");
  const selected = features[task.id] ?? blind[task.id]?.features;
  if (!selected) throw new Error("Missing feature selection for " + task.id);
  return context(selected, task.classes[0], 5000, task.classes[1]);
}
