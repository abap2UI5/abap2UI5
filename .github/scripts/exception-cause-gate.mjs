// Gate: a raise inside a CATCH may not inline the caught exception's text into
// its own message.
//
//   CATCH cx_root INTO DATA(x).
//     RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
//       EXPORTING val = |MY_ERROR - { x->get_text( ) }|.   " <- the finding
//
//   CATCH cx_root INTO DATA(x).
//     RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
//       EXPORTING val      = `MY_ERROR`
//                 previous = x.                            " <- what to write
//
// Why it matters, and why prose was not enough. The framework has ONE
// top-level catch, and it renders what it caught with
// z2ui5_cx_ui5_util_error=>get_text_full - one block per link of the
// `previous` chain, each with the exception class, its own text, the source
// position it was raised at, the kernel error id and every public attribute
// that carries a value. That is what a 500 body carries, and it is what makes
// "it dumped" a report somebody can act on without reproducing it on the
// system.
//
// Inlining get_text( ) into a string template flattens all of that to one
// line: the chain stops at the raise, the position of the method that
// actually failed is gone, and so are the attributes that say WHICH value did
// not fit. The message is not even richer for it - get_text_full renders the
// caught exception's text anyway, one link down, next to everything else it
// knows.
//
// AGENTS.md has forbidden this since the exception class was written
// ("Never inline a cause into a message"), and five raises in
// z2ui5_cl_ui5_frontend did it anyway - the four option marshallers and the
// action builder, all five raising a z2ui5_cx_ui5_ajs_error whose position is
// the only thing that says which option was malformed. A rule nobody checks
// is a rule that comes back.
//
// Scope: this repository's own ABAP, the same three exclusions the other ABAP
// gates use - src/00/01 (AJSON) and src/00/02 (S-RTTI) are upstream mirrors,
// src/99 is frozen history.

import { readFileSync } from "fs";
import { join } from "path";
import { fileURLToPath } from "url";
import { walk } from "./lib/walk.mjs";
// The statement splitter shared with the extended-check gate. It keeps
// trailing comments inside the statement text; nothing here is decided by a
// pseudo-comment, and a comment cannot look like a RAISE, so that is harmless.
import { statements, stripNoise } from "./lib/abap-statements.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));

const EXCLUDED = [/^src\/99\//, /^src\/00\/01\//, /^src\/00\/02\//];

const files = walk(ROOT, "src")
  .filter(f => f.endsWith(".abap"))
  .filter(f => !EXCLUDED.some(re => re.test(f)))
  .sort();

const findings = [];

// What is passed as `val`: from `val =` to the next parameter NAME of the same
// call, or to the end of the statement. "The same call" is the point - the
// value used to end at the first `word =` anywhere, so a get_text( ) handed
// on through a named parameter was cut off before it was seen:
//   val = zcl_fmt=>short( iv_text = x->get_text( ) )      ended at `iv_text =`
//   val = |failed: { condense( val = x->get_text( ) ) }|  ended at `val =`
// and a value that starts with a static call (`val = zcl_x=>...`) ended at
// its own `=>`. Parentheses and a template's { } are counted, and `=>` is no
// assignment.
function valueOfVal(code) {
  const start = /\bval\s*=(?!>)\s*/i.exec(code);
  if (!start) return null;
  const rest = code.slice(start.index + start[0].length);
  let depth = 0;
  for (let i = 0; i < rest.length; i++) {
    const c = rest[i];
    if (c === "(" || c === "{") depth++;
    else if (c === ")" || c === "}") depth--;
    else if (depth === 0 && /\s/.test(c) && /^\s+\w+\s*=(?!>)/.test(rest.slice(i))) return rest.slice(0, i);
  }
  return rest;
}

for (const file of files) {
  const stmts = statements(readFileSync(join(ROOT, file), "utf8"));

  // TRY blocks nest, so the handler state is a stack: TRY pushes, CATCH and
  // CLEANUP mark the innermost open TRY as being in its handler, ENDTRY pops.
  const tryStack = [];

  for (const stmt of stmts) {
    const flat = stmt.text.replace(/\n/g, " ");

    // statements keep their trailing comment (see abap-statements.mjs), so
    // `TRY. " why` is a TRY too - anchored on the period alone, every RAISE
    // in such a block escaped the check
    if (/^\s*TRY\s*\.?\s*(?:".*)?$/i.test(flat.trim())) {
      tryStack.push(false);
      continue;
    }
    if (/^\s*(CATCH|CLEANUP)\b/i.test(flat)) {
      if (tryStack.length > 0) tryStack[tryStack.length - 1] = true;
      continue;
    }
    if (/^\s*ENDTRY\b/i.test(flat)) {
      tryStack.pop();
      continue;
    }

    if (!tryStack.some(Boolean)) continue;
    if (!/^\s*RAISE\s+EXCEPTION\b/i.test(flat)) continue;

    // `val = ` up to the next parameter name or the end of the statement. A
    // get_text( ) anywhere in there is the caught exception being rendered
    // into the new message. Cut on the code with the literal text emptied
    // out (stripNoise keeps a template's { } embeddings): in the raw text a
    // `|failed, app = { x->get_text( ) }|` ended the value at "app =" and
    // the get_text( ) behind it went unseen.
    const code = stmt.text.split("\n").map(stripNoise).join(" ");
    const cut = valueOfVal(code);
    if (cut === null) continue;
    // get_longtext( ) is the same flattening with a longer string
    if (!/\bget_(?:long)?text\s*\(\s*\)/i.test(cut)) continue;
    // the report quotes the source as written
    const val = /\bval\s*=\s*(.*)$/is.exec(flat) ?? [null, cut];

    findings.push({ at: `${file}:${stmt.start}`, val: val[1].trim().replace(/\.$/, "") });
  }
}

if (findings.length > 0) {
  console.log("exception cause: these raises flatten the chain they were handed.");
  console.log("");
  for (const f of findings) {
    console.log(`  ${f.at}`);
    console.log(`    val = ${f.val}`);
    console.log("      pass the message as `val` and the caught exception as `previous`;");
    console.log("      get_text_full( ) renders its text, position and attributes from there.");
  }
  console.log("");
  console.log('Background: AGENTS.md, "Exception handling", and z2ui5_cx_ui5_util_error.');
  process.exit(1);
}

console.log(`exception-cause: ${files.length} file(s) checked - OK`);
