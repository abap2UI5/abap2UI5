#!/usr/bin/env node
/*
 * plugin-eval — does the plugin make an agent better at abap2UI5, measured.
 *
 * `plugin/evals/` holds eval cases for `claude plugin eval` (Claude Code's
 * own harness): a request the way a developer types it - build this app, fix
 * that one, how do I bind a field - and graders over what the agent wrote.
 * Every case runs twice, WITH the plugin and WITHOUT it, in an empty folder
 * with nothing of this machine's configuration, so the difference is what
 * the skills, the commands and the MCP server are worth. This script is the
 * one way to start a run, because a run needs a handful of switches that
 * have to agree with the cases:
 *
 *   --scaffold               two cases start from a class their
 *                            scaffold.sh writes
 *   --allow-real-servers     the plugin's MCP server is the thing under
 *                            test - a mock of validate_view measures nothing
 *   --allow-tools ...        Write, Edit and the server's tools; the cases
 *                            name the same ones
 *   --keep-temp              the folders are needed once more, below
 *
 * and because the harness has no grader that runs a program. Its graders are
 * patterns and a judging model; neither is the gate a pull request meets. So
 * after the run this script does two things to every class a run left
 * behind, beside the harness's score, per case and arm:
 *
 *   lint   the abap2UI5 linter's static check - this repository's own
 *          devDependency, default rules - errors and warnings;
 *   boot   the MCP server's verify_project on the run's classes (deploy,
 *          build, the unit tests of every class with a test include, and the
 *          boot of the app the prompt names first) - does what the run left
 *          start in the local backend, and do its own tests pass. A boot that
 *          the server calls fine but where a UI5 module failed to load (a
 *          control name UI5 does not have: the page shows an error dialog)
 *          counts as NOT booted. The server is the one the plugin starts
 *          (the published package, or the --server checkout), started once
 *          for the whole pass with A2UI5_MCP_BACKEND=npm, a free port of its
 *          own (A2UI5_MCP_PORT) and a fresh workspace (A2UI5_MCP_WORKSPACE) -
 *          an MCP server of an interactive session, or another pass, on the
 *          same machine holds port 3000 and ~/.abap2ui5-mcp. Its sandbox is
 *          emptied again before every run. `--no-boot` skips it.
 *
 * The classes are copied out first and linted and booted from a folder of
 * their own: a run's folder is written by the agent under test, and nothing
 * there is to be taken for configuration.
 *
 * Every run is a real model session on the account of whoever starts it,
 * and costs what such a session costs - the smoke cases a dollar or two, the
 * whole suite several. It is therefore NOT a gate and not in `npm run
 * gates`; the cases' shape is (plugin-eval.test.mjs), a run is a decision.
 *
 *   node .github/scripts/plugin-eval.mjs                     every case, once
 *   node .github/scripts/plugin-eval.mjs --tag smoke         the four quick ones
 *   node .github/scripts/plugin-eval.mjs --case hello-app    one case
 *   node .github/scripts/plugin-eval.mjs --runs 3            three runs per case and arm
 *   node .github/scripts/plugin-eval.mjs --server ../mcp-server
 *       the plugin with THAT checkout of the MCP server instead of the
 *       published package - what a change to the server does to the score,
 *       before it is released
 *   --model <m>          the model of the runs (default: sonnet)
 *   --judge-model <m>    the model of the llm graders (default: sonnet - the
 *                        harness's own default, haiku, re-judged the same
 *                        kept runs less consistently and failed a grader the
 *                        run plainly met; plugin-eval-rejudge.mjs measures it)
 *   --ablation none      the plugin arm alone - half the cost, no difference
 *   --concurrency <n>    runs at once (default 2)
 *   --max-cost-usd <n>   stop launching runs past this estimate
 *   --out <dir>          where the results go (default test-results/plugin-eval/<time>)
 *   --keep               leave the runs' folders in the temp folder
 *   --no-boot            skip the boot pass (lint only)
 *   --again --out <dir>  no model run: lint and boot once more over the runs
 *                        of an earlier --keep run in <dir> (its result.json
 *                        and kept folders), and write its summary anew
 *
 * Comparing two setups (a skill change, a server checkout, a judge): run
 * BOTH with `--runs 3` and the same --case/--tag, and read the means - one
 * run per case moves by a grader between two runs of the same setup.
 *
 * Exit code: 0 when the run completed, whatever the scores - a score is a
 * measurement, not a verdict; read summary.md. 2 for a partial run (the
 * cost ceiling), the harness's own code when it wrote no result, and with
 * `--threshold <0..1>` the harness's verdict on it (1: a case below it).
 *
 * Tested by .github/scripts/plugin-eval.test.mjs (npm run check:plugin-eval).
 */
