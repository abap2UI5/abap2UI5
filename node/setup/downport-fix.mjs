#!/usr/bin/env node
/*
 * The in-place rewrites `npm run downport` applies to node/downport/
 * after abaplint has produced it, and the one it applies to abaplint.jsonc
 * after `auto_downport` has copied the 702 config over it.
 *
 * They were three `sed -i` one-liners in package.json, and all three were
 * GNU-only in two independent ways: BSD/macOS `sed -i` requires a backup
 * suffix argument (`sed -i '' …`), and `[[:space:]]\+` uses the GNU escape
 * for one-or-more, which BSD sed reads as a literal `+`. On macOS the first
 * failed loudly and the second silently stripped nothing - so `npm run
 * downport`, and with it `npm run verify`, could not run outside Linux at
 * all. package.json already declares `"node": ">=22"`; a Node script is the
 * portable form of a tool the repository is entitled to assume.
 *
 * Usage:
 *   node node/setup/downport-fix.mjs abaplint-path
 *   node node/setup/downport-fix.mjs downport-config
 *   node node/setup/downport-fix.mjs copy-src
 *   node node/setup/downport-fix.mjs prepare-transpile
 *   node node/setup/downport-fix.mjs check-generic-like
 *   node node/setup/downport-fix.mjs assert-bool
 *   node node/setup/downport-fix.mjs check-702
 */
import { fileURLToPath } from "url";
import { existsSync, readFileSync, writeFileSync, readdirSync, rmSync, cpSync } from "node:fs";
import { join } from "node:path";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const DOWNPORT = join(ROOT, "node", "downport");

function abapFiles(dir) {
  const out = [];
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    const full = join(dir, entry.name);
    if (entry.isDirectory()) out.push(...abapFiles(full));
    else if (entry.isFile() && entry.name.endsWith(".abap")) out.push(full);
  }
  return out;
}

/* Rewrite every .abap under node/downport with `fn`, and report how many
 * files actually changed - a rewrite that matches nothing is how the BSD
 * `sed` version failed, silently. */
function rewriteDownport(label, fn) {
  let files;
  try {
    files = abapFiles(DOWNPORT);
  } catch (e) {
    if (e.code === "ENOENT") {
      console.error(`${label}: node/downport does not exist - run 'npm run downport'`);
      process.exit(1);
    }
    throw e;
  }
  let changed = 0;
  for (const file of files) {
    const before = readFileSync(file, "utf8");
    const after = fn(before);
    if (after !== before) {
      writeFileSync(file, after);
      changed += 1;
    }
  }
  console.log(`${label}: ${changed} of ${files.length} file(s) rewritten`);
}

