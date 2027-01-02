// Gate: every file under src/ - and under cloud/src/, which the branch `cloud`
// delivers - survives a round trip through a real SAP system via abapGit - it imports, it activates, and re-serializing it produces the
// byte-identical file. Anything else shows up as an activation error or as a
// pull diff on a tree that CI called green.
//
// Why this exists as a gate and not as prose: none of it is visible here.
// abaplint parses ABAP, it does not model abapGit's file format, and its
// `global.files` covers only src/00, src/01, src/02 with `noIssues` on src/00 -
// so src/00 and src/99 get no byte-level check at all bar the one noted under
// BOM below. The transpiler ignores the metadata sidecars entirely. Every rule
// below is a bug that reached main and had to be repaired after somebody
// pulled the repository into a system:
//
//   BOM          8e272492, 54bce5b6 "fix abapgit diffs" - a .clas.xml written
//                without the UTF-8 BOM abapGit emits. Re-serializing puts the
//                BOM back, so the file differs on every pull, forever.
//                Half of this rule is abaplint's since 2.120.32: `xml_bom` is
//                on in abaplint.jsonc, in the standard/cloud/702 target
//                configs (which do reach src/00 and src/99) and among the
//                rules npm run auto_abaplint fixes, where its quick fix
//                inserts the BOM. It reads the ONE
//                XML abapGit writes per object - getXMLFile( ) - and says
//                nothing about the other direction, so `.abap` carrying a BOM
//                stays this script's finding, over every file rather than over
//                the objects abaplint parsed.
//   EOF newline  c7185c38 "fix abapgit diffs" - z2ui5_if_action.intf.xml ended
//                without a final newline. Same permanent diff.
//   class_ctor   The static constructor must be declared in the PUBLIC section
//                (ABAP language rule). abaplint's constructor_visibility_public
//                only looks at the instance `constructor` - a PRIVATE
//                `class_constructor` passes every lint we run and fails on
//                activation. Worked around in z2ui5_cl_ui5_frontend (#2547),
//                see the ct_box_type comment there.
//   linelen      abap2UI5/samples#669 - a merged reorganization carried source
//                lines over 255 characters. ABAP's hard limit; the import dies
//                with "Literals across more than one line are not allowed" and
//                leaves the classes behind as empty stubs. abaplint's
//                line_length rule (length 255, `abaplint.jsonc`) is not
//                reported for the mirrors src/00/01 and src/00/02, so this
//                check stays.
//   apos         abap2UI5/samples 702813e "fix abapgit" - nine .clas.xml files
//                carried a raw apostrophe in <DESCRIPT>. abapGit renders XML
//                through the ABAP iXML writer, which escapes it as &apos;, so
//                every one of them came back changed on the next pull.
//   operands     #3074 - z2ui5_cl_ui5f_bundle, _cc and _devtools came out
//                of tools/app2abap/trans2abap.js with `result = a && b && ...`
//                statements of up to 441 operands, and on a 7.02 system they
//                did not compile; the same limit had already hit the guide
//                class (#2947, "error initializing CLAS scanner", an empty
//                class shell). abaplint parses the statement, the transpiler
//                runs it and abaplint's v702 profile has no rule for it, so
//                every gate was green on all three classes. Measured: 82
//                operands import on 7.02 (z2ui5_cl_ui5_llm_guide), 311 and
//                more do not. The rule counts the `&&` operands of one
//                statement and stops at MAX_CONCAT_OPERANDS, a little over
//                the measured 82; a generator closes the chain at 80 with
//                `result = result && ...`.
//
// The rest (CRLF, tabs, filename case, sidecar pairing, CLSNAME, LANGU,
// WITH_UNIT_TESTS) is the same class of defect and costs nothing to check, so
// it is checked over all of src/ rather than over abaplint's subset.
//
// Deliberately NOT here: trailing whitespace. abaplint's `whitespace_end`
// already owns it for src/01 and src/02, and src/00 (mirrored) and src/99
// (frozen) are excluded from lint on purpose - flagging their historical
// trailing blanks would produce ~100 findings nobody is allowed to fix.

