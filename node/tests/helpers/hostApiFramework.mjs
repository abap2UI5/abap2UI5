/* global abap */
// The framework half of hostApi.spec.js: the host contract of
// node/srv/hostcore.mjs against the REAL transpiled framework, in a process
// of its own (as hostSeamsFramework.mjs) - initialize() is once per process,
// so every set of options is a process:
//
//   (no argument)  initialize({ draftStore }): a draft store written in
//                  JavaScript, registered with registerClass( ) BEFORE the
//                  boot and handed over as an option. The app-stack flow of
//                  node/srv/zcl_tst_stack_a / _b runs over it; then run( ),
//                  called the way a host calls it.
//   --live         initialize({ draftStore, serializer: "live" }): the same
//                  store, its rows carrying the ids of live containers.
//   --xml          initialize({ serializer: "xml" }): the shipped store and
//                  the shipped asXML serializer, and the sweep over them.
//   --refuse       the options initialize() refuses - and that a refusal
//                  is not the boot: the next initialize() still runs.
//   --rules        what a host no longer reads of the framework by class
//                  name: setExit( ) after the boot, the three rules an own
//                  draft store shares with the shipped one, and the
//                  runtime's classes by name.
//
// Everything a host does here it does through the package's exports. What
// the helper READS to prove it - the framework's class-data, the SQLite
// table - is the transpiler's shape, the coupling a test owns up to
// (test-inventory.md).
//
// stdout: JSON, see the spec
import http from "node:http";
import { z2ui5_cl_ui5_app_cont } from "../../output/project/z2ui5_cl_ui5_app_cont.clas.mjs";
import { z2ui5_cl_ui5_srv_draft } from "../../output/project/z2ui5_cl_ui5_srv_draft.clas.mjs";
import { zcl_serializer_live } from "../../output/project/zcl_serializer_live.clas.mjs";
import { cl_express_icf_shim } from "../../output/express-icf-shim/cl_express_icf_shim.clas.mjs";
import {
  HOST_API, DRAFT_SWEEP_MS, initialize, createApp, run, exclusive, withSession, sessionCount, sweepDrafts,
  configureDraftSweep, registerClass, methodName, parameters, box, isInitial,
  setExit, draftExpiryHours, draftChainWindow, draftNotFound, classOf, classNames, classInfo,
} from "../../srv/host.mjs";

const mode = process.argv[2] ?? "";
const out = { hostApi: HOST_API };

// ------------------------------------------------- a host's draft store
// In memory, keeping the contract of the interface: a draft belongs to the
// user that wrote it, and "not found" is the framework's own exception.
const STORE = "Z2UI5_IF_UI5_DRAFT_STORE";
const rows = new Map();
const calls = {};
const uname = () => abap.builtin.sy.get().uname.get();
const returning = (method) => parameters(STORE, method).find((p) => p.kind === "returning").type();
const notFound = () => draftNotFound();
const own = async (id) => {
  const row = rows.get(String(id.get()).trim());
  if (!row || row.uname !== uname()) throw await notFound();
  return row;
};
const CHAIN = ["id", "id_prev", "id_prev_app", "id_prev_app_stack"];
const store = {
  async create(INPUT) {
    const draft = INPUT.draft.get();
    const row = { uname: uname(), data: String(INPUT.model_xml.get()), at: Date.now() };
    for (const field of CHAIN) row[field] = draft[field].get();
    rows.set(row.id, row);
  },
  async read_draft(INPUT) {
    const row = await own(INPUT.id);
    const result = returning("READ_DRAFT");
    for (const field of [...CHAIN, "uname", "data"]) result.get()[field].set(row[field]);
    return result;
  },
  async read_info(INPUT) {
    const row = await own(INPUT.id);
    const result = returning("READ_INFO");
    for (const field of CHAIN) result.get()[field].set(row[field]);
    return result;
  },
  async check_exists(INPUT) {
    return box.bool(rows.get(String(INPUT.id.get()).trim())?.uname === uname());
  },
  async count_entries() {
    return box.integer([...rows.values()].filter((row) => row.uname === uname()).length);
  },
  async count_entries_total() {
    return box.integer(rows.size);
  },
  async cleanup() {},
  async prune_chain() {},
  async touch(INPUT) {
    const row = rows.get(String(INPUT.id.get()).trim());
    if (row?.uname === uname()) row.at = Date.now();
  },
};
class DraftStore {
  async constructor_() {
    return this;
  }
}
for (const [method, fn] of Object.entries(store)) {
  DraftStore.prototype[methodName(STORE, method)] = async function counted(INPUT) {
    calls[method] = (calls[method] ?? 0) + 1;
    return fn(INPUT);
  };
}

