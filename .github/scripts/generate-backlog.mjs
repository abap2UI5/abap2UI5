#!/usr/bin/env node
/*
 * generate-backlog — the four backlogs, written from the items instead of by hand.
 *
 * A finding that outlives the change it came from has to go somewhere, and for
 * a long time it went into whichever file the author happened to be in: an
 * upstream compiler bug into `samples-controls/STATUS.md`, a linter rule
 * candidate into a skill's prose, a framework request into `samples-controls/pr/`.
 * Three shapes, three repositories, and no way to answer "what is there to file
 * against abaplint" without reading all of them.
 *
 * So the stock is ONE shape now — `backlog/items/<id>.md`, front matter plus the
 * body that becomes the issue — and this script sorts it into the four
 * backlogs by the `target` field. The pages are generated because a
 * hand-maintained index is exactly what rots: `pr/README.md` carried an "Open"
 * table that had to be edited in the same change as the folder, and twice it
 * was not.
 *
 * The point of the split is that each backlog is filed somewhere else:
 *
 *   open-abap         the compiler stack under the transpiled build -
 *                     open-abap/open-abap-core and abaplint/transpiler
 *   abaplint          abaplint/abaplint - rules about ABAP as a language
 *   abap2ui5-linter   abap2UI5/linter - rules about an abap2UI5 app and its view
 *   abap2ui5          abap2UI5/abap2UI5 - the framework itself
 *
 * Nothing here converts an item into an issue. That step is deliberately a
 * human one: the stock is assembled automatically so that nothing is lost, and
 * emptied by hand so that nothing is filed nobody stands behind.
 *
 * The skills stay the place a finding is first written down (they are the
 * staging area `skill-rule-gate.mjs` describes). A skill section names what it
 * put in the stock with a line of its own:
 *
 *   **Backlog:** abaplint · abaplint-avoid-use-extensions
 *   **Backlog:** open-abap · TODO: the transpiler's DELETE INDEX raises where ABAP sets sy-subrc
 *
 * The first form has to resolve to an item of that target - so a renamed or
 * deleted item is reported here rather than leaving the skill pointing at
 * nothing. The second is the raw form: a candidate somebody saw and did not
 * work out, listed in the backlog as raw stock so it is visible without
 * pretending to be ready.
 *
 *   node .github/scripts/generate-backlog.mjs          write the four pages and ISSUE.md
 *   node .github/scripts/generate-backlog.mjs --check  fail if stale (npm run check:backlog)
 */
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const BACKLOG = path.join(ROOT, 'backlog');
const ITEMS = path.join(BACKLOG, 'items');
const PROBES = path.join(BACKLOG, 'probes.json');
const MINED = path.join(BACKLOG, 'mined.json');
const SKILLS = path.join(ROOT, '.claude', 'skills');
const CHECK = process.argv.includes('--check');

/* One backlog per place a finding gets filed. `upstream` is the default the
 * items of that target inherit; an item may name a different one (the
 * open-abap stock is two repositories, because the compiler and the transpiler
 * that drives it are), and then the row says so. */
