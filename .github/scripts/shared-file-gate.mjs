#!/usr/bin/env node
/*
 * shared-file-gate — a file that lives in more than one repository has ONE
 * source, and it is here.
 *
 * `.claude/skills/view-chain-layout/SKILL.md` exists in four repositories,
 * byte-identical, and nothing checks it. That is the same setup
 * `samples-controls/scripts/check-rule-block.mjs` was written for, and its
 * description of the failure is exact: copies drift "not with a bang but with
 * somebody switching one rule off to get a pull request through and never
 * coming back". Then the shared thing is a claim nobody can falsify.
 *
 * The rule block at least has a checker. The skill has none, and it is the
 * file that tells four repositories how to lay out a builder chain — the rules
 * the linter's `chain-house-layout` then enforces. Four copies of that
 * quietly disagreeing is four repositories formatting differently while each
 * one's CI stays green.
 *
 * So abap2UI5 declares itself the SOURCE. Not because the framework owns app
 * formatting — it does not — but because a shared file needs one owner, this
 * is the repository every other one already depends on, and the alternative
 * (peer-to-peer comparison) has no answer to "which of you is right".
 *
 * The consumers need no change: they keep their copy, and this gate is what
 * notices when one of them stops matching. A repository that wants to check
 * from its own side can run the same comparison against the raw URL below.
 *
 * Comparison, in order:
 *   a sibling CHECKOUT next to this one   (offline, and what a local run sees)
 *   raw.githubusercontent.com/<repo>/main (CI, and what is actually published)
 *
 * When neither is reachable the run SAYS SO and passes. A repository's own
 * gates must not go red because github.com is unreachable, and they must not
 * claim to have verified something they did not — the rule this borrows,
 * along with the shape, from check-rule-block.
 *
 *   node .github/scripts/shared-file-gate.mjs     (npm run check:shared)
 */
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';
/* The guide's declared deviations, and the reader that cuts the mirrored half
 * out of it. In `.github/shared/` rather than in this file because app-template
 * now GENERATES its copy from the same two functions — see the entry for
 * `app-guide-deviations.mjs` below. */
import {
  applyGuideDeviations, guideBody, renderEssentials, essentialsBlock, TEMPLATE_GUIDE_FILE,
} from '../shared/app-guide-deviations.mjs';
import { read as ecoRead, REPOS } from './lib-ecosystem.mjs';
import { parseJsonc } from '../shared/rename.mjs';
import { pinActions } from '../shared/update-deps.mjs';

/* A consumer is named `repo` (an abap2UI5 repository, how every entry was
 * written before the addons became consumers) or `owner/repo` - the
 * abap2UI5-addons repositories carry the shared build scripts too. */
const consumerRef = (id) => {
  const [org, repo] = id.includes('/') ? id.split('/') : ['abap2UI5', id];
  return { org, repo, id: `${org}/${repo}` };
};
const sameRepo = (a, b) => a.org.toLowerCase() === b.org.toLowerCase()
  && a.repo.toLowerCase() === b.repo.toLowerCase();
const repoEntry = (id) => REPOS.find((e) => sameRepo(e, consumerRef(id)));

/* The branch a consumer OFF the ecosystem list publishes from, where it is not
 * `main` (an entry ON the list names its own). */
const OFF_LIST_BRANCH = {
  'abap2UI5-addons/launchpad-kpi': 'standard',
};

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');

/* Every file this repository is the source of, and who carries a copy.
 *
 * Deliberately a list rather than a directory convention: a file becoming
 * shared across repositories is a decision, and it should cost one line here
 * so that it is made rather than drifted into.
 *
 * Also a decision, made 2026-08-30 and recorded so it is not re-litigated
 * file by file: the sample repositories' GENERATORS stay per-repository and
 * are deliberately NOT on this list. generate-catalogue.mjs,
 * generate-samples-md.mjs, generate-screenshots.mjs, check-keywords.mjs and
 * scripts/lib/scan-samples.mjs look triplicated but are different programs
 * sharing an idea - measured when this was written, each pair differs in
 * more lines than the shorter file has (catalogue 227 diff lines over
 * 119/127-line files, scan-samples 388 over 239/171), because each reads a
 * different repository structure: a class-comment scan in samples, the
 * meta/ sidecars in samples-controls, packages.json in samples-stack.
 * One shared script would be three disjoint code paths in a trench coat.
 * What the three genuinely share is their OUTPUT shape, and that is what is
 * gated instead: check-catalogue-contract.mjs below pins the published
 * catalogue.json contract each generator must keep emitting.
 */
/* How the app rule set is read on both sides - the entries for
 * `.github/abaplint/app-rules.json` below compare with these. */
