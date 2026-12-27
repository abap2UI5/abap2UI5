#!/usr/bin/env node
/*
 * update-deps.mjs - the monthly dependency update, the same file in every
 * repository of abap2UI5 and abap2UI5-addons. The workflow bump-deps
 * runs it on the last Sunday of the month and opens ONE pull request with
 * everything it changed; nothing else updates dependencies on a schedule.
 *
 *   node .github/scripts/update-deps.mjs [--actions] [--summary <file>]
 *
 * npm - every folder with a package.json and a package-lock.json (the root
 * and the folders up to two levels below it): each outdated dependency goes
 * to its latest version, keeping the style of its range (^, ~ or exact);
 * then `npm install` and `npm update` refresh the lockfile. A package.json is
 * written only when a version in it moved, with its own indentation and line
 * endings. In an npm workspace the package.json of every member moves with
 * the root's: the lockfile is the root's, and `npm outdated` lists what all
 * of them depend on. Left alone:
 *   - a range that is not one version (`1.x`, `^1 || ^2`, `>=1.2`, a tag)
 *   - npm aliases (`"ui5-1.71-sap.m": "npm:@openui5/sap.m@1.71.81"`) - a pin
 *   - @types/node outside the major of engines.node
 *   - what package.json names in "updateDeps": { "skip": { "<name>": "<why>" } }
 *     - the root's list holds for every member, a member's own for itself
 *   - the range of a package of the workspace itself, the root included
 * A dependency whose package.json names the transpiler it was built with
 * (`abap2ui5.transpiler`, as @abap2ui5/node-runtime records it, or a
 * top-level `transpiler`) pins @abaplint/transpiler-cli to it. A script
 * "deps:post" in package.json runs afterwards (regenerating what is built
 * from node_modules, e.g. a BSP).
 *
 * --actions - every `uses: owner/repo@<sha> # vX.Y.Z` in .github/ goes to the
 * owner/repo's latest release, pinned by its commit sha, the comment carrying
 * the tag. Needs `gh` and GH_TOKEN. A token that may push workflow files
 * (DEPS_TOKEN in the workflow) is what lets those changes into the PR. A
 * repository whose latest release cannot be read is named in the summary.
 *
 * --summary <file> - a Markdown list of every change, for the PR body.
 *
 * ONE file, the same bytes in every repository that has it. Its source is
 * .github/shared/update-deps.mjs in abap2UI5/abap2UI5 (which runs that copy
 * itself), whose `npm run check:shared` compares every copy and whose tests
 * (.github/scripts/shared-scripts.test.mjs) cover the exported helpers below
 * - change it there; the copies are pulled from it.
 */
import { execFileSync, spawnSync } from "node:child_process";
import {
  existsSync,
  readdirSync,
  readFileSync,
  realpathSync,
  statSync,
  writeFileSync,
} from "node:fs";
import { basename, dirname, join, relative, resolve } from "node:path";
import { fileURLToPath } from "node:url";

// ------------------------------------------------------------------ helpers
// exported for the tests in abap2UI5; nothing below runs on import

// the transpiler version a dependency's package.json records
export const transpilerOf = (meta) => meta?.abap2ui5?.transpiler ?? meta?.transpiler;

// the next spec of a dependency, or undefined to leave it alone: only a
// single version, bare or behind ^ or ~, is moved
// the environment minus every variable whose name says it holds a credential
export function withoutSecrets(env) {
  const secret = /(TOKEN|SECRET|PASSWORD|PASSWD|_PAT|API_?KEY|CREDENTIALS?)$/i;
  return Object.fromEntries(Object.entries(env).filter(([k]) => !secret.test(k)));
}

