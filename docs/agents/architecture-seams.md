# Architecture seams — the draft store, the serializer, the roundtrip monitor, the codepage fallback, the launchpad hash, the utility copies

> Extracted from `AGENTS.md`, which points here. The sections below are
> the places where the framework deliberately lets something be swapped,
> watched or degraded: the draft store and the serializer are interfaces a
> host that is not an SAP system implements, the roundtrip monitor is the
> one an installation implements to log what its apps do, and the codepage
> fallback is the one utility failure a view render survives. AGENTS.md keeps the one-paragraph statement
> of each seam and the pointer; the contracts themselves live on the
> interfaces (`z2ui5_if_ui5_draft_store`, `z2ui5_if_ui5_serializer`) and the
> degradation at its two code sites. Every fact below was in AGENTS.md
> unchanged.

## Session persistence — the store is swappable

**The store is swappable (`z2ui5_if_ui5_draft_store`).** The draft service's nine
methods are an interface, `z2ui5_cl_ui5_srv_draft` is its shipped implementation, and
every caller goes through `z2ui5_cl_ui5_srv_draft=>get_instance( )`. On a system
nothing changes: without `set_instance( )` that call answers a fresh
`NEW z2ui5_cl_ui5_srv_draft( )` per call, which is literally what each call site
did before, so `Z2UI5_T_01` and all twelve of its SQL statements are still what
runs.

The seam exists for the runtimes that are not an SAP system. `node/srv/express.mjs`
already serves this framework through the transpiler over open-abap, and
`node/setup/setup.mjs` only gets away with it by recreating the draft table in
SQLite. A host with persistence of its own — a CAP service with a CDS entity, a
Node process with a document store — previously had to fork the class to use it;
now it implements the interface and calls `set_instance( )` at startup. Tests can
do the same. A host of `@abap2ui5/node-runtime` does not call it by hand: it
hands the store to `initialize({ draftStore })` (`node/srv/hostcore.mjs`), which
wraps the instance in the typed reference and installs it - the class may be
JavaScript (`registerClass( )`) or transpiled (`node/tests/hostApi.spec.js`).

What an implementation must keep is written on the interface, because it was
never written down anywhere before: a draft belongs to the user that created it,
and `read_draft( )`, `read_info( )` and `check_exists( )` answer "not found" for
anybody else **identically**, so a caller cannot tell a foreign draft from a
missing one. `count_entries( )` is owner-scoped for the same reason;
`count_entries_total( )` deliberately is not, because it reports the size of the
store itself. "Not found" is raised as `NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND`
(an implementation keeps that text): the HTTP handler answers a request that
meets it with a 410 and a fixed body (`_error_response`), which the frontend shows
as "session expired - restart" instead of the error dump.

Note there are no `ALIASES` on the class — `no_aliases` is an error here, and
none are needed: an interface reference takes the plain method names. A caller
holding a concrete `z2ui5_cl_ui5_srv_draft` would have to qualify, which is the
second reason everything goes through `get_instance( )`.

## Fewer drafts - the unchanged tick and the pruned chain

Every roundtrip used to write a draft, and only `cleanup( )` removed them, by
age (`draft_exp_time_in_hours`). A screen that polls with `START_TIMER` every
two seconds wrote 1,800 rows of its whole state per hour and user. Two
changes, independent of each other:

**An unchanged tick answers with the draft it continued**
(`z2ui5_cl_ui5_handler=>main_end_reuse`). The frontend marks the request of a
START_TIMER tick (`S_FRONT.TIMER: true`, `core/actions/ViewOps.js` through
`View1.eB`). When `main( )` left the app so that the container, serialized
under the ids of the loaded draft, is that draft byte for byte
(`z2ui5_cl_ui5_app_cont=>db_check_unchanged`), the response names the loaded
id and no row is written; `touch( )` renews the row's time at most every five
minutes, so a poll that finds nothing new for longer than the expiry keeps its
draft. Restricted to ticks on purpose: the protocol has every 2xx response name
an id other than the one its request continued (abap2UI5/protocol,
`spec/sessions.md` "Draft ids", check `session.new-id`, decided in revision 0.3
so that a frontend sees whether an event changed anything), and for a click
that stays so. The tick is the one roundtrip the user did not ask for and the
one that repeats without end; for it the reuse is safe because a draft is a
snapshot - the retry of a lost response, Back/Forward under KEEP routing and an
app state link all continue an id that still names the state it named. The
protocol states it as the one exception to `session.new-id` since revision 0.7
(`spec/sessions.md`; the `TIMER` key in `spec/request.md` "The timer tick"). Not
reused: a sticky app (it writes no draft per roundtrip anyway), a roundtrip
with a hop, a host serializer (`set_serializer( )` - the Node host's answers a
fresh id per call, so the compare could never succeed), and a tick whose
`main( )` called `app_state_get_href( )` - the link's id is put on the app's
keep list, which makes the state differ, so the draft the link names is
written. The id `get( )-s_draft-id` shows during an unchanged tick is minted
and never written; a link is made with `app_state_get_href( )`.

