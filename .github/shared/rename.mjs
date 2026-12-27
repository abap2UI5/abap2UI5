#!/usr/bin/env node
/*
 * rename.mjs - the namespace rename of an abap2UI5 addon, the same mechanism
 * abap2UI5 itself has (build-rename workflow, .github/abaplint/rename.jsonc):
 * `abaplint --rename` turns every z2ui5_ object into <prefix>..., where the
 * prefix is a customer name (ZMYUI5 -> zmyui5_) or a registered namespace
 * (/CA2UI5/ -> /ca2ui5/), at most 10 characters either way. A namespace
 * counts one less than it has: its two slashes put as much in front of a
 * name as the "_" after a customer name (/ca2ui5/ and zca2ui5_ are both 8),
 * so /CA2UI5/ counts 7 - and has at most 10 with its slashes all the same.
 *
 * What an addon adds to the core's mechanism: the result has to run on a
 * RENAMED abap2UI5 (and on the renamed addons it builds on), so every
 * reference to them is renamed with the same prefix. abaplint renames only
 * the objects of its own files - dependencies stay as they are - so this
 * script clones the abap2UI5 repositories the addon depends on (the
 * abap2UI5 / abap2UI5-addons entries of abaplint.jsonc, and theirs in turn)
 * into .github/abaplint/rename-deps, renames them together with src/, and
 * keeps only src/. Rename abap2UI5 and every addon of an installation with
 * the same name.
 *
 * A renamed ICF node moves below a node of the namespace (z2ui5_rfc ->
 * /sap/bc/z2ui5/rfc/), which abaplint adds. That node is abap2UI5's: its
 * renamed variant delivers it (/sap/bc/z2ui5/ in standard-#z2ui5#), so the
 * addon's copy - the same object - is left out; in the addon's package the
 * pull would take it over, and an uninstall delete it. The nodes of a BSP
 * (/sap/bc/ui5_ui5/z2ui5/, /sap/bc/bsp/z2ui5/) come with abap2UI5's own BSP
 * only: against a source without it (its 702 branch) the addon keeps them.
 *
 * A BSP application (WAPA) is renamed with its page files, its MIME folder
 * and the URLs of its renamed ICF nodes inside the pages. The rest of a page
 * is text to abaplint: a class name or the URL of the abap2UI5 service a
 * page names stays - derive both in the page, or keep the BSP in renameSkip.
 *
 * After the rename it checks what abaplint does not:
 *   - the length of every renamed object (CLAS/INTF/PROG/DTEL/DOMA/TTYP 30,
 *     a transparent table 16, a message class 20, an ICF node and a BSP 15,
 *     a function group 26, a function module 30, a Gateway project 30)
 *   - every object is renamed: one that keeps its old name - a type this
 *     script does not hand to abaplint - fails the run with its files, unless
 *     renameSkip names it. Authorization objects and fields (SUSO, AUTH) keep
 *     theirs on purpose, their 10 characters take no prefix; they are listed
 *   - the interface of a function module: abaplint renames a table or data
 *     element where ABAP code names it, not where the module's interface in
 *     the .fugr.xml (and the comment block abapGit writes into its source)
 *     does - this script renames those, and fails on a name it left behind
 *   - string literals: --rename rewrites references, never a literal, so a
 *     literal naming a renamed object would look up the ORIGINAL one in the
 *     renamed installation (production code only, test classes excluded)
 *
 *   node .github/scripts/rename.mjs                 the check (npm run rename):
 *        the worst-case prefix the addon allows (package.json
 *        config.renameMaxLength, default 10 - the core's limit)
 *   node .github/scripts/rename.mjs --name ZMYUI5 --out <dir>
 *        the build-rename workflow: the renamed src/ plus .abapgit.xml and
 *        LICENSE in <dir> - a folder of its own: --out refuses the
 *        repository, a folder above it, and the folders the run reads
 * A dependency is cloned at the commit its repository pins in
 * .github/deps.json ({ "owner/repo": { "branch", "sha" } }, written by
 * bump-deps) when that branch is the one abaplint.jsonc names - the commit
 * the lint and CI read, not the tip of the branch. Without a pin, the tip.
 * A clone's own dependencies follow the pins of that clone.
 *
 *   RENAME_DEPS_FROM=<dir> npm run rename
 *        a dependency <dir>/<repository> holds is copied from there instead
 *        of cloned - to check a change that spans several repositories
 *
 * package.json "config" - every key optional, an addon with src/ and
 * abaplint.jsonc at its root needs none:
 *   renameMaxLength     the longest name the repository allows (default 10)
 *   renameMaxLengthWhy  why it is lower than 10, in the refusal of a longer one
 *   renameSource        the folder of the ABAP sources (default "src")
 *   renameLint          the lint config whose dependencies and syntax the run
 *                       takes (default abaplint.jsonc / abaplint.json at the
 *                       root)
 *   renameOwn           a regular expression for the repository's own objects
 *                       that are not z2ui5_ ones, the part to keep in its one
 *                       group: "^z((?:cl|cx|if)_.*)$" renames zcl_app_001 to
 *                       zmyui5_cl_app_001 or /ca2ui5/cl_app_001
 *   renameSkip          { "<folder or file below the root>": "<why>" } - what
 *                       abaplint cannot rename yet (an object type without a
 *                       renamer, code that needs one): neither renamed nor
 *                       delivered, and every run lists it with its reason
 *   renameLiteralsRewrite "<why>" - abaplint rewrites the original names in
 *                       every string literal and template as well (its
 *                       rename.literals): for code that names its own objects
 *                       in literals and is not written by hand - the model
 *                       provider class SEGW generates. Listed on every run
 *   renameLiterals      { "<literal>": "<why>" } - a literal the check would
 *                       report that cannot be derived yet (it names what
 *                       renameSkip keeps, or is text shown to the user):
 *                       listed with its reason instead of failing the run
 *
 * ONE file, the same bytes in every repository that has a rename (under
 * .github/scripts/ or scripts/). Its source is .github/shared/rename.mjs in
 * abap2UI5/abap2UI5, whose `npm run check:shared` compares every copy and
 * whose tests (.github/scripts/shared-scripts.test.mjs) cover the exported
 * helpers below - change it there; the copies are pulled from it.
 */
