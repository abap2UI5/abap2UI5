# AGENTS.md — abap2UI5

Single source of truth for agents working on the abap2UI5 framework.

> **Building an app WITH abap2UI5? Stop reading here.** Everything an app
> needs — template, lifecycle, view builder, client API — is the
> self-contained guide **`docs/agents/building-apps.md`** (also wired as the
> `build-an-app` Claude Code skill; `llms.txt` indexes both audiences). The
> rest of this file is for changing the framework itself.

### Where knowledge lives

This file is read at the start of **every** session (`CLAUDE.md` points Claude
Code at it), so what it costs is paid on every task. Keep it to what an agent must know *before* it can
know it needs to look something up. Everything else belongs closer to the code:

| Kind of knowledge | Where it belongs |
|---|---|
| A constraint on **one file or method** | A comment **at that code site**. This file may state the rule in one line and point there — it must not repeat the reasoning |
| A rule that can be **checked mechanically** | A lint rule or a CI gate. Prose is a request; a gate is a guarantee |
| A **procedure** or a **lookup** | A file that is read when the task comes up — see the list below |
| A rule bound to **one directory** | That directory's own `AGENTS.md` (with a `CLAUDE.md` importing it), loaded when work happens there |
| A **prohibition** an agent would otherwise violate unknowingly | Here, in one line — it has to be in context before the mistake |
| **History** — why something was removed, which exemption was opened and closed | `docs/agents/decisions.md`, never here |

When you fix something subtle, write the reasoning **into the code** and add at
most a pointer here. The comment ages with the code it guards; a paragraph in
this file does not.

Where the rest is:

| File | Read it when |
|---|---|
| `bundle/AGENTS.md` | changing anything under `bundle/webapp/` — the frontend rules in full (loaded automatically below `bundle/`) |
| `REVIEW.md` | reviewing, auditing or proposing improvements — what is out of scope |
| `docs/agents/repository-map.md` | placing a change outside `src/`; the public API object by object; related repositories, root files, reference files |
| `docs/agents/commands.md` | you need a command — the ones worth knowing; `npm run` lists them all |
| `docs/agents/ci-workflows.md` | a check went red, or you touch a workflow |
| `docs/agents/architecture-seams.md` | touching the draft store, the serializer, the monitor, the exit lookup, the launchpad hash split or a utility copy |
| `docs/agents/decisions.md` | you want to argue with a decision below, or need the history behind one |
| `RELEASING.md` | cutting a release (core, linter, ecosystem - in that order, each with a dry run), or removing anything public - **deprecate first, remove in a later release** (its "Deprecation policy") |
| `docs/agents/client-api.md` | you need a signature of `z2ui5_if_client` — the generated index (`npm run client-api`), never edited |
| `docs/agents/api-snapshot-exceptions.md` | rule 5 — the recorded exceptions to the public-API snapshot |
| `docs/agents/test-inventory.md` | which spec covers which module |
| `.claude/skills/abap-check` | before finishing any change under `src/` — what a green CI does not catch in ABAP |
| `.claude/skills/ui5-check` | before touching a view, fragment or frontend module — the same for UI5 and 1.71 |
| `.claude/skills/view-chain-layout` | writing or reformatting a view-builder chain |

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
frontend to do, messages included). `MODEL` travels only when something bound
changed.

**The wire carries its own version.** Every response stamps `S_FRONT.PROTOCOL`
from `z2ui5_if_ui5_types=>c_protocol`, and `bundle/webapp/core/Server.js` compares
it with its own `PROTOCOL`. It is not the product version: **raise both halves
in the change that breaks the wire** (reasoning at both sites).

**Inside the Fiori Launchpad the shell owns the front of the URL hash.** Exactly two places know that split —
`bundle/webapp/core/Router.js` (`splitHash()`) and `z2ui5_cl_ui5_handler` (`hash_get_shell_part`). **Do not
re-implement the split anywhere else, do not parse a route out of `S_FRONT.HASH` on the backend, and do not rebuild
a URL from `location.href.split("#")[0]` plus an app hash** — write the app hash through `Router.navTo()`. The
details (the body without its envelope, `S_FRONT.ROUTE`): `docs/agents/architecture-seams.md`.

### Layered Design

