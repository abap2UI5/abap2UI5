// Gate: a local test class that touches a PRIVATE or PROTECTED member of the
// class under test needs a `CLASS <global> DEFINITION LOCAL FRIENDS <ltcl>.`
// statement. Without it the class pool does not compile in a real SAP system.
//
// Why this exists as a gate and not as prose: the transpiler ignores
// visibility altogether (every member becomes a plain JS property), so `npm
// run unit` stays green on a class pool that a real system rejects with a
// syntax error. That is exactly how `ltcl_rtti` in z2ui5_cl_ui5_util_context
// reached main - it called the PRIVATE scan_flag_prefix( ) and had to be
// repaired after the fact.
//
// What is left to this gate: ALIASES. abaplint's check_syntax reports a
// PRIVATE/PROTECTED method, attribute, constant and class-data reached from a
// test class, and honours LOCAL FRIENDS and a subclass - measured on
// 2.120.125 (2026-11-29), a probe class carrying each. Since 2.120.139 it
// reports a private or protected TYPE too, in a method body and in the test
// class's definition part (abaplint/abaplint#4990, measured on 2.120.144,
// 2026-12-14, at v750 and v702), so TYPES left the gate that day. A private or
// protected ALIASES called through a reference it reports since 2.120.147
// (abaplint/abaplint#5126) - except in CALL METHOD ref->alias, where
// check_syntax checks no visibility at all, not even of a plain private
// method (measured on 2.120.147, 2026-12-17, v750 and v702). That form is
// why the ALIASES stay here.
//
// Deliberately limited to what can be decided from the source text alone:
// static access (`zcl_x=>member`) and instance access through a variable that
// is explicitly typed as the class under test. Anything reached dynamically or
// through a helper type is out of scope - the gate must not produce findings a
// developer cannot act on.
//
// `ALIASES` is a declaration with a visibility like any other, and a test
// class that calls a PRIVATE alias needs the same LOCAL FRIENDS statement as
// one that calls a private method - the class pool does not activate without
// it either. (Until 2026-09 the gate recorded neither TYPES nor ALIASES, which
// let the incident class this gate was WRITTEN for - it reaches a private
// type - pass here and fail on a real system; the TYPES half is
// check_syntax's since 2026-12-14.)

import { globSync, readFileSync } from "fs";
import { basename, join } from "path";
import { fileURLToPath } from "url";

// cwd-independent on purpose - see assertion-gate.mjs, same failure mode
const ROOT = fileURLToPath(new URL("../../", import.meta.url));

const SECTIONS = { "PUBLIC SECTION": "PUBLIC", "PROTECTED SECTION": "PROTECTED", "PRIVATE SECTION": "PRIVATE" };

/* The declarations abaplint does not check the visibility of - see the
 * header. Everything else in a class definition is read past. */
const RECORDED = new Set(["ALIASES"]);
const DECLARING = /^(CLASS-METHODS|METHODS|CLASS-DATA|DATA|CONSTANTS|CLASS-EVENTS|EVENTS|TYPES|ALIASES)\b/;

