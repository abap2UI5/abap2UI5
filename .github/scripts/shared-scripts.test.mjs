#!/usr/bin/env node
/*
 * shared-scripts.test — the helpers of the two build scripts this repository
 * is the source of for some thirty others: `.github/shared/rename.mjs` (the
 * namespace rename of every addon and corpus) and
 * `.github/shared/update-deps.mjs` (the monthly dependency update).
 *
 * `check:shared` proves every copy equals the source; it cannot prove the
 * source is right. Each case below is a bug the copies carried, found on
 * 2026-11-27 - a JSONC reader that looped forever on an unclosed comment,
 * global.exclude regexes turned into literal absolute paths that matched
 * nothing, an `--out .` that deleted the checkout, a transpiler pin read
 * from a field the runtime package does not write, ranges like `1.x` turned
 * into exact versions.
 *
 *   node .github/scripts/shared-scripts.test.mjs   (npm run check:shared-scripts)
 */
import { test } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { icfUrl, leftBehind, literalsOf, nameLimit, namespaceNodeDelivered, objectOf, outRefusal, parseJsonc, pinnedRef, prefixOf, renameFunctionInterface, renamedSource, runConfig, skipPattern, tooLongNames, width } from "../shared/rename.mjs";
import { bumpManifests, formatLike, nextSpec, pinActions, transpilerOf, withoutSecrets } from "../shared/update-deps.mjs";

test("JSONC: comments, trailing commas, // inside a string", () => {
  const text = '{\n  // a comment\n  "url": "https://github.com/x/y", /* block */\n  "a": [1, 2,],\n}\n';
  assert.deepEqual(parseJsonc(text), { url: "https://github.com/x/y", a: [1, 2] });
});

test("JSONC: an unclosed block comment is an error, not an endless loop", () => {
  assert.throws(() => parseJsonc('{ "a": 1 /* never closed\n', "x.jsonc"), /x\.jsonc: a \/\* comment is never closed/);
});

test("rename: global.exclude goes to every rule unchanged", () => {
  const exclude = ["/src/cloud/", "\\.testclasses\\.abap$"];
  const config = runConfig({ source: "src", prefix: "zmy_", own: { global: { exclude } }, output: ".github/abaplint/output" });
  for (const rule of Object.values(config.rules)) assert.deepEqual(rule, { exclude });
  // the run config sits at the root: its paths are root paths
  assert.deepEqual(config.global.files, ["/src/**/*.*"]);
  assert.equal(config.rename.output, ".github/abaplint/output");
});

