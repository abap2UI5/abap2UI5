#!/usr/bin/env node
/*
 * plugin-eval.test — the eval suite under plugin/evals/ and the script that
 * runs it (.github/scripts/plugin-eval.mjs), without running a model.
 *
 * A run of the suite costs money and is nobody's gate. What IS gated is
 * that the suite can run at all: every case is a `case.yaml` the harness's
 * documented schema accepts (a typo in a key is a load error there, found
 * only by whoever starts the next paid run), its graders are of a known
 * type and name files the case itself is about, a regular expression
 * compiles, a scaffold script it names exists, and the tools a case grants
 * are the ones the runner grants - a case that asks for a tool the runner
 * withholds would score the harness, not the plugin. And the runner's own
 * arithmetic: which folder a run is read from (a folder is deleted on the
 * strength of that), the linter pass over what a run left, the table.
 *
 *   node .github/scripts/plugin-eval.test.mjs     (npm run check:plugin-eval)
 */
import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { load as yamlLoad } from 'js-yaml';
import {
  parseArgs, evalArgs, keptDirOf, classFiles, lintRun, summarize, renderSummary, pluginWithServer,
} from './plugin-eval.mjs';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const EVALS = path.join(ROOT, 'plugin', 'evals');
const LINTER = path.join(ROOT, 'node_modules', '@abap2ui5', 'linter', 'cli.mjs');

const TOP = new Set(['schema_version', 'name', 'description', 'tags', 'plugins', 'runs', 'expected_outcome', 'execution', 'context', 'graders']);
const EXECUTION = new Set(['model', 'max_turns', 'timeout_seconds', 'allowed_tools', 'disallowed_tools', 'append_system_prompt', 'env', 'prompt']);
const CONTEXT = new Set(['scaffold_script', 'history_file', 'add_dirs']);
const GRADER = {
  regex: new Set(['pattern', 'flags', 'match', 'target']),
  tool_used: new Set(['tool', 'input_match', 'min', 'max']),
  tool_order: new Set(['before', 'after']),
  file_exists: new Set(['path', 'exists']),
  llm: new Set(['criteria', 'focus']),
  baseline: new Set(['baseline_file', 'criteria']),
};
const COMMON = new Set(['name', 'type', 'weight', 'arm']);
const TAGS = new Set(['smoke', 'build', 'fix', 'question', 'judgement']);
const GRANTED = new Set(['Read', 'Glob', 'Grep', 'Skill', 'Write', 'Edit', 'mcp__plugin_abap2ui5_abap2ui5__*']);

const caseDirs = () => fs.readdirSync(EVALS, { withFileTypes: true })
  .filter((e) => e.isDirectory() && e.name !== 'results' && e.name !== 'mocks').map((e) => e.name).sort();

function loadCase(name) {
  const file = path.join(EVALS, name, 'case.yaml');
  assert.ok(fs.existsSync(file), `plugin/evals/${name}: no case.yaml`);
  return yamlLoad(fs.readFileSync(file, 'utf8'));
}

const isFileTarget = (t) => t && typeof t === 'object' && t.source === 'file';

test('there is a suite, with quick cases to try it on', () => {
  const names = caseDirs();
  assert.ok(names.length >= 8, `expected a suite of cases, found ${names.length}`);
  const smoke = names.filter((n) => loadCase(n).tags.includes('smoke'));
  assert.ok(smoke.length >= 3 && smoke.length <= 5, `the smoke tag is for a handful of cases, found ${smoke.length}`);
});