const TARGETS = [
  {
    key: 'open-abap',
    file: 'OPEN-ABAP.md',
    title: 'Open ABAP — the compiler stack',
    upstream: 'open-abap/open-abap-core',
    what:
      'Everything the transpiled build hits that a real ABAP system does not. '
      + 'Two upstreams: `open-abap/open-abap-core` is the runtime library, '
      + '`abaplint/transpiler` is what turns ABAP into the JS that calls it — '
      + 'the row names which one.',
    why:
      'These are the expensive ones. The transpiled backend is what the Pages '
      + 'demos, the e2e harness and `npm run unit` all run on, so a divergence '
      + 'here is not a curiosity: it makes correct ABAP fail in the one place '
      + 'anybody can try it without a system.',
  },
  {
    key: 'abaplint',
    file: 'ABAPLINT.md',
    title: 'abaplint — rules about ABAP itself',
    upstream: 'abaplint/abaplint',
    what:
      'Defects that are decidable from ABAP source alone and that no rule '
      + 'abaplint ships decides today.',
    why:
      'Everything here shipped once. An entry is not "a rule that would be '
      + 'nice" but "a rule that would have caught this", with the sites it '
      + 'would have fired on named — which is also the honest test of whether '
      + 'it can be written without false positives.',
  },
  {
    key: 'abap2ui5-linter',
    file: 'ABAP2UI5-LINTER.md',
    title: 'abap2UI5 linter — rules about an app and its view',
    upstream: 'abap2UI5/linter',
    what:
      'What the view linter could decide and does not. Its input is app '
      + 'classes and the view they build, so a candidate has to be decidable '
      + 'from those — a rule needing a running app or a system belongs in a '
      + 'skill, not here.',
    why:
      'The linter is the only check that reaches a consumer\'s own app. A '
      + 'defect left as prose is a defect only the people who read the prose '
      + 'avoid.',
  },
  {
    key: 'abap2ui5',
    file: 'ABAP2UI5.md',
    title: 'abap2UI5 — the framework',
    upstream: 'abap2UI5/abap2UI5',
    what:
      'API gaps found by building something the framework could not express. '
      + 'Every one of these came out of a port or an app, never out of a '
      + 'design review.',
    why:
      'This half of the stock used to live in `abap2UI5/samples-controls` '
      + 'under `pr/`, one folder per request, which put a request about THIS '
      + 'repository in another one — findable only by somebody who already '
      + 'knew the corpus existed.',
  },
];

const STATES = new Map([
  ['open', { label: 'Ready to file', order: 0, note: 'nothing exists upstream yet — this is the stock' }],
  ['filed', { label: 'Filed upstream', order: 1, note: 'an issue or PR exists; when it merges the item moves to done' }],
  ['deferred', { label: 'Deferred', order: 2, note: 'a decision was made not to do this now, and why' }],
  /* Merged or fixed upstream. Kept rather than deleted so the tracking issue
   * (ISSUE.md below) can tick it off instead of the line silently vanishing -
   * a list that only ever shrinks reads as a list nobody works on. NOT open
   * work: the pages list it in a short section of its own, and nothing that
   * counts the stock counts it. */
  ['done', { label: 'Done upstream', order: 3, note: 'merged or fixed upstream - it may not be in a release yet' }],
]);

/* The states that are still work: what the pages tabulate, what the counts
 * count and what a skill's **Backlog:** marker may point at. */
const WORK = new Set(['open', 'filed', 'deferred']);
const DATE = /^\d{4}-\d{2}-\d{2}$/;

const PRIORITIES = ['high', 'medium', 'low'];

const REQUIRED = ['target', 'title', 'summary', 'priority', 'state', 'first_seen'];

/* How long an OPEN item may sit before the stock is lying about itself. Not a
 * failure - the point of a backlog is that things wait in it - but a printed
 * warning, because an item nobody has filed in three months is either not
 * important (delete it) or blocked (say by what). This is what `pr/` lacked:
 * five requests sat there for weeks and nothing ever said so. */
const STALE_DAYS = 90;

/* How long an OPEN item may sit before its `checked_upstream:` stops being
 * optional.
 *
 * backlog/README.md step 2 of "converting an item" says to search the upstream
 * tracker first and record the date, because filing a duplicate costs a
 * maintainer more than not filing at all - and the stock already inherited one
 * item whose "filed upstream" claim carried no link and could not be verified.
 * The field was optional, and NOT ONE item carried it: an instruction that
 * nothing asks for is an instruction nobody follows.
 *
 * It stays optional for a fresh item, because the first days of an item are
 * spent writing it rather than filing it, and a search done then is stale by
 * the time anyone acts on it. Past this age the item is a standing claim that
 * nothing exists upstream, and a claim nobody has re-checked in a month is one
 * the stock cannot stand behind. */
const UPSTREAM_CHECK_DAYS = 30;

const DAY = 86400000;
const ageInDays = (date) => Math.round((Date.now() - new Date(date)) / DAY);

/* Front matter, minimally: `key: value` and `key:` followed by `  - item`
 * lines. Deliberately not a YAML dependency — the schema is six keys and the
 * gate below is what actually guards it. */
