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
| `wizard-order` | three steps, a check per step, back keeps the values, submit resets |
| `master-detail-edit` | a list and a detail form: edit, a checked save that writes back, a cancel that restores |
| `table-many-rows` | 500 generated rows: sort both ways, a region filter, a count, paging |
| `popover-details` | an info button per row, a popover anchored to that button |
| `timer-counter` | a counter the server refreshes every two seconds, stop and start |
| `csv-upload-download` | a CSV file into a table, and back out as a file |
| `nav-keep-state` | two apps; back returns to the filtered list exactly as it was |
| `unit-tested-price` | a calculation with discount tiers and its ABAP Unit tests |
| `header-buttons-171` | header buttons left and right with an info icon, on UI5 1.71 (two traps of the `ui5-check` skill) |
| `fix-two-causes` | one symptom, two faults (a misspelled property and an event name), and the proof that it works now |
| `migrate-old-table` | a table app of an old release - editable rows, a popup per row, an event argument |
| `db-table-list` | a list over a table of the project, seen with data - without the app writing into the table |

`hello-app`, `table-search`, `fix-missing-button` and `api-question` carry
the tag `smoke`. The first eleven are the baseline of the first measurement
and stay as they were measured; the twelve below them carry the tag `hard`
(`--tag hard`), so the two sets can be compared on their own.

## Run it

From a checkout of abap2UI5/abap2UI5, after `npm ci`:

```
npm run eval:plugin -- --tag smoke
npm run eval:plugin
npm run eval:plugin -- --server ../mcp-server
```

The last one runs the plugin with a checkout of the MCP server instead of
the published package: what a change to the server does to the score, before
it is released (on the npm backend: a checkout beside this one would
otherwise take this checkout as its backend, a full build per run). The script (`.github/scripts/plugin-eval.mjs`, its header
has every switch) starts the harness with the switches the cases need, then
does what the harness cannot - it has no grader that runs a program - to
every class a run left behind, from a copy outside the run's folder:

- **lint**: the abap2UI5 linter's static check, errors and warnings;
- **boot**: the MCP server's `verify_project` - deploy, build, the run's own
  unit tests, and the boot of the class the prompt names first. A boot that
  the server calls fine but where a UI5 module failed to load (a control
  name UI5 does not have) counts as not booted. It tells whether the app
  STARTS, not whether its events do what was asked - that is still the
  graders' job.

`summary.md` has score, boot share and linter findings per case and arm.
`--again --out <dir>` lints and boots the runs of an earlier `--keep` run
once more without running a model.

Every run's MCP server gets a port of its own
(`.github/scripts/plugin-eval-launch.mjs`): two runs at once, or an
interactive session, otherwise share port 3000, and a run whose backend
cannot start is scored on the machine, not on the plugin.

**Every run is a real model session on your account.** The smoke cases cost
a dollar or two, the hard cases about seven with both arms; `--max-cost-usd`
caps it. One run per case is noisy - a difference of one grader between two
runs of the same setup is normal. **To compare two setups** (a skill or hook
change, a server checkout, another judge), run both with the same `--case`
or `--tag`, `--runs 3` and, when only the plugin arm changes,
`--ablation none`, and compare the means and the per-grader counts, not one
run.

## The judge

The `llm` graders are judged by `sonnet` (`--judge-model` to change it).
The harness's default, `haiku`, was re-judged against it on the 26 judged
results of the first hard run, three votes each
(`.github/scripts/plugin-eval-rejudge.mjs <results dir>`, $0.80):

| judge | same verdict in all three votes | majority agrees with the recorded verdict |
|---|---|---|
| haiku | 21 of 26 | 23 of 26 |
| sonnet | 23 of 26 | 25 of 26 |

The difference that decided it: on `fix-two-causes`, whose plugin run had
started the fixed app and fired the event, haiku failed
`evidence-not-belief` in all three votes, sonnet passed it in all three.
The remaining splits (one vote in three) are on criteria that leave room -
a cancel that restores, a popover anchored "to the pressed button" - which
is what three runs per case absorb; criteria were tightened where a split
showed a wrong criterion (`timer-counter` named only a timer the backend
renews, not `timer_set`, which repeats by itself).

## The first measurement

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

## The hard cases and the boot pass

2026-12-16, model alias `sonnet`, Claude Code 2.1.348, the published MCP
server 1.5.0, one run per case and arm (the judge then still `haiku`;
`timer-counter` and `migrate-old-table` as re-graded after the criteria
fixes named above and below):