**The chain is pruned - by default to 2** (`draft_keep_per_chain` in
`z2ui5_if_ui5_exit=>ty_s_http_config_post`, seeded with 2 by
`z2ui5_cl_ui5_user_exit` before the exit runs; 0 switches it off). With N > 0 every
`db_save( )` asks the store to `prune_chain( )`: the draft just saved is depth
1 of its `id_prev` chain, N of them survive, and the one at depth N + 1 is
deleted - one per save, N - 1 keyed reads, whatever the length of the chain.
**The minimum is 2** (`z2ui5_cl_ui5_srv_draft=>c_min_keep_per_chain`; 1 is
raised to it, more than 50 cut to 50): the frontend may continue the draft
before the newest one - the retry of a request whose response was lost, a
request a newer one superseded after the backend had processed it, the error
overlay's retry - and after the newest save that one is depth 2. Nothing older
is reached through the chain; everything that does reach an older draft is
protected and ends the walk:

| Draft | Why it survives |
|---|---|
| the caller on the app stack (`id_prev_app_stack`) and the app a hop came from (`id_prev_app`) of the draft being saved | in the store's stop list; the first draft after a hop has the caller's hop draft as `id_prev` too, so the walk never crosses into another app |
| any draft another draft of the user names as `id_prev_app` / `id_prev_app_stack` | checked before the delete (one SELECT on the two unindexed columns - the cost of having no new column; the table it reads is the one pruning keeps small) |
| the draft an app state link names (`app_state_get_href( )`) and the draft a route or app state restore started from | `z2ui5_cl_ui5_app_cont=>mt_draft_keep`, serialized with the app (last 50) and passed as `t_protect` |
| every draft of an app whose app state is active (`app_state_set_active` - KEEP routing plus this flag, `mv_app_state_active`) | not pruned at all: its URL names every draft, and any of them can be bookmarked |

KEEP routing needs no rule of its own: within an app the router replaces its
history entry with the newest draft (depth 1), the caller's entry is repointed
at the hop draft (protected above), and a route restore starts a new chain
whose `id_prev` is the restored draft (protected above). After a leave the
caller resumes under its hop id, whose `id_prev` is then the called app's last
draft - the stop list ends the walk there, so the Forward entry of the called
app keeps its draft. What pruning leaves behind (the drafts before a hop, a
draft skipped because it was protected) expires by age as before.

## App state serialization (`z2ui5_if_ui5_serializer`)

The state that goes into the draft is the whole `z2ui5_cl_ui5_app_cont` — the
app instance, `mt_attri`, the draft ids — turned into a string by
`all_xml_stringify( )` and rebuilt by `all_xml_parse( )`. Both now delegate to
`z2ui5_cl_ui5_app_cont=>get_serializer( )`.

The shipped implementation, `z2ui5_cl_ui5_serializer`, is the mechanism
that has always run here: `main_attri_db_save_srtti( )` detaches the data
references, `CALL TRANSFORMATION id` writes the asXML over the stored rows
(below), `main_attri_reattach( )` gives the live instance its
references back, and the one retry rebuilds the rows from the instance as it is
now before giving up with `APP_SERIALIZATION_ERROR`. Without `set_serializer( )`
`get_serializer( )` answers a fresh one per call, so a system behaves
identically.

**The draft stores a lean copy of `mt_attri`, the live container keeps all of
it** (since 2026-11-24). Most rows of the attribute table are a cache of the
binding search - one per component of every public structure the dissolve
walked - and only the bound rows are read by the model. `stringify( )` writes
the rows `z2ui5_cl_ui5_srv_model_db=>main_attri_db_rows( )` answers in place of
the table and hands the container its own table back afterwards (also when the
transformation fails), so a sticky session goes on with every row. Left out are
leaves only: elementary rows that are not bound, carry no alias (`name_ref`)
and sit below no data reference. Tables,
structures, references and their parent chains stay - the alias pass clears
the `name_ref` of a row whose owner row is missing, and the alias would come
back as a copy. A `_bind( )` of a left-out attribute after the load misses,
and `main_attri_refresh( )` rebuilds the table once (as a binding of an
attribute behind a new reference always did). The type descriptor
(`o_typedescr`) is never stored: `dissolve_run( )` resolves it again from the
attribute where it needs one, and the search compares the `type_name` text.
For an app shaped like a large warehouse app (436 rows, 21 bound) the draft
carries 38 rows: 2.40 MB became 2.18 MB in the transpiled runtime, the
`mt_attri` part 279 KB became 58 KB. A host's own serializer keeps the shape
it chooses; the contract is the bound rows, not the whole table.