function appRulesSection(text, side) {
  const rules = parseJsonc(text)?.rules;
  if (!rules) throw new Error(`${side}: no \`rules\` block`);
  const out = {};
  // each repository names its own object prefixes
  for (const k of Object.keys(rules).sort()) if (k !== 'object_naming') out[k] = rules[k];
  return out;
}
const appRulesMine = (text) => parseJsonc(text).rules;

/* A shared WORKFLOW is compared without its action pins. `uses: owner/repo@<sha>
 * # vX.Y.Z` is not part of what is shared: every repository's own monthly
 * update moves the pins of its own `.github/` (update-deps.mjs --actions), each
 * on its own day, and the copies are `sync: false` - no pull carries a workflow.
 * So the first repository to run its update made this gate red for everybody
 * until the last one had followed (samples-stack at create-pull-request v8.1.5,
 * the source here at v8.1.4, 2026-12), and a gate that is red for a month for
 * a reason nobody can act on is a gate nobody reads.
 *
 * pinActions( ) itself writes the comparison form, so what is ignored is
 * exactly what the update moves and nothing else: the ACTION a step uses, its
 * inputs and everything around it are still compared, and a `uses:` without a
 * full SHA and a tag - which the update does not touch - is compared as it is. */
const ANY_PIN = { tag: 'v999999', sha: '0'.repeat(40) };
const withoutActionPins = (text) => pinActions(text, () => ANY_PIN).text;