import childProcess, { spawnSync } from 'node:child_process';
import fs from 'node:fs';
import net from 'node:net';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { invokedDirectly } from './lib/invoked-directly.mjs';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const PLUGIN = path.join(ROOT, 'plugin');
const LAUNCHER = path.join(path.dirname(fileURLToPath(import.meta.url)), 'plugin-eval-launch.mjs');
const SERVER = 'abap2ui5';
const MCP_TOOLS = `mcp__plugin_abap2ui5_${SERVER}__*`;
const KEPT_PREFIX = 'claude-eval-';
const MAX_CLASSES = 20;
const BOOT_TIMEOUT_MS = 90000;
// every file of a class, an interface, a table or a data element the way abapGit stores it, and a table's rows
// (<table>.tabu.json, which the MCP server's deploy_folder inserts at boot)
const OBJECT_FILE = /\.(clas|intf|tabl|dtel)\.(abap|xml|testclasses\.abap|locals_(def|imp)\.abap|macros\.abap)$|\.tabu\.json$/i;

/* The switches of this script, and what is left for the harness. */
export function parseArgs(argv) {
  const opts = { model: 'sonnet', concurrency: '2', boot: true, pass: [] };
  const own = { '--server': 'server', '--out': 'out', '--model': 'model', '--concurrency': 'concurrency' };
  const passed = new Set(['--tag', '--case', '--runs', '--judge-model', '--ablation', '--max-cost-usd', '--threshold']);
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === '--keep') {
      opts.keep = true;
    } else if (arg === '--no-boot') {
      opts.boot = false;
    } else if (arg === '--again') {
      opts.again = true;
    } else if (arg in own || passed.has(arg)) {
      const value = argv[i + 1];
      if (value === undefined || value.startsWith('--')) throw new Error(`${arg} needs a value`);
      if (arg in own) opts[own[arg]] = value;
      else opts.pass.push(arg, value);
      i += 1;
    } else {
      throw new Error(`unknown option ${arg} - see the header of .github/scripts/plugin-eval.mjs`);
    }
  }
  return opts;
}

/* The plugin as the runs get it: a copy whose MCP server is started through
 * plugin-eval-launch.mjs, on a port of its own per run - and, with
 * `serverDir`, from that checkout instead of the published package. Same
 * name, so the tools keep their names and the cases their grants. Answers
 * the checkout's entry point, or null. */
export function pluginWithServer(pluginDir, serverDir, target) {
  let entry = null;
  if (serverDir) {
    entry = path.join(path.resolve(serverDir), 'server.mjs');
    if (!fs.existsSync(entry)) throw new Error(`--server: ${entry} does not exist - pass an abap2UI5/mcp-server checkout`);
  }
  fs.cpSync(pluginDir, target, { recursive: true, filter: (src) => path.basename(src) !== 'results' });
  const manifestPath = path.join(target, '.claude-plugin', 'plugin.json');
  const manifest = JSON.parse(fs.readFileSync(manifestPath, 'utf8'));
  const server = manifest.mcpServers?.[SERVER];
  if (!server) throw new Error(`${manifestPath} registers no server "${SERVER}"`);
  const real = entry ? ['node', entry] : [server.command, ...(server.args ?? [])];
  manifest.mcpServers[SERVER] = {
    ...server,
    command: 'node',
    args: [LAUNCHER, ...real],
    // a checkout beside this framework checkout would take it as its backend - a full build, minutes per run;
    // the published package has no such sibling, so this is the backend both setups run on
    ...(entry ? { env: { ...(server.env ?? {}), A2UI5_MCP_BACKEND: 'npm' } } : {}),
  };
  fs.writeFileSync(manifestPath, `${JSON.stringify(manifest, null, 2)}\n`);
  return entry;
}

