/*
 * hostcore.mjs - abap2UI5 in a Node process: everything the entry point of
 * the npm package @abap2ui5/node-runtime exports. srv/host.mjs - that entry
 * point, and what node/srv/express.mjs starts the dev server with - binds it
 * to the package's transpiled framework and re-exports it; the host.mjs that
 * abap2ui5-transpile writes into a host's own output folder binds it to that
 * output (THE PATHS, below).
 *
 * A host that runs the framework needs four things, and this module is the
 * one place that knows where they are:
 *
 *   HOST_API         the version of everything listed here, as an integer a
 *                    host compares (THE CONTRACT, below).
 *   initialize()     boots the ABAP runtime once - the SQLite database and
 *                    the schema (setup/setup.mjs), then the framework's
 *                    class constructors - installs the host's seams in the
 *                    framework (THE SEAMS, below: the user exit, the host's
 *                    draft store, the serializer) and starts the draft sweep
 *                    (DRAFT SWEEP, below). Idempotent: every call returns
 *                    the first call's promise, so the options of the first
 *                    call are the ones in force.
 *   createHandler()  the HTTP handler, (req, res) => Promise<void>. It hands
 *                    the request to ZCL_SICF (node/srv/zcl_sicf.clas.abap,
 *                    transpiled with the framework), the same class an ICF
 *                    node calls on an SAP system, through open-abap's
 *                    express-icf-shim. The shim reads express-SHAPED objects:
 *                    req.method, req.url, req.path, req.headers and req.body
 *                    as a Buffer; res.append(name, value) and
 *                    res.status(code).send(buffer). Express gives all of that
 *                    with express.raw() in front; another server adapts.
 *   createApp()      an express app (4 or 5) with compress() (gzip - the
 *                    compression the framework asks the ICF for), the raw
 *                    body parser and the handler on every path - what the
 *                    dev server has always been.
 *   serve()          createApp() listening. Resolves with the http.Server.
 *   run(req, res)    ONE request through the shim and nothing around it -
 *                    what createHandler() does innermost. For a host that
 *                    puts its own things around a request (a transaction,
 *                    its user, its tenant): it calls exclusive( ) and
 *                    withSession( ) itself, with run( ) inside.
 *   exclusive(fn)    runs fn once no other request of this process is in
 *                    the framework - what createHandler() puts around every
 *                    request (ONE REQUEST AT A TIME, below). For a host that
 *                    calls run( ) itself. srv/turn.mjs, re-exported.
 *   outside(fn)      runs fn - I/O outside the framework, a host's draft
 *                    store or a JavaScript app's query - WITHOUT the turn:
 *                    the framework runs other requests meanwhile, and this
 *                    one's per-request state is put aside and back
 *                    (srv/turn.mjs, re-exported).
 *   registerClass(cls, { name, interfaces, attributes }) and its
 *   neighbours  a JavaScript class the framework calls as an ABAP class,
 *                    the signatures and the boxes it deals in - the
 *                    transpiler's class format in one place
 *                    (srv/interop.mjs, re-exported).
 *   withSession(req, res, fn)
 *                    runs fn - one request - in the stateful session the
 *                    request names, and hands the session id back on the
 *                    response (STATEFUL SESSIONS, below). createHandler()
 *                    puts it around every request; inside exclusive( ).
 *   sweepDrafts()    drops the expired drafts - the table's rows and the
 *                    live containers behind them - inside exclusive(); what
 *                    the timer of DRAFT SWEEP runs, for a host that would
 *                    rather run it itself.
 *   configureDraftSweep({ intervalMs })
 *                    how often the timer runs sweepDrafts() (0 stops it).
 *
 * accelerate() (srv/accelerate.mjs, re-exported here) installs nothing any
 * more: @abaplint/runtime from 2.13.96 on is linear on large tables itself
 * (LOOP ... WHERE over a sorted primary key, CP), where it used to install
 * fast paths for both. It stays exported for the hosts that call it -
 * @cap2ui5/cds-plugin after booting through output/init.mjs itself - and
 * initialize() still calls it, so a host that forces an older runtime in
 * hears about it once.
 *
 * `express` is imported lazily and only by createApp/serve: it is an
 * optional peer of the package, so a host that mounts createHandler() on a
 * server of its own never loads it.
 *
 * THE CONTRACT. A second host - @cap2ui5/cds-plugin, which boots this
 * runtime inside a CAP server - reached past these exports into the
 * transpiled classes: it imported srv/framework.mjs for
 * z2ui5_cl_ui5_srv_draft=>set_instance( ), z2ui5_cl_ui5_app_cont=>
 * set_serializer( ) and cl_express_icf_shim.run( ), and asked
 * `typeof host.outside === "function"` to learn what the package it found
 * could do. Both couple a host to what this file happens to call, and to the
 * transpiler's class format behind it. So the exports are a versioned
 * contract: what a host needs is an export - the draft store and the
 * serializer are options of initialize( ), one request through the shim is
 * run( ) - and HOST_API says which shape they have. It is raised when a
 * documented export changes incompatibly (one removed or renamed, a
 * parameter or a result that means something else, an option that is
 * refused where it was taken); an export or an option that is added does not
 * raise it, a host asks for those by name. node/tests/hostApi.spec.js holds
 * the names of each version, and that host.d.ts declares exactly them.
 *
 * THE PATHS. This file names no transpiled module itself: it asks
 * framework() (srv/framework.mjs) for the seven it calls - init.mjs, the
 * shim, and five classes of the framework - and an entry point binds them,
 * with static imports, before anything here runs. srv/host.mjs binds the
 * package's output/: it is packed next to output/ and setup/, the same
 * neighbours it has here (node/srv next to node/output and node/setup), so
 * `../output/init.mjs` resolves in both places and nothing is rewritten at
 * pack time. A host whose own classes are transpiled WITH the framework
 * (abap2ui5-transpile, setup/transpile.mjs) has a complete output of its
 * own, and the host.mjs written into it binds that one instead - one
 * runtime, one transpiler version, nothing of the package's output loaded.
 * Static imports, not a dynamic import in initialize(): importing the entry
 * point boots the output's modules, so a host can construct a transpiled
 * object (its user exit, for initialize({ exit })) before initialize().
 * Below an output the transpiler (2.14 on) writes one folder per origin:
 * project/ for the framework, open-abap-core/ and express-icf-shim/ for
 * the two libraries.
 *
 * ONE REQUEST AT A TIME. On an SAP system every request runs in a roll area
 * of its own: the class-data the framework keeps per request - the user
 * exit's request context, the app-load buffer, the sticky handler - and sy
 * are that request's alone. In this process there is one set of all of it,
 * and the shim adds its own: cl_express_icf_shim keeps the ONE server object
 * in a static and swaps its request and response entities at the start of
 * every run. That holds while a request runs from start to end without
 * handing the event loop back, and SQLite (sql.js) is synchronous behind its
 * async API, so with nothing else in play it did. It stops holding the
 * moment a request really waits - WAIT UP TO (a timer), an HTTP call, a
 * draft store on an asynchronous database: the next request then runs in the
 * middle of the waiting one, on the same server object, the same sy, the
 * same open database transaction (WAIT commits it, a failed roundtrip rolls
 * it back - another request's writes with it). So the handler queues: a
 * request enters the framework when the one before it has left, the way a
 * single work process takes them. A request that waits holds the others up
 * for as long as it waits - which is the price of the shared state, not of
 * the queue. node/tests/concurrency.spec.js holds it, against flows of the
 * app stack with a request that waits in the middle. Where the wait is the
 * host's own I/O and not the framework's - a draft store on a database, a
 * JavaScript app's query - the host runs it in outside( ), which puts the
 * request's state aside and gives the turn to the next request meanwhile
 * (srv/turn.mjs; turn.spec.js holds which statics that state is).
 *
 * STATEFUL SESSIONS. An app that calls client->set_session_stateful( ) is
 * kept in memory between its requests: the framework holds its handler in
 * z2ui5_cl_ui5_http_handler=>so_sticky_handler, and on an SAP system the ICF
 * gives the browser a session (sap-contextid) whose roll area keeps that
 * class-data - every other browser has a roll area, and a sticky handler, of
 * its own. In this process there is one class-data for all of them, and the
 * shim's set_session_stateful( ) is a no-op: the first app that went
 * stateful answered every later request of every client (the framework
 * takes the sticky handler whatever draft id a request names). The host is
 * the session layer here, the way the ICF is on an SAP system:
 *   - a stateful session is the sticky handler a response left behind. The
 *     host keeps it under a session id of its own (random, never one a client
 *     proposed) and sends that id back in the response header sap-contextid
 *     when the request asked for it (sap-contextid-accept: header - the UI5
 *     frontend always does), else as an HttpOnly cookie, the ICF's default;
 *   - a request that names a session the host keeps gets its sticky handler
 *     put back before the framework runs, any other request - no id, an id
 *     the host never issued, an expired one - runs with none, as a request
 *     in a new roll area would; after the request the class-data is cleared
 *     again, so nothing of one session is ever seen by the next request;
 *   - set_session_stateful( abap_false ) ends the session (the response
 *     leaves no sticky handler), so does the frontend's terminate ping (HEAD
 *     with sap-terminate: session) once the framework answered it, and a
 *     session idle for longer than its ttl (30 minutes, as rdisp/plugin_auto
 *     logout ends an ICF session); at most `max` sessions are kept, the least
 *     recently used goes first (configureSessions( ));
 *   - the framework never sees a session header: they are taken off the
 *     request before the shim reads it. Its own contextid handling is the
 *     ICF's cookie-to-header transform (set_response), which reads the
 *     response cookie the ICF sets - a call open-abap's HTTP entity does not
 *     implement, so a stateful app answered with a 500 here - and otherwise
 *     echoed whatever sap-contextid the request carried, a forged one too.
 * A host with users (cap2UI5) binds a session to its owner: withSession( )'s
 * `owner` - a request of another user that names the id runs without it.
 * Only the sticky handler is per session; the class-data of the apps
 * themselves is the process's, as before. node/tests/sessions.spec.js holds
 * it.
 *
 * THE SEAMS. The framework looks two things up in the class repository of
 * an SAP system that this runtime does not have: the user exit (the class
 * implementing z2ui5_if_ui5_exit) and, through it, the roundtrip monitor.
 * The exit lookup RAISES here (no SEO_INTERFACE_IMPLEM_GET_ALL), and a
 * raised lookup is deliberately not remembered on a system - a transient
 * repository error must not leave a sticky session on the shipped defaults
 * for good - so every z2ui5_cl_ui5_user_exit=>get_instance( ) of every
 * request walked the RTTI and the dynamic call again, three times per
 * POST. initialize() tells the framework once, through
 * z2ui5_cl_ui5_user_exit=>set_instance( ): the shipped exit (the defaults,
 * latched as "no exit installed"), or the host's own `exit` - an instance
 * of a transpiled ABAP class implementing z2ui5_if_ui5_exit, called through
 * the shipped exit the way a customer exit on a system is, so the defaults
 * are seeded first. And the draft: z2ui5_cl_ui5_app_cont turns the app
 * state into asXML through CALL TRANSFORMATION id and S-RTTI, which this
 * runtime reproduces with an RTTI walk of the whole object graph - to save
 * AND to load, on every click. In a process the object is still there on
 * the next request, so initialize() installs zcl_serializer_live
 * (node/srv/zcl_serializer_live.clas.abap, transpiled with the framework
 * and packed next to zcl_sicf): the draft row carries an id, the container
 * stays live behind it next to its asXML, and the first load of an id
 * answers the live object - no parse. A second load of the id answers the
 * snapshot, so a draft stays what it named (the retry of a lost response);
 * the class comment has the rest. node/tests/hostSeams.spec.js holds both.
 * A third seam is the host's alone: where the drafts are kept. The table is
 * this process's memory (setup/setup.mjs); a host with a database of its own
 * hands initialize() a `draftStore` - an instance of a class implementing
 * z2ui5_if_ui5_draft_store, JavaScript (registerClass( )) or transpiled -
 * and the framework is told through z2ui5_cl_ui5_srv_draft=>set_instance( ).
 * Such a store outlives the process, and the id of a live container does
 * not: a row that holds one names nothing after a restart, or in the second
 * process behind a load balancer. So `serializer` says which of the two the
 * rows carry - "live", the id (the default without a store), or "xml", the
 * framework's own asXML, for which initialize() installs no serializer at
 * all (the default WITH a store). node/tests/hostApi.spec.js holds that
 * seam and the option.
 *
 * DRAFT SWEEP. Z2UI5_T_01 takes one row per roundtrip and is swept by the
 * framework only when an app cold-starts (z2ui5_cl_ui5_handler calls
 * cleanup( ) from factory_first_start, never per roundtrip - a maintainer
 * decision, docs/agents/decisions.md), and the live containers of
 * zcl_serializer_live are swept by nothing in the framework at all. On a
 * system the table is the database's and every process shares it; here it
 * is this process's memory, and a dev server nobody restarts, with apps
 * that never cold-start again, grew without bound. So initialize() arms a
 * timer: every `draftSweepMs` (5 minutes) sweepDrafts() runs the store's
 * cleanup( ) - the DELETE below the expiry the exit answers - and the
 * serializer's sweep( ) with the same expiry, inside exclusive(), so no
 * request is in the framework while it runs. The timer is unref'd: it
 * keeps no process alive that has nothing else to do. A sweep that fails
 * (the exit raising, say) is logged and the next one runs as scheduled.
 * With a host's `draftStore` the cleanup( ) is the host's, and the timer
 * calls it outside any request: a store that needs one - a tenant, a
 * transaction, a user - passes `draftSweepMs: 0` and runs sweepDrafts()
 * where it has one. With `serializer: "xml"` there are no live containers:
 * the serializer's sweep( ) runs over an empty table and answers 0.
 *
 * THE FRONTEND needs nothing here. The GET branch of
 * z2ui5_cl_ui5_http_handler answers with the page and the whole UI5 component
 * embedded in it - every module, view and stylesheet, carried as ABAP
 * constants (src/01/03, generated from bundle/webapp) and transpiled with the
 * backend - so the page and the roundtrips come from the same commit by
 * construction, and the package carries no frontend files of its own. A
 * first cut shipped bundle/webapp as well; nothing in a Node host read it.
 */
