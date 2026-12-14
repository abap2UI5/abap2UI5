---
target: open-abap
title: 'transpiler-cli: no way to keep an object out of init.mjs - test fixtures and generated frontend classes are stripped from the output by regex, or stubbed at bundle time'
summary: 'every transpiled object is imported and registered by `init.mjs` (and inserted into TADIR); a consumer that wants to type-check against an object but not boot it - abap2UI5''s Node-only test fixtures in the npm package, the playground''s 69 generated `z2ui5_cl_ui5f_*` classes (1.7 MB) - rewrites the generated `init.mjs` with regexes or stubs the modules in esbuild; an `exclude_from_init` (per object, pattern or folder) or a lazy registration would end both'
priority: medium
state: deferred
first_seen: 2026-10-22
upstream: abaplint/transpiler
evidence:
  - 'abap2UI5 `node/setup/pack-npm.mjs:233-266` (`stripFixtures`, 2026-10): strips `insert.push(…tadir…)` lines and imports of fixture objects out of the transpiler''s `init.mjs` by regex - ''Transpiler output, so the shape is not ours'' - and scans the tarball afterwards'
  - 'abap2UI5/browser-playground `tools/esbuild-plugins.mjs:203-255` stubs the 69 `z2ui5_cl_ui5f_*` classes at bundle time because the CLI cannot leave them out of `init.mjs`; `docs/design/build-traps.md:78-81`: ''init.mjs loads every object. Tree shaking is impossible as long as ABAP resolves classes dynamically'''
  - 'read 2026-10-22 in abaplint/transpiler main 53a708f - `packages/cli/src/types.ts`: `exclude_filter` drops an object from the *input* (then it is unknown to the type check); nothing distinguishes ''compile'' from ''boot'''
  - '2026-10-29: the maintainer wants to build the transpiler more package-based in future - the parts transpiled each for itself. This request is one case of that and waits for its shape rather than a PR of its own; asked on abaplint/transpiler#2033 whether to wait or help (https://github.com/abaplint/transpiler/pull/2033#issuecomment-6503890106)'
  - '2026-12-14, measured at abaplint/transpiler main bb1f2b9: the CLI config still has only `exclude_filter`, nothing separates compile from boot; abap2UI5 `node/setup/pack-npm.mjs` still strips fixtures from `init.mjs` (`stripFixtures`)'
  - '2026-12-14, re-checked: abaplint/transpiler main bb1f2b9 (2026-12-13) - no package-based restructure among the commit subjects since 2026-10-29, `packages/cli/src/types.ts` last changed 2026-10-27 (#2029, libs[].ref); no reply from the maintainer on #2033 to the wait-or-help question (read on the page)'
checked_upstream: 2026-12-14
---

## Deferred (2026-10-29)

The maintainer plans to make the transpiler more package-based - the parts
transpiled each for itself. This item is one of three that are cases of that
(`transpiler-run-object-subset`, `transpiler-output-manifest`,
`transpiler-cli-exclude-from-init`; a fourth, `transpiler-cli-library-second-copy`,
was deleted on 2026-12-14 - its case is solved by one full transpile); none
gets a PR of its own until the structure is there. Asked whether to wait or help:
https://github.com/abaplint/transpiler/pull/2033#issuecomment-6503890106. The case below stays as the input for that design.


# transpiler-cli: compile an object without booting it

## The problem

Two different hosts rewrite the generated `init.mjs`:

- abap2UI5's npm package carries Node-only test fixtures the framework's
  unit suite needs; they must be compiled (the tests reference them) but
  must not be registered in a consumer's runtime. `pack-npm.mjs`
  regex-strips their `import` and TADIR `insert.push` lines.
- the playground bundles the framework for the browser; 69 generated
  `z2ui5_cl_ui5f_*` classes (the webapp mirror, 1.7 MB) are never
  called there. esbuild stubs the modules, because `init.mjs` imports them
  all.

`exclude_filter` is not it: it removes the object from the input and the
type check fails on every reference.

## Proposed change

```json
"exclude_from_init": ["^zcl_fixture_", "z2ui5_cl_ui5f_.*"]
```

Matching objects are transpiled and written like any other, but
`init.mjs` neither imports nor registers them and TADIR gets no row.
A host that wants one later imports its module, which registers itself
(the modules already do `abap.Classes[…] = …` on load).

A larger variant, worth its own discussion: lazy registration - `init.mjs`
registers a loader per class and `abap.Classes` resolves on first access
- would make the bundle size follow use instead of the corpus.

## How to file

An issue against abaplint/transpiler with both hosts' rewrites.