/* The harness's command line for a run of `pluginDir`. */
export function evalArgs(pluginDir, opts, outDir) {
  return [
    'plugin', 'eval', pluginDir,
    '--trust-plugin', '--no-publish', '--keep-temp', '--scaffold', '--allow-real-servers',
    '--allow-tools', 'Write', 'Edit', MCP_TOOLS,
    '--model', opts.model,
    '--concurrency', String(opts.concurrency),
    // the harness fails a run below 1.0 by default; here a score is reported, not enforced
    ...(opts.pass.includes('--threshold') ? [] : ['--threshold', '0']),
    ...(opts.pass.includes('--judge-model') ? [] : ['--judge-model', 'sonnet']),
    '--output-dir', outDir,
    '--json', path.join(outDir, 'result.json'),
    ...opts.pass,
  ];
}

/* The folder a run worked in, from the trace the harness names: it keeps
 * `<kept>/out/trace.jsonl` and the workspace as `<kept>/home/cwd`. Null for
 * anything that is not such a path - the result is read back from disk, and
 * a folder is deleted below on the strength of this. */
export function keptDirOf(tracePath, tmp = os.tmpdir()) {
  if (typeof tracePath !== 'string') return null;
  const kept = path.dirname(path.dirname(path.resolve(tracePath)));
  if (path.dirname(kept) !== path.resolve(tmp) || !path.basename(kept).startsWith(KEPT_PREFIX)) return null;
  if (path.basename(path.dirname(path.resolve(tracePath))) !== 'out') return null;
  return kept;
}

/* Every class file under `dir`, relative, at most MAX_CLASSES - without
 * following links and without node_modules or dot folders. */
export function classFiles(dir, limit = MAX_CLASSES, pattern = /\.clas\.abap$/i) {
  const found = [];
  const walk = (rel, depth) => {
    let entries;
    try {
      entries = fs.readdirSync(path.join(dir, rel), { withFileTypes: true });
    } catch {
      return;
    }
    for (const entry of entries.sort((a, b) => a.name.localeCompare(b.name))) {
      if (found.length >= limit) return;
      const next = rel ? `${rel}/${entry.name}` : entry.name;
      if (entry.isDirectory()) {
        if (depth < 6 && entry.name !== 'node_modules' && !entry.name.startsWith('.')) walk(next, depth + 1);
      } else if (entry.isFile() && pattern.test(entry.name)) {
        found.push(next);
      }
    }
  };
  walk('', 0);
  return found;
}

/* The linter's static check over the classes of one run, copied into
 * `lintDir` first. Answers { files, errors, warnings, rules } or
 * { files, failed }. */
export function lintRun(workspace, lintDir, linterCli, onFinding) {
  const files = classFiles(workspace);
  if (!files.length) return { files: 0, errors: 0, warnings: 0, rules: [] };
  for (const rel of files) {
    const to = path.join(lintDir, rel);
    fs.mkdirSync(path.dirname(to), { recursive: true });
    fs.copyFileSync(path.join(workspace, rel), to);
  }
  const run = spawnSync(process.execPath, [linterCli, ...files, '--no-render', '--format', 'json', '--fail-on', 'never'], {
    cwd: lintDir, encoding: 'utf8', timeout: 120000, maxBuffer: 32 * 1024 * 1024,
  });
  let report;
  try {
    report = JSON.parse(run.stdout);
  } catch {
    return { files: files.length, failed: (run.stderr || run.stdout || String(run.error ?? 'no output')).trim().split('\n')[0].slice(0, 200) };
  }
  const out = { files: files.length, errors: 0, warnings: 0, rules: [] };
  for (const result of report?.results ?? []) {
    for (const f of result.findings ?? []) {
      if (f.severity !== 'error' && f.severity !== 'warning') continue;
      out[f.severity === 'error' ? 'errors' : 'warnings'] += 1;
      onFinding?.(result.file, f);
      if (!out.rules.includes(f.type)) out.rules.push(f.type);
    }
  }
  out.rules.sort();
  return out;
}

/* The command that starts the MCP server: the plugin's own registration, or
 * the checkout --server names. */
export function serverCommand(pluginDir, serverEntry) {
  if (serverEntry) return { command: process.execPath, args: [serverEntry] };
  const manifest = JSON.parse(fs.readFileSync(path.join(pluginDir, '.claude-plugin', 'plugin.json'), 'utf8'));
  const entry = manifest.mcpServers?.[SERVER];
  if (!entry?.command) throw new Error(`${pluginDir}: plugin.json registers no server "${SERVER}"`);
  return { command: entry.command, args: entry.args ?? [] };
}

/* A minimal MCP client over stdio: initialize, then tools/call. Messages are
 * one JSON object per line; anything the server writes that is not an answer
 * to a call of ours (notifications, logs) is ignored. */
