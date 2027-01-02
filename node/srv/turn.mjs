/*
 * turn.mjs - the one turn in the framework (exclusive), and how a request
 * that waits for something outside it gives the turn away (outside).
 *
 * WHY THERE IS A TURN. On an SAP system every request has a roll area of its
 * own; in this process there is one set of class-data, one sy and one shim
 * server object for all of them (hostcore.mjs, ONE REQUEST AT A TIME). So a
 * request enters the framework when the one before it has left.
 *
 * WHY A REQUEST MAY GIVE IT AWAY. The turn is held for the whole request,
 * also while it waits for I/O that has nothing to do with the framework - a
 * host's draft store on an asynchronous database, a JavaScript app's own
 * query. Then one slow query holds every other user. outside(fn) runs fn
 * WITHOUT the turn: it puts the per-request state aside, hands the framework
 * to the next request in the state a request starts in, and when fn has
 * settled it waits for the turn again and puts its own state back. To the
 * request nothing happened; the others ran while it waited.
 *
 * WHAT "PER-REQUEST STATE" IS - and why it is a list. REQUEST_STATE names
 * every static the framework, the shim and open-abap keep for ONE request:
 * swapped by outside( ). PROCESS_STATE names the rest - configuration a host
 * installs once, caches, constants open-abap keeps as class-data: shared, as
 * on an SAP system within one roll area. turn.spec.js boots the framework
 * and fails on a non-constant static that is on neither list, and on an
 * entry of REQUEST_STATE the framework does not have: a CLASS-DATA added
 * without deciding which it is would otherwise be shared between requests
 * that interleave, silently.
 *
 * WHAT outside( ) DOES NOT SEPARATE. The runtime's own database connections
 * (abap.context.databaseConnections) have one transaction each for the whole
 * process: a request that wrote to them and has not committed must not give
 * its turn away - the next request's COMMIT WORK or rollback would end it.
 * The framework writes nothing there once a host installed a draft store
 * (z2ui5_cl_ui5_srv_draft=>set_instance( )), and a host only calls outside( )
 * around its own I/O. An open cursor or a pending update task is checked:
 * with one, outside( ) keeps the turn and only runs fn.
 */
import { AsyncLocalStorage } from "node:async_hooks";

/**
 * The statics that belong to ONE request, by class (INTERNAL_NAME) and
 * attribute (ATTRIBUTES key). `instance` names attributes of the object a
 * static reference points to - the shim's one server object, whose request
 * and response entities every run replaces.
 */
export const REQUEST_STATE = [
  // the user exit's request context and the memo of the POST config of
  // this request - set where a request begins, cleared where it ends
  ["Z2UI5_CL_UI5_USER_EXIT", ["GS_CONTEXT", "GS_CONFIG_POST", "GV_CONFIG_POST_SET", "GV_CONTEXT_OPEN"]],
  // the drafts read or written in this request, by id - a lookup that hits
  // it does not ask the store, so it must never hold another request's apps
  ["Z2UI5_CL_UI5_APP_CONT", ["MT_BUFFER"]],
  // the stateful app of this request's session (withSession( ) swaps it per
  // session too) and the exit's GET config and If-None-Match of this request
  ["Z2UI5_CL_UI5_HTTP_HANDLER", ["SO_STICKY_HANDLER"]],
  ["Z2UI5_CL_UI5_HTTP_GET", ["SS_CONFIG_HTTP_GET", "SV_CONFIG_HTTP_GET_SET", "SV_IF_NONE_MATCH"]],
  // the shim's server: the entities of the request being answered
  ["CL_EXPRESS_ICF_SHIM", [], { instance: ["MI_SERVER", ["IF_HTTP_SERVER~REQUEST", "IF_HTTP_SERVER~RESPONSE"]] }],
  ["CLAS-CL_EXPRESS_ICF_SHIM-LCL_SERVER", ["IF_HTTP_SERVER~SESSION_ID", "IF_HTTP_SERVER~AUTHENTICATION_METHOD",
    "IF_HTTP_SERVER~AUTHENTICATED"]],
  // open-abap's "last" of a statement, read after it as sy is
  ["CL_ABAP_MATCHER", ["GO_LAST"]],
  ["CL_HTTP_UTILITY", ["GV_LAST_ERROR"]],
];

