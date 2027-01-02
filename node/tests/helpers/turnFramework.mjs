/* global abap */
// The framework half of turn.spec.js: srv/turn.mjs against the transpiled
// framework, in a process of its own (as concurrencyFramework.mjs).
//
//   statics  every non-constant static the booted framework has, and which
//            of them neither REQUEST_STATE nor PROCESS_STATE names - and
//            which entry of REQUEST_STATE names nothing.
//   flows    the app-stack flows of concurrencyFramework.mjs, with a draft
//            store whose every call first waits outside( ) - the shape of a
//            host's store on a database. Requests enter the framework while
//            others wait, so more than one is in it at once, and every
//            client still gets its own data back.
//
//   swap     the contract itself: request A sets per-request state and waits
//            outside( ); request B, which runs meanwhile, starts from the
//            state between requests and leaves its own; A gets its own back.
//
//   beside   two outside( ) at once: the within( ) of the second waits for the
//            turn and runs in its own request's state, as the first's does.
//   left     a request that ends while its outside( ) still waits: the queue
//            goes on, one request at a time.
//
// stdout: JSON { unclassified, stale, swap, beside, left, flows: [{ name, errors }], maxInside }
import http from "node:http";
import { setTimeout as sleep } from "node:timers/promises";
import { cl_express_icf_shim } from "../../output/express-icf-shim/cl_express_icf_shim.clas.mjs";
import { createApp, exclusive, initialize, outside, REQUEST_STATE, PROCESS_STATE } from "../../srv/host.mjs";

await initialize({ draftSweepMs: 0 });

// --- statics
const classified = new Set();
for (const [name, statics, { instance } = {}] of [...REQUEST_STATE, ...PROCESS_STATE]) {
  for (const a of statics) classified.add(`${name}.${a}`);
  if (instance) classified.add(`${name}.${instance[0]}`);
}
const unclassified = [];
for (const [name, cls] of Object.entries(abap.Classes)) {
  if (typeof cls !== "function") continue;
  for (const [a, d] of Object.entries(cls.ATTRIBUTES ?? {})) {
    if (d.is_class === "X" && d.is_constant !== "X" && !classified.has(`${name}.${a}`)) unclassified.push(`${name}.${a}`);
  }
}
const stale = [];
for (const [name, statics] of REQUEST_STATE) {
  const declared = abap.Classes[name]?.ATTRIBUTES;
  if (!declared) { stale.push(name); continue; }
  for (const a of statics) if (!declared[a]) stale.push(`${name}.${a}`);
}

// --- the swap, observed on three kinds of per-request state: a structure
// of the framework (the exit's request context), a table (the draft
// buffer) and sy
const EXIT = abap.Classes["Z2UI5_CL_UI5_USER_EXIT"];
const CONT = abap.Classes["Z2UI5_CL_UI5_APP_CONT"];
const sy = abap.builtin.sy.get();
const look = () => ({ path: EXIT.gs_context.get().path.get(), buffered: CONT.mt_buffer.array().length,
  subrc: sy.subrc.get() });
const mark = (path, subrc) => {
  EXIT.gs_context.get().path.set(path);
  CONT.mt_buffer.appendInitial();
  sy.subrc.set(subrc);
};
const swap = {};
let bIn;
const bEntered = new Promise((resolve) => (bIn = resolve));
let kept;
const a = exclusive(async () => {
  mark("/a", 7);
  await outside(async (within) => {
    kept = within;
    await bEntered;
    // back in the framework for a moment, in A's own state - B set its own
    swap.aWithin = await within(() => {
      const seen = look();
      EXIT.gs_context.get().path.set("/a-within");
      return seen;
    });
    await sleep(20);
  });
  swap.aAfter = look();
});
await sleep(5);
const b = exclusive(async () => {
  swap.bSaw = look();
  mark("/b", 9);
  bIn();
});
await Promise.all([a, b]);
swap.end = look();
swap.lateWithin = await kept(() => "ran").catch((e) => `refused: ${e.message}`);

// --- two outside( ) side by side, and one nobody awaited
EXIT.gs_context.clear();
const beside = {};
let cInside = false;
const first = exclusive(async () => {
  EXIT.gs_context.get().path.set("/first");
  await Promise.all([
    outside(() => sleep(60)),
    outside(async (within) => {
      await sleep(10);
      beside.within = await within(() => ({ path: look().path, otherInside: cInside }));
    }),
  ]);
  beside.after = look().path;
});
const second = exclusive(async () => {
  EXIT.gs_context.get().path.set("/second");
  cInside = true;
  await sleep(30);
  cInside = false;
});
await Promise.all([first, second]);