function parseItem(file) {
  const text = fs.readFileSync(file, 'utf8');
  const m = /^---\r?\n([\s\S]*?)\r?\n---\r?\n([\s\S]*)$/.exec(text);
  if (!m) throw new Error(`${path.relative(ROOT, file)}: no front matter block`);
  const meta = {};
  let list = null;
  for (const raw of m[1].split(/\r?\n/)) {
    if (!raw.trim()) continue;
    const bullet = /^\s+-\s+(.*)$/.exec(raw);
    if (bullet) {
      if (!list) throw new Error(`${path.relative(ROOT, file)}: list item outside a key: ${raw}`);
      meta[list].push(bullet[1].trim());
      continue;
    }
    const kv = /^([a-z_]+):\s*(.*)$/.exec(raw);
    if (!kv) throw new Error(`${path.relative(ROOT, file)}: cannot read front matter line: ${raw}`);
    if (kv[2] === '') { list = kv[1]; meta[list] = []; continue; }
    list = null;
    meta[kv[1]] = kv[2].trim();
  }
  return { id: path.basename(file, '.md'), file, meta, body: m[2] };
}

/* A skill section's `**Backlog:**` line. Section level, like the `**Linter:**`
 * and `**Gate:**` lines next to it — a marker per bullet would be unreadable
 * and the decision is per section anyway. */
const MARKER = /^\*\*Backlog:\*\*\s+([a-z0-9-]+)\s+·\s+(.+?)\s*$/;

function markdownFiles(dir, out = []) {
  for (const name of fs.readdirSync(dir).sort()) {
    const full = path.join(dir, name);
    if (fs.statSync(full).isDirectory()) markdownFiles(full, out);
    else if (full.endsWith('.md')) out.push(full);
  }
  return out;
}

function readMarkers() {
  const refs = [];
  const raw = [];
  for (const file of markdownFiles(SKILLS)) {
    const rel = path.relative(ROOT, file).split(path.sep).join('/');
    const lines = fs.readFileSync(file, 'utf8').split(/\r?\n/);
    // the nearest heading above the marker — what the backlog row cites as
    // where the finding is written up, so a reader lands on the analysis
    let heading = '';
    lines.forEach((line, i) => {
      const h = /^#{2,4}\s+(.+?)\s*$/.exec(line);
      if (h) { heading = h[1].trim(); return; }
      const m = MARKER.exec(line);
      if (!m) return;
      const [, target, rest] = m;
      const where = { file: rel, line: i + 1, heading };
      if (rest.startsWith('TODO:')) raw.push({ target, text: rest.slice(5).trim(), where });
      else for (const id of rest.split(',').map((s) => s.trim()).filter(Boolean)) refs.push({ target, id, where });
    });
  }
  return { refs, raw };
}

// ---------------------------------------------------------------- read + gate

const problems = [];
const items = [];
for (const name of fs.existsSync(ITEMS) ? fs.readdirSync(ITEMS).sort() : []) {
  if (!name.endsWith('.md')) continue;
  try {
    items.push(parseItem(path.join(ITEMS, name)));
  } catch (e) {
    problems.push(e.message);
  }
}

const byId = new Map(items.map((i) => [i.id, i]));
const targets = new Map(TARGETS.map((t) => [t.key, t]));