export function nextSpec(spec, latest) {
  const m = /^([\^~]?)(\d+)\.(\d+)\.(\d+)(-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?$/.exec(spec ?? "");
  if (!m || typeof latest !== "string") return undefined;
  // never down: the `latest` dist-tag is whatever the publisher pointed it
  // at, and it can name an older line than the one pinned
  // (tesseract.js-core: 7.0.0 pinned, `latest` 6.1.2 on 2026-12-12)
  const l = /^(\d+)\.(\d+)\.(\d+)(-[0-9A-Za-z.-]+)?/.exec(latest);
  if (!l) return undefined;
  for (let i = 2; i <= 4; i++) {
    const d = Number(l[i - 1]) - Number(m[i]);
    if (d > 0) return m[1] + latest;
    if (d < 0) return undefined;
  }
  // same version core: only a pre-release moving to its release (or on)
  if (m[5] && !l[4]) return m[1] + latest;
  return m[5] && l[4] && l[4] !== m[5] ? m[1] + latest : undefined;
}

// one entry of `npm outdated --json`: an object, or - where several packages
// of a workspace depend on it - an array with one object per dependent
export const outdatedEntries = (info) => (Array.isArray(info) ? info : [info]).filter(Boolean);

const SECTIONS = ["dependencies", "devDependencies", "optionalDependencies"];

// the versions `npm outdated --json` moves in the package.json files of one
// lockfile - the folder's own first, then the members of its workspace.
// A manifest is { folder, pkg }; edits each `pkg`, and answers what it moved: { manifest, name,
// from, to }. `internal` names the packages of the workspace, whose ranges
// are never touched
export function bumpManifests(manifests, outdated, internal = new Set()) {
  const [root] = manifests;
  const major = (pkg) => Number((pkg.engines?.node ?? "").match(/\d+/)?.[0] ?? NaN);
  const moved = [];
  for (const [name, info] of Object.entries(outdated)) {
    if (name.includes(":") || internal.has(name)) continue;
    const entries = outdatedEntries(info);
    if (entries.length === 0) continue;
    for (const manifest of manifests) {
      const { pkg } = manifest;
      if (root.pkg.updateDeps?.skip?.[name] || pkg.updateDeps?.skip?.[name]) continue;
      // `latest` is the same in every entry; `wanted` is the newest version
      // of the dependent's own range, so another package's says nothing here.
      // `dependent` is the name of the dependent's folder, not its package
      // name - two members in folders of the same name cannot be told apart
      const folder = basename(manifest.folder);
      const wanted = (
        manifests.length === 1
          ? entries[0]
          : manifests.filter((m) => basename(m.folder) === folder).length === 1 &&
            entries.find((e) => e.dependent === folder)
      )?.wanted;
      const engineMajor = major(pkg) || major(root.pkg);
      for (const section of SECTIONS) {
        const spec = pkg[section]?.[name];
        if (typeof spec !== "string") continue;
        let latest = entries[0].latest;
        if (
          name === "@types/node" &&
          engineMajor &&
          Number(String(latest).split(".")[0]) !== engineMajor
        )
          latest = wanted;
        const next = nextSpec(spec, latest);
        if (next !== undefined && next !== spec) {
          pkg[section][name] = next;
          moved.push({ manifest, name, from: spec, to: next });
        }
      }
    }
  }
  return moved;
}

// a JSON document written the way the original was: its indentation, its
// line endings, its final newline
export function formatLike(raw, value) {
  const indent = /^[{[]\r?\n([ \t]+)\S/.exec(raw)?.[1] ?? 2;
  const eol = raw.includes("\r\n") ? "\r\n" : "\n";
  const text = JSON.stringify(value, null, indent) + (/\r?\n$/.test(raw) ? "\n" : "");
  return eol === "\n" ? text : text.replace(/\n/g, eol);
}

// a release tag as [major, minor, patch] - undefined for one that names no
// version (`codeql-bundle-v2.23.0`)
const tagVersion = (tag) =>
  /^v?(\d+)(?:\.(\d+))?(?:\.(\d+))?$/.exec(tag ?? "")?.slice(1).map((n) => Number(n ?? 0));
const isOlder = (a, b) => (a[0] - b[0] || a[1] - b[1] || a[2] - b[2]) < 0;

// every `uses: owner/repo[/path]@<sha> # <tag>` to the latest release, never
// down: a repository that keeps several release lines (github/codeql-action)
// may call one of an older line, or of a bundle, its latest;
// `latestOf(repo)` answers { tag, sha } or undefined
export function pinActions(text, latestOf) {
  const changed = [];
  const next = text.replace(
    /(uses:[ \t]*)([\w.-]+\/[\w.-]+)((?:\/[\w./-]+)?)@([0-9a-f]{40})([ \t]*#[ \t]*)(v?[\w.-]+)/g,
    (all, pre, repo, sub, sha, hash, tag) => {
      const l = latestOf(repo);
      if (!l || l.sha === sha) return all;
      const from = tagVersion(tag);
      const to = tagVersion(l.tag);
      if (from && (!to || isOlder(to, from))) return all;
      changed.push(`\`${repo}\` ${tag} → ${l.tag}`);
      return `${pre}${repo}${sub}@${l.sha}${hash}${l.tag}`;
    },
  );
  return { text: next, changed };
}

// ---------------------------------------------------------------------- main
function main() {
  const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), "../..");
  const args = process.argv.slice(2);
  const summaryFile = args.includes("--summary")
    ? args[args.indexOf("--summary") + 1]
    : undefined;
  const lines = [];

  // ----------------------------------------------------------------- npm
  function packageDirs(dir, depth) {
    const out = [];
    if (
      existsSync(join(dir, "package.json")) &&
      existsSync(join(dir, "package-lock.json"))
    )
      out.push(dir);
    if (depth === 0) return out;
    for (const name of readdirSync(dir)) {
      if (name === "node_modules" || name.startsWith(".")) continue;
      const p = join(dir, name);
      if (statSync(p).isDirectory()) out.push(...packageDirs(p, depth - 1));
    }
    return out;
  }

  function npmCmd(dir) {
    // a lockfile written by npm 11 carries "libc" fields npm 10 drops - keep
    // writing it with the npm that wrote it
    return readFileSync(join(dir, "package-lock.json"), "utf8").includes('"libc"')
      ? ["npx", "-y", "npm@11"]
      : ["npm"];
  }

  // npm runs the install scripts of every package it has just moved to its
  // newest version. None of them may see a credential: the workflow hands
  // DEPS_TOKEN / GH_TOKEN to this script for the `gh` calls, and a
  // compromised release that reads it in a postinstall could write workflow
  // files in every repository the token reaches. So npm gets the
  // environment without anything that looks like a secret.
  const npmEnv = withoutSecrets(process.env);

  function run(cmd, dir, extra = []) {
    const r = spawnSync(cmd[0], [...cmd.slice(1), ...extra], {
      cwd: dir,
      encoding: "utf8",
      maxBuffer: 1 << 26,
      env: npmEnv,
    });
    if (r.error) throw new Error(`${cmd.join(" ")} did not run: ${r.error.message}`);
    return r;
  }

  for (const dir of packageDirs(ROOT, 2)) {
    const rel = relative(ROOT, dir) || ".";
    const npm = npmCmd(dir);
    const manifest = (folder) => {
      const file = join(folder, "package.json");
      const raw = readFileSync(file, "utf8");
      return { folder, file, raw, pkg: JSON.parse(raw) };
    };
    const own = manifest(dir);
    const { pkg } = own;
    // written only when a version moved: a package.json laid out by hand
    // (an array on one line) stays as it is
    const save = (m) => writeFileSync(m.file, formatLike(m.raw, m.pkg));
    const skip = pkg.updateDeps?.skip ?? {};
    // `npm outdated` compares the INSTALLED tree with the registry: without
    // node_modules it lists nothing but what is missing, so on a fresh
    // checkout - every run of bump-deps - no spec ever moved and only the
    // lockfile was refreshed within the ranges. Install the locked tree
    // first; --ignore-scripts, since nothing has to run for npm to read it
    if (!existsSync(join(dir, "node_modules")) &&
        run(npm, dir, ["ci", "--ignore-scripts", "--no-audit", "--no-fund"]).status !== 0 &&
        run(npm, dir, ["install", "--ignore-scripts", "--no-audit", "--no-fund"]).status !== 0)
      throw new Error(`${rel}: npm ci failed, so npm outdated could not see the installed versions`);
    const outdated = JSON.parse(
      run(npm, dir, ["outdated", "--json"]).stdout || "{}",
    );
    // the members of a workspace, as npm resolves the patterns; one with a
    // lockfile of its own is a folder of its own above
    const manifests = [own];
    const internal = new Set();
    if (pkg.workspaces) {
      const query = run(npm, dir, ["query", ".workspace"]);
      if (query.status !== 0) throw new Error(`${rel}: npm query .workspace failed\n${query.stderr}`);
      internal.add(pkg.name);
      for (const { name, location } of JSON.parse(query.stdout)) {
        internal.add(name);
        const folder = join(dir, location);
        if (!existsSync(join(folder, "package-lock.json"))) manifests.push(manifest(folder));
      }
    }
    const where = (m) => (m === own ? "" : ` (${relative(dir, m.folder)})`);
    const moved = bumpManifests(manifests, outdated, internal);
    const changes = moved.map((c) => `\`${c.name}\` ${c.from} → ${c.to}${where(c.manifest)}`);
    new Set(moved.map((c) => c.manifest)).forEach(save);
    if (run(npm, dir, ["install", "--no-audit", "--no-fund"]).status !== 0)
      throw new Error(`${rel}: npm install failed`);

    // the transpiler a runtime package was built with
    for (const m of manifests) {
      const tdeps = ["dependencies", "devDependencies"].find(
        (s) => m.pkg[s]?.["@abaplint/transpiler-cli"],
      );
      if (!tdeps) continue;
      for (const name of Object.keys({
        ...m.pkg.dependencies,
        ...m.pkg.devDependencies,
      })) {
        // a member's own copy, or the one hoisted to the root
        const p = [m.folder, dir]
          .map((d) => join(d, "node_modules", name, "package.json"))
          .find((f) => existsSync(f));
        const want = p
          ? transpilerOf(JSON.parse(readFileSync(p, "utf8")))
          : undefined;
        if (
          typeof want === "string" &&
          /^\d/.test(want) &&
          m.pkg[tdeps]["@abaplint/transpiler-cli"].replace(/^[\^~]/, "") !== want
        ) {
          changes.push(
            `\`@abaplint/transpiler-cli\` → ${want} (the version \`${name}\` names)${where(m)}`,
          );
          m.pkg[tdeps]["@abaplint/transpiler-cli"] = want;
          save(m);
          if (run(npm, dir, ["install", "--no-audit", "--no-fund"]).status !== 0)
            throw new Error(`${rel}: npm install failed`);
        }
      }
    }
    if (run(npm, dir, ["update", "--no-audit", "--no-fund"]).status !== 0)
      throw new Error(`${rel}: npm update failed`);
    if (pkg.scripts?.["deps:post"]) {
      const r = run(npm, dir, ["run", "deps:post"]);
      if (r.status !== 0)
        throw new Error(
          `${rel}: npm run deps:post failed\n${r.stdout}${r.stderr}`,
        );
    }
    const skipped = Object.entries(skip).map(
      ([n, why]) => `\`${n}\` stays (${why})`,
    );
    console.log(`update-deps: ${rel} - ${changes.length} bumped`);
    if (changes.length || skipped.length) {
      lines.push(
        `**npm${rel === "." ? "" : ` (${rel})`}**`,
        "",
        ...changes.map((c) => `- ${c}`),
        ...skipped.map((s) => `- ${s}`),
        "",
      );
    }
  }
  lines.push(
    "The lockfiles are refreshed within the ranges as well (`npm update`).",
    "",
  );

  // ------------------------------------------------------ GitHub Actions
  if (args.includes("--actions")) {
    const gh = (path) =>
      JSON.parse(
        execFileSync("gh", ["api", path], {
          encoding: "utf8",
          stdio: ["ignore", "pipe", "pipe"],
        }),
      );
    const latest = new Map();
    const failed = [];
    const latestOf = (repo) => {
      if (!latest.has(repo)) {
        try {
          const tag = gh(`repos/${repo}/releases/latest`).tag_name;
          const sha = gh(`repos/${repo}/commits/${tag}`).sha;
          latest.set(repo, { tag, sha });
        } catch (err) {
          // stays where it is - and says so, rather than counting as current
          const why = `${err.stderr ?? ""}`.trim().split("\n")[0] || err.message.split("\n")[0];
          failed.push(`\`${repo}\` stays - its latest release could not be read (${why})`);
          console.warn(`update-deps: ${repo} - latest release not readable: ${why}`);
          latest.set(repo, undefined);
        }
      }
      return latest.get(repo);
    };
    const files = [];
    const walk = (d) => {
      if (!existsSync(d)) return;
      for (const n of readdirSync(d)) {
        const p = join(d, n);
        if (statSync(p).isDirectory()) walk(p);
        else if (/\.ya?ml$/.test(n)) files.push(p);
      }
    };
    walk(join(ROOT, ".github"));
    const changed = new Set();
    for (const f of files) {
      const text = readFileSync(f, "utf8");
      const next = pinActions(text, latestOf);
      next.changed.forEach((c) => changed.add(c));
      if (next.text !== text) writeFileSync(f, next.text);
    }
    console.log(
      `update-deps: ${changed.size} action(s) moved${failed.length ? `, ${failed.length} not readable` : ""}`,
    );
    if (changed.size || failed.length)
      lines.push(
        "**GitHub Actions**",
        "",
        ...[...changed].sort().map((c) => `- ${c}`),
        ...failed.map((w) => `- ⚠️ ${w}`),
        "",
      );
  }

  if (summaryFile) writeFileSync(summaryFile, lines.join("\n"));
}

const invoked = (() => {
  try {
    return process.argv[1] !== undefined && realpathSync(process.argv[1]) === realpathSync(fileURLToPath(import.meta.url));
  } catch {
    return false;
  }
})();
if (invoked) main();
