# Can an agent build a working abap2UI5 app?

Use this benchmark to compare releases, models or instructions on the same
ten tasks. Each answer runs against the checkout's transpiled ABAP backend
in a fresh Chromium context. Playwright performs the requested interactions.
The [plugin evaluation](../../plugin/evals/README.md) supplies nine original
prompts and separately measures Claude Code with and without the plugin.
The duplicate-delete story lives in `cases.mjs`. The benchmark adds fixed data and UI requirements for repeatable browser tests.

## Blind-50

Use `--suite blind` for a separate, single-attempt evaluation with 50 scenarios.
The historical `standard`, `transfer` and `all` selections stay at 10, 6 and
16 tasks. The new suite exercises six forms, three value helps, three
navigation chains, six calculations, three capacity limits, two counters and
27 table workflows. Some combine filtering, sorting, editing, state changes,
selection, undo and navigation in the same app.

```sh
npm run --silent benchmark:apps -- --suite blind --prompts > prompts.json
npm run --silent benchmark:apps -- --suite blind --input answers --label model-a --out raw.json
npm run --silent benchmark:apps -- --suite blind --input fixed --label model-a-fixed --baseline raw.json --out fixed.json
```

1. Freeze the checkout, UI5 build and reference pack before collecting answers.
   Run the model outside the checkout with only the exported task and any
   declared references. The export contains IDs, ordered class names and
   prompts. Keep the grader, browser traces, comparison reports and other
   submissions out of model context. The runner does not sandbox an adapter.
2. Collect one answer per task in `answers/<id>/1/src/<class>.clas.abap`.
   Use separate sessions and directories for independent repetitions.
   Start the browser grader only after freezing the answers. Missing answers
   count as failures. The blind suite rejects `--attempts` above one.
3. To measure a linter, copy the tree to `fixed` and apply the same verified
   fixes to each copy. Keep the original unchanged. Run the two grading
   commands above. Exit 1 indicates at least one failing app. Keep the report
   and continue with the second pass. Exit 2 indicates a runner error.
4. Report pass counts out of 50 per run, changed files, gains and regressions.
   Keep retries and preflight results separate from the first answer.
   A prompt, browser probe or UI5 version change invalidates the baseline.

The prompts and probes are published for reproducibility. Future runs are
blind only if the agents have had no access to the probes or prior results.
Retire this set for measuring unseen tasks if it has informed training or tuning.

## Start here

Use Node 22 from the repository root. The first command lists the complete
prompts once dependencies are installed. No model subscription is required
to grade existing answers.

```sh
npm ci
npm run --silent benchmark:apps -- --prompts
npm run downport
npm run auto_transpile
npx playwright install chromium
npm run benchmark:smoke
```

The smoke test submits a wrong greeting and repairs it in both conditions.
It passes only if the app renders both times and the repair changes the
outcome. Four additional counterexamples must render and then fail for a
plain birthday input, missing product fields, a missing airport name and a static odometer. CI runs this check on the Chromium job. The static gate
`npm run check:benchmark` verifies task loading, scoring and comparisons.
Neither check measures a model or sends prompts to a provider.

## Give the agent a task

```sh
npm run --silent benchmark:apps -- --prompts --case hello-app
```

Give the agent the returned `prompt` and the documentation you want to test.
Use a fresh workspace for each task. Keep the tests and reference answers
outside the agent's context. Save each complete answer before giving feedback.

| Task | Browser check |
|---|---|
| hello-app | Send two different names and check each toast |
| form-save | Toggle a checkbox, select a date on a real DatePicker, choose a country, reject a blank name, save a valid one |
| table-search | Check each product, category and price before and after filtering and clearing |
| delete-confirm | Cancel deletion of the middle task, then confirm and check the two survivors |
| row-popup | Click two customers and verify each dialog's contact details and close action |
| two-apps | Open two different cities, verify the detail class in the response and return after each |
| value-help | Check each code and name together and select two different airports |
| duplicate-delete | Cancel on C, confirm on B, keep C even though both titles read Write |
| nav-keep-state | Filter, open two cities, check the detail class, preserve the filter on return, then clear it |
| migrate-old-table | Migrate the supplied ABAP, edit a quantity, inspect two rows, save the new total, clear and save zero |

The prompts specify controls, labels and data that the checks rely on. A pass
means the tested flow worked. The checks do not certify every requirement,
SAP activation, accessibility or all UI5 releases.

## Grade saved answers

The input layout is `<folder>/<case>/<attempt>/src/<class>.clas.abap`.
Start at 1 and use consecutive numbers. Include both classes for two-apps and nav-keep-state.
Only the named ABAP files are copied into the temporary build. Each attempt
may also provide `usage.json` beside `src/`, for example `{"tokens":1200}`
for that attempt's combined input and output tokens.

```text
answers/
  hello-app/
    1/src/zcl_eval_hello.clas.abap
    1/usage.json
    2/src/zcl_eval_hello.clas.abap
```

```sh
npm run --silent benchmark:apps -- --case hello-app --label model-A \
  --input answers --attempts 2 --out first.json
```

Omit `--case` for the whole suite. The default limit is one attempt. A run
stops at the first successful attempt per task or the first missing folder.
Missing tasks stay in the denominator. The JSON report goes to stdout and
optionally to a new file. Diagnostics go to stderr. Exit codes are 0 for
all tasks passed, 1 for a measured failure or missing answer and 2 for a
runner error. Keep reports private if diagnostics contain source text.

**Run trusted submissions only.** Transpilation executes code on your machine.
Use a disposable environment without credentials for unreviewed answers.
A separate process and loopback port provide independent runtime state.
They do not sandbox code. Chromium loads the UI5 build pinned in
`node/playwright.config.js` from the CDN by default.

