# abap2UI5 plugin for Claude Code

What an agent needs to build apps **with** abap2UI5, installable in two
commands:

```
/plugin marketplace add abap2UI5/abap2UI5
/plugin install abap2ui5@abap2ui5
```

It brings:

- **Four skills** - `build-an-app` (the checklist for writing an app class,
  with the full app guide next to it), `view-chain-layout` (the layout rules
  for a `z2ui5_cl_ui5_view_builder` chain), `abap-check` and `ui5-check` (the
  ABAP and UI5 problems a green lint does not catch). Claude Code lists them
  as `abap2ui5:build-an-app` and so on.
- **Nine slash commands** -
  - `/abap2ui5:new-app <what it should do>` - checks the sample catalogues,
    writes one class implementing `z2ui5_if_app` plus its `.clas.xml`,
    validates it, looks at a screenshot of the view, iterates, shows the
    result the way `/abap2ui5:show` does, and ends with the gates;
  - `/abap2ui5:from-mockup <picture> [class]` - builds the app from a
    picture of a screen (a mockup, a sketch, a screenshot of another app):
    reads the picture into a list of parts, writes the class, then renders
    the view at the picture's size with `screenshot_view` and compares, fix
    by fix, until the structure, labels and order match - colours and fonts
    stay the UI5 theme's;
  - `/abap2ui5:check [path]` - abaplint and the abap2UI5 linter over the
    changed classes (`npm run check` in an app-template project), every
    finding explained, the mechanical ones fixed;
  - `/abap2ui5:debug <dump, error text or console log>` - finds the cause
    in the app class: reads what the evidence names (the dump's method and
    line, the exception chain of abap2UI5's error page, the console's UI5
    error), checks it against the API reference and the pitfalls, reproduces
    it on the local backend with `verify_app` / `app_start` / `app_act`
    before changing anything, fixes it, and does not report it fixed until
    the app was started again and the failing step repeated;
  - `/abap2ui5:migrate <class>` - brings an app written against the removed
    API (`z2ui5_cl_xml_view`, `_bind_edit`, `view_model_update`, a
    `check_initialized` flag, `client->get( )-event`) to the current one:
    writes down what the app does first (which fields can be changed, every
    event and what it shows), replaces the old calls line by line, then
    boots it on the local backend and walks every event against that list -
    recorded as a flow where the MCP server has `flow_record`. A classic
    `REPORT` goes to the server's `migrate_report` instead;
  - `/abap2ui5:show <class> [link | pictures | page]` - shows the app
    running, to the person rather than to the agent: a link that runs the
    class in the [browser playground](https://abap2ui5.github.io/browser-playground/)
    (the source travels in the link itself), pictures of the running app
    saved where they can be opened, or a static page - with UI5 inside it,
    such a page also runs as an artifact beside the conversation;
  - `/abap2ui5:add-ai [chat | summarize] <app class>` - adds a chat or a
    summarize-this-data panel to an existing app, the way the samples
    `Z2UI5_CL_SMP_APP_540` / `541` (local provider) and samples-stack
    package 10 (`Z2UI5_CL_SMPS_APP_014` / `015`, a real model) do it: a
    provider interface with a local stub first, so it runs on every system;
    the answer in a second roundtrip behind a busy state; the data sent
    capped and cleaned; then the switch to the samples-stack LLM classes,
    with endpoint and key in a destination or the settings table, never in
    the code;
  - `/abap2ui5:find-sample <topic>` - the best three matches across the
    three sample catalogues, with class, what it shows and a link;
  - `/abap2ui5:explain <class>` - lifecycle, events, bindings and the view
    tree of an app class, for a developer new to abap2UI5.

  Each works with the MCP server and without it (then through
  `npx @abap2ui5/linter` and the catalogue at
  <https://abap2ui5.github.io/browser-playground/samples/apps.json>).
- **A subagent, `abap2ui5-reviewer`** - reviews an app class against the
  four skills (names missing from UI5 1.71, binding rules, roundtrip and
  state pitfalls, chain layout, abapGit sidecar format) with read-only
  tools and reports findings as `file:line`. Ask for it by name ("have the
  abap2ui5-reviewer look at zcl_my_app") or pick it under `/agents`.
- **A lint-on-edit hook** - after the agent edits or writes a `*.clas.abap`
  file, the abap2UI5 linter's static check (the property gate, no headless
  browser - well under a second) runs on that file, and its errors and
  warnings go straight back to the agent, rule id and `file:line`, so it
  fixes a typo'd control or a property UI5 1.71 does not have in the next
  step. The project's `abap2ui5lint.jsonc` applies. It only runs where the
  project already has the linter installed - `@abap2ui5/linter` in
  `node_modules` above the file, as in an app-template project - and is
  silent everywhere else: no download, no message, no delay. One exception:
  a project with an `abap2ui5lint.jsonc` and no installed linter (a fresh
  clone before `npm ci`) declares the gate, and silence there would read as
  a clean check. Such a class is checked with a copy of the linter that is
  already on the machine - the one in npm's npx cache, which the MCP server
  below brings along - and the report names that copy's version; without
  such a copy the agent is told once per session that the class was not
  checked.
  To switch it
  off, set `"env": { "ABAP2UI5_LINT_HOOK": "off" }` in `.claude/settings.json`
  (one project) or `~/.claude/settings.json` (everywhere); `"disableAllHooks":
  true` turns off every hook, `/plugin` disables the whole plugin.
  The same hook keeps a **published preview** honest: once `/abap2ui5:show`
  has published a self-contained page and registered it
  (`hooks/preview-state.mjs watch`), the first edit of a class in that
  project tells the agent - once, not on every edit - that the page is
  stale, with the `build_static` call that renews it and the instruction to
  republish only the files its answer lists under `changes`. The hook does
  not rebuild itself: publishing is the agent's tool anyway, and a build per
  edit would run beside the agent's own server and on code in the middle of
  a change. Without a registered preview this costs one file lookup in the
  same process; the lint switch above does not silence it.
  And once per session, at the first edit of a class that implements
  `z2ui5_if_app`, it tells the agent to **run the app before reporting it**
  fixed or done - `verify_app`, then `app_start` / `app_act` through the
  step that matters. An agent that fixed the obvious cause of a symptom
  stops there without loading a skill; the eval suite's
  `fix-missing-button` ran the app in none of its runs until this was said
  after the edit. `"env": { "ABAP2UI5_RUN_HINT": "off" }` silences it.
- **The [MCP server](https://github.com/abap2UI5/mcp-server)** - search the
  sample catalogues, validate and fix a view, deploy, run headless and take a
  screenshot, no SAP system needed. It starts through
  `npx --yes -p @abap2ui5/mcp-server abap2ui5-mcp`, so it needs Node 22 and
  npm on the PATH; the first start downloads it. Claude Code names it
  `plugin:abap2ui5:abap2ui5`, so a copy registered earlier with
  `claude mcp add abap2ui5` does not clash - but the agent then sees every
  tool twice; `claude mcp remove abap2ui5` drops the old one. The same goes
  for a project's own `.mcp.json` that registers the server - app-template
  ships one, and `npm create abap2ui5-app -- --agent-setup` writes one: in
  such a project either keep the plugin's server and decline the project's
  when Claude Code asks, or use the project's and disable the plugin there.

The plugin carries no version number of its own, so every commit here is a
new version. To pick one up: `claude plugin marketplace update abap2ui5`,
then `claude plugin update abap2ui5@abap2ui5`. A marketplace outside
Anthropic's own does not update by itself unless you switch auto-update on
for it under `/plugin` - Marketplaces.

The full setup, including the other assistants, is
[Developing with AI](https://abap2ui5.github.io/docs/get_started/ai.html).

## GitHub Copilot and other agents

For GitHub Copilot the same skills, commands, reviewer agent and MCP server
are in [`plugin-copilot/`](../plugin-copilot/README.md):
`copilot plugin install abap2UI5/abap2UI5:plugin-copilot` in the Copilot
CLI. The commands are `/abap2ui5-new-app` and so on, and the folder also
holds them as VS Code prompt files. There is no lint-on-edit hook.

The four skills alone, for any agent that reads `SKILL.md` (Cursor, Codex,
Copilot and others): `npx skills add abap2UI5/abap2UI5`, which installs them
from [`skills/`](../skills/README.md). The MCP server is then registered in
that agent by hand.

## For maintainers - most of this folder is generated

`skills/` and `docs/agents/building-apps.md` are **copies**, written by
`npm run plugin` (`.github/scripts/generate-plugin.mjs`) from
`.claude/skills/` and `docs/agents/building-apps.md`, and
`npm run check:plugin` fails a pull request whose copy is stale. Edit the
source, never the copy, and run `npm run plugin`. Written by hand:
`.claude-plugin/plugin.json`, this README, `commands/*.md`,
`agents/abap2ui5-reviewer.md` and `hooks/` (`hooks.json`, the Node script
it runs and the preview state it imports, no dependencies) - each one is named in the generator's
`HAND_WRITTEN` set, and any other file under `plugin/` fails the check, so a
new command, agent or hook script is added there too. The hook script is
tested with hook payloads by `.github/scripts/plugin-hook.test.mjs`
(`npm run check:plugin-hook`, part of `npm run gates` and `check_gates.yaml`). The commands reach the MCP tools as
`mcp__plugin_abap2ui5_abap2ui5__<tool>`, the name Claude Code gives a tool of
a plugin's own server; `claude plugin validate ./plugin` checks the lot.
The same run writes `plugin-copilot/` from these commands, this agent and
the manifest, translated for Copilot, and `skills/` from the skills - so a
command is edited here and `npm run plugin` carries it over;
`npm run check:plugin-formats` parses every generated frontmatter and JSON
file.

Whether a change here helps is measured, not guessed: [`evals/`](evals/README.md)
is a suite of eleven requests - build this app, fix that one, how do I bind
a field - that `npm run eval:plugin` runs with and without the plugin and
scores, with the abap2UI5 linter over every class a run wrote. A run is a
model session on the account of whoever starts it, so it is a decision, not
a gate; `--tag smoke` is the four quick cases, `--server <checkout>` runs
the plugin against an unreleased MCP server. Run it before and after a
change to a command, a skill or a tool description. The folder is
hand-written as a whole (the generator names it by prefix), and
`npm run check:plugin-eval` checks the cases' shape without a model.

The plugin is a folder of its own rather than the repository root because
Claude Code runs the package install of a plugin whose root has a
`package.json` and a lockfile, and the root of this repository would have
cost every user the framework's whole toolchain; the generator's header has
the measurement.