// ------------------------------------------------------------- the flow
/** @type {import("node:http").Server | undefined} */
let server;
let base = "";
async function listen() {
  const app = await createApp({ compression: false });
  server = http.createServer(app);
  await new Promise((resolve) => server.listen(0, "127.0.0.1", () => resolve(undefined)));
  base = `http://127.0.0.1:${server.address().port}/`;
}
const front = (sFront, model) => JSON.stringify({
  value: { ...(model ? { MODEL: model } : {}), S_FRONT: { ORIGIN: base, PATHNAME: "/", SEARCH: "", ...sFront } },
});
async function post(sFront, model) {
  const r = await fetch(base, { method: "POST", headers: { "content-type": "application/json" }, body: front(sFront, model) });
  const text = await r.text();
  return { status: r.status, json: r.status === 200 ? JSON.parse(text) : null };
}
/** start A, CALL with a value B has to show, BACK with one A reads off the stack */
async function flow(name) {
  const start = await post({ SEARCH: "?app_start=zcl_tst_stack_a" });
  const toB = await post({ ID: start.json?.S_FRONT?.ID, EVENT: "CALL" }, { INPUT: `${name}-call` });
  const back = await post({ ID: toB.json?.S_FRONT?.ID, EVENT: "BACK" }, { INPUT: `${name}-back` });
  return {
    statuses: [start.status, toB.status, back.status],
    shownInB: toB.json?.MODEL?.INPUT_FROM_A ?? null,
    resultInA: back.json?.MODEL?.RESULT ?? null,
    restoredInA: back.json?.MODEL?.INPUT ?? null,
  };
}

const db = () => globalThis.abap.context.databaseConnections["DEFAULT"];
const tableRows = async () => (await db().select({ select: "SELECT id, data FROM z2ui5_t_01" })).rows;
const liveCount = async () => (await zcl_serializer_live.count_entries({ result: 1 })).get();
const seams = async () => ({
  serializerIsLive: z2ui5_cl_ui5_app_cont.gi_serializer.get() instanceof zcl_serializer_live,
  serializerIsSet: z2ui5_cl_ui5_app_cont.gi_serializer.get() !== undefined,
  storeIsShipped: (await z2ui5_cl_ui5_srv_draft.get_instance({ result: 1 })).get() instanceof z2ui5_cl_ui5_srv_draft,
  sweep: configureDraftSweep(),
  defaultSweepMs: DRAFT_SWEEP_MS,
});
const storeRows = () => ({
  rows: rows.size,
  allXml: [...rows.values()].every((row) => row.data.includes("<")),
  allIds: [...rows.values()].every((row) => /^[0-9A-F]{32}$/.test(row.data.trim())),
});

/** an express-shaped response that keeps what the shim sent */
const response = () => ({
  statusCode: 200,
  headers: [],
  body: undefined,
  append(name, value) {
    this.headers.push([String(name).toLowerCase(), String(value)]);
  },
  status(code) {
    this.statusCode = code;
    return this;
  },
  send(body) {
    this.body = body;
    return this;
  },
});

