---
target: abap2ui5
title: 'abaplint configs: fold auto_abaplint_fix.jsonc into abaplint.jsonc (abap_standard.jsonc is folded)'
summary: 'auto_abaplint_fix.jsonc exists only because abaplint could not say "apply the quick fixes of these rules only" - --fix-rules (abaplint#4954) is released since 2.120.136 and installed (2.120.144); abap_standard.jsonc, the other config of this kind, was folded into abaplint.jsonc on 2026-12-14 with noIssues/except (#4955)'
priority: medium
state: open
first_seen: 2026-12-06
evidence:
  - 'measured 2026-12-06 on @abaplint/cli 2.120.125: all 15 rules of .github/abaplint/abap_standard.jsonc are on in abaplint.jsonc with the same value, at the same syntax version (v750) against the same dependency; restricted to src/00 - src/02 it reports 0 issues over 159 files, as abaplint.jsonc does. What it checks on its own is the two vendored mirrors (src/00/01, src/00/02 - `noIssues` in abaplint.jsonc) and the non-ABAP files of src/03, which abap_service.jsonc lints as well'
  - 'abaplint/abaplint#4955, merged 2026-12-06 (de3fb89): an entry of global.noIssues is a regex as before or an object {"pattern": ..., "except": [rule keys]} - the rules listed are still reported for the files. Measured the same day with a build of the pull request in its first form (a flat list of rule keys) on a copy of this repository: abaplint.jsonc with the 15 rules excepted reports 0 issues over 159 files, and a mirror broken on purpose is reported (unknown_types in src/00/01), which it is not without the option. The merged object form has not been run against this repository yet'
  - 'abaplint/abaplint#4954, merged 2026-12-06 (3a6bd99): `abaplint --fix-rules a,b` applies the quick fixes of the named rules only; a key that is not a rule enabled in the configuration is an error. `--fix` applies the fixes of every enabled rule, which is the one reason auto_abaplint_fix.jsonc is a file of its own'
  - 'read 2026-12-06: auto_abaplint_fix.jsonc has 16 rules on, 10 of them off in abaplint.jsonc (in_statement_indentation, indentation, double_space, align_parameters, align_type_expressions, keyword_case, line_break_multiple_parameters, line_only_punc, space_before_colon, space_before_dot); its files are those of abaplint.jsonc plus src/03/01, the handler abaplint.jsonc cannot resolve'
  - 'npm, 2026-12-06 13:25 UTC: the latest @abaplint/cli is 2.120.135, published before both merges - neither option is in a release'
  - 'measured 2026-12-14: both merges are in v2.120.136 (git tag --contains de3fb89 / 3a6bd99), package.json has ^2.120.144 and 2.120.144 is installed. abaplint.jsonc with noIssues as {"pattern": "/src/00/01" | "/src/00/02", "except": [the 15 rules of abap_standard.jsonc]} reports 0 issues over 159 files; with an unknown type planted in src/00/01/z2ui5_cl_ui5_ajs it reports unknown_types there (1 issue), which the plain abaplint.jsonc does not. --fix-rules exists in the CLI (read), not run against this repository yet'
  - 'done 2026-12-14: abap_standard.jsonc and npm run check:standard deleted; abaplint.jsonc holds the two mirrors to the 15 compile rules through noIssues/except, abaplint.yaml runs npm run check in their place (0 issues, 159 files); abap2UI5-local''s branch standard carries an abap_standard.jsonc of its own (read), not this one - docs/agents/decisions.md'
  - 'read 2026-12-06 in the other repositories of the organization: abap2UI5/distributions build.mjs stops with "rename.jsonc: src/03 is no longer excluded" when global.exclude of rename.jsonc loses "/src/03/"; abap2UI5/abap2UI5-local lints its branch `standard` with a file named .github/abaplint/abap_standard.jsonc (generate_standard.yaml); abap2UI5/docs lists the configs in docs/technical/tools/abaplint.md; the app guide sentence about auto_abaplint_fix.jsonc is shared text (.github/shared/app-guide-deviations.mjs, the view-chain-layout skill in four repositories)'
---

# abaplint configs: fold `abap_standard.jsonc` and `auto_abaplint_fix.jsonc` into `abaplint.jsonc`

## What happens