Why the seam is here rather than anywhere else: this is the **one** part of the
framework that is ABAP's type system rather than ABAP code. `CALL TRANSFORMATION
id` walks type descriptors, and S-RTTI serializes a descriptor so
`CREATE DATA … TYPE HANDLE` can rebuild it on the other side. Neither has a
counterpart in a JavaScript runtime — a JS object carries no static type to
describe — so a host running this framework through the transpiler (which
`node/srv/express.mjs` already does) cannot reproduce it and has to persist its
own shape instead. Everything else in the engine transfers; this did not, and
it was wired straight into the container.

Both ends of the interface are `REF TO object`, not `REF TO
z2ui5_cl_ui5_app_cont`: an interface here may not reference a class
(`intf_referencing_clas`, an error) and naming it would close a cycle, since
the container is what calls the interface. `z2ui5_cl_ui5_serializer`
narrows once, in `narrow( )`. Note the typed local in its `parse( )` — the
transformation rebuilds the object from the class named in the asXML and needs
a concretely typed target, so a `REF TO object` there would give it nothing to
build into.

What an implementation has to keep is a round trip, not a format:
`parse( stringify( container ) )` must answer a container the framework can go
on with. The string in between is the implementation's business.

**The Node host installs one** (`node/srv/zcl_serializer_live.clas.abap`,
from `host.mjs`'s `initialize()`, packed into `@abap2ui5/node-runtime` next to
`zcl_sicf`). In a process the roll area never ends, so the string is an id
and the container stays live in a class-wide table behind it, next to the
asXML the shipped serializer writes - no RTTI walk of the object graph to
load. The draft row in `Z2UI5_T_01` carries the id, so a draft lives as long
as the process, which the in-memory SQLite of that host had already decided.
A draft is still a snapshot (abap2UI5/protocol, `spec/sessions.md`, "Drafts
are snapshots"): the live object answers an id only the first time it is
asked for, only while the container was not saved again, and never for a
stateful app, whose object stays with its session; every other parse of the
id - the retry of a lost response, a Back/Forward or a bookmark into an
earlier roundtrip - builds the container from the asXML, so it continues
from the state the id named. A roundtrip costs one asXML stringify
instead of a stringify and a parse; the id chain (`id_prev`, `id_prev_app`)
is kept as before. An id the table no longer holds - swept,
or written by an earlier process - answers
`NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND`, the store's own error for a
missing row, so the handler treats both alike. The table is swept by
`zcl_serializer_live=>sweep( )` with the expiry the exit answers
(`draft_exp_time_in_hours`, the rule `cleanup( )` applies to `Z2UI5_T_01`),
which the host runs together with `cleanup( )` on a timer (`host.mjs`,
"DRAFT SWEEP") - the per-cold-start sweep stays what it is on a system
(`docs/agents/decisions.md`), and the timer is the host's, not the
framework's. On an SAP system nothing changes. **A host with a draft store that
outlives the process gets none installed:** an id names nothing after a
restart, so `initialize({ draftStore })` defaults `serializer` to `"xml"` - the
shipped serializer, whose asXML the store keeps - and installs
`zcl_serializer_live` only for `serializer: "live"` (the default without a
store).

## The roundtrip monitor (`z2ui5_if_ui5_monitor`)

The one seam in the **released** API (`src/02`), because the party that
implements it is an installation or an addon (abap2UI5-addons/admin-cockpit),
not a host runtime. `z2ui5_cl_ui5_srv_monitor=>get_monitor( )` finds the
implementation exactly the way `z2ui5_cl_ui5_user_exit` finds the exit — the
classes implementing the interface, sorted by name, the first one wins, the
answer latched per roll area (so a stateless request pays one repository read
and a sticky session one in total) — and `set_monitor( )` installs one without
the lookup, for a host without a class repository and for tests.

`z2ui5_cl_ui5_handler=>main` asks for it first and calls it once at the very
end: on success after the response is built and the draft saved, on failure
inside its CATCH block with the exception it is about to raise — the same
object `z2ui5_cl_ui5_http_handler=>_main` renders into the 500 body, so the
error id `get_text_full` stamps on it is the one the user sees. Where each
field comes from:

| Field | Source |
|---|---|
| `app` | the class the response names (`ms_response-s_front-app`); on failure the class of the app that was running — empty before one was resolved |
| `event`, `draft_id_prev`, `check_start` | the request's `S_FRONT` (`EVENT`, `ID`, no `ID`), only once THIS body was parsed, capped like the error context |
| `draft_id` | the id the response carries; empty on failure |
| `uname`, `check_sticky` | `sy-uname`; the app container's `mv_check_sticky` |
| `timestampl`, `ms_*` | `GET TIME STAMP` at the start of `main( )`, after `main_begin( )` and around `main_end( )`; the phase a failure ends is closed at the failure, a phase never reached stays 0 |
| `bytes_*` | `strlen` of the request body, of the response JSON and of the model it carries (0 for no model and on failure — the 500 body is built later, above the engine) |
| `body_request`, `body_response` | the request body as `main( )` received it and the response JSON it answers with — shared strings, no copy; `body_response` is empty on failure. They exist so a recorder (the admin cockpit's) needs no line in the installation's HTTP handler, which the shipped node's handler could not carry |
| `ms_client_prev` | `S_FRONT.MS_CLIENT_PREV`, the previous roundtrip as `core/Server.js` measured it (POST to parsed response); 0 when absent or unreadable |
| `check_error`, `error_text`, `error_class` | the exception: `z2ui5_cx_ui5_util_error=>get_text_full( )` and the class of the innermost `previous` |

Four decisions, each written at its code site as well:

- **It is off until the installation switches it on.** `get_monitor( )` asks
  the user exit first (`check_monitor_active` in `set_config_http_post`,
  nothing seeds it) and without the switch does not even look the class up;
  `set_monitor( )` is the host's own choice and is not asked. The reason is
  what fail-open cannot cover: a syntax error in the monitor or in any class it
  uses is the runtime error `SYNTAX_ERROR`, a short dump no `CATCH` stops. A
  half-activated pull of abap2UI5-addons/admin-cockpit (2026-10-06) answered
  every abap2UI5 request with *"Syntax error in program
  Z2UI5_CL_COCKPIT_SETUP"* while nothing had switched the cockpit on. Only
  code that is never called cannot break the framework. The switch is read on
  every call, so turning it off takes effect on the next roundtrip.
- **It fails open, where the exit fails closed.** The exit is a hardening
  control, and an exit class that cannot be built must not leave every request
  on the defaults unnoticed. A monitor only watches; failing closed would turn
  a broken log class into a broken app for every user. A lookup that raises, a
  class that cannot be instantiated and a call that raises are all ignored,
  and only an answer that came back is latched.
- **The clock is `GET TIME STAMP` plus arithmetic**
  (`z2ui5_cl_ui5_util_context=>time_diff_milliseconds`), not
  `cl_abap_tstmp=>subtract` and not `GET RUN TIME`: the first answers whole
  seconds in open-abap, the second counts from the previous call rather than
  the first there, so neither means the same in the transpiled runtime as on a
  system.
- **The LUW is clean when the monitor runs, unless the app is sticky.** On
  success the draft save has committed; on failure the CATCH in `main( )`
  rolls back before the monitor is notified — the rollback that follows the
  app's `main( )` in `main_process` never ran — so a monitor's `COMMIT WORK`
  commits only its own entry. That rollback happens with or without a
  monitor installed (since 2026-10-22; before, only with one, and the
  implicit commit at the end of the ICF dialog step persisted what the app
  had written before it raised). Never for a sticky app: on the error path
  the framework does not touch its LUW, and on the success path it commits
  it only where it writes the draft — see "The draft of a sticky app" in
  `decisions.md`; the interface tells the implementation not to commit then.

Not monitored: the page request (GET), HEAD, and a POST the CSRF gate
rejects — none of them runs an app.

## A missing codepage class must not take down the view

`conv_get_string_by_xstring( )` / `conv_get_xstring_by_string( )` try
`CL_ABAP_CONV_CODEPAGE` and fall back to `CL_ABAP_CONV_IN_CE` / `_OUT_CE`,
both through dynamic `CALL METHOD` because neither is available on every
release. Since 2026-09 **the fallback has its own `TRY`**: it used to be the
body of the first `CATCH`, so when it failed too a raw
`CX_SY_DYN_CALL_ILLEGAL_CLASS` left a utility method under a name no caller
handles. Now both failures chain into `UNSUPPORTED_CODEPAGE_API`, a
`z2ui5_cx_ui5_util_error` like everything else here.

That matters because of who calls it. `c_escape_xml( )` (the attribute escaper
of `z2ui5_cl_ui5_view_builder`, moved into the context class) builds its
control-character set through this method, lazily, on the first escape of the
process — so on a release with neither class, or in any runtime where a dynamic
`CALL METHOD` resolves nothing, **every view render died**. The escaper now
catches `z2ui5_cx_ui5_util_error` and degrades: the set
stays empty, the `CA` scan matches no control character, and `&`, `<`, `>`,
`"`, newline, CR and tab are escaped exactly as before. Dropping those 29 exotic
bytes repairs legacy long texts; it is not a correctness requirement of the
view, so losing it must not cost the render.