for (const item of items) {
  const where = `backlog/items/${item.id}.md`;
  for (const key of REQUIRED) {
    if (!item.meta[key]) problems.push(`${where}: front matter is missing \`${key}\``);
  }
  if (item.meta.target && !targets.has(item.meta.target)) {
    problems.push(
      `${where}: target \`${item.meta.target}\` is none of ${[...targets.keys()].join(', ')}\n`
      + '    a fifth backlog is a decision — add it to TARGETS in this script with what it is for',
    );
  }
  if (item.meta.priority && !PRIORITIES.includes(item.meta.priority)) {
    problems.push(`${where}: priority \`${item.meta.priority}\` is none of ${PRIORITIES.join(', ')}`);
  }
  if (item.meta.state && !STATES.has(item.meta.state)) {
    problems.push(`${where}: state \`${item.meta.state}\` is none of ${[...STATES.keys()].join(', ')}`);
  }
  /* A filed item without the link is the failure mode this whole file exists
   * to prevent: it reads as handled while nobody can check what happened to
   * it. A done one keeps the link too - it is what the ticked line in the
   * tracking issue points at - and says when it merged. */
  if ((item.meta.state === 'filed' || item.meta.state === 'done') && !item.meta.filed) {
    problems.push(
      `${where}: state is \`${item.meta.state}\` but no \`filed:\` url\n`
      + '    name the issue or PR, or set the state back to `open`',
    );
  }
  if (item.meta.state === 'done' && !DATE.test(item.meta.done || '')) {
    problems.push(
      `${where}: state is \`done\` but no \`done: YYYY-MM-DD\`\n`
      + '    the date the upstream change merged (or the issue was closed as fixed)',
    );
  }
  if (item.meta.done && item.meta.state !== 'done') {
    problems.push(`${where}: has \`done:\` but the state is \`${item.meta.state}\` — set \`state: done\` or drop the date`);
  }
  /* An open item older than UPSTREAM_CHECK_DAYS has to say when somebody last
   * looked upstream - see the constant. Only for `open`: a `filed` item names
   * the issue it produced, and a `deferred` one is not going to be filed. */
  if (
    item.meta.state === 'open'
    && item.meta.first_seen
    && ageInDays(item.meta.first_seen) > UPSTREAM_CHECK_DAYS
    && !item.meta.checked_upstream
  ) {
    problems.push(
      `${where}: open for ${ageInDays(item.meta.first_seen)} days with no \`checked_upstream:\`\n`
      + `    an item this old is a standing claim that nothing exists upstream. Search\n`
      + `    ${item.meta.upstream || targets.get(item.meta.target)?.upstream || 'the upstream tracker'} and record the date, or file it and set \`state: filed\`\n`
      + `    after searching, add this line to the front matter:  checked_upstream: ${new Date().toISOString().slice(0, 10)}`,
    );
  }
  if (!(item.meta.evidence || []).length) {
    problems.push(
      `${where}: no \`evidence:\` entries\n`
      + '    an item without a case that happened is a wish — name the app, commit, PR or run',
    );
  }
}

const probes = fs.existsSync(PROBES) ? JSON.parse(fs.readFileSync(PROBES, 'utf8')) : {};

/* A detector and its cached result are found by the item's id, so a renamed
 * or merged item left its measurement behind without a word - the row lost
 * its count, and the probe kept measuring for an item nobody could open
 * (abaplint-default-key-implicit, merged into abaplint-avoid-use-extensions
 * on 2026-10-12). Both have to name an item. */
for (const name of fs.readdirSync(ITEMS).filter((n) => n.endsWith('.probe.mjs'))) {
  const id = name.slice(0, -'.probe.mjs'.length);
  if (!byId.has(id)) {
    problems.push(
      `backlog/items/${name}: is the probe of \`${id}\`, which is no item under backlog/items/\n`
      + '    rename it after the item it now measures, or delete it with its item',
    );
  }
}
for (const id of Object.keys(probes)) {
  if (!byId.has(id)) {
    problems.push(
      `backlog/probes.json: caches a result for \`${id}\`, which is no item under backlog/items/\n`
      + '    move the entry to the item the probe now measures, or delete it',
    );
  }
}
const mined = fs.existsSync(MINED) ? JSON.parse(fs.readFileSync(MINED, 'utf8')) : { candidates: [] };

const { refs, raw } = readMarkers();
for (const ref of refs) {
  const item = byId.get(ref.id);
  if (!item) {
    problems.push(
      `${ref.where.file}:${ref.where.line}: names \`${ref.id}\`, which is no item under backlog/items/\n`
      + '    the item was renamed or removed — fix the marker, or drop it',
    );
    continue;
  }
  if (item.meta.target !== ref.target) {
    problems.push(
      `${ref.where.file}:${ref.where.line}: files \`${ref.id}\` under \`${ref.target}\`, `
      + `but the item says \`${item.meta.target}\``,
    );
  }
  /* A marker says "this section's case is waiting in the stock". Once the
   * upstream change merged that is no longer true, and a skill pointing at a
   * done item reads as open work again. */
  if (!WORK.has(item.meta.state)) {
    problems.push(
      `${ref.where.file}:${ref.where.line}: names \`${ref.id}\`, which is \`${item.meta.state}\` upstream (${item.meta.filed || 'no link'})\n`
      + '    drop the marker and say in the section that abaplint/the transpiler covers it, and from which change',
    );
  }
}
for (const r of raw) {
  if (!targets.has(r.target)) {
    problems.push(`${r.where.file}:${r.where.line}: target \`${r.target}\` is not a backlog`);
  }
}