test('every case is a case.yaml of the documented schema', () => {
  for (const name of caseDirs()) {
    const c = loadCase(name);
    const at = `plugin/evals/${name}/case.yaml`;
    for (const key of Object.keys(c)) assert.ok(TOP.has(key), `${at}: unknown key "${key}"`);
    assert.equal(c.schema_version, '1.1', `${at}: schema_version must be the string "1.1"`);
    assert.equal(c.name, name, `${at}: name "${c.name}" is not the folder's`);
    assert.ok(typeof c.description === 'string' && c.description.trim(), `${at}: no description`);
    assert.ok(Array.isArray(c.tags) && c.tags.length, `${at}: no tags`);
    for (const tag of c.tags) assert.ok(TAGS.has(tag), `${at}: tag "${tag}" is not one of ${[...TAGS].join(', ')}`);
    assert.ok(!('plugins' in c), `${at}: the suite runs against the plugin it sits in - no plugins entry`);
    assert.ok(Number.isInteger(c.runs) && c.runs >= 1 && c.runs <= 50, `${at}: runs`);

    const ex = c.execution;
    assert.ok(ex && typeof ex === 'object', `${at}: no execution`);
    for (const key of Object.keys(ex)) assert.ok(EXECUTION.has(key), `${at}: unknown key execution.${key}`);
    assert.ok(typeof ex.prompt === 'string' && ex.prompt.trim().length > 40, `${at}: execution.prompt is missing or too short to be a request`);
    assert.ok(!/\/abap2ui5:|abap2UI5 plugin|MCP/i.test(ex.prompt), `${at}: the prompt names the plugin - it has to read the same in both arms`);
    assert.ok(Number.isInteger(ex.max_turns) && ex.max_turns >= 1 && ex.max_turns <= 200, `${at}: execution.max_turns`);
    assert.ok(Number.isInteger(ex.timeout_seconds) && ex.timeout_seconds >= 60 && ex.timeout_seconds <= 3600, `${at}: execution.timeout_seconds`);
    assert.ok(Array.isArray(ex.allowed_tools) && ex.allowed_tools.length, `${at}: execution.allowed_tools`);
    for (const tool of ex.allowed_tools) {
      assert.ok(GRANTED.has(tool), `${at}: allowed tool "${tool}" is not one plugin-eval.mjs grants`);
    }

    if (c.context) {
      for (const key of Object.keys(c.context)) assert.ok(CONTEXT.has(key), `${at}: unknown key context.${key}`);
      if (c.context.scaffold_script) {
        const script = path.join(EVALS, name, c.context.scaffold_script);
        assert.ok(fs.existsSync(script), `${at}: scaffold script ${c.context.scaffold_script} does not exist`);
        assert.match(fs.readFileSync(script, 'utf8'), /^#!\/usr\/bin\/env bash\n/, `${at}: the scaffold script has no bash shebang`);
      }
    }
  }
});

test('every grader is of a known type, complete, and its pattern compiles', () => {
  for (const name of caseDirs()) {
    const c = loadCase(name);
    const at = `plugin/evals/${name}/case.yaml`;
    assert.ok(Array.isArray(c.graders) && c.graders.length, `${at}: a case without graders does not load`);
    const seen = new Set();
    for (const g of c.graders) {
      const where = `${at}: grader "${g.name}"`;
      assert.ok(typeof g.name === 'string' && /^[a-z0-9-]+$/.test(g.name), `${at}: a grader name is lower case with hyphens ("${g.name}")`);
      assert.ok(!seen.has(g.name), `${where} is there twice`);
      seen.add(g.name);
      assert.ok(g.type in GRADER, `${where}: unknown type "${g.type}"`);
      for (const key of Object.keys(g)) {
        assert.ok(COMMON.has(key) || GRADER[g.type].has(key), `${where}: "${key}" is not a key of a ${g.type} grader`);
      }
      if ('arm' in g) assert.ok(['with-only', 'both'].includes(g.arm), `${where}: arm`);
      if (g.type === 'regex') {
        assert.doesNotThrow(() => new RegExp(g.pattern, g.flags ?? ''), `${where}: the pattern does not compile`);
        assert.ok(!/^\(\?[a-z]+\)/.test(g.pattern), `${where}: inline flags are not supported - use flags`);
        if ('match' in g) assert.ok(g.match === 'contains' || g.match === 'not_contains' || /^count:\d+$/.test(g.match), `${where}: match`);
        assert.ok(g.target === undefined || ['last_message', 'trace', 'files', 'mock_calls'].includes(g.target) || isFileTarget(g.target), `${where}: target`);
      }
      if (g.type === 'file_exists') assert.ok(typeof g.path === 'string' && g.path, `${where}: path`);
      if (g.type === 'llm') {
        assert.match(String(g.criteria), /PASS if[\s\S]+FAIL if/, `${where}: criteria say when it passes and when it fails`);
        assert.ok(g.focus === undefined || ['last_message', 'trace', 'files', 'mock_calls'].includes(g.focus) || isFileTarget(g.focus), `${where}: focus`);
      }
    }
  }
});

test('graders look at files the case is about, and what only the plugin can do is an indicator', () => {
  for (const name of caseDirs()) {
    const c = loadCase(name);
    const at = `plugin/evals/${name}/case.yaml`;
    const script = c.context?.scaffold_script ? fs.readFileSync(path.join(EVALS, name, c.context.scaffold_script), 'utf8') : '';
    for (const g of c.graders) {
      for (const t of [g.target, g.focus, g.type === 'file_exists' ? { source: 'file', path: g.path } : null]) {
        if (!isFileTarget(t)) continue;
        const cls = path.basename(t.path).replace(/\.clas\.(abap|xml)$/, '');
        assert.ok(c.execution.prompt.includes(cls), `${at}: grader "${g.name}" reads ${t.path}, a class the prompt never names`);
        // the harness counts a file as created only when the run made it
        if (g.type === 'file_exists') assert.ok(!script.includes(t.path), `${at}: grader "${g.name}" checks for a file the scaffold already writes`);
      }
      const plugin = JSON.stringify(g).includes('mcp__plugin_') || (g.type === 'tool_used' && g.tool === 'Skill');
      if (plugin) {
        assert.equal(g.arm, 'with-only', `${at}: grader "${g.name}" asks for the plugin's own tools - without arm: with-only the no-plugin arm is scored on having none`);
      }
    }
  }
});

test('a scaffold script writes what it says, into the folder it runs in', () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'abap2ui5-eval-scaffold-'));
  try {
    for (const name of caseDirs()) {
      const c = loadCase(name);
      if (!c.context?.scaffold_script) continue;
      const text = fs.readFileSync(path.join(EVALS, name, c.context.scaffold_script), 'utf8');
      // every file it writes is a relative path under src/, by heredoc - nothing fetched, nothing installed
      const written = [...text.matchAll(/^cat > (\S+) <</gm)].map((m) => m[1]);
      assert.ok(written.length >= 2, `plugin/evals/${name}: the scaffold writes a class and its sidecar`);
      for (const rel of written) assert.match(rel, /^src\/[a-z0-9_]+\.clas\.(abap|xml)$/, `plugin/evals/${name}: scaffold writes ${rel}`);
      assert.ok(!/\b(curl|wget|npm|npx|git|sudo|rm)\b/.test(text), `plugin/evals/${name}: the scaffold does more than write files`);
    }
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});