import { execFileSync, spawnSync } from "node:child_process";
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, realpathSync, rmSync, statSync, writeFileSync } from "node:fs";
import { basename, dirname, isAbsolute, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

// ------------------------------------------------------------------ helpers
// exported for the tests in abap2UI5; nothing below runs on import

// the commit a dependency is pinned to: .github/deps.json of the repository
// whose abaplint config lists it - { "owner/repo": { "branch", "sha" } } -
// when the pinned branch is the one the config names (a config on another
// branch, a release tag, is not what the pin was taken from). A full sha
// only: git fetches a commit by its full name. undefined without one
export function pinnedRef(pins, url, branch) {
  const key = url.toLowerCase().replace(/\.git$/, "").replace(/\/$/, "").replace(/^.*github\.com[/:]/, "");
  const entry = Object.entries(pins ?? {}).find(([k]) => k.toLowerCase() === key)?.[1];
  if (!entry || typeof entry.sha !== "string" || !/^[0-9a-f]{40}$/i.test(entry.sha)) return undefined;
  if (entry.branch && branch && entry.branch !== branch) return undefined;
  return entry.sha;
}

// the pins of a repository folder (.github/deps.json), {} without
function pinsOf(dir) {
  const file = join(dir, ".github", "deps.json");
  if (!existsSync(file)) return {};
  try {
    return JSON.parse(readFileSync(file, "utf8"));
  } catch {
    return {};
  }
}

// abaplint.jsonc is JSON with comments and trailing commas. An unterminated
// block comment is an error, not the end of the file: the loop used to
// restart at 0 on it (indexOf -1, plus 1) and never came back
export function parseJsonc(text, file = "JSONC") {
  let out = "";
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (c === '"') {
      let j = i + 1;
      while (j < text.length && text[j] !== '"') j += text[j] === "\\" ? 2 : 1;
      out += text.slice(i, j + 1);
      i = j;
    } else if (c === "/" && text[i + 1] === "/") {
      while (i < text.length && text[i] !== "\n") i++;
      out += "\n";
    } else if (c === "/" && text[i + 1] === "*") {
      const end = text.indexOf("*/", i + 2);
      if (end === -1) throw new Error(`${file}: a /* comment is never closed`);
      i = end + 1;
    } else {
      out += c;
    }
  }
  return JSON.parse(out.replace(/,(\s*[}\]])/g, "$1"));
}

export const readJsonc = (file) => parseJsonc(readFileSync(file, "utf8"), file);

// the name -> the prefix that takes the place of z2ui5_. The rules of
// abap2UI5/distributions and of the build-rename workflows: a customer name
// does not end in "_" (the "_" is added, and tools/bsp_rename reads a "__"
// prefix as the name WITH its separator)
export function prefixOf(name, maxLength = 10, why = "") {
  const ns = String(name).toLowerCase();
  let prefix;
  if (/^[a-z][a-z0-9_]*$/.test(ns)) {
    if (ns === "z2ui5") throw new Error(`'${name}' is the original name - nothing to rename`);
    if (ns.endsWith("_")) throw new Error(`'${name}' ends in '_' - give the name without it (ZMYUI5, not ZMYUI5_), the '_' is added`);
    prefix = `${ns}_`;
  } else if (/^\/[a-z0-9][a-z0-9_]*\/$/.test(ns)) {
    prefix = ns;
  } else {
    throw new Error(`invalid name '${name}' - a customer name (letter + letters/digits/underscore, e.g. ZMYUI5) or a namespace with both slashes (e.g. /CA2UI5/)`);
  }
  // what it puts in front of a name, less one: the "_" of a customer name, one
  // of the two slashes of a namespace (/ca2ui5/ is as long as zca2ui5_)
  const length = prefix.length - 1;
  if (!prefix.endsWith("_") && prefix.length > 10) {
    throw new Error(`'${name}' has ${prefix.length} characters - a namespace has at most 10, slashes included`);
  }
  if (length > maxLength) {
    const counted = prefix.endsWith("_") ? `${length} characters` : `${prefix.length} characters (${length} - a namespace counts one less)`;
    throw new Error(`'${name}' has ${counted}, this repository allows at most ${maxLength} (package.json config.renameMaxLength${why ? ` - ${why}` : ""})`);
  }
  return prefix;
}