if (problems.length) {
  console.error(`${problems.length} problem(s):`);
  for (const p of problems) console.error(`  ${p}`);
  process.exit(1);
}

// -------------------------------------------------------------------- render

const refsById = new Map();
for (const ref of refs) {
  if (!refsById.has(ref.id)) refsById.set(ref.id, []);
  refsById.get(ref.id).push(ref.where);
}

/* One markdown table cell. The backslash goes first: escaping only the pipe
 * turns a cell that already ends in a backslash into `\\|`, which is an
 * escaped backslash followed by a LIVE column separator - the row the
 * escaping exists to keep intact is the row it breaks. */
/* `owner/repo#N` for a github.com issue or pull request url, '' otherwise. */
const shortLink = (u) => {
  const m = /github\.com\/([^/]+\/[^/]+)\/(?:pull|issues)\/(\d+)/.exec(u || '');
  return m ? `${m[1]}#${m[2]}` : '';
};

const cell = (s) => String(s ?? '').replace(/\\/g, '\\\\').replace(/\|/g, '\\|').trim();

function row(item, target) {
  const upstream = item.meta.upstream || target.upstream;
  const where = (refsById.get(item.id) || [])
    .map((w) => `[${w.heading || w.file}](../${w.file})`)
    .join(', ');
  /* The measurement, where the item ships a detector. This is the half a
   * maintainer reads first on a rule proposal — "would fire N times, and here
   * are the M places that look identical and are correct" — so it belongs in
   * the row, not only in the item. */
  const p = probes[item.id];
  const measured = p
    ? `<br><sub>measured ${p.ran}: fires on <b>${p.sites}</b> site(s)`
      + `${p.repos.length ? ` in ${p.repos.join(', ')}` : ''}`
      + `, ${p.negatives} correct look-alike(s)</sub>`
    : '';
  return `| [\`${item.id}\`](items/${item.id}.md) | ${cell(item.meta.summary)}`
    + `${where ? `<br><sub>written up in ${where}</sub>` : ''}`
    + `${measured}`
    + `${item.meta.filed ? `<br><sub>${cell(item.meta.filed)}</sub>` : ''}`
    + ` | ${cell(item.meta.priority)} | ${cell(item.meta.first_seen)} | ${cell(upstream)} |`;
}

function table(rows) {
  return ['| Item | What | Priority | In stock since | Upstream |',
    '|---|---|---|---|---|', ...rows].join('\n');
}

/* Age is deliberately NOT rendered. It would change every day, so every page
 * would go stale overnight and `check:backlog` would fail on a tree nobody
 * touched. The DATE is stable; the aging is reported to the console below,
 * where it can be as current as it likes. */

const counts = [];