/* ---- the runner ---- */

let tmp;
before(() => { tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'abap2ui5-plugin-eval-test-')); });
after(() => { fs.rmSync(tmp, { recursive: true, force: true }); });

test('parseArgs: its own switches, the harness\'s passed on, anything else refused', () => {
  const o = parseArgs(['--tag', 'smoke', '--runs', '3', '--server', '../mcp-server', '--model', 'haiku', '--keep']);
  assert.deepEqual(o.pass, ['--tag', 'smoke', '--runs', '3']);
  assert.equal(o.server, '../mcp-server');
  assert.equal(o.model, 'haiku');
  assert.equal(o.keep, true);
  assert.equal(parseArgs([]).model, 'sonnet');
  assert.throws(() => parseArgs(['--allow-tools', 'Bash']), /unknown option/);
  assert.throws(() => parseArgs(['--tag']), /needs a value/);
  assert.throws(() => parseArgs(['--tag', '--runs']), /needs a value/);
});

test('evalArgs: scaffold, the real server, the cases\' tools and no shell', () => {
  const args = evalArgs('/p', parseArgs(['--tag', 'smoke']), '/out');
  assert.deepEqual(args.slice(0, 3), ['plugin', 'eval', '/p']);
  for (const flag of ['--trust-plugin', '--no-publish', '--keep-temp', '--scaffold', '--allow-real-servers']) assert.ok(args.includes(flag), flag);
  const granted = args.slice(args.indexOf('--allow-tools') + 1, args.indexOf('--model'));
  assert.deepEqual(granted, ['Write', 'Edit', 'mcp__plugin_abap2ui5_abap2ui5__*']);
  assert.ok(!args.some((a) => /^Bash/.test(a)), 'no shell is granted');
  assert.equal(args[args.indexOf('--threshold') + 1], '0');
  assert.equal(args[args.indexOf('--json') + 1], path.join('/out', 'result.json'));
  const own = evalArgs('/p', parseArgs(['--threshold', '0.8']), '/out');
  assert.equal(own.filter((a) => a === '--threshold').length, 1);
  assert.equal(own[own.indexOf('--threshold') + 1], '0.8');
});