test("rename: the clones, the skipped paths and the order of the other dependencies", () => {
  const config = runConfig({
    source: "conformance/apps/abap",
    deps: [["abap2ui5", "/src/0[0-2]/**/*.*"]],
    skipped: ["/repo/src/01/"],
    others: [{ url: "a", level: 0 }, { url: "b", level: 2 }],
    prefix: "/ns/",
    renameOwn: "^z((?:cl|if)_.*)$",
    output: "out",
  });
  assert.deepEqual(config.global.files, ["/conformance/apps/abap/**/*.*", "/.github/abaplint/rename-deps/abap2ui5/src/0[0-2]/**/*.*"]);
  assert.deepEqual(config.global.exclude, ["/repo/src/01/"]);
  // neither an API repository: by level, the addon's own (0) first
  assert.deepEqual(config.dependencies, [{ url: "a" }, { url: "b" }]);
  // the wider API first, whoever lists it: rap-runtime's steampunk-2305-api
  // before abap2UI5's intersect, abap2UI5's intersect before
  // connector-http's abaplint/deps
  const order = (others) => runConfig({ source: "src", others, prefix: "/ns/", output: "out" }).dependencies.map((d) => d.url);
  assert.deepEqual(order([
    { url: "https://github.com/abaplint/deps", level: 0 },
    { url: "https://github.com/abapedia/steampunk-2305-api-intersect-702", level: 1 },
    { url: "https://github.com/abapedia/steampunk-2305-api.git", level: 2 },
    { url: "https://github.com/x/other", level: 0 },
  ]), [
    "https://github.com/abapedia/steampunk-2305-api.git",
    "https://github.com/abapedia/steampunk-2305-api-intersect-702",
    "https://github.com/abaplint/deps",
    "https://github.com/x/other",
  ]);
  assert.equal(width("https://github.com/Open-ABAP/open-abap-core/"), 2);
  // the Gateway names first, then the catch-all and the repository's own
  assert.deepEqual(config.rename.patterns.map((p) => [p.type, p.newName]), [
    ["IWMO|IWSV", "/ns/$1"],
    [config.rename.patterns[1].type, "/ns/$1"],
    [config.rename.patterns[1].type, "/ns/$1"],
  ]);
  assert.match("Z2UI5_FOO_SRV                      0001", new RegExp(config.rename.patterns[0].oldName, "i"));
  assert.equal("Z2UI5_FOO_SRV                      0001".replace(new RegExp(config.rename.patterns[0].oldName, "i"), "/ns/$1"), "/ns/FOO_SRV");
  assert.equal(config.rename.literals, undefined);
  assert.equal(config.global.skipGeneratedGatewayClasses, undefined);
  assert.equal(config.rules.check_syntax, true);
  // rename.literals only when the repository asks for it, and the lint's
  // skipGenerated* settings, nothing else of its global block
  const segw = runConfig({ source: "src", prefix: "/ns/", output: "out", literals: true,
    own: { global: { files: "/x/**", skipGeneratedGatewayClasses: true, skipGeneratedFunctionGroups: false, noIssues: ["/src/a.clas.abap"] } } });
  assert.equal(segw.rename.literals, true);
  assert.equal(segw.global.skipGeneratedGatewayClasses, true);
  assert.equal(segw.global.skipGeneratedFunctionGroups, false);
  assert.deepEqual(segw.global.noIssues, ["/src/a.clas.abap", "rename-deps/.*\\.testclasses\\.abap$"]);
  assert.ok(new RegExp(segw.global.noIssues[1]).test(".github/abaplint/rename-deps/ui-toolkit/src/01/z2ui5_cl_a.clas.testclasses.abap"));
  assert.ok(!new RegExp(segw.global.noIssues[1]).test("src/z2ui5_cl_a.clas.testclasses.abap"));
  assert.deepEqual(segw.global.files, ["/src/**/*.*"]);
});

test("rename: a skipped path is a root path, not one of this machine", () => {
  const dir = new RegExp(skipPattern("src/03/", true), "i");
  const file = new RegExp(skipPattern("src/01/z2ui5_cl_x.clas.abap", false), "i");
  assert.ok(!skipPattern("src/03", true).includes(process.cwd()));
  assert.ok(dir.test("/home/a/repo/src/03/z2ui5_t_01.tabl.xml"));
  assert.ok(dir.test("D:/b/repo/src/03/02/x.wapa.xml"));
  assert.ok(!dir.test("/home/a/repo/src/031/x.clas.abap"));
  assert.ok(!dir.test("/home/a/repo/.github/abaplint/rename-deps/abap2ui5/src/03/x.clas.abap"));
  assert.ok(!dir.test("/tmp/abaplint-Ab12cD/src/03/x.clas.abap"));
  assert.ok(file.test("/home/a/repo/src/01/z2ui5_cl_x.clas.abap"));
  assert.ok(!file.test("/home/a/repo/src/01/z2ui5_cl_x.clas.abap.bak"));
  assert.ok(!file.test("/home/a/repo/src/01/z2ui5_clXx.clas.abap"));
});

test("rename: the renamed tree in both output layouts", () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "rename-"));
  try {
    const root = path.join(dir, "repo");
    const output = path.join(root, ".github/abaplint/output");
    assert.equal(renamedSource(output, root, "src"), undefined);
    // a config outside the root, abaplint up to 2.120.121
    const absolute = path.join(output, root, "src");
    fs.mkdirSync(absolute, { recursive: true });
    assert.equal(renamedSource(output, root, "src"), absolute);
    // a config at the root, every version
    fs.mkdirSync(path.join(output, "src"), { recursive: true });
    assert.equal(renamedSource(output, root, "src"), path.join(output, "src"));
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
});