const SHARED = [
  {
    file: '.claude/skills/view-chain-layout/SKILL.md',
    consumers: ['samples', 'samples-controls', 'samples-stack'],
    why: 'the builder-chain layout rules the linter\'s chain-house-layout enforces —'
      + ' four repositories format ABAP by this file',
  },
  {
    /* Not a whole file: the consumers keep their own `abaplint.jsonc` with
     * their own `object_naming`, and share the 244 rules around it. So the
     * comparison is on a SECTION, extracted and parsed from both sides.
     *
     * The source here is not a config this repository uses — abap2UI5's own
     * abaplint.jsonc governs FRAMEWORK code and is legitimately different.
     * It sits here because this is where "how to write an abap2UI5 app" lives:
     * the build-an-app and view-chain-layout skills, docs/agents/building-apps.md,
     * abap-check and ui5-check. The app rule set is one more of those.
     *
     * What that costs, stated once: an app author outside these three
     * repositories cannot `npm install` it, which they could if it shipped
     * with @abap2ui5/linter. Publishing it from there later is compatible with
     * this — the source would move, the gate would not.
     */
    file: '.github/abaplint/app-rules.json',
    consumers: ['samples', 'samples-controls', 'samples-stack'],
    consumerFile: 'abaplint.jsonc',
    why: 'the abaplint rule set every abap2UI5 APP repository is judged by —'
      + ' 244 rules, the same settings in all three',
    /* Compared as PARSED SETTINGS, not as text and not as a list of names.
     * The checker this replaces compared rule NAMES only, so `"rule": true`
     * and `"rule": false` looked identical to it — and switching a rule off is
     * precisely the drift its own header warned about. */
    section: appRulesSection,
    mine: appRulesMine,
  },
  {
    /* The same rule set, a fourth copy outside the app repositories:
     * abap2UI5/protocol lints the ABAP conformance apps (conformance/apps/abap)
     * with it, and its config says so in its header - "copied unchanged -
     * except object_naming". Its own entry because the copy sits in another
     * file there (the repository's root config is not an ABAP one), compared
     * the same way, as parsed settings minus object_naming. */
    file: '.github/abaplint/app-rules.json',
    consumers: ['protocol'],
    consumerFile: 'conformance/apps/abaplint.jsonc',
    why: 'the shared app rule set, copied into the abaplint config of'
      + " abap2UI5/protocol's ABAP conformance apps",
    section: appRulesSection,
    mine: appRulesMine,
  },
  {
    /* The app-building guide, mirrored into app-template so a new project
     * needs no framework checkout to brief an agent - as ONE file there, a
     * reference of its build-an-app skill (TEMPLATE_GUIDE_FILE), since
     * 2026-11; until then it was the lower half of the template's AGENTS.md,
     * 65 KB every agent read before its first line. It had drifted
     * both ways within a fortnight — the dispatcher branches in the wrong
     * order there, a corpus count and a claim about samples' baseline stale
     * here — because the file SAYS it is a mirror and nothing checked it.
     *
     * Not a byte comparison, and it cannot be one: the mirrored text names
     * `npm run fmt:chains` and the framework's `abaplint.jsonc` formatting rules,
     * which exist in THIS repository and not in a project made from the
     * template. A consumer that must rewrite three sentences to stay true
     * cannot also be byte-equal.
     *
     * So the deviations are declared, applied to this side, and only what is
     * left over is compared. Declaring one is deliberately a diff in
     * `.github/shared/app-guide-deviations.mjs`: it says "this sentence is
     * repository-specific", which is a decision about the guide, not about the
     * copy.
     *
     * The mirror is no longer maintained by hand on the other side.
     * app-template GENERATES it with `node scripts/generate-agents.mjs`, from
     * this guide and from that same deviation list, and its `--check` fails
     * on drift — so the copy is produced rather than transcribed, and this
     * gate is the second opinion rather than the only one.
     */
    file: 'docs/agents/building-apps.md',
    consumers: ['app-template'],
    consumerFile: TEMPLATE_GUIDE_FILE,
    why: 'the app-building guide every new project briefs its agent with —'
      + ' mirrored so the template needs no framework checkout',
    section: (text) => guideBody(text),
    mine: (text) => applyGuideDeviations(guideBody(text)),
  },
  {
    /* What the template's AGENTS.md carries of the guide instead of the whole
     * of it: the passages marked `<!-- essentials:<id> -->` here, cut out and
     * laid out by `renderEssentials` (in the shared file below, so the
     * template's generator and this gate run the same code), with the table
     * of sections after them. Compared with the block between the
     * guide-essentials markers of that AGENTS.md; everything around the block
     * is the template's own and is not read.
     *
     * A marker removed from the guide, or a new one the layout does not
     * place, is a finding on THIS side before anything is compared.
     */
    file: 'docs/agents/building-apps.md',
    consumers: ['app-template'],
    consumerFile: 'AGENTS.md',
    why: 'the essentials of the guide in the template\'s AGENTS.md — the marked'
      + ' passages, extracted rather than retold',
    section: (text) => essentialsBlock(text),
    mine: (text) => renderEssentials(applyGuideDeviations(guideBody(text))),
  },
  {
    /* The deviation list itself, and the two functions that execute it.
     *
     * It has to be shared because it has two executors in two repositories:
     * this gate applies it to compare, and app-template's
     * `scripts/generate-agents.mjs` applies it to WRITE. Two transcriptions of
     * the same three substitutions would move the drift one level down, into
     * the least visible place there is — a generator and a gate that disagree
     * produce a file that fails a check nobody can fix from either side alone.
     *
     * Whole file, no deviations of its own: it is a declaration plus two pure
     * functions and names no path that differs between the two repositories.
     */
    file: '.github/shared/app-guide-deviations.mjs',
    consumers: ['app-template'],
    consumerFile: 'scripts/app-guide-deviations.mjs',
    why: 'the declared deviations of the guide above — applied by this gate to'
      + " compare, and by app-template's generator to write",
  },
  {
    /* The metadata convention — what belongs on the class (`DESCRIPT`,
     * `@summary`, `@keywords`) and what belongs in a `meta/` sidecar. It says
     * so itself, in its first line: "Shared across abap2UI5/samples,
     * abap2UI5/samples-controls and abap2UI5/samples-stack. Decided once, so
     * nobody has to decide it again per repository."
     *
     * Which was true of the text and not of the arrangement: three copies,
     * pasted, none of them the source. A convention that lives in three
     * unowned copies is decided once and then re-decided every time one of
     * them is edited, which is the case the whole gate exists for.
     *
     * The source is here rather than in one of the three for the same reason
     * `app-rules.json` is: picking one consumer as the owner makes the other
     * two guess whose copy is right.
     *
     * Compared section for section, from the `## Metadata` heading down to the
     * next `##`, so each repository keeps its own AGENTS.md around it. A
     * consumer may ADD a `###` subsection of its own — samples-controls
     * documents its `@keywords` / `@summary` generators there — which is
     * declared below and dropped before comparing. An addition is a decision,
     * a reword of a shared subsection is drift; the split is what makes them
     * distinguishable.
     */
    /* The checker for the rule set two entries up. The rule set had one owner
     * and the program reading it had three unowned copies — which is the
     * arrangement `check-app-rules` was itself written to replace, one
     * directory over: it says so in its own header, about the peer comparison
     * it took the place of.
     *
     * A copy of a CHECKER drifting is worse than a copy of a document doing
     * it, because a checker that has quietly stopped checking still prints
     * that it passed. Nothing here would have noticed the three going
     * different ways.
     *
     * Whole file, no deviations: the script resolves everything it needs from
     * its own location, so the three copies have nothing repository-specific
     * left to say. The framework does not run it — it is the source of the
     * rule set, not a consumer of it — which is the same trade
     * `app-rules.json` and `agents-metadata.md` already make.
     */
    file: '.github/shared/check-app-rules.mjs',
    consumers: ['samples', 'samples-controls', 'samples-stack'],
    consumerFile: 'scripts/check-app-rules.mjs',
    why: 'the checker that holds each app repository to the shared abaplint'
      + ' rule set — three copies of it, none of them the source',
  },
  {
    /* The cross-repository name check. `prose-name-gate.mjs` here is NOT this
     * program and is not a candidate to be merged with it: that one reads one
     * repository's tree and puts every foreign name on an allowlist, and this
     * one exists precisely because the names that go stale are the foreign
     * ones — it resolves them against the owning repository's catalogue
     * instead of exempting them. Two jobs, two programs, and only the second
     * is shared.
     *
     * Whole file. `scripts/prose-absent.json` beside it is deliberately NOT
     * shared and is not listed here: it is each repository's own allowlist of
     * names it means to write in the past tense, and unifying it would be the
     * opposite of the point. The script says so where it reads the file.
     */
    file: '.github/shared/check-prose-names.mjs',
    consumers: ['samples', 'samples-controls', 'samples-stack'],
    consumerFile: 'scripts/check-prose-names.mjs',
    why: 'the check that a class named in one repository\'s prose still exists'
      + ' in the repository that owns it',
  },
  {
    /* The workflow that pulls this whole list. It is shared like everything
     * else, and therefore syncs itself - which is the right way round: the
     * decision about how copies travel is the source repository's too. The
     * obvious objection, that a broken sync workflow cannot fix itself, is
     * true and is what `check:shared` is for; it reports the copy either way.
     */
    file: '.github/shared/sync-shared.yaml',
    /* protocol, abap2UI5-local, abap2UI5-ext and app-template since
     * 2026-11-27, when they became consumers of the rename script below and
     * had no pull of their own (no bump-deps.yaml; app-template's
     * sync-mirrors.yml regenerates, it does not copy). The addons pull in
     * their monthly pull request instead (rap-runtime's addon-bump-deps.yaml),
     * and so do samples-controls and headless-frontend (their own
     * bump-deps.yaml) - sync-shared stands down where bump-deps.yaml is. */
    consumers: ['samples', 'samples-controls', 'samples-stack',
      'protocol', 'abap2UI5-local', 'abap2UI5-ext', 'app-template'],
    consumerFile: '.github/workflows/sync-shared.yaml',
    sync: false,
    section: withoutActionPins,
    mine: withoutActionPins,
    why: 'the workflow each consumer runs to pull its copies from here — and the'
      + ' one file the pull it opens could never carry, being a workflow itself',
  },
  /* The two build scripts every repository with a namespace rename or a
   * monthly dependency update carries - 22 copies of rename.mjs and 22 of
   * update-deps.mjs on 2026-11-27 (26 of rename.mjs from 2026-12-12: four
   * addons had kept a copy from before the pins, unlisted), in both organisations, "the same file in
   * every repository" by their own headers and owned by none of them. The
   * copies had already split three ways (a comment word here, an older
   * subset in abap2UI5-ext) when a bug showed in all of them at once: from
   * @abaplint/cli 2.120.122 on the rename found no renamed src/ - fixed once
   * here, it would have needed twenty-two hand copies.
   *
   * Whole files, no deviations: both resolve the repository from their own
   * location, and the paths they sit at (.github/scripts/ or scripts/) stay
   * what each repository has, so nothing that calls them changes. This
   * repository runs update-deps.mjs from here (bump-deps.yaml) and does not
   * run rename.mjs (its own rename is rename-run.mjs, over rename.jsonc);
   * shared-scripts.test.mjs tests both.
   *
   * The addons pull them in their monthly pull request
   * (abap2UI5-addons/rap-runtime, addon-bump-deps.yaml: `--manifest
   * $GITHUB_REPOSITORY`), so they are named owner/repo here.
   *
   * The six legacy-* addons left both lists on 2026-12-12, with their canary
   * (.github/ecosystem.json): ui-toolkit and app-basis-tools succeed them,
   * four moved out of abap2UI5-addons that day, and their copies were no
   * longer pulled. */
  {
    file: '.github/shared/rename.mjs',
    consumers: [
      'samples-controls', 'abap2UI5-local', 'app-template', 'headless-frontend', 'abap2UI5-ext',
      'abap2UI5-addons/mcp-app-endpoint', 'abap2UI5-addons/abap-cloud-gui',
      'abap2UI5-addons/app-admin-cockpit', 'abap2UI5-addons/custom-controls',
      'abap2UI5-addons/customer-frontend-extension', 'abap2UI5-addons/embed-excel',
      'abap2UI5-addons/connector-http', 'abap2UI5-addons/lock-manager',
      'abap2UI5-addons/app-basis-tools', 'abap2UI5-addons/app-sql-console',
      'abap2UI5-addons/embed-teams', 'abap2UI5-addons/ui-toolkit',
      // byte-identical copies since their rename went in on 2026-12-14
      'abap2UI5-addons/config-management', 'abap2UI5-addons/connector-rfc',
      'abap2UI5-addons/launchpad-kpi', 'abap2UI5-addons/rap-runtime',
    ],
    consumerFile: '.github/scripts/rename.mjs',
    why: 'the namespace rename of every addon and corpus - abaplint --rename with the'
      + ' dependencies renamed along, the name lengths and literals checked',
  },
  {
    /* The repositories that keep every script in scripts/. */
    file: '.github/shared/rename.mjs',
    consumers: ['samples', 'samples-stack', 'protocol'],
    consumerFile: 'scripts/rename.mjs',
    why: 'the same rename script, where the repository keeps its scripts in scripts/',
  },
  {
    file: '.github/shared/update-deps.mjs',
    consumers: [
      'samples', 'samples-controls', 'headless-frontend',
      'abap2UI5-addons/mcp-app-endpoint', 'abap2UI5-addons/abap-cloud-gui',
      'abap2UI5-addons/abap2UI5-addons.github.io', 'abap2UI5-addons/app-admin-cockpit',
      'abap2UI5-addons/config-management', 'abap2UI5-addons/custom-controls',
      'abap2UI5-addons/customer-frontend-extension', 'abap2UI5-addons/embed-excel',
      'abap2UI5-addons/connector-http', 'abap2UI5-addons/launchpad-kpi',
      'abap2UI5-addons/lock-manager', 'abap2UI5-addons/rap-runtime',
      'abap2UI5-addons/connector-rfc', 'abap2UI5-addons/app-sql-console',
      // byte-identical copies that were on no list until 2026-12-12
      'abap2UI5-addons/app-basis-tools', 'abap2UI5-addons/ui-toolkit', 'abap2UI5-addons/embed-teams',
    ],
    consumerFile: '.github/scripts/update-deps.mjs',
    why: 'the monthly dependency update (npm, pinned actions) every bump-deps workflow runs',
  },
  /* The workflows that RUN the shared scripts.
   *
   * `check-app-rules.mjs` and `check-framework-pin.mjs` are both gated above,
   * and the workflow files that invoke them were not — byte-identical in three
   * repositories, three copies, nothing comparing them. So the script could not
   * drift and its trigger, its permissions and its job name could, which is the
   * same gap seen from the other side: a consumer that quietly stops running a
   * shared check still passes every gate that check exists to feed.
   *
   * Measured 2026-08-28: all three sets were still identical, so this pins
   * agreement that already held rather than declaring a new one.
   *
   * `check-family-nav` was a third pair here and is gone (2026-09-04), with
   * its two source files. The three sibling GitHub Pages sites it policed were
   * retired on 2026-09-03 in favour of the one playground page: the checker
   * guarded a nav block that told a reader of one page that the other two
   * existed, and one page needs none of it. All three consumers deleted their
   * copy in that change; this manifest kept declaring them, which is what the
   * gate reported for a day - six findings that were the gate working, and a
   * retirement finished on one side only. Do not re-add it without the pages. */
  {
    file: '.github/shared/check-app-rules.yaml',
    consumers: ['samples', 'samples-controls', 'samples-stack'],
    consumerFile: '.github/workflows/check-app-rules.yaml',
    sync: false,
    section: withoutActionPins,
    mine: withoutActionPins,
    why: 'the workflow that runs the shared app-rules checker',
  },
  {
    /* Two consumers, not three: samples-controls pins differently and runs
     * `check-pins.yaml` instead, which is its own file and not this one. */
    file: '.github/shared/check-framework-pin.yaml',
    consumers: ['samples', 'samples-stack'],
    consumerFile: '.github/workflows/check-framework-pin.yaml',
    sync: false,
    section: withoutActionPins,
    mine: withoutActionPins,
    why: 'the workflow that runs the shared framework-pin checker',
  },
  {
    /* Only the two HAND-MAINTAINED sample repositories. samples-controls has a
     * check-pins of its own and a different policy: it pins the framework by
     * commit SHA in A2UI5_PIN, which abaplint cannot consume — `"branch"` feeds
     * `git clone --branch` and takes a branch or a tag, never a SHA. So the two
     * gates are not copies of each other and must not be listed as such. */
    file: '.github/shared/check-framework-pin.mjs',
    consumers: ['samples', 'samples-stack'],
    consumerFile: 'scripts/check-framework-pin.mjs',
    why: 'the check that the abaplint configs pin abap2UI5 to a RELEASE rather'
      + ' than resolving whatever is on main',
  },
  {
    /* The contract on the root `catalogue.json` each sample repository
     * publishes. The three shapes deliberately differ (`repo` vs
     * `repository`, `file` vs `path`, keywords as array vs string) and at
     * least three consumers outside those repositories parse all three from
     * GitHub main - mcp-server's examples.mjs, the vscode-extension's
     * catalogue.ts, the playground's examples browser. Each repository's own
     * `generate-catalogue.mjs --check` proves the file matches the TREE;
     * this checker proves it still matches what the consumers parse, and
     * pins the divergences so nobody unifies one side of them in passing.
     *
     * Whole file, no deviations: it identifies the repository from the
     * catalogue itself. The framework does not publish a catalogue and does
     * not run it - it is the source, the same trade check-app-rules makes. */
    file: '.github/shared/check-catalogue-contract.mjs',
    consumers: ['samples', 'samples-controls', 'samples-stack'],
    consumerFile: 'scripts/check-catalogue-contract.mjs',
    why: 'the shape contract on the three published catalogue.json files —'
      + ' what mcp-server, the vscode-extension and the playground parse',
  },
  {
    file: '.github/shared/agents-metadata.md',
    consumers: ['samples', 'samples-controls', 'samples-stack'],
    consumerFile: 'AGENTS.md',
    why: 'the metadata convention the three app repositories are written by —'
      + ' what goes on the class, what goes in the `meta/` sidecar',
    section: (text, side) => dropSubsections(metadataBlock(text), METADATA_EXTENSIONS[side] ?? [], side),
    mine: (text) => metadataBlock(text),
  },
];