import { randomUUID } from "node:crypto";
import http from "node:http";
import { framework } from "./framework.mjs";
import { accelerate } from "./accelerate.mjs";
import { compress } from "./compress.mjs";
import { hostGuard } from "./hostguard.mjs";
import { exclusive } from "./turn.mjs";
import { box, classOf, methodName, objectRef, parameters } from "./interop.mjs";

export { accelerate, RUNTIME_VERSION } from "./accelerate.mjs";
export { compress } from "./compress.mjs";
export { hostGuard } from "./hostguard.mjs";

/**
 * The version of this module's documented exports - THE CONTRACT above - as
 * an integer a host compares: `if (host.HOST_API !== 1) throw ...`. Raised
 * only when one of them changes incompatibly; an export or an option that is
 * added does not raise it. It covers everything host.d.ts declares - the
 * boot (initialize( ) and its options), one request (run( ), exclusive( ),
 * outside( ), withSession( )), the interop functions (registerClass( ),
 * attribute( ), methodName( ), parameters( ), objectRef( ), box,
 * isInitial( )), the servers (createHandler( ), createApp( ), serve( )) and
 * the rest of that file. A package without the export predates the contract.
 */
export const HOST_API = 1;

/** The ICF handler class every request goes to - node/srv/zcl_sicf.clas.abap. */
export const HANDLER_CLASS = "ZCL_SICF";

