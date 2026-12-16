#!/usr/bin/env node
/*
 * plugin-hook.test — the Claude Code plugin's PostToolUse hook
 * (plugin/hooks/lint-abap-class.mjs), driven the way Claude Code drives it:
 * a hook payload on stdin, the verdict in the exit code and on stderr.
 *
 * The hook is the one piece of the plugin that runs code on a user's machine
 * on every edit, so what it must NOT do is pinned as hard as what it must:
 * silent exit 0 for a file that is not an ABAP class, for a project without
 * the linter, for a payload it cannot read and when it is switched off - and
 * for a project that has the linter, exit 2 with the finding (rule id,
 * file:line, the pointer at /abap2ui5:check) for a typo'd control, nothing
 * for a clean class, and the project's abap2ui5lint.jsonc honoured. A
 * project that configures the linter and has not installed it is checked
 * with a copy from npm's npx cache when one is there, and told once that it
 * was not checked when none is.
 *
 * The same process says, once, that an edit made a published preview stale
 * (plugin/hooks/preview-state.mjs): with the lint silent on stdout as the
 * PostToolUse additionalContext, after a lint report on stderr; never again
 * until the preview is fresh; and never for a file outside the watched
 * project. Its state file is a file of the run (ABAP2UI5_PREVIEW_STATE).
 *
 * The projects are written into a temporary folder per run. "Has the linter"
 * is this repository's own devDependency @abap2ui5/linter, linked into the
 * fixture's node_modules - the same package an app-template project installs,
 * and no download. The npx cache is a folder of the run as well
 * (`npm_config_cache`), empty unless a test puts a linter into it, so no
 * test depends on what this machine has run with npx.
 *
 *   node .github/scripts/plugin-hook.test.mjs     (npm run check:plugin-hook)
 */
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const HOOK = path.join(ROOT, 'plugin', 'hooks', 'lint-abap-class.mjs');
const PREVIEW = path.join(ROOT, 'plugin', 'hooks', 'preview-state.mjs');
const LINTER = path.join(ROOT, 'node_modules', '@abap2ui5', 'linter');

/* A minimal app class building a view with the builder; `control` is the
 * one place the defect goes in. */
const appClass = (name, control = 'Button') => `CLASS ${name} DEFINITION PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA name TYPE string.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ${name} IMPLEMENTATION.

  METHOD z2ui5_if_app~main.

    IF client->check_on_init( ).
      name = \`World\`.
    ENDIF.

    DATA(view) = z2ui5_cl_ui5_view_builder=>factory(
        )->ele( n  = \`View\`
                ns = \`mvc\`
            )->a( n = \`xmlns\`     v = \`sap.m\`
            )->a( n = \`xmlns:mvc\` v = \`sap.ui.core.mvc\` ).

    view->ele( \`Page\`
        )->a( n = \`title\` v = \`Hello\`
        )->tag( \`Input\`
            )->a( n = \`value\` v = client->_bind( name )
        )->tag( \`${control}\`
            )->a( n = \`text\`  v = \`Send\`
            )->a( n = \`press\` v = client->_event( \`SEND\` ) ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
`;

let tmp;
let emptyCache;

/* An npm cache folder holding the given linter packages the way `npx` leaves
 * them: `_npx/<hash>/node_modules/@abap2ui5/linter`. `real` links this
 * repository's linter; anything else is a package.json with that version and
 * the given CLI script. */
function npxCache(name, copies) {
  const dir = path.join(tmp, name);
  copies.forEach((copy, i) => {
    const scope = path.join(dir, '_npx', `hash${i}`, 'node_modules', '@abap2ui5');
    fs.mkdirSync(scope, { recursive: true });
    if (copy === 'real') {
      fs.symlinkSync(LINTER, path.join(scope, 'linter'), 'junction');
    } else {
      fs.mkdirSync(path.join(scope, 'linter'));
      fs.writeFileSync(path.join(scope, 'linter', 'package.json'),
        JSON.stringify({ name: '@abap2ui5/linter', version: copy.version, bin: { abap2ui5lint: 'cli.mjs' } }));
      fs.writeFileSync(path.join(scope, 'linter', 'cli.mjs'), copy.cli);
    }
  });
  return dir;
}