| Setup | Score with | Score without | Boots with | Boots without | Linter warnings per run, with / without | Plugin arm, per run |
|---|---|---|---|---|---|---|
| the ten build and fix cases of `--tag hard` | 1.00 | 0.70 | 10 of 10 | 1 of 10 | 0.0 / 3.2 | 27 turns, $0.62 |
| `migrate-old-api`, `migrate-old-table` | 1.00 | 0.50 | 2 of 2 | 0 of 2 | 0.0 / 3.0 | 30 turns, $0.53 |

The hard cases did not bring the plugin arm below the ceiling of its
graders: every plugin run met every grader once the two grader mistakes
were fixed (`timer-counter` did not know `timer_set`; `migrate-old-table`
asked for `popup_destroy` where the run closed the popup with
`follow_up_action( cs_event-popup_close )`, the idiom `build-an-app`
recommends). What they show is the boot pass: without the plugin, 1 app
of 12 starts in the local backend - the rest do not compile, because they
call `_bind_edit`, `view_model_update` or a `check_initialized` flag that
the current API does not have, and one fails at its first request. The
graders read those classes as plausible ABAP; the build does not.

A run that fixes something has to run it afterwards. `fix-missing-button`,
plugin arm only, three runs per setup:

| Setup | Score | Ran the app after the fix | $ per run |
|---|---|---|---|
| before | 0.83 | 0 of 3 | 0.06 |
| `build-an-app` says "a fix is run before it is reported" | 0.83 | 0 of 3 | 0.06 |
| the lint hook says it once per session after the first edit of an app class | 1.00 | 3 of 3 | 0.14 |

The skill sentence changed nothing: an agent that sees the misspelled
control fixes it and stops, and never loads a skill. The hook's line
arrives right after the edit, and every run then started the app.
`fix-two-causes` ran the app and fired the event in 3 of 3 runs in every
setup - its second cause only shows when the app runs, so the case did
not separate them.

## With the MCP server 1.6.0

2026-12-16, the plugin of this branch (new-app ends with `verify_app {
ui5: "both", a11y: true }` and writes test rows with `test_data`) against
the published server 1.6.0, plugin arm only, one run per case, judge
`sonnet`:

| Setup | Score | Boots | Plugin arm, per run |
|---|---|---|---|
| the twelve `hard` cases | 0.98 | 12 of 12 | 31 turns, $0.61 |

- 9 of the 12 runs ended with `ui5: "both"` and `a11y: true`, and
  `db-table-list` wrote its rows with `test_data` - in its first run, with
  the rows file still beside the table in `src/`, the agent asked whether
  it may write one instead (score 0.88); the server now writes the rows to
  `data/` beside the project folder.
- 10 of 14 runs met a defect of 1.6.0: the CDN listed 1.71.83 before it
  served it, so every `"oldest"` run answered "UI5 did not load"; one agent
  asked for `"1.71.0"`, which the CDN no longer has. Both are fixed for the
  next server release (the newest patch the CDN serves; an unserved
  release refused with the way out). The turns a run spent on it are in
  the 31.
- The three cases below 1.00 (`table-many-rows` without `growing`,
  `popover-details`, `migrate-old-table`) were 1.00 in the first hard run:
  one run each, not yet a regression - `--runs 3` before believing it.

## Three runs per case, MCP server 1.6.1

2026-12-17, the plugin of `main` against the published server 1.6.1, plugin
arm only, three runs per case, judge `sonnet`, $21.47 for the 36 runs:

| Setup | Score | Boots | Plugin arm, per run |
|---|---|---|---|
| the twelve `hard` cases, 3 runs each | 0.98 | 36 of 36 | 28 turns, $0.62 |

- 30 of 36 runs ended with `ui5` and `a11y`; none met "UI5 did not load"
  (the 1.71 defect of 1.6.0, 10 of 14 runs the day before). The release
  that ran as `"oldest"` was 1.71.83 - the CDN served it by then.
- `db-table-list`: 1.00 in all three runs (0.88 in the first measurement,
  when the rows file would have gone into `src/`).
- The two cases that stayed below 1.00 in all runs were the graders, not
  the agent: `migrate-old-table`'s llm grader failed 3 of 3 runs that a
  judge reading the whole class passes (the harness itself warns that
  judges are noisy on long inputs - this class is some 8,000 characters),
  and `table-many-rows` asked for `growing` where two runs paged in the
  backend with a More button, which the request allows. Both are regex
  graders now - checked against these six runs (all pass) and the old-API
  fixture (still fails) without a model; their scores from before are not
  comparable with the next run.
- `popover-details` split one vote of three (`right-row-right-place`).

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
