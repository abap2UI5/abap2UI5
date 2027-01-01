// Gate: every Z2UI5 object name written in PROSE - the changelog, AGENTS.md,
// docs/, the skill catalogues, the README - names an object this repository
// actually ships.
//
// Why this exists as a gate: dynamic-name-gate does this for string literals in
// ABAP, for a reason that applies just as well one directory over. A rename
// sweep updates the code, because the code is what fails when it does not; the
// prose around it is updated by hand, and prose has no compiler.
//
// That is exactly how it stood: the `ui5` segment rename moved
// z2ui5_cl_core_srv_draft to z2ui5_cl_ui5_srv_draft, z2ui5_cl_app_startup to
// z2ui5_cl_ui5_app_start, z2ui5_cl_core_app to z2ui5_cl_ui5_app_cont - and the
// changelog still named all three, including in the not-yet-released section
// describing that very change. AGENTS.md named two classes under names that
// have not existed since. A reader looking any of them up finds nothing and has
// no way to tell whether the class was renamed, removed, or never existed.
//
// AGENTS.md states the principle this implements: prose is a request, a gate is
// a guarantee. Prose that names the code is code enough to check.

import { fileURLToPath } from "url";
import { readdirSync, readFileSync, existsSync } from "fs";
import { join } from "path";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));

// Where prose lives. Not src/ - that is dynamic-name-gate's job and it reads
// ABAP, not markdown.
const PROSE = [
  { dir: ".", depth: 0, ext: [".md", ".txt"] },
  { dir: "docs", depth: 9, ext: [".md"] },
  { dir: ".claude", depth: 9, ext: [".md"] },
  { dir: ".github", depth: 9, ext: [".md"] },
  // The two trees that were outside the scope while carrying the most
  // unverified source references of any prose here.
  //
  // `backlog/` is the sharper of the two: an item is written to be pasted into
  // ANOTHER project's tracker as it stands, so a name that no longer exists
  // goes out to a maintainer who has no way to check it, under this project's
  // name. `cloud/` holds the README of the branch `cloud`, the first page
  // somebody installing abap2UI5 on ABAP Cloud reads.
  { dir: "backlog", depth: 9, ext: [".md"] },
  { dir: "cloud", depth: 9, ext: [".md"] },
  // The frontend half of the agent briefing, split out of AGENTS.md - the
  // same prose, so the same check. Only the file itself: bundle/webapp holds no
  // Markdown (everything there is embedded into src/01/03).
  { dir: "bundle", depth: 0, ext: [".md"] },
];

// A changelog is a record of the past, and an entry naming what a class was
// called in 2025 is right, not stale. Only the `unreleased` block describes
// what is shipping NOW - which is exactly where the stale names sat: the entry
// announcing the ui5 rename named three of the renamed classes by their old
// names. So the file is read to the first released heading and no further.
const CHANGELOG = "changelog.txt";
const RELEASED_HEADING = /^\d{4}-\d{2}-\d{2}\s+v\d/;