export function mcpClient({ command, args }, { cwd, env } = {}) {
  const { spawn } = childProcess;
  const proc = spawn(command, args, { cwd, env: { ...process.env, ...env }, stdio: ['pipe', 'pipe', 'ignore'] });
  const pending = new Map();
  let nextId = 1;
  let buffer = '';
  let closed = null;
  proc.stdout.setEncoding('utf8');
  proc.stdout.on('data', (chunk) => {
    buffer += chunk;
    let nl;
    while ((nl = buffer.indexOf('\n')) >= 0) {
      const line = buffer.slice(0, nl).trim();
      buffer = buffer.slice(nl + 1);
      if (!line) continue;
      let msg;
      try { msg = JSON.parse(line); } catch { continue; }
      const waiter = pending.get(msg.id);
      if (!waiter) continue;
      pending.delete(msg.id);
      if (msg.error) waiter.reject(new Error(msg.error.message ?? JSON.stringify(msg.error)));
      else waiter.resolve(msg.result);
    }
  });
  const fail = (why) => {
    closed = why;
    for (const w of pending.values()) w.reject(new Error(why));
    pending.clear();
  };
  proc.on('error', (e) => fail(`the MCP server did not start: ${e.message}`));
  proc.on('exit', (code) => fail(`the MCP server exited (${code})`));
  const request = (method, params, timeoutMs) => new Promise((resolve, reject) => {
    if (closed) { reject(new Error(closed)); return; }
    const id = nextId;
    nextId += 1;
    const timer = setTimeout(() => { pending.delete(id); reject(new Error(`${method} timed out after ${timeoutMs} ms`)); }, timeoutMs);
    pending.set(id, { resolve: (v) => { clearTimeout(timer); resolve(v); }, reject: (e) => { clearTimeout(timer); reject(e); } });
    proc.stdin.write(`${JSON.stringify({ jsonrpc: '2.0', id, method, params })}\n`);
  });
  let ready = null;
  const start = () => {
    ready ??= request('initialize', {
      protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 'abap2ui5-plugin-eval', version: '1' },
    }, 300000).then(() => proc.stdin.write(`${JSON.stringify({ jsonrpc: '2.0', method: 'notifications/initialized' })}\n`));
    return ready;
  };
  return {
    async call(name, args, timeoutMs = 600000) {
      await start();
      const result = await request('tools/call', { name, arguments: args }, timeoutMs);
      const text = (result?.content ?? []).filter((c) => c.type === 'text').map((c) => c.text).join('\n');
      let json = null;
      try { json = JSON.parse(text); } catch { /* a text answer */ }
      // an error answer carries a pointer to tool_help after its JSON
      // (whose own text holds braces): drop lines from the end until the rest parses
      if (!json && text.trimStart().startsWith('{')) {
        const lines = text.split('\n');
        for (let k = lines.length - 1; k > 0 && !json; k -= 1) {
          try { json = JSON.parse(lines.slice(0, k).join('\n')); } catch { /* one line more */ }
        }
      }
      return { isError: Boolean(result?.isError), json, text };
    },
    close() { proc.stdin.end(); proc.kill(); },
  };
}

/* A port nobody listens on right now. */
export function freePort() {
  return new Promise((resolve, reject) => {
    const srv = net.createServer();
    srv.once('error', reject);
    srv.listen(0, '127.0.0.1', () => {
      const { port } = srv.address();
      srv.close(() => resolve(port));
    });
  });
}

/* The environment of the boot pass's server: a port and a workspace of its
 * own (the runtime install comes from npm's cache after the first time). */
export function bootEnv(port, workspace) {
  return { A2UI5_MCP_BACKEND: 'npm', A2UI5_MCP_PORT: String(port), A2UI5_MCP_WORKSPACE: workspace };
}

/* The app a case boots: the first class its prompt names. */
export function bootClass(prompt) {
  return /`(zcl_[a-z0-9_]+)`/i.exec(String(prompt ?? ''))?.[1]?.toLowerCase() ?? null;
}

/* A UI5 module that failed to load - not a theme or a translation: the app's
 * own view asked for something UI5 does not have, and the page shows an error
 * dialog where the app should be. */
export function missingModules(note) {
  return [...String(note ?? '').matchAll(/https?:\/\/\S+?\/resources\/(?:~[^/]+~\/)?(\S+?\.js) - HTTP 4\d\d/g)].map((m) => m[1]);
}

