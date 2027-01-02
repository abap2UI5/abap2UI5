# Repository map — what lives in which directory

> Extracted from `AGENTS.md`, which points here. It is reference material: an
> agent needs it once it knows it has to look something up, not before, and
> AGENTS.md is loaded into every session. Every fact below was in that file
> unchanged; the `src/` tree itself stays there, because it is what a reader
> needs to place a change at all.

## Directories

| Directory | Purpose |
|---|---|
| `bundle/` | Frontend tooling (`package.json`, `ui5.yaml`, `eslint.config.mjs`, `.prettierrc`, `.editorconfig`) |
| `bundle/webapp/` | UI5 frontend source — the full module inventory is its own section below: "The frontend module inventory" |
| `bundle/tail/` | `embed.js`, the end of the frontend bundle: the module `z2ui5/embed` a host finds the bundle by, with the installation's settings and `create( )` - defined by name when the script runs, so it is no preloaded module of `bundle/webapp` |
| `app_source/` | The minimal UI5 app that runs abap2UI5 - a standard `index.html`, the component `z2ui5` with the launchpad entries, one view with one `z2ui5.embed.Container`, the control as the npm dependency `@abap2ui5/embed-control` (under `thirdparty/z2ui5/embed/`). The page the HTTP service answers a GET with is a variant of it (`src/01/03`), the BSP `Z2UI5` the whole of it (`src/03/02`), both written by `tools/app2abap/trans2abap.js` with the control from the pinned checkout in `tools/deps/`; see `app_source/README.md` |
| `node/srv/` | The entry point of `@abap2ui5/node-runtime`, the dev server and the test apps of the browser tests - see [`node/srv/`](#nodesrv) below |
| `node/setup/` | `abap_transpile.json` (transpiler config), `setup.mjs` (SQLite bootstrap for Node unit tests), `fetch-deps.mjs` (materializes the sha-pinned git dependencies: the three libs of abaplint and the transpiler under `node/deps/`, and abap2UI5-addons/embed-ui5-control - the control the generator copies into the page and the BSP - under `tools/deps/`), `downport-fix.mjs` (the portable in-place rewrites and checks `npm run downport` applies — `assert-bool`, `check-702` — and `abaplintpathfix`), `require-transpiled.mjs` (guard that tells `npm run unit`/`npm test` the transpiled tree is missing instead of letting node answer MODULE_NOT_FOUND), `own-apps.mjs` (packed as the bin `abap2ui5-own-apps` of `@abap2ui5/node-runtime`, deprecated: a host's own classes out of a transpile's output, their imports pointed at the package), `transpile.mjs` (packed as the bin `abap2ui5-transpile`: the framework and a host's classes in one transpile, into an output with its own `host.mjs`), `pack-backend.mjs` (packs `node/downport`, `node/output` and `node/deps` plus a `backend-manifest.json` into the `backend-<version>.tar.gz` release asset `backend-prebuilt.yaml` attaches — a contract `abap2UI5/mcp-server` reads) |
| `node/tests/` | Playwright browser tests (`e2e/`) and the JS unit specs - see [`node/tests/`](#nodetests) below |
| `node/tests-examples/` | Playwright example specs and performance benchmarks (reference material, not run in CI) — `modelUpdate.bench.spec.js` measures the model-update strategies and documents its own setup; run via `node/playwright-bench.config.js`. `rowsRoundtrip.bench.mjs` is plain Node (`node node/tests-examples/rowsRoundtrip.bench.mjs [rows ...]`): what one table of n rows costs a roundtrip of the transpiled framework on `@abaplint/runtime` (`--delta` the event carrying one edited cell as the frontend sends it, `--als` inside an AsyncLocalStorage context, as CAP runs a request) |
| `docs/agents/` | The reference material `AGENTS.md` points at rather than carries: `building-apps.md` — the in-repo app-building guide (gated by `npm run check:guide`, and mirrored into `app-template` — whole as its `build-an-app` skill's `references/building-apps.md`, the passages marked `<!-- essentials:… -->` as the essentials in its `AGENTS.md` — which `npm run check:shared` holds to it); `repository-map.md` — this file; `ci-workflows.md` — what every workflow does, plus the two deliveries of the transpiled backend (`@abap2ui5/node-runtime`); `test-inventory.md` — which frontend module has which JS unit spec; `architecture-seams.md` — the swappable draft store and serializer and the codepage fallback; `decisions.md` — the design decisions AGENTS.md keeps only the prohibition of; `api-snapshot-exceptions.md` — the recorded rule-5 exceptions |
| `docs/` | `concepts/` — designs for what abap2UI5 does not do yet, each with its first cut and what it must not become, deleted when it ships or is decided against; `review.md` — the review pack; `accessibility.md`, `security.md`, `verified-on.md`; `removal-plan.md` — the standing checklist of everything obsolete: what replaces it, what breaks, and what has to happen first. Read it before removing any compatibility symbol, and tick the box in the same PR |
| `.claude/skills/` | The four catalogues, by audience: `build-an-app` (how to write an app **with** abap2UI5 — the `docs/agents/building-apps.md` guide), `abap-check` (every **ABAP** problem a green CI misses — abapGit round trip, activation, extended check, downport, runtime), `ui5-check` (every **UI5** problem a green CI misses — post-1.71 names, version-sensitive layout, views that fail to load, CSP traps; also the staging area for the [abap2UI5 linter](https://github.com/abap2UI5/linter), so each entry says what a rule would need to decide it). `view-chain-layout` (the layout rules for a builder chain — one call per line, four spaces per level, the `end( )` column, which `factory( )` shape goes with which chain shape; the rules the abap2UI5-linter's `chain-house-layout` checks — `npm run check:abap2ui5`; the same file is in all three sample repositories). Build with the first two, check with the other two. All four also ship to app developers in the Claude Code plugin (`plugin/`, below) |
| `.claude-plugin/` | `marketplace.json` — this repository as a Claude Code plugin marketplace named `abap2ui5`, listing the one plugin `abap2ui5` at `./plugin`. An app developer runs `/plugin marketplace add abap2UI5/abap2UI5` and `/plugin install abap2ui5@abap2ui5` and has the skills and the MCP server; nobody working on the framework is affected by it. Only the marketplace file lives here — the plugin is the next row |
| `plugin/` | The Claude Code plugin that marketplace installs - generated copies of the skills and the guide, hand-written commands, subagent and hook - see [`plugin/`](#plugin) below |
| `plugin-copilot/` | The same plugin for GitHub Copilot (`copilot plugin install abap2UI5/abap2UI5:plugin-copilot`, the CLI's legacy plugin format). **Everything but `README.md` is generated** by `npm run plugin` and gated by `npm run check:plugin`: `skills/` (identical to the root `skills/`), `plugin.json` and `.mcp.json` (the MCP server, stdio, from `plugin/.claude-plugin/plugin.json`), `agents/abap2ui5-reviewer.agent.md` (a Copilot custom agent) from `plugin/agents/`, and the nine commands twice from `plugin/commands/` - `commands/abap2ui5-<cmd>.md` for the CLI and `prompts/abap2ui5-<cmd>.prompt.md` as VS Code prompt files. The generator translates rather than copies: Claude Code tool names to Copilot's aliases (a scoped `Bash(...)` is dropped from a CLI command's `allowed-tools`, which pre-approves, rather than widened to the whole shell), `mcp__plugin_abap2ui5_abap2ui5__<tool>` to `abap2ui5/<tool>`, `/abap2ui5:<cmd>` to `/abap2ui5-<cmd>`, `$ARGUMENTS`, and the `${CLAUDE_PLUGIN_ROOT}` sentences as declared deviations; a Claude-only token left after that fails the run. No hook - Claude Code's PostToolUse contract has no Copilot twin here. `npm run check:plugin-formats` (`.github/scripts/plugin-formats.test.mjs`) parses every generated frontmatter and JSON file the way the consumers do |
| `skills/` | The four skills of `.claude/skills/` in the open Agent Skills format, where `npx skills add abap2UI5/abap2UI5` finds them. **Everything but `README.md` is generated** by `npm run plugin` and gated by `npm run check:plugin`: each `SKILL.md` gains `license` and `metadata` in the frontmatter, and `build-an-app` carries the app guide as `references/building-apps.md`. Nothing here is read by an agent working on the framework - that is `.claude/skills/`, the source |
| `backlog/` | The stock of things to file, in four backlogs by where they get filed: `OPEN-ABAP.md` (`open-abap/open-abap-core`, `abaplint/transpiler`), `ABAPLINT.md`, `ABAP2UI5-LINTER.md` and `ABAP2UI5.md` (this repository). All four are **generated** from `backlog/items/<id>.md` — `npm run backlog`, gated by `npm run check:backlog` — and each item is written to be pasted into an issue as it stands. A skill section names what it put in the stock with a `**Backlog:**` line, so the analysis stays next to the defect and the backlog fills itself; converting an item into an issue stays a human step, and when the upstream PR merges (or the issue is closed as fixed) the item is set to `state: done` with a `done:` date instead of being deleted (narrowed first if part of it is still open). The same run writes `backlog/ISSUE.md`, the body of the public tracking issue abaplint/abaplint#4873, where done items are ticked: after any change to `backlog/items/`, run `npm run backlog` and replace that issue's body with `backlog/ISSUE.md` (GitHub issue update API, edited as the maintainer). Details in `backlog/README.md` |
| `tools/` | Everything that **generates** an artefact, in one place — `app2abap/` (→ the embedded ABAP constants in `src/01/03/` out of `bundle/webapp/` and `app_source/webapp/`, and the BSP `Z2UI5` of `src/03/02/` out of the latter), `bsp/` (`@abap2ui5/bsp`, published to npm: a UI5 app as an abapGit BSP and back, what that BSP is written with), `build-cloud.mjs` (the tree of the branch `cloud`, into the git-ignored `tools/out/cloud`), `bsp_rename/` (the deployment identity of `src/03` for a parallel install - what `.github/scripts/rename-service.mjs` renames it with), `sbom.mjs` (the CycloneDX bill of materials `release.yaml` attaches to every release) — and beside the generators `agent.mjs` / `agent-data.mjs` with `agent/` (the offline lookup and generation CLIs AGENTS.md opens with, and the `npm run agent:*` checks) and `app-benchmark/` (`npm run benchmark:*`). The legacy-free UI5 2.x bootstrap patch `app2app_v2/`, its guard `check-v2-sdk.mjs` and the former BSP generator `app2bsp/` are deleted (`docs/agents/decisions.md`). Not to be confused with `.github/scripts/`, which are CI gates: they read the repository and answer yes or no, they do not produce deliverables. Details in `tools/README.md` |
| `cloud/` | What the branch `cloud` carries that `main` does not — data, not code: `src/03/` (the HTTP service `Z2UI5`, its handler `z2ui5_cl_ui5_icf_handler` on `if_http_service_extension`, the IAM app and business catalog; takes the place of `src/03` on that branch, linted where it lives by `abap_service_cloud.jsonc`) and `README.md` (the branch's front page). Until 2026-11 this was `frontend/abap/cloud`, shipped into the branch `cloud_new` of abap2UI5/frontend; `frontend/abap/standard` is `src/03/01` now, and `frontend/embed` went - `app_source/` is the app |
| `.github/workflows/` | CI/CD workflows (see below) |
| `.github/scripts/` | The CI gates and generators - see [`.github/scripts/`](#githubscripts) below |
| `.github/abaplint/` | Target-specific abaplint configs: `abap_702.jsonc`, `abap_cloud.jsonc`, `abap_service.jsonc`, `abap_service_cloud.jsonc`, `rename.jsonc` (namespace rename, used by both the `build-rename` workflow and the `abaplint` PR gate; placeholder prefix `znamespace_`, replaced by `<name>_` or `/<namespace>/`) |
| `.github/shared/` | Files this repository is the SOURCE of for the whole ecosystem — `agents-metadata.md`, the metadata convention `samples`, `samples-controls` and `samples-stack` each carry inside their `AGENTS.md` (a shared file needs one owner and this is the repository the others already depend on; `shared-file-gate.mjs` is what notices when a copy stops matching), `rename.mjs` and `update-deps.mjs`, the namespace rename and the monthly dependency update some twenty addons and corpora carry under `.github/scripts/` or `scripts/` (whole files, pulled by each consumer - the addons in rap-runtime's `addon-bump-deps.yaml`, the rest by `sync-shared.yaml` or their own `bump-deps.yaml`; this repository runs `update-deps.mjs` from here and tests both in `.github/scripts/shared-scripts.test.mjs`, while its own rename is `.github/scripts/rename-run.mjs`, which runs `.github/abaplint/rename.jsonc` from a copy at the root so the output stays `.github/abaplint/output/src` in every `@abaplint/cli`), and `CONVENTIONS.md`, the rules every repository follows — repository roles, workflow and npm-script naming, toolchain versions, which documentation files exist, commit style and the ABAP naming segments. Unlike the rest of this folder, `CONVENTIONS.md` binds this repository too; it exists because the same job carried three names across sibling repositories and `npm run check` ran a different set of steps than CI in three of them Also here: `linter-manifest.json`, **generated** (`npm run linter-manifest`, gated by `check:linter-manifest`) — the closed sets `@abap2ui5/linter` mirrors, read from their sources by `.github/scripts/generate-linter-manifest.mjs` so the linter reads a file instead of parsing this repository; change a whitelist in `core/actions/`, a formatter, a companion control's metadata, `cs_event` or the object layout and the file changes with it |
| `tools/app2abap/` | `trans2abap.js` — turns `bundle/webapp/*` and `app_source/webapp/*` into the five generated classes of `src/01/03/`: one per text the node serves (`z2ui5_cl_ui5f_bundle` the frontend bundle, `_devtools` the devtools bundle, `_cc` the custom controls bundle, `_page` the page's inline script) and the facade `z2ui5_cl_ui5f_preload` the handler asks, with the hashes taken over those texts. Each text is cut into literals of at most 200 characters and into part methods of 2000 lines, so neither a long source line nor the size of the bundle reaches an ABAP limit. Until 2026-11-13 it wrote one class per file (about 140) |
| `.github/actions/` | `setup` — composite action every job starts from: the Node version, the pinned `actions/setup-node` sha and the `npm ci` / `npm --prefix bundle ci` / `npm run deps` installs, in one place instead of copied into every workflow (inputs `npm-ci`, `app-npm-ci`, `deps`, `cache`, `save-cache`; `deps` implies `npm-ci`; `save-cache: "false"` restores and never saves - for `autofix.yaml`, which runs a pull request's code in main's cache scope and takes this action from the default branch for that reason). Checkout stays with the caller — a local action needs the repository on disk first. `report-scheduled-failure` — opens/updates an issue when a scheduled workflow fails (used by every scheduled workflow but `codeql.yaml`: `auto_abaplint_fix.yaml`, `backlog-filed.yaml`, `bump-deps.yaml`, `coverage.yaml` and `npm-audit.yaml`; `ecosystem-canary.yaml` keeps one issue of its own with the report as its body, the same find-by-title pattern) |
| `.github/ecosystem.json` | The dependency map of the ecosystem (see "Related repositories") - data for `ecosystem-map.mjs`, `ecosystem-canary.mjs` and `release-ecosystem.mjs` under `.github/scripts/`, which share its reader `.github/scripts/lib/ecosystem-map.mjs` |
| `.github/cleaner-profile.cfj` | ABAP Cleaner profile (SAP ABAP Cleaner tool configuration for automated code cleanup) |

## The four largest directories, file by file

### `node/srv/`

The host of the transpiled framework and the dev server:

- `host.mjs` (the entry point of the npm package `@abap2ui5/node-runtime`: `hostcore.mjs` - `initialize()`, `createHandler()`, `createApp()`, `serve()`, `exclusive()`, `withSession()`, `sweepDrafts()` - bound to `node/output` through `framework.mjs`, after `claim.mjs` claimed the process; the `host.mjs` `abap2ui5-transpile` writes binds the same exports to a host's own output)
- `express.mjs` (dev server on port 3000, through `host.mjs`)
- `accelerate.mjs` (`accelerate()`, which installs nothing since `@abaplint/runtime` 2.13.96 made LOOP ... WHERE over a sorted primary key and CP linear, and is kept for the hosts that call it)
- `compress.mjs` (the gzip middleware `createApp()` puts in front - what the framework asks the ICF for)
- `zcl_sicf.clas.abap` (reference ICF handler impl — ~15 lines; real apps follow the same pattern)
- `zcl_serializer_live.clas.abap` (the draft serializer `host.mjs` installs: the draft row carries an id, the container stays live behind it - see `docs/agents/architecture-seams.md`)

The `zcl_tst_*` test apps used by the browser tests - all copied into `node/downport/` during `auto_transpile`, and all but `zcl_sicf` and `zcl_serializer_live` left out of the npm package `@abap2ui5/node-runtime` (`node/setup/pack-npm.mjs`):

- `zcl_tst_exit` (a host's own user exit, behind the unit spec `hostSeams.spec.js`)
- the `zcl_tst_nav_*` navigation apps
- `zcl_tst_focus` (the SET_FOCUS-after-re-render app behind `focus-after-enable.spec.js`)
- `zcl_tst_msgbox` (a message box with details, behind `message-box-details.spec.js`)
- `zcl_tst_stack_a` / `zcl_tst_stack_b` (the app-stack flow of samples 024/025, one hop with a `WAIT` in it, behind the unit spec `concurrency.spec.js`)
- `zcl_tst_sticky` / `zcl_tst_sticky_callee` (a stateful app counting in its session, and the app it calls from inside it, behind the unit spec `sessions.spec.js`)
- `zcl_tst_popup_app` / `zcl_tst_popup_bind` (behind `popup-binding.spec.js`)
- `zcl_tst_host` / `zcl_tst_sub_a` / `zcl_tst_sub_b` (behind `subapp-roundtrip.spec.js`)
- `zcl_tst_layout` (the helper object the two sub-apps keep in an attribute)
- `zcl_tst_delta` (the model delta of `roundtrip.spec.js`)
- `zcl_tst_row_actions` (rows with the same title, behind `row-actions.spec.js`)
- `zcl_tst_timer` (START_TIMER, behind `timer-no-busy.spec.js` and `timer-repeat.spec.js`)
- `zcl_tst_timer_set` (`client->timer_set( )`, behind `timer-set.spec.js`)
- `zcl_tst_cc` / `zcl_tst_cci` (custom and community controls, behind `cc-bundle.spec.js` and `cci-bundle.spec.js`)
- `zcl_tst_table` (a view with one `sap.ui.table.Table`, behind `library-preload.spec.js`)
- `zcl_tst_anim_*` (behind `page-transition.spec.js`; the same page-transition demo ships as `Z2UI5_CL_SMP_APP_531` in abap2UI5/samples)

### `node/tests/`

Browser tests in `e2e/`, run via `node/playwright.config.js` against the dev server - offline, with `UI5_PINNED_RESOURCES` pointing at a local OpenUI5 `resources/` tree, see `e2e/fixtures.js`:

- `example.spec.js` shell smoke test
- `roundtrip.spec.js` POST/draft wire contract
- `lib-sanitizer.spec.js` XSS regression tests for `Lib.sanitizeMessageDetails`
- `error-view.spec.js` fatal-error overlay accessibility/focus/Retry tests
- `nav-back-forward.spec.js` browser history navigation
- `focus-after-enable.spec.js` SET_FOCUS retry after a re-render
- `popup-binding.spec.js` bindings inside a popup
- `subapp-roundtrip.spec.js` a host app with sub-apps
- `two-components.spec.js` two z2ui5.Component instances side by side on one page, each on its own context
- `embedded.spec.js` the frontend in a host page of its own through the real control (the pinned copy of abap2UI5-addons/embed-ui5-control under `tools/deps/`) - what an embedded app may do to a page it does not own, and what the control does for its host: another app, restart, a new height, a refused endpoint, a backend without the bundle
- `page-transition.spec.js` the animated MAIN view change and the plain swap keeping the old page up until the new one is in, against the `zcl_tst_anim_*` apps of `node/srv/`
- `library-preload.spec.js` the library a view names arriving as its preload bundle and not module by module (`zcl_tst_table`)
- `devtools-bundle.spec.js` the developer tools loaded on the first Ctrl+F12 through `?z2ui5-bundle=devtools` and never on a plain start
- `cc-bundle.spec.js` the custom controls loaded through `?z2ui5-bundle=cc` by the first view that names one - a popup, a nested view, the first MAIN view - exactly once and never on a page without one (`zcl_tst_cc`)
- `cci-bundle.spec.js` the community controls (`z2ui5_cci`) loaded by control through `?z2ui5-bundle=cci`, each once (`zcl_tst_cci`)
- `html-frame.spec.js` `cc/HTMLFrame.js` under the page's CSP: styles kept, inline scripts refused, `sapevent:` links and forms as the event
- `renamed-installation.spec.js` an original and a renamed installation side by side on one page, each on its own modules
- `start-failed.spec.js` a bundle that does not load leaves a message on the page instead of an empty one
- `row-actions.spec.js` two rows with the same title, each opening its own dialog
- `timer-no-busy.spec.js`, `timer-repeat.spec.js`, `timer-set.spec.js` START_TIMER without the busy indicator, a repeating timer, and a timer declared with `timer_set( )`
- `message-box-details.spec.js` the details of a message box shown unfolded - their text on screen, on 1.144 and on 1.71
- `future-fatal.spec.js` no `[FUTURE FATAL]` log entry (what the next major UI5 release turns into an exception) while the start app boots and an event roundtrip runs, on the pinned 1.144

Plus JS unit specs (`*.spec.js` — see the spec-to-module mapping in `docs/agents/test-inventory.md`) that load the **real** `bundle/webapp` modules via `loadModule.js` (stubbed `sap.ui.define`, stubbable dependencies); run them without a browser via `npx playwright test -c node/playwright-unit.config.js` (the unit config ignores `e2e/`).

### `plugin/`

- The Claude Code plugin that marketplace installs. `skills/` (the four skills of `.claude/skills/`) and `docs/agents/building-apps.md` (the guide `build-an-app` points at) are **generated copies** — `npm run plugin` writes them, `npm run check:plugin` fails a pull request whose copy is stale, so a skill edit is followed by `npm run plugin`.
- Hand-written: `.claude-plugin/plugin.json`, `README.md`, the nine slash commands `commands/{new-app,from-mockup,check,debug,migrate,show,add-ai,find-sample,explain}.md` (`/abap2ui5:new-app` and so on), the read-only subagent `agents/abap2ui5-reviewer.md` and the PostToolUse hook `hooks/hooks.json` with its script `hooks/lint-abap-class.mjs` and the preview state it imports, `hooks/preview-state.mjs` (once, at the first edit of a class, that a page `/abap2ui5:show` published from that project is stale) (the linter's static check on every edited `*.clas.abap`, only where the user's project has `@abap2ui5/linter` installed, silent otherwise - a project that has an `abap2ui5lint.jsonc` and no installed linter is checked with the copy in npm's npx cache, or told once that it was not; tested with hook payloads by `.github/scripts/plugin-hook.test.mjs`, `npm run check:plugin-hook`) — each named in the generator's `HAND_WRITTEN` set, because any other file under `plugin/` fails `check:plugin`.
- `evals/` is the plugin's eval suite for `claude plugin eval` (hand-written as a whole, named by prefix in the generator): twenty-three `case.yaml` requests (the first eleven a stable baseline, twelve harder ones tagged `hard`), five with a `scaffold.sh`, each run with and without the plugin. `npm run eval:plugin` (`.github/scripts/plugin-eval.mjs`) starts a run with the switches the cases need - `--scaffold`, the real MCP server (started per run through `plugin-eval-launch.mjs` on a port of its own), `Write`/`Edit` and the server's tools, no shell - then lints every class a run left behind with `@abap2ui5/linter`, boots it in the local backend with the MCP server's `verify_project` (and runs its unit tests), and writes `summary.md` under `test-results/plugin-eval/`; `--server <checkout>` swaps the published MCP server for a checkout. A run costs model usage, so it is **not** in `npm run gates`; the cases' shape and the runner's arithmetic are (`plugin-eval.test.mjs`, `npm run check:plugin-eval`).
- Commands rather than plugin skills because `plugin/skills/` is the generator's output; they call the MCP tools as `mcp__plugin_abap2ui5_abap2ui5__<tool>` and say what to do without the server.
- The manifest has no `version` on purpose (`claude plugin validate` warns about it): without one Claude Code takes the commit as the version, so a user's update follows `main` rather than a number somebody has to remember to raise.
- The manifest registers the [MCP server](https://github.com/abap2UI5/mcp-server) inline (stdio, `npx --yes -p @abap2ui5/mcp-server abap2ui5-mcp`) - what a user's project gets. The `.mcp.json` at the repository root registers the same server for a session in this checkout only (see "Root files")
- A folder of its own rather than the repository root because Claude Code runs the package install of a plugin whose root has a `package.json` and a lockfile — the root here put the framework's whole devDependency tree, 166 MB, into every user's plugin cache (measured; the header of `.github/scripts/generate-plugin.mjs` has it), and a plugin may not reach outside its root, which is what makes the files copies.
- The commands, the subagent and the manifest are also the source of `plugin-copilot/` (its row in the table above): a command is written once, here

### `.github/scripts/`

CI gates: they read the repository and answer yes or no.

- `ui5lint-gate.mjs` — runs the UI5 linter and fails on any error; design-accepted findings are suppressed at the source (inline `ui5lint-disable` comments, whole files in `bundle/ui5lint.config.mjs`)
- `api-snapshot.mjs` — records/compares the `src/02` public-API snapshot (rule 5)
- `check-guide-api.mjs` — fails when `docs/agents/building-apps.md` names a client method or `cs_*` constant the API does not have
- `object-naming-gate.mjs` — fails when an object outside the public API carries no `ui5`/`ui5f` segment (exemptions and the scheduled-but-not-done list live in the script, each with its reason)
- `dynamic-name-gate.mjs` — fails when a `Z2UI5_*` class or interface named by a string literal (dynamic lookup, `CREATE OBJECT TYPE (name)`) does not exist in `src/` (names owned by other repositories live in the script's `EXTERNAL` list, each with its reason)
- `ui5-icon-gate.mjs` — fails when a `sap-icon://` name in `src/`, `bundle/webapp/` or `app_source/webapp/` is not in the UI5 1.71 icon font. The 655-name set is **derived** from `@abap2ui5/linter`'s generated `data/icons.json` (`since <= 1.71`, minus what the font removed by then), not hand-kept — it used to be a third copy of UI5 metadata in this ecosystem
- `frontend-module-gate.mjs` — fails when a `sap.ui.define` dependency array in `bundle/webapp/` names a UI5 module outside the reviewed 1.71 list (a module the floor lacks 404s and the ui5loader drops the WHOLE component — a blank app naming nothing). A newer module belongs behind `sap.ui.require( )` at the point of use with an `undefined` branch, the way `Component.js` reaches for `sap/ui/core/Theming` (@since 1.118)
- `shared-file-gate.mjs` — fails when something this repository is the source of (see its `SHARED` list) differs from the copy in a sibling repository: today the `view-chain-layout` skill (whole file) and `.github/abaplint/app-rules.json`, the abaplint rule set the three app repositories are judged by, compared as **parsed settings** against each one's `abaplint.jsonc` minus its own `object_naming` (and the same way against `abap2UI5/protocol`'s `conformance/apps/abaplint.jsonc`, which lints the ABAP conformance apps with it); and `docs/agents/building-apps.md` against the mirror of it in `app-template`'s `.claude/skills/build-an-app/references/building-apps.md` (and its marked essentials against the generated block of the `AGENTS.md` there), compared as the SECTION from "## 1. The model in one paragraph" down, with the three sentences that name framework-only commands (`fmt:chains`, the autofix config, `check:formatter`) applied from the shared `app-guide-deviations.mjs` list (`GUIDE_DEVIATIONS`, under `.github/shared/`) first — a mirror that has to rewrite three sentences to stay true cannot also be byte-equal, so the rewrites are declared rather than tolerated, and a deviation whose upstream sentence was edited away fails too; and `.github/shared/agents-metadata.md`, the metadata convention (what goes on the class, what goes in the `meta/` sidecar) that `samples`, `samples-controls` and `samples-stack` each carry inside their `AGENTS.md`, compared as the SECTION from "## Metadata: what goes on the class, and what goes beside it" down to the next `##`, with a consumer's own `###` subsection cut out first when the script's `METADATA_EXTENSIONS` declares it (samples-controls documents its `@keywords`/`@summary` generators there) — an addition is a decision, a reworded shared subsection is drift; and the three shared workflows (`sync-shared.yaml`, `check-app-rules.yaml`, `check-framework-pin.yaml`), compared WITHOUT their action pins (`uses: owner/repo@<sha> # vX.Y.Z`) — every repository's own monthly update moves those on its own day, so a pin is no drift, while the action a step uses and everything around it still is. Reads a local checkout or GitHub raw and says so when neither is reachable
- `npm-audit-gate.mjs` - `npm audit` over both lockfiles against the accepted-advisory list in the script (each entry with the reason it can stay); fails on a new high/critical advisory or on an accepted one the audit no longer reports, and says so and passes when the registry is unreachable. Run by `npm-audit.yaml`, not by `check_gates`

## The frontend module inventory

What lives in `bundle/webapp/` — the content of what used to be one ~5000-character
table cell above, unchanged, in a container a reader can actually navigate.

UI5 frontend source — `Component.js`, `manifest.json` (no `index.html`: the frontend is no page of its own),
`controller/`, `view/`, `model/`, `css/`, `cc/` with one file per custom
control (`Dirty.js`, `Tree.js`, … — module IDs `z2ui5/cc/<Name>`,
resolved from the `z2ui5` XML namespace which maps to `z2ui5.cc`), and
`core/` with the internals: `Server.js` (the JSON POST client that wraps the
body as `{ "value": <payload> }` — roundtrip, request sequencing, aborts),
`Session.js` (the session-constant request block, sent once per page load,
and the page-location send cadence), `ScrollFocus.js` (focus/caret + per-slot
scroll capture for `S_FOCUS`/`S_SCROLL`), `Context.js` (one context per
component — the state instance, the per-module records, and how a module
finds it), `AppState.js` (the shape of that state + the documented field
inventory),
`ViewSlots.js` (access layer for the five view slots — lookups, byId
resolution and teardown), `Lib.js` (shared helper module), `Env.js` (the
UI5-release compatibility layer - every 1.71 fallback lives there),
`FrontendAction.js` (the action registry/dispatcher behind the controller's
`eF()` entry point and the response's action lists — the handlers live in
`core/actions/`, one domain module each: `ControlCall.js` with the
`CONTROL_GLOBAL`/`CONTROL_BY_ID` whitelists and the message toast/box display
hooks, `BindingCall.js` with the `BINDING_CALL` filter/sorter whitelist, `Slots.js` with the view-slot display machinery and
model tracking, `Browser.js`, `Launchpad.js`, `Variants.js`, `Shortcuts.js` and
`ViewOps.js`),
`Router.js` (hash routing — the only module allowed to touch the URL hash),
`Embed.js` (how the frontend is put into a host: what the embed control's
`create( )` ends in), `CustomControls.js` (loads the custom and community
controls before the first view that names one), `RootSlot.js` (the place of
the root control in `App.view.xml`) and `ErrorView.js` (the fatal-error
overlay).

**`devtools/` is a SIBLING of `core/`, not a part of it** — it holds the
**entire** in-app developer tools, which are deliberately **not** part of the
framework, and the folder sits at the top level precisely because `core/`
means framework: `DevTools.js` (the lifecycle facade and the framework's
single entry point: shortcut, dialog instance, auto open, error-details
provider), `DeveloperTools.js` + `.fragment.xml` (the dialog — six groups:
Overview / Problems / Roundtrips / View & Data / System / Search, the last
being the cross-tab search on a tab of its own), **`Tabs.js` (the tab
registry — the ONE table that says what a tab is: its group, label, kind,
producer, availability and export position; the tab strip, the search and the
export are all driven from it, and adding a tab is one entry here)**,
`Format.js` (the two value formatters, `toJson` / `prettifyXml`), `Report.js`
(the bug report: the plain-text export, the GitHub-ready Markdown form and
the downloads), `AbapSource.js` (the running app's ABAP class — the ADT
source endpoint, the deep link at the line of the last event, the source
cache), `Console.js` (in-app capture of UI5's log, uncaught
errors/rejections and every `console.*` call, so the browser's own devtools
do not have to be open), `Recorder.js` (collects the roundtrip history that
`History.js` renders as the History / Model Diff / View Diff views, with the
two diff algorithms of `Diff.js`; observes the framework only through the
`onAfterRendering` callback array and the Resource Timing API), `Journey.js`
(the journey recorder behind the Journey view - a click-through as steps,
exported as an ABAP Unit test class for `z2ui5_cl_frontend_sim` of
[headless-frontend](https://github.com/abap2UI5/headless-frontend); the same
callback array, only while a recording runs), `Inspect.js`
(the read-only reports behind the Overview / Environment /
Registry / Actions / Error views), `Log.js` (the Log view: the
framework error log, the console capture and the backend messages as one
timeline), `Bindings.js` (the Bindings view and its checks, such as a bound
path the model does not have), `SlotXml.js` (the view XML a slot holds),
`Help.js` (the help text), `Persist.js` (the guarded `sessionStorage`
access), `Picker.js`
(the control picker) and `LiveEdit.js` (roundtrip-free re-render of an
edited view XML, through the same `actions/Slots.action` entry point a
response's `VIEWS` section is applied through). The tab **keys** (`VIEW`, `HISTORY`,
`POPUP_MODEL`, …) are a compatibility surface — `?z2ui5-devtools=<KEY>` and
the remembered last tab in sessionStorage both store them, so a key may be
added but never renamed.

**No framework module carries developer-tools code, names a developer-tools
module, or holds a developer-tools object — keep it that way:**
`Component.js` calls `DevTools.install()` / `DevTools.exit()` and that is the
whole footprint; `core/ErrorView.js` reaches the Details action through the
generic `onErrorDetails` callback array (`ctx.state`) and hides the button
when nothing registered, so deleting `devtools/` degrades the framework
gracefully instead of breaking it; `model/models.js` holds the device model
setup and `model/formatter.js` is the curated app-level formatter module
(`core:require` of `z2ui5/model/formatter`) that owns the date helpers and
value formatters; `model/clipboard.js` is its sibling for the synchronous
control callbacks no roundtrip can answer (`core:require` of
`z2ui5/model/clipboard` - today `CopyProvider.extractData`), held to the same
admission criteria by the same gate.

## Related repositories

**The machine-readable version of this section is `.github/ecosystem.json`** - every
repository of the ecosystem (the addons and the retired ones included) with its kind,
default and published branches, whether it is released with the core version, what it
depends on and the file and field that pins it, and its check command. Three programs
read it: `npm run check:ecosystem` (its shape; `-- --live` holds every pin against
GitHub and npm), the nightly `ecosystem-canary.yaml` (every consumer linted against
this repository's `main`) and `npm run release:ecosystem` (the ecosystem release,
dry-run by default). A repository that joins, moves a pin or changes its default branch
is a change to that file; the table below is the prose for people.

| Repository | Purpose |
|---|---|
| [abap2UI5](https://github.com/abap2UI5/abap2UI5) | Core framework (this repo) |
| [samples](https://github.com/abap2UI5/samples) | Sample applications and usage examples — step 1 of the three sample catalogues |
| [samples-controls](https://github.com/abap2UI5/samples-controls) (formerly ai-demokit) | Step 2: the official UI5 demo kit rebuilt with abap2UI5, one port per sample, gate-verified. Also carries `CAPABILITIES.md` — what abap2UI5 can express, each claim naming the port that proves it |
| [samples-stack](https://github.com/abap2UI5/samples-stack) (formerly samples-ext) | Step 3: everything that needs more than an abap2UI5 installation — OData, RAP, WebSockets, the Fiori Launchpad. The dividing line against `samples` is that requirement, not the topic |
| [docs](https://github.com/abap2UI5/docs) | Project documentation — the prose for **people**; it generates its own `llms.txt` for agents. `llms.txt` here is the map of the CODE, and the two are deliberately different things |
| [linter](https://github.com/abap2UI5/linter) | `@abap2ui5/linter` — static + headless-render checks over an app class and the view its builder produces. A devDependency **here** (`abap2ui5lint.jsonc`, rule 21) and the destination of the `ui5-check` skill's `Linter:` lines |
| [mcp-server](https://github.com/abap2UI5/mcp-server) | MCP server giving an agent the loop without an SAP system: search the catalogues, validate a view, deploy, build, run headless, screenshot |
| [vscode-extension](https://github.com/abap2UI5/vscode-extension) | IDE support — lints while you type, `F9` runs a class against a real system, and registers the MCP servers into the editor |
| [abap-util](https://github.com/abap-util/technical-api) | Master catalog of the platform utilities — upstream of `src/00/03/` (see "Utilities") |
| [app-template](https://github.com/abap2UI5/app-template) | Starter repo for app projects — gates, CI and agent setup preconfigured |
| [cap2UI5](https://github.com/cap2UI5/cap2UI5) | `cap2ui5` — a CAP plugin that hosts `@abap2ui5/node-runtime`: drafts in a CDS entity, apps as JavaScript classes next to the ABAP ones |
| [browser-playground](https://github.com/abap2UI5/browser-playground) (formerly playground) | The browser playground, the sample catalogue site, <https://abap2ui5.github.io/browser-playground/samples/>, and the AI App Builder, <https://abap2ui5.github.io/browser-playground/ai/> (an app built from a description, in the browser) — every sample of the three corpora, searchable by control and by UI5 release, most of them one click from running in the browser; `README.md` sends readers there and its `apps.json` index is what an agent fetches. A canary: it builds against a commit SHA of this repository (CONVENTIONS §9) |
| [abap2UI5-local](https://github.com/abap2UI5/abap2UI5-local) | The single-class build of the framework. `trigger_local.yaml` pushes `src/` into its `input/` on every push to `main` (deploy key `ACTION_KEY_LOCAL`, the refresh script pinned by hash in `.github/pins/`), and its own workflows fold the sources into one class per target — `z2ui5_cl_abap2ui5_local`, the name a user's SLIN run reports findings against (`abap-check` skill, §3) |
| [distributions](https://github.com/abap2UI5/distributions) | Renamed installations: the framework, custom-controls, ui-toolkit and app-basis-tools under one name per delivery branch (`zabap2ui5`, `/z2ui5/`, `/kro/`, `/ca2ui5/`; Standard from the branch `702`, Cloud from `cloud`), for a parallel installation or a registered namespace. `trigger-distributions.yaml` dispatches its build whenever `702` or `cloud` has a new head; its `main` holds the copies under their `z2ui5_*` names and is never pulled |
| [abap2UI5-ext](https://github.com/abap2UI5/abap2UI5-ext) — the legacy objects | The legacy objects the core no longer ships, frozen: the utilities `z2ui5_cl_util*`, `z2ui5_cx_util_error` and `z2ui5_t_91` (the core's `src/99/01` until 2026-11-02) and, since 2026-11-17, `z2ui5_cl_xml_view`, `z2ui5_cl_xml_view_cc`, `z2ui5_if_types` and the `z2ui5_cl_pop_*` popups. Installed next to abap2UI5 by a system that still uses one of them. Its `src/01` and `src/02` are compiled against this repository's public API and a few members of `z2ui5_cl_ui5_util_context` the core uses itself (what was `FROZEN-ONLY` there they call on their own `z2ui5_cl_util` since 2026-11-28) - its lint pins a release of this repository, `src/00` to `src/02`. Until 2026-11 it was the delivery repository of the ICF node, the BSP and the cloud service (`standard_new`, `cloud_new` and their predecessors), which are `src/03` and the branch `cloud` here now; those branches still exist there and are not rebuilt Until 2026-11-25 these lived in abap2UI5/frontend, which is retired. |
| [custom-controls](https://github.com/abap2UI5-addons/custom-controls) | Community custom controls in their own BSP — the reserved resourceRoot `z2ui5_cci` in `bundle/webapp/manifest.json` is what makes it findable |
| [customer-frontend-extension](https://github.com/abap2UI5-addons/customer-frontend-extension) | Template for a customer's **own** frontend artefacts (reuse library, icon font, CSS) in their own BSP — same mechanism under the reserved resourceRoot `z2ui5_ccc`. Both roots exist so nobody has to patch `index.html` / `manifest.json`, which are generated here and overwritten downstream |
| [embed-ui5-control](https://github.com/abap2UI5-addons/embed-ui5-control) (formerly abap2UI5/embed-control) | `@abap2ui5/embed-control` — the UI5 control `z2ui5.embed.Container`, which runs an abap2UI5 app inside any UI5 app: its source, its tests, its examples (a freestyle app, Fiori elements V4 and V2, a card) and its npm package. Since 0.4.0 a shell: it loads this repository's bundle through `?z2ui5-bundle` (`z2ui5_cl_ui5_http_get=>_http_get_bundle`) and renders what the bundle's `z2ui5/embed` module creates (`create( )`, `bundle/webapp/core/Embed.js`) - that module name and the settings `create( )` takes (`app`, `endpoint`, `params`, `ownsPage`, `host`) are its contract with this repository. This repository carries a copy of the control in the GET page and the BSP `Z2UI5`, taken from the commit `node/setup/fetch-deps.mjs` pins; it was developed here from 2026-11-13 to 2026-11-17 (`app_source/webapp/embed`) and lives there again |

## Root files

| File | Purpose |
|---|---|
| `README.md` | Project intro, the example class, quick start, when it fits, references. The example class is the one behind its playground link and in `docs/readme/playground.webp` - change the three together (playground: Export, Copy share link) |
| `AGENTS.md` | This file — the agent briefing for working on the framework |
| `llms.txt` | Index of the agent entry points (framework work vs. app building) |
| `CONTRIBUTING.md` | Contribution workflow and setup instructions |
| `CODE_OF_CONDUCT.md` | Community code of conduct |
| `SECURITY.md` | Security reporting policy |
| `LICENSE` | MIT license |
| `changelog.txt` | Project changelog (lowercase by convention) |
| `abaplint.jsonc` | Active linter config (swapped by `auto_downport` to target 7.02) |
| `.abapgit.xml` | abapGit repo config — `STARTING_FOLDER=/src/`, `FOLDER_LOGIC=PREFIX`, `VERSION_CONSTANT=Z2UI5_IF_APP=>VERSION` |
| `.mcp.json` | The abap2UI5 MCP server for a Claude Code session in THIS checkout — the same entry as `plugin/.claude-plugin/plugin.json`, so a session here (a cloud session included, which loads no plugin) has the sample search, the view checks and the run loop. Keep the two entries in step |
| `.gitignore` | Excludes `downport/`, `node_modules/`, `output/`, `node/output/`, env/IDE files |
| `package.json` | Node tooling entry point (scripts + devDependencies) |

## The public API (`src/02`) and `src/03`, object by object

`AGENTS.md`, "Layered Design", lists the names; what each one is:

| Object | What it is |
|---|---|
| `z2ui5_if_app`, `z2ui5_if_client` | The app contract and the client an app talks to |
| `z2ui5_if_ui5_exit`, `z2ui5_if_ui5_monitor` | The exit (fails closed) and the roundtrip monitor (fails open) - see `architecture-seams.md` |
| `z2ui5_cl_ui5_http_handler` | A facade: request, CSRF, dispatch, POST and response. What it serves on a GET is `z2ui5_cl_ui5_http_get` in Layer 1 |
| `z2ui5_cl_ui5_view_builder` | The generic XML view builder |
| `z2ui5_cl_ui5_headless` | One POST roundtrip without HTTP - request JSON in, response JSON out, a stateful app kept per instance. What plays the browser in ABAP builds on it: abap2UI5/headless-frontend |

`src/03` on `main` is Standard ABAP: the ICF node, its handler on `if_http_extension`, and the BSP for the
launchpad. The branch `cloud` is generated from `main` with `cloud/src/03` in its place - an HTTP service, the same
handler name on `if_http_service_extension`, the IAM objects - and `app_source/` as a Fiori project to deploy
(`tools/build-cloud.mjs`, `auto-cloud.yaml`).

## Reference files

Beyond the files `AGENTS.md` names - consult as needed:

| File | Why |
|---|---|
| `src/02/z2ui5_if_ui5_exit.intf.abap` | Customization exit points (its former name `z2ui5_if_exit` was deleted 2026-11-17) |
| `src/01/04/z2ui5_cl_ui5_user_exit.clas.abap` | Default exit + user-exit class support |
| `src/01/02/z2ui5_cl_ui5_action.clas.abap` | Event/action dispatcher |
| `src/01/02/z2ui5_cl_ui5_frontend.clas.abap` | The app's action queue and the response sections VIEWS and NAV (slot lifecycle, URL intent) |
| `src/01/02/z2ui5_cl_ui5_app_cont.clas.abap` | App lifecycle (create, load, serialize) |
| `src/01/02/z2ui5_cl_ui5_srv_bind.clas.abap` | Data binding engine — a bound value to its client path, one service per render |
| `src/01/02/z2ui5_cl_ui5_srv_model.clas.abap` | The attribute rows: dissolve and binding search - the table the three parts below work on |
| `src/01/02/z2ui5_cl_ui5_srv_mdl_out.clas.abap` | Model out: the bound attributes as JSON (the fast path for flat tables, the namespaced road), the pre-main snapshot |
| `src/01/02/z2ui5_cl_ui5_srv_model_in.clas.abap` | Model in: the request MODEL written back - whole values, row and cell deltas, what was skipped |
| `src/01/02/z2ui5_cl_ui5_srv_model_db.clas.abap` | The model in the draft: S-RTTI payloads of generic references, the stored rows, the restore |
| `src/01/02/z2ui5_cl_ui5_http_get.clas.abap` | The GET side of the node: the page, the bundles, ETags and conditional GETs, the CSP hash - behind the facade `z2ui5_cl_ui5_http_handler` |
| `src/01/02/z2ui5_cl_ui5_srv_event.clas.abap` | Event registration and payload assembly |
| `src/01/02/z2ui5_cl_ui5_srv_message.clas.abap` | What a message box shows: message or data, type and title, the standard text of an error without one |
| `src/01/01/z2ui5_cl_ui5_srv_draft.clas.abap` | Draft/session persistence |
| `src/00/03/z2ui5_cl_ui5_util_context.clas.abap` | The single door to system/platform functionality — see "Utilities" |
| `bundle/webapp/core/Context.js` | One context per component: the state instance, the per-module records, and how a module finds it (`Context.of`) |
| `bundle/webapp/core/AppState.js` | The shape of a component's state (`createState()`) + its field inventory |
| `bundle/webapp/core/ViewSlots.js` | View-slot access layer (get/set/byId/destroy per slot) |
| `bundle/webapp/core/Lib.js` | Shared frontend helpers |
| `bundle/webapp/core/Env.js` | UI5-release compatibility layer (1.71 fallbacks) |
| `bundle/webapp/core/Server.js` | Roundtrip lifecycle + request/response wire format docs |

## Where the rest is

| Looking for | It is in |
|---|---|
| the `src/00`–`src/99` package tree, and what each layer is | `AGENTS.md`, "Layered Design" |
| the frontend rules (custom controls, CSP, 1.71, the generated mirror) | `bundle/AGENTS.md` |
| what is out of scope for a review or an audit | `REVIEW.md` |
| what each workflow does | `docs/agents/ci-workflows.md` |
| why the draft store and the serializer are interfaces, and the codepage fallback | `docs/agents/architecture-seams.md` |
| why a proposal was declined (base class, cleanup throttle, authorization hook, …) | `docs/agents/decisions.md` |
| the times the public-API snapshot was regenerated over a change | `docs/agents/api-snapshot-exceptions.md` |
| the extended-check (SLIN/ATC) traps | `.claude/skills/abap-check/SKILL.md`, section 3 |
| which JS module has which spec | `docs/agents/test-inventory.md` |
| how to write an app WITH abap2UI5 | `docs/agents/building-apps.md` |