## The exit interface (`z2ui5_if_ui5_exit`)

**Exit Pattern:** `z2ui5_if_ui5_exit` (the public extension point) implemented by `z2ui5_cl_ui5_user_exit` for custom themes, CSP headers, etc. **A host installs the exit without the lookup:** `z2ui5_cl_ui5_user_exit=>set_instance( )` takes the shipped exit (the defaults, latched as "no exit installed") or any other implementation of `z2ui5_if_ui5_exit`, which is then called through the shipped exit exactly as a customer exit the lookup found - the defaults seeded first - and named by `get_user_exit_class( )`; an unbound reference restores the lookup. It exists because the lookup is a repository read that RAISES in a runtime without a class repository, and a raised lookup is deliberately not latched (a transient repository error on a system must not leave a sticky session on the shipped defaults for good) - so the transpiled runtime paid the RTTI walk and the dynamic call on every `get_instance( )`, three times per POST. `node/srv/host.mjs` calls it from `initialize()`; the no-latch contract for a system is untouched. **One interface, one lookup:** until 2026-11-17 the superseded name `z2ui5_if_exit` was honoured next to it - a second repository lookup when the current one named nothing, a second class-data reference and a second dispatch branch in `z2ui5_cl_ui5_user_exit`. The interface is deleted and all three with it (maintainer decision, `docs/agents/decisions.md`): an exit class written against the old name no longer compiles until it implements `z2ui5_if_ui5_exit`, which carries the same two methods and types. A class the lookup names that does not implement the interface fails closed in `exit_instantiate( )` like any other class that cannot be used.

