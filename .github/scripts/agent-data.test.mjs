import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { mkdtempSync, rmSync, writeFileSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const root = new URL("../../", import.meta.url);
const cli = fileURLToPath(new URL("tools/agent-data.mjs", root));
const read = file => readFileSync(new URL(file, root), "utf8");

function query(...args) {
  const result = spawnSync(process.execPath, [cli, ...args], { encoding: "utf8" });
  assert.equal(result.status, 0, result.stderr);
  return JSON.parse(result.stdout);
}

const api = query("api");
const contract = JSON.parse(read(".github/api-snapshot.json"));
for (const object of ["z2ui5_if_app", "z2ui5_if_client", "z2ui5_cl_ui5_view_builder"]) {
  const methods = Object.keys(contract).filter(k => k.startsWith(object + ".") && /#(class-)?methods:/.test(k));
  assert.deepEqual(Object.keys(api[object]).sort(), methods.map(k => k.split(":")[1]).sort());
}
assert.equal(query("api", "builder.factory").static, true);
assert.equal(query("api", "_EVENT").preferred, "val");
assert.equal(query("api", "cs_device-browser-chrome").value, "cr");
assert.equal(api.z2ui5_if_client._bind.parameters.find(p => p.name === "path").default, "abap_false");
const box = query("api", "message_box_display");
const description = key => box.parameters.find(p => p.name === key).description;
assert.match(description("onclose"), /BACKEND event name.*get_event_arg/);
assert.doesNotMatch(description("onclose"), /@parameter|CANCEL.*OK/);
assert.match(description("actions"), /OK.*CANCEL.*confirm/);
const input = query("control", "sap.m.Input");
assert.equal(input.properties.value.owner, "sap.m.InputBase");
assert.equal(input.properties.valueHelpIconSrc.since, "1.84.0");
assert.ok(input.events.change);

const fixture = "node/srv/zcl_tst_row_actions.clas.abap";
assert.deepEqual(query("lint", fileURLToPath(new URL(fixture, root))), []);
const dir = mkdtempSync(join(tmpdir(), "agent-check-"));
try {
  const file = join(dir, "broken.clas.abap");
  writeFileSync(file, read(fixture).replace("arg = `${ID}`", "arg = `{ID}`"));
  const unresolved = query("lint", file).find(f => f.rule === "event-arg-unresolved");
  assert.equal(unresolved.file, file);
  assert.ok(unresolved.line > 0);
  assert.match(unresolved.example, /\$\{ID\}/);
} finally {
  rmSync(dir, { recursive: true, force: true });
}

const recipes = query("recipe");
for (const { id } of recipes) {
  const recipe = query("recipe", id);
  const sources = query("source", id);
  assert.ok(recipe.goal && recipe.steps.length && recipe.expect);
  assert.deepEqual(sources.map(s => s.path), recipe.sources);
  assert.ok(read(recipe.spec).toLowerCase().includes(recipe.sources[0].split("/").pop().split(".")[0]));
  for (const { path, abap } of sources) {
    assert.equal(abap, read(path));
    assert.match(abap, /METHOD z2ui5_if_app~main\./i);
  }
  for (const name of recipe.methods) {
    assert.ok(Object.hasOwn(api.z2ui5_if_client, name), name);
    assert.ok(sources.some(s => s.abap.includes("client->" + name + "(")), id + ": " + name);
  }
}

for (const [name, example] of Object.entries(JSON.parse(read("docs/agents/migration-rules.json")))) {
  const rule = query("migrate", name);
  assert.deepEqual(rule.example, example);
  assert.ok(recipes.some(r => r.id === example.recipe));
  if (example.method) assert.equal(rule.target.name, example.method);
}
assert.equal(query("migrate", "_BIND_EDIT").status, "removed");
assert.equal(query("migrate", "_bind.custom_mapper").of, "_bind");
assert.equal(query("migrate", "z2ui5_cl_pop_bal").name, "z2ui5_cl_pop_bal");
assert.equal(query("migrate", "z2ui5_cl_util_api_demo").name, "z2ui5_cl_util_api*");

for (const args of [["lint", "package.json"], ["api", "constructor"], ["source", "../"], ["recipe", "unknown"],
  ["migrate", "unknown"], ["control", "sap.m.Unknown"], ["api", "get", "extra"]]) {
  const result = spawnSync(process.execPath, [cli, ...args], { encoding: "utf8" });
  assert.equal(result.status, 1);
  assert.equal(result.stdout, "");
  assert.ok(JSON.parse(result.stderr).error);
}
console.log("Agent data OK");