test('keptDirOf: only a harness folder directly in the temp folder', () => {
  assert.equal(keptDirOf('/tmp/claude-eval-Ab12/out/trace.jsonl', '/tmp'), '/tmp/claude-eval-Ab12');
  assert.equal(keptDirOf('/tmp/other/out/trace.jsonl', '/tmp'), null);
  assert.equal(keptDirOf('/tmp/claude-eval-Ab12/home/trace.jsonl', '/tmp'), null);
  assert.equal(keptDirOf('/tmp/claude-eval-Ab12/../../etc/out/trace.jsonl', '/tmp'), null);
  assert.equal(keptDirOf('/home/user/claude-eval-Ab12/out/trace.jsonl', '/tmp'), null);
  assert.equal(keptDirOf('/tmp/claude-eval-Ab12/trace.jsonl', '/tmp'), null);
  assert.equal(keptDirOf(undefined, '/tmp'), null);
});

test('classFiles: class files only, no node_modules, no dot folders, capped', () => {
  const dir = path.join(tmp, 'ws');
  for (const rel of ['src/zcl_a.clas.abap', 'src/zcl_a.clas.xml', 'src/sub/zcl_b.clas.abap', 'src/zcl_a.clas.testclasses.abap',
    'node_modules/x/zcl_c.clas.abap', '.hidden/zcl_d.clas.abap', 'README.md']) {
    fs.mkdirSync(path.dirname(path.join(dir, rel)), { recursive: true });
    fs.writeFileSync(path.join(dir, rel), '');
  }
  assert.deepEqual(classFiles(dir), ['src/sub/zcl_b.clas.abap', 'src/zcl_a.clas.abap']);
  assert.deepEqual(classFiles(dir, 1), ['src/sub/zcl_b.clas.abap']);
  assert.deepEqual(classFiles(path.join(tmp, 'missing')), []);
});

test('lintRun: the scaffolded classes get the findings the cases are built on', () => {
  assert.ok(fs.existsSync(LINTER), '@abap2ui5/linter is not installed here - run npm ci first');
  const heredoc = (name, file) => {
    const text = fs.readFileSync(path.join(EVALS, name, 'scaffold.sh'), 'utf8');
    const m = new RegExp(`^cat > ${file.replace(/[.]/g, '\\.')} <<'ABAP'\\n([\\s\\S]*?)^ABAP$`, 'm').exec(text);
    assert.ok(m, `${name}: no heredoc for ${file}`);
    return m[1];
  };
  const ws = path.join(tmp, 'lint-ws');
  fs.mkdirSync(path.join(ws, 'src'), { recursive: true });
  fs.writeFileSync(path.join(ws, 'src', 'zcl_eval_fix.clas.abap'), heredoc('fix-missing-button', 'src/zcl_eval_fix.clas.abap'));
  const broken = lintRun(ws, path.join(tmp, 'lint-1'), LINTER);
  assert.equal(broken.files, 1);
  assert.ok(broken.errors >= 1 && broken.rules.includes('unknown-control'), JSON.stringify(broken));

  // the same class with the control spelled right is what a run should leave: clean
  const fixed = path.join(tmp, 'lint-ws-fixed');
  fs.mkdirSync(path.join(fixed, 'src'), { recursive: true });
  fs.writeFileSync(path.join(fixed, 'src', 'zcl_eval_fix.clas.abap'),
    heredoc('fix-missing-button', 'src/zcl_eval_fix.clas.abap').replace('`Buton`', '`Button`'));
  assert.deepEqual(lintRun(fixed, path.join(tmp, 'lint-2'), LINTER), { files: 1, errors: 0, warnings: 0, rules: [] });

  const old = path.join(tmp, 'lint-ws-old');
  fs.mkdirSync(path.join(old, 'src'), { recursive: true });
  fs.writeFileSync(path.join(old, 'src', 'zcl_eval_old.clas.abap'), heredoc('migrate-old-api', 'src/zcl_eval_old.clas.abap'));
  const stale = lintRun(old, path.join(tmp, 'lint-3'), LINTER);
  assert.ok(stale.errors + stale.warnings >= 1, `the old-API fixture is expected to be flagged: ${JSON.stringify(stale)}`);

  assert.deepEqual(lintRun(path.join(tmp, 'empty-ws'), path.join(tmp, 'lint-4'), LINTER), { files: 0, errors: 0, warnings: 0, rules: [] });
});

