// @ts-check
const { test, expect } = require("@playwright/test");
const { needsTranspiledBackend } = require("./helpers/transpiledBackend");
const path = require("path");
const { execFileSync } = require("child_process");

// ---------------------------------------------------------------------
// node/srv/turn.mjs - exclusive( ) and outside( ).
//
// A request that waits outside the framework - a host's draft store on a
// database, a JavaScript app's query - gives its turn away with outside( ):
// its per-request state is put aside, the next request runs from the state
// between requests, and the waiting one gets its own back. Which statics
// that state is, is a list (REQUEST_STATE); every other non-constant static
// is on PROCESS_STATE. The framework half (helpers/turnFramework.mjs) boots
// the transpiled framework and checks the lists against it, the swap
// itself, and the app-stack flows of concurrency.spec.js over a draft store
// that waits outside( ) before every call.
// ---------------------------------------------------------------------

const FRAMEWORK = path.join(__dirname, "helpers", "turnFramework.mjs");

needsTranspiledBackend(test);

/** @type {any} */
let seen;
const framework = () =>
  (seen ??= JSON.parse(
    execFileSync(process.execPath, [FRAMEWORK], { encoding: "utf8", maxBuffer: 16 * 1024 * 1024, timeout: 120000 }),
  ));

test("every non-constant static is per request or the process's - decided, not defaulted", () => {
  const run = framework();
  // a CLASS-DATA nobody classified would be shared between interleaving
  // requests: add it to REQUEST_STATE or PROCESS_STATE in srv/turn.mjs
  expect(run.unclassified).toEqual([]);
  // an entry of REQUEST_STATE the framework does not have is swapped by nobody
  expect(run.stale).toEqual([]);
});

test("outside( ) puts a request's state aside, and the next one starts between requests", () => {
  const { swap } = framework();
  expect(swap.bSaw.path).toBe("");
  expect(swap.bSaw.buffered).toBe(0);
  expect(swap.bSaw.subrc).not.toBe(7);
  expect(swap.aAfter).toEqual({ path: "/a-within", buffered: 1, subrc: 7 });
});

test("within( ) runs in the waiting request's own state, and refuses once outside( ) has settled", () => {
  const { swap } = framework();
  // B had set /b and its own subrc meanwhile; A's within( ) sees A's
  expect(swap.aWithin).toEqual({ path: "/a", buffered: 1, subrc: 7 });
  expect(swap.lateWithin).toMatch(/^refused: .*has its turn back/);
});

test("two outside( ) side by side: the within( ) of either has the turn and its own request's state", () => {
  const { beside } = framework();
  expect(beside.within).toEqual({ path: "/first", otherInside: false });
  expect(beside.after).toBe("/first");
});

test("a request that ends before its outside( ) settled does not take the turn with it", () => {
  const { left } = framework();
  expect(left.order).toEqual(["b in", "b out", "c in", "c out"]);
  expect(left.next).toBe("answered");
});

test("requests enter the framework while others wait outside( ), and each gets its own data", () => {
  const run = framework();
  for (const flow of run.flows) expect(flow.errors, flow.name).toEqual([]);
  expect(run.maxInside).toBeGreaterThan(1);
});