/* Answered from the list alone, before any read: this block sat INSIDE the
 * app-rules section( ) callback above, so the manifest was printed only after
 * the SKILL.md reads and a successful consumer abaplint.jsonc fetch - offline
 * the ordinary gate report went to stdout with exit 0, and the consumers'
 * sync-shared.yaml parsed it as file paths (2026-09-05). */
/* --manifest <consumer>: the whole-file entries that consumer carries, as
 * `sourcePath<TAB>consumerPath` lines.
 *
 * This gate NOTICES drift; it has never been able to end it, because the fix
 * lives in another repository and somebody has to go and make it. So the
 * consumers pull instead: each one has a workflow that reads this manifest,
 * fetches the named sources and opens a pull request against itself when a
 * copy has moved. No cross-repository credentials anywhere — a repository
 * updating its own file with its own token is the same shape as every other
 * bump workflow in this organisation.
 *
 * Only entries compared as WHOLE FILES are listed. An entry with a `section`
 * extractor shares a part of a file the consumer also owns the rest of — the
 * app rule block inside its own abaplint.jsonc, a section of its own
 * AGENTS.md — and copying the source over it would destroy what it owns.
 * Those stay a gate-and-fix-by-hand affair, which is the honest answer for
 * them.
 *
 * So is anything landing in the consumer's `.github/workflows/`, marked
 * `sync: false`. `GITHUB_TOKEN` cannot be granted the `workflows` permission —
 * this organisation already writes that down, in the linter's release
 * workflow — so a pull request that touches a workflow file is REFUSED at the
 * push, and the sync job fails on a message about permissions rather than
 * about the file. Leaving those entries in would have turned the first real
 * edit to a shared workflow into a red weekly job in three repositories at
 * once. They are still gated: drift is reported, and a human carries it.
 */