/* What verify_project's answer says about one run: did the app start, did
 * the run's own unit tests pass. */
export function bootVerdict(answer) {
  const stages = answer?.json?.stages;
  if (!stages) return { boots: false, unit: 'none', stoppedAt: 'answer', reason: String(answer?.text ?? 'no answer').split('\n')[0].slice(0, 200) };
  const unit = stages.unit?.skipped || !stages.unit ? 'none' : (stages.unit.ok ? 'passed' : 'failed');
  const stoppedAt = answer.json.stoppedAt ?? null;
  const boot = stages.boot;
  if (!boot || boot.skipped) {
    const why = stoppedAt ? stages[stoppedAt] : null;
    const text = String(why?.error ?? why?.errors?.[0] ?? why?.text ?? why?.tail ?? (why ? JSON.stringify(why) : 'not booted'));
    // a build log: its first error line, not its first line
    const lines = text.split('\n').map((l) => l.trim()).filter(Boolean);
    const reason = lines.find((l) => /^Error:|\berror\b/i.test(l)) ?? lines[0] ?? '';
    return { boots: false, unit, stoppedAt: stoppedAt ?? 'boot', reason: reason.slice(0, 200) };
  }
  const missing = missingModules(boot.ui5);
  const errors = boot.errors ?? [];
  if (!boot.booted || errors.length || missing.length) {
    const reason = missing.length ? `UI5 has no ${missing.join(', ')}` : String(errors[0] ?? 'not booted');
    return { boots: false, unit, stoppedAt: 'boot', reason: reason.split('\n')[0].slice(0, 200) };
  }
  return { boots: true, unit, stoppedAt: unit === 'failed' ? 'unit' : null, reason: null };
}

/* Take every dev app out of the server's sandbox - what an earlier run, or
 * an earlier pass, left there would be built with the next run's classes,
 * and one that does not compile fails every build after it. */
export async function clearSandbox(client) {
  const listed = await client.call('remove_app', {}, 60000).catch(() => null);
  for (const app of listed?.json?.devApps ?? []) {
    if (/^\w+$/.test(app)) await client.call('remove_app', { class_name: app.toLowerCase() }, 60000).catch(() => {});
  }
}

/* Copy a run's objects out and put them through verify_project on an empty
 * sandbox, then take them out again. */
export async function bootRun(client, workspace, bootDir, className) {
  const files = classFiles(workspace, MAX_CLASSES * 4, OBJECT_FILE);
  // a run that wrote no class (a question) has nothing to boot - no verdict, not a failed boot
  if (!files.some((f) => /\.clas\.abap$/i.test(f))) return null;
  const src = path.join(bootDir, 'src');
  for (const rel of files) {
    fs.mkdirSync(src, { recursive: true });
    // flat, as deploy_folder takes it; a name twice keeps the first
    const to = path.join(src, path.basename(rel).toLowerCase());
    if (!fs.existsSync(to)) fs.copyFileSync(path.join(workspace, rel), to);
  }
  let answer;
  try {
    await clearSandbox(client);
    answer = await client.call('verify_project', {
      path: src, lint: false, timeout_ms: BOOT_TIMEOUT_MS,
      ...(className && fs.existsSync(path.join(src, `${className}.clas.abap`)) ? { class_name: className } : {}),
    }, BOOT_TIMEOUT_MS + 600000);
  } catch (e) {
    return { boots: false, unit: 'none', stoppedAt: 'server', reason: e.message.slice(0, 200) };
  }
  const deployed = answer.json?.stages?.deploy?.deployed ?? [];
  for (const obj of deployed) {
    const m = /^(\w+)\.clas$/i.exec(obj);
    if (m) await client.call('remove_app', { class_name: m[1].toLowerCase() }, 60000).catch(() => {});
  }
  return bootVerdict(answer);
}

const mean = (values) => (values.length ? values.reduce((a, b) => a + b, 0) / values.length : null);

/* One row per case from the harness's result, the lint results and the boot
 * results (`lint[case][arm]`, `boot[case][arm]` = one entry per run). */