The repository lints with eight abaplint configs. Five of them are a
combination abaplint needs a file for - a config holds one syntax version,
one set of dependencies and one set of files:

| Config | Version | Dependency | Files |
|---|---|---|---|
| `abaplint.jsonc` | v750 | released APIs ∩ 7.02 | `src/00` - `src/02` |
| `abap_cloud.jsonc` | Cloud | the same | `src/00` - `src/02` |
| `abap_service.jsonc` | v750 | open-abap-core + the framework | `src/03` |
| `abap_service_cloud.jsonc` | Cloud | open-abap-core + the framework | `cloud/src/03` |
| `abap_702.jsonc` | v702 | open-abap-core | the downported tree |

`rename.jsonc` is a different operation. The remaining two repeat the first
row and exist for one missing option each:

- **`abap_standard.jsonc`** - the "does it compile" rules without `noIssues`,
  because `noIssues` drops every issue of the two mirrors and they still have
  to compile.
- **`auto_abaplint_fix.jsonc`** - the formatting rules alone, because `--fix`
  applies the quick fixes of every enabled rule and only these may be applied
  unattended. `check:format` then runs the same file without `--fix`, so the
  rules that write the format also gate it.

Both options are released since abaplint 2.120.136; the installed 2.120.144
carries them, and the object form of `noIssues` was measured on this
repository (evidence).

## Proposal

1. (done: `@abaplint/cli` is ^2.120.144, past 2.120.136.)
2. (done 2026-12-14, `docs/agents/decisions.md`) **`abap_standard.jsonc` goes.** In `abaplint.jsonc`, `noIssues` becomes two
   object entries for `/src/00/01` and `/src/00/02` whose `except` is the 15
   rules of `abap_standard.jsonc`. `check:standard` goes with it, or stays as
   an alias of `check` if another repository calls it.
3. **`auto_abaplint_fix.jsonc` goes.** Its rules move into `abaplint.jsonc`
   with their options and excludes as they are; `auto_abaplint` becomes
   `abaplint --fix-rules <those rules>`, and `check:format` is part of `check`.
   The handler in `src/03/01` is formatted by this config today and needs the
   same rules in `abap_service.jsonc`, with a second `--fix-rules` run there.
4. Everything that names the two files: `package.json`, `abaplint.yaml`,
   `auto_abaplint_fix.yaml`, `autofix.yaml`, `run-verify.mjs`, the comments in
   `run-gates.mjs` and `run-concurrent.mjs`, `app2abap-gate.mjs`,
   `shared-file-gate.mjs`, `docs/agents/commands.md`,
   `docs/agents/repository-map.md`, `docs/verified-on.md`, the `abap-check`
   skill (and its generated copies), the comment in `abap_cloud.jsonc`.
5. `npm run check`, `npm run gates`, `npm run verify`.

A smaller step that needs no release and can ride along: one spelling for
"the framework without the service package". Today there are four - a list of
folders (`abaplint.jsonc`), `exclude: ["/src/03/"]` (`abap_cloud.jsonc`), an
exclude of the handler class (`abap_standard.jsonc`) and `/0[0-2]/` (the
dependencies of the service configs). `["/src/0[0-2]/**/*.*", "/src/*.*"]`
gives the same 159 files and 0 issues in `abaplint.jsonc` and
`abap_cloud.jsonc` (measured 2026-12-06), and the `global.exclude` entries go.

## To settle first

- ~~abap2UI5-local~~ settled 2026-12-14: the `abap_standard.jsonc` its branch
  `standard` lints with is a file of that branch, not this one.
- **The shared guide text** names `auto_abaplint_fix.jsonc` as the place where
  the shipped apps are excluded from two formatting rules. With the rules in
  `abaplint.jsonc` that sentence changes in `.github/shared/` and in every
  repository that carries it.
- **abap2UI5/docs** documents the configs in a table and needs the same edit.

## Not part of this

- `rename.jsonc`: abap2UI5/distributions requires its `exclude` as it is.
- The remaining repetition - about ten "does it compile" rules in six files,
  the dependency block in five. That takes an `extends` in abaplint
  (`abaplint-config-extends`, abaplint/abaplint#3923).
- Moving the configs out of `.github/abaplint/` to get rid of the `/../../`
  paths and the two string replacements in `node/setup/downport-fix.mjs`.