for (const target of TARGETS) {
  const mine = items.filter((i) => i.meta.target === target.key);
  const blocks = [];

  for (const [state, spec] of [...STATES].sort((a, b) => a[1].order - b[1].order)) {
    if (!WORK.has(state)) continue;
    const group = mine
      .filter((i) => i.meta.state === state)
      .sort((a, b) => PRIORITIES.indexOf(a.meta.priority) - PRIORITIES.indexOf(b.meta.priority)
        || a.id.localeCompare(b.id));
    if (!group.length) continue;
    blocks.push(`## ${spec.label}\n\n_${spec.note}_\n\n${table(group.map((i) => row(i, target)))}`);
  }

  const mineRaw = raw.filter((r) => r.target === target.key);
  const mineMined = (mined.candidates || []).filter((c) => c.target === target.key);
  if (mineRaw.length || mineMined.length) {
    const rows = [
      ...mineRaw.map((r) => `| ${cell(r.text)} | [${r.where.heading || r.where.file}](../${r.where.file}) |`),
      ...mineMined.map((c) => `| ${cell(c.text)} | ${cell(c.where)} |`),
    ];
    blocks.push(
      '## Raw stock\n\n'
      + '_Candidates nobody has worked out yet — named in a skill, or found by '
      + '`npm run backlog:mine`. Listed so they are visible, not so they can be '
      + 'filed: an item file has to be written first._\n\n'
      + ['| Candidate | Found in |', '|---|---|', ...rows].join('\n'),
    );
  }

  /* Done items: one line each, newest first - a record of what the stock
   * produced, not a table to work through. */
  const done = mine.filter((i) => i.meta.state === 'done')
    .sort((a, b) => b.meta.done.localeCompare(a.meta.done) || a.id.localeCompare(b.id));
  const work = blocks.length;
  if (done.length) {
    blocks.push(
      `## ${STATES.get('done').label}\n\n_${STATES.get('done').note}_\n\n`
      + done.map((i) => `- ${i.meta.done} [\`${i.id}\`](items/${i.id}.md) — ${shortLink(i.meta.filed) || cell(i.meta.filed)}`).join('\n'),
    );
  }

  if (!work) blocks.unshift('_Empty. Nothing is waiting to be filed against this one._');

  counts.push(`${target.key} ${mine.filter((i) => WORK.has(i.meta.state)).length}+${mineRaw.length + mineMined.length}`);

  const page = `<!-- Generated by .github/scripts/generate-backlog.mjs. Do not edit by hand:
     edit backlog/items/<id>.md, run \`npm run backlog\` and commit the result. -->

# ${target.title}

${target.what}

${target.why}

Each item below is a whole file — motivation, current behaviour with source
references, the proposed change, an example — written so it can be **pasted
into an issue as it stands**. Converting one is a human step on purpose: the
stock fills itself so nothing is lost, and empties by hand so nothing is filed
that nobody stands behind. See [README](README.md) for the mechanism.

---

${blocks.join('\n\n---\n\n')}

---

_Generated from \`backlog/items/*.md\` and the \`**Backlog:**\` lines in
\`.claude/skills/\` — \`npm run backlog\`._
`;

  const out = path.join(BACKLOG, target.file);
  if (CHECK) {
    const current = fs.existsSync(out) ? fs.readFileSync(out, 'utf8') : '';
    if (current !== page) {
      console.error(`backlog/${target.file} is stale — run \`npm run backlog\` and commit the result.`);
      process.exit(1);
    }
  } else {
    fs.writeFileSync(out, page);
  }
}

/* ISSUE.md - the body of abaplint/abaplint#4873, the one public issue that
 * tracks what the ecosystem patches around in abaplint and the transpiler.
 * It is pasted into the issue by hand (nothing here talks to GitHub), so it
 * is generated like the pages: offline, from the items alone, and checked by
 * `--check`. It lists the `open` and `filed` items whose upstream is
 * abaplint/* or open-abap/* as unticked lines, and the `done` ones (merged
 * upstream - see README) as ticked lines after them, so what got fixed stays
 * visible in the issue instead of disappearing from it. Rule ideas stay out:
 * the issue lists defects of the tools, not wishes for new rules. */