```
src/
├── 00/   Layer 0: Utilities
│   ├── 01/   AJSON (z2ui5_cl_ui5_ajs) — vendored, DO NOT MODIFY
│   ├── 02/   S-RTTI (z2ui5_cl_ui5_srt_*) — vendored, DO NOT MODIFY
│   └── 03/   z2ui5_cl_ui5_util_context (+ _http, _json_fl, z2ui5_cx_ui5_util_error) — see "Utilities"
├── 01/   Layer 1: Core engine
│   ├── 01/   Draft service (z2ui5_cl_ui5_srv_draft + table z2ui5_t_01)
│   ├── 02/   handler, client, action, frontend, app_cont, srv_bind/_event/_message/_model/_monitor, z2ui5_if_ui5_types;
│   │         the model's out/in/draft parts (srv_mdl_out, srv_model_in, srv_model_db); the GET side of the node (http_get)
│   ├── 03/   Embedded UI5 frontend — GENERATED from bundle/webapp/, never edit (rule 2)
│   └── 04/   Shipped apps + default exit (z2ui5_cl_ui5_app_start, _app_hi_world, _user_exit)
├── 02/   Layer 2: Public API — the whole contract, eight objects (rule 5)
└── 03/   The service and the launchpad app — Standard ABAP only
    ├── 01/   ICF node /sap/bc/z2ui5 and its handler z2ui5_cl_ui5_icf_handler
    └── 02/   BSP Z2UI5 — GENERATED from app_source/webapp/, never edit (rule 2)
```

- **Layer 0** — self-contained utilities. `noIssues` in `abaplint.jsonc` exempts the two vendored mirrors, `src/00/01` and `src/00/02`; `src/00/03` is linted.
- **Layer 1** — the engine. `z2ui5_cl_ui5f_*` (**f**rontend) are the generated classes in `src/01/03`; the bare
  `z2ui5_cl_ui5_*` segment is everything hand-written. The model parts `_srv_mdl_out` (ABAP to JSON),
  `_srv_model_in` (JSON to ABAP) and `_srv_model_db` (the draft's references) depend on `z2ui5_cl_ui5_srv_model` (the
  attribute table), never the other way round (`cyclic_oo`) - a caller creates the part it needs:
  `NEW z2ui5_cl_ui5_srv_mdl_out( model )`.