test("rename: --out never deletes the repository, a folder above it or what the run reads", () => {
  const root = path.resolve("/work/repo");
  const keep = [path.join(root, "src"), path.join(root, ".github/abaplint"), path.join(root, ".git")];
  for (const out of [".", "..", "/", "src", "src/00", ".github", ".github/abaplint/output", ".git"]) {
    assert.ok(outRefusal(path.resolve(root, out), root, keep), out);
  }
  for (const out of [".github/out/rename_zmy", "out", "../elsewhere"]) {
    assert.equal(outRefusal(path.resolve(root, out), root, keep), undefined, out);
  }
});

test("rename: the names distributions and build-rename take, and no other", () => {
  assert.equal(prefixOf("ZMYUI5"), "zmyui5_");
  assert.equal(prefixOf("/CA2UI5/"), "/ca2ui5/");
  assert.equal(prefixOf("z_my"), "z_my_");
  assert.throws(() => prefixOf("ZMYUI5_"), /ends in '_'/);
  assert.throws(() => prefixOf("z2ui5"), /original name/);
  assert.throws(() => prefixOf("1abc"), /invalid name/);
  assert.throws(() => prefixOf("/ca2ui5"), /invalid name/);
  assert.throws(() => prefixOf("zabcdefghij"), /11 characters, this repository allows at most 10/);
  assert.throws(() => prefixOf("zabcdefg", 6, "four classes over 25"), /at most 6 \(.*four classes over 25\)/);
  // a namespace counts one less: /z2ui5/ puts as much in front as zmyui5_
  assert.equal(prefixOf("/Z2UI5/", 6), "/z2ui5/");
  assert.throws(() => prefixOf("/CA2UI5/", 6), /8 characters \(7 - a namespace counts one less\), this repository allows at most 6/);
  assert.equal(prefixOf("/abcdefgh/"), "/abcdefgh/");
  assert.throws(() => prefixOf("/abcdefghi/"), /a namespace has at most 10, slashes included/);
});

test("rename: the interface of a function module, where abaplint leaves the old names", () => {
  const renames = new Map([["Z2UI5_S_REQ", "/Z2UI5/S_REQ"], ["Z2UI5_S_RES", "ZMY_S_RES"]]);
  // the .fugr.xml: every whole name, never a longer one that starts with it
  assert.equal(
    renameFunctionInterface("<TYP>Z2UI5_S_REQ</TYP><TYP>Z2UI5_S_REQUEST</TYP><TYP>/X/Z2UI5_S_REQ</TYP>", renames, true),
    "<TYP>/Z2UI5/S_REQ</TYP><TYP>Z2UI5_S_REQUEST</TYP><TYP>/X/Z2UI5_S_REQ</TYP>");
  // a module's source: the comment block abapGit writes, not the code -
  // that is abaplint's
  assert.equal(
    renameFunctionInterface('*"     VALUE(IS_REQ) TYPE  Z2UI5_S_REQ\n*"     VALUE(ES_RES) TYPE  z2ui5_s_res\n  DATA ls TYPE z2ui5_s_req.', renames, false),
    '*"     VALUE(IS_REQ) TYPE  /Z2UI5/S_REQ\n*"     VALUE(ES_RES) TYPE  zmy_s_res\n  DATA ls TYPE z2ui5_s_req.');
  assert.equal(renameFunctionInterface("<TYP>Z2UI5_S_REQ</TYP>", new Map(), true), "<TYP>Z2UI5_S_REQ</TYP>");
});