/* The consumer is asked for as `owner/repo` ($GITHUB_REPOSITORY, what
 * rap-runtime's addon-bump-deps.yaml passes) or as the bare name of an abap2UI5
 * repository (the name without its owner, what sync-shared.yaml passes). */
const manifestArg = process.argv.indexOf('--manifest');
if (manifestArg !== -1) {
  const who = process.argv[manifestArg + 1];
  if (!who) {
    console.error('--manifest wants a consumer name, e.g. --manifest samples or --manifest abap2UI5-addons/ui-toolkit');
    process.exit(2);
  }
  const rows = SHARED
    .filter((e) => !e.section && e.sync !== false
      && e.consumers.some((c) => sameRepo(consumerRef(c), consumerRef(who))))
    .map((e) => `${e.file}\t${e.consumerFile ?? e.file}`);
  console.log(rows.join('\n'));
  process.exit(0);
}

/* Files this repository owns that a downstream repository does not COPY but
 * READS, straight out of a clone of this one.
 *
 * Not part of SHARED above, because nothing is compared: there is no second
 * copy to differ from. What can still break the consumer is this repository
 * MOVING one of them or changing what it holds, and that is what these
 * entries check — cheaply, locally, in the pull request that does it, rather
 * than in somebody else's build the next morning.
 *
 * `shape` states the assumption the consumer actually makes, so renaming a
 * key is caught as well as deleting the file. Keep it to that; a consumer
 * asserting the CONTENT of a config here would be this repository's tail
 * wagged by another repository's build, which is precisely what the entries
 * are meant to avoid.
 *
 * Empty since 2026-11. The one consumer was browser-demo (web-abap2UI5 until
 * then), which cloned abap2UI5, downported and transpiled it itself and read
 * two files out of the clone: `node/setup/abap_transpile.json` (`options.skip`,
 * the unit tests that cannot run under the transpiler) and
 * `.github/abaplint/abap_702.jsonc` (the downport rules). Its own copies of
 * both had drifted twice before that (2026-08-03, 2026-09-02). It now builds
 * on the published npm package @abap2ui5/node-runtime instead
 * (abap2UI5/browser-demo#93) and reads nothing from a clone; what it relies
 * on is the package, which `backend-prebuilt.yaml` tests before publishing.
 * The check below stays, so the next consumer is one entry here.
 */
