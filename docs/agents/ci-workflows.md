# CI/CD workflows (`.github/workflows/`)

> Extracted from `AGENTS.md`, which points here. What an agent has to know
> before it looks anything up is that these gates exist and that a green run
> is what a pull request needs; WHICH workflow decides WHICH rule is a lookup,
> and AGENTS.md is loaded into every session. Every fact below was in that
> file unchanged.

Grouped by purpose. Several groups below name the same workflow: the static
gates are one job (`check_gates.yaml`), one step per rule, because each of
them is a Node script that finishes in well under a second and nine separate
workflows spent about two minutes of CI on runner starts to run one second of
work. The steps are `if: ${{ !cancelled() }}`, so a pull request that trips
three of them reports all three at once instead of one per push. The groups
stay separate here because they are separate rules — the table describes what
is enforced, not how many runners enforce it. Every job takes its toolchain
from the composite action `.github/actions/setup` (Node version, pinned action
sha, the `npm ci` / `app` / `deps` installs).

| Group | Workflows | Purpose |
|---|---|---|
| **Frozen-path guard** | `check_gates.yaml` | Fails any PR that edits a file under `src/99/` in place, or deletes one whose object ships nowhere else under `src/` and is not listed as moved to another repository — the package is gone since 2026-11-17, so what the gate does today is refuse a new `src/99` and keep the record of what went where (see "Layered Design") |
| **API-contract guard** | `check_gates.yaml` | Fails any PR that removes or changes a public symbol of `src/02/` (rule 5); additions must be recorded in `.github/api-snapshot.json` via `node .github/scripts/api-snapshot.mjs --write` |
| **Compatibility checks** | `ABAP_702.yaml`, `abaplint.yaml` | Lint against each ABAP target environment. Standard ABAP is the FULL rule set - the root `abaplint.jsonc`, what `npm run check` runs; its `noIssues` holds the two vendored mirrors to the compile rules alone (`except`), which used to be a config of its own (`abap_standard.jsonc`, a parse more). The abaplint GitHub App reads the same file and reports it on every commit as the check `abaplint` (app `abaplint`), beside the workflow of the same name. `abaplint.yaml` is the pull-request run (standard with the house format, cloud, the service packages, namespace rename) - standard and cloud as a pair in one step through `.github/scripts/run-concurrent.mjs`: the parses are independent, and run one after the other they were wall time for what two cores finish in half. The house format was a parse of its own (`auto_abaplint_fix.jsonc`) until 2026-12-14; its rules are on in `abaplint.jsonc` and `abap_service.jsonc` since, and `npm run auto_abaplint` applies them with `--fix-rules`. The runner buffers each child's output and prints it afterwards under a log group per command, so a red parse is named and the other one's findings are still reported; not a matrix, because the install the workflow exists to pay once would be paid per leg. `npm run verify` is unchanged - run-verify.mjs already runs the same checks concurrently. `ABAP_702.yaml` lints the downported 702 branch, which is why it stays separate — different ref, different trigger |
| **Frontend checks** | `UI5_2X.yaml` | Three steps over `bundle/webapp/`, each the npm script of the same name so CI and a local run are one spelling: `npm run check:ui5` (the UI5 linter via `.github/scripts/ui5lint-gate.mjs`, zero-error policy — accepted findings are suppressed at the source), `bundle`'s `npm run lint` (ESLint; `npm --prefix bundle run lint` from the root) and `npm run check:types` (`tsc`, no emit) |
| **Conventions** | `check_gates.yaml` | Every object name outside `src/02` (public contract) and `src/99` (frozen) carries the `ui5` segment — `z2ui5_cl_ui5_*` for the engine, `z2ui5_cl_ui5f_*` for the generated frontend. abaplint only checks the `z2ui5` prefix, so this is the gate that keeps a new segment from drifting in |
| **Dynamic names** | `check_gates.yaml` | Every `Z2UI5_*` object named by a string literal exists in `src/`. Nothing else resolves those names — the lookups behind them read SEOCLASS/XCO, which the transpiler does not have, so a literal naming nothing returns an empty result and the caller reads it as "not implemented" (how #2564 silently disabled every user exit). The other half (`check:rename`): no production literal names an object this repository ships, because the namespace rename rewrites references, not literals |
| **UI5 1.71 icons** | `check_gates.yaml` | Every `sap-icon://` name shipped under `src/`, `bundle/webapp/` or `app_source/webapp/` exists in the 1.71 icon font. Nothing else checks an icon name: UI5 renders no icon for one it does not know and says nothing, so a post-1.71 glyph is invisible on the oldest supported release and green everywhere in CI (rule 21) |
| **Tests** | `test.yaml` | Unit tests, Node transpile tests, JS unit specs + Playwright browser tests, over one shared `transpile` job — all three used to run `downport` + `auto_transpile` themselves, which was the same work three times. The four Playwright projects are a matrix (`browser (chromium)` …); `test_browser` is the aggregate that stays requirable. Each leg runs its project with two Playwright workers (`node/playwright.config.js`, `workers` - the generator's one was the default): the backend behind every spec is one process that runs one request at a time (`node/srv/host.mjs`, `exclusive( )`), so the workers overlap only the browser side - page boot, UI5's module loading, rendering - and the specs share no state beyond that queue; measured offline on chromium, two workers end the leg in about two thirds of the time with no flake over repeated runs. The namespace-rename test lives in `abaplint.yaml`, which already had the toolchain it needs. Two jobs run the conformance suites of [abap2UI5/protocol](https://github.com/abap2UI5/protocol), checked out at a pinned commit of its main: `conformance_backend` packs `@abap2ui5/node-runtime` from the shared transpile (whose artifact carries `node/downport` for it), installs the tarball into the protocol package and runs its backend suite (`scripts/run-conformance.mjs node-runtime`, the `Z2UI5_CL_CONF_*` apps built by the protocol's own host script); `conformance_frontend` runs the frontend suite with the `ui5` adapter against `bundle/webapp` in Chromium. A MUST failure fails either job; bump the pinned ref deliberately, in both jobs |
| **Assertions** | `check_gates.yaml` | Every `FOR TESTING` method asserts something. A test that only calls the code proves it does not dump, and nothing in a green report distinguishes it from one that proves a behaviour — `z2ui5_cl_ui5_app_start`'s `test_first` was `factory( )` into a `##NEEDED` variable for as long as the class existed. The check is deliberately shallow (does the body assert, raise, or delegate to a helper of its own test class); judging an assertion's quality is a review's job |
| **Automation** | `auto_downport.yaml`, `auto_abaplint_fix.yaml`, `autofix.yaml` | `auto_downport.yaml` rebuilds the `702` branch on every push to `main` that touches `src/` or the downport tooling (paths-scoped - a docs-only push changes none of its inputs); it lints the rewritten tree with the 702 config **before** force-pushing, and its commit carries a `Source-Commit:` trailer naming the `main` commit it was built from - the provenance `release.yaml` asserts on before tagging the branch; `auto_abaplint_fix.yaml` is the monthly `npm run auto_abaplint` pull request (`abaplint --fix-rules`, the last Sunday of the month, with `bump-deps.yaml`). `autofix.yaml` is the on-demand one: a `/fix` comment on a pull request (or the `autofix` label) runs every generator the gates check — `npm run app2abap`, `auto_abaplint`, `fmt:chains`, `backlog` — and commits the result back to the branch, so a PR that trips four gates is one command from green instead of four local toolchains. `/fix chains backlog` limits it to a subset; `abaplint` is a scope of its own because reaching that same `abaplint --fix` through `app2abap` costs the Fiori `npm ci` and a full `src/01/03` regeneration first (asking for both folds into one run). It replaced a workflow that ran the same regeneration on *every* push to *every* pull request, whose bot commit kept landing while the author was still working. Fork pull requests are refused with the local command line rather than half-served: the `GITHUB_TOKEN` cannot push to a fork's branch. `auto_downport` and `api-snapshot --write` are deliberately not in the set — the first rewrites the branch under review, the second would turn the API gate into a formality |
| **Generation** | `check_app2abap.yaml` | Drift gate on the pull request AND on `push: main`: it runs `npm run check:app2abap`, which regenerates `src/01/03/` from `bundle/webapp/` and `app_source/webapp/` and the BSP of `src/03/02/` from the latter, and fails when the command changes anything at all — measured before/after over the whole tree, not as a diff scoped to the generated paths, because `app2abap` ends in the unscoped autoformatter (the reasoning is `app2abap-gate.mjs`'s header). The fix paths are `npm run app2abap` locally or `/fix app2abap` on the PR (`autofix.yaml`). A `create_app2abap.yaml` used to regenerate from main after every push and open a bot PR - with this gate green on both sides it could only ever open an empty one, so it is gone |
| **Renamed variants** | `build-rename.yaml` | On every push to `main` for `/Z2UI5/`, the registered namespace of abap2UI5, into the branches `standard-#z2ui5#`, `702-#z2ui5#` and `cloud-#z2ui5#` (the names every abap2UI5 repository gives its `/Z2UI5/` variants; a dispatch with `/z2ui5/` builds the same); on demand (`workflow_dispatch`) for any other name: rename all artifacts to a chosen customer name (`ZMYUI5`: `z2ui5_cl_ui5_client` becomes `zmyui5_cl_ui5_client`) or registered namespace (`/CA2UI5/`: `/ca2ui5/cl_ui5_client`), max. 10 characters either way, via `abaplint --rename` with `.github/abaplint/rename.jsonc`, then `src/03` - the ICF node, its handler and the BSP, object types abaplint does not rename - with `tools/bsp_rename` (`.github/scripts/rename-service.mjs`: the node becomes `/sap/bc/<name>`, the BSP `<NAME>`, the handler calls `<prefix>cl_ui5_http_handler`, and the result is linted against the renamed framework); the generated frontend `src/01/03` is regenerated under the installation's own UI5 namespace (`.github/scripts/rename-frontend.mjs`, `tools/app2abap/ui5-namespace.js`: `zmyui5`, `nsca2ui5` for `/ca2ui5/`) and the BSP gets the same one (`--with-namespace`: component, `sap.app.id`, inbound and semantic object), so two installations share no module in one launchpad session - nothing of the original's identity may be left in either, and push the renamed sources to the branch `rename_<name>` (`rename_zmyui5`, `rename_ca2ui5`) - one branch, the whole installation (re-running updates the branch; no push without content changes). With the input `with_702` (default on) the same run builds `rename_<name>_702`: the renamed tree put in place of `src/` and run through `npm run auto_downport` - the pipeline of `auto_downport.yaml`, so there is one downport - and linted with the 702 config before it is pushed. With `with_cloud` (default on) it builds `rename_<name>_cloud`: the tree of `tools/build-cloud.mjs` renamed by `.github/scripts/rename-cloud.mjs` (abaplint's HTTP/SCO2/SIA6 renamers for `cloud/src/03/01`; the SUSH and the launchpad integration `cloud/src/03/02` are not carried - their names are tied to the original) and linted with the cloud tree's own `abaplint.jsonc`. The pull-request gate runs all of it against the placeholder name (`npm run rename`) |
| **Mirroring** | `vendor-mirror.yaml` | Sync `src/00/01/` (AJSON) and `src/00/02/` (S-RTTI) from abap-util (`src/00/01`, `src/00/02`) and open a PR with the diff — on demand (`workflow_dispatch`; the monthly refresh is a step of `bump-deps.yaml`). Both run `.github/scripts/vendor-mirror.mjs`, which clones abap-util, takes only the objects this repository uses and swaps abap-util's prefix `zabaputil_<type>_util_` for `z2ui5_<type>_ui5_` (`zabaputil_cl_util_ajs` → `z2ui5_cl_ui5_ajs`, `zabaputil_cl_util_srt_type` → `z2ui5_cl_ui5_srt_type`; every object is listed in `.github/vendor-mirror.json`), and an object abap-util adds fails the run until it is listed. Whether the copy is behind abap-util's `main` is reported on every pull request and push by a step of `sync.yaml` (`vendor-mirror.mjs --check`): a warning and a job summary, never a failure. abap-util's weekly `consumers.yaml` fails on the same difference (its `mirror-check.mjs`) |
| **Release** | `release.yaml` | One tag push cuts all three releases: `X.Y.Z` from `main`, `X.Y.Z-702` from the downported branch and `X.Y.Z-cloud` from the branch `cloud`. It re-checks the tag against `package.json`, `z2ui5_if_app=>version` and `changelog.txt`, runs the full `npm run verify` on the tagged commit, and uses the changelog section as the release notes so the changelog and the release notes cannot disagree. Releases were cut by hand before, and the cost showed downstream rather than here: until 1.143.0 the newest tag predated the view builder every sample repository teaches, so `app-template` could not pin the framework to a tag at all. `RELEASING.md` is the human half |
| **Prebuilt backend** | `backend-prebuilt.yaml` | Dispatched by `release.yaml` right after it publishes a release (a `release: published` event from the workflow's own token starts no workflow, so the trigger of that name only serves a release made by hand), and on `workflow_dispatch` with a `tag` to re-attach for a past one or after a failed run: checks out the tag, runs `npm run downport`, `npm run auto_transpile` and `npm run unit` as the proof that the transpiled tree boots, then `npm run pack:backend` and attaches `backend-<version>.tar.gz` and its `backend-<version>.tar.gz.sha256` (sha256sum format, written by `pack-backend.mjs` after the archive passed its own listing; the digest a consumer checks before unpacking code it will run) to that release (`gh release upload --clobber`). The tarball is `node/downport`, `node/output` and `node/deps` (without their `.git` directories) plus a `backend-manifest.json` at its root (version, commit, build time, node and transpiler versions, contents) — what `abap2UI5/mcp-server`'s `build_backend` otherwise produces itself in a tens-of-minutes first full build, so a consumer downloads it instead. **The asset name and the manifest are a contract that repository reads: renaming either is a change over there** (the `.sha256` sidecar is an addition to it - a consumer that does not read it is unaffected). Only the `X.Y.Z` release gets it, not `X.Y.Z-702` or `X.Y.Z-cloud` (those releases are the same sources built for another system; the backend is built by downporting the same commit anyway) - both jobs skip a tag with either suffix. The asset appears a while after the release exists — `release.yaml` does not wait for it. The same job also packs and publishes the npm package `@abap2ui5/node-runtime` — the section below the table |
| **Chain layout and render** | `render-gate.yaml` | The linter's render gate over this repository's OWN app classes — a pull-request gate on `src/**`, `node/srv/**`, `abap2ui5lint.jsonc` and `package-lock.json` (the lock decides WHICH linter renders), plus a push-to-main leg and `workflow_dispatch`. It is not the same test as `node/srv`'s Playwright suite: that proves the SHIPPED apps work end to end, this proves every view a class builds survives a real `XMLView.create`, including the ones no shipped app routes to. `@abap2ui5/linter-render` (`@abap2ui5/render-runtime` up to 0.7.0) is ~123 MB of UI5 and is installed in this job only, deliberately not as a devDependency |
| **Linter pin** | `bump-linter.yaml` | On demand (`workflow_dispatch`; the monthly move rides in `bump-deps.yaml`'s pull request): moves `@abap2ui5/linter` in `package-lock.json` to `latest` and opens a pull request. It tracks `latest` rather than the declared range because the range is the thing being maintained — a linter release that adds rules is additive for the linter and breaking for a corpus, so a range that pins the corpus out of new rules is the failure, not the protection. Both halves run **before** the pull request exists (`check:abap2ui5` and `check:render`), so a rule regression fails the workflow instead of landing on `main`. Two jobs: the one that installs and runs the freshly published package holds `contents: read` and a checkout without credentials and hands the two changed files over as an artifact; the one that opens the pull request holds the write token and runs nothing from npm - a bad linter release fails the workflow, it cannot push |
| **Supply chain** | `dependency-review.yaml`, `npm-audit.yaml`, `codeql.yaml` | `dependency-review.yaml` reports on what a pull request ADDS to the dependency tree — a known-vulnerable package or a copyleft licence fails the change that introduces it, and nothing is said about what was already there (root and `bundle/` lockfiles both; `fail-on-severity: moderate`, because `low` would be red most weeks on a transitive dev-dependency advisory and train everyone to click past it). `npm-audit.yaml` is the other half - what the two lockfiles ALREADY carry, weekly and on lockfile changes, through `.github/scripts/npm-audit-gate.mjs` (`npm run check:audit`): the known high advisories are accepted in the script with the reason each one can stay (today all of them sit under `@ui5/linter` -> `@ui5/project` in the `bundle/` lockfile), and the gate fails on a NEW high/critical one or on an accepted one whose fix has arrived, so the list only shrinks. `codeql.yaml` is static security analysis of the JavaScript this repository OWNS — `bundle/webapp/` (embedded verbatim into `src/01/03` and built into the delivery trees, so it runs in every user's browser), `.github/scripts/` (which decide whether a pull request merges) and `tools/` (which write what is delivered) — scoped by `paths` so the generated copies do not triple every finding. On pull requests, on `push: main` and monthly, because the query pack moves on its own schedule. Neither ui5lint nor ESLint models taint, and nothing else here looks for an injection path at all |
| **Coverage** | `coverage.yaml` | Monthly (and on dispatch): `npm run coverage` over the downported/transpiled tree, with the per-file table written to the job summary and kept as an artifact for 90 days. Deliberately not a gate and deliberately not per pull request — a threshold is a number a build starts optimising for, while the useful question is which file is low and whether that matters. It exists because the figure in "What the suite covers" (`docs/agents/commands.md`) was hand-measured and dated, which is the one kind of claim this repository gates everywhere else |
| **Ecosystem canary** | `ecosystem-canary.yaml` | Nightly (and on dispatch): does every consumer of the framework still lint against `main`? One matrix job (`fail-fast: false`) per entry of `.github/ecosystem.json` with a `canary` - the addons, the corpora, the template, the extension - each checked out at its default branch, its abaplint pins on this repository (not the 702 line) pointed at `main` in the workspace only, then abaplint over its `canary.lint` configs and its own `npm run rename` where it has one (`.github/scripts/ecosystem-canary.mjs`; abaplint alone is installed, not the consumer's dependencies - this repository's version, or the consumer's own while its package.json holds `@abaplint/cli` in `updateDeps.skip`). The report job writes the matrix to the job summary and, when a consumer breaks, opens ONE issue ("Ecosystem canary: consumers break against main") or rewrites its body and comments on it; a green run comments that the consumers are green again. A consumer pinned to a release tag shows here what it will meet when it moves the pin |
| **Backlog polling** | `backlog-filed.yaml` | Monthly (and on dispatch): `npm run backlog:filed` — what GitHub says about every backlog item with `state: filed`, written to the job summary. A report, not a gate: a `filed` item is a claim about another repository, and the backlog cannot see when that claim stops being true; the script existed and no workflow ran it, so the answer depended on somebody remembering the command. Deletes nothing — removing a shipped item is the same human step as creating one |
| **Downstream sync** | `trigger_local.yaml` | On every push to `main` that touches `src/` it refreshes the `input/` copy in [abap2UI5-local](https://github.com/abap2UI5/abap2UI5-local) and pushes it to its `main` via deploy key (secret `ACTION_KEY_LOCAL`), which rebuilds its artifact branches |
| **Distributions** | `trigger-distributions.yaml` | After every successful `auto_downport` or `auto-cloud` run (`workflow_run`) it dispatches `build.yaml` in [distributions](https://github.com/abap2UI5/distributions) with `if_changed=true`, so the renamed deliveries follow a new `702` / `cloud` head within minutes instead of at distributions' nightly sync; a run that finds its sources unchanged stops after syncing. Needs the secret `DISTRIBUTIONS_TOKEN` (fine-grained token for that one repository, `Actions: Read and write`); runs nothing but `gh` |
| **Delivery** | `delivery-check.yaml`, `auto-cloud.yaml` | What the repository delivers besides its ABAP sources. `delivery-check.yaml` is the pre-merge gate: on every pull request touching `src/`, `cloud/`, `app_source/`, `tools/` or the npm dependencies it runs the tests of `@abap2ui5/bsp` (`npm run test:bsp`) and builds the tree of the branch `cloud` into the git-ignored `tools/out/cloud` (`npm run cloud:build`). The BSP needs no build there: it is committed (`src/03/02`), written by `npm run app2abap` and drift-gated by `check_app2abap.yaml`. `auto-cloud.yaml` runs the same build on every push to `main`, lints the framework under the ABAP Cloud profile and the cloud service package, lays the built tree over the checkout in place and publishes that as the branch `cloud`, the way `auto_downport.yaml` publishes `702` - ONE commit on top of the `main` commit it was built from, its content the whole repository with the built tree in it, carrying a `Source-Commit` trailer; the branch is always one commit ahead of `main` and never behind. Until 2026-11 this row was `frontend_check` / `frontend_deploy`, which built the ICF node, the BSP and the cloud service into branches of abap2UI5/frontend with a deploy key - they are `src/03` and the branch `cloud` now, and nothing is delivered into another repository. `check-v2-sdk.yaml`, the monthly guard on the CDN version of the legacy-free bootstrap patch (`tools/app2app_v2`), was deleted with the patch on 2026-11-27 (`docs/agents/decisions.md`) |

## The transpiled framework is a package (`@abap2ui5/node-runtime`)

> Extracted from `AGENTS.md`, which keeps the one-line statement (the manifest
> is `node/setup/npm.package.json`, deliberately not `node/package.json`)
> and points here.

`backend-prebuilt.yaml` packs the transpiled tree **twice**, from one build.
The release tarball (`backend-<version>.tar.gz`, `npm run pack:backend`) is the
first; `npm run pack:node-runtime` (`node/setup/pack-npm.mjs`) at the end of the
same job is the second: the npm package **`@abap2ui5/node-runtime`**,
assembled in a staging directory outside the checkout from `node/output`,
`node/setup/setup.mjs` (the hook `output/init.mjs` imports by the relative
path fixed in `node/setup/abap_transpile.json`), `node/setup/own-apps.mjs`
(the bin `abap2ui5-own-apps`, deprecated: a host's own transpiled classes out
of a transpile's output, their imports pointed at the package's `output/` -
how "Your own apps" worked until 1.147.0, kept for the hosts that call it),
`node/setup/transpile.mjs` (the bin `abap2ui5-transpile`: the README's whole
"Your own apps" recipe as one command - the transpiler at the recorded
version, open-abap-core and express-icf-shim at the recorded commits, the
framework's `downport/` and the host's classes in ONE transpile into an
output of the host's own, and that output's `host.mjs`; one transpile, one
transpiler version, nothing rewritten, as the transpiler's maintainer asked
for in abaplint/transpiler#1999; `--unit-tests` switches the transpiler's
ABAP Unit runner on for the host's own test classes - `<output>/index.mjs`,
which holds nothing of the framework's, whose test includes are not packed -
so a repository that only wants its unit tests run on the package needs no
config of its own; `--check` runs the host's classes and one test class
through it), **`node/srv/host.mjs`** (the entry point, below - `node/srv/hostcore.mjs`
bound to `output/` through `node/srv/framework.mjs`, first claiming the
process with `node/srv/claim.mjs`), `node/srv/*.d.ts` (hand-written TypeScript declarations
for the three entry points, named by `types` in the manifest and on every
`exports` entry; `pack-npm.mjs` copies an explicit list of files, so it also
checks that every file the manifest points at - a bin, `types`, an export
target - is in the tarball), `node/srv/accelerate.mjs` (`accelerate()`, which
installs nothing since `@abaplint/runtime` 2.13.96 and says whether the runtime
is linear on large tables - kept as the `./accelerate` subpath for the hosts
that call it), `node/srv/compress.mjs` (the gzip middleware `createApp()` puts in
front, and the `./compress` subpath), `node/downport` (so a host can
transpile its own app
classes with the framework as a library - the README's "Your own apps") and
`node/setup/npm.README.md`. `node/setup/npm.package.json` is its manifest.
**It is deliberately not `node/package.json`:** a `package.json` inside
`node/` makes that directory an npm package root, so `npm run <script>` from
there stops walking up to this repository's scripts — `cd node && npm run
express` answers *"Missing script"*, which is what `node/playwright.config.js`
starts its web server with, and all four browser projects fail to boot. The
version is the framework's, set at pack time (the committed
`0.0.0-set-at-pack` is deliberate); the two `@abaplint` dependencies are
pinned to the **exact** versions in `package-lock.json`, because transpiler
output is tied to its runtime; the transpiler version, the commit, the build
time and the open-abap-core commit the transpile read (`node/deps`, at its
`fetch-deps.mjs` pin) go into the manifest's `abap2ui5` field - the last so a
host type-checks its own apps against the same standard library.

**It carries no browser-test fixture.** `prepare-transpile` folds every
ABAP class of `node/srv` into the transpile, so `node/output` holds the
`zcl_tst_*` apps the Playwright projects drive and `output/init.mjs` loads
them at boot - packed as they were in 1.145.0, every host started them on
`?app_start=`. `pack-npm.mjs` leaves out every `node/srv` object but
`zcl_sicf` and `zcl_serializer_live` (derived from the folder, not from a prefix), strips their imports
and TADIR rows from `init.mjs` / `_init.mjs`, and refuses to pack when any
fixture name is still in a file name or a file of the tarball. The checkout
keeps them: `npm run express` and the browser projects run the unstripped
tree.

**It carries no unit tests and no source maps.** The manifest's `files`
leaves out `output/*.testclasses.mjs`, the generated runners `output/index.mjs`
and `output/_unit_open.mjs`, every `output/*.map` and
`downport/**/*.testclasses.abap`: the framework's own suite runs here
(`npm run unit`), nothing a host loads or transpiles against was in those
files, and they were a third of the 21 MB every CAP project and every MCP user
installed per release (1.146.0). `pack-npm.mjs` refuses a tarball that carries
any of them, as it refuses one missing a file a host expects.

**It carries no `webapp/`, on purpose.** The GET page the framework serves
embeds the whole component - every module, view and stylesheet - from the
constants in `src/01/03`, which are transpiled with everything else, so the
page and the roundtrips come from one commit by construction and a Node host
needs no frontend files.

**`node/srv/host.mjs` is the entry point, and `npm run express` runs through
it.** It exports `initialize()`, `createHandler()`, `createApp()`, `serve()`,
`run()`, `exclusive()`, `outside()`, `withSession()`, `configureSessions()`,
`sessionCount()`, `sweepDrafts()`, `configureDraftSweep()`, `DRAFT_SWEEP_MS`,
`accelerate()`, `compress()`, `hostGuard()`, the interop functions
(`registerClass()` and its neighbours), `HANDLER_CLASS` and `HOST_API` - the
version of all of them as an integer, raised only when a documented export
changes incompatibly, so that a second host (the CAP plugin) needs nothing
but these exports: its draft store and the serializer that goes with it are
options of `initialize()`, one request through the shim is `run()`, a user
exit known only after the boot is `setExit()`, the rules an own draft store
shares with the shipped one are `draftExpiryHours()`, `draftChainWindow()`
and `draftNotFound()`, and the runtime's classes are `classOf()`,
`classNames()` and `classInfo()` instead of `abap.Classes`
(`node/tests/hostApi.spec.js`, which holds the names each `HOST_API` covers
and `host.d.ts` to them, and which `test_node` runs; "THE CONTRACT" in the
header of `hostcore.mjs`); `createHandler()`
queues the requests through `exclusive()` - one in the framework at a time,
because its per-request class-data and the shim's static server object exist
once per process here, not once per roll area (`node/tests/concurrency.spec.js`,
which `test_node` runs; the header of `host.mjs`, "ONE REQUEST AT A TIME", has the rest),
and runs each in its stateful session through `withSession()` - the host is
the ICF's session layer here: it keeps the sticky handler per `sap-contextid`
it issued and swaps it in and out around each request
(`node/tests/sessions.spec.js`, which `test_node` runs; "STATEFUL SESSIONS" in
the header of `host.mjs`); `initialize()` calls
`accelerate()`, which installs nothing - `@abaplint/runtime` from 2.13.96 on
has the linear LOOP ... WHERE over a sorted primary key and CP itself - and
warns once on an older runtime (`node/tests/accelerate.spec.js`; the file's
header has the rest), then installs the host's seams in the framework's
class-data - the user exit through `z2ui5_cl_ui5_user_exit=>set_instance( )`
(the shipped defaults, or the host's `exit`), so the repository lookup that
raises in this runtime and is deliberately not latched on a system is not
paid three times per POST, and `node/srv/zcl_serializer_live` through
`z2ui5_cl_ui5_app_cont=>set_serializer( )`, so the draft row carries an id
and the container stays live behind it next to its asXML, so the next
roundtrip gets the object instead of a parse (a second load of the id parses
the snapshot) - and arms the draft sweep, a timer that runs
`sweepDrafts()` (the store's `cleanup( )` plus the serializer's `sweep( )`,
inside `exclusive()`) every `draftSweepMs`, unref'd
(`node/tests/hostSeams.spec.js`, which `test_node` runs; "THE SEAMS" and
"DRAFT SWEEP" in the header of `host.mjs`, and `docs/agents/architecture-seams.md`
for what the live container changes); `createApp()`
puts `compress()` in front, the gzip the framework asks the ICF for and the
express shim cannot give it, under an Apache-style `"<tag>-gzip"` ETag the
framework's own `http_check_etag_match` answers with a 304
(`node/tests/compress.spec.js`, whose framework half `test_node` runs); `express.mjs` is the lines that call `serve()` with
`PORT`/`HOST` and print the log line `mcp-server` waits for ("Listening on").
One code path for the dev server and the package, so what CI drives in the
browser projects is what a host installs. It is packed as `srv/host.mjs` next
to `output/` and `setup/` — the same neighbours it has in the checkout — so its
relative imports need no rewriting. `express` is an optional peer, imported
lazily by `createApp()`/`serve()` only, and its range is **`^4.21.0 ||
^5.0.0`**: `@sap/cds` and `@cap2ui5/cds-plugin` accept express 4, and a peer
range without the host's major makes npm nest a second express (and some
eighteen dependencies) just for this package. So `host.mjs` uses nothing one
major lacks - `app.use(handler)`, not express 5's `/{*path}` route syntax -
and its header says what else. `--check` installs the tarball into a scratch
project with the pinned `@abaplint/transpiler-cli` and, **once per range of
the express peer**, drives it: `serve()` answers GET / with the component
embedded - gzipped, and revalidated to a 304 by its `-gzip` tag - and a POST
roundtrip, `createApp()` does the same mounted under
`/sap/bc/z2ui5`, no `ZCL_TST_*` is registered, the classes the scratch
project transpiles WITH `downport/` and the two libraries at the recorded
commits (`abap2ui5-transpile`) - an exception class of its own among them -
start through the output's own `host.mjs` in a process of their own, with
the output's `CX_ROOT` the one in the runtime, and what they raise the
framework catches, importing the package's entry point next to that output
is refused before it loads a second runtime, the runtime the package pins is linear on
large tables (`accelerate()` says so and changes nothing), and
`serve()` rejects on a port that is taken.

**Publishing is trusted publishing (OIDC), with a bootstrap.** The job holds
`id-token: write`, pins the npm that can publish that way, and hands the
tarball to `.github/scripts/npm-publish.mjs`. npm can only be pointed at a
workflow for a package that already exists, so the first version is published
by hand from the workflow artefact (RELEASING.md, "One-time setup — the npm
package"); until then the script ends in a **warning** and the run stays
green. Once the package exists, a failed publish is an error; a version
already there is a no-op, so a re-dispatch for a tag does not go red. A stored
`NPM_TOKEN` still works and takes precedence. Every job that publishes - this
one, `bsp` and the `release` job of `release.yaml` - runs in the environment
`release`, whose required reviewers, deployment rules and the `NPM_TOKEN`
fallback are repository settings (RELEASING.md, "One-time setup — the release
environment").

**The name.** Drafted first as `@abap2ui5/runtime` (next to the linter's
unrelated `@abap2ui5/render-runtime`), then as `@abap2ui5/node`; neither was
ever published. `node-runtime` says what a consumer does with it: run
abap2UI5 in Node.

Why a package AND a release tarball: the tarball is resolved by NAME from a
GitHub release and carries `node/deps` and `node/downport`, which is what a
tool that downloads and builds against it needs (`abap2UI5/mcp-server`). A
host that merely RUNS the framework — cap2UI5, a container, a serverless
function — is an ordinary Node project and already has `npm i`. Both ride
`backend-prebuilt.yaml` rather than `release.yaml` because the downport and
the transpile have already run there.

**A second package rides the same workflow: `@abap2ui5/bsp`** (`tools/bsp/`),
a UI5 app as an abapGit BSP and back — the code `npm run app2abap` writes the
BSP `Z2UI5` of `src/03/02` with, published so any other UI5 app can take the
same way into a system. Its job `bsp` in `backend-prebuilt.yaml` needs none of the transpile:
it tests the package (`npm run test:bsp`), packs it with the framework's
version and proves the tarball by installing it (`npm run pack:bsp -- --check`),
uploads it as an artefact and hands it to the same `npm-publish.mjs`, with the
same bootstrap — the first version by hand, then trusted publishing for
`backend-prebuilt.yaml` (RELEASING.md).

What the package promises is only what `host.mjs` and `output/init.mjs`
promise: everything else in `output/` is transpiler output, and its shape —
the static `ATTRIBUTES`/`METHODS` maps, `constructor_( )`, `~` becoming `$` —
is `@abaplint/transpiler`'s, not ours. A host that reaches into it couples to
the transpiler, and should say so in a test of its own.

## The generated branches: `702` and `cloud`

Both are built from `main` and **never edited**: the next push to `main`
writes over them, so a change made on one survives only until then and
disappears without a trace. A fix belongs on `main`.

| Branch | For | Built by | What differs from `main` |
|---|---|---|---|
| `702` | NetWeaver 7.02 to 7.4x | `auto_downport.yaml` | `src/` downported by abaplint, in place, without the BSP `src/03/02` - the ICF node and its handler only |
| `cloud` | BTP ABAP environment, S/4HANA Public Cloud | `auto-cloud.yaml` | `cloud/src/03` in place of `src/03`, `app_source/` as the Fiori project `app/`, the ABAP language version in `.abapgit.xml`, the branch's own `abaplint.jsonc` and `README.md` - laid over the tree of `main`, in place, so the rest of the repository is carried as on `702` |

Until 2026-11 the ICF node, the BSP and the cloud service were not in this
repository's `src/` at all: they were built here and pushed into branches of
[abap2UI5/frontend](https://github.com/abap2UI5/frontend) (`standard_new`,
`cloud_new`), which an installation pulled as a second repository. They are
`src/03` and the branch `cloud` now - the node, the BSP and the HTTP service
under the names they had, the handler as `z2ui5_cl_ui5_icf_handler` - and
that repository is retired. The legacy classes that left `src/99` are in
[abap2UI5-ext](https://github.com/abap2UI5/abap2UI5-ext).