- **Layer 2** — `z2ui5_if_app`, `z2ui5_if_client`, `z2ui5_if_ui5_exit`, `z2ui5_if_ui5_monitor`,
  `z2ui5_cl_ui5_http_handler`, `z2ui5_cl_ui5_view_builder`, `z2ui5_cl_ui5_headless` and the app test harness
  `z2ui5_cl_ui5_test` (**deprecated**, #3185 - test tooling lives in abap2UI5/headless-frontend, do not extend it).
  What each one is: `docs/agents/repository-map.md`, "The public API". Recorded symbol for symbol in
  `.github/api-snapshot.json`. **A type lives on the object that uses it** (`ty_s_get` on `z2ui5_if_client`,
  the HTTP-config types on the exit).
- **`src/03` — what makes one pull a running installation**, and the one package that is not the same on every
  platform: Standard ABAP on `main`, `cloud/src/03` in its place on the generated branch `cloud`
  (`tools/build-cloud.mjs`). An ICF node or a launchpad target mapping names these objects: **do not rename an
  object of `src/03` or `cloud/src/03`.** The handler has lint configs of its own (`npm run check:service`).
- **The legacy objects live in [abap2UI5-ext](https://github.com/abap2UI5/abap2UI5-ext)** (`z2ui5_cl_xml_view`,
  `z2ui5_if_types`, the popups `z2ui5_cl_pop_*`, `z2ui5_cl_util*`, `z2ui5_cx_util_error`, `z2ui5_t_91`). **Never
  bring one back and never add `src/99/`**: the extension depends on the core, not the other way round;
  `check:frozen` refuses a `src/99` and its `MOVED_OUT` lists what went where.

### Utilities — the context class is the only door

**Rule: every system- and environment-specific function is called through a
method of `z2ui5_cl_ui5_util_context` (`src/00/03/`).** RTTI, conversions, UUID,
messages, XML/transformations, timestamps, base64, rollback, environment
detection — framework code never calls `cl_abap_*`, a function module, or an
environment-specific API directly. That keeps the framework portable across
NW 7.02 / Standard ABAP / ABAP Cloud and transpilable to JS; environment
branching happens inside the class (`check_abap_cloud( )`, dynamic calls).

- **A missing function:** look in [abap-util](https://github.com/abap-util/technical-api) first and copy it with its
  helpers, renamed; otherwise write it in `z2ui5_cl_ui5_util_context` directly. **Then it goes up** into abap-util,
  and `.github/abap-util.json` moves to that commit - the workflow `sync` fails otherwise. The procedure in full:
  `docs/agents/architecture-seams.md`, "The utility copies".
- **`z2ui5_cl_ui5_util_context` is not a read-only mirror — edit it freely**, keep what you add **generic**, and
  give every public method a caller in `src/00` – `src/02` (`npm run check:frozen-only`) — no method is kept for
  another repository.
- `z2ui5_cl_ui5_util_http` and `z2ui5_cx_ui5_util_error` are vendored too — change them only when a fix or a caller
  genuinely needs it. `z2ui5_cl_ui5_util_json_fl` is framework-owned.
- abap2UI5 does **not** depend on abap-util at install time (abapGit has no dependency management), hence renamed copies.

### Data Binding

`client->_bind( var )` maps an ABAP attribute (found via RTTI) to the model path
`{/name}`; values travel out as `MODEL` and come back as row/cell deltas.

**Say "binding", never "one-way"/"two-way" binding** — there is only one kind
left, and it always carries values both ways. The one legitimate "one-way" is a
real UI5 one-way model that is not `_bind( )` (the `device>` JSONModel).

### Session Persistence (Draft Service)

`z2ui5_cl_ui5_srv_draft` stores the serialized app in table `Z2UI5_T_01`, keyed
by UUID; every roundtrip loads, runs `main( )` and saves under a new id, chained
by `id_prev`, the chain pruned to 2 by default (details: `docs/agents/architecture-seams.md`). There is deliberately
**no read buffer** (`test_buffer`). **Owner binding:** a draft is returned only to the `sy-uname` that wrote it, and
a mismatch fails closed exactly like "not found" — do not weaken either. The store (`z2ui5_if_ui5_draft_store`) and
the serializer (`z2ui5_if_ui5_serializer`) are seams.

### Key Design Patterns

For working examples and exact signatures, use the [JSON API, migration rules and feature recipes](docs/agents/agent-data.md).

- **Factory:** `z2ui5_cl_ui5_http_handler=>factory()` / `factory_cloud()` for on-premise vs. cloud
- **Generic View Builder:** `z2ui5_cl_ui5_view_builder=>factory()` + `ele`/`tag`/`a`/`end`/`stringify` builds any UI5 XML view 1:1
- **Event Routing:** `client->_event('ID')` registers; `client->check_on_event('ID')` checks
- **App Navigation:** `client->nav_app_call(app)` pushes; `client->nav_app_leave()` pops
- **Multi-View:** main view, nested views (nest/nest2), popups and popovers at once
- **Exit Pattern:** `z2ui5_if_ui5_exit`, the one exit interface, implemented by `z2ui5_cl_ui5_user_exit`.
- **Monitor seam:** `z2ui5_if_ui5_monitor`, called once per POST roundtrip. **It fails open, the exit fails
  closed** — a broken monitor must never break an app.
- **`@abap2ui5/node-runtime`:** the transpiled tree as an npm package; its manifest is
  `node/setup/npm.package.json`, **deliberately not `node/package.json`** (see `docs/agents/ci-workflows.md`).
- **A missing codepage class must not take down the view** — `z2ui5_cl_ui5_util_context=>c_escape_xml( )` degrades on
  `UNSUPPORTED_CODEPAGE_API` (reasoning at both code sites).

## CI/CD Workflows

What every workflow does is `docs/agents/ci-workflows.md`. Worth carrying:

- **The static gates are one job** (`check_gates.yaml`, `npm run gates` locally) and report every failure at once;
  they also run on `push: main`.
- **`src/01/03/` and `src/03/02/` are generated** by `npm run app2abap` and drift-gated (rule 2).
- **The branches `702` and `cloud` are generated from `main`** (`auto_downport.yaml`, `auto-cloud.yaml`) — nobody
  commits to them.
- **Every job takes its toolchain from `.github/actions/setup`.**
- **A release carries the prebuilt backend** (`backend-prebuilt.yaml`); its asset name and `backend-manifest.json`
  are read by `abap2UI5/mcp-server` — renaming either is a change over there.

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
- **Utility access:** only through `z2ui5_cl_ui5_util_context` — see "Utilities".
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

## Build & Validation

```bash
npm run check        # Fast inner loop: abaplint only (seconds)
npm run gates        # Every static gate in one process (~4s), reporting EVERY failure
npm run verify       # The full pre-PR gate: downport -> transpile -> unit -> JS specs -> app2abap drift,
                     # matching CI (run verify:full when bundle/webapp/ changed)
```

All three are non-destructive. **Never validate with `npm run auto_downport`** —
it rewrites `src/` in place and overwrites `abaplint.jsonc` (rule 9). Every other
command is in `docs/agents/commands.md`.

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

## Commits, pull requests, issues

The rule is **`.github/shared/CONVENTIONS.md` §7** (imperative subject describing
the outcome, one topic per pull request, the PR title becomes the squash
subject); `CONTRIBUTING.md` has the how-to. **Never close an issue somebody else
reported, and never let a merge close it** — no `Fixes #NNNN` / `Closes #NNNN` /
`Resolves #NNNN` in a title, body or commit message; write `Report: #NNNN` or
`See #NNNN`. Only the reporter can confirm the fix, on their system.

**Pull requests to other repositories** (abaplint, open-abap, the transpiler):
against the upstream repository itself, never a fork's `main`, with "Allow edits by maintainers" switched on.
**No customer information** in a PR title or body, a commit message, a test or an issue: no customer namespaces or
object names, no code copied from a customer system, no business details. Write a neutral reproducer (`ztab`,
SFLIGHT fields, a generic `lv_where`) and describe the evidence generically ("an activation on S/4HANA, 2026-11").

## Important Rules for AI Assistants

For **modifying the framework**. Code, tests and gates cite these by number —
keep the numbers. **Rules 7, 8, 10, 12–14 and 16–19 are the frontend rules** (contracts, `Lib`/`Env`/state,
custom controls, 1.71, CSP, ASCII, dialogs, manifest, the thin executor): they are in **`bundle/AGENTS.md`**,
which loads with any work below `bundle/`. 2, 15 and 21 are there in full as well and also bind ABAP-built views.

1\. **Do not modify `src/00/01/` (AJSON) or `src/00/02/` (S-RTTI)** — copied from abap-util and renamed by
   `.github/scripts/vendor-mirror.mjs` (names: `.github/vendor-mirror.json`); a change belongs in abap-util's mirror
   repositories. **Do not bring back an object of the former `src/99/`** (see "Layered Design").
   All builder work happens in `z2ui5_cl_ui5_view_builder`.

2\. **NEVER edit any file under `src/01/03/` or `src/03/02/` by hand** — they are generated from `bundle/webapp/`
   and `app_source/webapp/`. Change the source there and run **`npm run app2abap`** (or comment `/fix app2abap`),
   then commit what it produced. Never reintroduce a hand-kept preload list, never edit a generated branch.
   Details: `bundle/AGENTS.md`, rule 2.

3\. **Always run `npx abaplint`** (`npm run check`) before considering a change complete.

4\. **Multi-environment compatibility** — code must work on NW 7.02, standard ABAP and ABAP Cloud. The one
   exception is `src/03`, which the branch `cloud` replaces (see "Layered Design") — nothing else may follow it.

5\. **The public API (`src/02/`) is a stable contract.** Never rename, remove or change the signature of a method
   of `z2ui5_if_client`, `z2ui5_if_app`, `z2ui5_if_ui5_exit` or `z2ui5_if_ui5_monitor`; never remove or rename
   public `DATA`, `CONSTANTS` or `TYPES` in `src/02`; never change the type or default of an existing parameter.
   Additive changes are allowed — when in doubt, add rather than change. **No public signature may name a Layer 1
   type** (declare a structurally identical one on the public class, see `z2ui5_cl_ui5_http_handler=>ty_s_http_req`).
   Enforced by `.github/api-snapshot.json`: a removed/changed signature fails — revert it, **never edit the snapshot
   to silence the gate**; an addition fails until recorded with `node .github/scripts/api-snapshot.mjs --write`.
   The owner-approved exceptions are `docs/agents/api-snapshot-exceptions.md` — not a precedent; a new entry goes
   there **and** into `docs/removal-plan.md` §0.

6\. **String literals use backticks** (`` ` ``), not single quotes.

9\. **Validate with `npm run verify`, never with `npm run auto_downport`** (see "Build & Validation").

11\. **Never "modernize" `WITH DEFAULT KEY` to `WITH EMPTY KEY` on a table passed to a classic function module** (or
    any typed formal parameter) — see the comment above `lt_impl` in
    `z2ui5_cl_ui5_util_context=>rtti_get_classes_intf_std`.

15\. **A generic aggregation tag (`<ns:name>`, `heading( ns )`, `_generic( … )`) must name an aggregation the parent
    has in UI5 1.71** — otherwise UI5 loads it as a control class and the view dies (Dialog footer → `buttons`).
    This applies to views built in ABAP too.

20\. **A green `npm run verify` does not prove the abapGit round trip — `npm run check:abapgit` does.** **Never
    hand-edit a `.clas.xml`/`.intf.xml`** — fix the object in a system and commit what abapGit writes. The
    transpiler ignores visibility, so a `class_constructor` outside the PUBLIC SECTION keeps `npm run unit` green and
    fails activation. The full checklist is the `abap-check` skill.

21\. **An icon name must exist in the 1.71 icon font** (`npm run check:icons`; names are lower-case, `text-formatting`
    not `textFormatting`), **and a toolbar-only control (`ToolbarSpacer`/`ToolbarSeparator`) must not sit in a
    `sap.m.Bar`** — before 1.71's flex layout it cuts the bar's content off. Applies to ABAP-built views too.

**What a green CI proves:** rules 1 (`src/99` part), 2, 3, 4, 5, 14, 20, the icon
half of 21 and the formatter half of 19 are gated. The 1.71 cluster (12, 13, 15–18)
is only partly covered by the `ui5-1.71` Playwright leg — outside the shell and
roundtrip specs it is reviewer-enforced. Details: `bundle/AGENTS.md`, last section.

## Design Decisions & Known Non-Issues

Each was proposed, measured and declined — reasoning and history in
`docs/agents/decisions.md`, review scope in `REVIEW.md`. Do not propose these
again:

- **`Z2UI5_T_01` has no version column, no secondary index on `TIMESTAMPL`, and draft cleanup is not throttled.**
- **No `componentPreload` declaration** in `manifest.json` / `index.html` — both delivery paths already bundle.
- **No central app-start authorization hook.** Authorization belongs in the app's own `z2ui5_if_app~main`; the
  framework checks the *type*, not the user. Do not add one, and do not report its absence as a vulnerability.
- **`_bind` writing back from the client model is by design** — do not bring back a display-only / editable split
  (the former `_bind_edit`), and do not report it as mass assignment.
- **`changelog.txt`** is the changelog; no `CHANGELOG.md`.
- **A sticky app's draft is committed where it is written** (KEEP routing, app state, every nav hop, the first-start
  cleanup); the shipped store gets no secondary DB connection.
- **The second model serialization in `z2ui5_cl_ui5_handler=>main_process`** on delta roundtrips is deliberate.
- **The developer tools are split** (facade, console capture and recorder in the preload, the rest in the devtools
  bundle) — do not move a module across that line without `tools/app2abap/trans2abap.js` (`DEVTOOLS_EAGER`). How a
  developer starts them: section 10 of `docs/agents/building-apps.md`.
- **The custom controls are a bundle of their own** (`?z2ui5-bundle=cc`) — nothing outside `bundle/webapp/cc/` names
  a control as a `sap.ui.define` dependency, and no control moves back into the frontend bundle.
- **The community controls (`z2ui5_cci`) are served by this node out of the addon's classes** (`?z2ui5-bundle=cci`) —
  no registry, no interface in `src/02`, and `z2ui5_ccc` stays a BSP.
- **The core ships no language model client and no copy of the app guide as a class** - an app that calls a
  model uses [abap2UI5-addons/mcp-app-endpoint](https://github.com/abap2UI5-addons/mcp-app-endpoint).
- **The model parts depend on the model, never the reverse** - no facade on `z2ui5_cl_ui5_srv_model` (`cyclic_oo`),
  and the parts are not merged again.
- **No app base class and no lifecycle hooks on `z2ui5_if_app`**; the repeated dispatcher is not duplication.
- **No named frontend-action wrappers on `z2ui5_if_client`** — `follow_up_action` stays the only API.
- **Embedding as a reuse component is finished** (stages 1 and 2, 2026-12-16): on a host's page the URL, the title and
  the rest of the page are the host's unless it hands them over (`ownsPage`) — do not re-propose more of it as cleanup.
