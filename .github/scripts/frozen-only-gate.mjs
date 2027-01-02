#!/usr/bin/env node
/*
 * Gate: every public method of z2ui5_cl_ui5_util_context and of
 * z2ui5_cl_ui5_util_http has a caller in src/00 - src/02.
 *
 * `z2ui5_cl_ui5_util_context` is the single door to every system and platform
 * call (AGENTS.md, "Utilities"), a vendored copy trimmed to what this
 * repository uses - and the abap-util sync harvests it back into the catalog.
 * A public method nothing calls is either a leftover (`xml_srtti_stringify`,
 * 2026-09-25: a test fixture writer left in the class) or a utility kept for
 * somebody else's code, and this class is neither a test helper nor a library
 * for other repositories.
 *
 * Until 2026-11-28 there was a second kind: symbols marked `FROZEN-ONLY`,
 * kept without a caller for the legacy classes of the extension repository
 * (z2ui5_cl_xml_view, the popups), and this gate proved that nothing live
 * called a marked one. Those classes call z2ui5_cl_util of their own
 * repository now, the marked symbols are gone, and so is that half of the
 * gate; the file and the npm script keep their name.
 *
 * A live caller is `<class>=>name` in the code half of a line of another
 * non-test file in scope, or a bare `name` inside another method body of the
 * class itself. A test class is coverage, not a caller. Without one: remove
 * the method, or move it into the test class that uses it.
 *
 * z2ui5_cl_ui5_util_http is the second class since its outbound half
 * (client_create, client_call, client_request - abap2UI5/abap2UI5#3202) was
 * removed for having no caller in the core: the copy is trimmed to the server
 * half, and a method nothing here calls must not come back with a sync. Its
 * methods are instance methods, so a caller there is `->name(` as well - a
 * looser reading, any object's method of that name counts. `kept` names the
 * methods that stay without a caller in the core, each with its decision.
 *
 * Run: node .github/scripts/frozen-only-gate.mjs   (npm run check:frozen-only)
 */
import { fileURLToPath } from "url";
import { readFileSync } from "node:fs";
import { basename } from "node:path";
import { walk } from "./lib/walk.mjs";
import { stripNoise } from "./lib/abap-statements.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const SCOPE = [/^src\/00\//, /^src\/01\//, /^src\/02\//];
const OWNERS = [
  { file: "src/00/03/z2ui5_cl_ui5_util_context.clas.abap", instance: false, kept: {} },
  {
    file: "src/00/03/z2ui5_cl_ui5_util_http.clas.abap",
    instance: true,
    kept: {
      get_query: "the raw query for the connector addons, which read their requests through this class (maintainer decision 2026-09-30, docs/agents/decisions.md)",
    },
  },
];

const files = walk(ROOT, "src")
  .filter((f) => f.endsWith(".abap"))
  .filter((f) => SCOPE.some((re) => re.test(f)))
  .sort();

const isTestClass = (f) => f.endsWith(".testclasses.abap");
const SETUP_METHOD = "class_constructor";

const sources = new Map();
for (const file of files) sources.set(file, readFileSync(ROOT + file, "utf8"));

for (const { file } of OWNERS) {
  if (!sources.has(file)) {
    console.error(`frozen-only: ${file} not found - the gate guards nothing`);
    process.exit(1);
  }
}

/* Code only: a name inside a comment or a string literal is not a call.
 *
 * The line scan itself is the statement lexer's - this gate carried its own,
 * and that one knew `'` and backtick and not `|`, so a `"` inside a string
 * template ended the scan and a call on the rest of the line was invisible.
 * The full-line comment stays here: what counts as one is this gate's own
 * looser reading (any indentation, not only column 1). */
const codeOf = (line) => (/^\s*[*]/.test(line) ? "" : stripNoise(line));

/* Self-test: the line scan, on the four shapes that decide whether a name is
 * a CALL or text, before a single source file is read. A scan that sees a call where there is
 * text would count a comment as a caller and keep a dead method alive; one
 * that misses a call (the `|...|` gap: a `"` inside a template ended the
 * scan) would report a live method as dead.
 * `true` means "the name is in the code half of the line". */
