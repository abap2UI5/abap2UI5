import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const cli = fileURLToPath(new URL("../../tools/agent.mjs", import.meta.url));
function lookup(...args) {
  const result = spawnSync(process.execPath, [cli, ...args], { encoding: "utf8" });
  assert.equal(result.status, 0, result.stderr);
  return result.stdout;
}

assert.equal(lookup(), lookup("--help"));
assert.match(lookup("guide"), /^2\. /m);
const template = lookup("guide", "2");
assert.match(template, /METHOD z2ui5_if_app~main\./);
assert.doesNotMatch(template, /^## 3\./m);
assert.match(lookup("api"), /^_bind$/m);
const binding = lookup("api", "_BIND");
assert.match(binding, /^_bind\(/m);
assert.doesNotMatch(binding, /^### `_bind_path`/m);
for (const args of [["api", "missing"], ["guide", "0"], ["bad"], ["guide", "2", "3"]]) {
  const result = spawnSync(process.execPath, [cli, ...args], { encoding: "utf8" });
  assert.equal(result.status, 1);
  assert.equal(result.stdout, "");
  assert.match(result.stderr, /node tools\/agent.mjs/);
}
// the LAST method of the list ends where the next section starts: what
// follows the methods (obsolete names, constants) is not part of its entry
const last = lookup("api").trim().split("\n").at(-1);
const lastEntry = lookup("api", last);
assert.match(lastEntry, new RegExp("^### `" + last + "`"));
assert.doesNotMatch(lastEntry, /^## /m);

console.log("Agent lookup OK");
