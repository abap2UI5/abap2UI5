#!/usr/bin/env node
/*
 * rename-frontend.mjs - the UI5 identity of a renamed installation: its
 * generated frontend (src/01/03) regenerated under a UI5 namespace of its
 * own.
 *
 *   node .github/scripts/rename-frontend.mjs <name> <renamed src folder>
 *
 * <name> is what build-rename takes (zmyui5, /ca2ui5/), the folder a tree
 * the abaplint rename has written (.github/abaplint/output/src,
 * tools/out/cloud-renamed/src).
 *
 * `abaplint --rename` renames the classes of src/01/03 and leaves their
 * texts as they are: the frontend bundle of a renamed installation was the
 * original's, z2ui5/core/*, z2ui5.Component, sap.app.id z2ui5. On one page
 * with an installation of another version - a Fiori launchpad session -
 * the UI5 loader holds ONE module per name, so the second installation ran
 * on the first one's frontend. This regenerates the package from
 * bundle/webapp and app_source/webapp with the namespace
 * tools/app2abap/ui5-namespace.js derives from <name> (zmyui5 -> zmyui5,
 * /ca2ui5/ -> nsca2ui5, /z2ui5/ -> nsz2ui5) and the class names under the renamed prefix,
 * through the same generator as `npm run app2abap` (generateFrontend), so
 * the hashes are the renamed texts' own. tools/bsp_rename (--with-namespace)
 * gives the BSP the same namespace (rename-service.mjs).
 *
 * The generated files take the place of the ones abaplint renamed, one for
 * one - a different set of files is refused - and none may name the
 * original's identity afterwards (ORIGINAL_LEFT).
 */
import { existsSync, readFileSync, readdirSync } from "node:fs";
import { createRequire } from "node:module";
import { join } from "node:path";
import { invokedDirectly } from "./lib/invoked-directly.mjs";

const require = createRequire(import.meta.url);
const { generateFrontend } = require("../../tools/app2abap/trans2abap.js");
const { deriveUi5Namespace } = require("../../tools/app2abap/ui5-namespace.js");

// what a renamed installation must not carry any more - the check the
// rename pipeline runs over the generated package and the BSP alike
// (rename-service.mjs imports it). A name counts only where it is not the
// tail of a longer one: abap2UI5's own registered namespace /z2ui5/ is
// renamed to nsz2ui5 (tools/app2abap/ui5-namespace.js), whose
// nsz2ui5/core/ and nsz2ui5.Component hold the original's names as a
// suffix - without the boundary every /z2ui5/ build failed here
// (build-rename on main, 2026-12-16).
export const ORIGINAL_LEFT =
  /(?<![A-Za-z0-9_])(?:z2ui5\.Component|z2ui5\/core\/|z2ui5-display)|"id"\s*:\s*"z2ui5"|"semanticObject"\s*:\s*"z2ui5"/;

// Where a text still has the original's name, for what a rename must not leave
// behind: the index of the first match of `pattern` (global, beginning with
// z2ui5), or -1. A customer name may keep the prefix (z2ui5_v2): its own
// objects begin with z2ui5_ as well and are not the original's.
export function indexOfOriginal(text, name, pattern) {
  for (const { index } of text.matchAll(pattern)) {
    const at = text.slice(index, index + name.length + 1).toLowerCase();
    const own = name.startsWith("z2ui5_") && at.startsWith(name) && !/[a-z0-9]/.test(at.slice(name.length));
    if (!own) return index;
  }
  return -1;
}
/** a file named after the original: z2ui5.wapa.xml, z2ui5_cl_*.clas.abap */
export const ORIGINAL_FILE = /(?<=^|[\\/])z2ui5[ ._]/gi;

export function originalLeftIn(dir) {
  const found = [];
  for (const file of readdirSync(dir, { recursive: true }).map(String)) {
    const path = join(dir, file);
    let text;
    try {
      text = readFileSync(path, "utf8");
    } catch {
      continue; // a folder
    }
    const match = ORIGINAL_LEFT.exec(text);
    if (match) found.push(`${file}: ${match[0]}`);
  }
  return found;
}

const fail = (msg) => {
  console.error(`rename-frontend: ${msg}`);
  process.exit(1);
};

async function main() {
  const name = (process.argv[2] ?? "").toLowerCase();
  const src = process.argv[3];
  const customer = /^[a-z][a-z0-9_]{0,9}$/.test(name) && !name.endsWith("_") && name !== "z2ui5";
  const namespace = /^\/[a-z0-9][a-z0-9_]{0,7}\/$/.test(name);
  if ((!customer && !namespace) || !src) {
    fail("usage: node .github/scripts/rename-frontend.mjs <name> <renamed src folder>   (zmyui5, or /ca2ui5/)");
  }
  const prefix = customer ? `${name}_` : name;
  const ui5Namespace = deriveUi5Namespace(name);
  const target = join(src, "01", "03");
  if (!existsSync(target)) fail(`${target} not found - run the abaplint rename first`);

  const before = readdirSync(target).sort();
  await generateFrontend({ ui5Namespace, classPrefix: prefix, targetDir: target, bspDir: null });
  const after = readdirSync(target).sort();
  if (before.join() !== after.join()) {
    fail(`the regenerated ${target} differs from the renamed one:\n  before ${before.join(", ")}\n  after  ${after.join(", ")}`);
  }
  const left = originalLeftIn(target);
  if (left.length) fail(`still names the original's UI5 identity:\n  ${left.join("\n  ")}`);
  console.log(`rename-frontend: ${target} generated under the UI5 namespace ${ui5Namespace} (classes ${prefix}cl_ui5f_*) - OK`);
}

// CLI only: rename-service.mjs and rename-cloud.mjs import from here
if (invokedDirectly(import.meta.url)) {
  main().catch((e) => fail(e.message));
}