const ISSUE = path.join(BACKLOG, 'ISSUE.md');
const unquote = (s) => {
  const v = String(s ?? '').trim();
  return /^'.*'$/.test(v) ? v.slice(1, -1).replace(/''/g, "'") : v;
};
const ISSUE_SYNTAX = /syntax|parser|method-parameter-not-compatible|fae-order-by-field-list|empty-key-table-key-access|literal-exceeds-target|for-variable-redeclared|call-parameter-type-conflict|generic-like-field-symbol|literal-operator-length|select-from-itab-unknown-column/;
function issueGroup(item) {
  if (item.meta.target === 'abaplint') {
    if (item.id.includes('downport')) return 'downport';
    if (item.id.includes('rename')) return 'rename';
    if (ISSUE_SYNTAX.test(item.id)) return 'syntax';
    return 'rules';
  }
  if (item.id.startsWith('runtime-')) return 'runtime';
  if (item.id.startsWith('transpiler-')) return 'transpiler';
  return 'core';
}
const ISSUE_SECTIONS = [
  ['downport', 'abaplint: downport to 7.02'],
  ['rename', 'abaplint: rename'],
  ['syntax', 'abaplint: syntax check / parser'],
  ['transpiler', 'transpiler'],
  ['runtime', 'transpiler runtime'],
  ['core', 'open-abap (core library, shim)'],
];
const ISSUE_ICON = { high: '🔴', medium: '🟠', low: '⚪' };
{
  const tracked = items.filter((i) => ['open', 'filed', 'done'].includes(i.meta.state)
    && /^(abaplint\/|open-abap\/)/.test(i.meta.upstream || targets.get(i.meta.target)?.upstream || '')
    && issueGroup(i) !== 'rules');
  const link = (u) => (shortLink(u) ? ` – ${shortLink(u)}` : '');
  const count = (list, state) => list.filter((i) => i.meta.state === state).length;
  const filedFirst = (i) => (i.meta.state === 'filed' ? -1 : 1);
  const out = [
    'This issue tracks what the abap2UI5 ecosystem (abap2UI5, its addons, samples and abap-util) currently patches around in abaplint and the transpiler: downporting to 7.02, renaming, syntax checking, transpiling.',
    '',
    'Nothing here is a show stopper — every item has a workaround on the repository side. The goal is that one day all of it runs out of the box without the extra fixes. PRs come from our side, at whatever pace suits; this list is just for visibility.',
    '',
    '🔴 high: we patch around it today (wrong code, a missing renamer, a gate of our own) · 🟠 medium · ⚪ low. Unticked items with a link have a PR or issue open upstream; the rest are not filed yet. Ticked items are fixed upstream (the PR is merged or the issue closed as fixed) — they may not be in a release yet. Each line ends with the date the gap was found, and for a ticked one the date it was fixed.',
    '',
    'The list is generated from the backlog in abap2UI5/abap2UI5 (`backlog/items`, one file per item with the minimal example, the evidence and where the workaround lives) and updated here from time to time.',
    '',
    '| | not filed yet | filed (PR or issue) | done |',
    '|---|---|---|---|',
  ];
  for (const [key, title] of ISSUE_SECTIONS) {
    const list = tracked.filter((i) => issueGroup(i) === key);
    out.push(`| ${title} | ${count(list, 'open')} | ${count(list, 'filed')} | ${count(list, 'done')} |`);
  }
  out.push(`| **total** | **${count(tracked, 'open')}** | **${count(tracked, 'filed')}** | **${count(tracked, 'done')}** |`);
  for (const [key, title] of ISSUE_SECTIONS) {
    const section = tracked.filter((i) => issueGroup(i) === key);
    const done = section.filter((i) => i.meta.state === 'done')
      .map((i) => ({ i, title: unquote(i.meta.title).replace(/\s+/g, ' ') }))
      .sort((a, b) => b.i.meta.done.localeCompare(a.i.meta.done) || a.title.localeCompare(b.title, 'en'));
    const list = section.filter((i) => i.meta.state !== 'done')
      .map((i) => ({ i, title: unquote(i.meta.title).replace(/\s+/g, ' ') }))
      .sort((a, b) => PRIORITIES.indexOf(a.i.meta.priority) - PRIORITIES.indexOf(b.i.meta.priority)
        || filedFirst(a.i) - filedFirst(b.i)
        || a.title.localeCompare(b.title, 'en'));
    if (!list.length && !done.length) continue;
    out.push('', `### ${title} (${list.length}${done.length ? `, ${done.length} done` : ''})`, '');
    // the date the gap was found, and for a done item the date it was fixed
    const found = (i) => (i.meta.first_seen ? ` · found ${i.meta.first_seen}` : '');
    for (const { i, title: t } of list) {
      out.push(`- [ ] ${ISSUE_ICON[i.meta.priority] || '⚪'} ${t}${i.meta.state === 'filed' ? link(i.meta.filed) : ''}${found(i)}`);
    }
    for (const { i, title: t } of done) out.push(`- [x] ${t}${link(i.meta.filed)}${found(i)}, fixed ${i.meta.done}`);
  }
  const body = `${out.join('\n')}\n`;
  if (CHECK) {
    const current = fs.existsSync(ISSUE) ? fs.readFileSync(ISSUE, 'utf8') : '';
    if (current !== body) {
      console.error('backlog/ISSUE.md is stale — run `npm run backlog` and commit the result.');
      process.exit(1);
    }
  } else {
    fs.writeFileSync(ISSUE, body);
  }
}