import { fileURLToPath } from "url";
import { readFileSync } from "fs";
import { join } from "path";
import { walk } from "./lib/walk.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));

const findings = [];
const add = (file, rule, message) => findings.push({ file, rule, message });

// ---------------------------------------------------------------- collect

// Not the pages of a BSP (src/03/02, z2ui5.wapa.<page>): a page is neither
// ABAP source nor serializer XML. abapGit stores it in a format of its own -
// every line padded with blanks to 255 characters, no line end after the
// last one, no BOM whatever the page's extension - and the rules below would
// "fix" each of those into a file that differs on every pull. The pages are
// generated by `npm run app2abap` (tools/bsp, lib/page.mjs holds the format),
// which checks them as stored, and check:app2abap holds the committed files
// to that run. The BSP's descriptor, z2ui5.wapa.xml, IS serializer XML and
// stays in.
const BSP_PAGE = /\.wapa\.(?!xml$)/;
const files = [...walk(ROOT, "src"), ...walk(ROOT, "cloud/src")].filter(f => !BSP_PAGE.test(f)).sort();
const dirs = [...new Set(files.map(f => f.slice(0, f.lastIndexOf("/"))))];
// A folder holding nothing but subfolders (src, src/00, src/01, src/03) is a
// package too, and its package.devc.xml is the only file that puts it in
// `dirs` - without these, deleting that file took the folder out of the check
// that would have reported it. Not cloud/src itself: it is laid over src/, and
// the root package comes from there.
for (const dir of dirs) { // the loop reaches what it appends
  if (!dir.includes("/")) continue;
  const parent = dir.slice(0, dir.lastIndexOf("/"));
  if (parent !== "cloud/src" && !dirs.includes(parent)) dirs.push(parent);
}

// The repository's master language, as abapGit records it. Every serialized
// object must carry the same one - an object created in a system logged on in
// another language serializes with that language and diffs against everyone.
const masterLanguage =
  readFileSync(join(ROOT, ".abapgit.xml"), "utf8").match(/<MASTER_LANGUAGE>([^<]*)<\/MASTER_LANGUAGE>/)?.[1] ?? "E";

// ------------------------------------------------------- byte-level format

// The operands of the `&&` chain in each statement of an ABAP source, for the
// statements that have one: [{ line, operands }], line being where the
// statement starts. A statement ends at a full stop outside a literal and a
// comment; the literals are '...', `...` (a doubled quote stays inside) and
// |...| with its { expression } read as code again.
function concatStatements(source) {
  const out = [];
  let operands = 1;
  let start = null;
  let quote = null;
  let depth = 0;
  source.split("\n").forEach((text, index) => {
    if (text.startsWith("*")) return;
    for (let i = 0; i < text.length; i++) {
      const c = text[i];
      if (start === null && c !== " " && c !== '"') start = index + 1;
      if (quote) {
        if (quote === "|" && c === "\\") i++;
        else if (quote === "|" && c === "{") { depth++; quote = null; }
        else if (c === quote && quote !== "|" && text[i + 1] === quote) i++;
        else if (c === quote) quote = null;
      } else if (depth > 0 && c === "}") { depth--; quote = "|"; }
      else if (c === "'" || c === "`" || c === "|") quote = c;
      else if (c === '"') break;
      else if (c === "&" && text[i + 1] === "&") { operands++; i++; }
      else if (c === ".") {
        if (operands > 1) out.push({ line: start, operands });
        operands = 1;
        start = null;
      }
    }
  });
  return out;
}

const MAX_CONCAT_OPERANDS = 90;

const BOM = Buffer.from([0xef, 0xbb, 0xbf]);

