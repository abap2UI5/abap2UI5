---
target: abaplint
title: 'Dependencies: an option to report the syntax errors of a dependency'
summary: 'findings in dependency objects are never reported, so a pinned dependency that does not compile against the other pinned one (a test double missing a method of an interface of the core) leaves the lint green - only a run that loads the clones as its own files sees it'
priority: medium
state: open
checked_upstream: 2026-12-14
first_seen: 2026-12-01
evidence:
  - 'a downstream addon repository (2026-12-01): its pinned ui-toolkit commit holds a client double implementing z2ui5_if_client in full, against the abap2UI5 release 1.152.0, while the addon pinned the core to 1.151.0 (one method more in the interface). npm run lint with check_syntax and implement_methods on: 0 issues; the namespace rename, which lints the same clones as its own files: "Implement method _event_client from interface z2ui5_if_client (implement_methods)". Fixed by moving the core pin (abap-cloud-gui #107)'
  - '@abaplint/core 2.120.125: RulesRunner.runRules skips every object registered as a dependency (rules_runner.js: skipLogic.skip(obj) || reg.isDependency(obj)); IDependency has no option to change that'
---

# Dependencies: an option to report the syntax errors of a dependency

```jsonc
"dependencies": [
  { "url": "https://github.com/abap2UI5/abap2UI5", "branch": "1.151.0", "files": "/src/0[0-2]/**/*.*" },
  {
    "url": "https://github.com/abap2UI5-addons/ui-toolkit",
    "branch": "main",
    "files": "/src/**/*.*",
    "check": true          // proposed: report check_syntax / implement_methods / unknown_types here too
  }
]
```

## Motivation

A repository with two dependencies relies on them fitting each other: the
addon's lint resolves ui-toolkit's classes against the pinned abap2UI5. When
they do not - a class of the dependency misses a method the pinned core's
interface declares, or uses a type it does not have - the objects of the
repository itself still resolve, and abaplint reports nothing, because
findings in dependency objects are dropped by design. The installation of
both on a system fails; the lint of the addon is green.

Not reporting a dependency's style findings is right. Its syntax errors
against the *other* dependencies are the one thing the addon's configuration
decides (which commit of each), so they are the addon's findings.

## Proposal

An opt-in per dependency (`"check": true`) or global, that reports the
findings of `check_syntax`, `implement_methods` and `unknown_types` (the
"does it compile" rules) for the objects of that dependency, prefixed with
the dependency so they are not taken for the repository's own.

**Not reported.** Without the option, nothing changes; style and other rules
stay off for dependencies with it.

**Where.** `@abaplint/core` (`RulesRunner.runRules`, the dependency filter) and the
config schema. **Effort:** S-M.

**Source.** A downstream addon repository, 2026-12-01.

Related: `abaplint-dependency-commit-pin`.
