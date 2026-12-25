// @ts-check
const { test, expect } = require("@playwright/test");
const { needsTranspiledBackend } = require("./helpers/transpiledBackend");
const path = require("path");
const { execFileSync } = require("child_process");

// ---------------------------------------------------------------------
// node/srv/interop.mjs - JavaScript beside the transpiled framework.
//
// A host that implements a framework interface in JavaScript has to look
// like a class @abaplint/transpiler emitted. registerClass( ), attribute( ),
// methodName( ), parameters( ), objectRef( ) and box are the one place that
// writes and reads that format, so it is held here against the classes the
// transpiler produced: a transpiler bump that changes it fails this spec,
// not a host downstream. The framework half (helpers/interopFramework.mjs)
// boots the transpiled framework and reports what it saw.
// ---------------------------------------------------------------------

const FRAMEWORK = path.join(__dirname, "helpers", "interopFramework.mjs");

needsTranspiledBackend(test);

/** @type {any} */
let seen;
const framework = () =>
  (seen ??= JSON.parse(
    execFileSync(process.execPath, [FRAMEWORK], { encoding: "utf8", maxBuffer: 16 * 1024 * 1024, timeout: 120000 }),
  ));

test("a registered class has the statics of an emitted one, and its attributes their shape", () => {
  const { statics } = framework();
  expect(statics.registered).toEqual(statics.emitted);
  expect(statics.registeredAttribute).toEqual(statics.emittedAttribute);
  expect(statics.name).toBe("ZCL_INTEROP_PROBE");
  expect(statics.interfaces).toEqual(["Z2UI5_IF_UI5_DRAFT_STORE"]);
  expect(statics.attributes).toEqual(["MV_TEXT", "GV_COUNT"]);
  expect(statics.flags).toBe("X ");                     // static: true, and not
  expect(statics.registry).toBe(true);
});

test("RTTI names a registered class as it names an emitted one", () => {
  const { rtti } = framework();
  expect(rtti.relativeName).toBe("ZCL_INTEROP_APP");
  expect(rtti.absoluteName.trim()).toBe("\\CLASS=ZCL_INTEROP_APP");
});

test("methodName( ) is the name an emitted class implements an interface method under", () => {
  const { methodName } = framework();
  expect(methodName.methods).toBeGreaterThan(0);
  expect(methodName.missing).toEqual([]);
});

test("parameters( ) reads a signature in declaration order, and refuses what is not there", () => {
  const { parameters, parametersRefused } = framework();
  expect(parameters.names).toEqual(["RESULT", "VAL", "T_ARG", "S_CTRL", "ARG"]);
  expect(parameters.kinds.RESULT).toBe("returning");
  expect(parameters.kinds.VAL).toBe("importing");
  expect(parameters.optional).toMatchObject({ RESULT: false, VAL: true });
  expect(parameters.sCtrl).toContain("check_no_busy");
  expect(parametersRefused[0]).toMatch(/no class or interface ZCL_NOPE/);
  expect(parametersRefused[1]).toMatch(/Z2UI5_IF_CLIENT has no method NOPE/);
});

test("a class of the framework is not replaced by accident", () => {
  const { replace } = framework();
  expect(replace.refused).toMatch(/registerClass\( Z2UI5_CL_UI5_SRV_DRAFT \): the runtime has a class of that name already/);
  expect(replace.kept).toBe(true);
});

test("a namespaced name registers, a slash anywhere else is no class name", () => {
  const { names } = framework();
  expect(names.namespaced).toBeNull();
  expect(names.registered).toBe(true);
  for (const refused of [names.slashInside, names.slashAtEnd, names.openNamespace]) {
    expect(refused).toMatch(/is no ABAP class name/);
  }
});

test("the boxes are what the framework's parameters take", () => {
  const { box } = framework();
  expect(box.bool).toEqual(["X", " "]);
  expect(box.boolType).toBe("ABAP_BOOL");
  expect(box.rows).toEqual(["a", "b"]);
  expect(box.integer).toBe(7);
  expect(box.initial).toEqual([true, false, true, false]);
  expect(box.tArg).toEqual(["a", "b"]);
  expect(box.refQualified).toBe("Z2UI5_IF_UI5_DRAFT_STORE");
  expect(box.refHolds).toBe(true);
});