export function summarize(result, lint = {}, boot = {}) {
  const rows = [];
  for (const c of result.cases ?? []) {
    const row = { name: c.name, with: null, without: null, delta: c.aggregates?.delta ?? null };
    for (const arm of ['with', 'without']) {
      const runs = c.arms?.[arm] ?? [];
      if (!runs.length) continue;
      const linted = (lint[c.name]?.[arm] ?? []).filter((l) => l && !l.failed);
      // a run that left no class has no findings to count - no verdict, as for the boot, not a clean one
      const withClass = linted.filter((l) => l.files > 0);
      const booted = (boot[c.name]?.[arm] ?? []).filter(Boolean);
      row[arm] = {
        runs: runs.length,
        score: mean(runs.map((r) => r.score ?? 0)),
        turns: mean(runs.map((r) => r.turns ?? 0)),
        // what one run of this arm cost, the judge's share included
        costUsd: mean(runs.map((r) => (r.costUsd ?? 0) + (r.judgeCostUsd ?? 0))),
        errored: runs.filter((r) => r.error || r.aborted).length,
        lintErrors: withClass.length ? mean(withClass.map((l) => l.errors)) : null,
        lintWarnings: withClass.length ? mean(withClass.map((l) => l.warnings)) : null,
        lintRules: [...new Set(linted.flatMap((l) => l.rules))].sort(),
        lintFiles: linted.length ? mean(linted.map((l) => l.files)) : null,
        // the share of runs whose app started in the local backend; null when not booted at all
        boots: booted.length ? mean(booted.map((b) => (b.boots ? 1 : 0))) : null,
        unitFailed: booted.filter((b) => b.unit === 'failed').length,
        bootFailures: [...new Set(booted.filter((b) => !b.boots).map((b) => `${b.stoppedAt}: ${b.reason}`))],
        indicators: Object.fromEntries(
          [...new Set(runs.flatMap((r) => (r.graders ?? []).filter((g) => g.scored === false).map((g) => g.name)))]
            .map((name) => [name, mean(runs.map((r) => ((r.graders ?? []).find((g) => g.name === name)?.passed ? 1 : 0)))]),
        ),
        failed: [...new Set(runs.flatMap((r) => (r.graders ?? []).filter((g) => g.scored !== false && !g.passed).map((g) => g.name)))].sort(),
      };
    }
    rows.push(row);
  }
  const armMean = (arm, key) => mean(rows.map((r) => r[arm]?.[key]).filter((v) => typeof v === 'number'));
  return {
    rows,
    totals: {
      cases: rows.length,
      scoreWith: armMean('with', 'score'),
      scoreWithout: armMean('without', 'score'),
      meanDelta: result.aggregates?.meanDelta ?? null,
      lintErrorsWith: armMean('with', 'lintErrors'),
      lintErrorsWithout: armMean('without', 'lintErrors'),
      lintWarningsWith: armMean('with', 'lintWarnings'),
      lintWarningsWithout: armMean('without', 'lintWarnings'),
      bootsWith: armMean('with', 'boots'),
      bootsWithout: armMean('without', 'boots'),
      turnsWith: armMean('with', 'turns'),
      costWith: armMean('with', 'costUsd'),
      costUsd: result.costUsd ?? null,
      partial: Boolean(result.partial),
    },
  };
}

const num = (v, digits = 2) => (typeof v === 'number' ? v.toFixed(digits) : '-');
const share = (v) => (typeof v === 'number' ? `${Math.round(v * 100)}%` : '-');
const lintCell = (arm) => (arm && arm.lintErrors !== null ? `${num(arm.lintErrors, 1)} / ${num(arm.lintWarnings, 1)}` : '-');

/* The summary as Markdown: what was run, the table, then per case what a
 * run failed at. */
