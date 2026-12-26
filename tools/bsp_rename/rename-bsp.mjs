#!/usr/bin/env node
//
// rename-bsp.mjs - rename the abap2UI5 frontend BSP so it can be installed
// under a different name into the same SAP system (the way `frontend` is
// `Z2UI5` and `frontend-legacy-free` is `Z2UI5_V2`).
//
// The new name is either a plain name in the customer namespace (ZMYUI5) or
// a name in a registered /NS/ namespace:
//   * ZMYUI5      ->  BSP ZMYUI5,        handler ZMYUI5_CL_UI5_ICF_HANDLER
//   * /ABAPGIT/   ->  BSP /ABAPGIT/UI5,  handler /ABAPGIT/CL_UI5_ICF_HANDLER
//   * /ABAPGIT/X  ->  BSP /ABAPGIT/X,    handler /ABAPGIT/X_CL_UI5_ICF_HANDLER
// (the abapGit file-name spelling #abapgit#ui5 is accepted as input too)
//
// WHAT IS RENAMED (the deployment identity - the things that collide in the
// SAP system when you try to install a second copy):
//   * BSP application object .................. Z2UI5      -> <NEW>
//   * SICF service nodes (3x) ................. /sap/bc/z2ui5, /sap/bc/bsp/sap/z2ui5,
//                                               /sap/bc/ui5_ui5/sap/z2ui5
//   * SMIM folder URL ......................... /SAP/BC/BSP/SAP/Z2UI5
//   * ICF handler class ....................... Z2UI5_CL_UI5_ICF_HANDLER -> <NEW handler>
//   * manifest.json data source ............... /sap/bc/z2ui5  (points at the handler above)
//   * all on-disk file names .................. z2ui5.wapa.*, z2ui5_cl_ui5_icf_handler.*,
//                                               the SICF files (name field + URL hash);
//                                               "/" in namespaced object names becomes
//                                               "#" like abapGit serializes it
//
// For a namespaced name the SICF/SMIM paths follow the SAP convention for
// namespaced BSPs - the namespace replaces the "sap" path segment and is an
// ICF node of its own:
//   /sap/bc/bsp/sap/z2ui5      -> /sap/bc/bsp/abapgit/ui5
//   /sap/bc/ui5_ui5/sap/z2ui5  -> /sap/bc/ui5_ui5/abapgit/ui5
//   /sap/bc/z2ui5              -> /sap/bc/abapgit/ui5
// The namespace-level ICF nodes (/sap/bc/abapgit, ...) do not exist in a
// vanilla system, so the script GENERATES one extra .sicf.xml per parent
// node; abapGit creates them before the leaf nodes (alphabetical order).
// The /NS/ namespace itself must exist in the target system (SE03,
// changeable/with developer license) before pulling.
//
// WHAT IS KEPT unless --with-namespace (these are contracts with the abap2UI5
// *backend*; renaming them breaks the app unless the backend is renamed too):
//   * z2ui5_cl_ui5_http_handler ............... the backend framework class the handler calls
//     - unless --backend <prefix> names a backend renamed with the
//       build-rename workflow of abap2UI5/abap2UI5 (prefix zmyui5_ or
//       /ca2ui5/): then the handler calls <prefix>cl_ui5_http_handler, the class
//       that backend ships under
//   * the UI5 framework namespace `z2ui5` ..... z2ui5/core/*, z2ui5/cc/*, custom controls
//                                               z2ui5.cc.* and the resourceroots key.
//     (legacy-free proves this: it renamed the BSP to z2ui5_v2 but KEPT the
//      controls as `z2ui5.*` and mapped resourceroots `"z2ui5": "./cc/"`,
//      because the backend-generated view XML references the z2ui5 namespace.)
//
// The optional --with-namespace flag ALSO gives the BSP the UI5 identity of
// the renamed backend named with --backend (required with it): the
// component <ns>.Component, sap.app.id <ns>, the inbound <ns>-display with
// the semantic object <ns>, the resource roots and the embed control
// <ns>.embed.Container - <ns> derived from the backend's name
// (tools/app2abap/ui5-namespace.js: zmyui5_ -> zmyui5, /ca2ui5/ -> nsca2ui5).
// It is what lets two installations of different versions share one Fiori
// launchpad session without sharing a module. The backend has to be one the
// rename built with the same name (`npm run rename`, build-rename.yaml): its
// frontend bundle is generated under that namespace
// (.github/scripts/rename-frontend.mjs) - an unrenamed backend serves the
// z2ui5 bundle, which a renamed BSP does not find. The apps need no change:
// the frontend maps the names they write (z2ui5.cc, z2ui5/model/...) onto
// its own namespace (Lib.mapAppNamespace).
//
// Usage:
//   node rename-bsp.mjs [NEW_NAME] [options]
//
// Options:
//   --dir <paths>        comma-separated roots to process (default: "src/03")
//   --backend <prefix>   the handler calls <prefix>cl_ui5_http_handler, the backend
//                        renamed to that prefix (zmyui5_, /ca2ui5/ or #ca2ui5#)
//   --with-namespace     also give the BSP the UI5 identity of the --backend (see above)
//   --dry-run            show what would change, write nothing
//   --yes                skip the confirmation prompt
//   -h, --help           show this help
//
// Examples:
//   node rename-bsp.mjs ZMYUI5
//   node rename-bsp.mjs /abapgit/ --dry-run
//   node rename-bsp.mjs ZMYUI5 --backend zmyui5 --with-namespace --yes
//   node rename-bsp.mjs /abap2ui5/ --backend /abap2ui5/ --yes
//