// Names that are meant to be absent: they belong to other repositories, or they
// are what a passage is explaining the absence OF. Each needs its reason, so an
// entry cannot become a silent hole.
const EXTERNAL = new Map([
  ["Z2UI5_CL_APP_ICF_CONFIG", "the name of Z2UI5_CL_CONFIG_APP in abap2UI5-addons/config-management up to 2026-11"],
  ["Z2UI5_CL_CONFIG_APP", "ships in abap2UI5-addons/config-management"],
  ["Z2UI5_CL_CCI_BUNDLE", "ships in abap2UI5-addons/custom-controls"],
  ["Z2UI5_CL_TM_POP", "ships in abap2UI5-addons/table-maintenance"],
  ["Z2UI5_CL_TM_CONTEXT", "ships in abap2UI5-addons/table-maintenance"],
  ["Z2UI5_CL_SQL_QUERY", "ships in abap2UI5-addons/sql-console"],
  ["Z2UI5_CL_LP_KPI_DPC", "ships in abap2UI5-addons/launchpad-kpi"],
  ["Z2UI5_IF_LP_KPI", "the KPI interface of abap2UI5-addons/launchpad-kpi, named at a site in a consumer system in an abaplint backlog item"],
  ["Z2UI5_CL_FRONTEND_SIMULATOR", "the name of Z2UI5_CL_FRONTEND_SIM in abap2UI5/headless-frontend up to 2026-11"],
  ["Z2UI5_CL_RFC_CONNECTOR_HANDLER", "ships in abap2UI5-addons/rfc-connector"],
  ["Z2UI5_CL_POPUP_VALUE_HELP", "ships in abap2UI5-addons/popups"],
  ["Z2UI5_IF_POPUP_RESULT", "ships in abap2UI5-addons/popups"],
  ["Z2UI5_CL_CCI_SPREADSHEET", "ships in abap2UI5-addons/custom-controls"],
  ["Z2UI5_CL_AJSON", "the name of Z2UI5_CL_UI5_AJS up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_IF_AJSON", "the name of Z2UI5_IF_UI5_AJS up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_IF_AJSON_TYPES", "the name of Z2UI5_IF_UI5_AJS_TYPES up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_IF_AJSON_FILTER", "the name of Z2UI5_IF_UI5_AJS_FILTER up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_IF_AJSON_MAPPING", "the name of Z2UI5_IF_UI5_AJS_MAP up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_IF_AJSON_REFINIT", "the name of Z2UI5_IF_UI5_AJS_RINIT up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_AJSON_REFINITLIB", "the name of Z2UI5_CL_UI5_AJS_RILIB up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CX_AJSON_ERROR", "the name of Z2UI5_CX_UI5_AJS_ERROR up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_TYPEDESCR", "the name of Z2UI5_CL_UI5_SRT_TYPE up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_DATADESCR", "the name of Z2UI5_CL_UI5_SRT_DATA up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_ELEMDESCR", "the name of Z2UI5_CL_UI5_SRT_ELEM up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_COMPLEXDESCR", "the name of Z2UI5_CL_UI5_SRT_COMPLEX up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_STRUCTDESCR", "the name of Z2UI5_CL_UI5_SRT_STRUCT up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_TABLEDESCR", "the name of Z2UI5_CL_UI5_SRT_TABLE up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_REFDESCR", "the name of Z2UI5_CL_UI5_SRT_REF up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_OBJECTDESCR", "the name of Z2UI5_CL_UI5_SRT_OBJECT up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_CLASSDESCR", "the name of Z2UI5_CL_UI5_SRT_CLASS up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_INTFDESCR", "the name of Z2UI5_CL_UI5_SRT_INTF up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_SRT_AUNIT", "the name of Z2UI5_CL_UI5_SRT_AUNIT up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CX_SRT", "the name of Z2UI5_CX_UI5_SRT up to 2026-11 (the vendored ajson/S-RTTI, .github/scripts/vendor-mirror.mjs)"],
  ["Z2UI5_CL_AJSON_MAPPING", "ajson object vendored up to 2026-11 and no longer - ZABAPUTIL_CL_AJSON_MAPPING in abap-util/mirror-ajson"],
  ["Z2UI5_CL_AJSON_FILTER_LIB", "ajson object vendored up to 2026-11 and no longer - ZABAPUTIL_CL_AJSON_FILTER_LIB in abap-util/mirror-ajson"],
  ["Z2UI5_CL_AJSON_UTILITIES", "ajson object vendored up to 2026-11 and no longer - ZABAPUTIL_CL_AJSON_UTILITIES in abap-util/mirror-ajson"],
  ["Z2UI5_IF_AJSON_ITERATOR", "ajson object vendored up to 2026-11 and no longer - ZABAPUTIL_IF_AJSON_ITERATOR in abap-util/mirror-ajson"],
  ["Z2UI5_CL_CCI_JSON_FILTER", "shipped in abap2UI5-addons/custom-controls until 2026-11, removed with _bind( custom_filter )"],
  ["Z2UI5_CL_CCI_SIGNATURE_PAD", "the name of Z2UI5_CL_CCI_SIGNATURE in abap2UI5-addons/custom-controls up to 2026-11"],
  ["Z2UI5_CL_CCI_NETWORK_STATUS", "the name of Z2UI5_CL_CCI_NET_STATUS in abap2UI5-addons/custom-controls up to 2026-11"],
  ["Z2UI5_CL_CCI_RICH_TEXT_EDITOR", "the name of Z2UI5_CL_CCI_RICH_TEXT in abap2UI5-addons/custom-controls up to 2026-11"],
  ["Z2UI5_CL_CCI_SIGNATURE", "ships in abap2UI5-addons/custom-controls"],
  ["Z2UI5_CL_CCI_NET_STATUS", "ships in abap2UI5-addons/custom-controls"],
  ["Z2UI5_CL_CCI_RICH_TEXT", "ships in abap2UI5-addons/custom-controls"],
  ["Z2UI5_CL_CCC", "ships in abap2UI5-addons/customer-frontend-extension"],
  ["Z2UI5_CL_SQL_NATIVE_CONSOLE_ST", "ships in abap2UI5-addons/sql-console"],
  ["Z2UI5_CL_LOCK_APP_SM12", "ships in abap2UI5-addons/lock-manager"],
  ["Z2UI5_CL_CONFIG_SERVICE", "ships in abap2UI5-addons/config-management"],
  ["Z2UI5_CL_SEL_VAR_DB", "ships in abap2UI5-addons/range-filter"],
  ["Z2UI5_CL_SQL_APP_01", "ships in abap2UI5-addons/sql-console"],
  ["Z2UI5_CL_TM_001", "ships in abap2UI5-addons/table-maintenance"],
  ["Z2UI5_CL_POPUP_CALCULATOR", "ships in abap2UI5-addons/popups"],
  ["Z2UI5_CL_POPUP_SAMPLE_22", "ships in abap2UI5-addons/popups"],
  ["Z2UI5_CL_POPUP_CONTEXT", "ships in abap2UI5-addons/popups"],
  ["Z2UI5_CL_POPUP_TO_CONFIRM", "ships in abap2UI5-addons/popups - the successor llms.txt and the app guide name for z2ui5_cl_pop_to_confirm"],
  ["Z2UI5_CL_POPUP_TO_SELECT", "ships in abap2UI5-addons/popups"],
  ["Z2UI5_CL_LAYO_POP", "ships in abap2UI5-addons/layout-management"],
  ["Z2UI5_CL_SEL_MULTISEL_POP", "ships in abap2UI5-addons/range-filter"],
  ["Z2UI5_CL_LAYO_XML_TREE", "ships in abap2UI5-addons/layout-management"],
  ["Z2UI5_CL_LAYO_XML_BUILDER", "ships in abap2UI5-addons/layout-management"],
  ["Z2UI5_CL_LOCK_MANAGER", "ships in abap2UI5-addons/lock-manager"],
  ["Z2UI5_CL_LAYO_MANAGER", "ships in abap2UI5-addons/layout-management"],
  ["Z2UI5_IF_LAYO_AUTH", "the layout authority interface of abap2UI5-addons/layout-management"],
  ["Z2UI5_CL_SEL_MULTISEL", "ships in abap2UI5-addons/range-filter"],
  ["Z2UI5_CL_SEL_SAMPLE_01", "ships in abap2UI5-addons/range-filter"],
  ["Z2UI5_CL_TCL_APP_01", "ships in abap2UI5-addons/table-content-loader"],
  ["Z2UI5_CL_CC_DEMO_OUT", "sample custom control of the samples repository"],
  ["Z2UI5_CL_SMP_CONTEXT", "the samples repository's shared table/context helper"],
  ["Z2UI5_CL_SMP_APP_000", "the samples repository's overview app"],
  ["Z2UI5_CL_SMPC_APP_000", "the samples-controls overview app"],
  ["Z2UI5_CL_SMPS_APP_000", "the samples-stack overview app"],
  ["Z2UI5_CL_SMPS_EVT_TCK", "the samples-stack ticket event handler - an abap-check case"],
  ["Z2UI5_CL_LP_HANDLER", "the name of Z2UI5_CL_UI5_ICF_HANDLER until 2026-11-17, when it shipped from abap2UI5/frontend"],
  ["Z2UI5_CL_MY_CLASS", "placeholder in an AGENTS.md example"],
  ["Z2UI5_CL_MY_APP", "placeholder in an example"],
  // the single class abap2UI5-local folds this repository's sources into -
  // its "Local Implementations" are where SLIN reports findings that are
  // annotated away on this side, which is the abap-check entry naming it
  ["Z2UI5_CL_ABAP2UI5_LOCAL", "the bundled class abap2UI5/abap2UI5-local builds"],
  // the headless frontend: the developer tools' Journey view exports a test
  // class that replays a click-through on it, and the docs say so
  ["Z2UI5_CL_FRONTEND_SIM", "the headless frontend of abap2UI5/headless-frontend"],
  ["Z2UI5_CL_FRONTEND_VIEW", "the view rules of abap2UI5/headless-frontend - z2ui5_cl_ui5_test=>check_view( ) until 2026-12-10, never released"],
  // the app test harness of src/02 from 1.151.0 to 1.153.0, removed on
  // 2027-01-01 (abap2UI5/abap2UI5#3185). The changelog, the removal plan, the
  // api-snapshot exceptions and the app guide name it as what a test moves
  // away from
  ["Z2UI5_CL_UI5_TEST", "the removed app test harness - its successor is z2ui5_cl_frontend_sim of abap2UI5/headless-frontend"],
]);