function project(name, { linter = 'package', config = null } = {}) {
  const dir = path.join(tmp, name);
  fs.mkdirSync(path.join(dir, 'src'), { recursive: true });
  fs.writeFileSync(path.join(dir, 'package.json'), '{ "name": "fixture", "private": true }\n');
  if (linter === 'package') {
    fs.mkdirSync(path.join(dir, 'node_modules', '@abap2ui5'), { recursive: true });
    fs.symlinkSync(LINTER, path.join(dir, 'node_modules', '@abap2ui5', 'linter'), 'junction');
  } else if (linter === 'bin') {
    fs.mkdirSync(path.join(dir, 'node_modules', '.bin'), { recursive: true });
    fs.symlinkSync(path.join(LINTER, 'cli.mjs'), path.join(dir, 'node_modules', '.bin', 'abap2ui5lint'));
  }
  if (config) fs.writeFileSync(path.join(dir, 'abap2ui5lint.jsonc'), JSON.stringify(config, null, 2));
  return dir;
}

function write(dir, rel, text) {
  fs.mkdirSync(path.dirname(path.join(dir, rel)), { recursive: true });
  fs.writeFileSync(path.join(dir, rel), text);
}

function hook(payload, env = {}) {
  const input = typeof payload === 'string' ? payload : JSON.stringify(payload);
  const run = spawnSync(process.execPath, [HOOK], {
    input,
    encoding: 'utf8',
    timeout: 60000,
    env: {
      ...process.env, ABAP2UI5_LINT_HOOK: '', npm_config_cache: emptyCache, NPM_CONFIG_CACHE: '',
      ABAP2UI5_PREVIEW_STATE: path.join(tmp, 'no-preview.json'), ABAP2UI5_RUN_HINT: 'off', ...env,
    },
  });
  return { code: run.status, stderr: run.stderr, stdout: run.stdout };
}

const edit = (cwd, file, tool = 'Edit') => ({
  session_id: 'test',
  hook_event_name: 'PostToolUse',
  cwd,
  tool_name: tool,
  tool_input: { file_path: file },
  tool_response: { success: true },
});

function assertSilent(r) {
  assert.equal(r.code, 0, `exit code 0 expected, got ${r.code}: ${r.stderr}`);
  assert.equal(r.stderr, '');
  assert.equal(r.stdout, '');
}

before(() => {
  assert.ok(fs.existsSync(path.join(LINTER, 'package.json')),
    '@abap2ui5/linter is not installed here - run npm ci first');
  tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'abap2ui5-plugin-hook-'));
  emptyCache = path.join(tmp, 'npm-cache-empty');
  fs.mkdirSync(emptyCache);
});

after(() => {
  if (tmp) fs.rmSync(tmp, { recursive: true, force: true });
});

test('a file that is not an ABAP class: silent exit 0', () => {
  const dir = project('not-abap');
  write(dir, 'README.md', '# hi\n');
  write(dir, 'src/zcl_app.clas.xml', '<?xml version="1.0"?>\n');
  write(dir, 'src/zcl_app.clas.testclasses.abap', appClass('ltcl_test', 'Buton'));
  assertSilent(hook(edit(dir, 'README.md', 'Write')));
  assertSilent(hook(edit(dir, 'src/zcl_app.clas.xml')));
  assertSilent(hook(edit(dir, 'src/zcl_app.clas.testclasses.abap')));
});

test('an ABAP class in a project without the linter: silent exit 0', () => {
  const dir = project('no-linter', { linter: null });
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  assertSilent(hook(edit(dir, path.join(dir, 'src/zcl_app.clas.abap'))));
});

test('a project that configures the linter, has not installed it, and no copy in the npx cache: told once per session', () => {
  const dir = project('configured-not-installed', { linter: null, config: { rules: {} } });
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  const session = `hint-${process.pid}-${Date.now()}`;
  const marker = path.join(os.tmpdir(), `abap2ui5-lint-hook-${session}`);
  try {
    const payload = { ...edit(dir, path.join(dir, 'src/zcl_app.clas.abap')), session_id: session };
    const first = hook(payload);
    assert.equal(first.code, 2);
    assert.match(first.stderr, /@abap2ui5\/linter is not\s+installed/);
    assert.match(first.stderr, /NOT checked/);
    assertSilent(hook(payload));
    // no session id, nothing to key "once" on: not said at all
    assertSilent(hook({ ...payload, session_id: undefined }));
  } finally {
    fs.rmSync(marker, { force: true });
  }
});

