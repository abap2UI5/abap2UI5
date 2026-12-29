// @ts-check
const { test, expect } = require("@playwright/test");
const { needsTranspiledBackend } = require("./helpers/transpiledBackend");
const fs = require("fs");
const path = require("path");
const { pathToFileURL } = require("url");
const { execFileSync } = require("child_process");

// ---------------------------------------------------------------------
// node/srv/hostcore.mjs - the host layer as a versioned contract.
//
// A second host - the CAP plugin, which boots this runtime inside a CAP
// server - reached past the package's exports into the transpiled classes
// (the draft service, the app container, the shim) and asked
// `typeof host.outside === "function"` to learn what it had found. So what
// a host needs is an export, and HOST_API numbers their shape (hostcore.mjs,
// THE CONTRACT):
//
//   the contract   HOST_API, the names it covers, and host.d.ts declaring
//                  exactly what the entry point exports - without a
//                  transpiled tree, hostcore.mjs imports none.
//   the framework  initialize({ draftStore, serializer }), run( ), setExit( )
//                  and the draft rules against
//                  the REAL framework (helpers/hostApiFramework.mjs), one
//                  child process per set of options, because initialize()
//                  is once per process. Needs the transpiled tree and skips
//                  without it, like hostSeams.spec.js; test.yaml's test_node
//                  job runs it.
// ---------------------------------------------------------------------

const SRV = path.join(__dirname, "..", "srv");
const FRAMEWORK = path.join(__dirname, "helpers", "hostApiFramework.mjs");

/**
 * What HOST_API 1 covers: every name the entry point exports. A name that
 * goes, or one whose shape changes incompatibly, raises HOST_API - this list
 * then stays as it is, as the record of 1, and the new number gets a list of
 * its own. A name that is added is added here, and HOST_API stays.
 */
const HOST_API_1 = [
  "DRAFT_SWEEP_MS", "HANDLER_CLASS", "HOST_API", "PROCESS_STATE", "REQUEST_STATE", "RUNTIME_VERSION",
  "accelerate", "attribute", "box", "classInfo", "classNames", "classOf", "compress", "configureDraftSweep",
  "configureSessions", "createApp", "createHandler", "draftChainWindow", "draftExpiryHours", "draftNotFound",
  "exclusive", "hostGuard", "initialize", "isInitial", "methodName", "objectRef", "outside", "parameters",
  "registerClass", "run", "serve", "sessionCount", "setExit", "sweepDrafts", "withSession",
];

/** The values host.d.ts declares: its own `export const|function`, and the names it re-exports. */
function declaredValues(text) {
  const own = [...text.matchAll(/^export (?:declare )?(?:const|function) (\w+)/gm)].map((m) => m[1]);
  const reexported = [...text.matchAll(/^export \{([^}]+)\} from /gm)].flatMap((m) => m[1].split(",").map((name) => name.trim()));
  return [...own, ...reexported].sort();
}

test.describe("the contract", () => {
  const core = () => import(pathToFileURL(path.join(SRV, "hostcore.mjs")).href);

  test("HOST_API is an integer a host compares, and it is 1", async () => {
    const { HOST_API } = await core();
    expect(Number.isInteger(HOST_API)).toBe(true);
    expect(HOST_API).toBe(1);
  });

  test("HOST_API 1 still exports every name it covered, and every export is on the list", async () => {
    const exported = Object.keys(await core()).sort();
    // a name that is missing here was removed or renamed: that raises HOST_API
    expect(HOST_API_1.filter((name) => !exported.includes(name))).toEqual([]);
    // a name that is only here was added: put it on the list, HOST_API stays
    expect(exported.filter((name) => !HOST_API_1.includes(name))).toEqual([]);
  });

  test("host.d.ts declares exactly the values the entry point exports", async () => {
    const exported = Object.keys(await core()).sort();
    const declared = declaredValues(fs.readFileSync(path.join(SRV, "host.d.ts"), "utf8"));
    expect(declared).toEqual(exported);
  });

  test("the package's readme names every export", async () => {
    const readme = fs.readFileSync(path.join(__dirname, "..", "setup", "npm.README.md"), "utf8");
    expect(HOST_API_1.filter((name) => !new RegExp(`\`${name}(?:\\(|\`|\\.)`).test(readme))).toEqual([]);
  });
});

