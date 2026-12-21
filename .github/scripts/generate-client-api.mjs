#!/usr/bin/env node
/*
 * generate-client-api — docs/agents/client-api.md and app-api.json, generated from the same signatures.
 *
 * `src/02/z2ui5_if_client.intf.abap` is the contract, and it documents itself
 * thoroughly: 1600 lines for 42 methods. That is the right place for the
 * reasoning and the wrong thing to read to answer "what is the parameter
 * called" - an agent that opens it for one signature pays for all of it, and
 * finds the obsolete methods standing between the current ones.
 *
 * So this writes the index: every method with its signature and the first
 * sentence of its documentation, the obsolete ones in a list of their own with
 * what replaces them, and the names of the constant structures. Nothing in it
 * is written by hand, so it cannot disagree with the interface - `--check`
 * (npm run check:client-api, part of the gates) fails when the committed file
 * is not what the interface produces today.
 *
 * The plugin generator carries the file into every skill copy as
 * `references/client-api.md`, next to the guide.
 *
 *   node .github/scripts/generate-client-api.mjs           (npm run client-api)
 *   node .github/scripts/generate-client-api.mjs --check   (npm run check:client-api)
 */
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const SOURCE = 'src/02/z2ui5_if_client.intf.abap';
const TARGET = 'docs/agents/client-api.md';
const CHECK = process.argv.includes('--check');

/* The constant structures an app names. Every `BEGIN OF cs_*` of the
 * interface is either listed here or fails the run - a new one is a decision
 * about this page, not something to drop silently. */
const CONSTANTS = new Map([
  ['cs_event', 'frontend actions for `follow_up_action( val = client->cs_event-… )` - the per-action `t_arg` is documented on `follow_up_action` in the interface'],
  ['cs_view', 'the view slots, for actions scoped to one of them'],
  ['cs_nav_mode', 'the modes of `cs_event-hash_routing`'],
  ['cs_transition', 'the page transitions `view_display( transition = … )` takes'],
  ['cs_device', 'the values the device facts take (system, browser, operating system, orientation)'],
]);

/* The first paragraph of an abapdoc block, cut at the sentence that ends
 * nearest to the limit: enough to say what the method is for. */
function summary(doc) {
  const para = [];
  for (const l of doc) {
    if (l === '' || l.startsWith('@parameter')) break;
    para.push(l);
  }
  const text = para.join(' ').replace(/\s+/g, ' ').replace(/&lt;/g, '<').replace(/&gt;/g, '>')
    .replace(/&amp;/g, '&').trim();
  if (text.length <= 320) return text;
  const cut = text.slice(0, 320);
  const end = Math.max(cut.lastIndexOf('. '), cut.lastIndexOf(': '));
  return end > 80 ? cut.slice(0, end + 1) : `${cut.replace(/\s+\S*$/, '')} …`;
}

function parseMethod(statement, source) {
  const name = /METHODS\s+(\w+)/i.exec(statement)[1];
  const params = [];
  let result = null;
  let preferred = null;
  let mode = null;
  for (const raw of statement.split('\n').slice(1)) {
    const l = raw.replace(/"[^`]*$/, '').trim().replace(/\.$/, '');
    if (!l) continue;
    if (/^(IMPORTING|EXPORTING|CHANGING|RETURNING|RAISING)\b/i.test(l)) {
      mode = l.split(/\s+/)[0].toUpperCase();
      const rest = l.slice(mode.length).trim();
      if (!rest) continue;
      take(rest);
      continue;
    }
    take(l);
  }
  function take(l) {
    if (mode === 'RAISING') return;
    const match = /^PREFERRED PARAMETER (\w+)$/i.exec(l);
    if (match) {
      preferred = match[1].toLowerCase();
      return;
    }
    const m = /^(VALUE\((\w+)\)|!?(\w+))\s+TYPE\s+(.+?)(?:\s+(OPTIONAL|DEFAULT\s+.+))?$/i.exec(l);
    if (!m) throw new Error(`${source}: cannot read the parameter line "${l}" of ${name}`);
    const p = { name: (m[2] || m[3]).toLowerCase(), type: m[4].trim(), extra: (m[5] || '').trim() };
    if (mode === 'RETURNING') result = p;
    else params.push({ ...p, mode, byValue: Boolean(m[2]) });
  }
  return { name, params, result, preferred, static: /^CLASS-METHODS/i.test(statement.trim()) };
}

function parsePublic(source) {
  const lines = fs.readFileSync(path.join(ROOT, source), 'utf8').split('\n');
  const methods = [];
  const structures = [];
  let doc = [];
  for (let i = 0; i < lines.length; i++) {
    const t = lines[i].trim();
    if (/^(PROTECTED|PRIVATE) SECTION\./i.test(t)) break;
    if (t.startsWith('"!')) {
      doc.push(t.slice(2).trim());
      continue;
    }
    const begin = /^BEGIN OF (cs_\w+),/i.exec(t);
    if (begin) {
      const name = begin[1].toLowerCase();
      const fields = [];
      const values = {};
      const prefix = [name];
      for (i += 1; !new RegExp(`END OF ${name}`, 'i').test(lines[i]); i++) {
        const line = lines[i].trim();
        if (!line || line.startsWith('"')) continue;
        const nested = /^BEGIN OF (\w+),/i.exec(line);
        if (nested) prefix.push(nested[1].toLowerCase());
        else if (/^END OF /i.test(line)) prefix.pop();
        else {
          const f = /^(\w+)\s+TYPE\s+string\s+VALUE\s+`([^`]*)`/i.exec(line);
          if (!f) throw new Error(`Unhandled constant in ${source}: ${line}`);
          fields.push(f[1].toLowerCase());
          values[[...prefix, f[1].toLowerCase()].join('-')] = f[2];
        }
      }
      structures.push({ name, fields, values });
      doc = [];
      continue;
    }
    if (/^(?:CLASS-)?METHODS\s+\w+/i.test(t)) {
      let statement = lines[i];
      while (!/\.\s*("[^`]*)?$/.test(lines[i])) statement += `\n${lines[++i]}`;
      methods.push({ ...parseMethod(statement, source), doc });
      doc = [];
      continue;
    }
    if (t && !t.startsWith('"')) doc = [];
  }
  return { methods, structures };
}