export function renderSummary(summary, meta) {
  const { rows, totals } = summary;
  const twoArms = rows.some((r) => r.without);
  const head = twoArms
    ? ['case', 'with', 'without', 'delta', 'boots with', 'boots without', 'lint with (E / W)', 'lint without (E / W)', 'turns with', '$ with']
    : ['case', 'score', 'boots', 'lint (E / W)', 'turns', '$'];
  const line = (r) => (twoArms
    ? [r.name, num(r.with?.score), num(r.without?.score), num(r.delta), share(r.with?.boots), share(r.without?.boots),
      lintCell(r.with), lintCell(r.without), num(r.with?.turns, 0), num(r.with?.costUsd)]
    : [r.name, num(r.with?.score), share(r.with?.boots), lintCell(r.with), num(r.with?.turns, 0), num(r.with?.costUsd)]);
  const total = twoArms
    ? ['**mean**', num(totals.scoreWith), num(totals.scoreWithout), num(totals.meanDelta), share(totals.bootsWith), share(totals.bootsWithout),
      `${num(totals.lintErrorsWith, 1)} / ${num(totals.lintWarningsWith, 1)}`,
      `${num(totals.lintErrorsWithout, 1)} / ${num(totals.lintWarningsWithout, 1)}`, num(totals.turnsWith, 0), num(totals.costWith)]
    : ['**mean**', num(totals.scoreWith), share(totals.bootsWith), `${num(totals.lintErrorsWith, 1)} / ${num(totals.lintWarningsWith, 1)}`,
      num(totals.turnsWith, 0), num(totals.costWith)];
  const out = [
    '# abap2UI5 plugin eval',
    '',
    `${meta.when} - model ${meta.model}, Claude Code ${meta.claudeVersion ?? '?'}, MCP server: ${meta.server}`
      + `${totals.partial ? ' - PARTIAL RUN (stopped early)' : ''}`,
    '',
    'Score: the share of a case\'s graders that passed, 0 to 1, mean over the runs. Lint: errors / warnings of the',
    'abap2UI5 linter\'s static check (default rules) over the classes a run left behind, mean over the runs that left one;',
    '`-` when none did. Boots: the share of runs whose app started in the local backend (verify_project,',
    'a UI5 module that failed to load counts as not started); `-` when the boot pass did not run. Turns and $: one',
    'run of the plugin arm, the judge\'s share included.',
    `The whole run cost $${num(totals.costUsd)} (the harness's list-price estimate).`,
    '',
    `| ${head.join(' | ')} |`,
    `|${head.map(() => '---').join('|')}|`,
    ...rows.map((r) => `| ${line(r).join(' | ')} |`),
    `| ${total.join(' | ')} |`,
    '',
  ];
  for (const r of rows) {
    const notes = [];
    for (const arm of ['with', 'without']) {
      const a = r[arm];
      if (!a) continue;
      if (a.failed.length) notes.push(`- ${arm}: graders not passed - ${a.failed.join(', ')}`);
      if (a.lintRules.length) notes.push(`- ${arm}: linter - ${a.lintRules.join(', ')}`);
      for (const f of a.bootFailures ?? []) notes.push(`- ${arm}: did not boot - ${f}`);
      if (a.unitFailed) notes.push(`- ${arm}: the run's own unit tests failed in ${a.unitFailed} run(s)`);
      if (a.errored) notes.push(`- ${arm}: ${a.errored} of ${a.runs} run(s) ended in an error or were aborted`);
      const fired = Object.entries(a.indicators).map(([name, share]) => `${name} ${num(share * 100, 0)}%`);
      if (arm === 'with' && fired.length) notes.push(`- with: ${fired.join(', ')}`);
    }
    if (notes.length) out.push(`## ${r.name}`, '', ...notes, '');
  }
  return `${out.join('\n').replace(/\n+$/, '')}\n`;
}

/* A case's prompt from its case.yaml, when the result does not carry it -
 * read as text, the one `prompt: |` block. */
function readPrompt(name) {
  try {
    const text = fs.readFileSync(path.join(PLUGIN, 'evals', name, 'case.yaml'), 'utf8');
    return /\n {2}prompt: \|\n([\s\S]*?)(?:\n\S|$)/.exec(text)?.[1] ?? '';
  } catch {
    return '';
  }
}