test.describe("against the framework", () => {
  needsTranspiledBackend(test);

  /** @type {Record<string, any>} */
  const seen = {};
  const run = (/** @type {string} */ mode = "") =>
    (seen[mode] ??= JSON.parse(
      execFileSync(process.execPath, mode ? [FRAMEWORK, mode] : [FRAMEWORK], {
        encoding: "utf8",
        maxBuffer: 16 * 1024 * 1024,
        timeout: 120000,
      }),
    ));

  test("the entry point bound to the framework exports HOST_API", () => {
    expect(run().hostApi).toBe(1);
  });

  test("initialize({ draftStore }) installs a JavaScript store registered before the boot", () => {
    const { seams, installed } = run();
    expect(installed).toBe(true);
    expect(seams.storeIsShipped).toBe(false);
  });

  test("the framework's draft writes and reads go to the host's store over a real roundtrip", () => {
    const { flow, calls, store, table } = run();
    // the app stack: three roundtrips whose state has to come back out of the store
    expect(flow.statuses).toEqual([200, 200, 200]);
    expect(flow.shownInB).toBe("store-call");
    expect(flow.resultInA).toBe("store-back");
    expect(flow.restoredInA).toBe("store-call");
    // every roundtrip saved, every one after the first loaded
    expect(calls.create).toBeGreaterThanOrEqual(3);
    expect(calls.read_draft).toBeGreaterThanOrEqual(2);
    expect(store.rows).toBeGreaterThanOrEqual(3);
    // ... and the framework's own table took nothing
    expect(table.rows).toBe(0);
  });

  test("a draftStore defaults the serializer to xml: the rows carry asXML, no live container is kept", () => {
    const { seams, store, table } = run();
    expect(seams.serializerIsSet).toBe(false);
    expect(store.allXml).toBe(true);
    expect(store.allIds).toBe(false);
    expect(table.live).toBe(0);
  });

  test("sweepDrafts() with a host's store runs its cleanup( ) and finds no live container", () => {
    const { seams, swept } = run();
    // the timer is armed as without a store - a store that needs a request passes draftSweepMs: 0
    expect(seams.sweep).toEqual({ intervalMs: seams.defaultSweepMs });
    expect(swept.cleanups).toBe(1);
    expect(swept.answer).toEqual({ dropped: 0, kept: 0 });
  });

  test("serializer: \"live\" with a draftStore keeps the containers and writes their ids into the store", () => {
    const { seams, installed, flow, store, table } = run("--live");
    expect(installed).toBe(true);
    expect(seams.serializerIsLive).toBe(true);
    expect(flow.statuses).toEqual([200, 200, 200]);
    expect(flow.restoredInA).toBe("store-call");
    expect(store.allIds).toBe(true);
    expect(store.allXml).toBe(false);
    expect(table.live).toBeGreaterThanOrEqual(store.rows);
    expect(seams.sweep).toEqual({ intervalMs: 0 });
  });

  test("serializer: \"xml\" without a store leaves the shipped serializer, and the sweep still works", () => {
    const { seams, flow, table, swept, again } = run("--xml");
    expect(seams.serializerIsSet).toBe(false);
    expect(seams.storeIsShipped).toBe(true);
    // the timer stays armed: the table is still this process's memory
    expect(seams.sweep).toEqual({ intervalMs: seams.defaultSweepMs });
    expect(flow.statuses).toEqual([200, 200, 200]);
    expect(flow.restoredInA).toBe("xml-call");
    expect(table.rows).toBeGreaterThanOrEqual(3);
    expect(table.allXml).toBe(true);
    expect(table.live).toBe(0);
    // the rows dated back past the expiry went; no live container to count
    expect(swept.rows).toBe(0);
    expect(swept.answer).toEqual({ dropped: 0, kept: 0 });
    expect(again.statuses).toEqual([200, 200, 200]);
    expect(again.resultInA).toBe("again-back");
  });

  test("initialize() refuses a serializer that is neither live nor xml", () => {
    const { refused } = run("--refuse");
    expect(refused.serializerName).toBe('abap2ui5: initialize( ): serializer is "live" or "xml" - not "json"');
    expect(refused.serializerCase).toMatch(/not "XML"$/);
    expect(refused.serializerType).toMatch(/not true$/);
  });

  test("initialize() refuses a draftStore that is not an object with every method of the interface", () => {
    const { refused } = run("--refuse");
    expect(refused.storeNoObject).toMatch(/draftStore is an instance of a class implementing z2ui5_if_ui5_draft_store/);
    expect(refused.storeNoMethods).toMatch(/this one lacks z2ui5_if_ui5_draft_store\$count_entries, .*z2ui5_if_ui5_draft_store\$touch$/);
    expect(refused.storeOneShort).toMatch(/this one lacks z2ui5_if_ui5_draft_store\$touch$/);
  });

  test("a refusal is not the boot: the next initialize() runs, and without a store the serializer is live", () => {
    const { after, seams } = run("--refuse");
    expect(after).toBe("booted");
    expect(seams.serializerIsLive).toBe(true);
    expect(seams.storeIsShipped).toBe(true);
    // the options of that call are the ones in force
    expect(seams.sweep).toEqual({ intervalMs: 0 });
  });

  test("setExit() installs a user exit after the boot, and the framework asks it", () => {
    const { rules } = run("--rules");
    // the shipped defaults, then the host's exit, then the defaults again
    expect(rules.shipped).toBe(4);
    expect(rules.own).toBe(20);
    expect(rules.again).toBe(4);
    // a roundtrip with an exit installed after the boot
    expect(rules.flow.statuses).toEqual([200, 200, 200]);
    expect(rules.flow.restoredInA).toBe("rules-call");
  });

  test("setExit() refuses what is no instance with every method of z2ui5_if_ui5_exit, and installs nothing then", () => {
    const { rules } = run("--rules");
    expect(rules.refused.noObject).toMatch(/^abap2ui5: setExit\( \): exit is an instance of a class implementing z2ui5_if_ui5_exit/);
    expect(rules.refused.nothing).toMatch(/exit is an instance of a class implementing z2ui5_if_ui5_exit/);
    expect(rules.refused.noMethods).toMatch(/this one lacks z2ui5_if_ui5_exit\$set_config_http_get, z2ui5_if_ui5_exit\$set_config_http_post$/);
    expect(rules.kept).toBe(rules.capped);
  });

  test("draftExpiryHours() is the exit's answer within the shipped store's bounds", () => {
    const { rules } = run("--rules");
    // z2ui5_cl_ui5_srv_draft=>c_max_exp_time_in_hours
    expect(rules.capped).toBe(87600);
  });

  test("draftChainWindow() is prune_chain( )'s window: nothing for 0 or less, else 2 .. 50", () => {
    const { rules } = run("--rules");
    //                           0  -3  1  2  7  50  51  7.9  "x"
    expect(rules.window).toEqual([0, 0, 2, 2, 7, 50, 50, 7, 0]);
  });

  test("draftNotFound() is the framework's exception, and a host's store raises it", () => {
    const { rules } = run("--rules");
    expect(rules.notFound).toEqual({ isTheClass: true, name: "Z2UI5_CX_UI5_UTIL_ERROR", hasSuperclass: true });
  });

  test("the exports that need the booted runtime say so before initialize()", () => {
    const { rules } = run("--rules");
    expect(rules.before.setExit).toBe("abap2ui5: setExit( ) needs the booted runtime - initialize( ) first");
    expect(rules.before.expiry).toBe("abap2ui5: draftExpiryHours( ) needs the booted runtime - initialize( ) first");
    expect(rules.before.notFound).toBe("abap2ui5: draftNotFound( ) needs the booted runtime - initialize( ) first");
  });

  test("classOf(), classNames() and classInfo() read the runtime's classes, in any letter case", () => {
    const { rules } = run("--rules");
    expect(rules.classes.builder).toBe("function");
    expect(rules.classes.none).toBe(true);
    expect(rules.classes.names).toBe(true);
    // a local class of a class pool is no name a host asks for
    expect(rules.classes.locals).toBe(0);
    expect(rules.classes.registered).toEqual({ name: "ZCL_TST_JS_EXIT", interfaces: ["Z2UI5_IF_UI5_EXIT"], attributes: {} });
    expect(rules.classes.byName).toBe("ZCL_TST_JS_EXIT");
    expect(rules.classes.exitImplements).toBe(true);
    expect(rules.classes.noClass).toBe(true);
  });

  test("box.dataRef() is an initial reference", () => {
    expect(run("--rules").rules.dataRef).toBe(true);
  });

  test("run() puts one request through the shim: a page for a GET without a body, a roundtrip for a POST", () => {
    const { run: host } = run();
    expect(host.answer).toBe(true);
    expect(host.page).toEqual({ status: 200, isBuffer: true, html: true, bodyGiven: true });
    expect(host.roundtrip.status).toBe(200);
    expect(host.roundtrip.app).toBe("ZCL_TST_STACK_A");
    // the roundtrip's draft went to the host's store
    expect(host.roundtrip.creates).toBe(1);
    // two calls, two requests in the shim
    expect(host.runsOfTwo).toBe(2);
  });

  test("run() puts nothing around the request: no queue of its own, no session", () => {
    const { run: host } = run();
    // it resolved inside exclusive( ) - a run( ) that queued would have waited for its own turn
    expect(host.bare.status).toBe(200);
    expect(host.bare.sessionHeader).toBe(false);
    expect(host.sessions).toBe(0);
  });

  test("run({ handlerClass }) hands the request to another if_http_extension", () => {
    const { run: host } = run();
    expect(host.other).toEqual({ status: 202, body: "the host's own handler" });
  });
});