function parseVisibility(source) {
  // member name (lower case) -> section, for the definition part of the global class
  const members = new Map();
  let section = null;
  let inDefinition = false;
  let structDepth = 0;
  // the keyword of the statement being read - a chain (`TYPES: a TYPE i,
  // b TYPE string.`) carries it on to its continuation lines
  let keyword = null;
  const record = (name) => {
    if (RECORDED.has(keyword) && section && !members.has(name.toLowerCase())) {
      members.set(name.toLowerCase(), section);
    }
  };
  for (const raw of source.split("\n")) {
    const line = raw.trim().toUpperCase();
    if (!inDefinition) {
      if (/^CLASS\s+\S+\s+DEFINITION/.test(line)) {
        inDefinition = true;
        section = "PUBLIC";
      }
      continue;
    }
    if (line.startsWith("ENDCLASS")) break;
    const named = Object.keys(SECTIONS).find(s => line.startsWith(s));
    if (named) {
      section = SECTIONS[named];
      continue;
    }
    // the code half of the line: a period inside a trailing comment must not
    // end a statement
    const codeLine = line.replace(/".*$/, "").trim();
    const opens = DECLARING.exec(codeLine);
    if (opens) keyword = opens[1];
    /* A structured block - `TYPES: BEGIN OF ty_s_x, … END OF ty_s_x.` `BEGIN
     * OF <name>` IS the member; its components are not, because they are only
     * reachable through it. Reading them as members would put ordinary words
     * (`NAME`, `REF`, `DATA`) into the map with the block's visibility, and an
     * unrelated `=>name` in some test class would become a finding nobody can
     * act on. */
    const begin = codeLine.match(/^(?:(?:CLASS-)?(?:TYPES|DATA|CONSTANTS)\b(?:\s*:)?\s+)?BEGIN\s+OF\s+(?:ENUM\s+)?([A-Z_0-9]+)/);
    const end = /^END\s+OF\b/.test(codeLine);
    if (begin) {
      if (structDepth === 0) record(begin[1]);
      structDepth += 1;
    } else if (end) {
      if (structDepth > 0) structDepth -= 1;
    } else if (structDepth === 0) {
      /* The first element of a statement (`TYPES ty_a TYPE i` - the optional
       * colon makes the first element of a chain one too), or a continuation
       * line of a chain: `name TYPE ...` / the ALIASES form `name FOR
       * intf~name`. */
      const declared = codeLine.match(/^(?:CLASS-METHODS|METHODS|CLASS-DATA|DATA|CONSTANTS|CLASS-EVENTS|EVENTS|TYPES|ALIASES)\b(?:\s*:)?\s+([A-Z_0-9]+)/)
        || codeLine.match(/^([A-Z_0-9]+)\s+(?:TYPE|LIKE|FOR)\b/);
      if (declared) record(declared[1]);
    }
    if (codeLine.endsWith(".")) keyword = null;
  }
  return members;
}

function parseFriends(source, globalClass) {
  const friends = new Set();
  const pattern = new RegExp(`CLASS\\s+${globalClass}\\s+DEFINITION\\s+LOCAL\\s+FRIENDS\\s+([^.]+)\\.`, "gi");
  for (const match of source.matchAll(pattern)) {
    for (const name of match[1].split(/[\s,]+/)) {
      if (name) friends.add(name.toLowerCase());
    }
  }
  return friends;
}

function parseInheritingClasses(source, globalClass) {
  // a local class inheriting from the class under test sees PROTECTED members
  const heirs = new Set();
  const pattern = new RegExp(`CLASS\\s+([A-Z_0-9]+)\\s+DEFINITION[^.]*INHERITING\\s+FROM\\s+${globalClass}\\b`, "gi");
  for (const match of source.matchAll(pattern)) heirs.add(match[1].toLowerCase());
  return heirs;
}

function parseRefVariables(source, globalClass) {
  // variables explicitly typed as the class under test
  const vars = new Set();
  const typed = new RegExp(`([A-Z_0-9]+)\\s+(?:TYPE|LIKE)\\s+REF\\s+TO\\s+${globalClass}\\b`, "gi");
  for (const match of source.matchAll(typed)) vars.add(match[1].toLowerCase());
  const inlineNew = new RegExp(`DATA\\(([A-Z_0-9]+)\\)\\s*=\\s*NEW\\s+${globalClass}\\s*\\(`, "gi");
  for (const match of source.matchAll(inlineNew)) vars.add(match[1].toLowerCase());
  return vars;
}

function currentLocalClass(lines, upto) {
  // the local class whose IMPLEMENTATION or DEFINITION block contains line
  // `upto`. The DEFINITION half matters as much as the body: a private type
  // named in a test class's attribute declaration (`DATA mv_row TYPE
  // zcl_x=>ty_row.`) is the same activation error, and it used to be skipped
  // because only IMPLEMENTATION blocks were tracked. A `DEFINITION DEFERRED`
  // and a `DEFINITION LOCAL FRIENDS` statement open no block.
  let current = null;
  for (let i = 0; i <= upto; i++) {
    const line = lines[i].trim().toUpperCase();
    const start = line.match(/^CLASS\s+([A-Z_0-9]+)\s+(?:IMPLEMENTATION|DEFINITION)\b/);
    if (start && !/\bDEFERRED\b|\bLOCAL\s+FRIENDS\b/.test(line)) current = start[1].toLowerCase();
    else if (line.startsWith("ENDCLASS")) current = null;
  }
  return current;
}

/* One test class against its class under test. A function so the self-test
 * below can put synthetic sources through the SAME code path the real scan
 * uses - a self-test that exercised a copy of the logic would prove nothing
 * about the gate. */
function findingsFor(globalClass, definition, source) {
  const found = [];
  const members = parseVisibility(definition);
  const lines = source.split("\n");
  const friends = parseFriends(source, globalClass);
  const heirs = parseInheritingClasses(source, globalClass);
  const refVars = parseRefVariables(source, globalClass);

  const accessPatterns = [new RegExp(`${globalClass}=>([A-Z_0-9]+)`, "gi")];
  for (const variable of refVars) accessPatterns.push(new RegExp(`\\b${variable}->([A-Z_0-9]+)`, "gi"));

  for (let i = 0; i < lines.length; i++) {
    for (const pattern of accessPatterns) {
      pattern.lastIndex = 0;
      for (const match of lines[i].matchAll(pattern)) {
        const member = match[1].toLowerCase();
        const visibility = members.get(member);
        if (visibility !== "PRIVATE" && visibility !== "PROTECTED") continue;
        const local = currentLocalClass(lines, i);
        if (local === null) continue;
        if (friends.has(local)) continue;
        if (visibility === "PROTECTED" && heirs.has(local)) continue;
        found.push({ line: i + 1, local, member, visibility, globalClass });
      }
    }
  }
  return found;
}

/* Self-test: the detection, on sources written for it, before the tree is
 * scanned. A gate whose parser stops recognising a declaration goes SILENT -
 * it reports "no findings" over a member map that has lost the member, which
 * is the failure mode that let a private TYPE through for as long as this gate
 * has existed. A green run over the tree cannot tell that apart from a clean
 * tree; these cases can, and they cost microseconds.
 *
 * `expect` is `local:member` per finding, sorted. */
const SELF_TEST = [
  {
    name: "a private TYPES is abaplint's check_syntax now, not this gate's",
    definition: "CLASS zcl_x DEFINITION.\n  PUBLIC SECTION.\n  PRIVATE SECTION.\n    TYPES ty_row TYPE string.\nENDCLASS.",
    source: "CLASS ltcl DEFINITION FOR TESTING.\n  PRIVATE SECTION.\n    DATA mv_row TYPE zcl_x=>ty_row.\nENDCLASS.\nCLASS ltcl IMPLEMENTATION.\n  METHOD t. DATA lv TYPE zcl_x=>ty_row. ENDMETHOD.\nENDCLASS.",
    expect: [],
  },
  {
    name: "a private method is abaplint's check_syntax now, not this gate's",
    definition: "CLASS zcl_x DEFINITION.\n  PUBLIC SECTION.\n  PRIVATE SECTION.\n    CLASS-METHODS helper.\n    DATA mv_x TYPE i.\nENDCLASS.",
    source: "CLASS ltcl DEFINITION FOR TESTING.\nENDCLASS.\nCLASS ltcl IMPLEMENTATION.\n  METHOD t.\n    DATA(lo) = NEW zcl_x( ).\n    zcl_x=>helper( ).\n    lo->mv_x = 1.\n  ENDMETHOD.\nENDCLASS.",
    expect: [],
  },
  {
    name: "a private ALIASES called through a reference, no LOCAL FRIENDS",
    definition: "CLASS zcl_x DEFINITION.\n  PUBLIC SECTION.\n  PRIVATE SECTION.\n    ALIASES run FOR zif_x~run.\nENDCLASS.",
    source: "CLASS ltcl DEFINITION FOR TESTING.\nENDCLASS.\nCLASS ltcl IMPLEMENTATION.\n  METHOD t.\n    DATA(lo) = NEW zcl_x( ).\n    lo->run( ).\n  ENDMETHOD.\nENDCLASS.",
    expect: ["ltcl:run"],
  },
  {
    name: "the same, with the LOCAL FRIENDS statement that repairs it",
    definition: "CLASS zcl_x DEFINITION.\n  PUBLIC SECTION.\n  PRIVATE SECTION.\n    ALIASES run FOR zif_x~run.\nENDCLASS.",
    source: "CLASS zcl_x DEFINITION LOCAL FRIENDS ltcl.\nCLASS ltcl DEFINITION FOR TESTING.\nENDCLASS.\nCLASS ltcl IMPLEMENTATION.\n  METHOD t.\n    DATA(lo) = NEW zcl_x( ).\n    lo->run( ).\n  ENDMETHOD.\nENDCLASS.",
    expect: [],
  },
  {
    name: "a chained ALIASES: every element of the chain is a member",
    definition: "CLASS zcl_x DEFINITION.\n  PUBLIC SECTION.\n  PRIVATE SECTION.\n    ALIASES: run FOR zif_x~run,\n             stop FOR zif_x~stop.\nENDCLASS.",
    source: "CLASS ltcl DEFINITION FOR TESTING.\nENDCLASS.\nCLASS ltcl IMPLEMENTATION.\n  METHOD t.\n    DATA lo TYPE REF TO zcl_x.\n    lo->run( ).\n    lo->stop( ).\n  ENDMETHOD.\nENDCLASS.",
    expect: ["ltcl:run", "ltcl:stop"],
  },
  {
    name: "a protected ALIASES is legal for a local class inheriting from the class under test",
    definition: "CLASS zcl_x DEFINITION.\n  PUBLIC SECTION.\n  PROTECTED SECTION.\n    ALIASES run FOR zif_x~run.\nENDCLASS.",
    source: "CLASS ltcl DEFINITION FOR TESTING INHERITING FROM zcl_x.\nENDCLASS.\nCLASS ltcl IMPLEMENTATION.\n  METHOD t.\n    DATA(lo) = NEW zcl_x( ).\n    lo->run( ).\n  ENDMETHOD.\nENDCLASS.",
    expect: [],
  },
  {
    name: "the parameters of a private method are no members - a public alias of the same name is fine",
    definition: "CLASS zcl_x DEFINITION.\n  PUBLIC SECTION.\n    ALIASES run FOR zif_x~run.\n  PRIVATE SECTION.\n    METHODS helper\n      IMPORTING\n        run TYPE string.\nENDCLASS.",
    source: "CLASS ltcl DEFINITION FOR TESTING.\nENDCLASS.\nCLASS ltcl IMPLEMENTATION.\n  METHOD t.\n    DATA(lo) = NEW zcl_x( ).\n    lo->run( ).\n  ENDMETHOD.\nENDCLASS.",
    expect: [],
  },
];

for (const testCase of SELF_TEST) {
  const got = findingsFor("zcl_x", testCase.definition, testCase.source)
    .map((f) => `${f.local}:${f.member}`)
    .sort();
  if (got.join(" ") !== [...testCase.expect].sort().join(" ")) {
    console.error(`Test class visibility: the gate's own self-test failed - "${testCase.name}"`);
    console.error(`  expected: ${testCase.expect.join(", ") || "(no finding)"}`);
    console.error(`  got:      ${got.join(", ") || "(no finding)"}`);
    console.error("");
    console.error("The detection changed. Until this case passes again, a green run over src/");
    console.error("says nothing - fix the parser, or the case if the expectation was wrong.");
    process.exit(1);
  }
}

const findings = [];

let scanned = 0;
for (const testFile of globSync(join(ROOT, "src/**/*.clas.testclasses.abap")).sort()) {
  scanned += 1;
  const globalClass = basename(testFile, ".clas.testclasses.abap");
  let definition;
  try {
    definition = readFileSync(testFile.replace(".clas.testclasses.abap", ".clas.abap"), "utf8");
  } catch {
    continue; // no class under test (e.g. an interface pool)
  }

  const source = readFileSync(testFile, "utf8");
  for (const f of findingsFor(globalClass, definition, source)) findings.push({ file: testFile, ...f });
}

if (findings.length > 0) {
  console.log("Local test classes reach a non-public ALIASES without LOCAL FRIENDS:");
  console.log("");
  for (const f of findings) {
    console.log(`  ${f.file}:${f.line}`);
    console.log(`    ${f.local} reads ${f.visibility} ${f.member} of ${f.globalClass}`);
  }
  console.log("");
  const needed = new Map();
  for (const f of findings) needed.set(`${f.globalClass}|${f.local}`, f);
  console.log("Add before the IMPLEMENTATION block of the test class:");
  for (const f of needed.values()) {
    console.log(`  CLASS ${f.globalClass} DEFINITION LOCAL FRIENDS ${f.local}.`);
  }
  process.exit(1);
}

// zero scanned files means the glob found nothing - see assertion-gate.mjs
if (scanned === 0) {
  console.error("Test class visibility: no test classes found - nothing was checked");
  process.exit(1);
}

console.log(
  `Test class visibility: no findings (${scanned} test class file(s), `
  + `${SELF_TEST.length} self-test case(s) passed).`,
);