test('configured, not installed, a copy in the npx cache: checked with that copy, and the report says so', () => {
  const dir = project('configured-borrowed', { linter: null, config: { rules: { 'unknown-control': 'warning' } } });
  const cache = npxCache('npm-cache-real', ['real']);
  const { version } = JSON.parse(fs.readFileSync(path.join(LINTER, 'package.json'), 'utf8'));
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  const r = hook(edit(dir, 'src/zcl_app.clas.abap'), { npm_config_cache: cache });
  assert.equal(r.code, 2, r.stderr);
  // the project's config still decides: only it makes this a warning
  assert.match(r.stderr, /0 error\(s\) and 1 warning\(s\)/);
  assert.match(r.stderr, /unknown-control/);
  assert.ok(r.stderr.includes(`@abap2ui5/linter ${version} from npm's npx cache`), r.stderr);
  assert.doesNotMatch(r.stderr, /NOT checked/);

  write(dir, 'src/zcl_clean.clas.abap', appClass('zcl_clean'));
  assertSilent(hook(edit(dir, 'src/zcl_clean.clas.abap'), { npm_config_cache: cache }));
});

test('a project without an abap2ui5lint.jsonc is not checked with a borrowed copy', () => {
  const dir = project('no-config-cache', { linter: null });
  const cache = npxCache('npm-cache-unused', ['real']);
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  assertSilent(hook(edit(dir, 'src/zcl_app.clas.abap'), { npm_config_cache: cache }));
});