/** The interface a `draftStore` implements. */
const DRAFT_STORE = "Z2UI5_IF_UI5_DRAFT_STORE";
/** What `serializer` takes - THE SEAMS above. */
const SERIALIZERS = ["live", "xml"];

let booted;

/** The default of `draftSweepMs`: five minutes. */
export const DRAFT_SWEEP_MS = 5 * 60 * 1000;

/**
 * Boot the ABAP runtime: the database, its schema and the framework, then
 * accelerate(), which warns once when the runtime is older than the one the
 * package names; then the host's seams (THE SEAMS above) and the draft
 * sweep (DRAFT SWEEP above). Once per process; later calls return the same
 * promise, with the first call's options in force.
 * @param {{ exit?: object, draftStore?: object, serializer?: "live" | "xml", draftSweepMs?: number | false }} [options]
 *   `exit`: the host's own user exit - an instance of a transpiled ABAP class
 *   implementing z2ui5_if_ui5_exit (after its `constructor_()`), instead of
 *   the shipped defaults. `draftStore`: the host's own draft store - an
 *   instance (after its `constructor_()`) of a class implementing
 *   z2ui5_if_ui5_draft_store, registered with registerClass( ) or transpiled;
 *   it is wrapped in the typed reference and installed here. `serializer`:
 *   what a draft row carries - "live", the id of the container kept in this
 *   process, or "xml", the framework's asXML; the default is "xml" with a
 *   `draftStore` and "live" without. Any other value is refused, before
 *   anything is booted. `draftSweepMs`: how often the expired drafts are
 *   swept (default DRAFT_SWEEP_MS); 0 or false leaves the timer off.
 * @returns {Promise<void>}
 */
