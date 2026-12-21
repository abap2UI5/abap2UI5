# Framework reference

Read [AGENTS.md](../../AGENTS.md) first for the numbered rules. Paths below are relative to the repository root.

## Project Overview

abap2UI5 is a framework for building SAP UI5 applications purely in ABAP — no
JavaScript, OData, or RAP required. It supports all ABAP releases from NW 7.02
to ABAP Cloud, on-premise and cloud.

- **Version:** the `version` constant in `src/02/z2ui5_if_app.intf.abap` — read it there, never repeat it here
- **License:** MIT · **Homepage:** https://abap2UI5.org
- **Language:** English — all code, comments, commit messages, PRs, issues, documentation, and communication
- **Related repositories** (samples, linter, mcp-server, the extension, abap-util, …): `docs/agents/repository-map.md`; which one pins
  what, how, and which are released with the core: `.github/ecosystem.json` (`npm run check:ecosystem`)

## Architecture

### How It Works — The Roundtrip

abap2UI5 is a **stateful SPA**. The browser loads a UI5 shell once via HTTP GET,
then talks to the ABAP backend exclusively via HTTP POST/JSON roundtrips:

```
Browser (UI5 SPA)                          ABAP Backend
       │──── HTTP GET ─────────────────────────→│  Returns HTML: the embed control, which
       │                                        │  loads the UI5 app (GET ?z2ui5-bundle)
       │←─── HTML page ─────────────────────────│
       │──── POST {S_FRONT, MODEL} ────────────→│  1. Parse JSON request
       │                                        │  2. Load draft (session) from DB
       │                                        │  3. Apply model changes (MODEL → ABAP vars)
       │                                        │  4. Call app->main(client)
       │                                        │  5. App builds view / handles events
       │                                        │  6. Save new draft to DB
       │←─ {S_FRONT: ID, APP, VIEWS, …; MODEL} ─│  7. Return JSON response
```

**Request JSON** carries `S_FRONT` (event name, draft ID, browser state) and
`MODEL` (view model changes as deltas). **Response JSON** carries a new draft
ID, the app class name, and three sections, each absent when it says nothing:
`VIEWS` (one entry per slot the roundtrip changes - a display with its view XML,
or a teardown), `NAV` (the URL intent) and `ACTIONS` (what the app asked the
frontend to do, messages included). A display carries the full `MODEL`.
An unchanged event can omit model data entirely.

**Optional model patches (protocol 3).** The HTTP server advertises
`X-Abap2UI5-Patch: cells` on successful POSTs. Only after seeing this header
may the browser echo it on a continuation with the live MAIN model for
`S_FRONT.ID`. The request JSON stays within the protocol 3 schema. On a continuation of that
draft the server may replace `MODEL` with
`MODEL_PATCH: { BASE_ID, SET: { STATUS: 1 } }`. Each member of `SET` replaces
a complete top-level value, including any changed table. Omitted values stay
in the browser. The client checks the offer, app, draft and live model before
applying the patch and acknowledging edits. Older servers ignore the offer.
Clients without an offer still receive the original full or absent model.

The `cells` offer permits sparse table changes.
A patch can then include `CELLS: { ROWS: { LENGTH: 10000, SET: [[0, "NAME", "One"]] } }`.
Each tuple names a zero-based row index, an existing column and its replacement
value. A root appears in either `SET` or `CELLS`. A cell-only patch has an
empty root `SET`. Only sparse changes to flat standard tables of unchanged
length qualify. Submitted tables are echoed in full when a push is needed.
The `roots` header value limits changes to complete roots. Older clients
sending `S_FRONT.MODEL_BASE` with optional `S_FRONT.CELL_PATCH` are still
accepted. A missing header in either direction disables negotiation for
new clients.

A stateful app can also answer with patches. Before issuing a new ID, the
server records the live container's current ID for that event. A matching
request and model base qualify. A mismatch forces a complete model push.
Stateful sessions remain opt-in. The live ID never authorizes timer draft reuse.