test("rename: an ICF node's name, padded or exactly 15 characters long", () => {
  assert.deepEqual(objectOf("src/z2ui5_cci      001108d002800838e37bde4c3.sicf.xml").name, "z2ui5_cci");
  assert.equal(objectOf("src/zxxxxxxxx_agent8dc23e1f0a9b4c7d2e6f1a0b6.sicf.xml").name, "zxxxxxxxx_agent");
  assert.equal(objectOf("src/zcl_x_app.clas.xml").name, "zcl_x_app");
  assert.equal(objectOf("src/#abc#cl_x.clas.xml").name, "/abc/cl_x");
});

test("rename: a BSP goes to abaplint, with the URLs in its pages, and has 15 characters", () => {
  const config = runConfig({ source: "src", prefix: "zmy_", renameOwn: "^z((?:cl|if)_.*)$", output: "out" });
  // the catch-all and the repository's own names both hand a BSP over
  assert.ok(config.rename.patterns[1].type.split("|").includes("WAPA"));
  assert.ok(config.rename.patterns[2].type.split("|").includes("WAPA"));
  assert.equal(config.rename.urls, true);
  // never the types whose names take no prefix
  assert.ok(!/SUSO|AUTH/.test(config.rename.patterns[1].type));
  assert.equal(objectOf("src/02/z2ui5_xl.wapa.xml").type, "WAPA");
  // a page is no object, and a mapping file has no name of its own
  assert.equal(objectOf("src/02/z2ui5_xl.wapa.ui5repositorypathmapping.xml"), undefined);
  assert.equal(nameLimit("WAPA"), 15);
  assert.equal(nameLimit("SICF"), 15);
  assert.equal(nameLimit("CLAS"), 30);
  assert.equal(nameLimit("TABL"), 30);
  assert.equal(nameLimit("TABL", true), 16);
  assert.equal(nameLimit("DDLS"), undefined);
});

// a cloud branch with an HTTP service of its own: left out of the patterns, the
// service kept its name next to a renamed handler class
test("rename: the HTTP service of ABAP Cloud goes to abaplint with what belongs to it", () => {
  const config = runConfig({ source: "src", prefix: "zmy_", own: {}, output: ".github/abaplint/output" });
  for (const type of ["HTTP", "SCO2", "SIA6"]) {
    assert.ok(config.rename.patterns.some((p) => p.type.split("|").includes(type)), type);
  }
});

test("rename: the ICF node of the namespace is left out only where abap2UI5 delivers it", () => {
  const main = ["/sap/bc/z2ui5/", "/sap/bc/ui5_ui5/sap/z2ui5/", "/sap/bc/bsp/sap/z2ui5/"];
  // the 702 branch: no BSP, so nobody else brings its two nodes
  const v702 = ["/sap/bc/z2ui5/"];
  for (const core of [main, v702, []]) assert.equal(namespaceNodeDelivered("/sap/bc/ca2ui5/", "ca2ui5", core), true);
  for (const url of ["/sap/bc/ui5_ui5/ca2ui5/", "/sap/bc/bsp/ca2ui5/"]) {
    assert.equal(namespaceNodeDelivered(url, "ca2ui5", main), true, url);
    assert.equal(namespaceNodeDelivered(url, "ca2ui5", v702), false, url);
  }
  assert.equal(icfUrl("<ICF>\n   <URL>/sap/bc/bsp/ca2ui5/xl/</URL>\n"), "/sap/bc/bsp/ca2ui5/xl/");
  assert.equal(icfUrl("<ICF/>"), "");
});