/**
 * The non-constant statics that are the PROCESS's: installed once by the
 * host, caches whose content is a function of the code, and open-abap's own
 * kernel and test-double state. turn.spec.js holds that this list and
 * REQUEST_STATE together name every one the framework has.
 */
export const PROCESS_STATE = [
  // what a host installs: the exit, the draft store, the serializer, the monitor
  ["Z2UI5_CL_UI5_USER_EXIT", ["GI_ME", "GI_USER_EXIT", "GV_EXIT_CLASS", "GV_EXIT_CLASS_KNOWN", "GV_CSP_DEFAULT",
    "GO_SHIPPED"]],
  ["Z2UI5_CL_UI5_APP_CONT", ["GI_SERIALIZER"]],
  ["Z2UI5_CL_UI5_SRV_DRAFT", ["GI_ME"]],
  ["Z2UI5_CL_UI5_SRV_MONITOR", ["GI_MONITOR", "GV_KNOWN", "GV_INSTALLED"]],
  ["ZCL_SERIALIZER_LIVE", ["GT_LIVE"]],
  // the shell of the page and its ETag: a function of the frontend and the exit's answer
  ["Z2UI5_CL_UI5_HTTP_GET", ["SV_GET_CACHE_KEY", "SV_GET_CACHE_BODY", "SV_GET_ETAG", "SV_GET_ETAG_KEY"]],
  // caches and constants filled on first use
  ["Z2UI5_CL_UI5_SRV_MDL_OUT", ["GT_FLAT_CACHE"]],
  ["Z2UI5_CL_UI5_UTIL_CONTEXT", ["CV_CHAR_UTIL_NEWLINE", "CV_CHAR_UTIL_CR_LF", "CV_CHAR_UTIL_HORIZONTAL_TAB",
    "CV_FORMAT_E_XML_ATTR", "CV_TYPEDESCR_TYPEKIND_TABLE", "CV_TYPEDESCR_TYPEKIND_DREF", "CV_TYPEDESCR_TYPEKIND_OREF",
    "CV_TYPEDESCR_TYPEKIND_STRUCT1", "CV_TYPEDESCR_TYPEKIND_STRUCT2", "CV_TYPEDESCR_TYPEKIND_DATE",
    "CV_TYPEDESCR_TYPEKIND_TIME", "CV_TYPEDESCR_TYPEKIND_PACKED", "CV_TYPEDESCR_TYPEKIND_FLOAT",
    "CV_TYPEDESCR_TYPEKIND_NUM", "CV_TYPEDESCR_KIND_STRUCT", "CV_TYPEDESCR_KIND_ELEM", "CV_TYPEDESCR_KIND_REF",
    "CV_OBJECTDESCR_PUBLIC", "MT_BOOL_CACHE", "MT_ATTRI_CACHE", "GT_CLASS_EXISTS", "GV_XML_ESCAPE_SPECIALS",
    "GV_XML_ESCAPE_CONTROLS", "GT_CLASS_IMPL_INTF", "GV_CHECK_CLOUD", "GV_CHECK_CLOUD_CACHED"]],
  ["Z2UI5_CL_UI5_UTIL_JSON_FL", ["GI_MAPPER_UPPER", "GV_CONTROLS", "GV_CONTROLS_BUILT"]],
  ["Z2UI5_CL_UI5_VIEW_BUILDER", ["GV_NAME_CHARS"]],
  ["Z2UI5_CL_UI5_SRV_MESSAGE", ["CT_BOX_TYPE"]],
  ["Z2UI5_CL_UI5_AJS", ["GO_FLOAT_REGEX"]],
  ["CLAS-Z2UI5_CL_UI5_AJS-LCL_JSON_SERIALIZER", ["GV_COMMA_WITH_LF", "GT_CONTROL_CHARS", "GV_CONTROL_CHARS"]],
  ["CLAS-Z2UI5_CL_UI5_AJS-LCL_ABAP_TO_JSON", ["GV_AJSON_ABSOLUTE_TYPE_NAME"]],
  // the shim's one server object - its request and response are REQUEST_STATE
  ["CL_EXPRESS_ICF_SHIM", ["MI_SERVER"]],
  // open-abap: RTTI caches, lookup tables, kernel and test-double state
  ["/UI2/CL_JSON", ["MO_PARSED"]],
  ["CL_ABAP_TYPEDESCR", ["GT_CACHE", "GV_COUNTER"]],
  ["CL_ABAP_OBJECTDESCR", ["MT_CACHE"]],
  ["CL_ABAP_MESSAGE_DIGEST", ["GT_ALGORITHMS"]],
  ["CLAS-CL_ABAP_ZIP-LCL_STREAM", ["CRC32_MAP", "CRC32_MAP1", "CRC32_MAP2", "CRC32_MAP3"]],
  ["CLAS-CL_ABAP_TESTDOUBLE-LCL_DOUBLE", ["GT_DOUBLES"]],
  ["CL_AUNIT_AUTHORITY_CHECK", ["GO_CONTROLLER"]],
  ["CL_FUNCTION_TEST_ENVIRONMENT", ["GT_ACTIVE"]],
  ["CL_OSQL_TEST_ENVIRONMENT", ["GO_ACTIVE"]],
  ["CL_OA2C_CONFIG_WRITER_API", ["MT_SAVED_CONFIGS"]],
  ["CL_SHM_AREA", ["MO_ROOT"]],
  ["CL_HTTP_SERVER", ["C_COMPRESSION_SUPPORTED", "IF_HTTP_SERVER~SESSION_ID", "IF_HTTP_SERVER~AUTHENTICATION_METHOD",
    "IF_HTTP_SERVER~AUTHENTICATED"]],
  ["IF_HTTP_SERVER", ["SESSION_ID", "AUTHENTICATION_METHOD", "AUTHENTICATED"]],
  ["KERNEL_AUTHORITY_CHECK", ["GV_RESTRICTED", "GT_AUTHORIZATIONS", "GT_PASSED", "GT_FAILED"]],
  ["KERNEL_CALL_TRANSFORMATION", ["MI_DOC", "MS_OPTIONS"]],
  ["CLAS-KERNEL_CALL_TRANSFORMATION-LCL_OBJECT_TO_SXML", ["MI_WRITER"]],
  ["CLAS-KERNEL_CALL_TRANSFORMATION-LCL_OBJECT_TO_IXML", ["MS_OPTIONS"]],
  // the working state of ONE call transformation, which never waits outside( )
  ["KERNEL_IXML_XML_TO_DATA", ["MI_HEAP", "MT_OBJECTS", "MT_DATA"]],
  ["KERNEL_NUMBERRANGE", ["STATUS"]],
  ["KERNEL_UNIT_RUNNER", ["MV_CONSOLE"]],
];