## Inside the Fiori Launchpad - who owns the hash

`AGENTS.md` keeps the prohibition (two places know the split, no third one);
the parts of it worth knowing when you work there:

- The POST body may arrive without its `{ "value": … }` envelope;
  `z2ui5_cl_ui5_handler=>request_parse_body` handles both.
- The shell owns the front of the URL hash. `bundle/webapp/core/Router.js`
  (`splitHash()`) splits it in the browser, `z2ui5_cl_ui5_handler`
  (`hash_get_shell_part`) for the links it composes.
- What a hash asks an app start to restore is read by the router alone and
  travels parsed, as `S_FRONT.ROUTE` (`Router.startRoute`) - the backend never
  parses a route out of `S_FRONT.HASH`.
- An app hash is written through `Router.navTo()`, never rebuilt from
  `location.href.split("#")[0]`.

## The utility copies - `src/00/03` and abap-util

`AGENTS.md`, "Utilities", has the rule (the context class is the only door) and
the short form of this procedure.

**When the function you need is missing:**

1. **Look in [abap-util](https://github.com/abap-util/technical-api) first** — the master catalog.
2. **If it exists there, copy it into `z2ui5_cl_ui5_util_context`** with its private helpers, renamed to this namespace.
3. **If it does not, write it directly in `z2ui5_cl_ui5_util_context`.** No upstream-first step.
4. **Then it goes up**: the same change into abap-util, with its tests, and `commit` of `.github/abap-util.json`
   moves to the abap-util commit that has it - every other consumer takes it from there. The workflow `sync`
   fails while a copy differs from the master at that commit and the difference is neither synced back nor
   named under `settled` with its reason; abap-util's workflow `consumers` fails while the copies here are
   behind its `main` ([its AGENTS.md](https://github.com/abap-util/technical-api/blob/main/AGENTS.md), the rule
   both ways: a fix never lives in one place only).

The sync compares method bodies and declarations without comments and with
whitespace collapsed, so a comment in a copy is no finding. A copy that
carries only part of the master's methods says `"trimmed": true` in
`.github/abap-util.json` (`z2ui5_cl_ui5_util_context` does).