test("rename: an object that keeps its old name is named with its files, whatever its type", () => {
  const isOwn = (name) => /^z2ui5_/i.test(name);
  assert.deepEqual(leftBehind([
    "01/zmy_cl_a.clas.abap",
    "01/zmy_cl_a.clas.xml",
    "01/#ca2ui5#cl_a.clas.xml",
    "01/package.devc.xml",
    "zcl_app.clas.xml",
  ], isOwn), []);
  // the half-renamed BSP: its ICF nodes renamed, the application not
  assert.deepEqual(leftBehind([
    "02/zmy_xl         54ba1f6b61c3402a86862b6a8.sicf.xml",
    "02/z2ui5_xl.wapa.xml",
    "02/z2ui5_xl.wapa.host.js",
    "02/z2ui5_xl.wapa.ui5repositorypathmapping.xml",
  ], isOwn), [{
    type: "WAPA", name: "Z2UI5_XL", keeps: false,
    files: ["02/z2ui5_xl.wapa.xml", "02/z2ui5_xl.wapa.host.js", "02/z2ui5_xl.wapa.ui5repositorypathmapping.xml"],
  }]);
  // padded names, and a type no renamer knows
  assert.deepEqual(
    leftBehind(["02/z2ui5_fm_x                    rf.sush.xml", "z2ui5_xl       caa9d8145d3a95cc523424e3b.sicf.xml"], isOwn).map((o) => `${o.type} ${o.name}`),
    ["SUSH Z2UI5_FM_X", "SICF Z2UI5_XL"]);
  // an authorization object keeps its name on purpose
  assert.deepEqual(leftBehind(["z2ui5_conf.suso.xml", "z2ui5_ctyp.auth.xml"], isOwn).map((o) => o.keeps), [true, true]);
});

test("rename: the string literals of a line, the ones inside a template's expression too", () => {
  assert.deepEqual(literalsOf("* `Z2UI5_CL_A`"), []);
  assert.deepEqual(literalsOf("x = `a``b` && 'it''s'. \" `not this`"), ["a`b", "it's"]);
  assert.deepEqual(literalsOf("x = |a\\{b\\|{ y }c|."), ["a{b|", "c"]);
  assert.deepEqual(literalsOf("x = |{ get( `Z2UI5_CL_A` ) }|."), ["", "Z2UI5_CL_A", ""]);
  // a template in the expression of a template, a brace in a literal
  assert.deepEqual(literalsOf("x = |{ get( |Z2UI5_CL_A| ) }{ get( `}` ) }end|."), ["", "Z2UI5_CL_A", "", "}", "end"]);
  // a line that ends inside a literal
  assert.deepEqual(literalsOf("x = `open"), ["open"]);
});

test("rename: a dependency is cloned at the commit .github/deps.json pins, on the branch the config names", () => {
  const sha = "a8e7a781629fc5faa22b8d7badf1dc0830bf4624";
  const pins = { "abap2UI5-addons/ui-toolkit": { branch: "main", sha } };
  // the url as abaplint.jsonc writes it, any case, with or without .git
  assert.equal(pinnedRef(pins, "https://github.com/abap2UI5-addons/ui-toolkit", "main"), sha);
  assert.equal(pinnedRef(pins, "https://github.com/abap2ui5-addons/UI-Toolkit.git", "main"), sha);
  // no branch in the config: the default branch, the pin applies
  assert.equal(pinnedRef(pins, "https://github.com/abap2UI5-addons/ui-toolkit", undefined), sha);
  // another branch (a release tag, 702) is not what the pin was taken from
  assert.equal(pinnedRef(pins, "https://github.com/abap2UI5-addons/ui-toolkit", "702"), undefined);
  // not pinned, no pins, no usable sha: the branch tip
  assert.equal(pinnedRef(pins, "https://github.com/abap2UI5/abap2UI5", "1.152.0"), undefined);
  assert.equal(pinnedRef(undefined, "https://github.com/abap2UI5-addons/ui-toolkit", "main"), undefined);
  assert.equal(pinnedRef({ "abap2UI5-addons/ui-toolkit": { branch: "main", sha: "main; rm -rf /" } }, "https://github.com/abap2UI5-addons/ui-toolkit", "main"), undefined);
  // a short sha cannot be fetched by name
  assert.equal(pinnedRef({ "abap2UI5-addons/ui-toolkit": { branch: "main", sha: "a8e7a78" } }, "https://github.com/abap2UI5-addons/ui-toolkit", "main"), undefined);
});

