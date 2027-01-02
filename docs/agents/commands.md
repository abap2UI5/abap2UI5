# Build & validation commands

> Extracted from `AGENTS.md`, which keeps only the three headline commands
> and points here. The commands worth knowing, with what each decides;
> `npm run` lists every script `package.json` has.

Install dependencies: `npm ci` (frontend gates additionally need
`npm --prefix bundle ci` — `verify:full` runs that itself)

Run `node tools/agent.mjs` for offline guide and client API lookup.
Verify chapter and method selection with `npm run check:agent`.

## Validation sequence

Four commands, all **non-destructive** — they never modify `src/` or
`abaplint.jsonc`. (One nuance: `verify`'s final app2abap drift gate re-runs
the `src/01/03/` generation in place — on an in-sync tree the output is
byte-identical, and a difference is exactly the drift the gate exists to
fail on.)

```bash
npm run check        # Fast inner loop: abaplint only (seconds) — run this while iterating
npm run gates        # The static gates (run-gates.mjs, one sub-second Node
                     # script per rule) in one process (~4s). Reports
                     # EVERY failure, not just the first, and names the npm script
                     # that reruns each one - the local half of what
                     # check_gates.yaml's per-step `!cancelled()` does in CI
npm run verify       # Gate before every PR (.github/scripts/run-verify.mjs):
                     # runs ALL independent checks first (abaplint, gates,
                     # chain layout, eslint, the cloud target, the service
                     # packages)
                     # CONCURRENTLY - buffered per member, reported in order,
                     # every failure at once - then the dependent pipeline
                     # in order: downport -> transpile -> unit -> JS unit
                     # specs -> app2abap drift gate -> the tree of the
                     # branch cloud (matches CI)
npm run verify:full  # the same runner with --full: verify + the frontend gates
                     # (ui5lint zero-error gate, the type check, the bundle's
                     # eslint, the Prettier check) as four more members;
                     # installs bundle/node_modules itself when it is
                     # missing. Run when bundle/webapp/ changed
```

`npm run verify` downports into `node/downport/` and runs the transpiled unit
tests from there, so the working tree stays exactly as you left it. Use
`npm run check` for the tight edit/validate loop and `npm run verify` before
opening a PR. Do **not** use `npm run auto_downport` for validation — see
AGENTS.md rule 9.
The app2abap drift gate needs the frontend toolchain and installs
`bundle/node_modules` itself when it is missing (only then — no reinstall on
every run).

**What `verify` still does not cover** (CI-only): the browser e2e tests
(`test.yaml`, the `browser` matrix — needs browsers + the UI5 CDN), the express
smoke test (`test.yaml`, `test_node`), and the namespace-rename test
(`abaplint.yaml`).

