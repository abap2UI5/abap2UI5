// Gate: every object name outside the public API and the frozen package carries
// the `ui5` segment - `z2ui5_cl_ui5_*` / `z2ui5_if_ui5_*` for the engine,
// `z2ui5_cl_ui5f_*` for the generated frontend artefacts in src/01/03.
//
// Why this exists as a gate and not as prose: abaplint's `object_naming` rule
// only checks the `^Z2UI5_C(L|X)` / `^Z2UI5_IF` prefix, so a new
// `z2ui5_cl_foo_bar` under src/01 passes every lint we run. Two segments had
// already drifted before this gate existed - the embedded frontend artefacts sat
// under `z2ui5_cl_app_*`, colliding with the real ABAP apps in src/02, and the
// engine under `z2ui5_cl_core_*`. Renaming those cost two sweeps over ~140
// files; catching the next one costs a failed PR.
//
// Not covered on purpose:
//   src/02  - the public API is a stable contract (AGENTS.md rule 5), its names
//             cannot be changed to satisfy a convention
//   src/99  - frozen production code (rule 1); it ships as-is until the
//             removal plan retires it
//
// src/00/01 (ajson) and src/00/02 (S-RTTI) are judged like everything else
// since 2026-11-28: .github/scripts/vendor-mirror.mjs renames every object it
// vendors to a name on the ui5 segment (z2ui5_cl_ui5_ajs), so the copy is
// not reverted to a foreign name on the next run. They were exempt while the
// copy was taken from the mirrors as it was and their interfaces sat in the
// signature of z2ui5_if_client~_bind.

import { fileURLToPath } from "url";
import { readFileSync } from "fs";
import { join } from "path";
import { walk, baseName, dirName } from "./lib/walk.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));

// directories whose names this gate does not judge, with the reason shown on a
// finding so the exemption is never a silent hole
const EXEMPT = [
  ["src/02", "public API - a stable contract, see AGENTS.md rule 5"],
  ["src/99", "frozen package - ships as-is until the removal plan retires it"],
];

// Nothing is pending: every layer outside EXEMPT is on the ui5 segment. If a
// rename ever has to wait on something, list it here with the blocker rather
// than adding the directory to EXEMPT - an exemption is permanent, this is not.
const PENDING = [];

// DDIC tables carry no layer segment (z2ui5_t_01): renaming one is a
// data migration in every installed system, not a rename. Judged by prefix only.
const TABLE = /^z2ui5_t_[0-9]+$/;

const OBJECT = /\.(clas|intf|tabl)\.xml$/;
const WANTED = /^z2ui5_(cl|cx|if)_ui5f?_/;

// abapGit derives the object name from the file name, so the file name IS
// the object name - which is why this reads the tree rather than any XML.
const OBJECTS = [...walk(ROOT, "src"), ...walk(ROOT, "cloud/src")]
  .filter(rel => OBJECT.test(baseName(rel)))
  .map(rel => ({ dir: dirName(rel), name: baseName(rel).replace(OBJECT, "") }));

const skipped = [...EXEMPT, ...PENDING];
const inSkipped = (dir) => skipped.some(([p]) => dir === p || dir.startsWith(`${p}/`));

const findings = [];
for (const { dir, name } of OBJECTS) {
  if (inSkipped(dir)) continue;
  if (TABLE.test(name)) continue;
  if (WANTED.test(name)) continue;
  findings.push({ dir, name });
}

// The second rule of this gate: a global class of the framework is open.
// No FINAL, and nothing in its PRIVATE SECTION - what is internal is
// PROTECTED, so an installation can subclass any class and reach every
// member (maintainer's decision, AGENTS.md "Coding Style"). The empty
// PRIVATE SECTION stays, the house style keeps all three sections. Not for
// the vendored copies (src/00/01, src/00/02 - rule 1), and not for local
// classes: test classes stay FINAL with their own private sections.
const VENDORED = ["src/00/01", "src/00/02"];
const closed = [];
for (const rel of [...walk(ROOT, "src"), ...walk(ROOT, "cloud/src")]) {
  if (!/\.clas\.abap$/.test(rel)) continue;
  if (VENDORED.some((v) => rel.startsWith(`${v}/`))) continue;
  const text = readFileSync(join(ROOT, rel), "utf8");
  const head = /^\s*CLASS\s+\w+\s+DEFINITION\b[\s\S]*?\./im.exec(text);
  if (!head) { closed.push(`${rel}: no CLASS ... DEFINITION statement found`); continue; }
  if (/\bFINAL\b/i.test(head[0].replace(/"[^\n]*/g, ""))) closed.push(`${rel}: FINAL`);
  const end = text.indexOf("\nENDCLASS.", head.index);
  const at = text.indexOf("PRIVATE SECTION.", head.index);
  if (at === -1 || at > end) { closed.push(`${rel}: no PRIVATE SECTION - the house style keeps all three`); continue; }
  const priv = text.slice(at + "PRIVATE SECTION.".length, end);
  const members = priv.split("\n").filter((l) => l.trim() && !/^\s*["*]/.test(l));
  if (members.length > 0) closed.push(`${rel}: PRIVATE SECTION not empty (${members[0].trim()})`);
}
if (closed.length > 0) {
  console.log("A global class of the framework is open - no FINAL, nothing private (use PROTECTED):");
  console.log("");
  for (const c of closed) console.log(`  ${c}`);
  console.log("");
  console.log("A generated class under src/01/03 is fixed in tools/app2abap/trans2abap.js.");
  process.exit(1);
}

if (findings.length > 0) {
  console.log("Object names outside the public API must carry the `ui5` segment:");
  console.log("");
  for (const f of findings) {
    console.log(`  ${f.dir}/${f.name}`);
  }
  console.log("");
  console.log("Expected z2ui5_cl_ui5_* / z2ui5_cx_ui5_* / z2ui5_if_ui5_* (engine and");
  console.log("internal layers), or z2ui5_cl_ui5f_* for a generated frontend artefact");
  console.log("under src/01/03 - those names come from CLASSES in");
  console.log("tools/app2abap/trans2abap.js, not from this file.");
  console.log("");
  console.log("Exempt by design:");
  for (const [prefix, why] of EXEMPT) console.log(`  ${prefix.padEnd(10)} ${why}`);
  if (PENDING.length > 0) {
    console.log("Scheduled, not exempt:");
    for (const [prefix, why] of PENDING) console.log(`  ${prefix.padEnd(10)} ${why}`);
  }
  process.exit(1);
}

const checked = OBJECTS.filter(({ dir }) => !inSkipped(dir)).length;
const pending = PENDING.length > 0 ? `, ${PENDING.map(([p]) => p).join(" + ")} still scheduled` : "";
console.log(`object-naming: ${checked} object(s) checked, all on the ui5 segment, every global class open - OK${pending}`);