test("rename: the names abaplint refuses as too long, in its current and its older log", () => {
  const now = [
    "Error: Name not allowed, 2 new name(s) too long:",
    "  TABL Z2UI5_T_SMPS_FIL -> zxxxxxxxxx_T_SMPS_FIL, 21 characters, at most 16",
    "  TABL Z2UI5_T_SMPS_REQ -> zxxxxxxxxx_T_SMPS_REQ, 21 characters, at most 16",
    "an entry in rename.names gives an object a name of its own",
    "    at Rename.checkLengths (cli.js:1:1)",
  ].join("\n");
  assert.deepEqual(tooLongNames(now), [
    "TABL Z2UI5_T_SMPS_FIL -> zxxxxxxxxx_T_SMPS_FIL, 21 characters, at most 16",
    "TABL Z2UI5_T_SMPS_REQ -> zxxxxxxxxx_T_SMPS_REQ, 21 characters, at most 16",
  ]);
  const before = ["Renaming CLAS Z2UI5_CL_A -> ZX_CL_A", "Renaming TABL Z2UI5_T_SMPS_LLM ->  zxxxxxxxxx_T_SMPS_LLM", "Error: Name not allowed", "    at x (cli.js:1:1)"].join("\n");
  assert.deepEqual(tooLongNames(before), ["TABL Z2UI5_T_SMPS_LLM -> zxxxxxxxxx_T_SMPS_LLM"]);
  assert.deepEqual(tooLongNames("nothing"), []);
});

test("update-deps: the transpiler a runtime package records", () => {
  // @abap2ui5/node-runtime writes it under abap2ui5 (node/setup/pack-npm.mjs)
  assert.equal(transpilerOf({ abap2ui5: { transpiler: "2.13.1", commit: "abc" } }), "2.13.1");
  assert.equal(transpilerOf({ transpiler: "2.12.0" }), "2.12.0");
  assert.equal(transpilerOf({ name: "x" }), undefined);
});

test("update-deps: only a single version moves, in its own style", () => {
  assert.equal(nextSpec("^1.2.3", "1.4.0"), "^1.4.0");
  assert.equal(nextSpec("~1.2.3", "1.4.0"), "~1.4.0");
  assert.equal(nextSpec("1.2.3", "2.0.0"), "2.0.0");
  assert.equal(nextSpec("^1.0.0-beta.1", "1.0.0"), "^1.0.0");
  // never down - the `latest` dist-tag may name an older line
  assert.equal(nextSpec("7.0.0", "6.1.2"), undefined);
  assert.equal(nextSpec("^1.4.0", "1.3.9"), undefined);
  assert.equal(nextSpec("^1.0.0", "1.0.0-rc.1"), undefined);
  for (const spec of ["1.x", "^1 || ^2", ">=1.2.0", "latest", "1.2", "npm:@openui5/sap.m@1.71.81", "github:a/b"]) {
    assert.equal(nextSpec(spec, "9.9.9"), undefined, spec);
  }
});

test("update-deps: package.json keeps its indentation and line endings", () => {
  const value = { name: "x", dependencies: { a: "^1.0.0" } };
  assert.equal(formatLike('{\n  "name": "x"\n}\n', value), JSON.stringify(value, null, 2) + "\n");
  assert.equal(formatLike('{\n\t"name": "x"\n}\n', value), JSON.stringify(value, null, "\t") + "\n");
  assert.equal(formatLike('{\n    "name": "x"\n}', value), JSON.stringify(value, null, 4));
  const crlf = formatLike('{\r\n    "name": "x"\r\n}\r\n', value);
  assert.equal(crlf, JSON.stringify(value, null, 4).replace(/\n/g, "\r\n") + "\r\n");
  assert.ok(!/[^\r]\n/.test(crlf));
});

