#!/usr/bin/env node
/*
 * lib-ecosystem — WHICH repositories the organisation's rules apply to, and how
 * to read a file out of one.
 *
 * It lived inside `scripts-gate.mjs`, which was fine while one gate enumerated
 * the ecosystem. `toolchain-gate.mjs` is the second, and two hand-maintained
 * copies of this list is precisely the drift both gates exist to catch - the
 * `playground` entry took until 2026-08-28 to appear in the first one, and a
 * second list would have started a day behind.
 *
 * `read()` is the comparison order both gates use, and the reason is the one
 * `shared-file-gate.mjs` states: a repository's gates must not go red because
 * github.com is unreachable, and they must not claim to have verified
 * something they did not. So an unreachable repository is a NOTE and a pass,
 * and the caller reports how many it actually checked.
 */
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

export const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');

export /* Every repository in the ecosystem that carries a package.json, this one
 * included - it is subject to its own rule, and reading it from disk rather
 * than exempting it is one line cheaper than the exemption.
 *
 * A list rather than a discovery call: the organisation also holds generated
 * channel repositories (`frontend`) that have no package.json and no
 * contributor to type a command, and an API listing would pull those in and
 * then need an exclusion list anyway. */
const REPOS = [
  'abap2UI5',
  'samples',
  'samples-controls',
  'samples-stack',
  'app-template',
  'mcp-server',
  'vscode-extension',
  'linter',
  /* Two repositories are named `docs` - this organisation's and cap2UI5's -
   * and a workspace with the WRONG one checked out as ../docs made the
   * toolchain gate report findings about a repository it was not reading.
   * The identify check tells them apart before the checkout is trusted;
   * mcp-server's repo-dirs carries the same check for the same collision. */
  { org: 'abap2UI5', repo: 'docs', identify: { file: 'package.json', key: 'name', equals: 'abap2ui5-docs' } },
  /* Called web-abap2UI5 until 2026-11; it now publishes its own Pages and
   * the separate web-abap2UI5-build channel repository is archived. */
  'browser-demo',
  /* Added 2026-08-28. It was missing, and the omission is what the rule is
   * about: `playground` is a source repository with an AGENTS.md, a test
   * suite, its own `check.yml` and a contributor - and it had no `check`
   * script at all, which is precisely the state this gate exists to refuse.
   * Nothing found that, because nothing was looking. Renamed
   * browser-playground on 2026-11-17; the raw reads below take the name, and
   * a sibling checkout is looked for under it. */
  'browser-playground',

  /* The addons, which sit in a second organisation and were outside every
   * ecosystem gate until 2026-08-20 - which is how eleven repositories came to
   * disagree with CONVENTIONS on workflow naming, toolchain pins and these two
   * scripts at once, and how one of them shipped for ten days against a class
   * that exists nowhere. They are source repositories with contributors, so
   * the rule is theirs too. */
  { org: 'abap2UI5-addons', repo: 'legacy-popups' },
  { org: 'abap2UI5-addons', repo: 'legacy-se16n' },
  { org: 'abap2UI5-addons', repo: 'app-sql-console' },
  { org: 'abap2UI5-addons', repo: 'legacy-table-content-loader' },
  { org: 'abap2UI5-addons', repo: 'legacy-table-maintenance' },
  { org: 'abap2UI5-addons', repo: 'legacy-layout-management' },
  { org: 'abap2UI5-addons', repo: 'legacy-range-filter' },
  { org: 'abap2UI5-addons', repo: 'lock-manager' },
  { org: 'abap2UI5-addons', repo: 'custom-controls' },
  { org: 'abap2UI5-addons', repo: 'rap-runtime' },
  { org: 'abap2UI5-addons', repo: 'fork-abapToC' },
  /* Added 2026-10-03, the day it got the package.json the rule asks for
   * (abap2UI5-addons/config-management#6). Before that it had no package.json
   * at all, so listing it would have been a finding nobody could act on. */
  { org: 'abap2UI5-addons', repo: 'config-management' },
  /* Added 2026-10-10: two source repositories with a package.json that no
   * gate read. http-connector publishes from `standard`, not `main`, so its
   * entry names the branch the raw read takes. launchpad-kpi has no
   * package.json, the config-management case above. Renamed 2026-11:
   * http-connector -> connector-http, rfc-connector -> connector-rfc,
   * sql-console -> app-sql-console, admin-cockpit -> app-admin-cockpit and
   * the six legacy addons (popups, se16n, ...) -> legacy-<name>; the raw
   * reads take the current names. */
  { org: 'abap2UI5-addons', repo: 'connector-http', branch: 'standard' },
  { org: 'abap2UI5-addons', repo: 'connector-rfc' },
  /* Added 2026-10-11, once their main met the rule: abap-agent-runtime and
   * admin-cockpit got .nvmrc and a `test` script (abap-agent-runtime#9,
   * admin-cockpit#21), abap-cloud-gui got .nvmrc (abap-cloud-gui#13). */
  { org: 'abap2UI5-addons', repo: 'mcp-app-endpoint' },
  { org: 'abap2UI5-addons', repo: 'app-admin-cockpit' },
  { org: 'abap2UI5-addons', repo: 'abap-cloud-gui' },
].map((e) => (typeof e === 'string' ? { org: 'abap2UI5', repo: e } : e));