for (const file of files) {
  const buf = readFileSync(join(ROOT, file));
  const hasBom = buf.subarray(0, 3).equals(BOM);

  if (file.endsWith(".xml") && !hasBom) {
    add(file, "bom", "abapGit writes its XML with a UTF-8 BOM - without it the file differs on every pull");
  }
  if (file.endsWith(".abap") && hasBom) {
    add(file, "bom", "abapGit writes ABAP source without a BOM - the BOM would land in the first source line");
  }

  if (buf.includes(0x0d)) {
    add(file, "crlf", "carriage return - abapGit reads and writes LF only");
  }

  const body = hasBom ? buf.subarray(3) : buf;
  if (body.length === 0) {
    add(file, "eof", "empty file");
  } else if (body[body.length - 1] !== 0x0a) {
    add(file, "eof", "no newline at end of file - abapGit terminates every line, so re-serializing adds one");
  } else if (body.length > 1 && body[body.length - 2] === 0x0a) {
    add(file, "eof", "blank line at end of file - abapGit writes exactly one terminating newline");
  }

  if (/\.(abap|xml)$/.test(file) && buf.includes(0x09)) {
    add(file, "tab", "tab character - the ABAP editor expands tabs, so the pulled source differs from this file");
  }

  const name = file.slice(file.lastIndexOf("/") + 1);
  if (name !== name.toLowerCase()) {
    add(file, "filename", "abapGit derives the object name from a lower-case file name");
  }

  // ABAP source lines are 255 characters, hard. A longer line does not fail the
  // pull with a format error - it fails the *import* of that object, and abapGit
  // carries on, so the class is left in the system as an empty stub.
  if (file.endsWith(".abap")) {
    let line = 0;
    for (const text of body.toString("utf8").split("\n")) {
      line += 1;
      if (text.length > 255) {
        add(
          `${file}:${line}`,
          "linelen",
          `${text.length} characters - ABAP source lines stop at 255; split the literal into && chunks`,
        );
      }
    }
  }

  if (file.endsWith(".abap")) {
    for (const { line, operands } of concatStatements(body.toString("utf8"))) {
      if (operands > MAX_CONCAT_OPERANDS) {
        add(
          `${file}:${line}`,
          "operands",
          `one statement joins ${operands} operands with && - 7.02 refuses the class over a statement this size; ` +
            `close it every 80 operands and continue with result = result && ...`,
        );
      }
    }
  }

  // abapGit writes its XML with the ABAP iXML renderer, which escapes the
  // apostrophe. A hand-written raw ' is therefore not what the system returns.
  if (file.endsWith(".xml")) {
    let line = 0;
    for (const text of body.toString("utf8").split("\n")) {
      line += 1;
      if (text.includes("'")) {
        add(`${file}:${line}`, "apos", "raw apostrophe - abapGit serializes it as &apos;");
      }
    }
  }
}

// -------------------------------------------------------- sidecar pairing

// Object types that are a source file plus a metadata sidecar. The include
// suffixes (.testclasses, .locals_def, .locals_imp, .macros) belong to the
// class pool and have no sidecar of their own.
const INCLUDE = /\.clas\.(testclasses|locals_def|locals_imp|macros)\.abap$/;

for (const file of files) {
  if (!/\.(clas|intf|prog|fugr)\.abap$/.test(file)) continue;
  if (INCLUDE.test(file)) continue;
  const sidecar = `${file.slice(0, -5)}.xml`;
  if (!files.includes(sidecar)) {
    add(file, "sidecar", `no ${sidecar.slice(sidecar.lastIndexOf("/") + 1)} - abapGit needs the metadata to create the object`);
  }
}

for (const file of files) {
  if (!/\.(clas|intf)\.xml$/.test(file)) continue;
  const source = `${file.slice(0, -4)}.abap`;
  if (!files.includes(source)) {
    add(file, "sidecar", "metadata without source - abapGit would create an empty object");
  }
}

for (const dir of dirs) {
  if (!files.includes(`${dir}/package.devc.xml`)) {
    add(dir, "package", "no package.devc.xml - abapGit cannot create the package this folder stands for");
  }
}

// --------------------------------------------------------- xml consistency