// Whole families that live in the sample repositories. The removal plan counts
// their callers by name, which is the point of the plan - those names are not
// this repository's to ship.
const EXTERNAL_PATTERNS = [
  { re: /^Z2UI5_CL_(DEMO|SMP|SMPC|SMPS)_APP_/, why: "app classes of the sample repositories" },
  // The legacy utilities of the former src/99/01: moved to abap2UI5/abap2UI5-ext
  // (2026-11-02), which holds all of the former src/99 again since
  // 2026-11-25 (abap2UI5/frontend in between, now retired). The docs, the changelog and the backlog keep naming them - as the
  // thing that moved, or as the site an abaplint probe measured.
  {
    re: /^Z2UI5_(CL_UTIL(_DB|_EXT|_HTTP|_LOG|_MSG|_RANGE|_XML)?|CX_UTIL_ERROR)$/,
    why: "the legacy utilities of abap2UI5/abap2UI5-ext (formerly src/99/01)",
  },
  // The rest of the frozen package: moved to the extension
  // repository on 2026-11-17 (abap2UI5/frontend), on 2026-11-25 to
  // abap2UI5-ext with the utilities. Named all over the docs, the removal plan and
  // the abap-check catalogue - as what an app migrates away from, or as the
  // site a rule was measured on.
  {
    re: /^Z2UI5_(CL_XML_VIEW(_CC)?|CL_HTTP_HANDLER|IF_EXIT|IF_TYPES|CL_POP_[A-Z0-9_]+)$/,
    why: "the legacy view builder, types and popups of abap2UI5/abap2UI5-ext, and the two deleted names - the handler shim and the old exit interface (formerly src/99)",
  },
  // The rest of those repositories' namespaces, not just their app classes.
  // `smp` is samples, `smpc` samples-controls, `smps` samples-stack, `dmo` the
  // demo classes - whole prefixes this repository does not ship and cannot
  // resolve. They became reachable when backlog/ came into scope: an item
  // measures a proposed rule against the sample corpora, so it cites the
  // classes it measured by name (a probe's site list is exactly that).
  {
    re: /^Z2UI5_(CL|CX|IF)_(DEMO|DMO|SMP|SMPC|SMPS)_/,
    why: "the sample repositories' own namespaces - not this repository's to ship",
  },
  // The addons of abap2UI5-addons: `cgui` is abap-cloud-gui, `rap` is rap-runtime,
  // `cockpit` is app-admin-cockpit, `agent` is mcp-app-endpoint, `utk` is
  // ui-toolkit, `asc` is app-basis-tools.
  // abap-check and backlog/ cite their classes by name when a system run over
  // an addon finds a case for this catalogue.
  {
    re: /^Z2UI5_(CL|CX|IF)_(CGUI|RAP|COCKPIT|AGENT|UTK|ASC)_/,
    why: "the namespaces of the abap2UI5-addons repositories",
  },
];

