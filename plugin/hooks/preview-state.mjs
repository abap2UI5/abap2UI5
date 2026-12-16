#!/usr/bin/env node
/*
 * preview-state — which published previews the agent keeps current, and the
 * one sentence the PostToolUse hook says when an edit makes one stale.
 *
 * A preview is a self-contained static site of an app (the MCP server's
 * build_static with self_contained) published where the person sees it - a
 * Claude artifact. /abap2ui5:show registers it here after publishing:
 *
 *   node preview-state.mjs watch --project <folder> --out <site> --class <cls> [--url <published url>]
 *   node preview-state.mjs fresh --project <folder>    (republished: stale no more)
 *   node preview-state.mjs forget --project <folder>   (stop keeping it current)
 *   node preview-state.mjs list
 *
 * WHY the hook only TELLS and does not rebuild: publishing is an agent tool,
 * no hook can do it, so the agent acts either way. A rebuild in the hook
 * would also run a second build beside the agent's own MCP server, both
 * transpiling into the same workspace, on every edit - including the edits
 * in the middle of a change, when the class does not even compile. So an
 * edit inside a watched project marks it stale and says so ONCE; the agent
 * rebuilds when its change is done (a rebuild is seconds: the server keeps
 * the site's UI5 between builds) and republishes only the files the
 * answer's `changes` names.
 *
 * WHY it costs nothing where there is no preview: the lint hook calls
 * previewNotice() in its own process, and without a state file that is one
 * failed stat. The state file is per user in the temp folder - a preview
 * lives as long as the session that published it, and nothing is written
 * into the project.
 *
 * Node 22, no dependencies. Tested by .github/scripts/plugin-hook.test.mjs.
 */
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const SELF = fileURLToPath(import.meta.url);

/** The state file: { previews: [{ project, out, startClass, url, stale, since }] }. */
export function stateFile(env = process.env) {
  if (env.ABAP2UI5_PREVIEW_STATE) return env.ABAP2UI5_PREVIEW_STATE;
  let user = 'user';
  try {
    user = os.userInfo().username.replace(/[^A-Za-z0-9_-]/g, '') || user;
  } catch {
    // no user name: one file for the machine's temp folder
  }
  return path.join(os.tmpdir(), `abap2ui5-preview-${user}.json`);
}

function readState(file) {
  try {
    const state = JSON.parse(fs.readFileSync(file, 'utf8'));
    return Array.isArray(state.previews) ? state : { previews: [] };
  } catch {
    return null;
  }
}

function writeState(file, state) {
  const tmp = `${file}.${process.pid}`;
  fs.writeFileSync(tmp, `${JSON.stringify(state, null, 2)}\n`);
  fs.renameSync(tmp, file);
}

const inside = (file, dir) => file === dir || file.startsWith(dir.endsWith(path.sep) ? dir : dir + path.sep);

/**
 * The notice for an edit of `file`, or null: the first watched preview whose
 * project holds the file and that is not stale yet - marked stale here, so
 * the next edit says nothing until it is fresh again.
 */
export function previewNotice(file, env = process.env) {
  const at = stateFile(env);
  const state = readState(at);
  if (!state) return null;
  const hit = state.previews.find((p) => p && typeof p.project === 'string' && inside(path.resolve(file), p.project));
  if (!hit || hit.stale) return null;
  hit.stale = true;
  hit.staleSince = new Date().toISOString();
  try {
    writeState(at, state);
  } catch {
    return null; // a notice that cannot be remembered would repeat on every edit
  }
  const q = (s) => JSON.stringify(String(s));
  const where = hit.url ? `published at ${hit.url}` : 'published';
  return [
    `abap2UI5 preview: ${hit.startClass || 'the app'} is ${where}, built from ${hit.project} - this edit made it stale.`,
    'When the change is done (not after every edit), keep it current:',
    `  1. build_static { "path": ${q(hit.project)}, "class_name": ${q(hit.startClass || '')}, "out": ${q(hit.out)}, "self_contained": true }`,
    `  2. republish only the files its \`changes\` lists (changed and added; a removed one as null) to ${hit.url || 'the published page'}`
      + ' - an answer without `changes` (an older server): the whole folder, its dot files left out;',
    `  3. node ${q(SELF)} fresh --project ${q(hit.project)}`,
    'Said once until then. If the person no longer wants the preview kept current:'
      + ` node ${q(SELF)} forget --project ${q(hit.project)}`,
  ].join('\n');
}

function args(argv) {
  const out = {};
  for (let i = 0; i < argv.length; i++) {
    if (argv[i].startsWith('--')) out[argv[i].slice(2)] = argv[i + 1];
  }
  return out;
}

function cli(argv) {
  const [cmd, ...rest] = argv;
  const a = args(rest);
  const at = stateFile();
  const state = readState(at) || { previews: [] };
  const project = a.project ? path.resolve(a.project) : null;
  const others = state.previews.filter((p) => p.project !== project);
  if (cmd === 'list') {
    process.stdout.write(`${JSON.stringify(state, null, 2)}\n`);
    return 0;
  }
  if (!project) {
    process.stderr.write('usage: preview-state.mjs watch|fresh|forget --project <folder> [--out <site>] [--class <cls>] [--url <url>]\n');
    return 1;
  }
  if (cmd === 'watch') {
    if (!a.out) {
      process.stderr.write('watch needs --out <site folder>, the out of build_static\n');
      return 1;
    }
    others.push({ project, out: path.resolve(a.out), startClass: a.class || null, url: a.url || null, stale: false, since: new Date().toISOString() });
    writeState(at, { previews: others });
    process.stdout.write(`watching ${project}: an edit of a class there says once that ${a.url || 'the preview'} is stale\n`);
    return 0;
  }
  const hit = state.previews.find((p) => p.project === project);
  if (cmd === 'fresh') {
    if (!hit) {
      process.stderr.write(`no preview of ${project} is watched\n`);
      return 1;
    }
    hit.stale = false;
    delete hit.staleSince;
    writeState(at, state);
    process.stdout.write(`${project}: current again\n`);
    return 0;
  }
  if (cmd === 'forget') {
    writeState(at, { previews: others });
    process.stdout.write(`${project}: no longer watched\n`);
    return 0;
  }
  process.stderr.write(`unknown command ${cmd || '(none)'} - watch, fresh, forget or list\n`);
  return 1;
}

let isMain = false;
try {
  isMain = Boolean(process.argv[1]) && fs.realpathSync(path.resolve(process.argv[1])) === fs.realpathSync(SELF);
} catch {
  // not run as a program
}
if (isMain) process.exit(cli(process.argv.slice(2)));