for (const file of files) {
  if (!/\.(clas|intf)\.xml$/.test(file)) continue;
  const xml = readFileSync(join(ROOT, file), "utf8");
  const name = file.slice(file.lastIndexOf("/") + 1).replace(/\.(clas|intf)\.xml$/, "");

  const clsname = xml.match(/<CLSNAME>([^<]*)<\/CLSNAME>/)?.[1];
  if (clsname !== undefined && clsname !== name.toUpperCase()) {
    add(file, "clsname", `<CLSNAME>${clsname}</CLSNAME> does not match the file name (${name.toUpperCase()})`);
  }

  const langu = xml.match(/<LANGU>([^<]*)<\/LANGU>/)?.[1];
  if (langu !== undefined && langu !== masterLanguage) {
    add(file, "langu", `<LANGU>${langu}</LANGU> is not the repository master language (${masterLanguage})`);
  }

  if (file.endsWith(".clas.xml")) {
    const hasTests = files.includes(`${file.slice(0, -9)}.clas.testclasses.abap`);
    const flagged = /<WITH_UNIT_TESTS>X<\/WITH_UNIT_TESTS>/.test(xml);
    if (hasTests && !flagged) {
      add(file, "unit-tests", "a .testclasses.abap exists - the sidecar needs <WITH_UNIT_TESTS>X</WITH_UNIT_TESTS>");
    }
    if (!hasTests && flagged) {
      add(file, "unit-tests", "<WITH_UNIT_TESTS>X</WITH_UNIT_TESTS> without a .testclasses.abap file");
    }
  }
}

// ------------------------------------------------- class_constructor is public

// The static constructor must sit in the PUBLIC section - a global class pool
// with a PRIVATE one does not activate. Read section by section, over every
// class definition in the file: an include holds many local classes, and a
// `CLASS ... DEFINITION` opens in the public section implicitly.
function classConstructorSections(source) {
  const bad = [];
  let section = null;
  let line = 0;
  for (const raw of source.split("\n")) {
    line += 1;
    const text = raw.replace(/".*$/, "").trim().toUpperCase();
    if (/^CLASS\s+\S+\s+DEFINITION\b/.test(text)) {
      // DEFERRED and LOCAL FRIENDS are announcements, not definitions
      if (/\b(DEFERRED|LOCAL\s+FRIENDS)\b/.test(text)) continue;
      section = "PUBLIC";
      continue;
    }
    if (/^(ENDCLASS|CLASS\s+\S+\s+IMPLEMENTATION)\b/.test(text)) {
      section = null;
      continue;
    }
    if (section === null) continue;
    if (/^PUBLIC\s+SECTION\b/.test(text)) section = "PUBLIC";
    else if (/^PROTECTED\s+SECTION\b/.test(text)) section = "PROTECTED";
    else if (/^PRIVATE\s+SECTION\b/.test(text)) section = "PRIVATE";
    // `CLASS-METHODS class_constructor.` and the chained `CLASS-METHODS:` form,
    // where the name can also open a continuation line
    else if (/(^|\s|:|,)CLASS_CONSTRUCTOR\s*[.,]/.test(text) && section !== "PUBLIC") {
      bad.push({ line, section });
    }
  }
  return bad;
}

for (const file of files) {
  if (!file.endsWith(".abap")) continue;
  const source = readFileSync(join(ROOT, file), "utf8");
  if (!/class_constructor/i.test(source)) continue;
  for (const { line, section } of classConstructorSections(source)) {
    add(
      `${file}:${line}`,
      "class-constructor",
      `class_constructor declared in the ${section} section - ABAP requires the static constructor to be PUBLIC, and the class pool does not activate without it`,
    );
  }
}

// ---------------------------------------------------------------- report

if (findings.length > 0) {
  console.log("abapGit round trip: these files do not come back unchanged from a real system.");
  console.log("");
  const byRule = new Map();
  for (const f of findings) {
    if (!byRule.has(f.rule)) byRule.set(f.rule, []);
    byRule.get(f.rule).push(f);
  }
  for (const [rule, group] of byRule) {
    console.log(`  [${rule}]`);
    for (const f of group) console.log(`    ${f.file}\n      ${f.message}`);
    console.log("");
  }
  console.log("Background and the fix for each rule: .claude/skills/abap-check/SKILL.md");
  process.exit(1);
}

console.log(`abapgit-format: ${files.length} file(s) in ${dirs.length} package(s) checked - OK`);