function removeKept(dir) {
  // the harness closes the modes of what the agent wrote; open them for the owner, then delete
  spawnSync('chmod', ['-R', 'u+rwX', dir], { stdio: 'ignore' });
  fs.rmSync(dir, { recursive: true, force: true });
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  const linterCli = path.join(ROOT, 'node_modules', '@abap2ui5', 'linter', 'cli.mjs');
  if (!fs.existsSync(linterCli)) throw new Error('@abap2ui5/linter is not installed here - run npm ci first');

  const when = new Date().toISOString().replace(/\.\d+Z$/, 'Z');
  if (opts.again && !opts.out) throw new Error('--again needs --out <the results directory of an earlier --keep run>');
  const outDir = path.resolve(opts.out ?? path.join(ROOT, 'test-results', 'plugin-eval', when.replace(/[:]/g, '-')));
  fs.mkdirSync(outDir, { recursive: true });

  // always a copy: the server of every run gets a port of its own
  const scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'abap2ui5-plugin-eval-'));
  const pluginDir = path.join(scratch, 'plugin');
  const serverEntry = pluginWithServer(PLUGIN, opts.server ?? null, pluginDir);
  const server = serverEntry ? `the checkout ${serverEntry}` : 'the published package (as the plugin ships it)';

  let run = { status: 0 };
  if (opts.again) {
    console.log(`plugin-eval: lint and boot again over ${outDir} - no model is run`);
  } else {
    console.log(`plugin-eval: ${pluginDir} - model ${opts.model}, MCP server: ${server}`);
    run = spawnSync('claude', evalArgs(pluginDir, opts, outDir), { stdio: 'inherit', cwd: ROOT });
    if (run.error) throw new Error(`could not start claude: ${run.error.message}`);
  }

  const resultPath = path.join(outDir, 'result.json');
  let result;
  try {
    result = JSON.parse(fs.readFileSync(resultPath, 'utf8'));
  } catch {
    fs.rmSync(scratch, { recursive: true, force: true });
    console.error(`plugin-eval: the harness wrote no result (exit ${run.status})`);
    process.exit(run.status || 1);
  }

  const lint = {};
  const kept = new Set();
  const lintRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'abap2ui5-plugin-eval-lint-'));
  let n = 0;
  for (const c of result.cases ?? []) {
    lint[c.name] = {};
    for (const arm of ['with', 'without']) {
      lint[c.name][arm] = (c.arms?.[arm] ?? []).map((r) => {
        const dir = keptDirOf(r.tracePath);
        if (!dir) return null;
        kept.add(dir);
        n += 1;
        return lintRun(path.join(dir, 'home', 'cwd'), path.join(lintRoot, String(n)), linterCli);
      });
    }
  }
  fs.rmSync(lintRoot, { recursive: true, force: true });

  const boot = {};
  if (opts.boot) {
    const bootRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'abap2ui5-plugin-eval-boot-'));
    // the pass's own workspace, removed with it: its sandbox starts empty
    const env = bootEnv(await freePort(), path.join(bootRoot, 'workspace'));
    const client = mcpClient(serverCommand(PLUGIN, serverEntry), { cwd: bootRoot, env });
    const prompts = Object.fromEntries((result.cases ?? []).map((c) => [c.name, c.prompt ?? c.execution?.prompt]));
    let m = 0;
    try {
      for (const c of result.cases ?? []) {
        boot[c.name] = {};
        const cls = bootClass(prompts[c.name] ?? readPrompt(c.name));
        for (const arm of ['with', 'without']) {
          boot[c.name][arm] = [];
          for (const r of c.arms?.[arm] ?? []) {
            const dir = keptDirOf(r.tracePath);
            m += 1;
            const verdict = dir ? await bootRun(client, path.join(dir, 'home', 'cwd'), path.join(bootRoot, String(m)), cls) : null;
            if (verdict) console.log(`plugin-eval: boot ${c.name} ${arm}: ${verdict.boots ? 'started' : `NOT started (${verdict.stoppedAt}: ${verdict.reason})`}`);
            else if (dir) console.log(`plugin-eval: boot ${c.name} ${arm}: no class written - nothing to boot`);
            boot[c.name][arm].push(verdict);
          }
        }
      }
    } finally {
      client.close();
      fs.rmSync(bootRoot, { recursive: true, force: true });
    }
  }
  fs.rmSync(scratch, { recursive: true, force: true });

  const summary = summarize(result, lint, boot);
  const text = renderSummary(summary, { when, model: opts.model, claudeVersion: result.claudeVersion, server });
  fs.writeFileSync(path.join(outDir, 'summary.json'), `${JSON.stringify({ when, model: opts.model, server, ...summary, lint, boot }, null, 2)}\n`);
  fs.writeFileSync(path.join(outDir, 'summary.md'), text);
  console.log(`\n${text}`);
  console.log(`plugin-eval: results in ${outDir} (summary.md, summary.json, result.json, report.html)`);

  if (opts.keep || opts.again) {
    console.log(`plugin-eval: the runs' folders are kept: ${[...kept].join(', ')}`);
  } else {
    for (const dir of kept) removeKept(dir);
  }
  if (result.partial) process.exit(2);
  process.exit(opts.pass.includes('--threshold') ? (run.status ?? 0) : 0);
}

if (invokedDirectly(import.meta.url)) {
  main().catch((e) => {
    console.error(`plugin-eval: ${e.message}`);
    process.exit(1);
  });
}