try {
  if (mode === "--refuse") {
    const refused = (options) => initialize(options).then(() => "booted", (e) => e.message);
    out.refused = {
      serializerName: await refused({ serializer: "json" }),
      serializerCase: await refused({ serializer: "XML" }),
      serializerType: await refused({ serializer: true }),
      storeNoObject: await refused({ draftStore: "ZCL_MY_STORE" }),
      storeNoMethods: await refused({ draftStore: {} }),
      // one method short: the class of a host written for an older interface
      storeOneShort: await refused({ draftStore: Object.assign(Object.create(DraftStore.prototype), { [methodName(STORE, "touch")]: undefined }) }),
    };
    // none of them was the boot: this call is the first, and its options are in force
    out.after = await refused({ draftSweepMs: 0 });
    out.seams = await seams();
  } else if (mode === "--rules") {
    const EXIT = "Z2UI5_IF_UI5_EXIT";
    const said = (promise) => promise.then(() => "done", (e) => e.message);
    // a user exit in JavaScript: it answers the hours it was made with
    class Exit {
      constructor(hours) {
        this.hours = hours;
      }
      async constructor_() {
        return this;
      }
      async [methodName(EXIT, "set_config_http_get")]() {}
      async [methodName(EXIT, "set_config_http_post")](INPUT) {
        INPUT.cs_config.get().draft_exp_time_in_hours.set(this.hours);
      }
    }
    const hours = () => exclusive(() => draftExpiryHours());
    out.rules = { before: {
      setExit: await said(setExit()),
      expiry: await said(draftExpiryHours()),
      notFound: await said(draftNotFound()),
    } };
    await initialize({ draftSweepMs: 0 });
    registerClass(Exit, { name: "ZCL_TST_JS_EXIT", interfaces: [EXIT] });
    const shipped = await hours();
    await setExit(await new Exit(20).constructor_());
    const own = await hours();
    await setExit(await new Exit(999999999).constructor_());
    const capped = await hours();
    const refused = {
      noObject: await said(setExit("ZCL_TST_JS_EXIT")),
      nothing: await said(setExit(null)),
      noMethods: await said(setExit({})),
    };
    // a refusal installed nothing: the exit before it still answers
    const kept = await hours();
    await setExit();
    const exception = await draftNotFound();
    Object.assign(out.rules, {
      shipped, own, capped, refused, kept,
      again: await hours(),
      window: [0, -3, 1, 2, 7, 50, 51, 7.9, "x"].map((keep) => draftChainWindow(keep)),
      notFound: {
        isTheClass: exception instanceof classOf("Z2UI5_CX_UI5_UTIL_ERROR"),
        name: classInfo(exception.constructor)?.name,
        hasSuperclass: typeof classInfo("z2ui5_cx_ui5_util_error")?.superclass === "string",
      },
      classes: {
        builder: typeof classOf("z2ui5_cl_ui5_view_builder")?.factory,
        none: classOf("ZCL_THERE_IS_NO_SUCH_CLASS") === undefined,
        names: ["Z2UI5_CL_UI5_VIEW_BUILDER", "Z2UI5_IF_CLIENT", "ZCL_TST_JS_EXIT"].every((name) => classNames().includes(name)),
        locals: classNames().filter((name) => name.includes("-")).length,
        registered: classInfo(Exit),
        byName: classInfo("ZCL_TST_JS_EXIT")?.name,
        exitImplements: classInfo("Z2UI5_CL_UI5_USER_EXIT")?.interfaces.includes(EXIT),
        noClass: [classInfo({}), classInfo(undefined), classInfo("ZCL_THERE_IS_NO_SUCH_CLASS"), classInfo(class {})].every((info) => info === undefined),
      },
      dataRef: isInitial(box.dataRef()),
    });
    // ... and a roundtrip runs with an exit installed after the boot
    await setExit(await new Exit(20).constructor_());
    await listen();
    out.rules.flow = await flow("rules");
  } else if (mode === "--xml") {
    await initialize({ serializer: "xml" });
    out.seams = await seams();
    await listen();
    out.flow = await flow("xml");
    const written = await tableRows();
    out.table = { rows: written.length, allXml: written.every((row) => String(row.data).includes("<")), live: await liveCount() };
    // the timer's sweep over asXML drafts: the rows dated back past the
    // expiry go, and there are no live containers to count
    await db().execute("UPDATE z2ui5_t_01 SET timestampl = 20000101000000");
    out.swept = { answer: await sweepDrafts(), rows: (await tableRows()).length };
    // ... and the drafts written after it are found again
    out.again = await flow("again");
  } else {
    // registered BEFORE the boot: importing the entry point loaded the
    // output, and with it the interface the class implements
    registerClass(DraftStore, { name: "ZCL_TST_JS_DRAFT_STORE", interfaces: [STORE] });
    const draftStore = await new DraftStore().constructor_();
    await initialize(mode === "--live" ? { draftStore, serializer: "live", draftSweepMs: 0 } : { draftStore });
    out.seams = await seams();
    out.installed = (await z2ui5_cl_ui5_srv_draft.get_instance({ result: 1 })).get() === draftStore;
    await listen();
    out.flow = await flow("store");
    out.calls = { ...calls };
    out.store = storeRows();
    // the framework's own table took nothing: every write and read went to the store
    out.table = { rows: (await tableRows()).length, live: await liveCount() };

    if (mode !== "--live") {
      // the sweep with a host's store: its cleanup( ), and no live container
      const cleanups = calls.cleanup ?? 0;
      out.swept = { answer: await sweepDrafts(), cleanups: (calls.cleanup ?? 0) - cleanups };

      // ---- run( ), called the way a host calls it: its own exclusive( ) and
      // withSession( ) around it, a request and a response that are no
      // express objects. The shim is counted: one run( ), one request in it.
      const shim = cl_express_icf_shim.run;
      let shimRuns = 0;
      cl_express_icf_shim.run = async function counted(...args) {
        shimRuns += 1;
        return shim.apply(this, args);
      };
      const hosted = (req, res, options) => exclusive(() => withSession(req, res, () => run(req, res, options), { owner: "ALICE" }));

      // a GET without a body: the page
      const get = { method: "GET", url: "/?app_start=zcl_tst_stack_a", path: "/", headers: {} };
      const page = response();
      const answer = await hosted(get, page);
      // a POST: one roundtrip, which the host's store takes
      const creates = calls.create ?? 0;
      const postReq = {
        method: "POST", url: "/", path: "/", headers: { "content-type": "application/json" },
        body: Buffer.from(front({ SEARCH: "?app_start=zcl_tst_stack_a" })),
      };
      const roundtrip = response();
      await hosted(postReq, roundtrip);
      const runsOfTwo = shimRuns;

      // nothing around it: inside exclusive( ) it resolves (a run( ) that
      // queued itself would wait for the turn it is in), and it keeps no session
      const bare = response();
      await exclusive(() => run({ ...get, body: Buffer.alloc(0) }, bare));

      // handlerClass: another if_http_extension of the runtime - here one in JavaScript
      class Extension {
        async constructor_() {
          return this;
        }
        async [methodName("if_http_extension", "handle_request")](INPUT) {
          const answered = INPUT.server.get().if_http_server$response.get();
          await answered.if_http_response$set_status({ code: box.integer(202), reason: box.string("Accepted") });
          await answered.if_http_entity$set_cdata({ data: box.string("the host's own handler") });
        }
      }
      registerClass(Extension, { name: "ZCL_TST_JS_EXTENSION", interfaces: ["IF_HTTP_EXTENSION"] });
      const other = response();
      await hosted({ ...get, body: Buffer.alloc(0) }, other, { handlerClass: "ZCL_TST_JS_EXTENSION" });
      cl_express_icf_shim.run = shim;

      out.run = {
        answer: answer === undefined,
        page: { status: page.statusCode, isBuffer: Buffer.isBuffer(page.body), html: String(page.body ?? "").includes("<html"), bodyGiven: Buffer.isBuffer(get.body) },
        roundtrip: {
          status: roundtrip.statusCode,
          app: JSON.parse(String(roundtrip.body)).S_FRONT?.APP ?? null,
          creates: (calls.create ?? 0) - creates,
        },
        runsOfTwo,
        bare: { status: bare.statusCode, sessionHeader: bare.headers.some(([name]) => name === "sap-contextid" || name === "set-cookie") },
        sessions: sessionCount(),
        other: { status: other.statusCode, body: String(other.body ?? "") },
      };
    }
  }
} finally {
  server?.closeAllConnections?.();
  server?.close();
}
process.stdout.write(JSON.stringify(out));
process.exit(0);