import { readFile, writeFile, rename, readdir } from "node:fs/promises";
import { createHash } from "node:crypto";
import { join, basename, dirname } from "node:path";
import { createInterface } from "node:readline/promises";
import { createRequire } from "node:module";
import { stdin, stdout, argv, exit } from "node:process";
import { invokedDirectly } from "../../.github/scripts/lib/invoked-directly.mjs";

// The UI5 identity of a renamed installation - one rule for the BSP (here)
// and the frontend the backend serves (tools/app2abap/trans2abap.js).
const { deriveUi5Namespace, renameUi5Text } = createRequire(import.meta.url)(
  "../app2abap/ui5-namespace.js",
);

// ---------------------------------------------------------------------------
// The name that is currently baked into the repo.
// ---------------------------------------------------------------------------
const OLD_LO = "z2ui5";
const OLD_UP = "Z2UI5";
const OLD_HANDLER_LO = "z2ui5_cl_ui5_icf_handler";
// The backend class the handler calls. Kept unless --backend says otherwise.
const OLD_BACKEND_LO = "z2ui5_cl_ui5_http_handler";
// The backend's own rename (build-rename.yaml) allows a NAME of at most 10
// characters: a customer name (whose prefix then adds its "_", up to 11) or
// a namespace with both slashes (the prefix itself).
const MAX_BACKEND_NAME_LEN = 10;

// SICF on-disk file name layout used by abapGit: a 15-char left-justified
// ICF name field followed by a 25-char hash. The hash is the first 25 hex
// chars of SHA1 over the full ICF URL - e.g. sha1("/sap/bc/z2ui5/") starts
// with "aba643b150c02b2e28e7a7e17". Renaming the node changes its URL, so
// the hash must be recomputed from the renamed <URL> or abapGit re-serializes
// the service under a different file name after the pull (-> permanent diff).
const SICF_NAME_FIELD = 15;
const SICF_HASH_LEN = 25;

// Maximum length of an ICF service / BSP application name (for namespaced
// names this is the FULL name including the /NS/ slashes).
const MAX_NAME_LEN = 15;
// Maximum length of an ABAP class name (incl. namespace).
const MAX_CLASS_LEN = 30;
// Namespaces are registered with at most 8 characters between the slashes.
const MAX_NAMESPACE_LEN = 8;
// BSP object name used when only a namespace is given (/ABAPGIT/ -> /ABAPGIT/UI5).
const DEFAULT_NS_LEAF = "UI5";

// BSP pages (the z2ui5.wapa.<page> files under src/03/02) are stored in
// the abapGit WAPA page format: every line
// space-padded to exactly 255 characters, longer lines wrapped into 255-char
// chunks, no trailing newline (see tools/bsp/lib/page.mjs). A content edit
// changes line lengths, so edited page files must be re-padded afterwards.
const BSP_LINE_WIDTH = 255;

// ---------------------------------------------------------------------------
// Argument parsing
// ---------------------------------------------------------------------------
function parseArgs(args) {
  const opts = { dirs: ["src/03"], withNamespace: false, dryRun: false, yes: false, name: null, backend: null, help: false };
  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (a === "-h" || a === "--help") opts.help = true;
    else if (a === "--with-namespace") opts.withNamespace = true;
    else if (a === "--dry-run") opts.dryRun = true;
    else if (a === "--yes" || a === "-y") opts.yes = true;
    else if (a === "--dir") opts.dirs = (args[++i] || "").split(",").map((s) => s.trim()).filter(Boolean);
    else if (a === "--backend") opts.backend = args[++i] ?? "";
    else if (a.startsWith("-")) { console.error(`Unknown option: ${a}`); exit(2); }
    else if (opts.name === null) opts.name = a;
    else { console.error(`Unexpected argument: ${a}`); exit(2); }
  }
  return opts;
}