const grader = (name, passed, scored = true) => ({ name, passed, scored, weight: 1 });
const RESULT = {
  claudeVersion: '9.9.9',
  costUsd: 1.5,
  partial: false,
  aggregates: { meanDelta: 0.25 },
  cases: [
    {
      name: 'one',
      aggregates: { delta: 0.5 },
      arms: {
        with: [
          { score: 1, turns: 10, costUsd: 0.4, judgeCostUsd: 0.1, error: null, graders: [grader('a', true), grader('fired', true, false)] },
          { score: 0.5, turns: 20, costUsd: 0.4, judgeCostUsd: 0, error: null, graders: [grader('a', false), grader('fired', false, false)] },
        ],
        without: [{ score: 0.25, turns: 4, costUsd: 0.1, error: 'timeout', graders: [grader('a', false)] }],
      },
    },
    { name: 'two', aggregates: {}, arms: { with: [{ score: 1, turns: 3, costUsd: 0.2, error: null, graders: [grader('q', true)] }] } },
  ],
};
const LINT = {
  one: {
    with: [{ files: 1, errors: 0, warnings: 0, rules: [] }, { files: 1, errors: 2, warnings: 1, rules: ['unknown-control', 'b-rule'] }],
    without: [{ files: 1, failed: 'crash' }],
  },
  two: { with: [{ files: 0, errors: 0, warnings: 0, rules: [] }] },
};

test('summarize: means over the runs, the linter beside the score, indicators apart', () => {
  const s = summarize(RESULT, LINT);
  const [one, two] = s.rows;
  assert.equal(one.with.score, 0.75);
  assert.equal(one.with.turns, 15);
  assert.equal(one.with.lintErrors, 1);
  assert.equal(one.with.lintWarnings, 0.5);
  assert.deepEqual(one.with.lintRules, ['b-rule', 'unknown-control']);
  assert.deepEqual(one.with.failed, ['a']);
  assert.deepEqual(one.with.indicators, { fired: 0.5 });
  assert.equal(one.without.errored, 1);
  assert.equal(one.without.lintErrors, null, 'a linter that gave no report is not "clean"');
  assert.equal(one.delta, 0.5);
  assert.ok(Math.abs(one.with.costUsd - 0.45) < 1e-9, 'the mean of one run, the judge included');
  assert.ok(Math.abs(one.without.costUsd - 0.1) < 1e-9);
  assert.equal(two.without, null);
  assert.equal(two.delta, null);
  assert.equal(s.totals.cases, 2);
  assert.equal(s.totals.scoreWith, 0.875);
  assert.equal(s.totals.scoreWithout, 0.25);
  assert.equal(s.totals.meanDelta, 0.25);
  assert.equal(s.totals.costUsd, 1.5);
  assert.equal(s.totals.turnsWith, 9);
  assert.ok(Math.abs(s.totals.costWith - 0.325) < 1e-9);
  // without lint results the table still stands
  assert.equal(summarize(RESULT).rows[0].with.lintErrors, null);
  assert.deepEqual(summarize({}).rows, []);
});

