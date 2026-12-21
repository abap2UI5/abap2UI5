# Start an app with a tested scaffold

For a smaller model, supply the [JSON guide](declarative.md) and the request. Compile the returned object before running preflight.

Use Node 22 in the framework checkout. Choose a new output directory in
your app project. The scaffold command needs only Node. Install the pinned
dependencies with `npm ci` for context, control metadata and checks.

```sh
node tools/agent.mjs context --features table,search,popup,delete
node tools/agent.mjs scaffold --class zcl_products --features table,search,popup,delete --out ../products/src
npm run --silent agent:check -- ../products/src --render zcl_products
```

Before the first preflight run, prepare the local runtime as described below.
The default output is `src` under the caller's working directory. The generator
writes one ABAP class and its abapGit XML per object. It checks all names
for collisions before writing and refuses to replace existing files.
Choose a Z or Y class of at most 30 characters. Navigation reserves seven
characters for `_detail`. The app uses in-memory demo data. Adapt the
model, validation and authorization to the deployment before adding persistence.

## Choose a starter

| Features or preset | Generated behavior |
|---|---|
| `hello` | Read a name and display a toast |
| `form` | Validate input and bind a checkbox, date and selection |
| `table` | Display three products with stable IDs |
| `table,search` | Filter and restore all rows |
| `table,edit` | Edit one product with a separate buffer and Cancel |
| `table,crud` | Add, read, rename and confirm deletion by key |
| `table,popup` | Inspect a selected product in a fragment |
| `table,search,popup,delete` | Inspect and remove a row in filtered data |
| `navigation` | Pass a product to a second app and return |
| `table,search,navigation` | Navigate from filtered results and preserve the search |
| `value-help` | Pick a city in a dialog and update the input |
| `file-upload` | Read a small file into a bound data URL, acknowledge and clear it. The picker limits files to 1 MB. Validate content and size on the server before storing anything. |
| `wizard` | Review a value and step back without losing input |
| `dashboard` | Display and update a numeric indicator |

Combine table options in any order. `search`, `popup`, `edit`, `create` and
`delete` imply a table. `create` includes the edit buffer. `crud` expands
to create, edit and delete. The other starters are standalone. The
[example directory](../../examples/golden/) contains named presets and the
exact generated ABAP. A preset such as `master-detail` also works as the
entire value of `--features`.

## Keep the context small

Pass the output of `context` to the model. Include `--class` to use the real
class name. The command selects signatures used by the scaffold, applicable
[rules and counterexamples](ai-rules.json) and complete code. The optional
`--json` envelope contains the chosen rule IDs, controls, calls and token
count of the plain `content` string. For programmatic editing, read the
`files` object keyed by filename. Each value holds one complete ABAP
class. Send just `content` to the model to avoid repeating the code. The count uses the offline o200k_base
encoding as a common measure. Provider billing and total conversation
length are separate. A budget violation fails without truncating code.

```sh
node tools/agent.mjs context --class zcl_products --features table,crud --budget 5000 --json
node tools/agent.mjs component
node tools/agent.mjs component sap.m.Table
node tools/agent-data.mjs control sap.m.Table
node tools/agent-data.mjs api message_box_display
node tools/agent-data.mjs migrate _bind_edit
```

The compact component catalog extracts snippets from tested examples.
It includes guidance, inherited events and aggregations, used properties
and version metadata where available. Use `control` for the whole UI5
snapshot entry. Check the target UI5 release when choosing a property.

## Check the generated app

```sh
npm run downport
npm run auto_transpile
npx playwright install chromium
npm run --silent agent:check -- ../products/src
npm run --silent agent:check -- ../products/src --render zcl_products --strict
```

Pass a single class or a flat directory of up to 20 related `.clas.abap`
files. Include all application classes needed by the entry point. The
preflight runs the static linter and transpiles the classes with the
framework. Inspect `lint.findings` for locations, examples and migration
advice, and `reason` for compiler or browser diagnostics. `--strict` makes
warnings fail the check. `--render` also boots the specified class in
Chromium and requires a visible sap.m.Page. Without it `rendered` is null.
Exit codes are 0 for success, 1 for findings or a failed build or display,
and 2 for invalid input or infrastructure errors.

Only run trusted answers locally. Rendering executes the submitted app
and needs the configured UI5 resources. Use an isolated environment for
unreviewed answers. A successful preflight cannot certify business behavior,
SAP activation or all UI5 versions. Use the [browser benchmark](app-benchmark.md)
to test interactions.

## Maintain the examples

Change [the generator](../../tools/agent/apps.mjs) and run `npm run agent:generate`.
Commit the resulting examples. `npm run check:starters` checks snapshot drift,
negative examples, names, context limits, component snippets and static lint.
`npm run agent:golden` compiles the examples together and exercises every
workflow in a fresh browser context with a separate server. CI runs both.