const left = { order: [] };
const visit = (name, ms) => exclusive(async () => {
  left.order.push(`${name} in`);
  await sleep(ms);
  left.order.push(`${name} out`);
});
await Promise.all([
  exclusive(() => Promise.race([outside(() => sleep(60)), sleep(10)])),
  visit("b", 30),
  visit("c", 5),
]);
await sleep(60);
left.next = await Promise.race([exclusive(() => "answered"), sleep(2000).then(() => "hangs")]);

// --- a store that waits outside the framework before every call
const SRV = abap.Classes["Z2UI5_CL_UI5_SRV_DRAFT"];
const inner = (await SRV.get_instance()).get();
const IF = abap.Classes["Z2UI5_IF_UI5_DRAFT_STORE"];
class WaitingStore {
  static INTERNAL_TYPE = "CLAS";
  static INTERNAL_NAME = "ZCL_TST_WAITING_STORE";
  static IMPLEMENTED_INTERFACES = ["Z2UI5_IF_UI5_DRAFT_STORE"];
  static ATTRIBUTES = {};
  static METHODS = {};
  async constructor_() { return this; }
}
for (const m of Object.keys(IF.METHODS)) {
  const fn = `z2ui5_if_ui5_draft_store$${m.toLowerCase()}`;
  WaitingStore.prototype[fn] = async function (INPUT) {
    await outside(() => sleep(15));
    return inner[fn](INPUT);
  };
}
abap.Classes["ZCL_TST_WAITING_STORE"] = WaitingStore;
const ref = new abap.types.ABAPObject({ qualifiedName: "Z2UI5_IF_UI5_DRAFT_STORE" });
ref.set(await new WaitingStore().constructor_());
await SRV.set_instance({ store: ref });

const run = cl_express_icf_shim.run;
let inside = 0;
let maxInside = 0;
cl_express_icf_shim.run = async function counted(...args) {
  inside += 1;
  maxInside = Math.max(maxInside, inside);
  try {
    return await run.apply(this, args);
  } finally {
    inside -= 1;
  }
};

const app = await createApp({ compression: false });
const server = http.createServer(app);
await new Promise((resolve) => server.listen(0, "127.0.0.1", () => resolve(undefined)));
const base = `http://127.0.0.1:${server.address().port}/`;

async function post(sFront, model) {
  const r = await fetch(base, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ value: { ...(model ? { MODEL: model } : {}), S_FRONT: { ORIGIN: base, PATHNAME: "/", SEARCH: "", ...sFront } } }),
  });
  const text = await r.text();
  if (r.status !== 200) throw new Error(`HTTP ${r.status}: ${text.slice(0, 300)}`);
  return JSON.parse(text);
}

async function flow(name) {
  const errors = [];
  try {
    const start = await post({ SEARCH: "?app_start=zcl_tst_stack_a" });
    const toB = await post({ ID: start.S_FRONT.ID, EVENT: "CALL" }, { INPUT: `${name}-call` });
    if (toB.S_FRONT.APP !== "ZCL_TST_STACK_B") errors.push(`CALL answered by ${toB.S_FRONT.APP}`);
    if (toB.MODEL?.INPUT_FROM_A !== `${name}-call`) errors.push(`B shows ${JSON.stringify(toB.MODEL?.INPUT_FROM_A)}`);
    const back = await post({ ID: toB.S_FRONT.ID, EVENT: "BACK" }, { INPUT: `${name}-back` });
    if (back.S_FRONT.APP !== "ZCL_TST_STACK_A") errors.push(`BACK answered by ${back.S_FRONT.APP}`);
    if (back.MODEL?.RESULT !== `${name}-back`) errors.push(`A read ${JSON.stringify(back.MODEL?.RESULT)} off the stack`);
    if (back.MODEL?.INPUT !== `${name}-call`) errors.push(`A restored ${JSON.stringify(back.MODEL?.INPUT)}`);
  } catch (e) {
    errors.push(String(e.message || e).slice(0, 300));
  }
  return { name, errors };
}

let flows;
try {
  flows = await Promise.all(["c1", "c2", "c3", "c4", "c5", "c6"].map(flow));
} finally {
  server.closeAllConnections?.();
  server.close();
}
process.stdout.write(JSON.stringify({ unclassified, stale, swap, beside, left, flows, maxInside }));
process.exit(0);