export function initialize({ exit, draftStore, serializer, draftSweepMs = DRAFT_SWEEP_MS } = {}) {
  // refused on every call, also one whose options are not the ones in
  // force - and never latched: the next initialize() still boots
  const refused = refusal({ draftStore, serializer });
  if (refused) return Promise.reject(new Error(`abap2ui5: initialize( ): ${refused}`));
  booted ??= framework().initializeABAP().then(async () => {
    accelerate();
    await installSeams({ exit, draftStore, serializer });
    configureDraftSweep({ intervalMs: draftSweepMs || 0 });
  });
  return booted;
}

/** The options of initialize() out of a wider options object (serve(), createApp(), createHandler()). */
function initOptions({ exit, draftStore, serializer, draftSweepMs } = {}) {
  return {
    exit,
    ...(draftStore !== undefined ? { draftStore } : {}),
    ...(serializer !== undefined ? { serializer } : {}),
    ...(draftSweepMs !== undefined ? { draftSweepMs } : {}),
  };
}

/**
 * Why initialize() does not take these options - or undefined. Asked before
 * anything is booted, so a refusal is never the latched boot: a serializer
 * that is neither of the two, and a draft store that is no object with every
 * method of the interface - a method the framework calls and the store lacks
 * is otherwise a TypeError in the middle of somebody's roundtrip. The
 * interface is there to ask: an entry point loads the output's modules
 * before anything here runs (THE PATHS above).
 */
function refusal({ draftStore, serializer }) {
  if (serializer !== undefined && !SERIALIZERS.includes(serializer)) {
    return `serializer is "live" or "xml" - not ${typeof serializer === "string" ? JSON.stringify(serializer) : String(serializer)}`;
  }
  if (draftStore === undefined) return undefined;
  const isObject = draftStore !== null && typeof draftStore === "object";
  const methods = Object.keys(globalThis.abap?.Classes?.[DRAFT_STORE]?.METHODS ?? {})
    .map((method) => `${DRAFT_STORE}$${method}`.toLowerCase());
  const missing = isObject ? methods.filter((method) => typeof draftStore[method] !== "function") : [];
  if (isObject && !missing.length) return undefined;
  return `draftStore is an instance of a class implementing ${DRAFT_STORE.toLowerCase()} - `
    + "registered with registerClass( ) or transpiled, after its constructor_( )"
    + (missing.length ? `; this one lacks ${missing.join(", ")}` : "");
}

/** The framework's class-data seams, set once per process - THE SEAMS above. */
async function installSeams({ exit, draftStore, serializer }) {
  const { z2ui5_cl_ui5_user_exit, zcl_serializer_live, z2ui5_cl_ui5_app_cont, z2ui5_cl_ui5_srv_draft } = framework();
  const io_exit = exit ?? (await new z2ui5_cl_ui5_user_exit().constructor_());
  await z2ui5_cl_ui5_user_exit.set_instance({ io_exit });
  // the typed reference set_instance( ) takes, around the host's store
  if (draftStore !== undefined) await z2ui5_cl_ui5_srv_draft.set_instance({ store: objectRef(draftStore, DRAFT_STORE) });
  // "xml" installs nothing: the framework answers its shipped asXML
  // serializer while none is set
  if ((serializer ?? (draftStore !== undefined ? "xml" : "live")) === "live") {
    await z2ui5_cl_ui5_app_cont.set_serializer({ serializer: await new zcl_serializer_live().constructor_() });
  }
}