For replaceable input events such as live search, use
`client->_event( val = 'SEARCH' s_ctrl = VALUE #( debounce_ms = 150 ) )`.
The last event of that name in that slot runs after 150 ms of silence.
Use distinct event names for independent searches. An event arriving while
the backend is busy uses the existing queue-last behavior. A view change
or reset discards the delayed event. Omit the option for immediate dispatch,
especially for actions that must run once per press.

**The wire carries its own version.** Every response stamps `S_FRONT.PROTOCOL`
from `z2ui5_if_ui5_types=>c_protocol`, and `bundle/webapp/core/Server.js` compares
it with its own `PROTOCOL`. It is not the product version: **raise both halves
in the change that breaks the wire** (reasoning at both sites).

**Inside the Fiori Launchpad the shell owns the front of the URL hash.** Exactly two places know that split —
`bundle/webapp/core/Router.js` (`splitHash()`) and `z2ui5_cl_ui5_handler` (`hash_get_shell_part`). **Do not
re-implement the split anywhere else, do not parse a route out of `S_FRONT.HASH` on the backend, and do not rebuild
a URL from `location.href.split("#")[0]` plus an app hash** — write the app hash through `Router.navTo()`. The
details (the body without its envelope, `S_FRONT.ROUTE`): `docs/agents/architecture-seams.md`.

## Language & Code Rules

**Primary language:** ABAP (v750 syntax target, downported to v702 via CI).
`abaplint.jsonc` is the source of truth for what is enforced; below is what it
does not say, or says in a way worth knowing in advance.

### Coding Style

