// @ts-check
const { test, expect } = require("@playwright/test");
const fs = require("fs");
const os = require("os");
const path = require("path");
const { pathToFileURL } = require("url");

// ---------------------------------------------------------------------
// node/setup/own-apps.mjs - the bin abap2ui5-own-apps of
// @abap2ui5/node-runtime. A transpile writes the host's classes into
// output/project/ AND a second copy of every library object into a folder of
// its own next to it, and the host's classes import what they extend
// relatively, into those folders; imported as they are, they load that copy
// and a second CX_ROOT replaces the package's. The helper keeps project/ and
// points every other import at the package's own module of that name.
//
// Here on a synthetic transpile output, in the transpiler's import shapes -
// the whole recipe, with a real transpile and the framework catching what an
// app raises, is `npm run pack:node-runtime -- --check`.
// ---------------------------------------------------------------------

const MODULE = path.join(__dirname, "..", "setup", "own-apps.mjs");

/** @type {any} */
let mod;
const load = async () => (mod ??= await import(pathToFileURL(MODULE).href));

function tree(files) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "own-apps-"));
  for (const [name, text] of Object.entries(files)) {
    fs.mkdirSync(path.dirname(path.join(dir, name)), { recursive: true });
    fs.writeFileSync(path.join(dir, name), text);
  }
  return dir;
}

/* what the package's output/ holds: the framework in project/, the libraries beside it */
const PACKAGE_OUTPUT = {
  "init.mjs": "",
  "project/z2ui5_if_app.intf.mjs": "",
  "open-abap-core/cx_root.clas.mjs": "",
  "open-abap-core/cx_static_check.clas.mjs": "",
  "open-abap-core/#ui2#cl_json.clas.mjs": "",
};

