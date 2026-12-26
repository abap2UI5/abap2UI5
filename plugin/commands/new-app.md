---
description: Build a new abap2UI5 app from a plain-language description - one class implementing z2ui5_if_app plus its abapGit sidecar, sample catalogue checked first, validated and looked at before it is handed over.
argument-hint: <what the app should do>
allowed-tools: Read, Grep, Glob, mcp__plugin_abap2ui5_abap2ui5__examples, mcp__plugin_abap2ui5_abap2ui5__test_data, mcp__plugin_abap2ui5_abap2ui5__verify_project, mcp__plugin_abap2ui5_abap2ui5__read_example, mcp__plugin_abap2ui5_abap2ui5__capabilities, mcp__plugin_abap2ui5_abap2ui5__app_guide, mcp__plugin_abap2ui5_abap2ui5__api_reference, mcp__plugin_abap2ui5_abap2ui5__validate_view, mcp__plugin_abap2ui5_abap2ui5__fix_view, mcp__plugin_abap2ui5_abap2ui5__screenshot_view, mcp__plugin_abap2ui5_abap2ui5__pitfalls, mcp__plugin_abap2ui5_abap2ui5__playground_link
---

Build an abap2UI5 app that does this: **$ARGUMENTS**

If that is empty, ask what the app should do and stop.

## 0. Tooling

The abap2UI5 MCP server ships with this plugin (`plugin:abap2ui5:abap2ui5`;
a copy added with `claude mcp add abap2ui5` exposes the same tools as
`mcp__abap2ui5__*`). When both are there, call the plugin's
`mcp__plugin_abap2ui5_abap2ui5__*` ones - this command pre-approves the ones
that read, check and draw, the other copy asks for permission per tool. The
ones that deploy and run the app (step 5) ask either way. If its tools are available,
use them where named below. If not, every step has a fallback - say once
which path you are on.

## 1. Look before you write

A sample that already does it beats anything written from scratch: it is
gated, rendered and downported.

- MCP: `examples { query: "<keywords from the request>" }` - two or three
  queries with different keywords; every word of a query has to match, so
  use one or two words each (`value help`, `toast`, `SearchField`), never
  a sentence; `repo: "samples-controls"` when the request names a UI5
  control. Read the best hit with `read_example { class }`.
  When the request needs a control you are unsure of,
  `capabilities` says whether abap2UI5 can express it at all.
- Without MCP: fetch https://abap2ui5.github.io/browser-playground/samples/apps.json
  (title, summary and keywords of every sample of the three catalogues) and
  read the hit's source on GitHub. If that host is unreachable, the same
  catalogues are `catalogue.json` at the root of
  `https://raw.githubusercontent.com/abap2UI5/samples/main/`,
  `.../samples-controls/main/` and `.../samples-stack/main/`.
- Only propose a samples-stack sample when the user has what it needs
  (OData, RAP, APC, the launchpad).
- Build the app from the framework alone first: a dialog (confirm, select,
  input, file) is `message_box_display( )` or `popup_display( )`, not a
  class of another repository. Only a larger feature - a table layout the
  user saves, select-options with variants, a lock held across roundtrips -
  may be a finished addon instead of code to write:
  https://abap2ui5-addons.github.io/llms.txt is the catalogue. An
  addon is a separate abapGit install - name it in the report; in an
  app-template project `npm run add-addon -- <repo>` makes abaplint resolve
  its classes.

Tell the user in one line which sample(s) you build on, or that none fits.

## 2. Follow the build-an-app skill

Load the `abap2ui5:build-an-app` skill and read the guide it points at,
`${CLAUDE_PLUGIN_ROOT}/docs/agents/building-apps.md` (chapters 2-5 at least;
MCP `app_guide` serves the same text). Keep the
`abap2ui5:view-chain-layout` skill open while writing the view.

## 3. Write ONE class

- Name: what the user asked for, else `zcl_<short_name>` (max 30 characters,
  lower case in the file name). Put it where the project keeps its classes
  (`src/` in a project made from abap2UI5/app-template). A checkout of the
  abap2UI5 framework itself is the exception: its `src/` is the framework,
  installed on every system that pulls it, and an app does not belong
  there - write the class to a folder beside it (`apps/`). If the place is
  still unclear, ask.
