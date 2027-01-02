/*
 * host.d.ts - the types of @abap2ui5/node-runtime's entry point (srv/host.mjs).
 * Hand-written: the package ships JavaScript, and this file is the one place
 * a TypeScript host - or an editor - reads the signatures from. Keep it to
 * what host.mjs exports and documents; the JSDoc there is the source.
 */
import type { Server } from "node:http";

export { accelerate, RUNTIME_VERSION } from "./accelerate.js";
export { compress } from "./compress.js";
export { hostGuard } from "./hostguard.js";

/**
 * An express application, 4 or 5 - typed loosely on purpose: `express` is an
 * optional peer, so its types are not a dependency of this package. A host
 * that has `@types/express` narrows the result itself.
 */
export interface ExpressApp {
  use(...handlers: unknown[]): unknown;
  listen(...args: unknown[]): unknown;
  [key: string]: unknown;
}

/** An express-shaped request handler, (req, res) => Promise<void>. */
export type Handler = (req: object, res: object) => Promise<void>;

/**
 * The version of this file - the package's host contract - as an integer a
 * host compares: `if (host.HOST_API !== 1) throw ...`. It is raised only
 * when a documented export changes incompatibly: one removed or renamed, a
 * parameter or a result that means something else, an option refused where
 * it was taken. An export or an option that is ADDED does not raise it - a
 * host asks for those by name.
 *
 * It covers every export declared here: the boot (`initialize()` and its
 * options `exit`, `draftStore`, `serializer`, `draftSweepMs`), one request
 * (`run()`, `exclusive()`, `outside()`, `withSession()`), the interop
 * functions (`registerClass()`, `attribute()`, `methodName()`,
 * `parameters()`, `objectRef()`, `box`, `isInitial()`), the servers
 * (`createHandler()`, `createApp()`, `serve()`), sessions and the draft
 * sweep, `compress()`, `hostGuard()` and `accelerate()`. Not covered: the
 * transpiled classes below `output/` and `srv/framework.mjs` - their shape
 * is the transpiler's, and a host that needs one of them is missing an
 * export here. A package without `HOST_API` predates the contract.
 */
export const HOST_API: number;

/** The `if_http_extension` class every request goes to: `"ZCL_SICF"`. */
export const HANDLER_CLASS: string;

export interface InitOptions {
  /**
   * The host's own user exit: an instance of a transpiled ABAP class
   * implementing `z2ui5_if_ui5_exit` (after its `constructor_()`), called
   * through the shipped exit the way a customer exit is on a system. Unset,
   * the shipped defaults are installed - either way once, so the framework
   * never looks for an exit in a class repository this runtime does not have.
   */
  exit?: object;
  /**
   * The host's own draft store: an instance (after its `constructor_()`) of
   * a class implementing `z2ui5_if_ui5_draft_store` - a JavaScript class
   * registered with `registerClass()` (which works before `initialize()`:
   * importing the entry point loads the framework's classes) or a transpiled
   * one. `initialize()` wraps it in the typed reference and installs it
   * through `z2ui5_cl_ui5_srv_draft=>set_instance( )`. Unset, the drafts stay
   * in the shipped store's table, which is this process's memory. Refused,
   * before anything is booted, when it is no object with every method of the
   * interface.
   */
  draftStore?: object;
  /**
   * What a draft row carries. `"live"`: the id of the app container, which
   * stays alive in this process next to its asXML - no parse on the next
   * roundtrip, and a draft that lives exactly as long as the process.
   * `"xml"`: the framework's shipped asXML serializer (none is installed),
   * which a draft store that outlives the process - or is shared by several -
   * needs. Default: `"xml"` when a `draftStore` is given, else `"live"`. Any
   * other value is refused, before anything is booted.
   */
  serializer?: "live" | "xml";
  /**
   * How often the expired drafts are swept (default `DRAFT_SWEEP_MS`, five
   * minutes); 0 or `false` leaves the timer off. The timer calls the store's
   * `cleanup( )` outside any request: a `draftStore` that needs one (a
   * tenant, a transaction) passes 0 and calls `sweepDrafts()` where it has one.
   */
  draftSweepMs?: number | false;
}

