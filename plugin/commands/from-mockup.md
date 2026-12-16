---
description: Build an abap2UI5 app from a picture of a screen - a mockup, a sketch or a screenshot of another app - and compare the rendered view against the picture until it matches.
argument-hint: <path to the picture> [class name] [what the screen should do]
allowed-tools: Read, Grep, Glob, mcp__plugin_abap2ui5_abap2ui5__examples, mcp__plugin_abap2ui5_abap2ui5__read_example, mcp__plugin_abap2ui5_abap2ui5__capabilities, mcp__plugin_abap2ui5_abap2ui5__app_guide, mcp__plugin_abap2ui5_abap2ui5__api_reference, mcp__plugin_abap2ui5_abap2ui5__validate_view, mcp__plugin_abap2ui5_abap2ui5__fix_view, mcp__plugin_abap2ui5_abap2ui5__screenshot_view, mcp__plugin_abap2ui5_abap2ui5__pitfalls
---

Build an abap2UI5 app from this picture: **$ARGUMENTS**

No picture given (no path, nothing attached): ask for one and stop. A
picture is the only input that counts as the design - a description in words
goes to `/abap2ui5:new-app` instead.

## 1. Read the picture

Open it and write down what it shows, top to bottom, before writing any
code - this list is what every later comparison checks against:

- the page: title, a header or toolbar, a footer with buttons;
- each area: a form (its labels and field kinds - text, number, date,
  checkbox, select), a table or list (its columns in order, how many rows
  are shown, a toolbar above it), tabs, panels, a split into columns;
- each button and link, with its text and where it sits;
- sample data visible in the picture (rows, field values) - it becomes the
  preview data of step 3;
- what is NOT abap2UI5's to decide: colours, fonts and spacing follow the
  UI5 theme (`sap_horizon`), not the picture. A mockup drawn in another
  design system is matched in structure, labels and order - say so, do not
  fight the theme.

Then map each part to a UI5 control (a form is `SimpleForm` or a `Form`, a
grid of rows is `sap.m.Table`, tabs are an `IconTabBar`, ...). Ask
`capabilities` for a part you are unsure abap2UI5 can express, and
`examples` for a sample app that already builds such a screen - read it
(`read_example`) and take its pattern.

## 2. Write the class

As `/abap2ui5:new-app` does it: one class implementing `z2ui5_if_app` with
its `.clas.xml` sidecar, the class name from the arguments or one that fits
the project (`zcl_` plus a short name), the view built with
`z2ui5_cl_ui5_view_builder` (the `abap2ui5:build-an-app` and
`abap2ui5:view-chain-layout` skills; `app_guide` for the lifecycle, binding
and events). Bind every field and table to a public attribute, fill them in
`check_on_init( )` with the sample data the picture shows, and give every
button an event - even one the picture does not explain yet (the report
lists those).

## 3. Compare, fix, compare again

`validate_view { file }` first and fix what it finds (`fix_view` for the
mechanical ones). Then render the view at the picture's size:

- `screenshot_view { file, sizes: ["<width>x<height>"] }` - the width and
  height of the picture (a phone mockup at a phone width); pass `model`
  with the picture's rows when the class fills its table only at runtime.
- Look at both pictures. Go through the list of step 1 and note each
  difference: a part missing or extra, a different order, another label, a
  field of another kind, a column missing, a button in another place, a
  layout that collapses (a form in one column where the picture has two).
- Fix the class for those differences and render again. Stop when the list
  has none left that the theme does not explain - at the latest after five
  rounds; then report what is still different and why.

Without the MCP server: `npx --yes -p @abap2ui5/linter -p @abap2ui5/linter-render abap2ui5lint <file> --screenshot <folder>/view.png --screenshot-size <width>x<height>`
renders the view the same way (no preview data beyond what the class sets).

## 4. Run it

With the MCP server: `verify_app { file }` - the view is legal, the class
deploys, builds and boots - then fire the events of the buttons with
`app_start` / `app_act` as `/abap2ui5:new-app` step 5 says. An event whose
meaning the picture does not show keeps a stub (a message toast saying what
is missing) and is named in the report.

## Report

The class file and its sidecar; the picture of the last round beside the
mockup (both paths); what matches; what still differs and why (the theme, a
control abap2UI5 cannot express, an unclear part of the picture); the
buttons whose behaviour is a stub. Then offer `/abap2ui5:show` to let the
person see it running.
