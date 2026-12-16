---
description: Show an abap2UI5 app class running - a link that runs it in the browser playground, pictures of the running app, or a static page - without an SAP system.
argument-hint: <app class or file> [link | pictures | page]
allowed-tools: Read, Grep, Glob, mcp__plugin_abap2ui5_abap2ui5__playground_link, mcp__plugin_abap2ui5_abap2ui5__test_data, mcp__plugin_abap2ui5_abap2ui5__setup_status
---

Show this abap2UI5 app running: **$ARGUMENTS**

If that names no class or file, take the app class written or changed last
in this conversation; if there is none, ask which one and stop.

Find the class file (`<name>.clas.abap`) and read it: whether it is one
class or needs others of the project, and whether it reads database tables.
That decides which of the three ways below can show it.

A check of the view (`validate_view`, `screenshot_view`) shows the agent
the app. This command is about the person seeing it: a link they open, a
picture they can look at, a page they can host.

Take the way the request names. When it names none: the link, and pictures
on top when the app does something a first screen does not show (a popup, a
second page).

## Link - the app runs in the person's browser

The browser playground (https://abap2ui5.github.io/browser-playground/) runs
a class in the browser tab, the framework transpiled, no server. A link to it
carries the source itself, deflated into the URL fragment.

- MCP server with the tool: `playground_link { file }` - `path` instead for
  a folder when the app is several classes, `view: "app"` for the app
  without the editor beside it. It answers `url`, its `length` and `long`.
- Without the tool (an older server, or none): the same link from Node -

  ```
  node -e "const z=require('zlib'),fs=require('fs'),p=require('path');console.log('https://abap2ui5.github.io/browser-playground/#2'+z.deflateRawSync(JSON.stringify(process.argv.slice(1).map(f=>({name:p.basename(f),source:fs.readFileSync(f,'utf8').replace(/^﻿/,'')})))).toString('base64url'))" <file>.clas.abap
  ```

  one file, or the app class first and the classes it needs after it.

Give the URL on a line of its own, unshortened. Say with it:

- The link IS the source - whoever has it has the code. Nothing is uploaded
  by opening it (a browser does not send the fragment), but the person
  decides who gets the link.
- Past some 2000 characters a chat client may cut it, and a cut link opens
  the playground's own sample instead of the app. Then say so, and add
  pictures.
- The app runs on the framework release the playground carries and on the
  files in the link alone: a class that reads a table of the system, or
  needs a class that is not in the link, does not start there. Do not hand
  out a link for such an app - take the pictures.
- A table of the PROJECT (a `.tabl.xml` in the folder) is in the link with
  `path`, but empty unless its rows are: where the server lists
  `test_data`, run `test_data { path }` first - it writes
  `data/<table>.tabu.json` beside the project folder, outside the package,
  and `playground_link { path }`,
  the pictures (after `verify_project { path }`) and `build_static` all
  carry those rows. Say that the rows are made up.

## Pictures - the running app, photographed

Needs the MCP server. The app is deployed into the local backend and booted
in a headless browser, so the pictures show what the ABAP does - the data,
the result of an event.

- `verify_app` (or `deploy_app` then `build_backend`) once, until it boots.
- `run_app { class_name }` photographs the start screen.
  `interact_app { class_name, actions }` drives it first - click, fill,
  press - with `{ action: "screenshot" }` after each step worth showing: the
  popup open, the list filtered, the second page.
- Where the server lists them: `size: "390x844"` for the phone layout, and
  `save_to` with a folder the person can open (the project, never `src/`) -
  the answer lists the files under `saved`. An older server names the PNG it
  wrote as `screenshot` in its answer; that file is the picture.
- Show the pictures the way this client can - attach or send the files -
  and name their paths. A picture only the agent has seen is not shown.

Without the MCP server: `npx --yes -p @abap2ui5/linter -p @abap2ui5/linter-render abap2ui5lint <file> --screenshot <folder>/<name>.png`
photographs the view alone (no data, no events) - say that this is all it
shows.

## Page - a folder that runs the app without a server

`build_static { path, class_name, out }` writes a static site: the framework
and the project's classes as JavaScript, the whole backend in the visitor's
tab. `out` is a folder outside `src/`; it is build output - do not commit it
unless asked.

- As built, the page loads UI5 from the CDN: right for GitHub Pages or any
  static host with internet access.
- `self_contained: true`, where the server lists it, puts UI5 into the
  folder, so the page loads nothing from another host: for an intranet, and
  for a page under a content security policy. Where this client can publish
  a page for the person (an artifact), publish that folder - private, the
  person decides about sharing - and give its link: the app then runs right
  beside the conversation. Without `self_contained` such a page stays empty,
  because the CDN is blocked there.
- Open the built page once before handing it over (a headless browser, or
  the client's own preview): the first screen is there and an event works.

### Keeping a published page current

A published page shows the class as it was built. When the person wants it
to follow the work, register it after publishing:

    node "${CLAUDE_PLUGIN_ROOT}/hooks/preview-state.mjs" watch --project <path> --out <out> --class <class> --url <published link>

From then on the plugin's hook says once, at the first edit of a class in
that folder, that the page is stale and how to renew it. Renew it when the
change is done, not after every edit: the same `build_static` call again
(seconds - the server keeps the UI5 between builds), then publish to the same
link only the files its answer lists under `changes` (changed and added; a
removed one as null) - an answer without `changes` comes from an older
server: publish the folder whole. Then run the script with `fresh --project
<path>`, which arms the notice again; `forget --project <path>` stops it.

## Report

What the person can open now - the link, the picture files, the folder or
the published page - and what each one shows. Then what it does not: the
framework release it ran on when that is not the project's, events nobody
fired, a way that was asked for and could not be taken, and why.
