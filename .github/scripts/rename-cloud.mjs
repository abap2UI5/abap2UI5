#!/usr/bin/env node
/*
 * rename-cloud.mjs - the namespace rename of the branch `cloud`: the tree
 * tools/build-cloud.mjs builds (src/ with cloud/src/03 in place of src/03),
 * every z2ui5_* object and the service objects of cloud/src/03/01 renamed.
 *
 *   node tools/build-cloud.mjs
 *   node .github/scripts/rename-cloud.mjs <name>
 *
 * <name> is what build-rename takes: a customer name (zmyui5) or a
 * registered namespace with both slashes (/z2ui5/, /ca2ui5/). The renamed
 * src/ is written to tools/out/cloud-renamed/src.
 *
 * One `abaplint --rename` over tools/out/cloud/src with .github/abaplint/
 * rename.jsonc - the catch-all pattern of the framework - plus abaplint's
 * renamers of HTTP, SCO2 and SIA6 (from @abaplint/cli 2.120.124) for the
 * service package: the HTTP service Z2UI5 becomes <SERVICE> (ZMYUI5, or
 * /Z2UI5/UI5 for a namespace), its inbound service <SERVICE>_HTTP and that
 * one's IAM app <SERVICE>_HTTP_IBS; the handler is renamed with the rest and
 * the HTTP service follows it. abap2UI5/distributions renames its cloud
 * deliveries the same way (build.mjs, renameCloudService) - keep the two in
 * step.
 *
 * Not renamed and not delivered:
 *   - the SUSH of the HTTP service: its object name is a hash the system
 *     derives from the service; the system creates it with the service
 *   - cloud/src/03/02, the launchpad integration (IAM app, business catalog,
 *     assignment): it names that hash and the deployed Fiori app of the
 *     original (Z2UI5_UI5R), neither of which exists renamed
 * The result runs as an HTTP service; a launchpad tile is set up in the
 * system. Its generated frontend (src/01/03) is regenerated under the
 * installation's own UI5 namespace, as for the other branches
 * (rename-frontend.mjs).
 */
import { spawnSync } from "node:child_process";
import { existsSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { join, posix } from "node:path";
import { fileURLToPath } from "node:url";
import { parseJsonc } from "../shared/rename.mjs";
import { originalName } from "./rename-frontend.mjs";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));
const TREE = join(ROOT, "tools/out/cloud");
const OUT = join(ROOT, "tools/out/cloud-renamed");
const RUN_CONFIG = join(TREE, ".rename_run.json");
const OLD = "z2ui5";

const fail = (msg) => {
  console.error(`rename-cloud: ${msg}`);
  process.exit(1);
};

