import assert from "node:assert/strict";
import { test } from "node:test";
import { spawnSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { checkAbapSource } from "@abap2ui5/linter/check";
import { generate } from "../../tools/agent/apps.mjs";
import { component, context, countTokens } from "../../tools/agent/context.mjs";
import { golden, snapshots } from "../../tools/agent/golden.mjs";
import { diagnostic } from "../../tools/app-benchmark/feedback.mjs";

const cli = fileURLToPath(new URL("../../tools/agent.mjs", import.meta.url));
const run = (...args) => spawnSync(process.execPath, [cli, ...args], { encoding: "utf8" });
const findings = code => checkAbapSource(code).findings.filter(f => f.severity !== "hint");
const rules = JSON.parse(fs.readFileSync(new URL("../../docs/agents/ai-rules.json", import.meta.url)));

test("generated apps match reviewed snapshots and stay within the context budget", () => {
  snapshots();
  assert.ok(golden.length >= 12);
  for (const { id, features } of golden) {
    for (const source of Object.values(generate("zcl_example", features))) {
      assert.deepEqual(findings(source), [], id);
      assert.ok(source.split("\n").every(line => line.length <= 255));
    }
    const pack = context(id);
    assert.ok(pack.tokens > 0 && pack.tokens < 5000);
    assert.equal(pack.tokens, countTokens(pack.content));
  }
  assert.throws(() => context("hello", "zcl_test", 5), /Context needs/);
  assert.ok(!context("hello").rules.includes("DELETE_ONE"));
  assert.ok(context("table,crud").rules.includes("DELETE_ONE"));
  assert.deepEqual(generate("ZCL_TEST", "popup,delete,search"), generate("zcl_test", "product-list"));
  assert.throws(() => generate("../a", "hello"));
  assert.throws(() => generate("z".repeat(24), "navigation"));
  for (const feature of ["", "constructor", "table,typo", "form,table"]) assert.throws(() => generate("ztest", feature));
});

test("scaffold emits matching class metadata, rejects collisions before writing and handles mixed case", t => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "app-starter-"));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const args = ["scaffold", "--class", "ZCL_Order", "--features", "navigation", "--out", dir];
  const collision = path.join(dir, "ZCL_ORDER_DETAIL.clas.xml");
  fs.writeFileSync(collision, "keep");
  assert.equal(run(...args).status, 1);
  assert.deepEqual(fs.readdirSync(dir), [path.basename(collision)]);
  assert.equal(fs.readFileSync(collision, "utf8"), "keep");
  fs.unlinkSync(collision);
  const output = run(...args);
  assert.equal(output.status, 0, output.stderr);
  assert.equal(JSON.parse(output.stdout).files.length, 4);
  assert.match(fs.readFileSync(path.join(dir, "zcl_order_detail.clas.xml"), "utf8"), /<CLSNAME>ZCL_ORDER_DETAIL<\/CLSNAME>/);
  assert.equal(run(...args).status, 1);
  assert.equal(run("context", "--features", "form", "--budget", "1").status, 1);
});

test("catalog snippets come from passing starters and use the installed UI5 snapshot", async () => {
  for (const name of await component()) {
    const sample = await component(name);
    assert.ok(sample.snapshot && sample.snippet.includes("`" + name.slice(6) + "`"));
    assert.ok(generate("zcl_example", sample.starter).zcl_example.includes(sample.snippet));
  }
  assert.ok((await component("sap.m.Button")).events.includes("press"));
  await assert.rejects(component("sap.m.constructor"));
});

test("model failure regressions point to the matching rule and a positive example", () => {
  assert.equal(new Set(rules.map(r => r.id)).size, rules.length);
  for (const rule of rules) {
    assert.ok(rule.correct && rule.incorrect && rule.rule && rule.appliesTo.length);
    assert.notEqual(rule.correct, rule.incorrect);
  }
  const advice = context("value-help");
  assert.ok(advice.rules.includes("LOCAL_NAMES"));
  assert.ok(context("table").rules.includes("DATA_TYPE"));
  for (const { features } of golden) {
    for (const source of Object.values(generate("zcl_test", features))) {
      assert.doesNotMatch(source, /DATA\(\w*[A-Z]\w*\)/);
      assert.doesNotMatch(source, /DATA\(\w+\)\s+TYPE\b/i);
    }
  }
  const code = generate("zcl_test", "product-list").zcl_test;
  for (const [from, to, expected] of [
    ["view->ele( `Page`", "root->ele( `Page`", "second-root"],
    ["`${ID}`", "`{ID}`", "event-arg-unresolved"],
    ["`FragmentDefinition` ns = `core`", "`View` ns = `mvc`", "display-root-mismatch"],
    ["xmlns:core", "xmlns:wrong", "undeclared-namespace"],
    ["client->_bind( rows )", "client->_bind_edit( rows )", "obsolete-binder"],
    ["`ColumnListItem`", "`Text`", "invalid-aggregation-child"],
    ["`Products`", "`" + "x".repeat(260) + "`", "source-line-too-long"],
  ]) {
    const finding = findings(code.replace(from, to)).find(f => f.type === expected);
    assert.ok(finding, expected);
    const feedback = diagnostic("example.clas.abap", finding);
    assert.ok(feedback.line && feedback.guidance && feedback.recipe);
    if (expected !== "obsolete-binder") assert.ok(feedback.example);
  }
  const list = generate("zcl_test", "master-detail").zcl_test;
  assert.ok(list.includes("arg = `${ID}`") && !list.includes("{.}"));
  const crud = generate("zcl_test", "table,crud").zcl_test;
  assert.ok(crud.includes("DELETE catalog WHERE id = pending_id."));
  assert.ok(!crud.includes("[native code]"));
});

test("business contracts match class manifests and use closed browser operations", async () => {
  const { recipes, validate } = await import("../../tools/agent/business.mjs");
  assert.equal(Object.keys(recipes).length, 10);
  for (const { features, contract } of Object.values(recipes)) {
    validate(contract);
    const files = generate(contract.classes[0], features);
    assert.deepEqual(Object.keys(files), contract.classes);
    for (const code of Object.values(files)) {
      assert.equal((code.match(/ DEFINITION PUBLIC/g) ?? []).length, 1);
      assert.ok(code.split("\n").every(s => s.length <= 255));
      assert.deepEqual(findings(code), []);
    }
  }
  const c = recipes["calculated-field"].contract;
  assert.deepEqual(JSON.parse(run("recipe", "calculated-field").stdout), c);
  assert.throws(() => validate({ ...c, classes: ["../x"] }));
  assert.throws(() => validate({ ...c, steps: [["evaluate", "anything"]] }));
  assert.throws(() => validate({ ...c, steps: [["row", -1, "X"]] }));
  assert.throws(() => validate({ ...c, steps: [["fill", "'X", "Y"]] }));
  const combined = generate("zcl_combo", "search,sort,multiselect,undo,crud").zcl_combo;
  assert.match(combined, /sync_selection\( \)\./);
  assert.deepEqual(findings(combined), []);
});