## Automate a run with a model

```sh
npm run --silent benchmark:apps -- --label model-A-guide \
  --adapter /path/to/your-adapter.mjs --input new-answers --attempts 3 --out run.json
```

The adapter is an optional Node program you supply. Each invocation gets
a new attempt directory as its working directory, with an empty `src/`.
Read one JSON object from stdin containing `task` (id, classes and prompt),
`attempt` and `previous` (null initially, then the previous result including
lint rules and failure reason). Write the answer under `src/` and optional
token counts beside it. On a retry, the previous source is under
`../<previous attempt>/src/`. A nonzero adapter exit aborts the run.
See the [fixed-answer adapter](../../tools/app-benchmark/smoke-adapter.mjs)
for the protocol. Set cost limits in your provider. Only an explicit
`--adapter` starts a generator. The input folder must be new in this mode.

## Measure the effect of the guide

Run the same adapter with identical settings in two fresh conditions. This
starts up to twice the number of requests of a single run. Start with one
case and set cost limits before enabling a paid adapter.

```sh
npm run --silent benchmark:pair -- --label model-A --case hello-app \
  --adapter /path/to/your-adapter.mjs --input pair-answers --out pair-reports
```

The adapter receives `condition` and `references` alongside the normal fields.
`unaided` receives an empty object. `guided` receives a map from relative paths
to the app guide, API index, API JSON, recipe catalog, [row action guide](row-actions.md)
and its complete ABAP example. Use a fresh model context for each task and
condition. Supply only those references to the model. The adapter controls
isolation and must keep the grader and other answers out of the model context.
A repair can see the same diagnostics in either condition. Use first attempts
to measure the effect before feedback.

For saved answers omit `--adapter` and put each answer tree below
`pair-answers/unaided/` or `pair-answers/guided/`. Use a new report directory.
The command writes both JSON reports and prints their summaries, per-task
gains and regressions, and the first-pass delta. It runs both sides even if
the first scores zero. Exit 1 means at least one measured failure. Exit 2
signals a runner error. A replay measures the submitted code only.

Each attempt includes `lint.findings` with file, line when supplied, severity,
rule, message and reference. Selected rules include a short example and the
command for the complete recipe. Adapt field names to the actual data.
Compiler feedback prioritizes ABAP diagnostics over stack frames.

## Compare releases

Rebuild after switching revisions. Keep the model, settings, documentation
policy, tasks and attempt budget fixed. Generate fresh answers to measure
the agent experience. Replaying saved answers measures runtime compatibility.
Use several independent runs before drawing conclusions.

```sh
npm run --silent benchmark:apps -- --label model-A-next \
  --input next-answers --attempts 3 --baseline run.json --out next.json
```

The comparison lists improved and regressed tasks and the change in first-pass
count. The runner rejects incompatible task sets, browser checks, UI5 URLs
and attempt limits. Each report records the framework version and Git revision.
Use a clean checkout and keep answers outside it.

- `firstCompile`, `firstRender` and `firstPass` count first attempts that
  transpile, show a page and complete the browser flow respectively.
- `firstPassWithoutErrors` counts first-pass successes with zero lint errors.
- `firstPassRate` and `passRate` range from 0 to 1 across all selected tasks.
  The latter includes repairs. `meanRepairsToPass` counts extra attempts
  among successes only and is null when nothing passed.
- `obsoleteApiTasks` counts tasks with an obsolete or removed API linter
  finding on any attempt. Lint findings stay separate from functional success.
- `meanTokens` sums tokens through the final graded attempt for each task
  with complete usage data. `tasksWithTokenCounts` gives the sample size.
  Missing usage stays unknown.

## Test transfer to new requirements

The default suite keeps the original ten tasks and their suite identifier.
Use `--suite transfer` for six additional tasks, or `--suite all` for both.
The additional checks cover totals from two order quantities, customer
validation after errors, filtering and sorting with multiple selections,
a three-app return path, undo after deletion, and migrating a legacy counter.
Keep browser assertions, other submissions and reference answers outside
the model's context. Public tasks can be learned over time. Reserve fresh
variants for independent evaluations.

```sh
npm run --silent benchmark:apps -- --prompts --suite transfer
npm run --silent benchmark:apps -- --condition focused --suite all --label model-A --input answers
npm run --silent benchmark:study -- --runs 5 --label model-A --input trials --out reports
```

The `focused` condition supplies just `references["starter.txt"]` for the
current task. It contains the [generated starter](first-pass.md), relevant
rules and signatures. `referenceTokens` counts that text with o200k_base
and stays separate from provider-reported usage. For saved submissions
this is the expected reference size. It cannot verify what a model read.

The study command defaults to `--suite all --condition focused`. Supply
independent trials as `trials/1/<id>/1/src/...` through `trials/5/...`.
The outer number changes the session. The inner number is an attempt within
that session. The summary keeps missing tasks in the denominator. It groups
results by task and reports the maximum and mean measured reference sizes.
Use a fresh output directory. With an explicit adapter the input directory
must be new and `--runs` must be explicit. Five runs of 16 tasks with one
attempt mean 80 requests per model. Keep cost limits in the adapter.

To measure local self-checking separately, preserve the unmodified first
answer in `<id>/1/src/`. Before the adapter returns, optionally run the
preflight in an isolated environment and save the complete revised app in
`<id>/1/preflight/src/`. The runner grades this snapshot independently.
The study counts it in `afterPreflight` only. Omitted snapshots remain
unmeasured. Attempts 2 and later are repairs after benchmark feedback.
A replay cannot enforce this ordering, so record the generation protocol.
