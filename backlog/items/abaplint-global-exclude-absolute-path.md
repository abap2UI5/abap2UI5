---
target: abaplint
title: 'global.exclude is matched against the absolute file name, global.files against the configuration folder'
summary: 'a global.exclude pattern written like global.files ("^/src/x/") matches nothing - the pattern is tested against the absolute path of the checkout, so a working exclude is either unanchored (and also hits a dependency clone with the same sub path) or holds the machine-specific checkout path'
priority: medium
state: filed
filed: https://github.com/abaplint/abaplint/pull/5256
checked_upstream: 2026-12-22
first_seen: 2026-11-30
evidence:
  - 'probed 2026-11-30 with @abaplint/cli 2.120.125: "files": "/src/**/*.*" and an object with a parser error in src/a/ - exclude "^src/a/" and "^/src/a/" leave the issue, "src/a/zif_bad" and "^<absolute checkout path>/src/a/" remove it'
  - 'core Registry._addFiles( ) tests every RegExp of global.exclude with ExcludeHelper.isExcluded( f.getFilename( ) ), and the CLI hands in the absolute file names it globbed'
  - 'abap2UI5 .github/shared/rename.mjs (shared by twenty-two repositories): it built every renameSkip exclude from join( ROOT, path ), which made the generated run configuration machine-specific; since 2026-11-30 it writes a root-relative pattern guarded by a lookbehind, (?<!/\.github/abaplint/rename-deps/[^/]+|/abaplint-[A-Za-z0-9]{6})/<path>, so the same sub path inside the abap2UI5 sources it loads as a dependency, or inside abaplint''s temporary clone of a url dependency, is not excluded by accident'
  - 'abaplint/abaplint#5256 (opened 2026-12-22): the CLI also tests a pattern that starts with ^/ and a name against the path relative to the configuration folder, for global.exclude, global.noIssues and the exclude of a rule; dependencies only by the full filename. The patterns rename.mjs generates (lookbehind) behave as before, measured with its real output. A notice for a pattern that matches nothing is not part of it'
---

# `global.exclude` and `global.files` do not share a base

`global.files` is a glob relative to the folder of the configuration:

```jsonc
"global": {
  "files": "/src/**/*.*",
  "exclude": ["^/src/legacy/"]   // matches nothing
}
```

`global.exclude` is a list of regular expressions tested against the file
name as the CLI read it — the absolute path of the checkout
(`/home/runner/work/repo/repo/src/legacy/...`). A pattern written the way
`files` is written never matches. What does match is either

- an unanchored pattern (`/src/legacy/`), which also matches the same sub path
  in a dependency loaded with `dependencies[].files` or in the temporary clone
  of a `url` dependency, or
- a pattern holding the absolute checkout path, which makes the configuration
  machine-specific and cannot be committed.

Nothing reports that an exclude pattern matched no file, so the first case
fails silently.

## Proposal

Test `global.exclude` (and `global.noIssues`) against the path relative to the
configuration folder, with a leading `/`, the same base `global.files` uses —
or, if the absolute form has to stay for compatibility, also accept the
relative form, and document which one is meant. A notice for a pattern that
excluded no file would make the mismatch visible either way.

## Must not change

Patterns written today against the absolute name (unanchored ones above all)
keep matching what they match now.
