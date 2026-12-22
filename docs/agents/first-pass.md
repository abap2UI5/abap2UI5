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

## Describe the required behavior before generating the app

Write down the local IDs and UI5 types, the exact clickable target for each
event, the affected state and the result a user can observe. Keep the
acceptance criteria independent of the implementation. For a migration, record
the original data, text and event sequences before changing the builder.
Keep the first generated sources for comparison.

Use `node tools/agent.mjs recipe` to list the ten [business
recipes](business-recipes.json). Each links a working starter to a versioned
JSON contract. For example, from a checkout prepared for preflight:

```sh
node tools/agent.mjs recipe calculated-field > area.json
node tools/agent.mjs scaffold --class zcl_calculated_field --features calculation --out ../area/src
npm run --silent agent:verify -- --src ../area/src --contract area.json --linter ../linter/cli.mjs --browser
```

Use a sibling checkout of the linter with `--contract` support and run
`npm ci` there. The version pinned for the framework's ordinary lint gate
predates contracts. Omit `--linter` only when the installed CLI supports
contracts. The verifier checks the manifest, static requirements, agent lint
errors and local compilation. `--browser` exercises the declared interactions.
`--autofix` opts into verified edits **in place** before the final checks.
Use a copy. Later browser or build failures do not undo edits. Only execute
trusted sources in an isolated environment. This is a local transpiler run,
without SAP activation. Exit codes are 0 for pass, 1 for failed checks and
2 for setup or input errors. Warnings and review hints remain visible.

The first lowercase class in `classes` owns the controls and actions. List all
other global classes separately. `controls` pairs local `id` with a local
sap.m `type`. `actions` pairs a literal `trigger` (ID or displayed text)
with the backend `event`. `outputs` lists public fields bound to visible
properties. Optional `forbiddenTexts` names demo literals to review.
`state` documents initial assumptions. Express observable expectations in
`steps`. No expressions are evaluated. Each step is an array:

| Operation | Arguments |
|---|---|
| `fill`, `value` | Local ID, new or expected string |
| `help` | Input ID |
| `click`, `link` | Button or link label |
| `text`, `toast`, `dialog` | Visible text, toast text or dialog substring |
| `closed` | None |
| `count`, `row` | Row count, or zero-based row index and expected text |
| `rowClick` | Exact row text, button label |
| `search`, `query` | Submitted or expected query |
| `check`, `checked` | Row text identifying a checkbox to toggle or assert |

Combine `table,search,sort,multiselect,undo` to preserve checked rows by ID,
sort visible data and restore one confirmed deletion at its original
position. `clickable` makes the name a link to a popup or a navigation target.
`nested` adds two navigation levels. `lookup` separates the clickable key
from its label. `calculation` binds the formatted result.

Run `npm run agent:business` for all ten interactions. The two additional
benchmark prompts use `npm run --silent benchmark:apps -- --suite extension --prompts`.
Report them separately from the original 16 tasks in `--suite all`.