console.log(
  `backlog: ${items.length} item(s), ${raw.length + (mined.candidates || []).length} raw candidate(s), `
  + `${refs.length} skill marker(s) — ${counts.join(' · ')}`
  + `${CHECK ? ' — pages current' : ' — pages written'}`,
);

/* Does the stock actually drain? A backlog nobody empties is a graveyard, and
 * the way you find out is not by reading it — it is by asking how old the
 * oldest thing in it is. Printed rather than gated: waiting is what a backlog
 * is for, and only a person can say whether a given wait is still reasonable. */
const byState = {};
for (const i of items) byState[i.meta.state] = (byState[i.meta.state] || 0) + 1;

console.log(`  ${[...STATES].map(([s, spec]) => `${spec.label.toLowerCase()}: ${byState[s] || 0}`).join(' · ')}`);

const stale = items
  .filter((i) => i.meta.state === 'open' && ageInDays(i.meta.first_seen) > STALE_DAYS)
  .sort((a, b) => ageInDays(b.meta.first_seen) - ageInDays(a.meta.first_seen));
if (stale.length) {
  console.log(`\n  ${stale.length} open item(s) older than ${STALE_DAYS} days — file it, or delete it:`);
  for (const i of stale) console.log(`    ${i.id}  ${ageInDays(i.meta.first_seen)} days  (${i.meta.upstream || TARGETS.find((x) => x.key === i.meta.target).upstream})`);
} else {
  const open = items.filter((i) => i.meta.state === 'open');
  const oldest = open.sort((a, b) => ageInDays(b.meta.first_seen) - ageInDays(a.meta.first_seen))[0];
  if (oldest) console.log(`  oldest open: ${oldest.id}, ${ageInDays(oldest.meta.first_seen)} days`);
}

/* `checked_upstream:` is required once (above), but the search it records goes
 * stale like any other. Re-checking is reported rather than gated, and
 * deliberately so: the requirement above already fires on a tree nobody
 * touched the day an item crosses UPSTREAM_CHECK_DAYS, and making the field
 * itself expire would re-arm that every month - a red pull request on a
 * calendar day, in a repository where the change under review has nothing to
 * do with the backlog. Printed here it stays visible without holding anyone's
 * work hostage, which is the same trade STALE_DAYS above makes. */
const unchecked = items
  .filter((i) => i.meta.state === 'open' && i.meta.checked_upstream
    && ageInDays(i.meta.checked_upstream) > UPSTREAM_CHECK_DAYS)
  .sort((a, b) => ageInDays(b.meta.checked_upstream) - ageInDays(a.meta.checked_upstream));
if (unchecked.length) {
  console.log(`\n  ${unchecked.length} open item(s) whose upstream search is older than ${UPSTREAM_CHECK_DAYS} days:`);
  for (const i of unchecked) {
    console.log(`    ${i.id}  checked ${ageInDays(i.meta.checked_upstream)} days ago  (${i.meta.upstream || TARGETS.find((x) => x.key === i.meta.target).upstream})`);
  }
}

/* A probe result that predates the item it measures is a number about code
 * that has since changed. Reported, not failed: the sibling checkouts are not
 * in CI, so re-running is a local act. */
const restale = items.filter((i) => probes[i.id] && probes[i.id].ran < i.meta.first_seen);
for (const i of restale) console.log(`  ${i.id}: probe ran ${probes[i.id].ran}, before the item — re-run \`npm run backlog:probe\``);