let sweepTimer;
const sweep = { intervalMs: 0 };

/**
 * Drop the expired drafts: the rows of the draft table (the store's
 * cleanup( ) - the DELETE below the expiry the exit answers, what the
 * framework runs on an app cold start; the host's own cleanup( ) with a
 * `draftStore`) and the live containers of zcl_serializer_live older than
 * that same expiry (none with `serializer: "xml"`). Inside exclusive(), so
 * it never runs while a request is in the framework. Resolves with how
 * many containers went and how many are kept.
 * @returns {Promise<{ dropped: number, kept: number }>}
 */
export function sweepDrafts() {
  return exclusive(async () => {
    const { z2ui5_cl_ui5_srv_draft, zcl_serializer_live } = framework();
    const store = (await z2ui5_cl_ui5_srv_draft.get_instance({ result: 1 })).get();
    await store.z2ui5_if_ui5_draft_store$cleanup();
    const dropped = (await zcl_serializer_live.sweep({ result: 1 })).get();
    const kept = (await zcl_serializer_live.count_entries({ result: 1 })).get();
    return { dropped, kept };
  });
}

/**
 * Arm the timer that runs sweepDrafts() every `intervalMs` (DRAFT SWEEP
 * above) - or stop it with 0. Returns the interval in force. The timer is
 * unref'd and never keeps the process alive on its own.
 * @param {{ intervalMs?: number }} [options]
 * @returns {{ intervalMs: number }}
 */
export function configureDraftSweep({ intervalMs } = {}) {
  if (intervalMs === undefined) return { ...sweep };
  if (sweepTimer) {
    clearInterval(sweepTimer);
    sweepTimer = undefined;
  }
  sweep.intervalMs = Number.isFinite(intervalMs) && intervalMs > 0 ? intervalMs : 0;
  if (sweep.intervalMs > 0) {
    sweepTimer = setInterval(() => {
      sweepDrafts().catch((e) => console.warn(`abap2ui5: the draft sweep failed - ${e?.message ?? e}`));
    }, sweep.intervalMs);
    sweepTimer.unref();
  }
  return { ...sweep };
}

/** The interface a user exit implements. */
const EXIT = "Z2UI5_IF_UI5_EXIT";

/** The booted runtime, for an export that needs it - or the reason it is not there. */
function afterBoot(name) {
  if (!booted) throw new Error(`abap2ui5: ${name}( ) needs the booted runtime - initialize( ) first`);
  return booted;
}

/**
 * Install a user exit after initialize( ) - for a host whose exit is only
 * known once its own modules have loaded, which need the booted runtime to
 * register their classes. Takes what initialize({ exit }) takes: an instance
 * (after its `constructor_()`) of a class implementing z2ui5_if_ui5_exit,
 * registered with registerClass( ) or transpiled; it is wrapped in the typed
 * reference here. Without an argument the shipped defaults are installed
 * again. An exit that lacks a method of the interface is refused - the
 * framework would otherwise fail on it in the middle of a request. Inside
 * exclusive( ): never while a request is in the framework, so do not call it
 * from one.
 * @param {object} [exit]
 * @returns {Promise<void>}
 */
export async function setExit(exit) {
  await afterBoot("setExit");
  if (exit !== undefined) {
    const isObject = exit !== null && typeof exit === "object";
    const methods = Object.keys(classOf(EXIT)?.METHODS ?? {}).map((method) => methodName(EXIT, method));
    const missing = isObject ? methods.filter((method) => typeof exit[method] !== "function") : [];
    if (!isObject || missing.length) {
      throw new Error(`abap2ui5: setExit( ): exit is an instance of a class implementing ${EXIT.toLowerCase()} - `
        + "registered with registerClass( ) or transpiled, after its constructor_( )"
        + (missing.length ? `; this one lacks ${missing.join(", ")}` : ""));
    }
  }
  await exclusive(async () => {
    const { z2ui5_cl_ui5_user_exit } = framework();
    const io_exit = exit === undefined ? await new z2ui5_cl_ui5_user_exit().constructor_() : objectRef(exit, EXIT);
    await z2ui5_cl_ui5_user_exit.set_instance({ io_exit });
  });
}

/**
 * How many hours a draft lives: what the installed user exit answers
 * (draft_exp_time_in_hours of its POST config), taken into
 * 1 .. z2ui5_cl_ui5_srv_draft=>c_max_exp_time_in_hours - the number the
 * shipped store's cleanup( ) deletes by, for a host's own store to delete by
 * the same one. It asks the framework, so call it where the framework is
 * yours: in a method the framework calls (a store's cleanup( )), or inside
 * exclusive( ).
 * @returns {Promise<number>}
 */