/** The options of `run()`. */
export interface RunOptions {
  /** Another `if_http_extension` class of the same runtime - transpiled, or registered with `registerClass()` - instead of `ZCL_SICF`. */
  handlerClass?: string;
}

export interface HandlerOptions extends InitOptions, RunOptions {}

export interface AppOptions extends HandlerOptions {
  /** The raw body parser's limit (default `"10mb"`). */
  bodyLimit?: string;
  /** `false` leaves the gzip out (a proxy in front compresses anyway); an object is `compress()`'s options. */
  compression?: boolean | CompressOptions;
}

export interface ServeOptions extends AppOptions {
  /** The port to listen on (default 3000). */
  port?: number | string;
  /**
   * The host to bind; unset binds loopback only (`"127.0.0.1"`), `"*"` every
   * interface (node's default: `::` where there is IPv6, else `0.0.0.0`).
   * The Host/Origin guard keeps web pages out, not other programs - on an
   * all-interfaces bind every machine that reaches the port is answered.
   */
  host?: string;
  /**
   * Host names answered besides 127.0.0.1, localhost, [::1] and `host`
   * (comma-separated or a list) - every other Host, and an Origin not on one
   * of them, gets a 403 (`hostGuard()`). `"*"` answers any.
   */
  allowedHosts?: string | string[];
}

/** `compress()`'s options - see compress.d.ts. */
export interface CompressOptions {
  threshold?: number;
  level?: number;
  pages?: number;
}

/** The default of `draftSweepMs`: five minutes. */
export const DRAFT_SWEEP_MS: number;

/**
 * Boot the ABAP runtime once - the SQLite database, the schema, the
 * framework - then call `accelerate()`, which warns once on a runtime older
 * than the package names, install the host's seams (the user exit, the
 * host's draft store, the serializer) and arm the draft sweep. Every call
 * returns the first call's promise, with the first call's options in force.
 * A `serializer` or a `draftStore` it does not take rejects, on every call,
 * and is never the boot: the next call still runs.
 */
export function initialize(options?: InitOptions): Promise<void>;

/**
 * Drop the expired drafts - the store's `cleanup( )` (the rows of the draft
 * table, or whatever a host's `draftStore` does) and the live containers
 * behind them - inside `exclusive()`. What the timer runs; for a host that
 * runs it itself. Resolves with how many containers went and how many are
 * kept - both 0 with `serializer: "xml"`, which keeps none.
 */
export function sweepDrafts(): Promise<{ dropped: number; kept: number }>;

/**
 * Arm the timer that runs `sweepDrafts()` every `intervalMs`, or stop it with
 * 0; without an argument, say what is in force. The timer never keeps the
 * process alive on its own.
 */
export function configureDraftSweep(options?: { intervalMs?: number }): { intervalMs: number };

/**
 * Install a user exit after `initialize()` - for a host whose exit is only
 * known once its own modules have loaded. Takes what `initialize({ exit })`
 * takes and wraps it in the typed reference; without an argument the shipped
 * defaults are installed again. An exit that lacks a method of the interface
 * is refused. Runs inside `exclusive()`, so not from within a request.
 */
export function setExit(exit?: object): Promise<void>;

/**
 * How many hours a draft lives: what the installed user exit answers, within
 * the shipped store's bounds - the number the shipped store's `cleanup( )`
 * deletes by, for a host's own store. Call it where the framework is the
 * caller's: in a method the framework calls, or inside `exclusive()`.
 */
export function draftExpiryHours(): Promise<number>;

/**
 * How many drafts of a chain survive a `prune_chain( )` asked to keep `keep`:
 * 0 for 0 or less, otherwise `keep` within the shipped store's bounds.
 */