const HELP = `rename-bsp.mjs - rename the abap2UI5 frontend BSP (Z2UI5 -> <NEW>)

Usage:
  node rename-bsp.mjs [NEW_NAME] [options]

NEW_NAME is a plain name (ZMYUI5) or a name in a registered SAP namespace:
  /ABAPGIT/     ->  BSP /ABAPGIT/UI5, handler class /ABAPGIT/CL_UI5_ICF_HANDLER
  /ABAPGIT/X    ->  BSP /ABAPGIT/X,   handler class /ABAPGIT/X_CL_UI5_ICF_HANDLER
(#abapgit#ui5, the abapGit file-name spelling, is accepted as well)

Options:
  --dir <paths>        comma-separated roots to process (default: "src/03")
  --backend <prefix>   the handler calls <prefix>cl_ui5_http_handler - for a backend
                       renamed with abap2UI5's build-rename workflow to the same
                       prefix (zmyui5_, /ca2ui5/; #ca2ui5# is accepted as well)
  --with-namespace     also give the BSP the UI5 identity of the --backend (required
                       with it): component, sap.app.id, inbound and semantic object,
                       module names - for a backend renamed by abap2UI5's rename
  --dry-run            show what would change, write nothing
  --yes                skip the confirmation prompt
  -h, --help           show this help

Renames the deployment identity (BSP object, SICF nodes, SMIM URL, handler
class, file names, manifest data source). For /NS/ names the SICF nodes move
to /sap/bc/<ns>/<name> etc. and the missing namespace-level ICF nodes are
generated; "/" becomes "#" in file names like abapGit serializes it. The UI5
framework namespace "z2ui5" and the backend class z2ui5_cl_ui5_http_handler are
KEPT, because they are contracts with the abap2UI5 backend. A backend renamed
with the build-rename workflow is named with --backend; --with-namespace then
gives the BSP that backend's UI5 identity as well.`;

