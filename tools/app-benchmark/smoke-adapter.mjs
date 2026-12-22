// Fixed answers for exercising the harness. No model or account needed.
// First a renderable but wrong greeting, then the correct implementation.
import fs from "node:fs";
import assert from "node:assert/strict";

const { task, attempt, previous, condition, references } = JSON.parse(fs.readFileSync(0, "utf8"));
assert.equal(task.id, "hello-app");
if (condition === "semantic") {
  const spec = attempt === 1 ? { classes: task.classes, kind: "form", fields: { name: "input" },
    button: "Submit", toast: "Hello {name}" } : previous.input;
  if (attempt === 2) {
    assert.equal(previous.generated, false);
    assert.equal(previous.issue.field, "button");
    spec.button = previous.issue.failures[0].expected;
  }
  fs.writeFileSync("app.json", JSON.stringify(spec));
  process.exit(0);
}
if (condition === "declarative-repair") {
  assert.ok(references["app.md"]);
  const spec = attempt === 1 ? { classes: task.classes[0], kind: "form", fields: { name: "input" },
    button: "Send", toast: "Hello {name}", errorButton: "Retry" } : previous.input;
  if (attempt === 2) {
    assert.equal(previous.issue.field, "errorButton");
    assert.match(previous.issue.hint, /Allowed keys/);
    assert.equal(spec.errorButton, "Retry");
    delete spec.errorButton;
  }
  fs.writeFileSync("app.json", JSON.stringify(spec));
  process.exit(0);
}
if (condition === "guided") assert.ok(references["docs/agents/app-api.json"]);
if (condition === "unaided") assert.deepEqual(references, {});
if (attempt === 2) {
  assert.equal(previous.rendered, true);
  assert.equal(previous.passed, false);
  assert.match(previous.reason, /Hello Ada/);
}
const hello = new URL("../../src/01/04/z2ui5_cl_ui5_app_hi_world.clas.abap", import.meta.url);
const code = fs.readFileSync(hello, "utf8")
  .replaceAll("z2ui5_cl_ui5_app_hi_world", task.classes[0])
  .replace("tag( `Input`", "tag( `Input`\n                                )->a( n = `id` v = `name`")
  .replace("`Post`", "`Send`")
  .replace("message_box_display( |Your name is { name }| )",
    attempt === 1 ? "message_toast_display( `Hello` )" : "message_toast_display( |Hello { name }| )");
fs.writeFileSync("src/zcl_eval_hello.clas.abap", code);