export function draftChainWindow(keep: number): number;

/**
 * The exception a draft store raises for a draft that is not there, or is
 * another user's: `throw await draftNotFound()`.
 */
export function draftNotFound(): Promise<object>;

/**
 * Run `fn` once no other request of this process is in the framework, and
 * hold the next one back until it has settled. The framework keeps per-request
 * state in class-data - one roll area per request on an SAP system, one per
 * process here - so the requests queue. `createHandler()` runs every request
 * through it; a host that calls `run()` itself wraps that call in it. A
 * rejection goes to the caller and does not stop the queue.
 */
export function exclusive<T>(fn: () => T | Promise<T>): Promise<T>;

/**
 * Run `fn` without the turn `exclusive()` gave: for I/O a request waits for
 * outside the framework - a host's draft store on a database, a JavaScript
 * app's own query. The framework runs other requests meanwhile; the
 * per-request state of this one (`REQUEST_STATE`, `sy`, ABAP memory) is put
 * aside and back, and `outside()` resolves once the turn is this request's
 * again. Outside `exclusive()`, or while the runtime has a cursor or an update
 * task open, it only runs `fn`. Await it - a timeout belongs into `fn`, not
 * around `outside()`: a request that goes on without waiting has no turn.
 * Several side by side (`Promise.all`) are fine. `fn` must not call into the
 * framework itself:
 * that would run on whichever request holds the turn - it is handed
 * `within(g)`, which runs `g` with the turn and this request's state, and
 * refuses once `outside()` has settled. The runtime's own database
 * connections are not separated - a request with uncommitted writes there must
 * not give its turn away.
 */
export function outside<T>(fn: (within: <U>(g: () => U | Promise<U>) => Promise<U>) => T | Promise<T>): Promise<T>;

/** The statics `outside()` puts aside: [class, attributes, { instance }?] - see srv/turn.mjs. */
export const REQUEST_STATE: ReadonlyArray<readonly [string, readonly string[], { instance: readonly [string, readonly string[]] }?]>;
/** The non-constant statics that are the process's: shared by every request. */
export const PROCESS_STATE: ReadonlyArray<readonly [string, readonly string[]]>;

/** An ATTRIBUTES entry, as attribute( ) makes it. */
export interface AttributeEntry {
  type: () => any;
  visibility: "U" | "O" | "I";
  is_constant: "X" | " ";
  is_class: "X" | " ";
  is_read_only: "X" | " ";
}

/**
 * Make `cls` the ABAP class `name` for the framework - the statics
 * @abaplint/transpiler emits, an entry in `abap.Classes` and the JavaScript
 * name RTTI reads. Refuses to replace a class the runtime has unless
 * `replace`. See srv/interop.mjs.
 */
export function registerClass<C extends Function>(cls: C, options: {
  name: string;
  interfaces?: string[];
  attributes?: Record<string, AttributeEntry>;
  replace?: boolean;
}): C;

/** An attribute of a registered class: `type` makes its initial box. */
export function attribute(type: () => any, options?: {
  visibility?: "public" | "protected" | "private";
  constant?: boolean;
  static?: boolean;
  readOnly?: boolean;
}): AttributeEntry;

/** The JavaScript name of an interface method on an implementing class: `z2ui5_if_app$main`. */
export function methodName(interfaceName: string, method: string): string;

/** A method's parameters, in declaration order. */
export function parameters(className: string, method: string): Array<{
  name: string;
  kind: "importing" | "exporting" | "changing" | "returning";
  optional: boolean;
  type: () => any;
}>;

/**
 * A class or an interface of the runtime by its ABAP name - transpiled, or
 * registered with `registerClass()`, in any letter case. Undefined where
 * there is none.
 */
export function classOf(name: string): (Function & Record<string, any>) | undefined;

/** The names of the runtime's global classes and interfaces, as `classOf()` takes them. */
export function classNames(): string[];

