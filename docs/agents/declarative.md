# Describe an app in JSON

Write one flat JSON object per application. Always supply "classes" (array of requested lowercase class names, main first) and "kind". Optional "title". Use only the keys below. Local IDs start with a letter, contain letters, digits or underscores and have at most 24 characters. Use short single-line strings without braces or backticks. Do not write ABAP. Data is in memory.

- "kind":"form" needs "fields" (object mapping local IDs to "input", "date", "checkbox" or an array of dropdown strings), "button" (label), "toast" (success text, optionally insert a field using {id}). Optional "required" (array of IDs requiring nonblank input), "email" (one input ID requiring @), "error" (validation message, Close button). Values persist.
- "kind":"lookup" needs "id" (input ID), "options" (array of [code,name] string pairs). Value help shows clickable codes beside names, returns code.
- "kind":"navigate" needs "id" (input ID), "next" (array of forward button labels, one per extra class). Each next page shows the input and Back.
- "kind":"sum" needs "terms" (object mapping each input ID to [initial integer,integer multiplier]), "button" and "prefix" (include trailing space when needed). Shows the weighted sum initially and on press.
- "kind":"counter" needs "initial" (integer), "increment" and "reset" (button labels, reset sets zero). Optional "prefix".
- "kind":"balance" needs "initial" (positive integer capacity), "id" (amount input), "subtract" and "reset" (button labels, reset restores capacity), "error" (toast for invalid amount), "prefix" (display before remaining count).
- "kind":"table" needs "columns" (array of header strings), "rows" (array of arrays of strings or integers matching column order). Each row has an automatic unique internal key. All options below are optional. Column indexes start at ZERO.
  - "search":0 filters by substring in column 0 on Enter. "sort":0 adds Sort by that column, by value when every row has an integer there. "pick":0 adds row checkboxes and Pick to toast that column of selected rows comma-joined in visible order.
  - "link":0 makes the column clickable. It opens a details dialog with Close, or navigates to the second class if supplied (with Back). Alternatively "details":"Details" adds a dialog button per row. All fields are shown separately in details. "visible":[0,1] restricts the main table to these columns.
  - "delete":"confirmation text" adds per-row Delete with Yes/No. "undo":true adds Undo. "edit":"inputID" enables Edit of the first column with Save, Cancel and Add via an external input.
  - "quantity":2 makes column 2 editable integers and adds Clear and Save. Also supply "toast" with {total} for the sum. Can combine with details.
  - "toggle":[1,"Available","Busy","Change","Free "] switches column 1 between the two states using the named row button and shows the prefix plus count of rows in the first state.

Example: {"classes":["zcl_books"],"kind":"table","columns":["Book","Author"],"rows":[["Emma","Austen"],["Dune","Herbert"]],"search":0,"link":0}

## Compile and verify

Save the object as `app.json`. Use Node 22 from the framework checkout.
Validation and generation require only Node. Keep each app in a separate directory.

```sh
node tools/agent.mjs compile app.json --check
node tools/agent.mjs compile app.json --out ../books/src
npm run agent:check -- ../books/src --render zcl_books
```

Use `-` for stdin. The default destination is `src`. The compiler checks
all class names and existing targets before writing matching ABAP and
abapGit XML files. Invalid input exits 2 with JSON on stderr. Fix the
offending field and retry in a fresh directory. `--check` only validates
and generates in memory. Prepare the [local runtime](first-pass.md)
before using `agent:check` or `npm run agent:declarative`.

For navigation from a list use `table` with `link` and two classes.
Use `navigate` only when the user types a value first. For row selection
supply only the data columns. The generator adds the checkbox. The
validation dialog already supplies Close. Do not invent extra options.
Use 1–100 rows and columns. Keep integers within ±1,000,000 and literals
within 90 characters. Use distinct global Z/Y class names of 2–30
characters. Table edits use a stable internal key. Quantity totals
cover the entire catalog, including hidden rows. Undo applies once to
the last confirmed deletion. Use either a quantity column or the edit
buffer. The generator supplies no database, authorization or persistence.

## Benchmark adapter