test('renderSummary: a table per case with both arms, and what failed below it', () => {
  const text = renderSummary(summarize(RESULT, LINT), { when: '2026-01-01T00:00:00Z', model: 'm', claudeVersion: '9.9.9', server: 'published' });
  assert.match(text, /\| one \| 0\.75 \| 0\.25 \| 0\.50 \| 1\.0 \/ 0\.5 \| - \| 15 \| 0\.45 \|/);
  assert.match(text, /\| two \| 1\.00 \| - \| - \| 0\.0 \/ 0\.0 \| - \| 3 \| 0\.20 \|/);
  assert.match(text, /\| \*\*mean\*\* \| 0\.88 \| 0\.25 \| 0\.25 \| 0\.5 \/ 0\.3 \| - \/ - \| 9 \| 0\.33 \|/);
  assert.match(text, /The whole run cost \$1\.50/);
  assert.match(text, /## one\n\n- with: graders not passed - a\n- with: linter - b-rule, unknown-control\n- with: fired 50%\n- without: graders not passed - a\n- without: 1 of 1 run\(s\) ended in an error/);
  assert.doesNotMatch(text, /PARTIAL/);
  assert.match(renderSummary(summarize({ ...RESULT, partial: true }, LINT), { when: 'w', model: 'm', server: 's' }), /PARTIAL RUN/);
  // one arm only: no delta column
  const single = renderSummary(summarize({ cases: [RESULT.cases[1]] }, LINT), { when: 'w', model: 'm', server: 's' });
  assert.match(single, /\| case \| score \| lint \(E \/ W\) \| turns \| \$ \|/);
});

test('pluginWithServer: a copy whose server is the checkout, the plugin itself untouched', () => {
  const plugin = path.join(tmp, 'plugin');
  fs.mkdirSync(path.join(plugin, '.claude-plugin'), { recursive: true });
  fs.mkdirSync(path.join(plugin, 'evals', 'results', 'x'), { recursive: true });
  fs.mkdirSync(path.join(plugin, 'evals', 'a-case'), { recursive: true });
  fs.writeFileSync(path.join(plugin, 'evals', 'a-case', 'case.yaml'), 'x');
  const manifest = { name: 'abap2ui5', mcpServers: { abap2ui5: { command: 'npx', args: ['--yes', '-p', '@abap2ui5/mcp-server', 'abap2ui5-mcp'] } } };
  fs.writeFileSync(path.join(plugin, '.claude-plugin', 'plugin.json'), JSON.stringify(manifest));
  const server = path.join(tmp, 'server');
  fs.mkdirSync(server);
  assert.throws(() => pluginWithServer(plugin, server, path.join(tmp, 'copy-0')), /server\.mjs does not exist/);
  fs.writeFileSync(path.join(server, 'server.mjs'), '');

  const copy = path.join(tmp, 'copy');
  const entry = pluginWithServer(plugin, server, copy);
  assert.equal(entry, path.join(server, 'server.mjs'));
  const copied = JSON.parse(fs.readFileSync(path.join(copy, '.claude-plugin', 'plugin.json'), 'utf8'));
  assert.deepEqual(copied.mcpServers.abap2ui5, { command: 'node', args: [entry] });
  assert.equal(copied.name, 'abap2ui5');
  assert.ok(fs.existsSync(path.join(copy, 'evals', 'a-case', 'case.yaml')));
  assert.ok(!fs.existsSync(path.join(copy, 'evals', 'results')), 'earlier results are not copied');
  assert.deepEqual(JSON.parse(fs.readFileSync(path.join(plugin, '.claude-plugin', 'plugin.json'), 'utf8')), manifest);
});

test('the real plugin registers the server the runner replaces', () => {
  const manifest = JSON.parse(fs.readFileSync(path.join(ROOT, 'plugin', '.claude-plugin', 'plugin.json'), 'utf8'));
  assert.ok(manifest.mcpServers?.abap2ui5, 'plugin.json registers no server "abap2ui5" - plugin-eval.mjs names it');
});
