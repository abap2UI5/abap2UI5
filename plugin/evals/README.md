# Eval suite

Does this plugin make an agent better at abap2UI5? These are the cases that
measure it, for [`claude plugin eval`](https://code.claude.com/docs/en/plugin-evals):
a request the way a developer types it, run in an empty folder twice - once
with the plugin, once without - and graded on what the agent wrote.

| Case | Asks for |
|---|---|
| `hello-app` | the smallest app: an input, a button, a toast |
| `table-search` | a table the class fills, a search field that filters it |
| `row-popup` | a click on a row opens a popup with that row's details |
| `form-save` | a form with four kinds of fields, a check on save |
| `delete-confirm` | a delete behind a confirmation, both answers |
| `two-apps` | navigation to a second app class and back |
| `value-help` | an input with a value help popup |
| `ui5-floor` | a control the oldest supported UI5 release does not have |
| `fix-missing-button` | an existing app with a misspelled control, from the symptom |
| `migrate-old-api` | an app written against the removed API |
| `api-question` | a question whose answer changed with the API |

`hello-app`, `table-search`, `fix-missing-button` and `api-question` carry
the tag `smoke`.

## Run it

From a checkout of abap2UI5/abap2UI5, after `npm ci`:

```
npm run eval:plugin -- --tag smoke
npm run eval:plugin
npm run eval:plugin -- --server ../mcp-server
```

The last one runs the plugin with a checkout of the MCP server instead of
the published package: what a change to the server does to the score, before
it is released. The script (`.github/scripts/plugin-eval.mjs`, its header
has every switch) starts the harness with the switches the cases need, then
puts the abap2UI5 linter on every class a run left behind - the harness has
no grader that runs a program - and writes `summary.md` with score and
linter findings per case and arm.

**Every run is a real model session on your account.** The smoke cases cost
a dollar or two, the suite several; `--max-cost-usd` caps it. One run per
case is noisy - a difference of one grader between two runs of the same
setup is normal, so compare with `--runs 3` before believing a small change.

## A first measurement

2026-12-16, model alias `sonnet`, Claude Code 2.1.348, one run per case and
arm - a reference point, not a benchmark:

| Setup | Score with | Score without | Linter warnings per run, with / without | Plugin arm, whole suite |
|---|---|---|---|---|
| plugin with the published MCP server 1.5.0 | 0.99 | 0.69 | 0.4 / 2.4 | 191 turns, $3.94 |
| plugin with the MCP server at `d9326af` (short tool descriptions, long text behind `tool_help`) | 1.00 | not run | 0.4 / - | 186 turns, $2.77 |

Without the plugin every app came out against the removed API
(`z2ui5_cl_xml_view`, `_bind_edit`), which is what the linter warnings are;
no run in either arm left a linter error. The 0.4 is `ui5-floor`, where the
request itself asks for a control UI5 1.71 does not have and the run says
so. The plugin arm is close to the ceiling, so this suite shows a
regression and the cost of a run rather than a further improvement - harder
cases are what to add next.

## What a case is

One `case.yaml`: the prompt, the tools the run may use, the graders.

- The prompt never names the plugin, its commands or its tools. Both arms
  read the same request; whether the agent reaches for the plugin is part of
  what is measured.
- Graders that ask what the result IS count in both arms: the files exist,
  the class implements `z2ui5_if_app`, the view is built with
  `z2ui5_cl_ui5_view_builder`, nothing of the removed API is left, and one
  `llm` grader per case reads the class against the request. A grader for a
  feature (a search field, a date picker) accepts either API's spelling -
  the old API is counted once, by the grader that is about it.
- Graders that ask whether the plugin's tools were used (`used-the-checks`,
  `ran-the-app`) are `arm: with-only`: reported, not scored.
- A case that starts from an existing class names a `scaffold.sh` that
  writes it - files by heredoc, nothing else.

`npm run check:plugin-eval` checks all of that without a model, in
`npm run gates` and in CI. A new case is a new folder here and a row above.