[SAP Clean ABAP](https://github.com/SAP/styleguides/blob/main/clean-abap/CleanABAP.md), with deliberate exceptions:
Hungarian prefixes (`mv_`, `mo_`, `ms_`, `lo_`, `lv_`, `ls_`, `li_`, `lx_`), public `DATA` where the architecture
needs it, inline declarations used selectively (`prefer_inline: false`), no abapdoc (`abapdoc: false`).

- **Class definition: open, never private.** A global class is not `FINAL`, and what is internal goes into the
  `PROTECTED SECTION` - the `PRIVATE SECTION` stays empty, so an installation can subclass any class and reach
  every member (maintainer's decision; `npm run check:naming` gates it, the vendored `src/00/01` / `src/00/02` and
  local test classes excepted). **Always all three sections:**
  ```abap
  CLASS z2ui5_cl_my_class DEFINITION PUBLIC CREATE PUBLIC.
    PUBLIC SECTION.
      METHODS do_something.
    PROTECTED SECTION.
      METHODS helper.
    PRIVATE SECTION.
  ENDCLASS.
  ```
- **Exception handling:** catch `cx_root`, re-raise as `z2ui5_cx_ui5_util_error`, `##NO_HANDLER` when ignoring on
  purpose. **Never inline a cause into a message** (`val = |MY_ERROR: { x->get_text( ) }|`) — pass the message as
  `val` and the cause as `previous`, so the chain survives into the 500 body. `npm run check:cause` gates it.
  ```abap
  CATCH cx_root INTO DATA(x).
    RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error EXPORTING val = x.
  ```
- **API parameter types:** `TYPE clike` for string/char inputs of public methods.
- **Utility access:** only through `z2ui5_cl_ui5_util_context` — see [Utilities](../../AGENTS.md#utilities--the-context-class-is-the-only-door).
- **Prefer plain, transpile- and downport-friendly ABAP over clever constructs.** Every file is downported to 7.02
  and transpiled to JS. Avoid ref/deref gymnastics (a helper returning `REF TO data` into the caller's structure);
  a little duplication beats an abstraction that is hard to follow through the pipeline. If abaplint and the
  transpiler pass but a reviewer would call it "clever", pick the plainer form.
- **Method names:** `factory( )` returns a **new** object of its own class. A `get_*( )` with a `set_*( )` twin hands
  out the configured implementation behind an extension point (`get_instance( )`, `get_serializer( )`) — do not
  rename those to `factory`.

### Style Rules

- Max 50 statements per method, cyclomatic complexity 10, nesting depth 5
- No aliases, `STATICS`, `BREAK-POINT`, `DEFINE` macros, test seams, `EXPORT TO MEMORY`/`DATABASE`
- `NEW #()` not `CREATE OBJECT` (only a dynamic `CREATE OBJECT x TYPE (name)` remains); `xsdbool()` — **never
  `boolc()`**; `lines()` not `DESCRIBE LINES`
- `forbidden_statement` (abaplint.jsonc) refuses `READ TABLE` (→ `line_exists()`, `ASSIGN itab[ … ] TO <fs>` +
  `IS ASSIGNED`; **never `REF #( itab[ … ] OPTIONAL )`**, the 7.02 downport drops the OPTIONAL), `APPEND` (→ `INSERT …
  INTO TABLE`), `CHECK` (→ `IF … RETURN`/`CONTINUE`), `CONCATENATE`/`CONDENSE`/`FIND`/`REPLACE`/`SHIFT`/`TRANSLATE`
  (→ `&&`, `condense()`, `find()`, `replace()`, `shift_left()`, `to_upper()`), `GET REFERENCE` (→ `REF #()`) and the
  obsolete ones listed there; the keyed hot-path `READ TABLE … WITH TABLE KEY` of the classes in its `exclude` stays
  (reason there)
- Backtick string literals; `IS NOT` over `NOT … IS`; `RETURNING` over `EXPORTING` for one output; no Yoda conditions
- **Never `RETURNING` next to `EXPORTING` or `CHANGING` in one method**: it activates from 7.40 on only and the
  downport leaves it as it is (`mix_returning`, `parser_702_chaining` in `.github/abaplint/abap_702.jsonc`)
- An `abap_bool` is compared to `abap_true` / `abap_false`, never asked with `IS INITIAL`; `abap_bool` is the one
  boolean type (`generic_regex`; a declaration that needs another on purpose carries `"#EC BOOL_OK`)
- No DB operations in loops; SQL host variables escaped with `@`; `forbidden_void_type` — use `abap_bool`, `i`,
  `string`, …

### Naming and object types

- Classes `Z2UI5_CL_*` / `Z2UI5_CX_*`, interfaces `Z2UI5_IF_*`; object types `CLAS`, `DEVC`, `INTF`, `TABL` only —
  plus the `SICF` nodes and the `WAPA` (BSP) of `src/03`. `allowed_object_types` accepts the table, the BSP and the
  nodes **by name**, so a second one of any of them is a finding.
- **No new dictionary objects** — no `TABL`, `DTEL`, `DOMA`, `DDLS` or `BDEF`. A type an app needs is a `TYPES` in
  an interface, a constant a `CONSTANTS`, a lookup table an internal table. The one remaining table is
  `z2ui5_t_01` (the drafts); a new one needs a maintainer decision first. Table numbers are shared with the
  addons (`tables` in `.github/ecosystem.json`, `npm run check:ecosystem` names the next free one) - never reuse one.

### Extended-check (SLIN/ATC) pitfalls — not caught by abaplint

Real systems run the extended program check, which flags what `npm run check`
cannot see. `npm run check:atc` gates what a script can decide; the complete
catalogue is **section 3 of the `abap-check` skill** — read it before finishing
any change under `src/`, and add the case there when a system reports a new one.

## Key Files

| File | Why |
|---|---|
| `src/02/z2ui5_if_app.intf.abap` | Main app interface + version constant |
| `src/02/z2ui5_if_client.intf.abap` | All client methods, and the types they take and return |
| `src/02/z2ui5_cl_ui5_view_builder.clas.abap` | Generic XML view builder — the standard for all apps |
| `src/01/02/z2ui5_cl_ui5_handler.clas.abap` | Central request processor + main loop |
| `src/01/02/z2ui5_cl_ui5_client.clas.abap` | Implements `z2ui5_if_client` |
| `src/00/03/z2ui5_cl_ui5_util_context.clas.abap` | The single door to system/platform functionality |
| `abaplint.jsonc` | Linter rules — source of truth for code standards |

The rest is under "Reference files" in `docs/agents/repository-map.md`.
