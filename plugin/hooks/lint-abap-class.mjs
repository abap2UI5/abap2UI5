#!/usr/bin/env node
/*
 * lint-abap-class — the plugin's PostToolUse hook (hooks/hooks.json).
 *
 * After the agent edits or writes a `*.clas.abap` file, this runs the
 * abap2UI5 linter's STATIC check (the property gate, `--no-render`) on that
 * one file and hands the errors and warnings back to the agent, so it fixes
 * a typo'd control or a post-1.71 property in the very next step instead of
 * at the end with /abap2ui5:check.
 *
 * Two promises, both because a hook runs on EVERY edit of every project the
 * plugin is enabled in:
 *
 *   - It never blocks work and never installs anything. It runs only when the
 *     project already has the linter - `node_modules/@abap2ui5/linter` (or
 *     `node_modules/.bin/abap2ui5lint`) resolvable from the project root, the
 *     nearest folder above the file with a package.json. No project, no
 *     linter, an unreadable payload, a linter that crashes, times out or
 *     prints something this script cannot read: exit 0 without a word. No
 *     `npx`: a download inside a hook would cost every user of a project
 *     without the linter seconds per edit.
 *     One exception to "only when the project has it": a project that HAS
 *     an `abap2ui5lint.jsonc` and no linter in `node_modules` declares the
 *     gate and has not installed it (a fresh clone before `npm ci`, a cloud
 *     session). There the agent would take the silence for a clean check.
 *     So the hook borrows a copy that is ALREADY on the machine: the one in
 *     npm's npx cache, where the plugin's MCP server (started with `npx`,
 *     and depending on the linter) put it. Still no download - a folder
 *     listing - and the report says which copy checked, because the project
 *     may pin another version. No such copy, or one that cannot read the
 *     project's config: the agent is told once per session that the class
 *     was NOT checked - a marker in the temp folder keeps it to once - and
 *     never again.
 *   - It is fast. The property gate alone takes well under a second for one
 *     class; the render gate (a headless browser) is left to /abap2ui5:check.
 *
 * The project's own `abap2ui5lint.jsonc` applies - the nearest one between
 * the file and the project root is passed with `--config` - so its UI5
 * floor, distribution, rule switches and baseline decide, exactly as in
 * `npm run check:abap2ui5`. The command line sets only what keeps the run
 * small and readable: `--no-render`, `--format json`, `--fail-on never`
 * (the verdict is taken from the findings, not the exit code). Nothing else:
 * an option the installed linter does not know is a fatal usage error, and
 * the projects pin different versions.
 *
 * Feedback goes the documented PostToolUse way: exit code 2 with the report
 * on stderr, which Claude Code shows to the model (the edit has already
 * happened - PostToolUse cannot undo it, only tell). Clean, or only hints:
 * exit 0 and nothing printed.
 *
 * Switched off for one project or machine with the environment variable
 * ABAP2UI5_LINT_HOOK=off (settings.json "env"); README.md says how else.
 *
 * Once per session, at the first edit of a class that implements
 * z2ui5_if_app, it also says to RUN the app before reporting it (runHint
 * below; ABAP2UI5_RUN_HINT=off silences it) - on the same channel as the
 * preview notice.
 *
 * The same process says when the edit made a published preview stale
 * (preview-state.mjs, registered by /abap2ui5:show): once, until the agent
 * has republished it - on stdout as additionalContext, or after the lint
 * report. Without a watched preview that costs one stat of a temp file, and
 * the lint switch does not silence it.
 *
 * Node 22, no dependencies. Tested by .github/scripts/plugin-hook.test.mjs
 * (npm run check:plugin-hook).
 */
import { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { previewNotice } from './preview-state.mjs';

const MAX_FINDINGS = 15;
const MAX_LINE = 220;
const LINT_TIMEOUT_MS = 25000;

/* The preview notice of this edit (preview-state.mjs), or null. It rides on
 * whatever this hook says: on stdout as the PostToolUse additionalContext
 * when the lint has nothing to say, after the report on stderr when it has. */
let notice = null;

const quiet = () => {
  if (notice) {
    fs.writeSync(1, JSON.stringify({ hookSpecificOutput: { hookEventName: 'PostToolUse', additionalContext: notice } }));
  }
  process.exit(0);
};

/* The report to the agent: stderr and exit code 2, the notice after it. */
const report2 = (text) => {
  fs.writeSync(2, notice ? `${text}\n${notice}\n` : text);
  process.exit(2);
};

function readStdin() {
  try {
    return fs.readFileSync(0, 'utf8');
  } catch {
    return '';
  }
}

function isFile(p) {
  try {
    return fs.statSync(p).isFile();
  } catch {
    return false;
  }
}

/* The nearest folder at or above `dir` that holds `name`, or null. */
function findUp(dir, name, stopAt = null) {
  let current = dir;
  for (;;) {
    if (isFile(path.join(current, name))) return current;
    if (current === stopAt) return null;
    const parent = path.dirname(current);
    if (parent === current) return null;
    current = parent;
  }
}

/* The linter's CLI script, resolved the way Node resolves a package from the
 * project root (each node_modules on the way up), or null. The script is run
 * with this Node rather than through the .bin shim: on Windows the shim is a
 * .cmd that cannot be spawned without a shell. */
function findLinter(root) {
  let current = root;
  for (;;) {
    const pkgDir = path.join(current, 'node_modules', '@abap2ui5', 'linter');
    try {
      const pkg = JSON.parse(fs.readFileSync(path.join(pkgDir, 'package.json'), 'utf8'));
      const bin = typeof pkg.bin === 'string' ? pkg.bin : pkg.bin?.abap2ui5lint;
      if (bin && isFile(path.join(pkgDir, bin))) return path.join(pkgDir, bin);
    } catch {
      // not here - try the .bin link, then the next folder up
    }
    try {
      const real = fs.realpathSync(path.join(current, 'node_modules', '.bin', 'abap2ui5lint'));
      if (/\.[cm]?js$/.test(real)) return real;
    } catch {
      // no link either
    }
    const parent = path.dirname(current);
    if (parent === current) return null;
    current = parent;
  }
}

/* The package folder as a runnable linter - its CLI script and version - or
 * null. */
function linterAt(pkgDir) {
  try {
    const pkg = JSON.parse(fs.readFileSync(path.join(pkgDir, 'package.json'), 'utf8'));
    const bin = typeof pkg.bin === 'string' ? pkg.bin : pkg.bin?.abap2ui5lint;
    if (bin && isFile(path.join(pkgDir, bin))) return { cli: path.join(pkgDir, bin), version: String(pkg.version ?? '') };
  } catch {
    // not a linter package
  }
  return null;
}

/* Where npm keeps its cache: the setting npm itself reads from the
 * environment, else its documented default per platform. A cache moved in an
 * .npmrc is not found - reading npm's config means starting npm, and that is
 * the second this hook does not spend. */
function npmCacheDir() {
  const set = process.env.npm_config_cache || process.env.NPM_CONFIG_CACHE;
  if (set) return set;
  if (process.platform === 'win32' && process.env.LOCALAPPDATA) return path.join(process.env.LOCALAPPDATA, 'npm-cache');
  return path.join(os.homedir(), '.npm');
}

/* Whether version `a` is newer than `b` - major, minor, patch as numbers. */
function newer(a, b) {
  const parts = (v) => String(v).split(/[.+-]/).slice(0, 3).map((n) => Number.parseInt(n, 10) || 0);
  const [x, y] = [parts(a), parts(b)];
  for (let i = 0; i < 3; i++) {
    if (x[i] !== y[i]) return x[i] > y[i];
  }
  return false;
}

/* A linter that is already on this machine although the project has none:
 * `npx` installs each package it runs into `<cache>/_npx/<hash>/node_modules`,
 * so the plugin's MCP server (`npx -p @abap2ui5/mcp-server`, which depends on
 * the linter) has left one there, and so has an `npx @abap2ui5/linter` run by
 * hand. The newest version wins. Nothing is downloaded and nothing started -
 * one folder listing, a package.json per entry. */
function findCachedLinter() {
  const npx = path.join(npmCacheDir(), '_npx');
  let entries;
  try {
    entries = fs.readdirSync(npx);
  } catch {
    return null;
  }
  let best = null;
  for (const entry of entries) {
    const found = linterAt(path.join(npx, entry, 'node_modules', '@abap2ui5', 'linter'));
    if (found && (!best || newer(found.version, best.version))) best = found;
  }
  return best;
}

/* The one message of a project that configures the linter and has not
 * installed it, when no borrowed copy could check either. Once per session: without a session id there is nothing to
 * key the marker on, and saying it on every edit would break the promise in
 * the header, so then it is not said at all. */
function hintNotInstalled(payload, root) {
  const session = String(payload.session_id ?? '').replace(/[^A-Za-z0-9_-]/g, '');
  if (!session) quiet();
  const marker = path.join(os.tmpdir(), `abap2ui5-lint-hook-${session}`);
  try {
    fs.writeFileSync(marker, '', { flag: 'wx' });
  } catch {
    quiet();
  }
  report2('abap2UI5 lint hook: this project has an abap2ui5lint.jsonc, but @abap2ui5/linter is not'
    + ` installed in ${root} - the class you just edited was NOT checked. Run \`npm ci\` (or \`npm install\`)`
    + ' there, or check by hand with `npx --yes @abap2ui5/linter <file>`. This is said once per session.\n');
}

/* Once per session, at the first edit of an app class: run it before you
 * report it. A clean lint says the source is right, not that the app does
 * what was asked - and an agent that fixed the obvious cause of a symptom
 * stops there, without loading a skill that would tell it so (the plugin's
 * eval suite showed it: fix-missing-button ran the app in none of its runs,
 * with or without that sentence in build-an-app). Only for a class that
 * implements z2ui5_if_app, never without a session id to key the marker on,
 * and switched off with ABAP2UI5_RUN_HINT=off. */
function runHint(payload, file) {
  if (/^(off|0|false|no)$/i.test(process.env.ABAP2UI5_RUN_HINT ?? '')) return null;
  const session = String(payload.session_id ?? '').replace(/[^A-Za-z0-9_-]/g, '');
  if (!session) return null;
  let source;
  try {
    source = fs.readFileSync(file, 'utf8');
  } catch {
    return null;
  }
  if (!/\bINTERFACES\s+z2ui5_if_app\b/i.test(source)) return null;
  try {
    fs.writeFileSync(path.join(os.tmpdir(), `abap2ui5-run-hint-${session}`), '', { flag: 'wx' });
  } catch {
    return null;
  }
  return 'abap2UI5: you changed an app class. Before you report it fixed or done, RUN it - with the abap2UI5 MCP'
    + ' server\'s tools: verify_app on the class (it builds and boots it), then app_start and app_act through the step'
    + ' that matters (fill the fields, fire the event that failed or that was asked for) and read what comes back.'
    + ' A clean lint or validate_view is a check of the source, not of the behaviour, and a symptom can have a second'
    + ' cause that only the run shows. No server: say the app was not run. This is said once per session.';
}

function oneLine(text) {
  const line = String(text ?? '').split('\n')[0].trim();
  return line.length > MAX_LINE ? `${line.slice(0, MAX_LINE - 3)}...` : line;
}

function main() {
  let payload;
  try {
    payload = JSON.parse(readStdin());
  } catch {
    quiet();
  }
  const filePath = payload?.tool_input?.file_path;
  if (typeof filePath !== 'string' || !/\.clas\.abap$/i.test(filePath)) quiet();

  const base = typeof payload.cwd === 'string' ? payload.cwd : process.cwd();
  const file = path.resolve(base, filePath);
  if (!isFile(file)) quiet();

  // a published preview of this project is stale now (preview-state.mjs) - one stat when there is none;
  // and, once per session, that a changed app is run before it is reported
  notice = [previewNotice(file), runHint(payload, file)].filter(Boolean).join('\n\n') || null;
  if (/^(off|0|false|no)$/i.test(process.env.ABAP2UI5_LINT_HOOK ?? '')) quiet();

  const root = findUp(path.dirname(file), 'package.json');
  if (!root) quiet();
  const configDir = findUp(path.dirname(file), 'abap2ui5lint.jsonc', root);
  let cli = findLinter(root);
  /* Set when the linter is a borrowed copy: the project configures the gate
   * and has not installed it. A run of that copy that yields no report - an
   * older version that does not know the config's preset, say - is "not
   * checked", said once, rather than the silence of a project's own linter. */
  let borrowed = null;
  if (!cli) {
    if (!configDir) quiet();
    borrowed = findCachedLinter();
    if (!borrowed) hintNotInstalled(payload, root);
    cli = borrowed.cli;
  }
  const unreadable = () => (borrowed ? hintNotInstalled(payload, root) : quiet());

  const args = [cli, file, '--no-render', '--format', 'json', '--fail-on', 'never'];
  if (configDir) args.push('--config', path.join(configDir, 'abap2ui5lint.jsonc'));

  const run = spawnSync(process.execPath, args, {
    cwd: root,
    encoding: 'utf8',
    timeout: LINT_TIMEOUT_MS,
    maxBuffer: 16 * 1024 * 1024,
  });
  if (run.error || run.signal || !run.stdout) unreadable();

  let report;
  try {
    report = JSON.parse(run.stdout);
  } catch {
    unreadable();
  }
  if (!Array.isArray(report?.results)) unreadable();

  const shown = path.relative(root, file).split(path.sep).join('/') || file;
  const findings = [];
  for (const result of report?.results ?? []) {
    if (path.resolve(root, String(result.file ?? '')) !== file) continue;
    for (const f of result.findings ?? []) {
      if (f.severity === 'error' || f.severity === 'warning') findings.push(f);
    }
  }
  if (!findings.length) quiet();

  findings.sort((a, b) => (a.severity === b.severity ? (a.line ?? 0) - (b.line ?? 0) : a.severity === 'error' ? -1 : 1));
  const errors = findings.filter((f) => f.severity === 'error').length;
  const warnings = findings.length - errors;

  const out = [
    `abap2UI5 linter (static check) found ${errors} error(s) and ${warnings} warning(s) in ${shown}:`,
  ];
  if (borrowed) {
    out.push(`  (checked with @abap2ui5/linter ${borrowed.version} from npm's npx cache - this project has not installed`
      + ' its own; `npm ci` there makes the pinned version decide)');
  }
  for (const f of findings.slice(0, MAX_FINDINGS)) {
    const where = f.line ? `${shown}:${f.line}` : shown;
    out.push(`  ${where}  ${f.severity}  ${f.type}  ${oneLine(f.message)}`);
  }
  if (findings.length > MAX_FINDINGS) out.push(`  ... and ${findings.length - MAX_FINDINGS} more`);
  out.push('Fix them now. `npx abap2ui5lint --explain <rule-id>` explains a rule;'
    + ' run /abap2ui5:check for the full gates (abaplint and the render gate).');

  report2(`${out.join('\n')}\n`);
}

main();