// Names that no longer exist and are named ON PURPOSE, because the passage is
// about the rename itself. Each needs the file it may appear in, so recording
// one cannot quietly excuse the same stale name somewhere it IS wrong.
const HISTORICAL = new Map([
  // the rule-5 exceptions moved out of AGENTS.md into their own page on
  // 2026-09-25; the five renamed classes they record moved with them
  ["Z2UI5_IF_CORE_TYPES", "docs/agents/api-snapshot-exceptions.md"],
  ["Z2UI5_CL_EXIT", "docs/agents/api-snapshot-exceptions.md"],
  ["Z2UI5_CL_A2UI5_HTTP", "docs/agents/api-snapshot-exceptions.md"],
  ["Z2UI5_CL_APP_STARTUP", "docs/agents/api-snapshot-exceptions.md"],
  ["Z2UI5_CL_APP_HELLO_WORLD", "docs/agents/api-snapshot-exceptions.md"],
  // the declined base class, named where the decision's reasoning now lives
  ["Z2UI5_CL_APP", "docs/agents/decisions.md"],
  ["Z2UI5_IF_ACTION", "docs/removal-plan.md"],
  // the removal plan records that this popup class was dropped in 1.142.0
  // without a replacement, as the reason not to repeat that for the other 17
  ["Z2UI5_CL_POP_BAL", "docs/removal-plan.md"],
  // the removal plan's entry of 2026-11-19 says what this class was reduced
  // to (the request parser of the windowed table); the table went on
  // 2026-12-02 and the class with it
  ["Z2UI5_CL_UI5_SRV_WINDOW", "docs/removal-plan.md"],
]);

