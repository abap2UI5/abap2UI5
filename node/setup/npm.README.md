# @abap2ui5/node-runtime

[abap2UI5](https://github.com/abap2UI5/abap2UI5) in a Node process - no SAP
system involved.

abap2UI5 builds UI5 apps purely in ABAP: a class implementing `z2ui5_if_app`
decides the view and handles every event. This package is that framework
transpiled to JavaScript by [@abaplint/transpiler](https://github.com/abaplint/transpiler)
over [open-abap](https://github.com/open-abap/open-abap), together with an HTTP
handler, an express server and the ABAP sources to transpile your own apps
with - all from one release commit of abap2UI5. The version of this package
is the version of the framework.

```bash
npm install @abap2ui5/node-runtime express
```

```js
import { serve } from "@abap2ui5/node-runtime";

await serve({ port: 3000 });
// http://localhost:3000/?app_start=Z2UI5_CL_UI5_APP_HI_WORLD
```

The browser needs nothing else: the page the framework answers a GET with
carries the whole UI5 frontend, from the same commit as the backend. Only
UI5 itself comes from the CDN.

## What you get

| Export | |
|---|---|
| `serve({ port, host, allowedHosts })` | Boot the framework and listen. Resolves with the `http.Server` once it can answer. `host` unset binds loopback only (`127.0.0.1`); `"*"` binds every interface (node's default: `::` where the system has IPv6, else `0.0.0.0`), and `"0.0.0.0"` / `"::"` exactly that socket. Whatever the bind, it answers only requests addressed to `127.0.0.1`, `localhost`, `[::1]` or `host` itself (when that is a name, not a wildcard) and, when they carry an `Origin`, coming from a page there - anything else gets a 403, so a web page in the user's browser cannot drive the server through DNS rebinding. `allowedHosts` adds names (a container's service name, a LAN address), `"*"` answers any. **The check keeps browsers out, not other programs**: curl or a script sends the `Host` it likes and no `Origin`, so on an all-interfaces bind every machine that reaches the port can drive every app - bind wider only behind a network or a proxy that decides who gets there. Up to 1.151.0 an unset `host` bound every interface; a container that is reached from outside passes `host: "*"` |
| `createApp()` | The express app `serve()` listens with: `compress()`, the raw body parser and the handler on every path. Mount it under a path of your own app, or add middleware in front. `createApp({ compression: false })` leaves out the gzip (a proxy in front compresses anyway) |
| `createHandler()` | The request handler alone, `(req, res) => Promise<void>` - for a server that is not express (see below) |
| `initialize({ exit, draftStore, serializer, draftSweepMs })` | Boot the ABAP runtime without serving: the SQLite database, the schema, the framework, then `accelerate()`, then the host's seams - the user exit (`exit`, yours, or the shipped defaults), the draft store (`draftStore`, yours, or the shipped table) and what a draft row carries (`serializer`: `"live"` or `"xml"`) - and the draft sweep timer (see [Persistence](#persistence)). Once per process; every call returns the first call's promise, with the first call's options in force. `serve()`, `createApp()` and `createHandler()` take the same four options and pass them on |
| `accelerate()` | Installs nothing since `@abaplint/runtime` 2.13.96, which is linear on large tables by itself (see [Performance](#performance)); kept for the hosts that call it, also importable alone as `@abap2ui5/node-runtime/accelerate`. Returns `true` on a runtime from `RUNTIME_VERSION` on, `false` and a warning once on an older one |
| `hostGuard({ host, allowedHosts })` | That Host/Origin check as a middleware, `(req, res, next)` - `serve()` puts it in front; `createApp()` and `createHandler()` leave it to the host that mounts them |
| `compress()` | The gzip middleware `createApp()` puts in front, `(req, res, next)` - for an express app of your own that mounts `createHandler()` (see [Compression](#compression)); also importable alone, as `@abap2ui5/node-runtime/compress` |
| `HOST_API` | `1` - the version of everything in this table, as an integer a host compares (see [Hosting it in another server](#hosting-it-in-another-server)) |
| `run(req, res, { handlerClass })` | One request through the shim and nothing around it - what `createHandler()` does innermost, for a host that puts its own things around a request. Inside `exclusive()` |
| `exclusive(fn)`, `withSession(req, res, fn)` | What `createHandler()` puts around every request: one request in the framework at a time, in its stateful session (see [Stateful sessions](#stateful-sessions)) - for a host that calls `run()` itself |
| `outside(fn)`, `REQUEST_STATE`, `PROCESS_STATE` | Run `fn` - I/O the request waits for outside the framework, such as a draft store on a database - without the turn `exclusive()` gave: other requests run meanwhile, and this one's per-request state is put aside and back (see [A store that waits](#a-store-that-waits)) |
| `registerClass(cls, { name, interfaces, attributes })`, `attribute()`, `methodName()`, `parameters()`, `classOf()`, `classNames()`, `classInfo()`, `objectRef()`, `box`, `isInitial()` | A JavaScript class the framework calls as an ABAP class - a draft store, an exit, an app - and the signatures and boxes it deals in, and the runtime's classes by name, without writing or reading the transpiler's class format by hand (see [JavaScript beside the framework](#javascript-beside-the-framework)) |
| `setExit(exit)` | Install a user exit after `initialize()` - what `initialize({ exit })` does, for a host that only knows its exit once its own modules have loaded |
| `draftExpiryHours()`, `draftChainWindow(keep)`, `draftNotFound()` | What a host's own draft store shares with the shipped one: how long a draft lives (as the user exit answers), how many drafts of a chain `prune_chain( )` keeps, and the exception for a draft that is not there |
| `configureSessions({ ttlMs, max })`, `sessionCount()` | How long an idle stateful session is kept (30 minutes) and how many at most (1000); how many there are |
| `sweepDrafts()`, `configureDraftSweep({ intervalMs })`, `DRAFT_SWEEP_MS` | Drop the expired drafts now (the table's rows and the live containers behind them, inside `exclusive()`); how often the timer does it (five minutes; 0 stops it) |
| `HANDLER_CLASS` | `"ZCL_SICF"`, the `if_http_extension` class every request goes to |

`express` is an optional peer dependency, version 4 (from 4.21) or 5:
only `createApp()` and `serve()` load it, and they take whichever the host
has installed - a project that is on express 4 already (a CAP project, for
one) keeps its single copy.

### In an express app of your own

```js
import express from "express";
import { createApp } from "@abap2ui5/node-runtime";

const app = express();
app.use("/sap/bc/z2ui5", await createApp());
app.listen(3000);
// http://localhost:3000/sap/bc/z2ui5/?app_start=Z2UI5_CL_UI5_APP_HI_WORLD
```

The framework's app answers every method and path below the mount, the
same under express 4 and 5; routes of your own app next to the mount are
untouched.

### On another server

`createHandler()` returns a handler that reads an **express-shaped** request
and response - what open-abap's `express-icf-shim` translates into an ABAP
`if_http_server`: `req.method`, `req.url`, `req.path`, `req.headers`,
`req.body` as a `Buffer` (an empty one when the request has none), and
`res.append(name, value)`, `res.status(code).send(buffer)` - `status()`
returning `res` itself, as express does. Any server that
provides those five members works; express with
`express.raw({ type: () => true })` in front provides them out of the box.

## Hosting it in another server

A server with requests of its own - a transaction, a user, a tenant around
each - does not mount `createHandler()`: it boots the runtime and puts every
request through the framework itself. Everything it needs for that is an
export of this package, and `HOST_API` is their version:

```js
import * as host from "@abap2ui5/node-runtime";   // or the host.mjs of your abap2ui5-transpile output

if (host.HOST_API !== 1) throw new Error(`written for HOST_API 1, found ${host.HOST_API}`);

// once: a draft store of the server's own (see "JavaScript beside the framework")
host.registerClass(MyDraftStore, { name: "ZCL_MY_DRAFT_STORE", interfaces: ["Z2UI5_IF_UI5_DRAFT_STORE"] });
await host.initialize({
  draftStore: await new MyDraftStore().constructor_(),
  draftSweepMs: 0,            // cleanup( ) needs a request here - the server calls sweepDrafts() itself
});

// per request - req and res express-shaped, see "On another server"
await host.exclusive(() =>
  host.withSession(req, res, () => inMyTransaction(() => host.run(req, res)), { owner: user.id }));
```

| | |
|---|---|
| `HOST_API` | An integer, `1`. It is raised only when a documented export changes incompatibly - one removed or renamed, a parameter or a result that means something else, an option refused where it was taken. An export or an option that is added does not raise it; a host asks for those by name. A package without it predates the contract |
| `initialize({ draftStore })` | The server's own draft store: an instance (after its `constructor_()`) of a class implementing `z2ui5_if_ui5_draft_store` - JavaScript, registered with `registerClass()` before `initialize()`, or transpiled. The package wraps it in the typed reference and installs it (`z2ui5_cl_ui5_srv_draft=>set_instance( )`). An object that lacks a method of the interface is refused, by name, before anything is booted |
| `initialize({ serializer })` | What a draft row carries: `"live"`, the id of a container kept in this process, or `"xml"`, the framework's asXML - which a store that outlives the process, or is shared by several, needs. `"xml"` is the default with a `draftStore`, `"live"` without; any other value is refused (see [Persistence](#persistence)) |
| `run(req, res, { handlerClass })` | One request through the shim: the handler runs, the response is sent, the promise resolves. No queue, no session, no boot - **call it inside `exclusive()`**, after `initialize()` has resolved, with `withSession()` around it for stateful apps. `handlerClass` names another `if_http_extension` class of the runtime instead of `ZCL_SICF` |
| `exclusive(fn)`, `outside(fn)`, `withSession(req, res, fn, { owner })` | The turn in the framework, giving it away while the server waits for its own I/O, and the stateful session of the request - bound to `owner`, the server's user |
| `registerClass()`, `attribute()`, `methodName()`, `parameters()`, `objectRef()`, `box`, `isInitial()` | The server's JavaScript classes as ABAP classes |
| `classOf(name)`, `classNames()`, `classInfo(cls)` | A class of the runtime by its ABAP name, the names there are, and what a class is - `{ name, interfaces, superclass, attributes }` - instead of `abap.Classes` and the statics the transpiler emits |
| `setExit(exit)` | The server's user exit, installed after `initialize()`: for a server whose exit is registered by one of its own modules, which need the booted runtime. An instance as `initialize({ exit })` takes it; an object that lacks a method of `z2ui5_if_ui5_exit` is refused. It waits for the turn in the framework - do not call it from within a request |
| `draftExpiryHours()` | How many hours a draft lives - `draft_exp_time_in_hours` as the installed user exit answers it, within the shipped store's bounds. A store's own `cleanup( )` deletes by it, so the rows live as long as the framework resumes them. It asks the framework: call it in a method the framework calls, or inside `exclusive()` |
| `draftChainWindow(keep)` | How many drafts of a chain survive a `prune_chain( )` asked to keep `keep`: 0 for 0 or less, otherwise `keep` within the shipped store's bounds (2 .. 50) |
| `draftNotFound()` | The exception a store raises for a draft that is not there - and, identically, for another user's: `throw await draftNotFound()`. The framework answers it with a fresh app start |

The contract is these exports, as `srv/host.d.ts` declares them. The
transpiled classes below `output/` and the binding in `srv/framework.mjs` are
not part of it: a server that has to import one of them is missing an export
here - say so in an issue.

## Your own apps

The framework alone runs its own apps - `Z2UI5_CL_UI5_APP_HI_WORLD` and the
other classes under abap2UI5's `src/`. The test apps abap2UI5's own browser
tests drive (`ZCL_TST_*`) are not in the package: nothing but the framework
and its handler `ZCL_SICF` can be started by `?app_start=`. Your apps are ABAP
classes too, and they are transpiled **with** the framework: one transpile of
the framework's sources and yours, with one transpiler, into one runtime of
your own. The package carries the framework's sources for exactly that in
`downport/`, and in its `package.json` the versions `output/` was built with:
the transpiler (`abap2ui5.transpiler`) and the commits of open-abap-core
(`abap2ui5.openAbapCore`) and of express-icf-shim (`abap2ui5.expressIcfShim`).

`abap2ui5-transpile`, a bin of this package, does it. With your classes in
`abap/`:

```bash
npm install --save-dev --save-exact @abaplint/transpiler-cli@$(node -p "require('@abap2ui5/node-runtime/package.json').abap2ui5.transpiler")
npx abap2ui5-transpile abap abap2ui5    # abap/*.abap and the framework -> abap2ui5/
```

It checks out open-abap-core and express-icf-shim at the recorded commits -
once, into `node_modules/.cache/abap2ui5-node-runtime/` - writes the
transpile config below, runs the transpiler the package names (the installed
one; through `npx` at that version when the project has none; another
version installed is refused, with the install command that fixes it) and
transpiles into `abap2ui5/` - emptied first, and refused when it holds
anything but an earlier output. `--config abap_transpile.json` runs a config
of your own instead, `--core <dir>` and `--shim <dir>` use checkouts of your
own (also `ABAP2UI5_OPEN_ABAP_CORE`, `ABAP2UI5_EXPRESS_ICF_SHIM`). It takes
about ten seconds - the framework is a thousand objects.

`abap2ui5/` is a complete runtime with the layout of the package's `output/`,
your classes in `project/` next to the framework's, and a `host.mjs`: the
package's exports, running on that output. Import them from there instead of
from the package:

```js
import { serve } from "./abap2ui5/host.mjs";

await serve({ port: 3000 });
// http://localhost:3000/?app_start=ZCL_MY_APP
```

Everything of [What you get](#what-you-get) is there, under the same names
and types. A process runs one output: importing `@abap2ui5/node-runtime`
itself next to `./abap2ui5/host.mjs` is refused with an error before it
would load the package's framework as a second runtime. Your tables, data
elements and the like are created in the SQLite database like the
framework's.

Ship `abap2ui5/`: a deployment has to carry the files you import, so keep it
inside the tree it ships - a CAP project's `cds build`, for one, copies
`srv/` but not a top-level folder (`npx abap2ui5-transpile abap
srv/abap2ui5`, and `import { serve } from "./abap2ui5/host.mjs"` from a module
in `srv/`).

### Your own unit tests

`--unit-tests` has the transpiler write its ABAP Unit runner as well: the
test include of each of your classes (`zcl_my_app.clas.testclasses.abap`,
next to the class) and `abap2ui5/index.mjs`, which runs them - on the SQLite
database, so a `RISK LEVEL DANGEROUS` class that reaches the draft table runs
too:

```bash
npx abap2ui5-transpile abap abap2ui5 --unit-tests
node abap2ui5/index.mjs     # one line per test method, exit code 1 on a failure
```

The package carries the framework's sources without their test classes, so
the runner holds your tests and nothing else. That is the whole of a CI job
for a repository of ABAP classes built on abap2UI5 - an addon, a set of apps
- without a checkout of the framework: `npm ci`, the two lines above.
(`import { transpile } from "@abap2ui5/node-runtime/setup/transpile.mjs"`
takes the same as `unitTests: true`; with `--config`, your config says
`"write_unit_tests": true` itself.)

### By hand

What the command does, step by step - for a build that cannot run it, or to
see what it decides. Use the same transpiler, so your output runs on
the runtime the package pins:

```bash
npm install --save-dev --save-exact @abaplint/transpiler-cli@$(node -p "require('@abap2ui5/node-runtime/package.json').abap2ui5.transpiler")
```

`--save-exact` because transpiler output is tied to its runtime: without it
npm records a caret range, and a later install moves the transpiler away from
the runtime this package pins.

`abap_transpile.json` - the package's own build, with your folder as a second
input:

```json
{
  "input_folder": ["abap", "node_modules/@abap2ui5/node-runtime/downport"],
  "output_folder": "abap2ui5",
  "libs": [
    { "url": "https://github.com/open-abap/open-abap-core", "folder": "/deps/open-abap-core" },
    { "url": "https://github.com/open-abap/express-icf-shim", "folder": "/deps/express-icf-shim" }
  ],
  "write_unit_tests": false,
  "options": {
    "ignoreSyntaxCheck": false, "addFilenames": true, "addCommonJS": true, "unknownTypes": "runtimeError",
    "populateTables": { "reposrc": false },
    "setup": { "filename": "../node_modules/@abap2ui5/node-runtime/setup/setup.mjs", "preFunction": "setup" }
  }
}
```

```bash
# once: the two libraries at the commits output/ was built from
for LIB in open-abap-core:openAbapCore express-icf-shim:expressIcfShim; do
  NAME=${LIB%%:*}; COMMIT=$(node -p "require('@abap2ui5/node-runtime/package.json').abap2ui5.${LIB##*:}")
  git init -q deps/$NAME
  git -C deps/$NAME fetch -q --depth 1 https://github.com/open-abap/$NAME "$COMMIT"
  git -C deps/$NAME checkout -q FETCH_HEAD
done

npx abap_transpile abap_transpile.json      # -> abap2ui5/: the framework, your classes, both libraries
```

Then write `abap2ui5/host.mjs` and its first import `abap2ui5/claim.mjs` the
way the command does - `hostEntry( )` in `@abap2ui5/node-runtime/srv/framework.mjs`
returns both texts (`import { writeEntry } from
"@abap2ui5/node-runtime/setup/transpile.mjs"; writeEntry("abap2ui5")` writes
them).

Both inputs are the transpile's own: your classes and the framework land in
`project/` together and are type-checked against each other
(`ignoreSyntaxCheck` is off), so a method that does not exist on
`z2ui5_if_client` fails there rather than at runtime. `setup.filename` is
relative to the output folder - `init.mjs` imports the database hook by it.
The `url` of a library takes no commit, and without the folder the
transpiler clones it on every run at whatever its HEAD is that day; hence
the checkouts at the commits the package records, so your runtime is built
from the same libraries as the package's.

Until 1.147.0 your classes were transpiled alone, against the framework as a
library, and `abap2ui5-own-apps` (`setup/own-apps.mjs`) pointed their imports
at the package's `output/` - the transpiler writes every library into the
output again, and the copy's second `CX_ROOT` broke every `CATCH`. That bin
is still in the package for the hosts that call it, deprecated: one
transpile of everything needs nothing rewritten.

## Performance

### Large tables

A roundtrip is linear in the size of its model, as it is on an SAP system.
Until `@abaplint/runtime` 2.13.96 it was not: two functions of the runtime the
transpiled framework runs on made a roundtrip with one large table quadratic.
A `LOOP AT ... WHERE` over the primary key of a sorted table scanned every row,
and the JSON serializer runs one per node. `CP` built a regular expression per
call that walked the whole string behind a trailing `*`, and the XML parser
asks one per token of the rest of the draft. Both are fixed upstream
(abaplint/transpiler#1950 and #1933), and this package pins a runtime from
2.13.96 on.

What one table of n rows bound to a `sap.m.Table` costs a roundtrip - the
app fills the rows when it starts and shows them again on every event:

| Rows | Start, runtime 2.13.93 | Start, 2.13.96 | Event, 2.13.93 | Event, 2.13.96 |
|---:|---:|---:|---:|---:|
| 1000 | 1.9 s | 0.9 s | 2.7 s | 1.2 s |
| 2000 | 5.5 s | 1.3 s | 8.8 s | 1.8 s |
| 4000 | 16.7 s | 2.0 s | 29.3 s | 3.1 s |

CPU time of one roundtrip on Node 22, each in a fresh process, measured with
[`node/tests-examples/rowsRoundtrip.bench.mjs`](https://github.com/abap2UI5/abap2UI5/blob/main/node/tests-examples/rowsRoundtrip.bench.mjs)
of abap2UI5. In a CAP project (@cap2ui5/cds-plugin) the event roundtrip of
2000 rows took 22.6 s on the old runtime.

Earlier releases of this package installed fast paths for both functions
themselves, through `accelerate()`. It installs nothing now, and stays
exported for the hosts that call it: it returns `true` on a runtime from
`RUNTIME_VERSION` (2.13.96) on. On an older one - an `overrides` entry in the
host's `package.json`, say - it returns `false` and warns once.

### Node 24

Node 22 is the floor, Node 24 the recommendation. The transpiled framework is
asynchronous through and through - every ABAP method is an async function -
and Node 24 runs it faster: in one run of the benchmark above, the event
roundtrip of 2000 rows took 1.4 s of CPU on Node 24 against 1.8 s on Node 22
(5.9 s against 8.1 s on runtime 2.13.93, the quadratic one). The gap widens behind a host
that runs each request inside an `AsyncLocalStorage` context, as CAP does for
`cds.context`, because before Node 24 such a context costs something on every
promise: inside one (`--als` of the benchmark) the same roundtrip on runtime
2.13.93 took 11.9 s instead of 8.1 s on Node 22, and 5.5 s on Node 24. In
a CAP project the 2000 rows took 22.6 s on Node 22 and 11.0 s with nothing
but `NODE_OPTIONS=--experimental-async-context-frame` (Node 22.7 and later) -
the implementation Node 24 uses by default.

### Restarts

Importing `output/` - about 800 modules - and booting the runtime takes about
a second. `NODE_COMPILE_CACHE=<dir>` (Node 22.1 and later) keeps V8's compiled
code between restarts: with a warm cache the boot took a fifth less CPU here,
and 35 % less in a CAP project. The directory has to outlive the process - a
volume, in a container.

### Compression

On an SAP system the framework asks the ICF to gzip every response, and the
page it answers a GET with - about 360 KB, the whole UI5 frontend embedded -
travels as about 85 KB. The express shim of a Node host has no such switch,
so `createApp()` puts `compress()` in front of the handler: gzip for every
text, JSON or JavaScript body of 1 KB or more, when the request's
`Accept-Encoding` allows it (`q=0` refuses), never for a `HEAD`, a 204 or a
304, nor for a body something else encoded already. Gzip only, because of the
page's `ETag`: the compressed page goes out as `"<tag>-gzip"` - Apache
mod_deflate's form, which the framework reads back - so the next load's
`If-None-Match` is answered with a 304, and the compressed page is kept per
tag instead of being compressed again. A roundtrip's JSON is compressed on
the thread pool, so no request waits on another's compression.

In an express app of your own that mounts `createHandler()`:

```js
import express from "express";
import { compress, createHandler } from "@abap2ui5/node-runtime";

const handle = createHandler();
const app = express();
app.use("/sap/bc/z2ui5", compress(), express.raw({ type: () => true, limit: "10mb" }),
  (req, res, next) => { handle(req, res).catch(next); });
```

## Stateful sessions

An app that calls `client->set_session_stateful( )` stays in memory between
its requests. On an SAP system the ICF gives the browser a session
(`sap-contextid`) with a roll area of its own; in this package the host is
that session layer: it keeps the app's handler under a session id it issues -
in the `sap-contextid` response header when the request sends
`sap-contextid-accept: header` (the UI5 frontend does), else as an HttpOnly
cookie - and puts it back only for requests that name that id. Every other
request runs without it. `set_session_stateful( abap_false )`, the frontend's
terminate ping and 30 idle minutes end a session (`configureSessions()`).
Sessions live in the process: a restart, or a second process behind a load
balancer without sticky routing, loses them - a stateful app skips the draft
save, so its draft id names nothing afterwards. A host with users of its own
passes `withSession(req, res, fn, { owner })`, so a session only ever answers
the user it belongs to.

## Persistence

The framework keeps the state of every app between roundtrips in a draft
table. In this package that table lives in an **in-memory SQLite database**
(`setup/setup.mjs`): a restart forgets every session, and two processes share
nothing. That is right for a dev server, a demo or a test, and a limit for
anything else. abap2UI5 offers a seam for a store of your own -
`z2ui5_if_ui5_draft_store` - and `initialize({ draftStore })` installs yours:
an instance of a class you implement in ABAP and transpile like an app, or in
JavaScript (see [JavaScript beside the framework](#javascript-beside-the-framework)).
[cap2UI5](https://github.com/cap2UI5/cap2UI5) does exactly that for CAP: its
drafts are a CDS entity.

**The draft row carries an id, not the app's state.** On an SAP system the
state goes into the row as asXML (`CALL TRANSFORMATION id`), which this
runtime reproduces by walking the whole object graph with RTTI - to save and
to load, on every click, the most expensive thing in a roundtrip here. In a
process the object is still there on the next request, so `initialize()`
installs `zcl_serializer_live` (`output/project/`, through the framework's
seam `z2ui5_if_ui5_serializer`): the container stays live in the process
behind the id the row carries, next to the asXML it is still written to, and
the next roundtrip gets the live object instead of a parse. A draft lives as
long as the process, which the in-memory table already decided. It is still
a snapshot: a retry of a lost response, a browser Back/Forward or a bookmark
into an earlier roundtrip continues from the state that id named - the
second load of an id is the asXML parse a system does. A store of your own
that outlives the process (cap2UI5's entity) pairs with the shipped asXML
serializer instead - `serializer: "xml"`, which `initialize()` takes by
itself when it is given a `draftStore`; `serializer: "live"` next to a
`draftStore` keeps the ids, for a store that lives no longer than the
process either.

**Expired drafts are swept on a timer.** The framework sweeps the table only
when an app cold-starts; a server nobody restarts, with apps that never
cold-start again, grew without bound - and nothing in the framework sweeps
the live containers. So `initialize()` arms a timer (`draftSweepMs`, five
minutes; `0`/`false` leaves it off) that runs `sweepDrafts()` - the store's
`cleanup( )` and the serializer's `sweep( )`, both below the draft expiry the
user exit answers (`draft_exp_time_in_hours`, 4 by default), inside
`exclusive()`. The timer never keeps the process alive on its own; a host
that schedules its own maintenance calls `sweepDrafts()` itself - so does one
whose `draftStore` needs a request around its `cleanup( )` (a tenant, a
transaction), with `draftSweepMs: 0`: the timer calls it outside any. With
`serializer: "xml"` there are no live containers, and the sweep is the
store's `cleanup( )` alone.

### A store that waits

A store on a real database waits for it, and the request waiting holds the
framework - one request at a time - for as long. A store written in
JavaScript (as cap2UI5's is) runs its I/O in `outside()`:

```js
import { outside } from "@abap2ui5/node-runtime";

async z2ui5_if_ui5_draft_store$read_draft(INPUT) {
  const row = await outside(() => db.query("SELECT ...", [INPUT.id.get()]));
  // back in the framework: build the result
}
```

`outside()` puts the request's per-request state aside - the statics listed
in `REQUEST_STATE` (the exit's request context, the draft buffer, the shim's
request and response), `sy` and the ABAP memory - lets the next request run
from the state between requests, and puts it back once the turn is this
request's again. Every other non-constant static is on `PROCESS_STATE`, and
the package's tests fail on one that is on neither list. Two limits: `fn`
must not call into the framework itself (it would run on whichever request
holds the turn) - it is handed `within(g)`, which runs `g` with the turn and
this request's state - and the runtime's own database connections are one transaction
each for the process - a request with uncommitted writes there must not give
its turn away. With a cursor or an update task open, `outside()` keeps the
turn and only runs `fn`. And await it: several side by side (`Promise.all`)
are fine, but a timeout belongs into `fn`, not around `outside()` - a request
that goes on without waiting has no turn.

### JavaScript beside the framework

A class the framework calls - a draft store, a user exit, an app - can be
JavaScript, if it looks like one the transpiler emitted: the statics
`INTERNAL_NAME`, `IMPLEMENTED_INTERFACES`, `ATTRIBUTES`, `METHODS`, an entry
in `abap.Classes`, `~` spelled `$` in its method names. That format is the
transpiler's, not a published contract; `registerClass()` and its neighbours
write and read it, and the package's tests hold them against classes the
transpiler produced, so a change to it fails here and not in your host:

```js
import { initialize, registerClass, attribute, methodName, parameters, objectRef, box } from "@abap2ui5/node-runtime";

class MyStore {
  async constructor_() { return this; }
  async [methodName("z2ui5_if_ui5_draft_store", "read_draft")](INPUT) { /* ... */ }
  // ... and the other eight methods of the interface
}
registerClass(MyStore, { name: "ZCL_MY_STORE", interfaces: ["Z2UI5_IF_UI5_DRAFT_STORE"] });
await initialize({ draftStore: await new MyStore().constructor_() });
// what a method answers: the box of its returning parameter
const result = parameters("Z2UI5_IF_UI5_DRAFT_STORE", "READ_DRAFT").find((p) => p.kind === "returning").type();
// a reference typed to an interface, for a framework parameter that takes one
const ref = objectRef(new MyStore(), "Z2UI5_IF_UI5_DRAFT_STORE");
```

`registerClass()` works before `initialize()`: importing the package loads
the framework's classes, the boot only runs them.

`registerClass()` refuses a name the runtime has already - a framework class
replaced by accident changes what every request runs - unless `replace: true`.

## The user exit

On an SAP system the framework finds the installed user exit (the class
implementing `z2ui5_if_ui5_exit`: theme, CSP, draft expiry, CSRF) in the
class repository. This runtime has none - the lookup raises, and a raised
lookup is deliberately asked again on the next request, so every request
paid it three times over. `initialize()` installs the exit once instead,
through `z2ui5_cl_ui5_user_exit=>set_instance( )`: the shipped defaults, or
yours - `initialize({ exit })` with an instance of your transpiled exit
class, called through the shipped exit the way a customer exit is on a
system (the defaults seeded first, your class overriding what it wants):

```js
import { initialize, serve } from "./abap2ui5/host.mjs";
import { zcl_my_exit } from "./abap2ui5/project/zcl_my_exit.clas.mjs";

await initialize({ exit: await new zcl_my_exit().constructor_() });
await serve({ port: 3000 });
```

The class is one of [your own apps](#your-own-apps): `INTERFACES
z2ui5_if_ui5_exit`, transpiled with the framework like any other.

## What is inside

| Path | |
|---|---|
| `srv/host.mjs` | The entry point - everything above: `srv/hostcore.mjs`, bound to `output/` |
| `srv/hostcore.mjs`, `srv/framework.mjs`, `srv/claim.mjs` | What the entry point exports, the binding to a transpiled output, and the entry point's claim on the process - the `host.mjs` that `abap2ui5-transpile` writes binds the same exports to your output |
| `srv/accelerate.mjs` | `accelerate()` alone (`@abap2ui5/node-runtime/accelerate`) - it installs nothing and imports nothing from `output/` |
| `srv/compress.mjs` | `compress()` alone (`@abap2ui5/node-runtime/compress`) - `node:zlib` and nothing else |
| `output/` | The transpiled framework: `init.mjs` boots the runtime, one `.mjs` per ABAP object in a folder per origin - `project/` the framework, the ICF handler `zcl_sicf` and the live-container serializer `zcl_serializer_live`, `open-abap-core/` the ABAP standard library, `express-icf-shim/` the ICF layer (the layout of `@abaplint/transpiler-cli` 2.14; up to 1.146.0 every module sat directly in `output/`). The UI5 frontend is in here too, as the constants the GET page is built from. Not in the package: the framework's own unit tests (`*.testclasses.mjs` and their runners) and the source maps - nothing a host loads, a third of the tarball |
| `setup/setup.mjs` | The database hook `init.mjs` imports - SQLite, schema, initial data |
| `setup/transpile.mjs` | The bin `abap2ui5-transpile` - the whole of [Your own apps](#your-own-apps) in one command: the transpiler at the recorded version, open-abap-core and express-icf-shim at the recorded commits, the framework and your classes in one transpile, the output's `host.mjs`; `--unit-tests` adds the ABAP Unit runner for your test classes |
| `setup/own-apps.mjs` | The bin `abap2ui5-own-apps`, deprecated - the way your classes were loaded on the package's `output/` until 1.147.0 (see [Your own apps](#your-own-apps)) |
| `srv/*.d.ts` | TypeScript declarations for the three entry points - `types` in `package.json` and on every export, nothing to install |
| `downport/` | The framework's ABAP, downported to 7.02 - what the transpile read, and what your own apps are transpiled with (without its local test classes) |

The shape of `output/` - the class constructors, the static `ATTRIBUTES` and
`METHODS` maps, `~` becoming `$` - is the transpiler's, not abap2UI5's. What
this package promises is the entry point above - numbered by `HOST_API`, see
[Hosting it in another server](#hosting-it-in-another-server) - and that
`init.mjs` boots; code that reaches into `output/` couples to
`@abaplint/transpiler` and should say so in a test of its own.

## Versions

- The package version is the framework version (`z2ui5_if_app=>version`).
- `@abaplint/runtime` and `@abaplint/database-sqlite` are pinned to the exact
  versions the transpile ran with. Transpiler output is tied to its runtime.
- Node 22 or later; Node 24 recommended (see [Node 24](#node-24)).

## Related

- [`backend-<version>.tar.gz`](https://github.com/abap2UI5/abap2UI5/releases) on every
  release - the same transpile with the pinned library checkouts, for a tool
  that downloads and builds against it (what [abap2UI5/mcp-server](https://github.com/abap2UI5/mcp-server) does)
- [Documentation](https://abap2ui5.github.io/docs/)

## License

MIT