// --out is deleted before it is written: refuse the repository itself, every
// folder above it, and anything overlapping a folder the run reads or writes
// (`--out .` used to wipe the checkout, `--out src` the sources)
export function outRefusal(dir, root, keep) {
  const inside = (a, b) => {
    const r = relative(b, a);
    return r === "" || (!r.startsWith("..") && !isAbsolute(r));
  };
  if (inside(root, dir)) return `--out ${dir} is the repository or a folder above it`;
  for (const k of keep) {
    if (inside(dir, k) || inside(k, dir)) return `--out ${dir} overlaps ${relative(root, k) || "."}, which the rename reads or writes`;
  }
  return undefined;
}

// the renamed tree: abaplint writes <output>/<file relative to the config's
// folder> (2.120.122 on), before that <output>/<path with the config's folder
// cut off> - the same thing for a config at the root, which this script
// writes. The absolute layout (a config outside the root, abaplint up to
// 2.120.121) is still looked for, so an output an older run left is found
export function renamedSource(output, root, source) {
  for (const dir of [join(output, source), join(output, resolve(root, source))]) {
    if (existsSync(dir) && statSync(dir).isDirectory()) return dir;
  }
  return undefined;
}

// FUGR and FUNC: a function group, and its modules - abaplint renames a
// module as FUNC, in its group (@abaplint/cli 2.120.144). IWPR, IWMO and
// IWSV: a Gateway project, model and service; the model's registration
// (IWOM) and the service's (IWSG) are renamed with them. DDLS, BDEF, SRVD,
// SRVB, G4BA, SAPC, SAMC and SMIM: CDS entities, behavior definitions,
// service definitions and bindings, event bindings, APC applications, AMC
// channels and MIME objects (@abaplint/cli 2.120.141) - abaplint checks the
// length of their new names itself. WAPA: a BSP application
// (@abaplint/cli 2.120.121). HTTP, SCO2 and SIA6: an HTTP service of ABAP
// Cloud, its inbound service and that one's IAM app (@abaplint/cli
// 2.120.124), the references between them included. SUSO and AUTH are left
// out (KEEPS_NAME): an authorization object or field has 10 characters, no
// prefix fits in front
const TYPES = "CLAS|INTF|TABL|DTEL|DOMA|TTYP|PROG|MSAG|SICF|WAPA|FUGR|FUNC|IWPR|IWMO|IWSV|DDLS|BDEF|SRVD|SRVB|G4BA|SAPC|SAMC|SMIM|HTTP|SCO2|SIA6";
const KEEPS_NAME = ["SUSO", "AUTH"];

// the longest name of each object type; a table's depends on its class (main).
// A BSP has the 15 characters of the ICF node it is served by, namespace
// included - the limit tools/bsp_rename of abap2UI5 takes as well
const LIMIT = { CLAS: 30, INTF: 30, PROG: 30, DTEL: 30, DOMA: 30, TTYP: 30, MSAG: 20, SICF: 15, WAPA: 15, FUGR: 26, IWPR: 30, IWMO: 32, IWSV: 35 };

export function nameLimit(type, transparent = false) {
  if (type === "TABL") return transparent ? 16 : 30;
  return LIMIT[type];
}