// ---------------------------------------------------------------------------
// Validation / name derivation
// ---------------------------------------------------------------------------
// Returns the full name set the transforms work with:
//   ns/nsLo ....... namespace without slashes (null for plain names)
//   up/lo ......... full BSP application name   (Z2UI5 / /ABAPGIT/UI5)
//   leafUp/leafLo . ICF node name, no slashes   (= up/lo for plain names)
//   handlerUp/Lo .. ICF handler class name
export function deriveNames(input) {
  const name = input.trim().replace(/#/g, "/"); // accept the abapGit file-name spelling
  const warnings = [];

  const nsMatch = /^\/([A-Za-z0-9][A-Za-z0-9_]*)\/([A-Za-z][A-Za-z0-9_]*)?$/.exec(name);
  if (nsMatch) {
    const ns = nsMatch[1].toUpperCase();
    if (ns.length > MAX_NAMESPACE_LEN) {
      throw new Error(`Namespace "/${ns}/" is ${ns.length} chars; max ${MAX_NAMESPACE_LEN} between the slashes.`);
    }
    const leafUp = (nsMatch[2] || DEFAULT_NS_LEAF).toUpperCase();
    const up = `/${ns}/${leafUp}`;
    if (up.length > MAX_NAME_LEN) {
      throw new Error(`Name "${up}" is ${up.length} chars; max ${MAX_NAME_LEN} (ICF service / BSP name limit, incl. namespace).`);
    }
    // /NS/ alone: the handler is the only class, so it needs no BSP prefix
    const handlerUp = nsMatch[2] ? `/${ns}/${leafUp}_CL_UI5_ICF_HANDLER` : `/${ns}/CL_UI5_ICF_HANDLER`;
    if (handlerUp.length > MAX_CLASS_LEN) {
      throw new Error(`Handler class "${handlerUp}" is ${handlerUp.length} chars; max ${MAX_CLASS_LEN} (ABAP class name limit).`);
    }
    warnings.push(`namespace /${ns}/ must exist in the target system (SE03, with a developer/changeable license) before the abapGit pull.`);
    return {
      ns, nsLo: ns.toLowerCase(),
      up, lo: up.toLowerCase(),
      leafUp, leafLo: leafUp.toLowerCase(),
      handlerUp, handlerLo: handlerUp.toLowerCase(),
      warnings,
    };
  }

  if (name.includes("/")) {
    throw new Error(`Invalid name "${name}": a namespaced name must look like /NS/ or /NS/NAME (e.g. /ABAPGIT/ or /ABAPGIT/UI5).`);
  }
  if (!/^[A-Za-z][A-Za-z0-9_]*$/.test(name)) {
    throw new Error(`Invalid name "${name}": must start with a letter and contain only letters, digits or "_" (or /NS/NAME for a namespaced name).`);
  }
  if (name.length > MAX_NAME_LEN) {
    throw new Error(`Name "${name}" is ${name.length} chars; max ${MAX_NAME_LEN} (ICF service / BSP name limit).`);
  }
  const up = name.toUpperCase();
  const lo = name.toLowerCase();
  // the handler is <NAME>_CL_UI5_ICF_HANDLER: a BSP name may be 15
  // characters, the class it would give 34 - four more than a class name has
  if (`${up}_CL_UI5_ICF_HANDLER`.length > MAX_CLASS_LEN) {
    throw new Error(`Handler class "${up}_CL_UI5_ICF_HANDLER" is ${up.length + 19} chars; max ${MAX_CLASS_LEN} (ABAP class name limit) - a name of at most ${MAX_CLASS_LEN - 19} characters.`);
  }
  if (!/^[ZY]/.test(up)) {
    warnings.push(`"${up}" does not start with Z or Y - that is outside the SAP customer namespace.`);
  }
  return {
    ns: null, nsLo: null,
    up, lo,
    leafUp: up, leafLo: lo,
    handlerUp: `${up}_CL_UI5_ICF_HANDLER`, handlerLo: `${lo}_cl_ui5_icf_handler`,
    warnings,
  };
}

// The backend class the ICF handler calls, for a backend renamed with the
// build-rename workflow of abap2UI5/abap2UI5 to `prefix`: the workflow takes
// a customer name (ZMYUI5 -> prefix zmyui5_) or a registered namespace
// (/CA2UI5/ -> prefix /ca2ui5/), each at most 10 characters, and renames
// z2ui5_cl_ui5_http_handler to <prefix>cl_ui5_http_handler. Both spellings are
// accepted here, the name without its underscore too, and the abapGit file
// name spelling #ca2ui5# as well - it is how a namespace travels in a branch
// name. Returns { prefix, lo, up, branch } - the class, and the branch the
// workflow publishes that backend on (rename_<name>: the prefix without its
// underscore or slashes, the way build-rename.yaml derives it) - or null
// when no backend is named.
export { deriveUi5Namespace };

export function deriveBackend(input) {
  if (input === null || input === undefined) return null;
  let prefix = input.trim().toLowerCase().replace(/#/g, "/");
  if (!prefix) throw new Error("--backend needs a value: the prefix of the renamed backend, e.g. zmyui5_ or /ca2ui5/");
  if (/^[a-z][a-z0-9_]*$/.test(prefix) && !prefix.endsWith("_")) prefix += "_";
  if (!/^[a-z][a-z0-9_]*_$/.test(prefix) && !/^\/[a-z0-9][a-z0-9_]*\/$/.test(prefix)) {
    throw new Error(`Invalid backend prefix "${input}": a customer name (zmyui5_) or a namespace with both slashes (/ca2ui5/).`);
  }
  // the limit is on the name build-rename was given, not on the prefix: a
  // 10-character customer name is legal there and becomes an 11-character
  // prefix with its "_", which a limit on the prefix refused
  const name = prefix.startsWith("/") ? prefix : prefix.slice(0, -1);
  if (name.length > MAX_BACKEND_NAME_LEN) {
    throw new Error(`Backend name "${name}" is ${name.length} chars; max ${MAX_BACKEND_NAME_LEN} (the limit of abap2UI5's build-rename workflow).`);
  }
  if (prefix === `${OLD_LO}_`) {
    throw new Error(`Backend prefix "${prefix}" is the original name - leave --backend out for an unrenamed backend.`);
  }
  const lo = `${prefix}cl_ui5_http_handler`;
  return { prefix, lo, up: lo.toUpperCase(), branch: `rename_${prefix.replace(/\/|_$/g, "")}` };
}

// abapGit escapes the "/" of namespaced object names as "#" in file names.
export const toFileName = (s) => s.replace(/\//g, "#");

// ---------------------------------------------------------------------------
// Content transforms (one per file category)
// ---------------------------------------------------------------------------
const escapeRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
const sicfHash = (url) => createHash("sha1").update(url).digest("hex").slice(0, SICF_HASH_LEN);

// The old tokens and what each becomes, longest first: the handler class
// token starts with the BSP token, so a scan that took the short one first
// would cut the handler name in half.
const tokenPairs = (N, up, lo) => [
  [OLD_HANDLER_LO.toUpperCase(), N.handlerUp],
  [OLD_HANDLER_LO, N.handlerLo],
  [OLD_UP, up],
  [OLD_LO, lo],
];

// ONE pass over the text, replacing whichever token matches at each position.
//
// It used to be two passes - handler first, then the bare BSP name - and the
// second pass walked over what the FIRST one had written. That is harmless
// only while the new handler name does not itself contain the old BSP token,
// and for the documented `ZMYUI5` / `/ABAPGIT/` cases it does not. For a name
// that KEEPS the prefix it does: Z2UI5 -> Z2UI5_V2 makes the handler
// Z2UI5_V2_CL_UI5_ICF_HANDLER, whose leading `Z2UI5` the second pass renamed
// again, and the SICF node shipped pointing at Z2UI5_V2_V2_CL_UI5_ICF_HANDLER - a
// class that exists nowhere, so the renamed ICF node answers 500 on the first
// request. `Z2UI5_V2` is the name this repository's own README hands out.
//
// A function replacer, so a `$&` or `$1` in a name is text and not a
// back-reference.
function replaceTokens(content, pairs) {
  const map = new Map(pairs);
  const re = new RegExp(pairs.map(([from]) => escapeRe(from)).join("|"), "g");
  return content.replace(re, (m) => map.get(m));
}

// SICF node: URL, ICF_NAME/ORIG_NAME fields, handler class. For /NS/ names
// the namespace replaces the "sap" path segment (SAP convention for
// namespaced BSPs) and the remaining bare tokens are the ICF node name
// fields, which carry only the leaf name (no slashes allowed).
//
// The paths and the bare tokens go through ONE replaceTokens pass. They used
// to be two: the paths first, then the tokens over what the first had
// written - the two-pass bug again, for a namespace that holds the old name.
// /Z2UI5/ made /sap/bc/z2ui5/ into /sap/bc/z2ui5/ui5/, whose namespace
// segment the second pass then took for the old node name: the node shipped
// as /sap/bc/ui5/ui5/, and as no url ended in /z2ui5/ any more, none of the
// three namespace nodes was generated. A path starts with "/" and a token
// with a letter, so the two never compete for one position.
export function transformSicf(content, N) {
  if (N.ns) {
    return replaceTokens(content, [
      [`/bsp/sap/${OLD_LO}/`, `/bsp/${N.nsLo}/${N.leafLo}/`],
      [`/ui5_ui5/sap/${OLD_LO}/`, `/ui5_ui5/${N.nsLo}/${N.leafLo}/`],
      [`/sap/bc/${OLD_LO}/`, `/sap/bc/${N.nsLo}/${N.leafLo}/`],
      ...tokenPairs(N, N.leafUp, N.leafLo),
    ]);
  }
  return replaceTokens(content, tokenPairs(N, N.up, N.lo));
}

// SMIM folder: the MIME URL of a namespaced BSP is /SAP/BC/BSP/<NS>/<NAME>.
// One pass, for the reason transformSicf has: /BSP/Z2UI5/UI5, written for the
// namespace /Z2UI5/, must not be renamed again.
export function transformSmim(content, N) {
  if (N.ns) {
    return replaceTokens(content, [
      [`/BSP/SAP/${OLD_UP}`, `/BSP/${N.ns}/${N.leafUp}`],
      [`/bsp/sap/${OLD_LO}`, `/bsp/${N.nsLo}/${N.leafLo}`],
      ...tokenPairs(N, N.up, N.lo),
    ]);
  }
  return replaceTokens(content, tokenPairs(N, N.up, N.lo));
}

// BSP application descriptor (z2ui5.wapa.xml): APPLNAME/APPLEXT carry the
// full (possibly namespaced) application name. PAGEKEY/PAGENAME do not: they
// are paths inside the BSP (thirdparty/z2ui5/embed/Container.js), which the
// page files, manifest.json and UI5RepositoryPathMapping.xml keep. Renamed,
// the page became thirdparty//abapgit/ui5/embed/Container.js; abapGit found
// no file for it and created none of the pages after it, so view/Main.view.xml
// was missing on the system and the app stopped with a 404.
export function transformWapa(content, N) {
  return content
    .split(/(<(PAGEKEY|PAGENAME)>[^<]*<\/\2>)/)
    .map((part, i) => (i % 3 === 0 ? replaceTokens(part, tokenPairs(N, N.up, N.lo)) : i % 3 === 1 ? part : ""))
    .join("");
}

// ABAP class source / metadata: rename ONLY our own handler class and KEEP
// the backend framework class z2ui5_cl_ui5_http_handler - unless a renamed
// backend is named (--backend): then the call goes to its class. The two
// tokens never overlap (ui5_icf_handler / ui5_http_handler), so the order is free.
function transformClass(content, N, backend) {
  let out = content.replace(new RegExp(OLD_HANDLER_LO, "gi"), (m) =>
    m === OLD_HANDLER_LO ? N.handlerLo : N.handlerUp);
  if (backend) {
    out = out.replace(new RegExp(OLD_BACKEND_LO, "gi"), (m) =>
      m === OLD_BACKEND_LO ? backend.lo : backend.up);
  }
  return out;
}

// manifest.json: always repoint the data source at the renamed handler node.
// Under --with-namespace (ui5Ns) also the UI5 identity: sap.app.id, the
// inbound and its semantic object, the resource roots. The two never touch
// the same text - the identity rule rewrites quoted names, the data source
// is a quoted PATH ("/sap/bc/z2ui5") - so one after the other is safe.
function transformManifest(content, N, ui5Ns) {
  const target = N.ns ? `"/sap/bc/${N.nsLo}/${N.leafLo}"` : `"/sap/bc/${N.lo}"`;
  const out = ui5Ns ? renameUi5Text(content, ui5Ns) : content;
  return out.replace(new RegExp(`"/sap/bc/${escapeRe(OLD_LO)}"`, "g"), target);
}

// JS / view XML / index.html: only touched with --with-namespace - the UI5
// identity rule of tools/app2abap/ui5-namespace.js, the same the backend's
// frontend is generated with. It rewrites quoted names only ("z2ui5/...",
// "z2ui5.X", "z2ui5"), so keys like `z2ui5-xapp-state`, the folder
// thirdparty/z2ui5/embed and the sibling BSPs z2ui5_cci/_ccc stay.
function transformNamespace(content, ui5Ns) {
  return renameUi5Text(content, ui5Ns);
}

// A BSP page content file (fixed-width format, see BSP_LINE_WIDTH). The page
// directory z2ui5.wapa.xml is a normal abapGit XML and NOT in page format.
function isBspPageFile(name) {
  return name.startsWith(`${OLD_LO}.wapa.`) && name !== `${OLD_LO}.wapa.xml`;
}

// Re-pad a BSP page after a content edit. Only lines whose length deviates
// from 255 are touched (those are exactly the edited ones); an over-long line
// is re-wrapped into 255-char chunks like tools/bsp/lib/page.mjs does. Limitation:
// if the renamed token sits inside an already-wrapped logical line (>255
// chars) the chunk layout cannot be reconstructed - irrelevant in practice,
// since the only page edited without --with-namespace is the pretty-printed
// manifest.json whose lines are far below 255 chars.
function renormalizeBspPage(content) {
  const out = [];
  for (const line of content.split("\n")) {
    if (line.length === BSP_LINE_WIDTH) { out.push(line); continue; }
    const text = line.replace(/ +$/, "");
    if (text.length === 0) { out.push("".padEnd(BSP_LINE_WIDTH)); continue; }
    for (let o = 0; o < text.length; o += BSP_LINE_WIDTH) {
      out.push(text.slice(o, o + BSP_LINE_WIDTH).padEnd(BSP_LINE_WIDTH));
    }
  }
  return out.join("\n");
}

// Decide how a file's CONTENT must be transformed, based on its name.
function contentTransformFor(name, N, ui5Ns, backend) {
  const tf = rawTransformFor(name, N, ui5Ns, backend);
  if (tf && isBspPageFile(name)) return (c) => renormalizeBspPage(tf(c));
  return tf;
}

function rawTransformFor(name, N, ui5Ns, backend) {
  if (name.endsWith(".sicf.xml")) return (c) => transformSicf(c, N);
  if (name.endsWith(".smim.xml")) return (c) => transformSmim(c, N);
  if (name.endsWith(".wapa.xml")) return (c) => transformWapa(c, N); // BSP descriptor only
  if (name.endsWith(".clas.abap") || name.endsWith(".clas.xml")) return (c) => transformClass(c, N, backend);
  if (name.endsWith("manifest.json")) return (c) => transformManifest(c, N, ui5Ns);
  if (ui5Ns && /\.(js|xml|html|css|json)$/.test(name)) return (c) => transformNamespace(c, ui5Ns);
  return null; // no content change
}

// ---------------------------------------------------------------------------
// File-name transform
// ---------------------------------------------------------------------------
// `content` is the (already transformed) file content - needed for SICF
// files, whose file-name hash is derived from the renamed <URL>.
export function renamedBasename(name, N, content) {
  if (name.endsWith(".sicf.xml")) {
    const url = /<URL>([^<]+)<\/URL>/.exec(content ?? "")?.[1];
    const stem = name.slice(0, -".sicf.xml".length);
    const hash = url ? sicfHash(url) : stem.slice(-SICF_HASH_LEN); // no <URL> found: keep the old hash
    return N.leafLo.padEnd(SICF_NAME_FIELD, " ") + hash + ".sicf.xml";
  }
  const lower = name.toLowerCase();
  if (lower.startsWith(OLD_HANDLER_LO)) {
    return toFileName(N.handlerLo) + name.slice(OLD_HANDLER_LO.length);
  }
  // the BSP itself (z2ui5.wapa.*) - a class (z2ui5_*) keeps its name
  if (lower.startsWith(`${OLD_LO}.`)) {
    return toFileName(N.lo) + name.slice(OLD_LO.length);
  }
  return name; // GUID-named SMIM, package.devc.xml, ... keep
}

// ---------------------------------------------------------------------------
// Namespace-level ICF nodes (/NS/ names only)
// ---------------------------------------------------------------------------
// The renamed SICF leaf nodes live under /sap/bc/<ns>/, /sap/bc/bsp/<ns>/ and
// /sap/bc/ui5_ui5/<ns>/. Those parent nodes do not exist in a vanilla system
// and abapGit does not create intermediate nodes, so one .sicf.xml per parent
// is generated next to its leaf. abapGit pulls them before the leaves (its
// object list is sorted, "<ns>..." < "<leaf>..." only matters within one
// package - both land in the same one here).
function namespaceNodeFile(N, dir, parentUrl) {
  const content = `\uFEFF<?xml version="1.0" encoding="utf-8"?>
<abapGit version="v1.0.0" serializer="LCL_OBJECT_SICF" serializer_version="v1.0.0">
 <asx:abap xmlns:asx="http://www.sap.com/abapxml" version="1.0">
  <asx:values>
   <URL>${parentUrl}</URL>
   <ICFSERVICE>
    <ICF_NAME>${N.ns}</ICF_NAME>
    <ORIG_NAME>${N.nsLo}</ORIG_NAME>
   </ICFSERVICE>
   <ICFDOCU>
    <ICF_NAME>${N.ns}</ICF_NAME>
    <ICF_LANGU>E</ICF_LANGU>
    <ICF_DOCU>abap2UI5 - Namespace ${N.nsLo}</ICF_DOCU>
   </ICFDOCU>
  </asx:values>
 </asx:abap>
</abapGit>
`;
  const name = N.nsLo.padEnd(SICF_NAME_FIELD, " ") + sicfHash(parentUrl) + ".sicf.xml";
  return { path: join(dir, name), content };
}

// ---------------------------------------------------------------------------
// Directory walk
// ---------------------------------------------------------------------------
async function walk(dir, acc) {
  let entries;
  try {
    entries = await readdir(dir, { withFileTypes: true });
  } catch {
    return acc;
  }
  for (const e of entries) {
    const p = join(dir, e.name);
    if (e.isDirectory()) await walk(p, acc);
    else if (e.isFile()) acc.push(p);
  }
  return acc;
}

// ---------------------------------------------------------------------------
// Main
// ---------------------------------------------------------------------------
async function main() {
  const opts = parseArgs(argv.slice(2));
  if (opts.help) { console.log(HELP); return; }

  let nameInput = opts.name;
  if (!nameInput) {
    const rl = createInterface({ input: stdin, output: stdout });
    nameInput = await rl.question("New BSP name (e.g. ZMYUI5 or /ABAPGIT/): ");
    rl.close();
  }

  let N;
  try {
    N = deriveNames(nameInput);
  } catch (err) {
    console.error(`\n  ${err.message}\n`);
    exit(1);
  }
  let backend = null;
  try {
    backend = deriveBackend(opts.backend);
  } catch (err) {
    console.error(`\n  ${err.message}\n`);
    exit(1);
  }
  // the UI5 identity is the backend's: its frontend bundle is generated
  // under it, and the BSP has to find that bundle's modules
  let ui5Ns = null;
  if (opts.withNamespace) {
    if (!backend) {
      console.error(`\n  --with-namespace needs --backend: the UI5 namespace is the renamed backend's (its frontend is generated under it).\n`);
      exit(1);
    }
    ui5Ns = deriveUi5Namespace(backend.prefix);
  }

  // Collect work.
  const files = [];
  for (const d of opts.dirs) await walk(d, files);
  if (files.length === 0) {
    console.error(`\n  No files found under: ${opts.dirs.join(", ")} (run from the repo root?)\n`);
    exit(1);
  }

  const contentChanges = [];
  const fileRenames = [];
  const fileCreates = []; // namespace-level ICF nodes, /NS/ names only
  const nsParentUrls = new Set();
  for (const path of files) {
    const name = basename(path);
    const tf = contentTransformFor(name, N, ui5Ns, backend);
    let after = null;
    if (tf) {
      const before = await readFile(path, "utf8");
      after = tf(before);
      if (after !== before) contentChanges.push({ path, before, after });
    }
    const newName = renamedBasename(name, N, after);
    if (newName !== name) fileRenames.push({ path, to: join(dirname(path), newName) });
    if (N.ns && name.endsWith(".sicf.xml") && after) {
      // register the (new) parent namespace node of this renamed leaf
      const url = /<URL>([^<]+)<\/URL>/.exec(after)?.[1];
      const parentUrl = url?.replace(/[^/]+\/$/, "");
      if (parentUrl?.endsWith(`/${N.nsLo}/`) && !nsParentUrls.has(parentUrl)) {
        nsParentUrls.add(parentUrl);
        fileCreates.push({ ...namespaceNodeFile(N, dirname(path), parentUrl), url: parentUrl });
      }
    }
  }

  // Report.
  console.log(`\nRename abap2UI5 BSP:  ${OLD_UP}  ->  ${N.up}   (lowercase ${OLD_LO} -> ${N.lo})`);
  console.log(`ICF handler class:   ${OLD_HANDLER_LO.toUpperCase()}  ->  ${N.handlerUp}`);
  console.log(`Backend class:       ${backend ? `${OLD_BACKEND_LO.toUpperCase()}  ->  ${backend.up}   (--backend)` : `${OLD_BACKEND_LO} kept (unrenamed backend)`}`);
  console.log(`Roots:               ${opts.dirs.join(", ")}`);
  console.log(`UI5 namespace:       ${ui5Ns ? `${ui5Ns} (--with-namespace, the backend's)` : "kept as z2ui5 (backend contract)"}`);
  for (const w of N.warnings) console.log(`  ! ${w}`);
  console.log(`\nContent edits (${contentChanges.length}):`);
  for (const c of contentChanges) console.log(`  ~ ${c.path}`);
  console.log(`\nFile renames (${fileRenames.length}):`);
  for (const r of fileRenames) console.log(`  > ${basename(r.path)}  ->  ${basename(r.to)}`);
  if (fileCreates.length) {
    console.log(`\nNew namespace-level ICF nodes (${fileCreates.length}):`);
    for (const f of fileCreates) console.log(`  + ${basename(f.path)}   (${f.url})`);
  }

  if (ui5Ns) {
    console.log(`\n  Note: --with-namespace needs the backend ${backend.lo} built by the rename`);
    console.log(`  under the same name (npm run rename, build-rename.yaml) - its frontend is`);
    console.log(`  generated under ${ui5Ns}. An unrenamed backend serves the z2ui5 frontend.`);
  }

  if (contentChanges.length === 0 && fileRenames.length === 0 && fileCreates.length === 0) {
    console.log(`\nNothing to do.\n`);
    return;
  }
  if (opts.dryRun) {
    console.log(`\nDry run - nothing written.\n`);
    return;
  }
  if (!opts.yes) {
    const rl = createInterface({ input: stdin, output: stdout });
    const ans = (await rl.question(`\nApply these changes? [y/N] `)).trim().toLowerCase();
    rl.close();
    if (ans !== "y" && ans !== "yes") { console.log("Aborted."); return; }
  }

  // Apply: edit contents first (paths still original), then rename files,
  // then create the namespace nodes (their names collide with nothing).
  for (const c of contentChanges) await writeFile(c.path, c.after);
  for (const r of fileRenames) await rename(r.path, r.to);
  for (const f of fileCreates) await writeFile(f.path, f.content);

  console.log(`\nDone. ${contentChanges.length} files edited, ${fileRenames.length} files renamed` +
    (fileCreates.length ? `, ${fileCreates.length} namespace nodes created.` : `.`));
  console.log(`Review with "git status" / "git diff" before committing.\n`);
}

/* CLI only. `deriveNames` and `toFileName` are exported for a caller that
 * has to compute the data source and the manifest FILE NAME this script
 * writes (app2app_v2/build-legacy-free.mjs did, until it was deleted on
 * 2026-11-27; it had read them off the raw --name argument and found no file
 * for a namespaced one). Importing the module must not start a rename, hence
 * the guard. */
if (invokedDirectly(import.meta.url)) {
  main().catch((err) => { console.error(err); exit(1); });
}