const CONSUMED = [];

const METADATA_HEADING = '## Metadata: what goes on the class, and what goes beside it';

/* The shared block, from its heading down to the next top-level heading. The
 * source file carries only this block (under a provenance comment); each
 * consumer carries it inside its own AGENTS.md, where everything around it is
 * that repository's own and must not be compared. */
function metadataBlock(text) {
  const lines = text.split('\n');
  const at = lines.indexOf(METADATA_HEADING);
  if (at === -1) throw new Error(`no ${JSON.stringify(METADATA_HEADING)} heading on a line of its own`);
  let end = at + 1;
  while (end < lines.length && !/^## /.test(lines[end])) end += 1;
  return lines.slice(at, end).join('\n');
}

/* `### <heading>` subsections a named consumer adds to the shared block, cut
 * out before the comparison.
 *
 * Declared per repository rather than "anything unrecognised passes": the
 * whole point of the block is that a repository does not get to re-decide it,
 * and a rule that lets any extra heading through cannot tell an addition from
 * a shared subsection somebody retitled. */
const METADATA_EXTENSIONS = {
  'samples-controls': ['### In this repository'],
};

function dropSubsections(block, headings, side) {
  const lines = block.split('\n');
  for (const heading of headings) {
    const at = lines.indexOf(heading);
    if (at === -1) {
      throw new Error(
        `declared extension ${JSON.stringify(heading)} is no longer in ${side}'s copy —`
        + ' it was removed or retitled; update METADATA_EXTENSIONS',
      );
    }
    let end = at + 1;
    while (end < lines.length && !/^###? /.test(lines[end])) end += 1;
    lines.splice(at, end - at);
  }
  return lines.join('\n');
}

const raw = ({ org, repo }, file) =>
  `https://raw.githubusercontent.com/${org}/${repo}/${OFF_LIST_BRANCH[`${org}/${repo}`] ?? 'main'}/${file}`;

/* Trailing-whitespace and final-newline differences are not what this is for;
 * a real edit never looks like one, and reporting them would train everyone to
 * ignore the gate. */
const normalise = (s) => s.replace(/\r\n/g, '\n').replace(/[ \t]+$/gm, '').trimEnd();

/* A `section` may return settings to compare (the rule block) or the text of a
 * shared passage (the guide). Both end up as lines, because the report names
 * the first LINE that differs — JSON.stringify on a 500-line passage makes one
 * line of it, and then the report is the whole file. */
const comparable = (v) => (typeof v === 'string' ? normalise(v) : JSON.stringify(v, null, 1));

const problems = [];
const notes = [];
let compared = 0;
let expected = 0;

/* One consumer copy, as lib-ecosystem's `read` answers: `{ text, from }`,
 * `{ missing }` for a copy that is gone upstream, or `{ note }` for a
 * repository that could not be reached at all.
 *
 * lib-ecosystem.read, not a hand fetch: it checks a sibling CHECKOUT first
 * (so a checkout with the copy deleted no longer falls back to the still-
 * published GitHub main and reads green), and it tells a deleted file apart
 * from an unreachable repository via the sentinel probe - a consumer that
 * dropped its copy is exactly the drift this gate exists for, and the old
 * reader reported it as "not compared". */
async function readConsumer(repo, consumerFile) {
  const entry2 = repoEntry(repo);
  if (entry2) return ecoRead(entry2, consumerFile);
  /* a consumer OFF the ecosystem list (protocol, abap2UI5-local,
   * headless-frontend, abap2UI5-ext and four addons, which carry the shared
   * build scripts and have no package.json the list's rules could judge -
   * or no contributor to hold to them) keeps the plain reader: checkout
   * first, then raw main (or OFF_LIST_BRANCH).
   * It loses the deleted-vs-unreachable distinction, which is the price
   * of not putting a generated repository on a list about source
   * repositories. */
  const ref = consumerRef(repo);
  const local = path.join(ROOT, '..', ref.repo, consumerFile);
  if (fs.existsSync(local)) return { text: fs.readFileSync(local, 'utf8'), from: 'checkout' };
  try {
    const res = await fetch(raw(ref, consumerFile), { signal: AbortSignal.timeout(15000) });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    return { text: await res.text(), from: 'github' };
  } catch (err) {
    return { note: err.message };
  }
}

/* All ~32 consumer reads in flight at once - the nested loop below consumes
 * settled results in list order, so the report stays deterministic. Awaiting
 * inside the loop made this gate's wall time the SUM of the round trips, each
 * with a 15-second timeout; toolchain-gate.mjs and scripts-gate.mjs carry the
 * same pattern for the same reason. Keyed by repository AND file, because two
 * SHARED entries may name the same consumer. */
const key = (repo, consumerFile) => `${repo}\u0000${consumerFile}`;
const prefetch = new Map();
for (const entry of SHARED) {
  const consumerFile = entry.consumerFile || entry.file;
  for (const repo of entry.consumers) {
    if (!prefetch.has(key(repo, consumerFile))) {
      prefetch.set(key(repo, consumerFile), readConsumer(repo, consumerFile));
    }
  }
}

for (const entry of SHARED) {
  const source = path.join(ROOT, entry.file);
  if (!fs.existsSync(source)) {
    problems.push(`${entry.file}: declared shared, but this repository does not have it`);
    continue;
  }
  const sourceText = fs.readFileSync(source, 'utf8');
  /* A source-side reader can refuse: the guide entry checks that every
   * declared deviation still matches a sentence here. That is a finding to
   * report like any other, not a stack trace — it means somebody edited a
   * sentence that a consumer is known to rewrite. */
  let mine;
  try {
    mine = entry.section ? comparable(entry.mine(sourceText)) : normalise(sourceText);
  } catch (err) {
    problems.push(`${entry.file}: ${err.message}`);
    continue;
  }

  const consumerFile = entry.consumerFile || entry.file;

  for (const repo of entry.consumers) {
    expected += 1;
    let theirs;
    let from;
    let text;

    const got = await prefetch.get(key(repo, consumerFile));
    if (got.text !== undefined) {
      text = got.text;
      from = got.from;
    } else if (got.missing) {
      problems.push(`${repo}/${consumerFile}: declared a consumer of ${entry.file}, but the copy is gone upstream`);
      continue;
    } else {
      notes.push(`${repo}: not compared (${got.note})`);
      continue;
    }
    try {
      theirs = entry.section ? comparable(entry.section(text, repo)) : normalise(text);
    } catch (err) {
      problems.push(`${repo}/${consumerFile}: ${err.message}`);
      continue;
    }

    compared += 1;
    if (theirs === mine) continue;

    /* Naming the first differing line is the difference between a report
     * somebody acts on and one somebody closes. */
    const a = mine.split('\n');
    const b = theirs.split('\n');
    const at = a.findIndex((line, i) => line !== b[i]);
    problems.push(
      `${entry.file} differs in ${repo}/${consumerFile} (read from ${from})\n`
      + (at === -1
        ? `    same first ${Math.min(a.length, b.length)} line(s), then one file ends`
        : `    first difference at line ${at + 1}\n`
          + `      here:      ${JSON.stringify(a[at] ?? '<end of file>')}\n`
          + `      ${repo}:    ${JSON.stringify(b[at] ?? '<end of file>')}`)
      + `\n    this repository is the source — copy it there, or change it here first`,
    );
  }
}

/* The consumed-path check. Local and offline on purpose: it asks only whether
 * THIS repository still holds up its end, which is a question this checkout
 * can answer on its own. */
for (const entry of CONSUMED) {
  const source = path.join(ROOT, entry.file);
  if (!fs.existsSync(source)) {
    problems.push(
      `${entry.file}: read directly from a clone by ${entry.consumer} (${entry.why}), and it is gone.\n`
      + `    Moving it breaks that build on its next run. Restore the path, or move it and`
      + ` update ${entry.consumer} in the same breath.`,
    );
    continue;
  }
  try {
    entry.shape(fs.readFileSync(source, 'utf8'));
  } catch (err) {
    problems.push(
      `${entry.file}: ${entry.consumer} reads ${entry.key} out of this file and ${err.message}.\n`
      + `    ${entry.why}`,
    );
  }
}

console.log(
  `shared-file: ${SHARED.length} shared file(s), compared against ${compared} of ${expected} copy/copies`
  + `; ${CONSUMED.length} path(s) read from a clone downstream`,
);
for (const n of notes) console.log(`  ${n}`);

if (problems.length) {
  console.error(`\n${problems.length} problem(s):`);
  for (const p of problems) console.error(`  ${p}`);
  process.exit(1);
}
if (!compared) {
  console.log('nothing reachable to compare against — not a failure, but nothing was verified');
} else {
  console.log('every copy matches its source here - OK');
}