const name = (process.argv[2] ?? "").toLowerCase();
const customer = /^[a-z][a-z0-9_]{0,9}$/.test(name) && !name.endsWith("_") && name !== OLD;
const namespace = /^\/[a-z0-9][a-z0-9_]{0,7}\/$/.test(name);
if (!customer && !namespace) fail("usage: node .github/scripts/rename-cloud.mjs <name>   (zmyui5, or a namespace: /ca2ui5/)");
const prefix = customer ? `${name}_` : name;
// the HTTP service: the name itself, or <namespace>UI5 (a namespace alone is no object name)
const S = customer ? name.toUpperCase() : `${name.toUpperCase()}UI5`;
const stem = (objectName) => objectName.toLowerCase().replace(/\//g, "#");

if (!existsSync(join(TREE, "src/03/01"))) fail("tools/out/cloud/src/03/01 not found - run node tools/build-cloud.mjs first");

// rename.jsonc for the prefix, its paths from the cloud tree's root
const CONFIG_DIR = ".github/abaplint";
const text = readFileSync(join(ROOT, CONFIG_DIR, "rename.jsonc"), "utf8");
if (!text.includes("znamespace_")) fail("rename.jsonc carries no placeholder znamespace_");
const config = parseJsonc(text.split("znamespace_").join(prefix), "rename.jsonc");
const fromTree = (p) => {
  // a path of rename.jsonc (relative to .github/abaplint) as one relative to tools/out/cloud
  const fromRoot = posix.normalize(posix.join(CONFIG_DIR, p.replace(/^\//, "")));
  return `/${posix.join("../../..", fromRoot)}`;
};
config.global = {
  ...config.global,
  files: "/src/**/*.*",
  // what is neither renamed nor delivered - the header says why
  exclude: ["/src/03/02/", "\\.sush\\.xml$"],
};
config.dependencies = [
  ...(config.dependencies ?? []).map((d) => (d.folder ? { ...d, folder: fromTree(d.folder) } : d)),
  // the handler's interface on ABAP Cloud, as the cloud tree's own
  // abaplint.jsonc takes it (npm run deps fetches open-abap-core)
  {
    folder: fromTree("/../../node/deps/open-abap-core"),
    files: "/src/http/if_{http_service_extension,web_http_request,web_http_response}.intf.*",
  },
];
config.rename = {
  ...config.rename,
  output: "../cloud-renamed",
  // before the catch-all: abaplint takes the first pattern that matches
  patterns: [
    { type: "^HTTP$", oldName: `^${OLD}$`, newName: S },
    { type: "^SCO2$", oldName: `^${OLD}_http$`, newName: `${S}_HTTP` },
    { type: "^SIA6$", oldName: `^${OLD}_http_ibs$`, newName: `${S}_HTTP_IBS` },
    ...config.rename.patterns,
  ],
};
// rename.jsonc allows the framework's object types only; the service
// package brings HTTP, SCO2 and SIA6
if (config.rules?.allowed_object_types) delete config.rules.allowed_object_types;

const cli = join(ROOT, "node_modules/@abaplint/cli/abaplint");
if (!existsSync(cli)) fail("node_modules/@abaplint/cli not found - run npm ci first");
rmSync(OUT, { recursive: true, force: true });
writeFileSync(RUN_CONFIG, JSON.stringify(config, null, 2) + "\n");
let run;
try {
  run = spawnSync(process.execPath, [cli, RUN_CONFIG, "--rename"], { cwd: TREE, stdio: "inherit" });
} finally {
  rmSync(RUN_CONFIG, { force: true });
}
if (run.error) fail(`abaplint did not run: ${run.error.message}`);
if (run.status !== 0) process.exit(run.status ?? 1);
const src = join(OUT, "src");
if (!existsSync(src)) fail("abaplint wrote no tools/out/cloud-renamed/src");

// the service package: every object under its new name, and nothing left
// that names an object of the original
const handler = `${prefix}cl_ui5_icf_handler`.toUpperCase();
const expected = {
  "package.devc.xml": [],
  [`${stem(S)}.http.xml`]: [`<HTTPID>${S}</HTTPID>`, `<ID>${S}</ID>`, `<SERVICEHANDLER>${handler}</SERVICEHANDLER>`],
  [`${stem(S)}_http.sco2.xml`]: [`<IBS_ID>${S}_HTTP</IBS_ID>`, `<NAME>${S}_HTTP</NAME>`, `<HTTP_SERVICE_ID>${S}</HTTP_SERVICE_ID>`],
  [`${stem(S)}_http_ibs.sia6.xml`]: [`<NAME>${S}_HTTP_IBS</NAME>`, `<APP_ID>${S}_HTTP_IBS</APP_ID>`, `<SECONDARY_ID>${S}_HTTP</SECONDARY_ID>`],
  [`${stem(handler)}.clas.xml`]: [`<CLSNAME>${handler}</CLSNAME>`],
  [`${stem(handler)}.clas.abap`]: [handler.toLowerCase(), `${prefix}cl_ui5_http_handler=>`],
};
const service = join(src, "03");
const top = readdirSync(service).sort();
if (top.join() !== "01,package.devc.xml") fail(`src/03: ${top.join(", ")} - expected 01 and package.devc.xml alone`);
const files = readdirSync(join(service, "01")).sort();
if (files.join() !== Object.keys(expected).sort().join()) {
  fail(`src/03/01: ${files.join(", ")}\n  expected ${Object.keys(expected).sort().join(", ")} - cloud/src/03 changed, or abaplint renamed differently`);
}
for (const file of files) {
  const path = join(service, "01", file);
  // the descriptions name the service as text ("HTTP Service Z2UI5")
  const body = readFileSync(path, "utf8").split(`HTTP Service ${OLD.toUpperCase()}<`).join(`HTTP Service ${S}<`);
  for (const value of expected[file]) {
    if (!body.toLowerCase().includes(value.toLowerCase())) fail(`src/03/01/${file}: ${value} not found`);
  }
  // what is left may name the product (abap2UI5), never an object
  const left = new RegExp(`(?<![A-Za-z0-9_/#])${originalName(name)}`, "i").exec(body);
  if (left) fail(`src/03/01/${file}: still names ${body.slice(left.index, left.index + 40).split("\n")[0]}`);
  writeFileSync(path, body);
}
// the frontend under the installation's own UI5 namespace (rename-frontend.mjs)
const frontend = spawnSync(process.execPath, [join(ROOT, ".github/scripts/rename-frontend.mjs"), name, src], { cwd: ROOT, stdio: "inherit" });
if (frontend.status !== 0) fail("the frontend could not be generated under the installation's UI5 namespace");
const original = new RegExp(`(^|[\\\\/])${originalName(name)}[ ._]`, "i");
const kept = readdirSync(src, { recursive: true }).map(String).filter((f) => original.test(f));
if (kept.length) fail(`still named after the original:\n  ${kept.join("\n  ")}`);
console.log(`rename-cloud: tools/out/cloud renamed to ${name} - HTTP service ${S}, handler ${handler.toLowerCase()} - OK`);
console.log("rename-cloud: not carried: the SUSH, the launchpad integration (src/03/02)");
