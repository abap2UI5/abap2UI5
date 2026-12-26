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
  /** How often the expired drafts are swept (default `DRAFT_SWEEP_MS`, five minutes); 0 or `false` leaves the timer off. */
  draftSweepMs?: number | false;
}

export interface HandlerOptions extends InitOptions {
  /** Another `if_http_extension` class, transpiled into the same runtime, instead of `ZCL_SICF`. */
  handlerClass?: string;
}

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
 * than the package names, install the host's seams (the user exit and the
 * live-container serializer) and arm the draft sweep. Every call returns the
 * first call's promise, with the first call's options in force.
 */
export function initialize(options?: InitOptions): Promise<void>;

/**
 * Drop the expired drafts - the rows of the draft table and the live
 * containers behind them - inside `exclusive()`. What the timer runs; for a
 * host that runs it itself. Resolves with how many containers went and how
 * many are kept.
 */
export function sweepDrafts(): Promise<{ dropped: number; kept: number }>;

/**
 * Arm the timer that runs `sweepDrafts()` every `intervalMs`, or stop it with
 * 0; without an argument, say what is in force. The timer never keeps the
 * process alive on its own.
 */
export function configureDraftSweep(options?: { intervalMs?: number }): { intervalMs: number };

/**
 * Run `fn` once no other request of this process is in the framework, and
 * hold the next one back until it has settled. The framework keeps per-request
 * state in class-data - one roll area per request on an SAP system, one per
 * process here - so the requests queue. `createHandler()` runs every request
 * through it; a host that calls `cl_express_icf_shim.run()` itself wraps that
 * call in it. A rejection goes to the caller and does not stop the queue.
 */
export function exclusive<T>(fn: () => T | Promise<T>): Promise<T>;

/**
 * Run `fn` without the turn `exclusive()` gave: for I/O a request waits for
 * outside the framework - a host's draft store on a database, a JavaScript
 * app's own query. The framework runs other requests meanwhile; the
 * per-request state of this one (`REQUEST_STATE`, `sy`, ABAP memory) is put
 * aside and back, and `outside()` resolves once the turn is this request's
 * again. Outside `exclusive()`, or while the runtime has a cursor or an update
 * task open, it only runs `fn`. `fn` must not call into the framework itself:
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

/** A reference typed to `interfaceName`, holding `instance`. */
export function objectRef(instance: object, interfaceName: string): any;

/** The boxes the framework's parameters take. */
export const box: {
  string(v?: unknown): any;
  bool(v: unknown): any;
  integer(n: number): any;
  stringTable(list: Iterable<unknown>): any;
};

/** ABAP's IS INITIAL. */
export function isInitial(v: unknown): boolean;

/**
 * Run `fn` - one request through the shim - in the stateful session the
 * request names (header or cookie `sap-contextid`), and put the id of the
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
 * queues the requests (`exclusive()`) and keeps the stateful sessions
 * (`withSession()`).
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
