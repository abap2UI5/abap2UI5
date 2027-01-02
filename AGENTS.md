# abap2UI5 agent instructions

## Choose the task

**Generating apps from JSON?** Read the [declarative guide](docs/agents/declarative.md) and run `node tools/agent.mjs compile app.json --check`. Use `compile app.json --repair --check` to preview safe corrections. Add `--requirements prompt.txt` to compare recognized intent or `--requirements expected.json` for explicit values. Review `issue.failures` before retrying. A text match covers only the reported checks.

**Starting a new app?** Choose a [tested starter](docs/agents/first-pass.md).
Use `node tools/agent.mjs recipe` for executable acceptance criteria.
Run `node tools/agent.mjs context --features table,search` for a compact
example. Use `scaffold` with an explicit output directory in the consumer project.

**Building a consumer app?** Start with [one working roundtrip](docs/agents/first-roundtrip.md)
or the [app guide](docs/agents/building-apps.md). Use §§1–2 for lifecycle and
template, §§3–5 for XML, binding and events, §§6–7 for dialogs and navigation,
§§8–10 for portability, validation and debugging, §11 for language models.
The [client interface](src/02/z2ui5_if_client.intf.abap) defines the contract.

From this checkout, Node alone can print just the section or signature you need.
Omit the last argument to list available chapters or methods.

```sh
node tools/agent.mjs guide 2
node tools/agent.mjs api _bind
node tools/agent-data.mjs api message_box_display
node tools/agent-data.mjs source row-actions
node tools/agent-data.mjs lint node/srv/zcl_tst_row_actions.clas.abap
```

For builder nesting, keyed row events and confirmation callbacks, see
[table and dialog examples](docs/agents/row-actions.md).

If you know the old builder, check the [API migration examples](llms.txt) first. Consumer app authors can stop here.

**Changing this repository?** Use English throughout. Read the numbered rules
below and the relevant reference before editing. A shipped demo is framework code too.

| Task | Start here | Focused check |
|---|---|---|
| Trace a request or a stale value | [Worked example](docs/agents/first-roundtrip.md), [framework architecture](docs/agents/framework.md#architecture) | ABAP test include beside the class, then the roundtrip spec |
| Edit ABAP | [Language and code rules](docs/agents/framework.md#language--code-rules), [ABAP checklist](.claude/skills/abap-check/SKILL.md) | `npm run check`, `npm run check:atc`, `npm run check:abapgit` |
| Extend the public API | Rule 5, [client index](docs/agents/client-api.md) | `npm run check:api`, `npm run check:client-api` |
| Change views or controls | [UI5 checklist](.claude/skills/ui5-check/SKILL.md), [chain layout](.claude/skills/view-chain-layout/SKILL.md) | `npm run check:abap2ui5` |
| Edit the browser shell | [Frontend rules](bundle/AGENTS.md), [spec inventory](docs/agents/test-inventory.md) | `npm run check:js`, rule 2 |
| Change drafts, exits, or monitoring | [Architecture seams](docs/agents/architecture-seams.md) | `npm run verify` |
| Change the app guide | Edit `docs/agents/building-apps.md`, regenerate with `npm run plugin` | `npm run check:guide`, `npm run check:plugin` |
| Find tooling or fix CI | [Repository map](docs/agents/repository-map.md), [workflows](docs/agents/ci-workflows.md), [commands](docs/agents/commands.md) | `npm run gates` |
| Review or propose improvements | [Review scope](REVIEW.md), [decisions](docs/agents/decisions.md) | Check scope before investigating |

## Build & Validation

Use the Node version in `.nvmrc` and `npm ci` on a fresh checkout. Run
`npm run check` while iterating and `npm run verify` before finishing
(`npm run verify:full` for `bundle/webapp/`). Verify includes static gates,
downport, transpilation, unit tests, JS specs and regeneration of the embedded
frontend. Inspect the diff afterwards. **Never validate with `npm run auto_downport`**
because it overwrites sources and lint configuration.

For releases and public removals read [the deprecation policy](RELEASING.md).
Deprecate first and remove in a later release.

## Architecture

Read the [roundtrip and protocol rules](docs/agents/framework.md#architecture)
before changing the wire format or Launchpad routing. Change both protocol
constants together on a breaking change. Keep hash handling in the router
and ABAP handler. Use `Router.navTo()`.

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
├── 02/   Layer 2: Public API — the whole contract, seven objects (rule 5)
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
  `z2ui5_cl_ui5_http_handler`, `z2ui5_cl_ui5_view_builder` and `z2ui5_cl_ui5_headless`. **The core carries no test
  tooling** - it lives in abap2UI5/headless-frontend (the harness `z2ui5_cl_ui5_test` left with #3185, do not bring
  it back). What each one is: `docs/agents/repository-map.md`, "The public API". Recorded symbol for symbol in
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
  genuinely needs it. The HTTP class is **trimmed to its server half** (the outbound client left with #3202, the copy
  is `"trimmed": true` in `.github/abap-util.json`), and `check:frozen-only` holds it to methods the core calls.
  `z2ui5_cl_ui5_util_json_fl` is framework-owned.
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

Before editing ABAP, read [coding style, types and naming](docs/agents/framework.md#language--code-rules).
Keep exception causes in `previous`. No new dictionary objects without a
maintainer decision. Use the ABAP checklist before finishing.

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
- **No `componentPreload` declaration** in `bundle/webapp/manifest.json` — the backend already serves the frontend as bundles.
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

## Maintaining these instructions

Keep prohibitions here, directory rules in local AGENTS.md files, procedures in
`docs/agents/`, history in `decisions.md` and implementation reasoning beside the code.
Automate rules that can be checked mechanically.