/* `branch` for a repository whose default branch is not `main`. */
const raw = ({ org, repo, branch = 'main' }, file) =>
  `https://raw.githubusercontent.com/${org}/${repo}/${branch}/${file}`;

/* One file from one repository, as { text, from } - or { missing: true } when
 * the repository was reached and the file is not in it, which is a finding, or
 * { note } when the repository could not be reached at all, which is not.
 *
 * `abap2UI5` is the checkout this runs in rather than a sibling of it. */
export async function read(entry, file) {
  const { repo } = entry;
  /* `read` is exported and generic, and both of its arguments reach a
   * filesystem path AND a URL. Today every caller passes an entry from REPOS
   * and a literal filename, so nothing can be hostile — but "the only callers
   * today are well behaved" is a property of the callers, not of this
   * function, and it is not the kind of property that survives the next one.
   *
   * So the function states its own contract: the entry has to BE one of the
   * repositories this module lists, and the file has to be a plain relative
   * name — no absolute path, no `..` climbing out of the checkout, no
   * backslash for a Windows caller to smuggle a separator through. */
  if (!REPOS.some((e) => e.org === entry.org && e.repo === repo)) {
    throw new Error(`read: ${entry.org}/${repo} is not a repository on the ecosystem list`);
  }
  if (typeof file !== 'string' || !file
      || path.isAbsolute(file)
      || file.includes('\\')
      || path.posix.normalize(file).startsWith('..')) {
    throw new Error(`read: ${JSON.stringify(file)} is not a plain relative file name`);
  }

  const local = repo === 'abap2UI5'
    ? path.join(ROOT, file)
    : path.join(ROOT, '..', repo, file);

  /* A sibling directory carrying the right NAME is not yet the right
   * REPOSITORY - `docs` exists in two organisations, and reading the wrong
   * checkout produces findings about a repository the gate never saw. An
   * entry may declare an identify check; a checkout that fails it is
   * ignored in favour of the published main. A checkout where the identify
   * file is absent or unreadable still counts - the check only ever rules
   * OUT, so an older checkout keeps resolving (mcp-server's repo-dirs
   * states the same rule for the same reason). */
  const checkoutDir = repo === 'abap2UI5' ? ROOT : path.join(ROOT, '..', repo);
  const identified = () => {
    if (!entry.identify) return true;
    try {
      const value = JSON.parse(
        fs.readFileSync(path.join(checkoutDir, entry.identify.file), 'utf8'),
      )?.[entry.identify.key];
      if (value === undefined) return true;
      return String(value).toLowerCase() === String(entry.identify.equals).toLowerCase();
    } catch {
      return true;
    }
  };

  if ((fs.existsSync(checkoutDir) && identified()) || repo === 'abap2UI5') {
    return fs.existsSync(local)
      ? { text: fs.readFileSync(local, 'utf8'), from: 'checkout' }
      : { missing: true, from: 'checkout' };
  }
  try {
    const res = await fetch(raw(entry, file), { signal: AbortSignal.timeout(15000) });
    if (res.status === 404) {
      /* A 404 from raw.githubusercontent.com is two different answers wearing
       * one status code: the file is not in the repository, or the REPOSITORY
       * is not readable — private, renamed, or gone. Reporting the second as
       * the first invents a finding against a repository nobody can even see,
       * and `abap2UI5-addons/lock-manager` is exactly that case: every path
       * probed on it 404s, while its siblings answer 200 for all of them.
       *
       * So ask a sentinel the repository must have if it is visible at all.
       * Only when THAT answers is a 404 on the wanted file a real absence. */
      return (await visible(entry))
        ? { missing: true, from: 'github' }
        : { note: 'repository not readable at raw.githubusercontent.com — private, renamed, or gone' };
    }
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return { text: await res.text(), from: 'github' };
  } catch (err) {
    return { note: err.message };
  }
}

/* Is the repository readable at all? Cached per repository — every caller that
 * gets a 404 asks, and without the cache a repository that is simply gone
 * would be probed once per file checked. */
const visibility = new Map();

async function visible(entry) {
  const key = `${entry.org}/${entry.repo}`;
  if (visibility.has(key)) return visibility.get(key);
  const answer = (async () => {
    /* Two sentinels, because a repository may legitimately lack either one;
     * only if NEITHER answers is the repository itself unreadable. */
    for (const sentinel of ['README.md', '.gitignore']) {
      try {
        const res = await fetch(raw(entry, sentinel), { signal: AbortSignal.timeout(15000) });
        if (res.ok) return true;
      } catch { /* a transport failure here is not evidence either way */ }
    }
    return false;
  })();
  visibility.set(key, answer);
  return answer;
}