test("update-deps: action pins, and nothing across a line break", () => {
  const sha = "a".repeat(40);
  const next = "b".repeat(40);
  // every repository has a newer release - the second line must still stay:
  // its comment is on the next line and belongs to nothing
  const latestOf = () => ({ tag: "v7.0.2", sha: next });
  const yaml = `    - uses: actions/checkout@${sha} # v7.0.1\n    - uses: other/action@${sha}\n      # v1.0.0\n`;
  const { text, changed } = pinActions(yaml, latestOf);
  assert.equal(text, `    - uses: actions/checkout@${next} # v7.0.2\n    - uses: other/action@${sha}\n      # v1.0.0\n`);
  assert.deepEqual(changed, ["`actions/checkout` v7.0.1 → v7.0.2"]);
  // a repository whose release cannot be read is left as it is
  assert.equal(pinActions(`uses: x/y@${sha} # v1`, () => undefined).text, `uses: x/y@${sha} # v1`);
});

test("update-deps: an action pin never moves down, and not to a tag that is no version", () => {
  const sha = "a".repeat(40);
  const next = "b".repeat(40);
  const moved = (from, to) => pinActions(`uses: github/codeql-action/init@${sha} # ${from}`, () => ({ tag: to, sha: next })).changed.length > 0;
  assert.equal(moved("v4.31.0", "v3.31.1"), false);
  assert.equal(moved("v4.31.0", "v4.30.9"), false);
  assert.equal(moved("v4.31.0", "codeql-bundle-v2.23.0"), false);
  assert.equal(moved("v4.31.0", "v4.31.1"), true);
  assert.equal(moved("v4", "v5.0.0"), true);
  // the same version on another commit: the tag was moved
  assert.equal(moved("v4.31.0", "v4.31.0"), true);
  // pinned by a tag that is no version itself: as before
  assert.equal(moved("release-a", "release-b"), true);
});

test("update-deps: one far release for every action makes two copies differ in nothing but what is shared", () => {
  // how shared-file-gate.mjs compares a shared workflow: each repository's
  // own update moves its pins, so they are no part of the comparison
  const same = (a, b) => {
    const any = () => ({ tag: "v999999", sha: "0".repeat(40) });
    return pinActions(a, any).text === pinActions(b, any).text;
  };
  const here = `    - uses: peter-evans/create-pull-request@${"a".repeat(40)} # v8.1.4\n      with:\n        branch: sync\n`;
  const there = here.replace(`${"a".repeat(40)} # v8.1.4`, `${"b".repeat(40)} # v8.1.5`);
  assert.equal(same(here, there), true);
  assert.equal(same(here, there.replace("peter-evans/", "someone-else/")), false);
  assert.equal(same(here, there.replace("branch: sync", "branch: other")), false);
  // not a full pin, so not what the update moves: compared as written
  assert.equal(same("uses: actions/checkout@v6\n", "uses: actions/checkout@v7\n"), false);
});

test("update-deps: npm never sees a credential", () => {
  const env = withoutSecrets({
    PATH: "/bin", HOME: "/h", GH_TOKEN: "x", DEPS_TOKEN: "x", GITHUB_TOKEN: "x",
    NPM_TOKEN: "x", NODE_AUTH_TOKEN: "x", ANTHROPIC_API_KEY: "x", MY_SECRET: "x", VSCE_PAT: "x",
  });
  assert.deepEqual(Object.keys(env).sort(), ["HOME", "PATH"]);
});

test("update-deps: one package.json, one entry per dependency", () => {
  const pkg = {
    name: "x",
    engines: { node: ">=22" },
    dependencies: { "@abap2ui5/embed-control": "0.3.0" },
    devDependencies: { eslint: "^10.17.0", held: "1.0.0", "@types/node": "^22.1.0", "ui5-1.71-sap.m": "npm:@openui5/sap.m@1.71.81" },
    updateDeps: { skip: { held: "why" } },
  };
  const manifest = { folder: "/w/folder", pkg };
  const moved = bumpManifests([manifest], {
    eslint: { wanted: "10.18.0", latest: "11.0.0", dependent: "folder" },
    held: { wanted: "1.0.0", latest: "2.0.0", dependent: "folder" },
    "@types/node": { wanted: "22.9.0", latest: "24.0.0", dependent: "folder" },
    "ui5-1.71-sap.m:@openui5/sap.m@1.71.81": { wanted: "1.71.81", latest: "1.154.0" },
    "@abap2ui5/embed-control": { wanted: "0.3.0", latest: "0.4.0", dependent: "folder" },
  });
  assert.deepEqual(moved.map((c) => [c.name, c.from, c.to]), [
    ["eslint", "^10.17.0", "^11.0.0"],
    ["@types/node", "^22.1.0", "^22.9.0"],
    ["@abap2ui5/embed-control", "0.3.0", "0.4.0"],
  ]);
  assert.equal(pkg.devDependencies["ui5-1.71-sap.m"], "npm:@openui5/sap.m@1.71.81");
  assert.equal(pkg.devDependencies.held, "1.0.0");
});

