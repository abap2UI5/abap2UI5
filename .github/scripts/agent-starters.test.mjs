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
  const sidecar = fs.readFileSync(path.join(dir, "zcl_order_detail.clas.xml"), "utf8");
  assert.match(sidecar, /<CLSNAME>ZCL_ORDER_DETAIL<\/CLSNAME>/);
  // the byte order mark abapGit writes, and abaplint's xml_bom asks for
  assert.ok(sidecar.startsWith("\uFEFF<?xml "));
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

test("compile validates JSON before writing and protects all output files", async t => {
  const { compile } = await import("../../tools/agent/declarative.mjs");
  const spec = { classes: ["zcl_draft", "zcl_second"], kind: "table",
    columns: ["Label"], rows: [["A"], ["A"]], link: 0 };
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "app-json-test-"));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  const input = path.join(dir, "app.json");
  const dest = path.join(dir, "src");
  fs.writeFileSync(input, JSON.stringify(spec));
  assert.deepEqual(JSON.parse(run("compile", input, "--check").stdout).classes, spec.classes);
  assert.equal(fs.existsSync(dest), false);
  fs.mkdirSync(dest);
  const conflict = path.join(dest, "ZCL_SECOND.clas.xml");
  fs.writeFileSync(conflict, "preserve");
  const write = () => run("compile", input, "--out", dest);
  assert.equal(write().status, 2);
  assert.deepEqual(fs.readdirSync(dest), [path.basename(conflict)]);
  fs.unlinkSync(conflict);
  const result = write();
  assert.equal(result.status, 0, result.stderr);
  assert.equal(JSON.parse(result.stdout).files.length, 4);
  const main = fs.readFileSync(path.join(dest, "zcl_draft.clas.abap"), "utf8");
  assert.equal(main, compile(spec).zcl_draft);
  assert.match(main, /id = `1`/);
  assert.match(main, /id = `2`/);
  assert.match(main, /arg = `\$\{ID\}`/);
  assert.equal(write().status, 2);
  for (const bad of [{ rows: [["A", "B"]] }, { visible: [0, 0] }, { search: -1 }, { link: 1 },
    { rows: [["`. ENDCLASS."]] }, { title: "Hi\nENDCLASS." }, { classes: ["../z"] },
    { classes: ["zcl_a", "zcl_a"] }, { kind: "constructor" }, { extra: true }, { undo: true }]) {
    assert.throws(() => compile({ ...spec, ...bad }));
  }
});

test("declarative specs keep values separate from ABAP identifiers and expressions", async () => {
  const { compile } = await import("../../tools/agent/declarative.mjs");
  const form = { classes: ["zcl_sample"], kind: "form", fields: { client: "input" },
    button: "Submit", required: ["client"], toast: "Hi {client}" };
  const code = compile(form).zcl_sample;
  assert.match(code, /DATA field0 TYPE string/);
  assert.match(code, /`Hi ` && field0/);
  assert.throws(() => compile({ ...form, toast: "{unknown}" }));
  assert.throws(() => compile({ ...form, toast: "{client->get( )}" }));
  assert.throws(() => compile({ ...form, email: "missing" }));
  const table = { classes: form.classes, kind: "table", columns: ["Name", "Stock"],
    rows: [["A", 3]], quantity: 1, toast: "Sum {total}" };
  assert.throws(() => compile({ ...table, rows: [["A", "3"]] }));
  assert.throws(() => compile({ ...table, quantity: 0, link: 0 }));
  assert.match(compile(table).zcl_sample, /stored->c1 = shown-c1/);
  const prices = { ...table, columns: ["Item", "Price"], rows: [["Pen", 10], ["Ink", 9]], sort: 1 };
  delete prices.quantity;
  delete prices.toast;
  assert.match(compile(prices).zcl_sample, /rank = 9\n[\s\S]*SORT rows STABLE BY rank\./);
  assert.match(compile({ ...prices, rows: [["Pen", 10], ["Ink", "n/a"]] }).zcl_sample, /SORT rows STABLE BY c1\./);
  const toggle = compile({ classes: form.classes, kind: "table", columns: ["Stage"],
    rows: [["New"]], toggle: [0, "New", "Old", "Advance", "Remaining "] }).zcl_sample;
  assert.match(toggle, /WHERE id = key/);
  assert.match(toggle, /caption = `Remaining `/);
});