const MODES = {
  /* Two modes lived here until abaplint 2.120.125 (measured 2026-11-29, the
   * downport output byte for byte the same without them):
   *   syfixes            CX_SY_ITAB_LINE_NOT_FOUND -> ASSERT 1 = 0; the
   *                      downport rule's own option tableExpressionNotFound
   *                      in abap_702.jsonc writes that now
   *   strip-trailing-ws  abaplint's --fix leaves no trailing blank any more;
   *                      the last ones came from assert-bool below, which
   *                      writes none since */

  /* `auto_downport` copies abap_702.jsonc over abaplint.jsonc. That config
   * is read from .github/abaplint/, so its glob reaches up two levels; at
   * the repository root the same glob has to be root-relative. */
  "abaplint-path": () => {
    const file = join(ROOT, "abaplint.jsonc");
    const before = readFileSync(file, "utf8");
    const after = before.replaceAll('"files": "/../../src/**/*.*"', '"files": "/src/**/*.*"');
    // Loud, never a silent pass: this mode runs right after abap_702.jsonc
    // was copied over abaplint.jsonc, so the glob IS there or the copy (or
    // the glob string in abap_702.jsonc) changed. "Nothing to do" here once
    // meant the 702 branch kept a config pointing at /../../src, over which
    // abaplint lints zero files and reports green.
    if (after === before) {
      console.error("abaplint-path: abaplint.jsonc carries no \"/../../src/**/*.*\" glob to rewrite");
      console.error("  expected the copy of .github/abaplint/abap_702.jsonc - did its \"files\" glob change? Then change the string here too.");
      process.exit(1);
    }
    writeFileSync(file, after);
    console.log("abaplint-path: abaplint.jsonc glob rewritten to /src/**/*.*");
  },

  /* The branch 702 carries no BSP: `auto_downport` drops src/03/02 from the
   * tree it publishes. The BSP Z2UI5 is the launchpad app around the embed
   * control, whose UI5 needs more than a 7.02 system ships; what a 7.02 to
   * 7.4x system gets of src/03 is the ICF node and its handler (src/03/01),
   * and abap2UI5's own page through them. Only on the branch: src/ of main
   * and node/downport (the transpile) keep the folder. */
  "drop-bsp": () => {
    const bsp = join(ROOT, "src", "03", "02");
    if (!existsSync(bsp)) {
      console.error("drop-bsp: src/03/02 not found - did the BSP move? Then change the path here too.");
      process.exit(1);
    }
    rmSync(bsp, { recursive: true, force: true });
    console.log("drop-bsp: src/03/02 (the BSP) left out of the 702 tree");
  },

  /* The remaining shell one-liners of the downport pipeline, for the same
   * reason as the modes above: `sed`, `rm -rf` and `cp -r` in
   * package.json are what kept `npm run downport` (and with it `verify`)
   * Linux-only. */

  /* Derive the gitignored downport_run.jsonc from abap_702.jsonc: same
   * rules, globs retargeted from src/ at node/downport/. Was a sed. */
  "downport-config": () => {
    const src = readFileSync(join(ROOT, ".github", "abaplint", "abap_702.jsonc"), "utf8");
    const out = src.replaceAll("/../../src/", "/../../node/downport/");
    // Loud, as abaplint-path above: unchanged, the derived config still
    // points at src/, and the `abaplint --fix` the downport runs over it
    // would downport src/ IN PLACE - the working tree rewritten to 7.02 by
    // a command documented as non-destructive (AGENTS.md rule 9).
    if (out === src) {
      console.error("downport-config: abap_702.jsonc carries no \"/../../src/\" glob to retarget at node/downport/");
      console.error("  refusing to write downport_run.jsonc - abaplint --fix over it would rewrite src/ in place. Did the glob in abap_702.jsonc change? Then change the string here too.");
      process.exit(1);
    }
    writeFileSync(join(ROOT, ".github", "abaplint", "downport_run.jsonc"), out);
    console.log("downport-config: downport_run.jsonc written");
  },

  /* Fresh copy of src/ into node/downport/. Was `rm -rf && cp -r`. */
  "copy-src": () => {
    rmSync(DOWNPORT, { recursive: true, force: true });
    cpSync(join(ROOT, "src"), DOWNPORT, { recursive: true });
    console.log("copy-src: src/ copied to node/downport/");
  },

  /* The downport lowers `REF #( x )` in an operand position into
   *
   *   DATA temp1 LIKE REF TO x.
   *   GET REFERENCE OF x INTO temp1.
   *
   * and does so for a generically typed field symbol too, which a real
   * 7.02-7.4x system refuses: "The field "<TAB>" specified under LIKE either
   * does not have a type or has a generic type" - the whole class pool, test
   * include included, fails to compile. Since abaplint/abaplint#4405
   * (2.120.72) the downport itself writes `TYPE REF TO data` for a generic
   * source, and its v702 check_syntax, which the `abaplint --fix` step runs
   * over the output, reports `LIKE`, `LIKE REF TO` and `LIKE LINE OF` a
   * field symbol typed any, data, simple, clike, csequence, xsequence,
   * numeric, decfloat or any of the generic table types - measured on
   * 2.120.125 (2026-11-29), 66 shapes, 54 reported. The 12 it passes are the
   * four generic elementary types with an open length, TYPE c / n / x / p,
   * and that is all this check still reads (it read every generic type until
   * then). It reads the downport's OUTPUT, the only place the shape exists.
   * Fix in src/: assign to a typed variable first (`lr = REF #( <fs> ).`
   * with `lr TYPE REF TO data`), then pass the variable - the downport turns
   * that into a plain `GET REFERENCE OF <fs> INTO lr`. */
  "check-generic-like": () => {
    const SELF_TEST = [
      ["METHOD m.\n  FIELD-SYMBOLS <c> TYPE c.\n  DATA temp1 LIKE REF TO <c>.", 1],
      ["METHOD m.\n  FIELD-SYMBOLS <n> TYPE n.\n  DATA temp1 LIKE <n>.", 1],
      ["METHOD m.\n  FIELD-SYMBOLS <x> TYPE x.\n  FIELD-SYMBOLS <temp1> LIKE <x>.", 1],
      ["METHOD m.\n  FIELD-SYMBOLS <p> TYPE p.\n  DATA temp1 LIKE REF TO <p>.", 1],
      // abaplint's v702 check_syntax reports these - not this check's
      ["METHOD m.\n  FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.\n  DATA temp1 LIKE REF TO <tab>.", 0],
      ["METHOD m.\n  FIELD-SYMBOLS <row> TYPE any.\n  DATA temp1 LIKE <row>.", 0],
      // a length makes the type complete, and a structure is never generic
      ["METHOD m.\n  FIELD-SYMBOLS <c> TYPE c LENGTH 10.\n  DATA temp1 LIKE <c>.", 0],
      ["METHOD m.\n  FIELD-SYMBOLS <row> TYPE ty_s_row.\n  DATA temp1 LIKE REF TO <row>.", 0],
      // the typed declaration in the NEXT method must not see the generic one
      ["METHOD a.\n  FIELD-SYMBOLS <v> TYPE c.\nENDMETHOD.\nMETHOD b.\n  FIELD-SYMBOLS <v> TYPE string.\n  DATA temp1 LIKE REF TO <v>.", 0],
    ];
    for (const [text, expected] of SELF_TEST) {
      const got = genericLikeFindings(text).length;
      if (got !== expected) {
        console.error("check-generic-like: self-test failed");
        console.error(`  ${text.replaceAll("\n", " | ")}`);
        console.error(`  expected ${expected} finding(s), got ${got}`);
        process.exit(1);
      }
    }
    const files = abapFiles(DOWNPORT);
    const findings = files.flatMap((file) =>
      genericLikeFindings(readFileSync(file, "utf8")).map((f) => ({ file: file.slice(DOWNPORT.length + 1), ...f })));
    if (findings.length) {
      console.error(`check-generic-like: ${findings.length} declaration(s) LIKE a generically typed field symbol:`);
      for (const f of findings) console.error(`  node/downport/${f.file}:${f.line}: ${f.text}`);
      console.error("  7.02-7.4x refuses these (\"specified under LIKE ... has a generic type\").");
      console.error("  In src/: assign REF #( <fs> ) to a variable TYPE REF TO data first and pass that.");
      process.exit(1);
    }
    console.log(`check-generic-like: ${files.length} file(s), no LIKE on a generic field symbol - OK`);
  },

  /* CL_ABAP_UNIT_ASSERT on 7.02 has no ASSERT_TRUE / ASSERT_FALSE (they
   * came with 7.40) - "Method ASSERT_TRUE does not exist", and the test
   * include takes the whole class pool down with it (#2947). abaplint does
   * not see it: its v702 check_syntax resolves the class against
   * open-abap-core, which has both. Main keeps the idiomatic calls; the
   * downport rewrites them into the ASSERT_EQUALS they mean:
   *
   *   assert_true( x )             -> assert_equals( exp = abap_true act = x )
   *   assert_false( act = x msg = m ) -> assert_equals( exp = abap_false act = x msg = m )
   *
   * ACT, MSG, LEVEL and QUIT exist on ASSERT_EQUALS with the same meaning. */
  "assert-bool": () => {
    const SELF_TEST = [
      ["    cl_abap_unit_assert=>assert_true( temp1 ).",
        "    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp1 )."],
      ["    cl_abap_unit_assert=>assert_false( act = lv_x msg = `a ) b` ).",
        "    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lv_x msg = `a ) b` )."],
      ["    cl_abap_unit_assert=>assert_true(\n        z2ui5_cl_util=>x( |{ a( ) }| ) ). \" ) comment",
        "    cl_abap_unit_assert=>assert_equals( exp = abap_true act =\n        z2ui5_cl_util=>x( |{ a( ) }| ) ). \" ) comment"],
      // the arguments on the next line - no blank left before the line break
      ["    cl_abap_unit_assert=>assert_false(\n      act = lv_x ).",
        "    cl_abap_unit_assert=>assert_equals( exp = abap_false\n      act = lv_x )."],
      // inside a literal - generated code, not a call - stays as it is
      ["    x = `cl_abap_unit_assert=>assert_true( y ).`.", null],
    ];
    for (const [text, expected] of SELF_TEST) {
      const got = rewriteAssertBool(text);
      if (got !== (expected ?? text)) {
        console.error("assert-bool: self-test failed");
        console.error(`  ${text.replaceAll("\n", " | ")}`);
        console.error(`  expected ${JSON.stringify(expected ?? text)}`);
        console.error(`  got      ${JSON.stringify(got)}`);
        process.exit(1);
      }
    }
    rewriteDownport("assert-bool", rewriteAssertBool);
  },

  /* The shape a real 7.02 refuses and abaplint's v702 profile lets through
   * (#2947), read from the downport's OUTPUT - the tree that is installed:
   * an ASSERT_TRUE / ASSERT_FALSE the assert-bool step did not rewrite.
   * abaplint cannot see it, its check_syntax resolves the class against
   * open-abap-core, which has both methods.
   *
   * This mode used to refuse four more shapes of #2947 by text search.
   * abaplint decides all four itself now, in the `abaplint --fix` step that
   * runs before this one - measured 2026-11-27 with @abaplint/cli 2.120.120
   * and abap_702.jsonc, on a class carrying all four:
   *   a( )->b( CHANGING ... )         the downport outlines the object
   *   INSERT substring( ... ) INTO    the downport outlines the function
   *   TYPE int8                       check_syntax, "Type INT8 requires 7.50"
   *   a line over 255 characters      line_length (255 in abap_702.jsonc),
   *                                   read after the fixes, so the line the
   *                                   downport joined itself is seen
   * The first two never reach the output, the other two fail the step. A
   * second, weaker reading of the same thing here was a place for the two
   * to disagree. */
  "check-702": () => {
    const SELF_TEST = [
      ["    cl_abap_unit_assert=>assert_true( x ).", 1],
      ["    cl_abap_unit_assert=>assert_false(\n      act = x ).", 1],
      ["    cl_abap_unit_assert=>assert_equals( exp = abap_true act = x ).", 0],
      ["    \" cl_abap_unit_assert=>assert_true( x ) in a comment", 0],
    ];
    for (const [text, expected] of SELF_TEST) {
      const got = check702Findings(text).length;
      if (got !== expected) {
        console.error("check-702: self-test failed");
        console.error(`  ${text.replaceAll("\n", " | ")}`);
        console.error(`  expected ${expected} finding(s), got ${got}`);
        process.exit(1);
      }
    }
    const files = abapFiles(DOWNPORT);
    const findings = files.flatMap((file) =>
      check702Findings(readFileSync(file, "utf8")).map((f) => ({ file: file.slice(DOWNPORT.length + 1), ...f })));
    if (findings.length) {
      console.error(`check-702: ${findings.length} construct(s) a 7.02 system refuses:`);
      for (const f of findings) console.error(`  node/downport/${f.file}:${f.line}: ${f.why}\n      ${f.text}`);
      process.exit(1);
    }
    console.log(`check-702: ${files.length} file(s), no construct 7.02 refuses - OK`);
  },

  /* Clear node/output/ and drop the test-server sources into the downport
   * tree so the transpiler folds them in. Was `rm -rf && cp`. */
  "prepare-transpile": () => {
    rmSync(join(ROOT, "node", "output"), { recursive: true, force: true });
    let copied = 0;
    for (const entry of readdirSync(join(ROOT, "node", "srv"))) {
      if (entry.endsWith(".abap") || entry.endsWith(".clas.xml")) {
        cpSync(join(ROOT, "node", "srv", entry), join(DOWNPORT, entry));
        copied += 1;
      }
    }
    if (copied === 0) {
      console.error("prepare-transpile: no .abap/.clas.xml found in node/srv - nothing to fold in");
      process.exit(1);
    }
    console.log(`prepare-transpile: node/output cleared, ${copied} node/srv file(s) copied`);
  },
};

