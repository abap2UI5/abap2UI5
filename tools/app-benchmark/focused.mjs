import { blind } from "./blind.mjs";
// Feature selection is explicit. No expected output, assertion or test data
// is included in the references.
const features = {
  "hello-app": "hello", "form-save": "form", "table-search": "table-search",
  "delete-confirm": "table,delete", "row-popup": "popup-details", "two-apps": "table,navigation",
  "value-help": "value-help", "duplicate-delete": "table,delete", "nav-keep-state": "master-detail",
  "migrate-old-table": "table,edit,popup", "order-total": "hello", "customer-validation": "form",
  "pick-orders": "table-search", "nested-return": "navigation", "undo-change": "table,crud",
  "migrate-counter": "dashboard",
};

export async function focused(task) {
  const { context } = await import("../agent/context.mjs");
  const selected = features[task.id] ?? blind[task.id]?.features;
  if (!selected) throw new Error("Missing feature selection for " + task.id);
  return context(selected, task.classes[0], 5000, task.classes[1]);
}