test("repair is opt-in, atomic and idempotent", async () => {
  const { checkContract } = await import("../../tools/agent/contract.mjs");
  const input = { kind: "form", classes: "ZCL_EXAMPLE", fields: { name: "input" },
    required: "name", errorButton: "Close", button: "Save", toast: "Saved {name}" };
  const original = structuredClone(input);
  assert.throws(() => checkContract(input), e => e.issue.field === "classes");
  const { spec, changes, files } = checkContract(input, { repair: true });
  assert.deepEqual(input, original);
  assert.deepEqual(spec.classes, ["zcl_example"]);
  assert.deepEqual(spec.required, ["name"]);
  assert.ok(!Object.hasOwn(spec, "errorButton"));
  assert.ok(changes.length);
  assert.deepEqual(checkContract(spec, { repair: true }), { spec, changes: [], files });
  assert.throws(() => checkContract({ ...input, errorButton: "Retry" }, { repair: true }),
    e => e.issue.field === "errorButton" && e.issue.hint.includes("Allowed keys"));
  assert.throws(() => checkContract({ ...input, unknown: true }, { repair: true }));
  assert.throws(() => checkContract({ ...input, classes: "../APP" }, { repair: true }));
});

test("repair preserves table data and refuses ambiguous navigation", async () => {
  const { checkContract } = await import("../../tools/agent/contract.mjs");
  const fix = input => checkContract(input, { repair: true });
  const table = { kind: "table", classes: ["zcl_items"], columns: ["Item", "Selected"],
    rows: [["A", false], ["B", false]], pick: "0" };
  const { spec } = fix(table);
  assert.deepEqual(spec, { ...table, columns: ["Item"], rows: [["A"], ["B"]], pick: 0 });
  assert.throws(() => fix({ ...table, rows: [["A", true]] }));
  assert.throws(() => fix({ ...table, sort: 1 }));
  assert.throws(() => fix({ ...table, columns: ["Item", "Stock"] }));
  const nav = { kind: "navigate", classes: ["zcl_home", "zcl_detail"], id: "ref", next: "Show" };
  assert.deepEqual(fix(nav).spec.next, ["Show"]);
  assert.throws(() => fix({ ...nav, next: ["A", "B"] }), e => e.issue.hint.includes("table"));
  assert.throws(() => fix({ ...nav, classes: ["ZCL_HOME", "zcl_home"] }));
});

test("CLI exposes corrected JSON and never emits partial classes", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "app-contract-"));
  try {
    const file = path.join(dir, "app.json"), out = path.join(dir, "src");
    const input = JSON.stringify({ classes: "ZCL_APP", kind: "counter", initial: 1, increment: "+", reset: "Reset" });
    fs.writeFileSync(file, input);
    assert.equal(run("compile", file, "--check").status, 2);
    const ok = run("compile", file, "--repair", "--check");
    assert.equal(ok.status, 0, ok.stderr);
    assert.deepEqual(JSON.parse(ok.stdout).spec.classes, ["zcl_app"]);
    assert.equal(fs.readFileSync(file, "utf8"), input);
    fs.writeFileSync(file, input.replace("increment", "action"));
    const fail = run("compile", file, "--repair", "--out", out);
    assert.equal(fail.status, 2);
    assert.equal(JSON.parse(fail.stderr).issue.field, "action");
    assert.ok(!fs.existsSync(out));
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
});

test("semantic checks compare behavior, retain evidence and reject unsupported prompts", async () => {
  const { checkContract } = await import("../../tools/agent/contract.mjs");
  const spec = { classes: ["zcl_a", "zcl_b", "zcl_c"], kind: "navigate", id: "sku", next: ["Show", "Log"] };
  const prompt = "Use an Input ID sku and a Show button. Details has buttons Log and Back.";
  const run = (input, requirements) => checkContract(input, { requirements });
  assert.deepEqual(run(spec, prompt).files, checkContract(spec).files);
  assert.throws(() => run({ ...spec, next: ["Log", "Back"] }, prompt),
    e => e.issue.failures[0].field === "next" && e.issue.failures[0].expected[0] === "Show");
  assert.throws(() => run(spec, "Make each product clickable."),
    e => e.issue.failures.some(f => f.field === "link" && f.evidence.includes("clickable")));
  assert.throws(() => run(spec, "Use a pleasant layout."), e => e.issue.field === "requirements");
  assert.throws(() => run(spec, {}), e => e.issue.field === "requirements");
  assert.throws(() => run(spec, "Do not add a SearchField."), e => e.issue.field === "requirements");
});

test("computed captions, ordered data, localized row counts and legacy wording", async () => {
  const { checkRequirements } = await import("../../tools/agent/requirements.mjs");
  const sum = { kind: "sum", terms: { pens: [2, 4], pads: [3, 5] }, prefix: "Due " };
  assert.equal(checkRequirements(sum, "Show Text 'Due 23'.").mode, "partial");
  assert.throws(() => checkRequirements(sum, "Show Text 'Due 24'."), e => e.issue.failures[0].actual === "Due 23");
  assert.equal(checkRequirements(sum, { terms: { pens: [2, 4] } }).mode, "explicit");
  assert.throws(() => checkRequirements(sum, { terms: { pens: [4, 2] } }));
  const table = { kind: "table", rows: [["A"], ["B"]], search: 0 };
  checkRequirements(table, "Tabelle mit Suchfeld und mindestens 2 Zeilen.");
  assert.throws(() => checkRequirements(table, "Exactly three rows."), e => e.issue.field === "rows.length");
  assert.throws(() => checkRequirements(table, { rows: [["B"], ["A"]] }));
  const prompt = "Preserve toast wording.\nCLASS zcl_old DEFINITION.\nclient->message_toast_display( |Done - { total } kg| ).";
  checkRequirements({ toast: "Done - {total} kg" }, prompt);
  assert.throws(() => checkRequirements({ toast: "Done {total} kg" }, prompt), e => e.issue.field === "toast");
});