/* A field symbol typed with an open-length elementary type - `TYPE c`, `n`,
 * `x`, `p` - carries no complete type a declaration could copy, and is the
 * one generic kind abaplint's v702 check_syntax does not report (see
 * check-generic-like above). */
const GENERIC_FS = /^TYPE\s+(?:c|n|x|p)\s*\.?$/i;
const FS_DECL = /^\s*FIELD-SYMBOLS\s+(<\w+>)\s+(.*?)\s*$/i;
// DATA x and FIELD-SYMBOLS <x> alike: the downport of a table expression declares
// `FIELD-SYMBOLS <temp1> LIKE LINE OF <tab>` for the row it reads
const DATA_LIKE_FS = /^\s*(?:DATA\s+\w+|FIELD-SYMBOLS\s+<\w+>)\s+LIKE\s+(?:REF\s+TO\s+|LINE\s+OF\s+)?(<\w+>)\s*\./i;

/* Every `DATA x` or `FIELD-SYMBOLS <x>` `LIKE [REF TO | LINE OF] <fs>` whose <fs> the same method
 * declares generically. Scoped per METHOD because the same name is `TYPE
 * any` in one test method and a concrete row type in the next. */
function genericLikeFindings(text) {
  const out = [];
  let decl = new Map();
  text.split("\n").forEach((line, i) => {
    if (/^\s*(?:METHOD|FORM|FUNCTION)\s/i.test(line)) decl = new Map();
    const fs = FS_DECL.exec(line);
    if (fs) decl.set(fs[1].toLowerCase(), fs[2]);
    const like = DATA_LIKE_FS.exec(line);
    if (like && GENERIC_FS.test(decl.get(like[1].toLowerCase()) ?? "")) {
      out.push({ line: i + 1, text: line.trim() });
    }
  });
  return out;
}