**One dependency is no longer patched in place.** `npm run downport` used to run
`node/setup/patch-abaplint-downport.mjs` first, which rewrote the installed
abaplint's table-expression outline to keep the ROW reference
(`READ TABLE ... ASSIGNING`) instead of copying it into a work area - without
it `_bind( tab / tab_index )`, the cell binding, is refused in every downported
build. abaplint ships that lowering itself from 2.120.51
(abaplint/abaplint#4276), so the pin bump deleted the script and its call here
and in `samples-controls/scripts/e2e-build.mjs`. `test_bind_tab_cell` (in
`z2ui5_cl_ui5_client`'s test class) still proves the cell form through the
transpiled suite - now against stock abaplint, so a failure there is an
upstream regression rather than a missing patch.

**Four more went the same way, and with them the last patch script.**
`node/setup/patch-open-abap-core.mjs` patched the pinned open-abap-core
checkout four times: `cl_abap_typedescr=>describe_by_name` learned the
absolute spelling of a type name (`\TYPE=STRING`,
`\TYPE-POOL=ABAP\TYPE=ABAP_BOOL`, the spelling S-RTTI resolves a serialized
component by); the asXML writer of `CALL TRANSFORMATION id` escaped
character values (a string CONTAINING markup - the S-RTTI payload of every
draft with a generic data reference - came back truncated); a line feed
travelled as `&#10;` (the parser stripped every literal one, so a text area
lost its line breaks across the draft); and the parser resolved `&amp;` last
(it resolved it first and so double-unescaped an escaped payload inside an
escaped value - `<b>` in a cell of a generic table came back as markup).
Without them no draft carrying a TYPE HANDLE table restored in the transpiled
backend (`ltcl_test_app_root4->test_tab_ref_gen` was skipped for exactly
that). All four are upstream now - the last two as open-abap/open-abap-core
#1225 and #1227, which stopped the parser stripping line feeds and taught it
to resolve character references - so the pin moved to `f64963e`, the script
and the `lib/anchored-patch.mjs` routine it was the only caller of are gone,
and `npm run auto_transpile` no longer patches anything before it transpiles.

A fifth and sixth patch lived next to them until 2026-09-10, in
`node/setup/patch-abaplint-runtime-assign.mjs`: the installed
`@abaplint/runtime` answered sy-subrc 4 for a dynamic ASSIGN through a missing
component instead of throwing a TypeError, and reached a PRIVATE attribute
through the transpiler's friends map. Both are upstream now - the first as
abaplint/transpiler#1822, the second as larshp's own `4b2a506` - so the pin
moved to 2.13.83 and the script is gone. That is the intended end of one of
these: the anchor stops matching, the transpile fails loudly, and the patch is
deleted rather than re-anchored.

**Pinned git dependencies:** abaplint and the transpiler clone three upstream
repos (steampunk API intersection, open-abap-core, express-icf-shim). These
are pinned to fixed SHAs via `node node/setup/fetch-deps.mjs` (auto-run by
`check`/`downport`; materializes `node/deps/`, gitignored) so a build cannot
turn red because an upstream moved. Bump pins deliberately: `--print-latest`,
edit the SHAs in `fetch-deps.mjs`, `npm run verify`. Without network the tools
fall back to a floating HEAD clone — treat unexplained lint/transpile failures
in untouched code as a possible upstream move only in that fallback case.

## App starters

See [starter setup](first-pass.md). Use `npm run check:starters` for snapshots and context budgets, `npm run agent:golden` for browser flows and `npm run agent:check -- <directory>` for one app.

## AI app benchmark

See [the benchmark guide](app-benchmark.md) for input layout, scoring and release comparisons.

- `npm run benchmark:study -- --runs 5 --label model-A --input trials --out reports` summarizes independent runs.
- `npm run benchmark:apps -- --prompts` lists the app tasks. Use `--input` and `--label` to score a run.
- `npm run benchmark:pair -- --input answers --label model-A --out reports` compares saved unaided and guided answers.
- `npm run check:benchmark` tests prompts and scoring without a model or browser.
- `npm run benchmark:smoke` tests a wrong answer and its repair in Chromium, without a model.

## Other commands

| Command | Purpose |
|---|---|
| `npm run deps` | Fetch the pinned git dependencies: the three libs of abaplint and the transpiler into `node/deps/`, the embed control into `tools/deps/` (auto-run by `check`/`downport`; `-- --print-latest` shows upstream HEADs for a pin bump) |
| `npm run check:abapgit` | The abapGit round-trip gate — byte format of every file under `src/` (BOM, LF, terminating newline, tabs, file-name case), sidecar/package completeness, `<CLSNAME>`/`<LANGU>`/`<WITH_UNIT_TESTS>` against the source, and `class_constructor` in the PUBLIC section. Covers the vendored mirrors `src/00/01` and `src/00/02` too, where abaplint reports the compile rules alone (part of `verify`, gated in `check_gates.yaml`; background in `.claude/skills/abap-check/SKILL.md`) |
| `npm run check:atc` | The extended-check (SLIN/ATC) gate — a sequential read without `"#EC CI_SORTSEQ` (`LOOP AT … WHERE`, `READ TABLE … WITH KEY`, and a table expression keyed on a component — the last two in production code only, since test classes hold 76 of the 86 matches and none of them is shipped), an empty `CATCH` without `##NO_HANDLER`, `FIND`/`REPLACE … REGEX` without `##REGEX_POSIX`, a `SELECT` with no `WHERE` clause and no `"#EC CI_NOWHERE`, a text symbol (`'text'(001)`) passed to a parameter, a range-table `VALUE` row without `sign`/`option` or with a literal outside their domain (`'eq'`, `'ZZ'`), and an ABAP Doc block that documents nothing (before a chain keyword, inside a parameter list, before a section end, or separated from its declaration by a plain comment). Scoped to this repository's own ABAP (`src/00/01`, `src/00/02` are upstream mirrors, `src/99` is frozen). abaplint models none of these (part of `verify`, gated in `check_gates.yaml`; background in `.claude/skills/abap-check/SKILL.md`) |
| `npm run check:cause` | Fail when a raise inside a `CATCH` inlines the caught exception's `get_text( )` into its own message instead of passing it as `previous` — that flattens the chain the single top-level catch renders into the 500 body (`.github/scripts/exception-cause-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:rule-options` | Fail when an abaplint rule in one of this repository's configurations is an object that leaves out an option the rule turns on by default (abaplint does not merge the defaults in, so the option is off: `sequential_blank` without `lines` never reported), names an option the rule does not have, names a rule abaplint does not know, or has a severity other than Error (the CLI exits 1 on errors only). The defaults come from `abaplint --default` of the pinned version (`.github/scripts/rule-options-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:version` | Fail when `package.json`'s version and the `version` constant in `src/02/z2ui5_if_app.intf.abap` disagree — two files on purpose (one ships, one does not) and nothing but this holds them together — or when `.abapgit.xml` does not name that constant as its `VERSION_CONSTANT`, without which abapGit shows no version for an installation (`.github/scripts/version-sync-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:conventions` | The rules in `.github/shared/CONVENTIONS.md` a script can decide — workflow file naming, the `CLAUDE.md` pointer, that a `.gitattributes` exists, and one `actions/setup-node` pin under `.github/` (`.github/actions/setup/action.yml` owns it; `trigger_local.yaml` and the shared workflows have to equal it). This repository declares the ecosystem's conventions and broke most of them; the workflow names that predate the rule are exceptions **by name** and the list only shrinks (the gate prints the current count) (`.github/scripts/conventions-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:naming` | Fail when a global class of the framework is `FINAL` or keeps a member in its `PRIVATE SECTION` (vendored `src/00/01`/`src/00/02` excepted) - and when an object outside the public API (`src/02`) and the frozen package (`src/99`) carries no `ui5` / `ui5f` segment — abaplint's `object_naming` only checks the `Z2UI5_` prefix, so an object under `src/01` whose segment is anything but `ui5` / `ui5f` passes every lint otherwise (`.github/scripts/object-naming-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:dynamic` | Fail when a `Z2UI5_*` name written as a **string literal** (dynamic lookup, `CREATE OBJECT TYPE (name)`) resolves to no object in `src/` — nothing else resolves those, and a literal naming nothing reads as "not implemented" at runtime (`.github/scripts/dynamic-name-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:rename` | The other half of `check:dynamic`: fail when a string literal in `src/00`–`src/02` production code names an object this repository **does** ship (`` `Z2UI5_IF_APP` ``, also behind `\CLASS=` or before `~`/`=>`/`->`). `abaplint --rename` rewrites references and leaves literals alone, so a renamed installation looked those names up under the original namespace — every app start refused, no exit, no monitor. Name the object through a typed, unbound reference and `z2ui5_cl_ui5_util_context=>rtti_get_ref_type_name( )` instead. Test classes, `src/99` and the generated `src/01/03` are out of scope (`.github/scripts/rename-literal-gate.mjs`; part of `verify`, gated in `check_gates.yaml`; `npm run rename` runs it again with `--renamed` over the rename output) |
| `npm run check:prose` | The same rule for **prose** — every `Z2UI5_*` name in the changelog, AGENTS.md, `docs/`, the skills and the README names an object this repository ships. A rename sweep fixes the code, because the code is what fails; prose has no compiler (`.github/scripts/prose-name-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:skills` | Fail when a linter rule id named in a skill's `Linter:` / `Gate:` line no longer exists — that is a claim about **another** repository, which renames and retires rules on its own schedule (`.github/scripts/skill-rule-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:scripts` | Fail when a repository of the ecosystem does not answer to `npm run check` and `npm test` — CONVENTIONS §3 as a program; five of ten answered "Missing script" until it existed (`.github/scripts/scripts-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:toolchain` | Fail when a repository of the ecosystem does not declare the same toolchain — `engines.node` `>=22`, `.nvmrc` `22`, a `license` — CONVENTIONS §4 as a program. It was the one section nothing decided, and seven of the nine repositories had no `.nvmrc` at all while `playground` asserted the version in prose and declared neither. Drift that predates the gate is named in its `EXCEPTIONS` list, which only shrinks (`.github/scripts/toolchain-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:ecosystem` | The shape of `.github/ecosystem.json` - the dependency map of the ecosystem: every repository, its kind, default and published branches, whether it is released with the core version, what it depends on and the file and field that pins it, its check command, the `z2ui5_t_NN` tables it ships (one owner per number; the run names the next free one) - and the core's own entry against this working tree (its pins and its tables are files here). `npm run check:ecosystem -- --live` additionally asks GitHub and npm whether every pin the map names still stands with the value it records and still exists, and whether each addon's tables are the ones its tree holds; not part of `gates` - a pin that moved over there is news about that repository (`.github/scripts/ecosystem-map.mjs`; offline half part of `verify`, gated in `check_gates.yaml`) |
| `npm run ecosystem:canary -- --repo <owner/name> --dir <checkout>` | One consumer from the map, linted against this repository's `main`: its abaplint pins on the core (not the 702 line) are pointed at `main` in the checkout - never committed - then abaplint runs over its `canary.lint` configs and, where it has one, its own `npm run rename`. `--matrix` prints the consumers as a GitHub Actions matrix, `--abaplint-version <checkout>` the abaplint to lint one with (this repository's, or the consumer's own while its package.json holds `@abaplint/cli` in `updateDeps.skip`), `--report <dir>` the results as Markdown. `ecosystem-canary.yaml` runs it nightly over every consumer and opens or updates one issue when one breaks (`.github/scripts/ecosystem-canary.mjs`) |
| `npm run release:ecosystem -- <X.Y.Z>` | The ecosystem release after the core release - every repository the map marks `with-core` gets `X.Y.Z` on its default branch and `X.Y.Z-702` / `X.Y.Z-cloud` where it has those branches, existing tags skipped. **A dry run unless `--apply` is given**; `--only <owner/name>,...` narrows it. Reads by `git ls-remote`, writes by `gh release create` as the account `gh auth status` shows; `--apply` refuses while the core's own tag is missing (`.github/scripts/release-ecosystem.mjs`, RELEASING.md "Release order") |
| `npm run check:shared` | Fail when a file this repository is the SOURCE of differs from the copy in a sibling repository (the list, and how each copy is compared, is the `.github/scripts/` row in `docs/agents/repository-map.md`) (`.github/scripts/shared-file-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:shared-scripts` | The tests of the two shared build scripts this repository is the source of, `.github/shared/rename.mjs` (the namespace rename every addon and corpus runs) and `.github/shared/update-deps.mjs` (the monthly dependency update; this repository runs the source itself): the JSONC reader, `global.exclude` passed through, the `--out` guard, the accepted names, the root-level run config and both abaplint output layouts, the name lengths, an object that kept its old name, the ICF node of the namespace, the transpiler field, which ranges move, the members of an npm workspace, the file layout kept, the action pins (node's own runner, under a second). `check:shared` proves the copies equal the source, this that the source is right (`.github/scripts/shared-scripts.test.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:mirrors` | The other direction: `@abap2ui5/linter` mirrors closed sets defined here (the curated formatters, the frontend actions, the companion controls, the abapGit object layout) and is not a dependency of this repository, so a rename here is silent until its weekly sync files an issue days later. From the linter's next release on it compares its copies with `.github/shared/linter-manifest.json` of this checkout rather than parsing the sources, so the gate's verdict and `check:linter-manifest` rest on the same file (`.github/scripts/linter-mirror-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run linter-manifest` | Regenerate `.github/shared/linter-manifest.json` — the closed sets `@abap2ui5/linter` mirrors (frontend action whitelists, curated formatters, companion controls, `cs_event`, message box types, the object layout), read from their sources here instead of being parsed out of this repository by the linter. Run it after changing any of them and commit the file; `npm run check:linter-manifest` is the `--check` half and names the keys that changed (`.github/scripts/generate-linter-manifest.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:linter-manifest-readers` | The tests of the readers `generate-linter-manifest.mjs` finds the sets with (node's own runner, under a second): the cases the linter's parsers were tested with before they moved here, and the comment traps each one met. `check:linter-manifest` cannot catch a reader that drops a member - the manifest and the check would agree (`.github/scripts/generate-linter-manifest.test.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:samples-md` | Fail when a generated `SAMPLES.md` row stops matching the format `abap2UI5/mcp-server` and `abap2UI5/docs` parse — three generators, two readers, none in the same repository, and a reader that stops matching answers "there are no samples for that" instead of failing (`.github/scripts/samples-md-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:changelog` | Fail when `changelog.txt` and the release-notes page in `abap2UI5/docs` disagree about which releases exist or when they shipped. The two are deliberately different documents; they may not differ about the facts. The one exception is the release job: with `ABAP2UI5_RELEASING` set, the version being released may still be missing on the docs page, which gets its section after the release (RELEASING.md, step 5) (`.github/scripts/changelog-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:changelog-entry` | CI-only PR gate: when the pull-request diff touches `.github/api-snapshot.json` or `src/02/**`, `changelog.txt` must have gained a line under the `unreleased` heading — a public-contract change is user-visible by definition. A change of `z2ui5_if_app=>version` and nothing else (the release cut) needs none. On every pull request: every `unreleased` entry line a hunk removes has to be still in the file (the release cut moves them) or be reworded by a line the same hunk adds (at least half of the words shared, one added line per removed line) — three squash merges dropped the lines of the PR merged before them (#2853, #2877, and #2884, which wrote its own line over the one of #2882); a deliberate removal carries a `Changelog-Removed: <why>` commit trailer. Needs a diff base (`BASE_REF` or first argument), which the working tree does not have, so it is deliberately not part of `npm run gates`/`verify` (`.github/scripts/changelog-entry-gate.mjs`; gated in `check_gates.yaml` on pull requests only) |
| `npm run check:modules` | Fail when a `sap.ui.define` dependency array in `bundle/webapp/` names a UI5 module outside the reviewed 1.71 list — the floor 404s it and the ui5loader drops the WHOLE component (AGENTS.md rule 12; `.github/scripts/frontend-module-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:eslint` | ESLint over the Node side of the repository — `.github/scripts/`, `tools/`, `node/`. `bundle/eslint.config.mjs` covers only `webapp/**`, so everything that BUILDS and CHECKS the frontend was uncovered; root `eslint.config.mjs` is the flat config (part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:audit` | `npm audit` over both lockfiles (root and `bundle/`) against the accepted-advisory list in `.github/scripts/npm-audit-gate.mjs` — each accepted GHSA id carries the reason it can stay; fails on a new high/critical advisory or on an accepted one the audit no longer reports, and says so and passes when the registry is unreachable. Not part of `gates`/`verify` (it asks the registry about the whole tree, and a new advisory would turn every unrelated pull request red); `npm-audit.yaml` runs it weekly and on lockfile changes |
| `npm run check:render` | The linter's **render** half over this repository's own app classes — every view a class builds survives a real `XMLView.create`. Needs `@abap2ui5/linter-render` (~123 MB; published as `@abap2ui5/render-runtime` up to 0.7.0, the workflows take whichever carries the linter's version), which is installed by `render-gate.yaml` / `bump-linter.yaml` and deliberately not a devDependency, so this is not part of `verify` |
| `npm run backlog` | Regenerate the four backlog pages and `backlog/ISSUE.md` (the body of abaplint/abaplint#4873, pasted there after every item change; `done` items - merged upstream - are ticked there) from `backlog/items/` and the skills' `**Backlog:**` lines; `npm run check:backlog` is the `--check` half (see `backlog/README.md`) |
| `npm run plugin` | Regenerate the copies in `plugin/` (the Claude Code plugin `.claude-plugin/marketplace.json` installs), `plugin-copilot/` (the same plugin for GitHub Copilot, its commands and agent translated from `plugin/`) and `skills/` (the four skills in the Agent Skills format, for `npx skills add`) - from `.claude/skills/`, `docs/agents/building-apps.md` and `plugin/`'s commands, agent and manifest; run it after editing any of them. `npm run check:plugin` is the `--check` half: it fails when a copy is stale, when a skill is neither shipped nor excluded, when a Copilot copy keeps a Claude-only token, or when one of the three folders holds a file nothing generates (`.github/scripts/generate-plugin.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:agent-data` | Validate [agent data](agent-data.md) against the API snapshot, linter metadata, ABAP examples and tests. |
| `npm run client-api` | Generate `docs/agents/app-api.json` from the app, client and view builder declarations, including available ABAP Doc parameter descriptions. Regenerate `docs/agents/client-api.md` from `src/02/z2ui5_if_client.intf.abap` - the client API as an index: every method's signature with the first paragraph of its documentation, the obsolete methods in a list of their own, the names in the `cs_*` constant structures. Run it after changing the interface, then `npm run plugin`, which carries the file into the skill copies as `references/client-api.md`. `npm run check:client-api` is the `--check` half: it fails when the committed file is not what the interface produces, and the generator fails on a `cs_*` structure it has no description for (`.github/scripts/generate-client-api.mjs`; gated in `check_gates.yaml`) |
| `npm run check:plugin-hook` | The tests of the plugin's PostToolUse hook `plugin/hooks/lint-abap-class.mjs` (node's own runner, a few seconds): hook payloads on stdin against fixture projects written to a temp folder - silent exit 0 for a non-ABAP file, a project without the linter, an unreadable payload and `ABAP2UI5_LINT_HOOK=off`; exit 2 with rule id and `file:line` for a typo'd control; the project's `abap2ui5lint.jsonc` honoured. Needs `npm ci` (it links this repository's `@abap2ui5/linter` into the fixtures). Part of `verify`, gated in `check_gates.yaml` |
| `npm run check:plugin-formats` | Parses what `npm run plugin` wrote the way its consumers do (node's own runner, under a second): every `SKILL.md` frontmatter through a YAML parser against the Agent Skills rules (name = folder, description at most 1024 characters), the Copilot prompt files, CLI commands (no shell pre-approved) and custom agent, the Copilot `plugin.json` (component paths exist) and `.mcp.json` (the server the Claude manifest registers) (`.github/scripts/plugin-formats.test.mjs`). Needs `npm ci` (js-yaml). Part of `verify`, gated in `check_gates.yaml` |
| `npm run backlog:probe` | Run an item's `<id>.probe.mjs` over the sibling checkouts — measure a proposed rule against the code it would judge, so a proposal carries its own false-positive count instead of asking a maintainer to take the author's word for it |
| `npm run backlog:mine` | Find candidates nobody wrote down: the `IMPROVISED` deviations in samples-controls' `meta/` sidecars are a record of what the framework could not express, kept weeks before anybody files anything |
| `npm run backlog:filed` | Ask GitHub what happened to every item with `state: filed` — the backlog cannot see when its own claim about another repository stops being true. Reports, with the merge date for `state: done` + `done:`; changes nothing |
| `npm run check:specs` | Fail when a spec under `node/tests/` is not in `docs/agents/test-inventory.md`, or the inventory names one that is gone — the list is how a reader finds out whether a frontend module is already covered, and one that quietly stops being complete answers "no spec" for a module that has one (`.github/scripts/spec-inventory-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check` / `check:cloud` | abaplint against standard ABAP (the root `abaplint.jsonc`, the full rule set, the house format included, over `src/00` - `src/02` and the test server's ABAP in `node/srv`; the two vendored mirrors are held to the compile rules only) / against ABAP Cloud (part of `verify`) |
| `npm run check:js` | JS unit specs for the real `bundle/webapp` modules, no browser needed (part of `verify`) |
| `npm run check:frozen` | Fail when the branch adds anything under `src/99/` - the frozen legacy package left the core on 2026-11-17 (abap2UI5-ext holds it) and the gate keeps it gone; its `MOVED_OUT` is the record of what went where (part of `verify`) |
| `npm run check:frozen-only` | Fail when a public method of `z2ui5_cl_ui5_util_context` or of `z2ui5_cl_ui5_util_http` has no caller in `src/00`–`src/02` (a test class is no caller) — both classes are trimmed to what this repository uses, and the abap-util sync would harvest a leftover of the context class into the catalog. The HTTP class came under the gate when its outbound client was removed (2027-01-01, #3202); `get_query` is its one recorded exception, in the gate's `OWNERS`. Until 2026-11-28 it also guarded the symbols marked `FROZEN-ONLY` for the legacy classes of abap2UI5-ext, which call `z2ui5_cl_util` there now (`.github/scripts/frozen-only-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:icons` | Fail when a `sap-icon://` name under `src/` or `bundle/webapp/` is not in the UI5 1.71 icon font (`.github/scripts/ui5-icon-gate.mjs`; part of `verify`, gated in `check_gates.yaml`; see AGENTS.md rule 21) |
| `npm run check:ui5` | The ui5lint zero-error gate over the two UI5 projects - `bundle/` and `app_source/`, each with its own `ui5lint.config.mjs` - with the linter installed in `bundle/` (`.github/scripts/ui5lint-gate.mjs`; part of `verify:full`, needs `bundle/node_modules`) |
| `npm run check:types` | TypeScript `checkJs` over `bundle/webapp/**` (`bundle/tsconfig.json`, no emit, nothing shipped changes). No UI5 typings on purpose: they describe the current release, and the frontend has to run on 1.71, so `sap` stays `any` (`bundle/types/globals.d.ts`) and the check covers the frontend's own code and its DOM use. A DOM narrowing is a JSDoc cast, never a code change (part of `verify:full`, gated in `UI5_2X.yaml`, needs `bundle/node_modules`) |
| `npm run check:api` | The `src/02` public-API contract gate — compares against `.github/api-snapshot.json` (see AGENTS.md rule 5; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:guide` | Fail when `docs/agents/building-apps.md` names a client method or `cs_*` constant the API does not have (part of `verify`) |
| `npm run check:asserts` | Fail when a `FOR TESTING` method asserts nothing — it proves only that the code does not dump, while the report counts it as a passing test (`.github/scripts/assertion-gate.mjs`; part of `verify`, gated in `check_gates.yaml`). Same scope as `check:atc`: `src/00/01`, `src/00/02` are upstream mirrors and `src/99` is frozen |
| `npm run check:downport` | Fail when a 7.02 built-in function (`to_upper( )`, `substring( )`, …) stands in the key of `DELETE TABLE … WITH TABLE KEY` — a position that only becomes a general expression position at 7.40, so the downported statement does not compile on 7.02/7.31 (`.github/scripts/downport-operand-gate.mjs`; part of `verify`, gated in `check_gates.yaml`; #2664). The `READ TABLE … WITH [TABLE] KEY` operand and the operand of a predicate expression (`condense( val ) IS INITIAL`) are abaplint's `check_syntax` at v702 since 2.120.125 was measured (2026-11-29) and fail `npm run downport`. Same scope as `check:atc` |
| `npm run check:pins` | Fail when a library in `node/setup/abap_transpile.json` has no sha pin in `node/setup/fetch-deps.mjs` — the transpiler would clone it at floating HEAD, the exact state the pins exist to rule out (`.github/scripts/transpile-pins-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:csp` | The default-CSP gate — every external host in the policy `z2ui5_cl_ui5_user_exit` ships comes from its own `lv_ui5_hosts` list (SECURITY.md: "only the UI5 CDN hosts, nothing else", after general-purpose CDNs once rode along), that list holds only reviewed UI5 CDN hosts, and `script-src` is explicit and carries no `data:`/`blob:` — a data: script source turns any HTML-injection foothold into script execution (`.github/scripts/csp-default-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:sbom` | The SBOM gate — the release's bill of materials (`tools/sbom.mjs`: abap2UI5's ABAP objects, its frontend, the projects of `LICENSES-THIRD-PARTY.txt` copied into `src/00`, and UI5 as the one runtime dependency it does not carry) is complete: a component per section of that file, no other licence header of somebody else and no minified file under `src/` or `bundle/webapp/`, and the generator writes a CycloneDX 1.5 document with the `package.json` version, a hash per part and the same bytes on a second run (`.github/scripts/sbom-gate.mjs`; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:release` | The release-readiness gate — the tag, `package.json`, `z2ui5_if_app=>version` and `changelog.txt` all name the same version, and the `unreleased` section is empty (the cut MOVES the entries under the version heading; a copy would publish them again next release) (`.github/scripts/release-gate.mjs`; run by `release.yaml` before anything is published, and by hand before tagging). Not part of `verify`: a normal commit is not a release |
| `npm run coverage` | What `npm run unit` covers, **per ABAP file** — the transpiler's source maps point back at the `.clas.abap`, so V8's coverage of the transpiled JS, mapped back by the script itself, measures ABAP lines with ABAP line numbers. Needs the transpiled tree (`npm run downport && npm run auto_transpile`). A report, not a gate, and not part of `verify` — see "What the suite covers" |
| `npm run check:abap2ui5` | The [abap2UI5-linter](https://github.com/abap2UI5/linter) over this repository's OWN app classes — the ones under `src/01/04`/`src/02` plus the test-server apps in `node/srv`. They are what an app developer copies from, so the corpus shipped to be imitated is checked with the tool shipped for imitators. Its reason for being here is `chain-house-layout`, the builder-chain layout rule (one call per line, four spaces per level, the closing call in the column of the element it closes) — nothing else formats a chain, abaplint's `indentation` does not reach into one. `npm run fmt:chains` applies it. Config and the two rule decisions: `abap2ui5lint.jsonc` (part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:formatter` | The curated-formatter scope gate — the exports of `bundle/webapp/model/formatter.js` must match the gate's justified manifest and the module must hardcode no ValueState/icon URI (see AGENTS.md rule 19; part of `verify`, gated in `check_gates.yaml`) |
| `npm run check:app2abap` | Regenerate `src/01/03/` from `bundle/webapp/` - and the BSP of `src/03/02` from `app_source/webapp/` - and fail on drift (mirrors `check_app2abap.yaml`; regenerates in place; installs `bundle/node_modules` when missing; part of `verify`) |
| `npm run downport` | Downport `src/` into `node/downport/` for 7.02 compatibility (non-destructive; the step `verify` runs). A not-found table expression runs `ASSERT 1 = 0.` (the downport rule's `tableExpressionNotFound` in `abap_702.jsonc`). A `DATA … LIKE` a generically typed field symbol in the output, which 7.02–7.4x refuse, fails its `abaplint --fix` run (v702 `check_syntax`, all generic types from abaplint 2.120.142 on) |
| `npm run auto_transpile` | Transpile the downported ABAP to JS into `node/output/` |
| `npm run unit` | Run the transpiled unit tests. **Needs the transpiled tree** (`npm run downport && npm run auto_transpile`) — it is generated, not committed, and `node/setup/require-transpiled.mjs` says so instead of letting node answer `MODULE_NOT_FOUND` on a file nobody wrote by hand. `test.yaml` never hits that: its `transpile` job builds the tree once and every downstream job unpacks it |
| `npm run pack:backend` | Pack the built backend — `node/downport`, `node/output` and `node/deps` (without their `.git` directories), plus a `backend-manifest.json` at the archive root naming the version, commit, build time, node and transpiler versions — into `backend-<version>.tar.gz` at the repository root (`-- --out <file>` elsewhere). Needs the transpiled tree (`npm run downport && npm run auto_transpile`) and refuses without it, naming the two commands. `backend-prebuilt.yaml` runs it on every published release and attaches the result; the asset name and the manifest are a contract `abap2UI5/mcp-server` reads instead of building the backend itself (`node/setup/pack-backend.mjs`) |
| `npm run pack:node-runtime` | Pack the built framework as the npm package `@abap2ui5/node-runtime` — `node/output`, `node/setup/setup.mjs`, `node/srv/host.mjs` (the entry point), `node/downport` and `node/setup/npm.README.md` under the manifest `node/setup/npm.package.json`, with the version set to the framework's and the two `@abaplint` dependencies pinned to the lockfile's exact versions — into `npm-package/` (`-- --out <dir>` elsewhere). No `webapp/`: the GET page embeds the component. Needs the transpiled tree and refuses without it. `-- --check` then installs the tarball into a scratch project and drives it as a host would (GET / answers with the component embedded, a class the scratch project transpiles against `downport/` registers in the running runtime) — needs the registry, a few minutes. `backend-prebuilt.yaml` runs it with `--check` on every published release and publishes the result (`node/setup/pack-npm.mjs`; docs/agents/ci-workflows.md, "The transpiled framework is a package") |
| `npm run bsp -- <command>` | The command line of `@abap2ui5/bsp` (`tools/bsp/`): `app2bsp` (a UI5 app folder as an abapGit BSP with its ICF nodes), `bsp2app` (a serialized BSP back to an app folder), `check` (the page rules). The package is what `npm run app2abap` writes the BSP `Z2UI5` of `src/03/02` with (`tools/app2abap/trans2abap.js`) and what any other UI5 app takes to become a BSP; its README is the usage |
| `npm run test:bsp` | The tests of `@abap2ui5/bsp` (node's own runner, no browser, a few seconds) — among them abap2UI5's own webapp through `app2bsp`, `check` and `bsp2app` and back, byte for byte. Gated in `delivery-check.yaml` |
| `npm run pack:bsp` | Pack `tools/bsp` as the npm package `@abap2ui5/bsp` into `npm-package/` (`-- --out <dir>` elsewhere), the version set to the framework's. `-- --check` installs the tarball into a scratch project and runs its three commands through the bin and the API through the export. `backend-prebuilt.yaml` runs it with `--check` on every published release and publishes the result, as for `@abap2ui5/node-runtime` (`tools/bsp/pack.mjs`) |
| `npm run cloud:build` | Build the tree of the branch `cloud` - abap2UI5 for ABAP Cloud - into the git-ignored `tools/out/cloud`: `src/` of main with `cloud/src/03` (the HTTP service, its handler, the IAM objects) in place of `src/03`, `app_source/` as the Fiori project `app/` with the backend URL turned to the HTTP service, and the `.abapgit.xml` with the ABAP language version. `auto-cloud.yaml` runs it on `main` and publishes the result as the branch; gated in `delivery-check.yaml` and the last step of `verify` (`tools/build-cloud.mjs`, whose header is the reasoning) |
| `npm run check:service` | abaplint over the two service packages, each with a config of its own because their handlers implement an ICF interface the released-API dependency of `check` / `check:cloud` does not hold: `src/03` (the ICF node, `z2ui5_cl_ui5_icf_handler` on `if_http_extension`, the BSP - `abap_service.jsonc`) and `cloud/src/03` (the same class on `if_http_service_extension` behind an HTTP service - `abap_service_cloud.jsonc`). Both resolve against the pinned open-abap-core and the framework itself. Part of `verify`, gated in `abaplint.yaml` |
| `npm test` | `npm run unit` plus the JS unit specs (`check:js`) — the two suites that run without a browser, so the outside developer's first `npm test` covers the frontend modules too. CONVENTIONS §3 asks every repository in the ecosystem to answer to it (`npm run check:scripts` is the gate). It carries the same transpiled-tree prerequisite, which is the whole reason the guard exists: §3 calls these the two names an outside developer types without reading anything first, so what they answer on a fresh clone is the repository's first impression |
| `npm run express` | Start dev server on port 3000 (`PORT`/`HOST` to change; it answers only requests addressed to `127.0.0.1`, `localhost`, `[::1]` or the `HOST` name, from a page there — `ALLOWED_HOSTS=<name>,<name>` adds names, `ALLOWED_HOSTS=*` any, `node/srv/hostguard.mjs`) — through `node/srv/host.mjs`, the entry point of the npm package `@abap2ui5/node-runtime`, so the dev server and the package share one code path |
| `npm run express:live` | The dev server for work on the frontend: like `npm run express`, but `GET ?z2ui5-bundle` (and `=devtools`) is answered from `bundle/webapp` as it is on disk at that moment - edit a file, reload the page, no `app2abap` and no transpile in between. The page itself, its app and the control (`app_source/webapp`) come from the built backend and are not live: they are the page's inline script, named by hash in its CSP. Needs the transpiled tree like `express`; a change still needs `npm run app2abap` before it is committed (`node/srv/live.mjs`) |
| `npm run sbom` | The release's software bill of materials as CycloneDX 1.5 JSON on stdout, or into the file named after `--` (`tools/sbom.mjs`; `release.yaml` attaches it to every release as `abap2ui5-<version>.cdx.json`) |
| `npm run app2abap` | **Canonical** full regeneration pipeline: Prettier (`app` format) → generate → abaplint normalize. Use this after editing `bundle/webapp/` so only truly-changed `src/01/03/` files differ - and after editing `app_source/webapp/`, which the page class of `src/01/03` and the BSP `Z2UI5` of `src/03/02` are both written from |
| `npm run auto_app2abap` | Generate ABAP string constants from `bundle/webapp/` (raw, **un-normalized** — prefer `npm run app2abap` instead) |
| `npm run auto_abaplint` | Apply the house format: `abaplint --fix-rules` with the formatting rules of `abaplint.jsonc` and `abap_service.jsonc`, listed once in `.github/scripts/auto-abaplint.mjs`. The same rules gate the format in `check` and `check:service` |
| `npm run rename` | Test namespace-rename transformation via abaplint (`.github/scripts/rename-run.mjs`: `.github/abaplint/rename.jsonc` run from a copy at the root, so the output is `.github/abaplint/output/src` in every `@abaplint/cli` - 2.120.122 writes it relative to the config's folder), then scan the renamed output for a literal still naming an object by its original name (`rename-literal-gate.mjs --renamed`), then `src/03` and the frontend under the installation's own UI5 identity (`rename-service.mjs`, `rename-frontend.mjs`: no `z2ui5.Component`, `"id": "z2ui5"`, `z2ui5/core/` left), then the same for the cloud tree (`rename:cloud`) |
| `npm run auto_downport` | **CI only** — destructive variant that rewrites `src/` in place to produce the `702` branch, and leaves the BSP `src/03/02` out of it (`downport-fix.mjs drop-bsp`): 7.02 to 7.4x get the ICF node and its handler only. Never run this to validate work (AGENTS.md rule 9) |
| `npm run downport_config` | Generate the gitignored `.github/abaplint/downport_run.jsonc` from `abap_702.jsonc` (same rules, retargeted at `node/downport/`) |
| `npm run abaplintpathfix` | Rewrite the source glob and the dependency folders in `abaplint.jsonc` after the `auto_downport` copy, so the lint at the root reads `src/` and the pinned checkouts under `node/deps/` (`node/setup/downport-fix.mjs`) |

## Frontend Tooling (`bundle/`)

The `bundle/` folder has its own `package.json` (name `z2ui5`) with UI5-specific dev dependencies (`@ui5/linter`, `eslint`, `prettier`). It is the tooling around the source of the bundle (`bundle/webapp`), not an app: nothing starts or builds it. Key scripts:

| Script (`bundle/package.json` - from the root as `npm --prefix bundle run …`) | Purpose |
|---|---|
| `npm --prefix bundle run format` / `format:check` | Prettier, over `bundle/webapp`, `bundle/tail` and the page app (`app_source/webapp`, with a copy of `.prettierrc`); `npm run verify:full` runs `format:check`. `format` runs with Prettier's own cache (`--cache --cache-strategy content`, in `bundle/node_modules/.cache/prettier/`, never committed): a file whose content is already the formatted text of the pinned Prettier and `.prettierrc` is skipped, which is a no-op by construction, so a warm run and the cold run CI does (`check_app2abap.yaml`) write the same bytes - `npm run app2abap` starts with this pass on every call, and the warm pass is a third of the cold one (2.3 s to 0.8 s over the 66 webapp files). The second Prettier pass of `app2abap` is `trans2abap.js`'s, over the comment-stripped copies, and stays |
| `npm --prefix bundle run lint` | ESLint on `webapp/**/*.js` and `tail/**/*.js` (eslint:recommended + `eqeqeq` "smart", `prefer-const`, `no-new-func`) |

Config files: `eslint.config.mjs`, `ui5lint.config.mjs`, `.prettierrc`, `.editorconfig`, `ui5.yaml` (for the linter only).

## Testing

- **Unit tests:** Embedded in source files as `.testclasses.abap`, run via abaplint transpiler in Node.js
- **The structured suites:** the test includes of the engine's four state carriers (`z2ui5_cl_ui5_srv_model`, `z2ui5_cl_ui5_srv_bind`, `z2ui5_cl_ui5_app_cont`, `z2ui5_cl_ui5_handler`) end in one section per functionality, numbered in the order of a roundtrip (`ltcl_01_dissolve` … `ltcl_05_draft`, which test the model's parts `_srv_mdl_out`, `_srv_model_in` and `_srv_model_db` with it - the fast path on its own is the test include of `z2ui5_cl_ui5_srv_mdl_out`; `ltcl_01_path` … `ltcl_03_options`; `ltcl_01_xml` … `ltcl_04_model`; `ltcl_01_request` … `ltcl_04_nav`), every section inheriting fixture, helpers and invariants from an abstract `ltcl_00_base`. **A new attribute form is one more attribute in the fixture** (`ltcl_app_shapes`, S01–S32, every form an app attribute can take); every section picks it up. The classes above the section header are the fixtures the sections share (apps, helpers, a filter) - the incident-by-incident test classes that used to sit there were deleted once their `OBSOLETE` notes had been checked against the sections, so a new case goes into a section, never into a class of its own. The `abap_transpile.json` skips name the section methods
- **Browser tests:** Playwright in `node/tests/e2e/` — Chromium, Firefox, WebKit against localhost:3000 (config: `node/playwright.config.js`; run in CI by the `browser` matrix in `test.yaml`, against the shared `transpile` job's output), plus the pinned `ui5-1.71` project (Chromium, smoke + roundtrip specs against pinned OpenUI5 1.71 via the bootstrap rewrite in `node/tests/e2e/fixtures.js` — the executable part of the 1.71 rules, see the enforcement-status note). Covers the POST/draft wire contract (`roundtrip.spec.js`), XSS regression tests for `Lib.sanitizeMessageDetails` in a real DOM (`lib-sanitizer.spec.js`), the fatal-error overlay (`error-view.spec.js` — accessibility semantics, focus management, Retry action), browser history navigation (`nav-back-forward.spec.js`) and the shell smoke test (`example.spec.js`). The transpiled Node backend renders backend-built view XML (the historical "check_on_init always false" transpiler limitation is gone since the interface-attribute access goes through a typed variable — see the comment in `z2ui5_cl_ui5_client`'s `z2ui5_if_client~check_on_init`); `roundtrip.spec.js` asserts the full cycle: initial view XML, an event roundtrip whose model delta is applied before `on_event`, and — browser-level — filling the hello-world input and asserting the rendered message box
- **JS unit specs:** the specs under `node/tests/` load the **real** `bundle/webapp` modules through a stubbed `sap.ui.define` (`loadModule.js`, with stubbable module dependencies) — **never test a copied function**. Which module has which spec is the inventory in **`docs/agents/test-inventory.md`**, held complete by `npm run check:specs`; it grows with every frontend change and was once the longest line in AGENTS.md. Run them without a browser: `npx playwright test -c node/playwright-unit.config.js` (`npm run check:js`)
- **Unit test metadata:** When a class has a `.testclasses.abap` file, its `.clas.xml` **must** contain `<WITH_UNIT_TESTS>X</WITH_UNIT_TESTS>`. When a class has no test file, this flag **must not** be present. Mismatches cause `local_testclass_consistency` lint errors.
- **Never skip a test with `IF sy-sysid = ` + backtick-`ABC`.** `ABC` is the system ID of the Node runtime, so such a guard makes the method a silent no-op in `npm run unit` while it still runs in a real system — CI stays green over assertions nobody executes. A test that genuinely cannot run under the transpiler belongs in the `skip` list of `node/setup/abap_transpile.json` **with a note naming the missing runtime capability**; the runner then prints it as skipped instead of pretending it passed.
- **A test class touching PRIVATE/PROTECTED members of the class under test needs `CLASS <global> DEFINITION LOCAL FRIENDS <ltcl>.`** The transpiler ignores visibility, so the unit run stays green while a system refuses the class pool. Gated by abaplint's `check_syntax` (methods, attributes, constants, types, and aliases since 2.120.148 - also in `CALL METHOD`).
- **A PRIVATE/PROTECTED member is not reachable from another class** — not from production code, not from the test class of a different class. Make it PUBLIC (`READ-ONLY` where only the owner writes it) rather than reaching in. Gated by abaplint's `check_syntax` (methods, attributes, constants, types, and aliases since 2.120.148 - also in `CALL METHOD`).
- **Test SICF handler:** `node/srv/zcl_sicf.clas.abap` is copied into `node/downport/` during `auto_transpile` so the Node runtime has a minimal HTTP entry point.
- **Every `FOR TESTING` method has to assert something** — `npm run check:asserts`. A method that only calls the code proves it does not dump, and a green report cannot tell that apart from a proved behaviour. `z2ui5_cl_ui5_app_start`'s `test_first` was `factory( )` into a `##NEEDED` variable for as long as the class existed; it is now four tests over the model the first request renders. Judging an assertion's *quality* stays a review's job — the gate only asks whether one is there.

### What the suite covers

`npm run coverage` answers it per ABAP file: the transpiler emits source maps back to the `.clas.abap`, so V8's own coverage of the transpiled JavaScript, mapped back line by line, measures ABAP lines with ABAP line numbers. Scoped to the engine — `src/00/01` and `src/00/02` are upstream mirrors, `src/99` is frozen, and the `src/01/03` frontend carriers are one method returning a JS/XML literal each, 100% by construction and two thirds of the line count, which would flatter the number without saying anything about the engine. A "line" is an ABAP statement the map names; declarations and comments are not counted.

**91.5% of the engine** (6,651 of 7,271 lines, 21 files; measured 2026-10-13 on @abaplint/transpiler-cli 2.14.3) — `coverage.yaml` runs `npm run coverage` monthly and writes the per-file table to its job summary, so the number here has a run behind it rather than a memory. It is a report and not a gate on purpose: a threshold is a number a build starts optimising for, while the useful question is always *which* file is low and whether that matters. Four are low, and each for a reason the unit suite cannot reach:

| File | Lines | Why |
|---|---|---|
| `src/01/02/z2ui5_cl_ui5_srv_monitor.clas.abap` | 62% of 52 | The switch, the latch and the fail-open path are tested; what is cold is the branch where the repository lookup FOUND a monitor class. The transpiled runtime has no `SEO_INTERFACE_IMPLEM_GET_ALL`, so `monitor_class_lookup( )` raises there (backlog `core-seo-interface-implem-get-all`), which is the third answer the tests assert |
| `src/00/03/z2ui5_cl_ui5_util_http.clas.abap` | 63% of 254 | The on-premise `IF_HTTP_*` calls and the cloud `IF_WEB_HTTP_*` calls (measured with the outbound half, `client_call( )` over `CL_HTTP_CLIENT`, which left the class on 2027-01-01). A test class naming either interface compiles on one kind of system only, and the production code calls them dynamically for that reason; the browser tests drive the on-premise half through `zcl_sicf` |
| `src/00/03/z2ui5_cl_ui5_util_context.clas.abap` | 86% of 1,925 | The XCO branches (`rtti_get_classes_intf_cloud`, `rtti_get_dtel_texts_by_xco`), the `CL_ABAP_CONV_IN_CE` fallback behind `CL_ABAP_CONV_CODEPAGE`, the `GUID_CREATE` fallback behind `CL_SYSTEM_UUID` - every one a branch for a system this runtime is not |
| `src/01/04/z2ui5_cl_ui5_user_exit.clas.abap` | 87% of 151 | The lookup branches that find an exit class or fall back to the superseded interface - the same repository read as the monitor's |

Before 2026-10-13 the report went through `c8`, which maps V8's coverage
through the source map with v8-to-istanbul; with the maps transpiler-cli 2.14
writes that answered 97% for the engine, a cloud-only method at 72 of 72
statements hit. `coverage-report.mjs` now reads V8's raw coverage
(`NODE_V8_COVERAGE`) and decodes the map itself, which is also why the line
totals are smaller than the 2.13.99 figure's: a declaration has no mapping and
is not a line here.

**Coverage line numbers are the DOWNPORT's, not `src/`'s.** This cost a while
to see, because the two files share a basename and the report prints the
`src/` path:

```
node/output/project/z2ui5_cl_ui5_http_handler.clas.mjs.map
  sources: [ "../../downport/02/z2ui5_cl_ui5_http_handler.clas.abap" ]
```

The coverage is mapped back through that file — and the
downporter rewrites the source on the way. One `DATA(ls_config) = …` becomes
seven `DATA` declarations plus an assignment, `COND` becomes an `IF`, a string
template becomes a concatenation. The measurable numbers (re-measured
2026-09-12 — both files grow, so measure before citing; the 2026-08-30
figures were 669/743 lines and had gone stale within two weeks):

| | `src/02/…` | `node/downport/02/…` |
|---|---:|---:|
| the file | 942 lines | **1046** lines |
| `_http_get( )` starts at | 456 | **493** |
| `_http_get( )` is | 114 lines | **138** lines |

The right-hand column is the downported count — it never was `src/`'s.
So the covered ranges are real, and reading them against `src/` shifts them by
30-odd lines and growing: `_http_get( )` looked stone cold because the lines
that ran were the *downport's* (297-387 at the time), which land somewhere
else entirely in the source. The tests were fine all along.

What this does **not** settle is whether the cold-line count of the downported
file is the right statement coverage; that needs a run, and the figure is only
ever about that file. `npm run coverage -- --detail <file>` prints the cold ranges
against `node/downport/<rest>` and says so, which is why it reads that copy
rather than the source.