export async function draftExpiryHours() {
  await afterBoot("draftExpiryHours");
  const { z2ui5_cl_ui5_user_exit, z2ui5_cl_ui5_srv_draft } = framework();
  const cs_config = parameters("Z2UI5_CL_UI5_USER_EXIT", "CONFIG_HTTP_POST").find((p) => p.name === "CS_CONFIG").type();
  await z2ui5_cl_ui5_user_exit.config_http_post({ cs_config });
  const hours = Number(cs_config.get().draft_exp_time_in_hours.get());
  return Math.max(1, Math.min(hours, Number(z2ui5_cl_ui5_srv_draft.c_max_exp_time_in_hours.get())));
}

/**
 * How many drafts of a chain survive a prune_chain( ) that is asked to keep
 * `keep`: 0 for 0 or less (nothing is pruned), otherwise `keep` within the
 * shipped store's bounds, z2ui5_cl_ui5_srv_draft=>c_min_keep_per_chain ..
 * c_max_keep_per_chain - what z2ui5_if_ui5_draft_store documents, for a
 * host's own store to walk the same window.
 * @param {number} keep
 * @returns {number}
 */
export function draftChainWindow(keep) {
  const { z2ui5_cl_ui5_srv_draft } = framework();
  const n = Math.trunc(Number(keep));
  if (!(n > 0)) return 0;
  return Math.max(Number(z2ui5_cl_ui5_srv_draft.c_min_keep_per_chain.get()),
    Math.min(n, Number(z2ui5_cl_ui5_srv_draft.c_max_keep_per_chain.get())));
}

/**
 * The exception a draft store raises for a draft that is not there - and,
 * identically, for one that is another user's, so a caller cannot tell the
 * two apart: the framework's z2ui5_cx_ui5_util_error with the text the
 * shipped store raises, which the framework answers with a fresh app start.
 * `throw await draftNotFound()` in a host's own store.
 * @returns {Promise<object>}
 */
export async function draftNotFound() {
  await afterBoot("draftNotFound");
  const Exception = classOf("Z2UI5_CX_UI5_UTIL_ERROR");
  return new Exception().constructor_({ val: box.string("NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND") });
}

// exclusive( ) and outside( ): the one turn in the framework - module level,
// not per handler: every createHandler() of the process drives the same
// statics, so they queue on one line (srv/turn.mjs)
export { exclusive, outside, REQUEST_STATE, PROCESS_STATE } from "./turn.mjs";
export { registerClass, attribute, methodName, parameters, classOf, classNames, classInfo, objectRef, box, isInitial } from "./interop.mjs";

const SESSION_HEADER = "sap-contextid";
// session id -> { handler, owner, last } - see STATEFUL SESSIONS above
const sessions = new Map();
const sessionLimits = { ttlMs: 30 * 60 * 1000, max: 1000, secure: false };

/**
 * Set how long an idle stateful session is kept (`ttlMs`, default 30
 * minutes) and how many are kept at most (`max`, default 1000; the least
 * recently used goes first). Returns the limits now in force.
 * `secure` marks the session cookie `Secure`, for a host behind TLS - off by
 * default because the dev server answers plain http, where a Secure cookie
 * never comes back and every request would open a new session.
 * @param {{ ttlMs?: number, max?: number, secure?: boolean }} [limits]
 * @returns {{ ttlMs: number, max: number, secure: boolean }}
 */
export function configureSessions({ ttlMs, max, secure } = {}) {
  if (Number.isFinite(ttlMs) && ttlMs > 0) sessionLimits.ttlMs = ttlMs;
  if (Number.isInteger(max) && max > 0) sessionLimits.max = max;
  if (typeof secure === "boolean") sessionLimits.secure = secure;
  return { ...sessionLimits };
}

/** The number of stateful sessions this process keeps right now. */
export function sessionCount() {
  sweepSessions(Date.now());
  return sessions.size;
}

function sweepSessions(now) {
  for (const [id, s] of sessions) {
    if (now - s.last > sessionLimits.ttlMs) sessions.delete(id);
  }
  // a Map iterates in insertion order and a used session is re-inserted, so
  // the first entries are the least recently used
  for (const id of sessions.keys()) {
    if (sessions.size <= sessionLimits.max) break;
    sessions.delete(id);
  }
}

function headerOf(headers, name) {
  const v = headers?.[name];
  return Array.isArray(v) ? v[0] : v;
}

function cookieOf(header, name) {
  for (const part of String(header ?? "").split(";")) {
    const i = part.indexOf("=");
    if (i > 0 && part.slice(0, i).trim() === name) return part.slice(i + 1).trim();
  }
  return undefined;
}

/** The request's headers without the session layer's - what the framework sees. */
function withoutSessionHeaders(headers) {
  const out = { ...headers };
  delete out[SESSION_HEADER];
  delete out["sap-contextid-accept"];
  if (out.cookie !== undefined) {
    const rest = String(out.cookie)
      .split(";")
      .filter((part) => part.split("=")[0].trim() !== SESSION_HEADER)
      .join(";")
      .trim();
    if (rest) out.cookie = rest;
    else delete out.cookie;
  }
  return out;
}

