---
name: build-an-app
description: How to build an application WITH abap2UI5 (as opposed to changing the framework) - app class template, lifecycle, view building via z2ui5_cl_ui5_view_builder, data binding, events, popups, navigation, validation tooling. Use when writing or reviewing a z2ui5_if_app class, demo app, sample or any consumer application code.
---

# Building an abap2UI5 app

**Read `docs/agents/building-apps.md` in this repository — it is the complete
self-contained guide** (template, lifecycle, builder verbs, binding rules,
events, popups, navigation, portability rules, validation tooling). This
skill is the trigger and the checklist; the guide is the content.

**Before writing one from scratch, ask whether it exists.** `abap2UI5/samples`
holds 150 working apps, each linted, rendered and downported to three
releases — a value help, a tree, navigation between two apps, a dynamic table
typed at runtime. Reading one beats reproducing it, and beats any snippet: the
sample is gated, a snippet is a copy somebody has to keep in step.

- With the [MCP server](https://github.com/abap2UI5/mcp-server): the `examples`
  tool queries that catalogue (`examples { query: "value help f4" }`) and
  hands back the class to read. Its neighbour `capabilities` answers the other
  question — whether a UI5 *control* can be expressed at all — out of
  samples-controls' 622 ports.
- Without it: [SAMPLES.md](https://github.com/abap2UI5/samples/blob/main/SAMPLES.md)
  is the same catalogue as a page.

**Build the app from the framework alone first — no dependency beyond
abap2UI5.** A question is `message_box_display( )`, a dialog or a value help
is `popup_display( )` with a fragment of your own (guide §6). Addons are for
the larger feature: when a requirement grows into a project of its own — a
table layout the user saves, select-options with variants, a lock held across
roundtrips, a classic report with selection screen — check the catalogue
under [abap2UI5-addons](https://github.com/abap2UI5-addons) before writing it:
<https://abap2ui5-addons.github.io/llms.txt> (as data:
<https://abap2ui5-addons.github.io/addons.json>). An addon is a separate
abapGit install, so name it; in a project made from app-template,
`npm run add-addon -- <repo>` registers it so abaplint resolves its classes
(guide §6 and §9).

The rules that go wrong most often. Each is one line here and a section of
the guide — read the section before you rely on the line.

- **What you remember may be the old API.** `z2ui5_cl_xml_view`,
  `_bind_edit( )`, `view_model_update( )`, a `check_initialized` flag,
  `z2ui5_cl_pop_*` and `z2ui5_cl_util` are all replaced or gone — the table
  "Names that changed" in guide §3 says what to write instead.
- **One class implements `z2ui5_if_app`; `main( client )` runs once per
  roundtrip and is ONE `IF`/`ELSEIF` chain**, so exactly one arm runs:
  `IF client->check_on_init( ).` seeds and displays, `ELSEIF
  client->check_on_navigated( ).` displays, `ELSEIF client->check_on_event( ).`
  dispatches. The navigated arm is not optional — it is the roundtrip a
  called app or a value help hands control back on. An app with nothing to
  seed drops the init arm. Never separate `IF` blocks, never one nested in
  another (guide §2; the linter's `missing-view-display-on-navigated`,
  `redundant-init-display`, `separate-lifecycle-ifs`).
- **Ask the lifecycle with the call itself**: `IF client->check_on_init( ).`,
  never `IS INITIAL` / `IS NOT INITIAL`. A negative branch, and every other
  `abap_bool`, is compared: `= abap_false`.
- **PUBLIC is for bound data only; everything else PROTECTED.** Every
  attribute of any section is persisted in the draft, only bound ones reach
  the browser - a large table not needed next roundtrip is CLEARed or
  re-read, not hidden in PROTECTED.
- **Build views with `z2ui5_cl_ui5_view_builder`** (`ele`/`tag`/`a`/`end`/
  `stringify`). The legacy `z2ui5_cl_xml_view` is frozen — never in new code.
- **`a( )` has three value parameters**: `v` for constants, bindings and
  events; `b` for a boolean from an ABAP variable (`abap_true` in `v`
  serializes as `X`); `t` for text that carries data, which the builder
  escapes so a `{` in it is not read as a binding (guide §3).
- **The chain's layout is strict and machine-checked — the `view-chain-layout`
  skill is the single source of the rules**, the `factory( )` shape that goes
  with each chain shape included (the linter's `chain-house-layout` rule:
  `npm run check:abap2ui5` reports,
  `npm run fmt:chains` applies). Write the chain, run the formatter, read the
  diff.
- **Bind with `client->_bind( var )`**, display-only included; `_bind_edit`
  is removed. Row-template fields bind as `` `{UPPERCASE}` ``. Never write a
  model path as a text literal. A value the view shows is bound, not baked
  into the view — changed bound data is pushed automatically, and
  `view_model_update( )` is removed (guide §4).
- **Events**: `client->_event( `NAME` )`, dispatched with
  `CASE client->get_event( ).`. Client-resolved arguments are `$`-prefixed;
  an argument that carries data goes on a wire with
  `s_ctrl-check_arg_literal = abap_true`; a per-keystroke wire (`liveChange`,
  `liveSearch`, `sliderChange`) sets `s_ctrl-check_queue_last` (guide §5).
- **Popups**: `popup_display( val = … )`, but `popover_display( xml = …
  by_id = … )`. A button that only closes is
  `follow_up_action( val = cs_event-popup_close )`, not a backend event
  (guide §6).
- **Thin frontend**: business logic is computed in ABAP and bound, never put
  into a formatter. UI5 1.71 is the floor — check "available since"
  (the `ui5-check` skill).
- **The app checks its own authorizations** at the top of `main`.
- Validate with the abap2UI5-linter
  (`npx --yes @abap2ui5/linter <file>`).
- **With the mcp-server connected, run the app before you hand it over.** A
  green lint and a screenshot say the view is right; they say nothing about
  what an event does. `verify_app` validates, deploys, builds and boots in
  one call (`deploy_app` → `build_backend` → `run_app` are its stages). Then
  fire **every event the app handles** once: `app_start` and `app_act` fill
  fields and fire an event by name and answer with the next screen as data,
  `interact_app` does the same by clicking in a headless browser. No SAP
  system is needed. An app that reads a table of the project: `test_data`
  writes rows for it first, or every list stays empty. Before you hand it
  over, `verify_app` with `ui5: "both"` and `a11y: true` boots it on UI5
  1.71 and the newest release and checks labels, icon-only buttons and Tab
  reach (a server that has the arguments). `run_unit_tests` runs the class's own test double
  (guide §9 has the tooling and the double). If the run cannot be done -
  no server, a build that fails for a reason outside the class - say so in
  the report and name the events nobody fired.
- **A fix is run before it is reported.** When the task is to repair an app
  (a symptom, an error, a screen that does not do what it should), a fixed
  lint or a clean `validate_view` is not the proof: start the app again
  after the edit (`verify_app`, then a NEW `app_start` - not the session
  from before the edit) and repeat the step that failed - fill the same
  fields, fire the same event - and read what comes back. The report says
  what that run showed (the toast, the next screen, the row that is now
  there). A symptom can have more than one cause, and the run after the
  first fix is what finds the second. Not runnable here: say "not run" and
  why, and do not call it fixed.
- Before you finish, go through sections 1 and 2 of the `abap-check` skill —
  the abapGit round trip and activation. They catch what a green lint does
  not; its other sections are for the cases their headings name.
- The API contract is `src/02/z2ui5_if_client.intf.abap` — when unsure about
  a method or a `cs_event` action, read it there; the `follow_up_action`
  abapdoc documents the full frontend-action catalog. For a signature alone,
  the generated index is enough: `docs/agents/client-api.md` in
  [abap2UI5/abap2UI5](https://github.com/abap2UI5/abap2UI5/blob/main/docs/agents/client-api.md),
  every signature in one short file, the obsolete ones apart.