// the objects whose files still carry an original name after the rename, from
// the file names: every file of an object counts (a page of a BSP, the source
// of a class), whatever its type - an object type missing in TYPES used to
// stay behind while the run reported 0 issues. "keeps" marks the types that
// have to keep it
export function leftBehind(files, isOwn) {
  const found = new Map();
  for (const file of files) {
    const m = basename(file).match(/^([^.]+)\.([a-z0-9]{4})\./i);
    if (!m) continue;
    const type = m[2].toUpperCase();
    const name = m[1].replace(/#/g, "/").split(" ")[0];
    if (type === "DEVC" || !isOwn(name)) continue;
    const key = `${type} ${name.toUpperCase()}`;
    if (!found.has(key)) found.set(key, { type, name: name.toUpperCase(), files: [], keeps: KEEPS_NAME.includes(type) });
    found.get(key).files.push(file);
  }
  return [...found.values()];
}

// the global.exclude pattern of one renameSkip path (below the root; a folder
// ends with "/"). abaplint tests it against the ABSOLUTE file name, so a
// pattern holding the root made the run config machine-specific. This one
// names the path from the root on: it matches "<anything>/<path>", except
// where the folder in front is a clone the run loads besides the root's own
// files - .github/abaplint/rename-deps/<folder> (the abap2UI5 sources) or
// abaplint's own temporary clone of a url dependency (abaplint-<6 chars>) -
// which the absolute pattern never matched either
const ESCAPE = (t) => t.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
export function skipPattern(path, isDir) {
  const rel = path.replace(/^\/+/, "").replace(/\/$/, "");
  return `(?<!/\\.github/abaplint/rename-deps/[^/]+|/abaplint-[A-Za-z0-9]{6})/${ESCAPE(rel)}${isDir ? "/" : "$"}`;
}

// the text pieces of one line of ABAP that are string literals: nothing after
// a `"` comment, nothing of a `*` comment line, of a string template the text
// outside its `{ ... }` - and the literals inside an embedded expression, which
// is code like any other (`|{ get( `Z2UI5_CL_A` ) }|`)
export function literalsOf(line) {
  if (line.startsWith("*")) return [];
  const out = [];
  // each reads from `i` on and answers where the caller goes on
  const code = (i, embedded) => {
    while (i < line.length) {
      const c = line[i];
      if (c === '"') return line.length;
      if (embedded && c === "}") return i + 1;
      if (c === "`" || c === "'") i = literal(i + 1, c);
      else if (c === "|") i = template(i + 1);
      else i++;
    }
    return i;
  };
  const literal = (i, quote) => {
    let body = "";
    while (i < line.length && (line[i] !== quote || line[i + 1] === quote)) {
      body += line[i];
      i += line[i] === quote ? 2 : 1;
    }
    out.push(body);
    return i + 1;
  };
  const template = (i) => {
    let text = "";
    while (i < line.length && line[i] !== "|") {
      if (line[i] === "\\") {
        text += line[i + 1] ?? "";
        i += 2;
      } else if (line[i] === "{") {
        out.push(text);
        text = "";
        i = code(i + 1, true);
      } else {
        text += line[i++];
      }
    }
    out.push(text);
    return i + 1;
  };
  code(0, false);
  return out;
}

// the run config. It sits at the ROOT, so every path in it is relative to the
// root and the output lands at <output>/<source> in every abaplint version
// (2.120.122 resolves the output paths relative to the config's folder: a
// config in .github/abaplint put the renamed tree into .github/src). The
// addon's global.exclude patterns are regular expressions on the file name
// and go through unchanged
// the object an abapGit file holds: its name and type. An ICF node's file is
// its name padded to 15 characters and a 25-character hash; a name of exactly
// 15 leaves no space before the hash (@abaplint/cli 2.120.122 renames them so),
// so there the name is the first 15 characters, not everything up to a space
export function objectOf(file) {
  const m = basename(file).match(/^(.+?)\.([a-z0-9]{4})\.xml$/);
  if (!m) return undefined;
  const raw = m[1].replace(/#/g, "/");
  const name = m[2] === "sicf" && raw.length === 40 ? raw.slice(0, 15).trimEnd() : raw.split(" ")[0];
  return { name, type: m[2].toUpperCase(), file };
}

// whether abap2UI5's renamed variant delivers the ICF node of the namespace
// at this URL: /sap/bc/<node>/ always; one below another folder - the
// /sap/bc/ui5_ui5/<node>/ and /sap/bc/bsp/<node>/ of a BSP - when a node of
// abap2UI5's sources (their URLs, before the rename) moves there with it, as
// /sap/bc/ui5_ui5/sap/z2ui5/ does. The 702 branch has no BSP and so neither
export function namespaceNodeDelivered(url, node, coreUrls) {
  const parent = url.toLowerCase().replace(/\/$/, "").slice(0, -node.length);
  if (parent === "/sap/bc/") return true;
  return coreUrls.some((u) => u.toLowerCase().replace(/[^/]+\/?$/, "") === `${parent}sap/`);
}

// the URL in an abapGit .sicf.xml
export const icfUrl = (xml) => /<URL>([^<]*)<\/URL>/.exec(xml)?.[1] ?? "";

// the names abaplint left in the interface of the function modules of a
// group: the parameter types in its .fugr.xml (<TYP>, <DBFIELD>, ...) and
// the comment block abapGit writes at the top of a module's source (*"
// lines). renames maps an original name to its new one, both upper case;
// a name is replaced only as a whole word (Z2UI5_S_REQ, not in
// Z2UI5_S_REQUEST), where a function group file has it
export function renameFunctionInterface(text, renames, xml) {
  if (renames.size === 0) return text;
  const names = [...renames.keys()].sort((a, b) => b.length - a.length).map((n) => n.replace(/[.*+?^${}()|[\]\\/]/g, "\\$&"));
  const re = new RegExp(`(?<![A-Za-z0-9_/])(${names.join("|")})(?![A-Za-z0-9_])`, "gi");
  const swap = (part) => part.replace(re, (found) => {
    const to = renames.get(found.toUpperCase());
    return found === found.toUpperCase() ? to : to.toLowerCase();
  });
  if (xml) return swap(text);
  return text.split("\n").map((line) => (line.startsWith('*"') ? swap(line) : line)).join("\n");
}

// the name of a Gateway model or service is its technical name, blanks and
// a four-digit version ("Z2UI5_FOO_SRV<blanks>0001"); the catch-all would
// carry the blanks into the new name and push the version out of its
// column. abaplint takes the new name without them and keeps the version
const GATEWAY = { type: "IWMO|IWSV", oldName: "^z2ui5_(\\S+) +\\d{4}$" };

const CLONE_TESTS = "rename-deps/.*\\.testclasses\\.abap$";

// the API dependencies an addon or abap2UI5 lints with, the widest first;
// any other comes after them
const WIDTH = [
  "abapedia/steampunk-2305-api",
  "abapedia/steampunk-2305-api-intersect-702",
  "open-abap/open-abap-core",
  "abaplint/deps",
];
export function width(url) {
  const key = String(url ?? "").toLowerCase().replace(/\.git$/, "").replace(/\/$/, "").replace(/^.*github\.com[/:]/, "");
  const at = WIDTH.indexOf(key);
  return at === -1 ? WIDTH.length : at;
}

// the new names abaplint refused as too long for their object type: it lists
// every one, indented below "Error: Name not allowed"; an older one stopped
// at the first, after a "Renaming <type> <old> -> <new>" line
export function tooLongNames(log) {
  const lines = log.split("\n");
  const at = lines.findIndex((l) => l.includes("Error: Name not allowed"));
  const names = [];
  if (at >= 0) {
    for (const l of lines.slice(at + 1)) {
      if (!/^\s+\S/.test(l) || /^\s+at /.test(l)) break;
      names.push(l.trim().replace(/\s+/g, " "));
    }
  }
  if (names.length > 0) return names;
  const last = lines.filter((l) => l.startsWith("Renaming ")).at(-1);
  return last ? [last.replace(/^Renaming /, "").replace(/\s+/g, " ")] : [];
}

export function runConfig({ source, deps = [], skipped = [], others = [], prefix, renameOwn, own = {}, output, literals = false }) {
  const config = {
    global: {
      files: [`/${source}/**/*.*`, ...deps.map(([folder, glob]) => `/.github/abaplint/rename-deps/${folder}${glob}`)],
      ...(skipped.length > 0 ? { exclude: skipped } : {}),
      // what the addon's lint leaves alone, the rename's checks do as well:
      // the classes SEGW generates implement nothing of their interfaces,
      // and noIssues names what abaplint cannot parse (dynamic EML)
      ...Object.fromEntries(Object.entries(own.global ?? {}).filter(([key]) => key.startsWith("skipGenerated"))),
      // the test classes of a clone test the clone, not the addon: a clone's
      // branch head may already follow the next abap2UI5 release while the
      // addon pins the last one (ui-toolkit's fake client without
      // window_bind_tab next to abap2UI5 1.152.0)
      noIssues: [...(own.global?.noIssues ?? []), CLONE_TESTS],
    },
    // abaplint takes the first definition of an object, and the run checks
    // the sources of every clone along with the addon's: the wider API
    // first, whoever lists it (WIDTH), then by level. Neither the addon's
    // nor the clones' list wins as a whole: rap-runtime needs its own
    // steampunk-2305-api before abap2UI5's steampunk-2305-api-intersect-702
    // (get_ddic_fixed_values), connector-http abap2UI5's intersect before
    // its own abaplint/deps (kernel_errid of cx_root)
    dependencies: [...others].sort((a, b) => width(a.url) - width(b.url) || a.level - b.level).map(({ level: _level, ...d }) => d),
    rename: {
      output,
      ...(literals ? { literals: true } : {}),
      // a page of a BSP follows the ICF nodes this run renames
      urls: true,
      patterns: [
        { ...GATEWAY, newName: `${prefix}$1` },
        { type: TYPES, oldName: "^z2ui5_(.*)$", newName: `${prefix}$1` },
        ...(renameOwn ? [{ type: TYPES, oldName: renameOwn, newName: `${prefix}$1` }] : []),
      ],
    },
    // the addon's own syntax settings - its errorNamespace decides what an
    // unknown type is, as in its main lint
    syntax: own.syntax ?? { version: "v750", errorNamespace: "." },
    rules: {
      begin_end_names: true,
      check_ddic: true,
      check_include: true,
      check_syntax: true,
      global_class: true,
      implement_methods: true,
      method_implemented_twice: true,
      parser_error: true,
      superclass_final: true,
      unknown_types: true,
      xml_consistency: true,
    },
  };
  // what the addon's own lint leaves out (abaplint.jsonc global.exclude, e.g.
  // a package for another target) is renamed like everything else, but not
  // checked here either: every rule skips it
  const excluded = own.global?.exclude ?? [];
  if (excluded.length > 0) {
    for (const rule of Object.keys(config.rules)) config.rules[rule] = { exclude: [...excluded] };
  }
  return config;
}

// ---------------------------------------------------------------------- main
function main() {
  // the repository root: the nearest folder above this file with a
  // package.json - .github/scripts/ in the addons, scripts/ where a
  // repository keeps every script there
  const ROOT = (() => {
    let dir = dirname(fileURLToPath(import.meta.url));
    while (!existsSync(join(dir, "package.json")) && dirname(dir) !== dir) dir = dirname(dir);
    return dir;
  })();
  const BASE = join(ROOT, ".github/abaplint");
  const DEPS = join(BASE, "rename-deps");
  const OUTPUT_REL = ".github/abaplint/output";
  const OUTPUT = join(ROOT, OUTPUT_REL);
  // at the root on purpose (runConfig above), and removed after the run
  const RUN_CONFIG = join(ROOT, ".rename_run.json");

  const args = process.argv.slice(2);
  const arg = (name) => {
    const i = args.indexOf(name);
    return i >= 0 ? args[i + 1] : undefined;
  };
  const fail = (msg) => {
    console.error(`rename: ${msg}`);
    process.exit(1);
  };

  // -------------------------------------------------------------- the prefix
  const pkg = JSON.parse(readFileSync(join(ROOT, "package.json"), "utf8"));
  const cfg = pkg.config ?? {};
  const maxLength = Number(cfg.renameMaxLength ?? 10);
  const SOURCE = cfg.renameSource ?? "src";
  const SRC = join(ROOT, SOURCE);
  const SKIP = cfg.renameSkip ?? {};
  const KNOWN_LITERALS = cfg.renameLiterals ?? {};
  // the objects the rename takes: abap2UI5's z2ui5_ ones, and the repository's
  // own when they are named otherwise
  const OWN = [/^z2ui5_(.*)$/i, ...(cfg.renameOwn ? [new RegExp(cfg.renameOwn, "i")] : [])];
  const isOwn = (name) => OWN.some((re) => re.test(name));
  let prefix;
  const name = arg("--name");
  if (name === undefined) {
    // the worst case: a customer name of maxLength characters
    prefix = "z".padEnd(maxLength, "x") + "_";
  } else {
    try {
      prefix = prefixOf(name, maxLength, cfg.renameMaxLengthWhy);
    } catch (e) {
      fail(e.message);
    }
  }

  // decided before anything is cloned or deleted
  const out = arg("--out");
  if (args.includes("--out")) {
    if (!out) fail("--out needs a folder");
    if (name === undefined) fail("--out delivers a rename: give the name with --name (ZMYUI5, /CA2UI5/)");
    const why = outRefusal(resolve(ROOT, out), ROOT, [SRC, BASE, join(ROOT, ".git"), join(ROOT, "node_modules")]);
    if (why) fail(why);
  }

  // ----------------------------------------------------- config and sources
  function lintConfig(dir, file) {
    if (file !== undefined) return readJsonc(join(dir, file));
    for (const f of ["abaplint.jsonc", "abaplint.json"]) {
      if (existsSync(join(dir, f))) return readJsonc(join(dir, f));
    }
    return { dependencies: [] };
  }

  // anchored: only a repository of the two orgs on github.com itself, never a
  // URL that merely contains that path on some other host
  const isAbap2UI5 = (url) => /^https:\/\/github\.com\/abap2ui5(-addons)?\//i.test(url ?? "");
  const repoKey = (url) => url.toLowerCase().replace(/\.git$/, "").replace(/\/$/, "");
  const ownUrl = (() => {
    try {
      return repoKey(execFileSync("git", ["remote", "get-url", "origin"], { cwd: ROOT, encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }).trim()
        .replace(/^.*github\.com[/:]/, "https://github.com/"));
    } catch {
      return "";
    }
  })();

  // clone the abap2UI5 sources, transitively; everything else stays a plain
  // abaplint dependency
  rmSync(DEPS, { recursive: true, force: true });
  mkdirSync(DEPS, { recursive: true });
  let own;
  try {
    own = lintConfig(ROOT, cfg.renameLint);
  } catch (e) {
    fail(e.message);
  }
  const cloned = new Map(); // key -> folder name
  // key -> the dependency's files glob below src/ - a branch can hold packages
  // the lint leaves out
  const clonedFiles = new Map();
  // the abap2UI5 core is always src/00-02, whatever the addon's config says:
  // its src/03 (the ICF handler on IF_HTTP_EXTENSION, the BSP Z2UI5, the SICF
  // node) is not in the API dependency an addon lints with, so in global.files
  // it fails the run (IF_HTTP_EXTENSION unknown) - and no addon references it,
  // the core renames its BSP and SICF node with tools/bsp_rename, and the
  // renamed clone is thrown away anyway
  const CORE = "https://github.com/abap2ui5/abap2ui5";
  const srcGlob = (key, files) => {
    if (key === CORE) return "/src/0[0-2]/**/*.*";
    return typeof files === "string" && files.startsWith("/src/") ? files : "/src/**/*.*";
  };
  const others = new Map(); // key -> dependency entry
  const ownPins = pinsOf(ROOT);
  const queue = (own.dependencies ?? []).map((d) => ({ ...d, level: 0, pins: ownPins }));
  while (queue.length > 0) {
    const d = queue.shift();
    if (!d.url) continue;
    const key = repoKey(d.url);
    // some configs list the repository itself - it is src/ already
    if (key === ownUrl || (ownUrl === "" && key.split("/").at(-1) === basename(ROOT).toLowerCase())) continue;
    if (!isAbap2UI5(d.url)) {
      if (!others.has(key)) others.set(key, { url: d.url, ...(d.branch ? { branch: d.branch } : {}), files: d.files, level: d.level });
      continue;
    }
    if (cloned.has(key)) continue;
    const folder = key.split("/").at(-1);
    const target = join(DEPS, folder);
    const local = process.env.RENAME_DEPS_FROM
      ? readdirSync(process.env.RENAME_DEPS_FROM).find((n) => n.toLowerCase() === folder)
      : undefined;
    if (local !== undefined && existsSync(join(process.env.RENAME_DEPS_FROM, local, "src"))) {
      console.log(`rename: copy ${join(process.env.RENAME_DEPS_FROM, local)}`);
      mkdirSync(target, { recursive: true });
      cpSync(join(process.env.RENAME_DEPS_FROM, local, "src"), join(target, "src"), { recursive: true });
      for (const f of ["abaplint.jsonc", "abaplint.json"]) {
        if (existsSync(join(process.env.RENAME_DEPS_FROM, local, f))) cpSync(join(process.env.RENAME_DEPS_FROM, local, f), join(target, f));
      }
    } else {
      const sha = pinnedRef(d.pins, d.url, d.branch);
      if (sha) {
        // the pinned commit, as the lint and CI read it - not the branch tip
        console.log(`rename: clone ${d.url} (${d.branch ?? "default"} @ ${sha.slice(0, 7)}, .github/deps.json)`);
        mkdirSync(target, { recursive: true });
        execFileSync("git", ["init", "--quiet", target], { stdio: "inherit" });
        execFileSync("git", ["-C", target, "fetch", "--quiet", "--depth", "1", d.url, sha], { stdio: "inherit" });
        execFileSync("git", ["-c", "advice.detachedHead=false", "-C", target, "checkout", "--quiet", "FETCH_HEAD"], { stdio: "inherit" });
      } else {
        const cloneArgs = ["-c", "advice.detachedHead=false", "clone", "--quiet", "--depth", "1", ...(d.branch ? ["--branch", d.branch] : []), d.url, target];
        console.log(`rename: clone ${d.url}${d.branch ? ` (${d.branch})` : ""}`);
        execFileSync("git", cloneArgs, { stdio: "inherit" });
      }
    }
    cloned.set(key, folder);
    clonedFiles.set(key, srcGlob(key, d.files));
    try {
      const pins = pinsOf(target);
      queue.push(...(lintConfig(target).dependencies ?? []).map((x) => ({ ...x, level: d.level + 1, pins })));
    } catch (e) {
      fail(e.message);
    }
  }

  // ---------------------------------------------------------- the abaplint run
  const walk = (dir) => readdirSync(dir).flatMap((n) => {
    const p = join(dir, n);
    return statSync(p).isDirectory() ? walk(p) : [p];
  });
  // an object two sources define (abap2UI5-ext took classes over from the core
  // releases before it) is kept from the first - src/, then the clones in
  // order - and deleted from the later clones: abaplint renames nothing while
  // any issue is open, a duplicate definition included
  const seen = new Set();
  for (const dir of [SRC, ...[...cloned.values()].map((f) => join(DEPS, f, "src"))].filter(existsSync)) {
    const mine = new Set();
    for (const f of walk(dir)) {
      const key = basename(f).split(".").slice(0, 2).join(".").toLowerCase();
      if (key.startsWith("package.")) continue;
      if (seen.has(key)) rmSync(f);
      else mine.add(key);
    }
    mine.forEach((k) => seen.add(k));
  }

  // what renameSkip names stays out of the run - abaplint renames nothing
  // while one of its files is open, and a file it does not read it cannot
  // half-rename either (an ICF node renamed, the BSP it serves not)
  for (const path of Object.keys(SKIP)) {
    if (!existsSync(join(ROOT, path))) fail(`config.renameSkip names ${path}, which does not exist`);
  }
  const skipped = Object.keys(SKIP).map((p) => skipPattern(p, statSync(join(ROOT, p)).isDirectory()));
  const config = runConfig({
    source: SOURCE,
    deps: [...cloned].map(([k, f]) => [f, clonedFiles.get(k)]),
    skipped,
    others: [...others.values()],
    prefix,
    renameOwn: cfg.renameOwn,
    own,
    output: OUTPUT_REL,
    literals: cfg.renameLiteralsRewrite !== undefined,
  });

  // `node <the cli>` rather than node_modules/.bin/abaplint: the .bin entry
  // is a shell script on Windows, which spawnSync cannot start - and a
  // program that did not start reported "0 issues"
  const cli = join(ROOT, "node_modules/@abaplint/cli/abaplint");
  if (!existsSync(cli)) fail(`${relative(ROOT, cli)} not found - run npm ci first`);
  console.log(`rename: z2ui5_ -> ${prefix}`);
  rmSync(OUTPUT, { recursive: true, force: true });
  writeFileSync(RUN_CONFIG, JSON.stringify(config, null, 2) + "\n");
  let run;
  try {
    run = spawnSync(process.execPath, [cli, RUN_CONFIG, "--rename"], { cwd: ROOT, encoding: "utf8", maxBuffer: 1 << 28 });
  } finally {
    rmSync(RUN_CONFIG, { force: true });
  }
  if (run.error) fail(`abaplint did not run: ${run.error.message}`);
  const log = `${run.stdout ?? ""}${run.stderr ?? ""}`;
  const issues = log.split("\n").filter((l) => /\[E\]|\[W\]/.test(l));
  for (const l of issues) console.error(l);
  if (log.includes("Error: Name not allowed")) {
    const names = tooLongNames(log);
    fail(`a new name is too long for its object type: ${names.join("; ")} - keep object names at 25 characters (30 minus the 5 a 10-character name adds)`);
  }
  if (issues.length > 0) fail(`abaplint found ${issues.length} issue(s) - it renames nothing while one is open`);
  if (run.status !== 0) {
    console.error(log.split("\n").slice(-20).join("\n"));
    fail(`abaplint ended with ${run.status ?? run.signal} and reported no issue - its output is above`);
  }

  // the renamed src/
  const srcOut = renamedSource(OUTPUT, ROOT, SOURCE);
  if (!srcOut) fail(`no renamed ${SOURCE}/ under ${OUTPUT_REL}`);

  // -------------------------------------------------------- what was renamed
  const original = new Set();
  // renameSkip included: a literal naming what stays behind is just as wrong
  for (const dir of [SRC, ...[...cloned.values()].map((f) => join(DEPS, f, "src"))]) {
    if (!existsSync(dir)) continue;
    for (const f of walk(dir)) {
      const o = objectOf(f);
      if (o && TYPES.split("|").includes(o.type) && isOwn(o.name)) original.add(o.name.toUpperCase());
    }
  }

  // the interface of the function modules: abaplint left the original names
  // of the tables and data elements it types its parameters with - every
  // renamed object, what renameSkip keeps excepted
  const kept = new Set();
  for (const path of Object.keys(SKIP)) {
    const p = join(ROOT, path);
    for (const f of statSync(p).isDirectory() ? walk(p) : [p]) {
      const o = objectOf(f);
      if (o) kept.add(o.name.toUpperCase());
    }
  }
  const renames = new Map();
  for (const n of original) {
    if (kept.has(n)) continue;
    const m = OWN.map((re) => re.exec(n)).find(Boolean);
    if (m) renames.set(n, `${prefix}${m[1]}`.toUpperCase());
  }
  for (const f of walk(srcOut)) {
    if (!/\.fugr\./.test(basename(f))) continue;
    const text = readFileSync(f, "utf8");
    const after = renameFunctionInterface(text, renames, f.endsWith(".xml"));
    if (after !== text) writeFileSync(f, after);
  }

  // the node of the namespace abaplint added above the renamed ICF nodes -
  // abap2UI5's own, which its renamed variant delivers (see the top)
  if (!prefix.endsWith("_")) {
    const node = prefix.slice(1, -1);
    const ownNodes = new Set(walk(SRC).map(objectOf).filter((o) => o?.type === "SICF").map((o) => o.name.toLowerCase()));
    const core = join(DEPS, basename(CORE), "src");
    const coreUrls = existsSync(core)
      ? walk(core).filter((f) => f.endsWith(".sicf.xml")).map((f) => icfUrl(readFileSync(f, "utf8")))
      : [];
    for (const f of walk(srcOut)) {
      const o = objectOf(f);
      if (o?.type !== "SICF" || o.name.toLowerCase() !== node || ownNodes.has(node)) continue;
      if (!namespaceNodeDelivered(icfUrl(readFileSync(f, "utf8")), node, coreUrls)) continue;
      rmSync(f);
      console.log(`rename: left out ${relative(srcOut, f)} - the ICF node /${node}/ of the namespace, abap2UI5's renamed variant delivers it`);
    }
  }

  const problems = [];
  for (const f of walk(srcOut)) {
    const o = objectOf(f);
    if (!o || !TYPES.split("|").includes(o.type)) continue;
    const limit = nameLimit(o.type, o.type === "TABL" && /<TABCLASS>TRANSP<\/TABCLASS>/.test(readFileSync(f, "utf8")));
    if (o.name.length > limit) {
      problems.push(`${relative(srcOut, f)}: ${o.type} ${o.name} has ${o.name.length} characters, at most ${limit}`);
    }
  }
  const unrenamed = leftBehind(walk(srcOut).map((f) => relative(srcOut, f)), isOwn);
  for (const o of unrenamed.filter((x) => !x.keeps)) {
    problems.push(`${o.type} ${o.name} was not renamed: ${o.files.join(", ")} - an object the rename has to leave out belongs in package.json config.renameSkip, with the reason`);
  }

  // literals naming a renamed object by its original name - the pieces of a
  // line that are string literals (literalsOf) and the test whether one NAMES
  // an object are the ones of abap2UI5's rename-literal-gate.mjs
  const NAMING = /^(?:\\(?:class|interface|type)=)?([a-z][a-z0-9_]*)(?:(?:~|=>|->|-)\S*)?$/i;
  const blocked = [];
  for (const f of walk(srcOut)) {
    if (!f.endsWith(".abap") || f.endsWith(".testclasses.abap")) continue;
    readFileSync(f, "utf8").split("\n").forEach((line, n) => {
      for (const lit of literalsOf(line)) {
        const word = lit.match(NAMING)?.[1].toUpperCase();
        if (word && original.has(word) && KNOWN_LITERALS[lit] !== undefined) {
          blocked.push(`${relative(srcOut, f)}:${n + 1}: the literal '${lit}' - ${KNOWN_LITERALS[lit]}`);
        } else if (word && original.has(word)) {
          problems.push(`${relative(srcOut, f)}:${n + 1}: the literal '${lit}' names ${word} - the rename does not rewrite a literal, derive the name from a typed reference`);
        }
      }
    });
  }

  for (const p of problems) console.error(p);
  if (problems.length > 0) {
    fail(`${problems.length} problem(s) in the renamed ${SOURCE}/`);
  }
  // what this rename does not cover, on every run - so nobody takes it for a
  // complete one
  for (const [path, why] of Object.entries(SKIP)) console.log(`rename: not renamed ${path} - ${why}`);
  for (const o of unrenamed.filter((x) => x.keeps)) console.log(`rename: ${o.type} ${o.name} keeps its name - 10 characters at most, no prefix fits`);
  if (cfg.renameLiteralsRewrite !== undefined) console.log(`rename: literals rewritten by abaplint - ${cfg.renameLiteralsRewrite}`);
  for (const b of blocked) console.log(`rename: kept ${b}`);
  const gaps = Object.keys(SKIP).length + blocked.length > 0 ? ` - ${Object.keys(SKIP).length} path(s) not renamed, ${blocked.length} literal(s) kept, listed above` : "";
  console.log(`rename: z2ui5_ -> ${prefix} - ${walk(srcOut).length} file(s), 0 issues${gaps}`);

  // ---------------------------------------------------------- the branch tree
  if (out !== undefined) {
    const dir = resolve(ROOT, out);
    rmSync(dir, { recursive: true, force: true });
    mkdirSync(dir, { recursive: true });
    cpSync(srcOut, join(dir, SOURCE), { recursive: true });
    for (const f of ["LICENSE", ".abapgit.xml"]) {
      if (existsSync(join(ROOT, f))) cpSync(join(ROOT, f), join(dir, f));
    }
    console.log(`rename: branch content in ${relative(ROOT, dir)}`);
  }
}

const invoked = (() => {
  try {
    return process.argv[1] !== undefined && realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url));
  } catch {
    return false;
  }
})();
if (invoked) main();