const { methods, structures } = parsePublic(SOURCE);

for (const s of structures) {
  if (!CONSTANTS.has(s.name)) {
    throw new Error(`${SOURCE} declares ${s.name}, which generate-client-api.mjs does not describe - add it to CONSTANTS`);
  }
}
for (const name of CONSTANTS.keys()) {
  if (!structures.some((s) => s.name === name)) {
    throw new Error(`generate-client-api.mjs describes ${name}, which ${SOURCE} no longer declares - drop the entry`);
  }
}

const isObsolete = (m) => /^obsolete\b/i.test(m.doc[0] || '');

function signature(m) {
  const ps = m.params.map((p) => {
    const tail = p.extra ? ` ${p.extra.replace(/\s+/g, ' ')}` : '';
    const lead = p.mode === 'IMPORTING' ? '' : `${p.mode} `;
    return `    ${lead}${p.name} TYPE ${p.type}${tail}`;
  });
  const head = ps.length ? `${m.name}(\n${ps.join('\n')} )` : `${m.name}( )`;
  return m.result ? `${head}\n    -> ${m.result.type}` : head;
}

const current = methods.filter((m) => !isObsolete(m));
const obsolete = methods.filter(isObsolete);

const out = [];
out.push('# The client API in brief — `z2ui5_if_client`');
out.push('');
out.push(`<!-- GENERATED by .github/scripts/generate-client-api.mjs from ${SOURCE}. Do not edit; run npm run client-api. -->`);
out.push('');
out.push(`Every method an app can call on the \`client\` it is handed in \`main( )\`: the
signature and what it is for. A parameter without \`OPTIONAL\` or \`DEFAULT\` is
mandatory; \`->\` is the returning type. The contract, with the reasoning and
the per-parameter documentation, is \`${SOURCE}\` in
[abap2UI5/abap2UI5](https://github.com/abap2UI5/abap2UI5/blob/main/${SOURCE}) —
read a method's block there when this page is not enough.`);
out.push('');
out.push(`## Methods (${current.length})`);
for (const m of current) {
  out.push('');
  out.push(`### \`${m.name}\``);
  out.push('');
  out.push('```abap');
  out.push(signature(m));
  out.push('```');
  const s = summary(m.doc);
  if (s) {
    out.push('');
    out.push(s);
  }
}
out.push('');
out.push(`## Obsolete (${obsolete.length}) — still compile, never write them in new code`);
out.push('');
for (const m of obsolete) out.push(`- \`${m.name}\` — ${summary(m.doc).replace(/^obsolete\s*-\s*/i, '')}`);
out.push('');
out.push('## Constants');
out.push('');
for (const s of structures) {
  out.push(`- **\`${s.name}\`** — ${CONSTANTS.get(s.name)}:`);
  out.push(`  ${s.fields.map((f) => `\`${f}\``).join(', ')}`);
}
out.push('');

// ABAP Doc continuations belong to the preceding parameter until the next annotation.
function parameterDocs(doc) {
  const descriptions = new Map();
  let key;
  for (const line of doc) {
    if (line.startsWith('@')) {
      const match = /^@parameter\s+!?(\w+)\s*\|\s*(.*)$/i.exec(line);
      key = match?.[1].toLowerCase();
      if (key) descriptions.set(key, match[2]);
    } else if (key && line) {
      descriptions.set(key, (descriptions.get(key) + ' ' + line).trim());
    }
  }
  return descriptions;
}

// Keep default expressions as ABAP literals (including backticks).
function describe(list) {
  return Object.fromEntries(list.map((m) => {
    const docs = parameterDocs(m.doc);
    return [m.name, {
      summary: summary(m.doc),
      static: m.static,
      obsolete: isObsolete(m),
      preferred: m.preferred,
      parameters: m.params.map(({ name, type, mode, byValue, extra }) => ({
        name, type, mode, byValue, description: docs.get(name), optional: Boolean(extra),
        default: /^DEFAULT\s+/i.test(extra) ? extra.replace(/^DEFAULT\s+/i, '') : null,
      })),
      returning: m.result && { name: m.result.name, type: m.result.type, description: docs.get(m.result.name) },
    }];
  }));
}

const api = {
  schema: 1,
  z2ui5_if_app: describe(parsePublic('src/02/z2ui5_if_app.intf.abap').methods),
  z2ui5_if_client: describe(methods),
  z2ui5_cl_ui5_view_builder: describe(parsePublic('src/02/z2ui5_cl_ui5_view_builder.clas.abap').methods),
  constants: Object.assign({}, ...structures.map((s) => s.values)),
};

for (const [target, text] of [
  [TARGET, out.join('\n')],
  ['docs/agents/app-api.json', JSON.stringify(api, null, 2) + '\n'],
]) {
  const file = path.join(ROOT, target);
  if (!CHECK) fs.writeFileSync(file, text);
  else if (!fs.existsSync(file) || fs.readFileSync(file, 'utf8') !== text) {
    console.error(`${target} is stale - run npm run client-api and commit the result`);
    process.exitCode = 1;
    continue;
  }
  console.log(`${target} ${CHECK ? 'matches' : 'written from'} src/02`);
}