/* The index of the `)` that closes the `(` at `open`, skipping literals
 * ('...', `...`, |...| with its { } expressions) and " comments; -1 when
 * the text ends first. */
function closingParen(text, open) {
  let depth = 0;
  for (let i = open; i < text.length; i++) {
    const c = text[i];
    if (c === "'" || c === "`") {
      // a doubled delimiter is the escape, so a literal simply resumes
      i = text.indexOf(c, i + 1);
      if (i < 0) return -1;
    } else if (c === "|") {
      i = templateEnd(text, i);
      if (i < 0) return -1;
    } else if (c === "\"") {
      i = text.indexOf("\n", i);
      if (i < 0) return -1;
    } else if (c === "(") {
      depth += 1;
    } else if (c === ")") {
      depth -= 1;
      if (depth === 0) return i;
    }
  }
  return -1;
}

/* The index of the `|` that closes the string template at `start`. */
function templateEnd(text, start) {
  for (let i = start + 1; i < text.length; i++) {
    const c = text[i];
    if (c === "\\") i += 1;
    else if (c === "|") return i;
    else if (c === "{") {
      // an embedded expression: code again, up to its closing brace
      let depth = 1;
      for (i += 1; i < text.length && depth > 0; i++) {
        const d = text[i];
        if (d === "'" || d === "`") i = text.indexOf(d, i + 1);
        else if (d === "|") i = templateEnd(text, i);
        else if (d === "{") depth += 1;
        else if (d === "}") depth -= 1;
        if (i < 0) return -1;
      }
      i -= 1;
    }
  }
  return -1;
}