test('several copies in the npx cache: the newest version runs', () => {
  const dir = project('configured-newest', { linter: null, config: { rules: {} } });
  const report = (type) => `console.log(JSON.stringify({ results: [{ file: process.argv[2], findings: [`
    + `{ severity: 'error', type: '${type}', line: 1, message: 'm' }] }] }));\n`;
  const cache = npxCache('npm-cache-many', [
    { version: '0.9.12', cli: report('from-0-9-12') },
    { version: '0.10.2', cli: report('from-0-10-2') },
    { version: '0.10.1', cli: report('from-0-10-1') },
  ]);
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app'));
  const r = hook(edit(dir, 'src/zcl_app.clas.abap'), { npm_config_cache: cache });
  assert.equal(r.code, 2, r.stderr);
  assert.match(r.stderr, /from-0-10-2/);
  assert.match(r.stderr, /linter 0\.10\.2 from npm's npx cache/);
});

test('a borrowed copy that gives no report (it cannot read the config, it crashes): NOT checked, once', () => {
  const dir = project('configured-broken-copy', { linter: null, config: { rules: {} } });
  const cache = npxCache('npm-cache-broken', [{ version: '0.1.0', cli: 'console.error("usage error"); process.exit(2);\n' }]);
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  const session = `broken-${process.pid}-${Date.now()}`;
  const marker = path.join(os.tmpdir(), `abap2ui5-lint-hook-${session}`);
  try {
    const payload = { ...edit(dir, 'src/zcl_app.clas.abap'), session_id: session };
    const first = hook(payload, { npm_config_cache: cache });
    assert.equal(first.code, 2);
    assert.match(first.stderr, /NOT checked/);
    assertSilent(hook(payload, { npm_config_cache: cache }));
  } finally {
    fs.rmSync(marker, { force: true });
  }
});

test('a payload it cannot read, or a file that is gone: silent exit 0', () => {
  const dir = project('garbage');
  assertSilent(hook('not json'));
  assertSilent(hook(''));
  assertSilent(hook({ tool_name: 'Edit', tool_input: {} }));
  assertSilent(hook(edit(dir, 'src/missing.clas.abap')));
});

test('a typo\'d control: exit 2, the finding on stderr with rule id, file:line and /abap2ui5:check', () => {
  const dir = project('defect');
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  const r = hook(edit(dir, 'src/zcl_app.clas.abap', 'MultiEdit'));
  assert.equal(r.code, 2, r.stderr);
  assert.equal(r.stdout, '');
  assert.match(r.stderr, /unknown-control/);
  assert.match(r.stderr, /sap\.m\.Buton/);
  assert.match(r.stderr, /src\/zcl_app\.clas\.abap:\d+\s+error/);
  assert.match(r.stderr, /\/abap2ui5:check/);
  assert.ok(r.stderr.trim().split('\n').length <= 20, `at most 20 lines:\n${r.stderr}`);
});

test('a clean class: silent exit 0', () => {
  const dir = project('clean');
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app'));
  assertSilent(hook(edit(dir, 'src/zcl_app.clas.abap', 'Write')));
});

test('the linter found through node_modules/.bin only, from a nested folder', () => {
  const dir = project('bin-only', { linter: 'bin' });
  write(dir, 'src/sub/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  const r = hook(edit(path.join(dir, 'src'), 'sub/zcl_app.clas.abap'));
  assert.equal(r.code, 2, r.stderr);
  assert.match(r.stderr, /src\/sub\/zcl_app\.clas\.abap:\d+/);
});

test('the project\'s abap2ui5lint.jsonc decides: its severity is reported, a rule it switches off is not', () => {
  /* The severity first: only the config can turn this error into a warning,
   * so the switched-off case below cannot pass by the config being broken
   * (a config the linter refuses is a usage error, which the hook swallows). */
  const lowered = project('config-warning', { config: { rules: { 'unknown-control': 'warning' } } });
  write(lowered, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  const r = hook(edit(lowered, 'src/zcl_app.clas.abap'));
  assert.equal(r.code, 2, r.stderr);
  assert.match(r.stderr, /0 error\(s\) and 1 warning\(s\)/);
  assert.match(r.stderr, /:\d+\s+warning\s+unknown-control/);

  const off = project('config-off', { config: { rules: { 'unknown-control': false } } });
  write(off, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  assertSilent(hook(edit(off, 'src/zcl_app.clas.abap')));
});

test('switched off with ABAP2UI5_LINT_HOOK=off: silent exit 0 despite the defect', () => {
  const dir = project('off');
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  assertSilent(hook(edit(dir, 'src/zcl_app.clas.abap'), { ABAP2UI5_LINT_HOOK: 'off' }));
});

/* The preview state CLI, on a state file of the test. */
function preview(state, ...argv) {
  const run = spawnSync(process.execPath, [PREVIEW, ...argv], { encoding: 'utf8', env: { ...process.env, ABAP2UI5_PREVIEW_STATE: state } });
  return { code: run.status, stdout: run.stdout, stderr: run.stderr };
}

test('a watched preview: the first edit of a class says once that it is stale, with the rebuild; fresh re-arms it', () => {
  const dir = project('preview-clean');
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app'));
  write(dir, 'other/zcl_other.clas.abap', appClass('zcl_other'));
  const state = path.join(tmp, 'preview-clean.json');
  const env = { ABAP2UI5_PREVIEW_STATE: state };
  assert.equal(preview(state, 'watch', '--project', path.join(dir, 'src'), '--out', path.join(dir, 'site'),
    '--class', 'zcl_app', '--url', 'https://claude.ai/code/artifact/x').code, 0);

  assertSilent(hook(edit(dir, 'other/zcl_other.clas.abap'), env));
  const first = hook(edit(dir, 'src/zcl_app.clas.abap'), env);
  assert.equal(first.code, 0, first.stderr);
  assert.equal(first.stderr, '');
  const context = JSON.parse(first.stdout).hookSpecificOutput;
  assert.equal(context.hookEventName, 'PostToolUse');
  assert.match(context.additionalContext, /zcl_app is published at https:\/\/claude\.ai\/code\/artifact\/x/);
  assert.match(context.additionalContext, /build_static \{ "path": ".*src", "class_name": "zcl_app", "out": ".*site", "self_contained": true \}/);
  assert.match(context.additionalContext, /`changes`/);
  assert.match(context.additionalContext, /preview-state\.mjs" fresh --project/);

  assertSilent(hook(edit(dir, 'src/zcl_app.clas.abap'), env));
  assert.equal(preview(state, 'fresh', '--project', path.join(dir, 'src')).code, 0);
  assert.match(hook(edit(dir, 'src/zcl_app.clas.abap'), env).stdout, /stale/);
  assert.equal(preview(state, 'forget', '--project', path.join(dir, 'src')).code, 0);
  assert.equal(preview(state, 'fresh', '--project', path.join(dir, 'src')).code, 1, 'a forgotten preview is not watched');
  assertSilent(hook(edit(dir, 'src/zcl_app.clas.abap'), env));
});

test('a watched preview and a lint finding: the report on stderr, the notice after it', () => {
  const dir = project('preview-typo');
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  const state = path.join(tmp, 'preview-typo.json');
  preview(state, 'watch', '--project', path.join(dir, 'src'), '--out', path.join(dir, 'site'), '--class', 'zcl_app');
  const r = hook(edit(dir, 'src/zcl_app.clas.abap'), { ABAP2UI5_PREVIEW_STATE: state });
  assert.equal(r.code, 2);
  assert.match(r.stderr, /found \d+ error/);
  assert.match(r.stderr, /abap2UI5 preview: zcl_app is published, built from/);
  assert.equal(r.stdout, '');
});

test('the lint switched off still says the preview is stale', () => {
  const dir = project('preview-off');
  write(dir, 'src/zcl_app.clas.abap', appClass('zcl_app', 'Buton'));
  const state = path.join(tmp, 'preview-off.json');
  preview(state, 'watch', '--project', path.join(dir, 'src'), '--out', path.join(dir, 'site'));
  const r = hook(edit(dir, 'src/zcl_app.clas.abap'), { ABAP2UI5_PREVIEW_STATE: state, ABAP2UI5_LINT_HOOK: 'off' });
  assert.equal(r.code, 0);
  assert.match(JSON.parse(r.stdout).hookSpecificOutput.additionalContext, /stale/);
});

test('the preview CLI refuses what it cannot record', () => {
  const state = path.join(tmp, 'preview-cli.json');
  assert.equal(preview(state, 'watch', '--project', tmp).code, 1, 'watch without --out');
  assert.equal(preview(state, 'nonsense', '--project', tmp).code, 1);
  assert.equal(preview(state, 'fresh').code, 1, 'no project');
  assert.equal(preview(state, 'list').code, 0);
});

test('the first edit of an app class in a session says once to run it; not for other classes, not twice, not when off', () => {
  const dir = project('run-hint', { linter: 'none' });
  write(dir, 'src/zcl_app.clas.abap', 'CLASS zcl_app DEFINITION PUBLIC.\n  PUBLIC SECTION.\n    INTERFACES z2ui5_if_app.\nENDCLASS.\nCLASS zcl_app IMPLEMENTATION.\nENDCLASS.\n');
  write(dir, 'src/zcl_util.clas.abap', 'CLASS zcl_util DEFINITION PUBLIC.\nENDCLASS.\nCLASS zcl_util IMPLEMENTATION.\nENDCLASS.\n');
  const session = `run-hint-${process.pid}-${Date.now()}`;
  const marker = path.join(os.tmpdir(), `abap2ui5-run-hint-${session}`);
  try {
    const on = { ABAP2UI5_RUN_HINT: '' };
    assertSilent(hook({ ...edit(dir, 'src/zcl_util.clas.abap'), session_id: session }, on));
    assertSilent(hook({ ...edit(dir, 'src/zcl_app.clas.abap'), session_id: undefined }, on));
    assertSilent(hook({ ...edit(dir, 'src/zcl_app.clas.abap'), session_id: session }, { ABAP2UI5_RUN_HINT: 'off' }));
    const first = hook({ ...edit(dir, 'src/zcl_app.clas.abap'), session_id: session }, on);
    assert.equal(first.code, 0, first.stderr);
    const context = JSON.parse(first.stdout).hookSpecificOutput;
    assert.equal(context.hookEventName, 'PostToolUse');
    assert.match(context.additionalContext, /RUN it/);
    assert.match(context.additionalContext, /verify_app/);
    assert.match(context.additionalContext, /app_start and app_act/);
    assert.match(context.additionalContext, /once per session/);
    assertSilent(hook({ ...edit(dir, 'src/zcl_app.clas.abap'), session_id: session }, on));
  } finally {
    fs.rmSync(marker, { force: true });
  }
});