With `--condition declarative` an adapter receives the guide in
`references["app.md"]`. Write one `app.json` in the attempt directory.
The grader compiles it in a temporary directory, checks the exact class
manifest and counts invalid specs as failed attempts. It ignores any
ABAP supplied alongside the JSON. To replay a saved first attempt put it
in `answers/hello-app/1/app.json` and run the following command.

```sh
npm run --silent benchmark:apps -- --condition declarative --case hello-app --input answers --label demo
```

## Correct a draft

Strict validation is the default. To preview changes or generate from a corrected copy, run

```sh
node tools/agent.mjs compile app.json --repair --check
node tools/agent.mjs compile app.json --repair --out ../books/src
```

Both commands return the complete corrected `spec` and a `changes` list with
fields and reasons. The input file stays intact. The same contract validates
the whole result before any files are written. A second pass on `spec` should
give an empty list. No model or network is required for these corrections.

- Normalize ABAP class casing and wrap a single class, required field or
  two-page navigation label in an array.
- Omit an explicit default `errorButton: "Close"`. Keep other labels as errors.
- Convert decimal integer strings only in the declared `quantity` column.
  With `"quantity":1`, `["0012","007"]` becomes `["0012",7]`. An optional
  leading `+` or `-` is allowed. Values must be within ±1,000,000. Spaces,
  fractions, grouping separators and exponents are rejected. Each converted
  cell appears in `changes` with a zero-based path such as `rows[0][1]`.
- Convert decimal column index strings to numbers. With `pick`, omit a
  redundant trailing `Selected` column only when every value is false and
  all remaining references still validate.

For example, `{"classes":"ZCL_COUNT","kind":"counter","initial":1,"increment":"+","reset":"Reset"}`
becomes a counter with `"classes":["zcl_count"]`. On a contract failure,
read `issue.field` and `issue.hint` from stderr. Correct the original draft
against the task and retry. Never infer records from a list of button labels.

For a paired benchmark, grade the same saved answers with `--condition
declarative` and `--condition declarative-repair`. The latter records changes
on each attempt. With `--adapter` and `--attempts 2` the adapter automatically
gets a second call on failure. For contract errors it receives the draft in
`previous.input` and the diagnosis in `previous.issue`. Return a complete
replacement app.json. Report retries separately from first-pass success.
The runner never starts a model on its own.

## Compare a draft with its requirements

Keep the user request separate from the proposed app. Run the same command
with `--out ../books/src` instead of `--check` to enforce the checks during
generation. The check is offline. It runs after optional normalization and
before the ABAP compiler or file writer.

```sh
node tools/agent.mjs compile app.json --repair --requirements request.txt --check
node tools/agent.mjs compile app.json --requirements expected.json --check
```

For the books example above, a request could read “Use a sap.m.Table with
a SearchField and exactly two rows. Make each title clickable.” Inspect
`requirements.checks` on stdout. Each check records the field, expected
value, actual value and evidence. A failed comparison exits 2 and reports
all mismatches in `issue.failures` on stderr. Correct the draft against the
original request. Keep the requirements unchanged.

**Text mode is partial.** It uses deterministic English patterns and some
German equivalents, such as “Tabelle mit Suchfeld und mindestens 2 Zeilen”.
Recognized patterns include control types, input IDs, numeric row counts,
quoted buttons and toast messages, ordered navigation labels, initial
totals and a single legacy ABAP toast template when preservation is explicit.
It can miss paraphrases or misread ambiguous sentences. It skips common
negations and rejects a request with zero recognized checks. Review the
reported evidence and test the actual workflow in a browser. A matching
initial total alone cannot establish that the prices are correct.

**Explicit mode** uses a nonempty JSON object containing the expected
subset of app fields. Keys on nested objects are checked individually.
Arrays and scalar values must match exactly, including order and types.
For example, require the search column, linked column and exact catalog
while allowing any title or column labels.

```json
{"kind":"table","search":0,"link":0,"rows":[["Emma","Austen"],["Dune","Herbert"]]}
```

In `benchmark:apps` use `--condition semantic` to apply the repair rules and
check each draft against `task.prompt`. With an adapter and `--attempts 2`,
a rejected draft and the evidence go to the next call as `previous.input`
and `previous.issue`. The adapter supplies the replacement. Compare the
same saved inputs with `--condition declarative-repair` to isolate the
additional check. No browser assertions or reference solutions are used
to infer requirements.