const ASSERT_BOOL = /^([ \t]*cl_abap_unit_assert=>)assert_(true|false)\(/gim;
const ASSERT_BOOL_NAMED = /^\s*(?:act|msg|level|quit)\s*=/i;

function rewriteAssertBool(text) {
  let out = "";
  let last = 0;
  for (const m of text.matchAll(ASSERT_BOOL)) {
    if (m.index < last) continue;
    const open = m.index + m[0].length - 1;
    const close = closingParen(text, open);
    if (close < 0) throw new Error(`assert-bool: no closing parenthesis for ${m[0].trim()}`);
    const args = text.slice(open + 1, close);
    const exp = m[2].toLowerCase() === "true" ? "abap_true" : "abap_false";
    const named = ASSERT_BOOL_NAMED.test(args) ? args.replace(/^ /, "") : `act =${args}`.replace(/^act = {2,}/, "act = ");
    // `assert_false(` with its arguments on the next line: no blank before
    // the line break, the downport carries no trailing whitespace
    const sep = /^\r?\n/.test(named) ? "" : " ";
    out += `${text.slice(last, m.index)}${m[1]}assert_equals( exp = ${exp}${sep}${named})`;
    last = close + 1;
  }
  return out + text.slice(last);
}

/* The statement-level shapes check-702 refuses, as [regex, why]. Comments
 * are blanked before they run; a literal can still match, which is what a
 * self-test entry and a finding would show. */
const CHECK_702 = [
  [/^[ \t]*cl_abap_unit_assert=>assert_(?:true|false)\(/gim,
    "ASSERT_TRUE/ASSERT_FALSE do not exist on 7.02 - the assert-bool step should have rewritten this"],
];

function check702Findings(text) {
  // blank full-line and end-of-line comments, keep the line structure
  const code = text.split("\n").map((line) => {
    if (line.startsWith("*")) return "";
    let quote = null;
    for (let i = 0; i < line.length; i++) {
      const c = line[i];
      if (quote) { if (c === quote) quote = null; } else if (c === "'" || c === "`" || c === "|") quote = c;
      else if (c === "\"") return line.slice(0, i);
    }
    return line;
  }).join("\n");
  const lineOf = (index) => code.slice(0, index).split("\n").length;
  const lines = text.split("\n");
  const out = [];
  for (const [re, why] of CHECK_702) {
    for (const m of code.matchAll(re)) {
      const line = lineOf(m.index);
      out.push({ line, why, text: lines[line - 1].trim() });
    }
  }
  return out.sort((a, b) => a.line - b.line);
}

const mode = process.argv[2];
if (!Object.hasOwn(MODES, mode)) {
  console.error(`downport-fix: unknown mode ${JSON.stringify(mode)}`);
  console.error(`  expected one of: ${Object.keys(MODES).join(", ")}`);
  process.exit(1);
}
MODES[mode]();