- `<name>.clas.abap` - one class, `INTERFACES z2ui5_if_app`, and `main` as
  ONE `IF`/`ELSEIF` chain, the guide's template:
  `IF check_on_init( ). model_init( ). view_display( ). ELSEIF
  check_on_navigated( ). view_display( ). ELSEIF check_on_event( ).
  on_event( ). ENDIF.` - without data to seed, drop the first arm. Never
  two separate lifecycle `IF` blocks (the linter's `separate-lifecycle-ifs`).
  The view built with `z2ui5_cl_ui5_view_builder`
  (never the frozen `z2ui5_cl_xml_view`), `client->_bind( )` on PUBLIC
  attributes only, booleans through `a( n = ... b = ... )`, UI5 1.71 names
  only, no line over 255 characters.
- `<name>.clas.xml` - the abapGit sidecar: UTF-8 **with BOM**, LF, one final
  newline, `<CLSNAME>` the class name upper-cased, `<LANGU>E</LANGU>`,
  `<WITH_UNIT_TESTS>X</WITH_UNIT_TESTS>` only when a `.testclasses.abap`
  exists, `&apos;` instead of a raw apostrophe in `<DESCRIPT>`. Copy the shape
  of a sidecar the project already has; app-template's
  `src/zcl_app_001.clas.xml` is the reference.
- Write both files with the Write tool - the BOM is a literal U+FEFF as the
  first character of the content. `cat <<EOF >`, `sed` and `printf` need a
  permission each and gain nothing.
- No other objects (no DDIC, no second class) unless the user asks.

## 4. Validate and look - then iterate

Repeat until clean:

- MCP: `validate_view { abap_source, project_dir }` - fix every error and
  warning (`fix_view` applies the mechanical ones and returns the source; you
  write it back). Then `screenshot_view { abap_source, sizes: ["1280x900",
  "390x844"] }`, passing `model` with a few preview rows when a table or list
  would otherwise photograph empty. Where the server's tools list a `file`
  parameter, pass the class file's path in place of `abap_source` - the
  server reads the file, and `fix_view { file, write: true }` writes the
  fixes back itself.
- Without MCP: `npx --yes @abap2ui5/linter <file>` (`npm run check:abap2ui5`
  in an app-template project). For a picture:
  `npx --yes -p @abap2ui5/linter -p @abap2ui5/linter-render abap2ui5lint <file> --screenshot <tmp>/<name>.png --screenshot-size 1280x900,390x844`.
  The class file is the positional argument and `--screenshot` takes the
  PNG to write, outside the project (the system temp folder), never `src/`;
  without a positional file it photographs every class in the project. It
  prints the PNG paths (one per size) - read them. A table or list
  photographs empty unless you add `--screenshot-model <tmp>/model.json`
  (written with Write) with a few rows, keyed by the attribute names in
  upper case (`{ "T_ITEMS": [ { "NAME": "..." } ] }`). Needs Chromium
  (`npx playwright install chromium`).

**Look at the screenshot.** Compare it with the request: every field, button
and column there, nothing in the wrong place, nothing collapsed or empty
that should not be. Fix and re-run.

## 5. Run it and fire every event

With the MCP server connected this step is not optional. The view checks of
step 4 say nothing about what an event does.

- `verify_app` - validate, deploy, build and boot in one call, stopping at
  the first stage that fails (`deploy_app` -> `build_backend` -> `run_app`
  are its stages). No SAP system is needed.
- An app that reads a table of the project (a `.tabl.xml` beside the
  class) starts with that table empty, and an empty list proves nothing.
  Where the server lists `test_data`: `test_data { path }` writes plausible
  rows, and `verify_project { path }` deploys the folder with them. Do it
  without asking: the rows are test data, not the app - the server writes
  them to `data/<table>.tabu.json` beside the project folder (an older one
  beside the table: then say that the file is test data the person may keep
  out of the package). The class never writes them. A table only the
  system has (a standard table) cannot be filled here - say so.
- Then fire **every event the class handles** once and check the result:
  `app_start { app }` answers with the screen as data (fields, actions,
  tables, messages), `app_act { session, values, event, args, row }` fills
  fields, fires the event by name and answers with the next screen. Follow
  each flow to its end - a delete with a confirmation is the press, the
  question and both answers. `interact_app` does the same by clicking in a
  headless browser, for what only a rendered page shows.
- An event that does not do what the request says is a bug in the class:
  fix it and run again.
- The last run, where the server takes the arguments:
  `verify_app { file, ui5: "both", a11y: true }` - the app on UI5 1.71 (the
  oldest release abap2UI5 supports) and on the newest, and what a screen
  reader or a keyboard user cannot do. A control 1.71 does not have fails
  the 1.71 run with its name; an `a11y` finding names the control and its
  fix (a Label with `labelFor`, a `tooltip` on an icon-only button). Fix
  both kinds in the view and run again. An older server refuses or ignores
  the arguments: then the 1.71 check is the linter's and step 7's alone.
- Keep what you verified. Where the server lists `flow_record`, record
  each flow you followed to its end - `flow_record { file:
  "flows/<what it shows>.flow.json", app, steps }`, the steps being the
  `values`, `event` and `row` you sent to `app_act`, in order. It runs them
  three more times and writes down what each screen showed, leaving out
  what differed between the runs. `verify_app` with `file` and
  `verify_project` replay the `flows/` folder from then on, and
  `npx -p @abap2ui5/mcp-server abap2ui5-flow src` does in CI; a later
  change that breaks the popup fails there. An older server without the
  tool: name the flows you checked in the report instead.

Without the MCP server, or when the build fails for a reason outside the
class, skip the step and say so in the report, with the events nobody fired.

## 6. Show it

The checks above showed the app to you. Now the person:
`/abap2ui5:show <class>` has the three ways - a link that runs the class in
the browser playground (MCP `playground_link { file }`, or the Node line in
that command when the server does not have the tool), pictures of the
running app, a static page. One class that reads no table of the system:
give the link. Anything else: pictures of the start screen and of each
screen an event opens, saved where the person can open them.

## 7. Finish with the gates

- Run `/abap2ui5:check` on the new class (abaplint + the linter, or
  `npm run check` in an app-template project) and get it green.
- Go through the `abap2ui5:abap-check` skill's section 1 (abapGit round trip)
  for the two files, and `abap2ui5:ui5-check` for any icon or control you
  are unsure about on 1.71. MCP `pitfalls` lists both catalogues.

Report: the files written, the sample it was based on, the gate result, what
the screenshot shows, the link or the pictures from step 6, which events
were fired in the running app and which were not, whether it ran on 1.71
and what the accessibility check found, and anything the request
asked for that the app does not do yet.