// Same idea again, but for a name that several files have to keep saying. The
// JSON reader lived in src/02 for two weeks and was removed unshipped
// (2026-09-14): the changelog entry that records the removal has to name it,
// the removal plan's JSON item explains why the gap is closed WITHOUT it, and
// building-apps.md tells an agent not to reach for a substitute. Three
// passages about an absence, so the name is right in each - and nowhere else.
const HISTORICAL_FILES = new Map([
  ["Z2UI5_CL_UI5_JSON", new Set(["changelog.txt", "docs/removal-plan.md", "docs/agents/building-apps.md"])],
  // The js_loader popup was deleted from src/99/02 together with the z2ui5
  // global it existed to write into (maintainer decision 2026-09-22): the
  // changelog entry announces the removal, the removal plan records it,
  // decisions.md records it as the one deletion that decision covers, and the
  // rule-5 exceptions page names it as the producer of cs_event-z2ui5.
  ["Z2UI5_CL_POP_JS_LOADER", new Set(["changelog.txt", "docs/removal-plan.md", "docs/agents/decisions.md", "docs/agents/api-snapshot-exceptions.md"])],
  // The language model seam and the guide class left the core on 2026-11-28
  // (maintainer decision): the changelog announces it (and its unreleased
  // section still carries the entries that added them), the removal plan and
  // decisions.md record it, AGENTS.md tells an agent not to bring one back,
  // and building-apps.md says what an app uses instead.
  ...["Z2UI5_IF_UI5_LLM", "Z2UI5_CX_UI5_LLM", "Z2UI5_CL_UI5_LLM", "Z2UI5_CL_UI5_LLM_GUIDE"].map((name) => [
    name,
    new Set(["changelog.txt", "docs/removal-plan.md", "docs/agents/decisions.md", "docs/agents/building-apps.md", "AGENTS.md", "docs/agents/api-snapshot-exceptions.md"]),
  ]),
]);

