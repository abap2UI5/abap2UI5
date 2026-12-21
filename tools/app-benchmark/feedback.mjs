// Short examples for cross-cutting failures. Keep the linter's specific message too.
const row = 'client->_event( val = `OPEN` arg = `${ID}` )';
const child = 'DATA(page) = view->ele( `Page` ).\npage->tag( `Text` )->a( n = `text` v = `Hello` ).';
const hints = new Map([
  ["second-root", child],
  ["source-line-too-long", child],
  ["event-arg-unresolved", row],
  ["event-arg-out-of-range", row],
  ["display-root-mismatch", 'popup->ele( n = `FragmentDefinition` ns = `core` )->a( n = `xmlns:core` v = `sap.ui.core` ).'],
  ["undeclared-namespace", 'view->a( n = `xmlns:core` v = `sap.ui.core` ).'],
  ["missing-required-aggregation", 'table->ele( `items` )->ele( `ColumnListItem` )->ele( `cells` ).'],
]);

export function diagnostic(file, finding) {
  const { type: rule, line, severity, message } = finding;
  const example = hints.get(rule);
  return { file, line, severity, rule, message, example,
    reference: "https://abap2ui5.github.io/linter/#" + rule + "-example",
    recipe: example ? "node tools/agent-data.mjs source row-actions" : undefined };
}

export function compilerReason(output) {
  const lines = output.split(/\r?\n/).filter(line => !/^\s+at /.test(line));
  const diagnostics = lines.filter(line => /\.abap:\d+|^Error:/.test(line));
  return (diagnostics.length ? diagnostics.join("\n").slice(0, 1800) : lines.join("\n").trim().slice(-1800))
    || "Transpilation failed";
}
