# Can an agent build a working abap2UI5 app?

Use this benchmark to compare releases, models or instructions on the same
seven tasks. Each answer runs against the checkout's transpiled ABAP backend
in a fresh Chromium context. Playwright performs the requested interactions.
The [plugin evaluation](../../plugin/evals/README.md) supplies the original
prompts and separately measures Claude Code with and without the plugin.
The benchmark adds fixed data and UI requirements for repeatable browser tests.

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

The smoke test deliberately submits a wrong greeting, then repairs it.
It passes only if the app renders both times and the repair changes the
outcome. CI runs this check on the Chromium job. The static gate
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
| form-save | Toggle a checkbox, check the date field, choose a country, reject a blank name, save a valid one |
| table-search | Check the six products, narrow to two matches, then one, then restore all six |
| delete-confirm | Cancel deletion of the middle task, then confirm and check the two survivors |
| row-popup | Click two customers and verify each dialog's contact details and close action |
| two-apps | Open two different cities, verify the detail class in the response and return after each |
| value-help | Open the airport picker twice and verify both selected codes in the input |

The prompts specify controls, labels and data that the checks rely on. A pass
means the tested flow worked. The checks do not certify every requirement,
SAP activation, accessibility or all UI5 releases.

## Grade saved answers

The input layout is `<folder>/<case>/<attempt>/src/<class>.clas.abap`.
Start at 1 and use consecutive numbers. Include both classes for two-apps.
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
- `firstPassRate` and `passRate` range from 0 to 1 across all selected tasks.
  The latter includes repairs. `meanRepairsToPass` counts extra attempts
  among successes only and is null when nothing passed.
- `obsoleteApiTasks` counts tasks with an obsolete or removed API linter
  finding on any attempt. Lint findings stay separate from functional success.
- `meanTokens` sums tokens through the final graded attempt for each task
  with complete usage data. `tasksWithTokenCounts` gives the sample size.
  Missing usage stays unknown.