/** open-abap's own per-request memory: SET PARAMETER and EXPORT TO MEMORY */
const CONTEXT_STATE = ["userParameters", "dataClusters"];

/** the property a transpiled class keeps an attribute under */
const prop = (attribute) => attribute.toLowerCase().replace("~", "$");

/** The boxes of REQUEST_STATE as the booted framework has them. A class the
 *  framework does not have (a host that leaves the shim out) is skipped. */
function requestBoxes() {
  const boxes = [];
  for (const [name, statics, { instance } = {}] of REQUEST_STATE) {
    const cls = globalThis.abap?.Classes?.[name];
    if (!cls) continue;
    for (const a of statics) if (cls[prop(a)] !== undefined) boxes.push(cls[prop(a)]);
    if (instance) {
      const [ref, attributes] = instance;
      const object = cls[prop(ref)]?.get?.();
      if (object) for (const a of attributes) if (object[prop(a)] !== undefined) boxes.push(object[prop(a)]);
    }
  }
  return boxes;
}

/** A copy of the per-request state as it is now. */
function capture() {
  const boxes = requestBoxes();
  boxes.push(globalThis.abap.builtin.sy);
  return {
    boxes: boxes.map((box) => [box, box.clone()]),
    context: CONTEXT_STATE.map((k) => [k, new Map(globalThis.abap.context[k])]),
  };
}

/** Put a captured state back. A copy again, so that one capture can be put
 *  back more than once - the state requests start in, below. */
function restore(state) {
  for (const [box, saved] of state.boxes) box.set(saved.clone());
  for (const [k, saved] of state.context) globalThis.abap.context[k] = new Map(saved);
}

/** Whether the runtime has nothing open that one request could end for another. */
function separable() {
  const ctx = globalThis.abap?.context;
  if (!ctx) return false;
  if (Object.keys(ctx.cursors ?? {}).length) return false;
  if (Array.isArray(ctx.updateTask) ? ctx.updateTask.length : ctx.updateTask) return false;
  return true;
}

