---
target: abaplint
title: 'Dependencies: a commit next to the branch, so a config can pin what it reads'
summary: 'a dependency in abaplint.jsonc takes url, branch, folder and files - no commit; the CLI clones --branch at depth 1. An addon that pins its dependency by commit keeps the pin outside the config (.github/deps.json) and every tool applies it on its own - the CI template, the 7.02 build, the unit run, the namespace rename; one that does not reads a different commit than the others'
priority: medium
state: open
checked_upstream: 2026-12-14
first_seen: 2026-12-01
evidence:
  - 'a downstream addon repository (2026-12-01): its abaplint configs name the dependency ui-toolkit with branch main, its .github/deps.json pins a commit of it; the CI template, the 7.02 build script and the unit run apply the pin each on their own, the shared namespace-rename script did not and cloned the branch tip - its run failed on a test double the pinned core did not fit while lint passed. Fixed in the rename script by reading .github/deps.json (abap2UI5 #3151) - a fifth copy of the same lookup'
  - '@abaplint/cli 2.120.125 build/cli.js: a url dependency is cloned with "clone", "--quiet", "--depth", "1" and --branch from the config; IDependency (abaplint.d.ts) is { url?, branch?, folder?, files } - a sha in branch is refused by git clone --branch'
---

# Dependencies: a commit next to the branch, so a config can pin what it reads

```jsonc
"dependencies": [
  {
    "url": "https://github.com/abap2UI5-addons/ui-toolkit",
    "branch": "main",
    "commit": "a8e7a781629fc5faa22b8d7badf1dc0830bf4624",   // proposed
    "files": "/src/**/*.*"
  }
]
```

## Motivation

A repository that depends on another one under development wants a
reproducible lint: the same commit of the dependency today and in a month,
moved by a bot in a pull request of its own when the dependency changed.
abaplint's `dependencies` name a `branch`, and the CLI clones its tip, so the
lint of an unchanged repository can turn red (or green) because the
dependency moved.

The abap2UI5 addons pin by commit in `.github/deps.json`, outside the config.
Every tool that reads the dependency then has to apply that pin itself - the
CI workflow before abaplint runs, the 7.02 build that downports the
dependency, the unit run that transpiles it, the namespace rename that clones
and renames it. Each one is a chance to read another commit than the lint,
and one of them did.

## Proposal

An optional `commit` (full sha) in a dependency entry. The CLI fetches that
commit (`git init` + `git fetch --depth 1 <url> <sha>` + checkout - a shallow
clone by sha works on GitHub) instead of the branch tip; `branch` stays as
documentation and as the ref a bot moves the pin along. Tools that read
`abaplint.jsonc` (the rename, the downport build) then have the pin where the
dependency is.

**Not changed.** A dependency without `commit` - the branch tip as today; a
`folder` dependency.

**Where.** `IDependency` in `@abaplint/core`, the clone in `@abaplint/cli`.
**Effort:** S.

**Source.** A downstream addon repository; the rename script of abap2UI5
(`.github/shared/rename.mjs`, `pinnedRef`) carries the same lookup since
2026-12-01.

Related: `abaplint-dependency-findings-option` (a dependency that does not
compile against the others is not reported).