/**
 * Run `fn` - one request through the shim - in the stateful session the
 * request names (header or cookie sap-contextid), and answer the session id
 * of the stateful session the request leaves behind. See STATEFUL SESSIONS
 * above. Call it inside exclusive( ): it swaps the framework's class-data,
 * which only one request may hold at a time. createHandler() does both.
 * @template T
 * @param {object} req  the express-shaped request; its session headers are
 *   taken off before `fn` runs
 * @param {object} res  the express-shaped response; the session id goes on
 *   it before the shim sends it
 * @param {() => T | Promise<T>} fn
 * @param {{ owner?: string }} [options] the user a session belongs to, for a
 *   host with users - a request of another user runs without the session
 * @returns {Promise<T>}
 */
export async function withSession(req, res, fn, { owner = "" } = {}) {
  const sticky = framework().z2ui5_cl_ui5_http_handler.so_sticky_handler;
  const now = Date.now();
  sweepSessions(now);

  const headers = req.headers ?? {};
  const named = headerOf(headers, SESSION_HEADER) || cookieOf(headerOf(headers, "cookie"), SESSION_HEADER);
  const asHeader = String(headerOf(headers, "sap-contextid-accept") ?? "").toLowerCase() === "header";
  const terminate =
    String(req.method).toUpperCase() === "HEAD" &&
    String(headerOf(headers, "sap-terminate") ?? "").toLowerCase() === "session";
  const kept = named ? sessions.get(named) : undefined;
  // an id is only ever one the host issued, for this owner
  let id = kept && kept.owner === owner ? named : undefined;

  req.headers = withoutSessionHeaders(headers);
  if (id) sticky.set(kept.handler);
  else sticky.clear();

  let settled = false;
  // what the request left behind decides the session - read when the shim
  // sends the response (the handler has run by then), or after a request
  // that failed before it got there
  const settle = (answer) => {
    if (settled) return;
    settled = true;
    const status = Number(res.statusCode ?? 200);
    const handler = sticky.get();
    if (terminate && status < 300) {
      if (id) sessions.delete(id);
      return;
    }
    if (handler === undefined) {
      if (id) sessions.delete(id);
      return;
    }
    if (!id) id = `SID:ANON:${randomUUID().replaceAll("-", "").toUpperCase()}`;
    sessions.delete(id);
    sessions.set(id, { handler, owner, last: Date.now() });
    sweepSessions(Date.now());
    if (!answer || !sessions.has(id)) return;
    if (asHeader) res.append(SESSION_HEADER, id);
    else res.append("Set-Cookie", `${SESSION_HEADER}=${id}; Path=/; HttpOnly; SameSite=Lax${sessionLimits.secure ? "; Secure" : ""}`);
  };

  const hadOwnSend = Object.prototype.hasOwnProperty.call(res, "send");
  const send = res.send;
  res.send = function sendInSession(...args) {
    settle(true);
    return send.apply(this, args);
  };
  try {
    return await fn();
  } finally {
    settle(false);
    sticky.clear();
    if (hadOwnSend) res.send = send;
    else delete res.send;
  }
}

/**
 * ONE request through the shim, and nothing around it: no queue, no session,
 * no boot. What createHandler() does innermost, for a host that puts its own
 * things around a request - a transaction, its user, its tenant - and so
 * calls exclusive( ) and withSession( ) itself:
 *
 *   await exclusive(() => withSession(req, res, () => run(req, res), { owner }));
 *
 * Call it inside exclusive( ), after initialize() has resolved: the request
 * runs on the framework's one set of class-data (ONE REQUEST AT A TIME
 * above), and outside the turn it runs in the middle of another request.
 * `req` and `res` are express-shaped, as for createHandler(); a request
 * without a Buffer as its body gets an empty one.
 * @param {object} req  method, url, path, headers, body (a Buffer)
 * @param {object} res  append(name, value), status(code).send(buffer)
 * @param {{ handlerClass?: string }} [options] another if_http_extension
 *   class of the same runtime instead of ZCL_SICF
 * @returns {Promise<void>} once the handler has run and the shim has sent the response
 */
export async function run(req, res, { handlerClass = HANDLER_CLASS } = {}) {
  // express.raw() leaves no Buffer on a request without a body (every
  // GET): undefined in express 5, an empty OBJECT in express 4 - the shim
  // reads a Buffer either way
  if (!Buffer.isBuffer(req.body)) req.body = Buffer.alloc(0);
  // looked up on the class at every request: a test counts the requests
  // inside the framework by replacing it (concurrency.spec.js)
  await framework().cl_express_icf_shim.run({ req, res, class: handlerClass });
}

/**
 * The HTTP handler. Boots the runtime on the first request when nothing
 * called initialize() before, queues the requests (exclusive()), keeps the
 * stateful sessions (withSession()) and hands each to the shim (run()).
 * @param {{ handlerClass?: string, exit?: object, draftStore?: object, serializer?: "live" | "xml", draftSweepMs?: number | false }} [options]
 *   `handlerClass`: another if_http_extension class, transpiled into the
 *   same runtime, instead of ZCL_SICF; the rest is initialize()'s
 * @returns {(req: object, res: object) => Promise<void>}
 */
export function createHandler({ handlerClass = HANDLER_CLASS, ...options } = {}) {
  const init = initOptions(options);
  return async function handle(req, res) {
    await initialize(init);
    await exclusive(() => withSession(req, res, () => run(req, res, { handlerClass })));
  };
}