test("update-deps: a workspace - the array of npm outdated, and the ranges of the members", () => {
  const root = { folder: "/w/repo", pkg: { name: "@x/root", engines: { node: ">=22" }, devDependencies: { "@ui5/cli": "^4.0.73" }, updateDeps: { skip: { held: "why" } } } };
  const a = { folder: "/w/packages/a", pkg: { name: "@x/a", dependencies: { "@x/lib": "^0.3.0", held: "1.0.0" }, devDependencies: { "@ui5/cli": "~4.0.73", mock: "^2.4.19", "@types/node": "^22.1.0" } } };
  const b = { folder: "/w/packages/b", pkg: { name: "@x/b", engines: { node: ">=24" }, devDependencies: { mock: "2.4.19", "@types/node": "^24.0.0", own: "1.0.0" }, updateDeps: { skip: { own: "why" } } } };
  const lib = { folder: "/w/packages/lib", pkg: { name: "@x/lib", dependencies: { "@x/root": "0.1.0" }, peerDependencies: { mock: "^2.0.0" } } };
  const internal = new Set(["@x/root", "@x/a", "@x/b", "@x/lib"]);
  const moved = bumpManifests([root, a, b, lib], {
    "@ui5/cli": [
      { wanted: "4.1.0", latest: "4.1.0", dependent: "repo" },
      { wanted: "4.0.73", latest: "4.1.0", dependent: "a" },
    ],
    mock: [
      { wanted: "2.4.20", latest: "2.4.20", dependent: "a" },
      { wanted: "2.4.19", latest: "2.4.20", dependent: "b" },
    ],
    // b is on its newest 24 already, so only a is listed - and a's 22 is
    // nothing for b
    "@types/node": { wanted: "22.9.0", latest: "26.0.0", dependent: "a" },
    held: { wanted: "1.0.0", latest: "2.0.0", dependent: "a" },
    own: { wanted: "1.0.0", latest: "2.0.0", dependent: "b" },
    "@x/lib": { wanted: "0.3.1", latest: "0.4.0", dependent: "a" },
    "@x/root": { wanted: "0.1.0", latest: "9.0.0", dependent: "lib" },
    nothing: [],
  }, internal);
  assert.deepEqual(moved.map((c) => [c.manifest.pkg.name, c.name, c.to]), [
    ["@x/root", "@ui5/cli", "^4.1.0"],
    ["@x/a", "@ui5/cli", "~4.1.0"],
    ["@x/a", "mock", "^2.4.20"],
    ["@x/b", "mock", "2.4.20"],
    ["@x/a", "@types/node", "^22.9.0"],
  ]);
  assert.equal(a.pkg.dependencies["@x/lib"], "^0.3.0");
  assert.equal(lib.pkg.dependencies["@x/root"], "0.1.0");
  assert.equal(b.pkg.devDependencies["@types/node"], "^24.0.0");
  // two members in folders of one name: `wanted` could be either's
  const twin = (folder) => ({ folder, pkg: { name: folder, engines: { node: ">=22" }, devDependencies: { "@types/node": "^22.1.0" } } });
  assert.deepEqual(bumpManifests([root, twin("/w/a/x"), twin("/w/b/x")], { "@types/node": { wanted: "22.9.0", latest: "26.0.0", dependent: "x" } }), []);
});