const SELF_TEST = [
  ["a call after a template that carries a quote",
    'IF lv_msg = |say "hi"| AND zcl_x=>frozen_sym( ) = abap_true.', true],
  ["an embedded expression inside a template is still code",
    "lv_msg = |{ zcl_x=>frozen_sym( ) }|.", true],
  ["the same name as TEXT inside a template is not a call",
    "lv_msg = |see zcl_x=>frozen_sym( ) in the docs|.", false],
  ["...nor in a quoted literal", "lv_msg = 'zcl_x=>frozen_sym( )'.", false],
  ["...nor in a trailing comment", 'lv = 1. " zcl_x=>frozen_sym( )', false],
  ["...nor in a full-line comment", "* zcl_x=>frozen_sym( )", false],
];

for (const [name, line, expected] of SELF_TEST) {
  const got = codeOf(line).includes("frozen_sym");
  if (got !== expected) {
    console.error(`frozen-only: the gate's own self-test failed - "${name}"`);
    console.error(`  ${line}`);
    console.error(`  expected the name ${expected ? "in" : "out of"} the code, got the opposite`);
    console.error("");
    console.error("The line scan changed - fix it before trusting a result of this gate.");
    process.exit(1);
  }
}

// a trailing comment after the period is still the same statement
const METHOD_START = /^\s*METHOD\s+([a-z_0-9~]+)\s*\.\s*(?:".*)?$/i;

const orphans = [];
const counted = [];

for (const { file: OWNER, instance, kept } of OWNERS) {
  const cls = basename(OWNER).replace(/\.clas\..*$/, "");
  const lines = sources.get(OWNER).split("\n");

  // the PUBLIC SECTION of the definition part, method declarations only
  const publicMethods = [];
  let section = null;
  for (let i = 0; i < lines.length; i++) {
    const line = lines[i];
    if (/^\s*PUBLIC SECTION\b/i.test(line)) section = "public";
    else if (/^\s*(PROTECTED|PRIVATE) SECTION\b/i.test(line)) section = "other";
    else if (/^\s*ENDCLASS\b/i.test(line)) break;
    const m = /^\s*(?:CLASS-METHODS|METHODS)\s+([a-z_0-9]+)/i.exec(line);
    if (m && section === "public") publicMethods.push({ name: m[1].toLowerCase(), line: i + 1 });
  }
  counted.push(`${publicMethods.length} of ${cls}`);

  // an exception that names no method is a leftover of a removal
  for (const name of Object.keys(kept)) {
    if (!publicMethods.some((m) => m.name === name)) {
      console.error(`frozen-only: the kept method \`${cls}=>${name}\` is not a public method of the class - remove the entry`);
      process.exit(1);
    }
  }

  for (const method of publicMethods) {
    if (method.name === "constructor" || method.name === SETUP_METHOD) continue;
    if (kept[method.name]) continue;
    const bare = new RegExp(`\\b${method.name}\\b`, "i");
    const qualified = new RegExp(
      instance ? `(?:\\b${cls}=>|->)${method.name}\\b` : `\\b${cls}=>${method.name}\\b`, "i");
    let live = false;

    for (const other of files) {
      if (live) break;
      if (isTestClass(other)) continue;
      const own = other === OWNER;
      let inMethod = null;
      for (const raw of sources.get(other).split("\n")) {
        const start = METHOD_START.exec(raw);
        if (start) inMethod = start[1].toLowerCase();
        else if (/^\s*ENDMETHOD\b/i.test(raw)) inMethod = null;
        const code = codeOf(raw);
        if (!code) continue;
        if (own) {
          // a body of another method of the class
          if (!inMethod || start || inMethod === method.name) continue;
          if (bare.test(code)) { live = true; break; }
        } else if (qualified.test(code)) {
          live = true;
          break;
        }
      }
    }

    if (!live) orphans.push({ file: OWNER, cls, line: method.line, name: method.name });
  }
}

console.log(
  `frozen-only: ${counted.join(" and ")} public method(s), ${files.length} file(s) in `
  + `src/00 - src/02 checked, ${SELF_TEST.length} self-test case(s) passed`,
);

if (orphans.length === 0) {
  console.log("every public method has a live caller - OK");
  process.exit(0);
}

console.error(`\n${orphans.length} public method(s) without a live caller:`);
for (const o of orphans) console.error(`  ${o.file}:${o.line}: \`${o.cls}=>${o.name}\``);
console.error(
  "\nA public method of the two utility classes is part of the framework's utility"
  + "\nsurface - then something in src/00 - src/02 calls it. Remove it, or move it"
  + "\ninto the test class that uses it (the abap-util sync harvests the context"
  + "\nclass into a catalog). The legacy classes of the extension repository call"
  + "\nz2ui5_cl_util there, not these classes.",
);
process.exit(1);