test("CLI checks requirements before writing and reports all mismatches", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "app-semantic-"));
  try {
    const file = path.join(dir, "app.json"), expected = path.join(dir, "expected.json");
    const prompt = path.join(dir, "request.txt"), out = path.join(dir, "src");
    fs.writeFileSync(file, JSON.stringify({ classes: "ZCL_SAVE", kind: "form", fields: { item: "input", code: "input" },
      button: "Store", toast: "Saved {code}" }));
    fs.writeFileSync(expected, JSON.stringify({ button: "Store", fields: { item: "input" } }));
    const ok = run("compile", file, "--repair", "--requirements", expected, "--check");
    assert.equal(ok.status, 0, ok.stderr);
    assert.equal(JSON.parse(ok.stdout).requirements.checks.length, 2);
    fs.writeFileSync(prompt, 'Use a button "Save". Show toast "Saved <item>".');
    const fail = run("compile", file, "--repair", "--requirements", prompt, "--out", out);
    assert.equal(fail.status, 2);
    assert.deepEqual(JSON.parse(fail.stderr).issue.failures.map(f => f.field), ["button", "toast"]);
    assert.ok(!fs.existsSync(out));
  } finally { fs.rmSync(dir, { recursive: true, force: true }); }
});

test("repair parses signed decimal quantities only, with cell paths and no input mutation", async () => {
  const { checkContract } = await import("../../tools/agent/contract.mjs");
  const input = { kind: "table", classes: ["zcl_stock"], columns: ["SKU", "Count", "Bin"],
    quantity: "1", toast: "Units {total}", rows: [
      ["0010", "007", "03"], ["-12", "-1000000", "+5"], ["1e2", "+1000000", "7"],
      ["010", 4, "0"], ["020", "-0", "22"],
    ] };
  const expected = [["0010", 7, "03"], ["-12", -1000000, "+5"], ["1e2", 1000000, "7"],
    ["010", 4, "0"], ["020", 0, "22"]];
  const original = structuredClone(input);
  assert.throws(() => checkContract({ ...input, quantity: 1 }), /rows/);
  const { spec, changes, files } = checkContract(input, { repair: true, requirements: { rows: expected } });
  assert.deepEqual(input, original);
  assert.deepEqual(spec.rows, expected);
  assert.deepEqual(changes.map(c => c.field), ["quantity", "rows[0][1]", "rows[1][1]", "rows[2][1]", "rows[4][1]"]);
  assert.deepEqual(checkContract(spec, { repair: true }), { spec, files, changes: [] });
  assert.deepEqual(files, checkContract({ ...input, quantity: 1, rows: expected }).files);
  const plain = { ...input };
  delete plain.quantity;
  delete plain.toast;
  assert.deepEqual(checkContract(plain, { repair: true }).spec, plain);
});

test("the quantity column takes no search and no pick", async () => {
  // an integer in the generated class: `NS query` and `&&` want text
  const { checkContract } = await import("../../tools/agent/contract.mjs");
  const table = { kind: "table", classes: ["zcl_q"], columns: ["Item", "Qty"],
    rows: [["Ink", 2], ["Pad", 3]], quantity: 1, toast: "Units {total}" };
  assert.ok(checkContract({ ...table, search: 0, pick: 0 }).spec);
  assert.throws(() => checkContract({ ...table, search: 1 }), /quantity/);
  assert.throws(() => checkContract({ ...table, pick: 1 }), /quantity/);
});

test("quantity repair composes with selection cleanup and rejects ambiguous or invalid rows atomically", async () => {
  const { checkContract } = await import("../../tools/agent/contract.mjs");
  const table = { kind: "table", classes: ["zcl_cart"], columns: ["Units", "Code", "Selected"],
    quantity: 0, pick: 1, toast: "{total} units", rows: [["0", "009", false]] };
  const fix = input => checkContract(input, { repair: true });
  assert.deepEqual(fix(table).spec.rows, [[0, "009"]]);
  for (const value of ["", " ", " 12", "12 ", "1.0", "1,000", "1e2", "0x10", "1_2", "+", "--1",
    "4\n", "1000001", "-1000001", "9".repeat(400), null, false, {}, []]) {
    const input = { ...table, rows: [...table.rows, [value, "008", false]] };
    assert.throws(() => fix(input), /rows/);
    assert.equal(input.rows[0][0], "0");
  }
  assert.throws(() => fix({ ...table, rows: [null] }));
  assert.throws(() => fix({ ...table, quantity: 3 }));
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