/**
 * An express app that serves the framework on every path.
 *
 * Express 4 AND 5 - the peer range says both, because a host picks its own
 * express (@sap/cds and cap2UI5 accept `^4 || ^5`), and a peer range that
 * excludes the host's major makes npm install a second express just for
 * this package. So nothing here may be one major's syntax only:
 *   - app.use(handler), not app.all("/{*path}", ...): the named wildcard is
 *     express 5's path syntax, and express 4 reads it as a literal path that
 *     no request matches. use() without a path matches every method and
 *     path in both, and inside a mounted sub-app it sees the same stripped
 *     req.url / req.path the route did.
 *   - the rejection goes to next() by hand: express 5 forwards a rejected
 *     handler promise to its error handling, express 4 ignores it and the
 *     request hangs with an unhandled rejection.
 * compress() first: z2ui5_cl_ui5_http_handler asks the ICF to gzip every
 * response and the shim cannot, so without it the ~360 KB page and every
 * roundtrip went out uncompressed. `compression: false` leaves it out (a
 * proxy in front that compresses anyway); an object is compress()'s options.
 * @param {{ handlerClass?: string, bodyLimit?: string, compression?: boolean | object, exit?: object, draftStore?: object, serializer?: "live" | "xml", draftSweepMs?: number | false }} [options]
 * @returns {Promise<import("express").Express>}
 */
export async function createApp({ bodyLimit = "10mb", compression = true, ...options } = {}) {
  const { default: express } = await import("express");
  const app = express();
  app.disable("x-powered-by");
  app.set("etag", false);
  if (compression) app.use(compress(compression === true ? {} : compression));
  // every body: "*/*" matches no request without a Content-Type, and the
  // framework then answered a POST as if it had no body
  app.use(express.raw({ type: () => true, limit: bodyLimit }));
  // A body the parser refuses (too large, an encoding it cannot read) is
  // answered in the framework's own form: plain text, one line. express's
  // default is an HTML page with the stack and the server's paths in it,
  // which the frontend then shows as the error text. Only the parser's
  // errors - it is the one thing in front of this; a failing handler, behind
  // it, stays the host's. Not told by their `type`: a gzip body that is none
  // fails with zlib's error, which has no such field.
  app.use((err, req, res, next) => {
    if (res.headersSent || !(err?.status >= 400 && err.status < 500)) return next(err);
    res.status(err.status).type("text/plain; charset=UTF-8").send(`abap2UI5: ${err.message}`);
  });
  const handle = createHandler(options);
  app.use((req, res, next) => {
    handle(req, res).catch(next);
  });
  return app;
}

/**
 * Boot the runtime, then listen. The server is only announced once the
 * framework can answer, so "listening" means ready.
 *
 * node:http rather than app.listen(): express 5 also calls the listen
 * callback with the ERROR (a port in use), which read as "listening" and
 * resolved with a server that never bound; express 4 does not. Listening on
 * a plain http.Server behaves the same under both.
 *
 * hostGuard() goes in front of everything: only a request addressed to
 * 127.0.0.1, localhost, [::1], the bound address when it is a name, or a name
 * in `allowedHosts` - and, with an Origin, coming from a page there - is
 * answered; any other gets a 403 (srv/hostguard.mjs says why: DNS
 * rebinding). `allowedHosts: "*"` answers every request, as before.
 *
 * LOOPBACK BY DEFAULT. `host` unset binds 127.0.0.1: the guard keeps web
 * pages out, not programs - curl or a script on another machine sends the
 * Host it likes and no Origin (srv/hostguard.mjs, WHAT IT IS NOT) - so what
 * keeps the rest of the network out of every app is the bind. Up to
 * 1.151.0 an unset `host` bound every interface, and a host that called
 * serve() without one served its apps to the network unasked. Every
 * interface is asked for by name: "*" (node's own default - :: where the
 * system has IPv6, which takes IPv4 as well, else 0.0.0.0), or "0.0.0.0" /
 * "::" for exactly that socket. `npm run express` (srv/express.mjs) asks
 * for "*" unless HOST says otherwise - the e2e runner and a container
 * reach it from outside the loopback.
 * @param {{ port?: number | string, host?: string, allowedHosts?: string | string[], handlerClass?: string, bodyLimit?: string, compression?: boolean | object, exit?: object, draftStore?: object, serializer?: "live" | "xml", draftSweepMs?: number | false }} [options]
 *   `host` unset binds loopback only (127.0.0.1); "*" binds every interface
 * @returns {Promise<import("node:http").Server>}
 */
export async function serve({ port = 3000, host = "127.0.0.1", allowedHosts, ...options } = {}) {
  // null and "" are unset too (`host: process.env.HOST ?? ""`) - for node's
  // listen( ) they are every interface
  const bind = host || "127.0.0.1";
  const app = await createApp(options);
  const guard = hostGuard({ host: bind, allowedHosts });
  await initialize(initOptions(options));
  return new Promise((resolve, reject) => {
    const server = http.createServer((req, res) => guard(req, res, () => app(req, res)));
    server.once("error", reject);
    server.listen(port, bind === "*" ? undefined : bind, () => {
      server.off("error", reject);
      resolve(server);
    });
  });
}