/**
 * What `registerClass()` - or the transpiler - made of a class (or of the
 * class of that name): its ABAP name, the interfaces it implements itself,
 * its superclass and its attributes. Undefined for anything else.
 */
export function classInfo(cls: unknown): {
  name: string;
  interfaces: string[];
  superclass: string | undefined;
  attributes: Record<string, AttributeEntry>;
} | undefined;

/** A reference typed to `interfaceName`, holding `instance`. */
export function objectRef(instance: object, interfaceName: string): any;

/** The boxes the framework's parameters take. */
export const box: {
  string(v?: unknown): any;
  bool(v: unknown): any;
  integer(n: number): any;
  stringTable(list: Iterable<unknown>): any;
  /** An initial `TYPE REF TO data`. */
  dataRef(): any;
};

/** ABAP's IS INITIAL. */
export function isInitial(v: unknown): boolean;

/**
 * ONE request through the shim and nothing around it - no queue, no session,
 * no boot: what `createHandler()` does innermost. For a host that puts its
 * own things around a request (a transaction, its user, its tenant) and so
 * calls `exclusive()` and `withSession()` itself:
 *
 *     await exclusive(() => withSession(req, res, () => run(req, res), { owner }));
 *
 * **Call it inside `exclusive()`**, after `initialize()` has resolved: the
 * request runs on the framework's one set of class-data, and outside the
 * turn it runs in the middle of another request. `req` and `res` are
 * express-shaped, as for `createHandler()` - `method`, `url`, `path`,
 * `headers`, `body` as a Buffer (a request without one gets an empty one);
 * `append()`, `status().send()`. Resolves once the handler has run and the
 * shim has sent the response.
 */
export function run(req: object, res: object, options?: RunOptions): Promise<void>;

/**
 * Run `fn` - one request through the shim, `run()` - in the stateful session
 * the request names (header or cookie `sap-contextid`), and put the id of the
 * stateful session it leaves behind on the response: a header when the
 * request sent `sap-contextid-accept: header`, else an HttpOnly cookie. The
 * framework keeps a stateful app's handler in class-data, one per roll area
 * on an SAP system, one per process here - so the host keeps it per session
 * and swaps it in and out around each request. Call it inside `exclusive()`;
 * `createHandler()` does both. `owner` binds a session to a host's user: a
 * request of another user that names the id runs without it.
 */
export function withSession<T>(req: object, res: object, fn: () => T | Promise<T>, options?: { owner?: string }): Promise<T>;

/**
 * How long an idle stateful session is kept (`ttlMs`, default 30 minutes) and
 * how many are kept at most (`max`, default 1000 - the least recently used
 * goes first). `secure` marks the session cookie `Secure`, for a host behind
 * TLS (default off). Returns the limits in force.
 */
export function configureSessions(limits?: { ttlMs?: number; max?: number; secure?: boolean }): { ttlMs: number; max: number; secure: boolean };

/** The number of stateful sessions the process keeps right now. */
export function sessionCount(): number;

/**
 * The HTTP handler alone, for a server that is not express. It reads an
 * express-shaped request (`method`, `url`, `path`, `headers`, `body` as a
 * Buffer) and response (`append()`, `status().send()`), boots the
 * runtime on the first request when nothing called `initialize()` before,
 * queues the requests (`exclusive()`), keeps the stateful sessions
 * (`withSession()`) and hands each to the shim (`run()`).
 */
export function createHandler(options?: HandlerOptions): Handler;

/**
 * An express app (4 or 5) that serves the framework on every path: `compress()`,
 * the raw body parser and the handler. Mount it under a path of your own app.
 */
export function createApp(options?: AppOptions): Promise<ExpressApp>;

/**
 * Boot the runtime, then listen. Resolves with the server once the framework
 * can answer; rejects on a port that is taken.
 */
export function serve(options?: ServeOptions): Promise<Server>;