test("imports into a script that node started without its extension", () => {
  // `node build` resolves build.js, and argv[1] stays the path as typed: no
  // file of that name. Asking for its real path to tell "run as the bin"
  // from "imported" threw there, and the import failed with ENOENT
  const { spawnSync } = require("child_process");
  const dir = tree({
    "build.js": `(async () => {
      for (const file of ${JSON.stringify([MODULE, path.join(path.dirname(MODULE), "transpile.mjs")])}) {
        await import(require("url").pathToFileURL(file).href);
      }
      console.log("imported");
    })().catch((e) => { console.error(e.message); process.exit(1); });`,
  });
  try {
    const r = spawnSync(process.execPath, ["build"], { cwd: dir, encoding: "utf8" });
    expect(r.stderr).toBe("");
    expect(r.stdout.trim()).toBe("imported");
    expect(r.status).toBe(0);
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("keeps the host's files and points every other import at the package", async () => {
  const { ownApps } = await load();
  const runtimeOutput = tree(PACKAGE_OUTPUT);
  const output = tree({
    // the transpile's copies of the libraries - not the host's
    "open-abap-core/cx_root.clas.mjs": "// a second copy",
    "open-abap-core/cx_static_check.clas.mjs": "// a second copy",
    "open-abap-core/#ui2#cl_json.clas.mjs": "// a second copy",
    "open-abap-core/cx_root.clas.mjs.map": "{}",
    "downport/z2ui5_if_app.intf.mjs": "// a second copy",
    // its generated files - not the host's either
    "init.mjs": 'await import("./open-abap-core/cx_root.clas.mjs");\nawait import("./project/zcl_app.clas.mjs");\n'
      + 'await import("./project/zcx_app_error.clas.mjs");\nawait import("./project/zcl_a_first.clas.mjs");\n',
    "_init.mjs": 'import "./project/zcl_app.clas.mjs";\n',
    "index.mjs": 'import "./init.mjs";\n',
    // the host's
    "project/zcx_app_error.clas.mjs": 'const {cx_static_check} = await import("../open-abap-core/cx_static_check.clas.mjs");\n'
      + 'const {cx_root} = await import("../open-abap-core/cx_root.clas.mjs");\nclass zcx_app_error extends cx_static_check {}\n'
      + 'abap.Classes["ZCX_APP_ERROR"] = zcx_app_error;\nexport {zcx_app_error};\n',
    "project/zcl_app.clas.mjs": 'await import("./zcl_app.clas.locals.mjs");\nconst {zcx_app_error} = await import("./zcx_app_error.clas.mjs");\n'
      + 'const {cl_json} = await import("../open-abap-core/%23ui2%23cl_json.clas.mjs");\n'
      + 'const {z2ui5_if_app} = await import("../downport/z2ui5_if_app.intf.mjs");\n'
      + 'const text = `await import("../open-abap-core/cx_root.clas.mjs")`;\nexport {};\n',
    "project/zcl_app.clas.locals.mjs": 'const {cx_root} = await import("../open-abap-core/cx_root.clas.mjs");\nexport {};\n',
    "project/zcl_app.clas.mjs.map": "{}",
    "project/zcl_a_first.clas.mjs": "export {};\n",
  });
  const apps = path.join(os.tmpdir(), `own-apps-out-${process.pid}-${Date.now()}`);
  try {
    const { files, modules } = ownApps({ output, apps, runtimeOutput });
    expect(files.sort()).toEqual(["index.mjs", "zcl_a_first.clas.mjs", "zcl_app.clas.locals.mjs", "zcl_app.clas.mjs",
      "zcl_app.clas.mjs.map", "zcx_app_error.clas.mjs"]);
    expect(fs.readdirSync(apps).sort()).toEqual(files.sort());
    // the order of the transpile's init.mjs, not the alphabet
    expect(modules).toEqual(["zcl_app.clas.mjs", "zcx_app_error.clas.mjs", "zcl_a_first.clas.mjs"]);

    const error = fs.readFileSync(path.join(apps, "zcx_app_error.clas.mjs"), "utf8");
    expect(error).toContain('await import("@abap2ui5/node-runtime/output/open-abap-core/cx_static_check.clas.mjs")');
    expect(error).toContain('await import("@abap2ui5/node-runtime/output/open-abap-core/cx_root.clas.mjs")');
    const app = fs.readFileSync(path.join(apps, "zcl_app.clas.mjs"), "utf8");
    // the host's own files stay relative, and a name with # keeps its encoding
    expect(app).toContain('await import("./zcl_app.clas.locals.mjs")');
    expect(app).toContain('await import("./zcx_app_error.clas.mjs")');
    expect(app).toContain('await import("@abap2ui5/node-runtime/output/open-abap-core/%23ui2%23cl_json.clas.mjs")');
    // a library folder of the host's transpile named otherwise than the
    // package's: the file name says which module it is
    expect(app).toContain('await import("@abap2ui5/node-runtime/output/project/z2ui5_if_app.intf.mjs")');
    // a string literal that reads like an import is text, not an import
    expect(app).toContain('const text = `await import("../open-abap-core/cx_root.clas.mjs")`;');
    expect(fs.readFileSync(path.join(apps, "zcl_app.clas.locals.mjs"), "utf8"))
      .toContain('await import("@abap2ui5/node-runtime/output/open-abap-core/cx_root.clas.mjs")');
    expect(fs.readFileSync(path.join(apps, "index.mjs"), "utf8").split("\n").filter((l) => l.startsWith("await")))
      .toEqual(['await import("./zcl_app.clas.mjs");', 'await import("./zcx_app_error.clas.mjs");', 'await import("./zcl_a_first.clas.mjs");']);
  } finally {
    for (const dir of [runtimeOutput, output, apps]) fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("stops on an import it does not know how to point at the package", async () => {
  const { ownApps } = await load();
  const runtimeOutput = tree(PACKAGE_OUTPUT);
  const output = tree({
    "open-abap-core/cx_root.clas.mjs": "",
    "project/zcl_app.clas.mjs": 'export {x} from "../open-abap-core/cx_root.clas.mjs";\n',
  });
  const apps = path.join(os.tmpdir(), `own-apps-out-${process.pid}-${Date.now()}-2`);
  try {
    expect(() => ownApps({ output, apps, runtimeOutput })).toThrow(/zcl_app\.clas\.mjs:1 imports \.\.\/open-abap-core\/cx_root\.clas\.mjs/);
    expect(fs.existsSync(apps)).toBe(false);
  } finally {
    for (const dir of [runtimeOutput, output, apps]) fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("stops on an import of a module the package does not have", async () => {
  const { ownApps } = await load();
  const runtimeOutput = tree(PACKAGE_OUTPUT);
  const output = tree({
    "other-lib/zcl_other.clas.mjs": "",
    "project/zcl_app.clas.mjs": 'const {zcl_other} = await import("../other-lib/zcl_other.clas.mjs");\n',
  });
  const apps = path.join(os.tmpdir(), `own-apps-out-${process.pid}-${Date.now()}-3`);
  try {
    expect(() => ownApps({ output, apps, runtimeOutput })).toThrow(/zcl_app\.clas\.mjs:1 imports \.\.\/other-lib\/zcl_other\.clas\.mjs, which is neither/);
    expect(fs.existsSync(apps)).toBe(false);
  } finally {
    for (const dir of [runtimeOutput, output, apps]) fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("stops on a class of the host's that has the name of one of the package's", async () => {
  const { ownApps } = await load();
  const runtimeOutput = tree(PACKAGE_OUTPUT);
  const output = tree({ "project/cx_root.clas.mjs": "export {};\n", "project/zcl_app.clas.mjs": "export {};\n" });
  try {
    expect(() => ownApps({ output, apps: path.join(output, "apps"), runtimeOutput })).toThrow(/would replace the package's in the runtime: cx_root\.clas\.mjs/);
  } finally {
    for (const dir of [runtimeOutput, output]) fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("keeps the host's DDIC (project/_ddic.mjs) and imports it before the classes - no class of the package's name", async () => {
  // transpiler 2.14 on writes a _ddic.mjs into every origin folder - the
  // package's output/ has one in project/ too - and the host's holds the
  // DDIC of its own tables and data elements: 1.149.0 refused it as a class
  // that would replace the package's, so no host with a table could build
  const { ownApps } = await load();
  const runtimeOutput = tree({ ...PACKAGE_OUTPUT, "project/_ddic.mjs": 'abap.DDIC["Z2UI5_T_01"] = {};\n',
    "open-abap-core/_ddic.mjs": 'abap.DDIC["T100"] = {};\n' });
  const output = tree({
    "open-abap-core/_ddic.mjs": "// a second copy",
    "init.mjs": 'await import("./open-abap-core/_ddic.mjs");\nawait import("./project/_ddic.mjs");\nawait import("./project/zcl_app.clas.mjs");\n',
    "project/_ddic.mjs": 'abap.DDIC["ZAPP_T_01"] = {};\n',
    "project/zcl_app.clas.mjs": 'const {cx_root} = await import("../open-abap-core/cx_root.clas.mjs");\nexport {};\n',
  });
  const apps = path.join(os.tmpdir(), `own-apps-out-${process.pid}-${Date.now()}-ddic`);
  try {
    const { files, modules } = ownApps({ output, apps, runtimeOutput });
    expect(files.sort()).toEqual(["_ddic.mjs", "index.mjs", "zcl_app.clas.mjs"]);
    expect(modules).toEqual(["zcl_app.clas.mjs"]);
    expect(fs.readFileSync(path.join(apps, "_ddic.mjs"), "utf8")).toBe('abap.DDIC["ZAPP_T_01"] = {};\n');
    expect(fs.readFileSync(path.join(apps, "index.mjs"), "utf8").split("\n").filter((l) => l.startsWith("await")))
      .toEqual(['await import("./_ddic.mjs");', 'await import("./zcl_app.clas.mjs");']);
  } finally {
    for (const dir of [runtimeOutput, output, apps]) fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("a project/ with nothing but the DDIC holds none of the host's classes", async () => {
  const { ownApps } = await load();
  const runtimeOutput = tree({ ...PACKAGE_OUTPUT, "project/_ddic.mjs": "" });
  const output = tree({ "init.mjs": "", "project/_ddic.mjs": 'abap.DDIC["ZAPP_T_01"] = {};\n' });
  try {
    expect(() => ownApps({ output, apps: path.join(output, "apps"), runtimeOutput })).toThrow(/is empty - which of the classes are yours/);
  } finally {
    for (const dir of [runtimeOutput, output]) fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("says so when nothing in the output is the host's", async () => {
  const { ownApps } = await load();
  const runtimeOutput = tree(PACKAGE_OUTPUT);
  const output = tree({ "open-abap-core/cx_root.clas.mjs": "", "init.mjs": "", "project/.keep": "" });
  try {
    expect(() => ownApps({ output, apps: path.join(output, "apps"), runtimeOutput })).toThrow(/which of the classes are yours/);
  } finally {
    for (const dir of [runtimeOutput, output]) fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("reads the flat output of a transpiler before 2.14", async () => {
  // abap2UI5/protocol's conformance host transpiles with 2.13: no project/,
  // the host's classes flat among the library copies and the generated files
  const { ownApps } = await load();
  const runtimeOutput = tree(PACKAGE_OUTPUT);
  const output = tree({
    "cx_root.clas.mjs": "// a second copy",
    "cx_root.clas.mjs.map": "{}",
    "cx_static_check.clas.mjs": "// a second copy",
    "z2ui5_if_app.intf.mjs": "// a second copy",
    "init.mjs": 'await import("./cx_root.clas.mjs");\nawait import("./zcl_app.clas.mjs");\nawait import("./zcx_app_error.clas.mjs");\n',
    "_init.mjs": 'import "./zcl_app.clas.mjs";\n',
    "index.mjs": 'import "./init.mjs";\n',
    "zcx_app_error.clas.mjs": 'const {cx_static_check} = await import("./cx_static_check.clas.mjs");\nexport {};\n',
    "zcl_app.clas.mjs": 'const {zcx_app_error} = await import("./zcx_app_error.clas.mjs");\n'
      + 'const {z2ui5_if_app} = await import("./z2ui5_if_app.intf.mjs");\nexport {};\n',
    "zcl_app.clas.mjs.map": "{}",
  });
  const apps = path.join(os.tmpdir(), `own-apps-out-${process.pid}-${Date.now()}-flat`);
  try {
    const { files, modules } = ownApps({ output, apps, runtimeOutput });
    expect(files.sort()).toEqual(["index.mjs", "zcl_app.clas.mjs", "zcl_app.clas.mjs.map", "zcx_app_error.clas.mjs"]);
    expect(modules).toEqual(["zcl_app.clas.mjs", "zcx_app_error.clas.mjs"]);
    expect(fs.readFileSync(path.join(apps, "zcx_app_error.clas.mjs"), "utf8"))
      .toContain('await import("@abap2ui5/node-runtime/output/open-abap-core/cx_static_check.clas.mjs")');
    const app = fs.readFileSync(path.join(apps, "zcl_app.clas.mjs"), "utf8");
    expect(app).toContain('await import("./zcx_app_error.clas.mjs")');
    expect(app).toContain('await import("@abap2ui5/node-runtime/output/project/z2ui5_if_app.intf.mjs")');
  } finally {
    for (const dir of [runtimeOutput, output, apps]) fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("says so when nothing in a flat output is the host's", async () => {
  const { ownApps } = await load();
  const runtimeOutput = tree(PACKAGE_OUTPUT);
  const output = tree({ "cx_root.clas.mjs": "", "init.mjs": "", "_init.mjs": "" });
  try {
    expect(() => ownApps({ output, apps: path.join(output, "apps"), runtimeOutput })).toThrow(/every file in .* is the package's own - which of the classes are yours/);
  } finally {
    for (const dir of [runtimeOutput, output]) fs.rmSync(dir, { recursive: true, force: true });
  }
});

// The apps folder is removed whole before the classes are written, so it has
// to be one this tool wrote: `abap2ui5-own-apps output .` took the host's
// project with it, and a folder named by mistake everything in it.
test("empties only a folder of its own - never the output, the project, or a folder of the host's", async () => {
  const { ownApps } = await load();
  const runtimeOutput = tree(PACKAGE_OUTPUT);
  const output = tree({ "project/zcl_app.clas.mjs": "export {};\n" });
  const host = tree({ "notes.txt": "the host's" });
  const apps = path.join(os.tmpdir(), `own-apps-out-${process.pid}-${Date.now()}`);
  try {
    // the output itself, and a folder around it
    expect(() => ownApps({ output, apps: output, runtimeOutput })).toThrow(/is or holds the transpile output/);
    expect(() => ownApps({ output, apps: path.dirname(output), runtimeOutput })).toThrow(/is or holds the transpile output/);
    // the folder the host runs in
    expect(() => ownApps({ output, apps: host, runtimeOutput, cwd: host })).toThrow(/is or holds the folder this runs in/);
    // a folder of the host's with something else in it
    expect(() => ownApps({ output, apps: host, runtimeOutput, cwd: os.tmpdir() })).toThrow(/holds no index\.mjs of abap2ui5-own-apps/);
    expect(fs.readFileSync(path.join(host, "notes.txt"), "utf8")).toBe("the host's");
    expect(fs.existsSync(path.join(output, "project", "zcl_app.clas.mjs"))).toBe(true);
    // ...while its own folder is written again and again
    ownApps({ output, apps, runtimeOutput });
    fs.writeFileSync(path.join(apps, "stale.clas.mjs"), "");
    ownApps({ output, apps, runtimeOutput });
    expect(fs.readdirSync(apps).sort()).toEqual(["index.mjs", "zcl_app.clas.mjs"]);
  } finally {
    for (const dir of [runtimeOutput, output, host, apps]) fs.rmSync(dir, { recursive: true, force: true });
  }
});