// ---------------------------------------------------------------- the turn
const waiting = [];
let held = false;
const acquire = () => {
  if (!held) {
    held = true;
    return Promise.resolve();
  }
  return new Promise((resolve) => waiting.push(resolve));
};
const release = () => {
  const next = waiting.shift();
  if (next) next();
  else held = false;
};

// One request's turn, { entry, own, users, entering }: `own` is its state
// while it is put aside, `users` how many parts of it are in the framework -
// the request itself, and every within( ) of its outside( )s. The first one in
// waits for the turn and the last one out gives it away, so two outside( )s
// waiting side by side (Promise.all) never run on another request's state.
const enter = (turn) => {
  turn.users += 1;
  if (turn.users === 1) turn.entering = acquire().then(() => restore(turn.own));
  return turn.entering;
};
const leave = (turn) => {
  turn.users -= 1;
  if (turn.users > 0) return;
  turn.own = capture();
  restore(turn.entry);
  release();
};
/** the request is over: what it left behind is the state between requests */
const end = (turn) => {
  turn.users -= 1;
  if (turn.users === 0) release();
};

/** which part of which request runs: { turn, inside, over, back } */
const seats = new AsyncLocalStorage();

/** Run `fn` as a part of the request that is in the framework. */
async function seated(turn, fn, done) {
  const seat = { turn, inside: true, over: false };
  try {
    return await seats.run(seat, fn);
  } finally {
    // not inside: fn did not await an outside( ) - the turn is another
    // request's by now, and nothing of this one's is there to give away
    seat.over = true;
    if (seat.inside) done(turn);
  }
}

/** Bring a part that went outside( ) back in - unless it is over by then. */
async function comeBack(seat) {
  await enter(seat.turn);
  seat.back = undefined;
  if (seat.over) leave(seat.turn);
  else seat.inside = true;
}

/**
 * Run `fn` once every request queued before it has left the framework (or
 * given its turn away with outside( )), and hold the next one back until `fn`
 * has settled. A rejection is handed to the caller and does not stop the
 * queue. createHandler( ) runs every request through it; a host that calls
 * cl_express_icf_shim.run( ) itself wraps that call in it.
 * @template T
 * @param {() => T | Promise<T>} fn
 * @returns {Promise<T>}
 */
export async function exclusive(fn) {
  await acquire();
  const turn = { entry: null, own: null, users: 1, entering: Promise.resolve() };
  try {
    // what this request found - the state between requests, which is the
    // one the next request starts in while this one is outside( )
    if (globalThis.abap?.builtin) turn.entry = capture();
  } catch (e) {
    release();
    throw e;
  }
  return seated(turn, fn, end);
}

/**
 * Run `fn` without the turn: for I/O a request waits for outside the
 * framework - a host's draft store, a JavaScript app's own query. The
 * framework runs other requests meanwhile; this one's state is put aside and
 * back, and it resumes once the turn is its own again. Outside exclusive( ),
 * or where the runtime has a cursor or an update task open, it just runs fn.
 *
 * Await it: a request that goes on without (a Promise.race( ) against a
 * timer) runs on without the turn, in another request's state. A timeout
 * belongs into fn. Several side by side (Promise.all( )) are fine.
 *
 * fn must not touch the framework directly: what it calls there would run on
 * whichever request holds the turn. It is handed `within(g)` for that, which
 * waits for the turn, runs g in THIS request's state and gives the turn away
 * again - an app that awaits its own query and then calls the client. Once
 * outside( ) has settled, within( ) refuses: the request has its turn back.
 * @template T
 * @param {(within: <U>(g: () => U | Promise<U>) => Promise<U>) => T | Promise<T>} fn
 * @returns {Promise<T>}
 */
export async function outside(fn) {
  const seat = seats.getStore();
  if (!seat?.turn.entry || (seat.inside && !separable())) return fn((g) => Promise.resolve().then(g));
  const { turn } = seat;
  if (seat.inside) {
    seat.inside = false;
    leave(turn);
  }
  let settled = false;
  const within = async (g) => {
    if (settled) throw new Error("abap2ui5: within( ) after its outside( ) settled - the request has its turn back, call the framework directly");
    await enter(turn);
    return seated(turn, g, leave);
  };
  try {
    // what fn starts is outside already, and stays there: `over`
    return await seats.run({ turn, inside: false, over: true }, () => fn(within));
  } finally {
    settled = true;
    if (!seat.inside && !seat.over) await (seat.back ??= comeBack(seat));
  }
}