// Same idea, per file: the abap-check catalogue is a list of defects that
// shipped, so it names the objects as they were named when they broke - the
// file whose missing final newline is the evidence, and both halves of the
// #2564 rename, the old class name and the interface name the sweep invented.
// The two *_APP_SERIALIZER names are the same kind of entry and the sharpest
// one: the defect IS the name. At 27 characters they were the only objects in
// the tree over the 25-character rename budget, which is what the entry
// teaches - so it has to print them at the length that broke, and they were
// renamed to z2ui5_if_ui5_serializer / z2ui5_cl_ui5_serializer (23) in the
// same change (#2772). The entry names both the old and the new spelling, so
// a reader who looks the old one up is not left guessing.
const HISTORICAL_IN = new Map([
  [".claude/skills/abap-check/SKILL.md", new Set([
    "Z2UI5_IF_ACTION", "Z2UI5_CL_EXIT", "Z2UI5_IF_USER_EXIT",
    "Z2UI5_IF_UI5_APP_SERIALIZER", "Z2UI5_CL_UI5_APP_SERIALIZER",
  ])],
]);

// A trailing underscore or a `*` after it means a PREFIX is being discussed
// (`z2ui5_cl_ui5_*`, the naming scheme itself), not an object - and a prefix
// names no object by design.
const NAME = /\bZ2UI5_(?:CL|CX|IF)_[A-Z0-9_]+\*?/gi;
const isPrefix = (raw) => raw.endsWith("_") || raw.endsWith("*");

function walk(dir, depth, ext, out = []) {
  const abs = join(ROOT, dir);
  if (!existsSync(abs)) return out;
  for (const entry of readdirSync(abs, { withFileTypes: true })) {
    if (entry.name === "node_modules" || entry.name === "build") continue;
    const rel = dir === "." ? entry.name : `${dir}/${entry.name}`;
    if (entry.isDirectory()) {
      if (depth > 0) walk(rel, depth - 1, ext, out);
    } else if (ext.some((e) => entry.name.endsWith(e))) {
      out.push(rel);
    }
  }
  return out;
}

// what the repository ships, by file name - abapGit derives the object name
// from it, so the file name IS the object name (same rule dynamic-name-gate
// uses)
const shipped = new Set();
(function collect(dir) {
  for (const entry of readdirSync(join(ROOT, dir), { withFileTypes: true })) {
    const rel = `${dir}/${entry.name}`;
    if (entry.isDirectory()) collect(rel);
    else {
      const m = entry.name.match(/^(z2ui5_[a-z0-9_]+)\.(clas|intf)\.abap$/);
      if (m) shipped.add(m[1].toUpperCase());
    }
  }
})("src");

const files = PROSE.flatMap(({ dir, depth, ext }) => walk(dir, depth, ext));

const findings = [];
for (const file of files) {
  let lines = readFileSync(join(ROOT, file), "utf8").split("\n");
  if (file === CHANGELOG) {
    const released = lines.findIndex((l) => RELEASED_HEADING.test(l));
    if (released > -1) lines = lines.slice(0, released);
  }
  lines.forEach((line, index) => {
    for (const raw of line.match(NAME) ?? []) {
      if (isPrefix(raw)) continue;
      const name = raw.toUpperCase();
      if (shipped.has(name) || EXTERNAL.has(name)) continue;
      if (EXTERNAL_PATTERNS.some((p) => p.re.test(name))) continue;
      if (HISTORICAL.get(name) === file) continue;
      if (HISTORICAL_IN.get(file)?.has(name)) continue;
      if (HISTORICAL_FILES.get(name)?.has(file)) continue;
      findings.push({ file, line: index + 1, name: raw });
    }
  });
}

if (findings.length > 0) {
  console.log("Prose naming an object this repository does not ship:");
  console.log("");
  for (const f of findings) console.log(`  ${f.file}:${f.line}  ${f.name}`);
  console.log("");
  console.log("A reader who looks one of these up finds nothing, and cannot tell whether");
  console.log("the object was renamed, removed, or never existed. Correct the name, or -");
  console.log("if it genuinely belongs to another repository - add it to EXTERNAL in this");
  console.log("file with the reason.");
  process.exit(1);
}

const external = EXTERNAL.size === 1 ? "1 external name" : `${EXTERNAL.size} external names`;
console.log(
  `prose-name: ${files.length} file(s) checked, every name resolves - OK (${external} allowed)`,
);
