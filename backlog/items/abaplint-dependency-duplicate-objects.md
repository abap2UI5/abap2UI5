---
target: abaplint
title: 'Dependencies: report an object two dependencies define differently'
summary: 'when two dependencies hold the same object, both files are added to it and the one loaded first is used - silently. Whether an API method or an exception attribute exists then depends on the order of the dependencies list; the namespace rename of the add-ons broke twice on it, in opposite orders'
priority: medium
state: open
checked_upstream: 2026-12-14
first_seen: 2026-12-12
evidence:
  - '@abaplint/cli 2.120.145, Registry._addFiles: an object found again in a dependency gets the file added (AbstractObject.addFile pushes it, the filenames differ by folder), the main ABAP file is then the first one; errorOnDuplicateFilenames compares basenames and throws, which every pair of overlapping API dependencies would do for thousands of objects'
  - 'a downstream add-on with a RAP runtime (2026-12-12): its lint lists steampunk-2305-api, abap2UI5 lists steampunk-2305-api-intersect-702; in a run with both, intersect first: "Method get_ddic_fixed_values not found" on cl_abap_elemdescr, the intersect copy of the class lacks it'
  - 'a downstream HTTP connector add-on (2026-12-12): its own lint lists abaplint/deps, the core it depends on steampunk-2305-api-intersect-702; abaplint/deps first: kernel_errid of cx_root unknown, the deps copy of cx_root lacks it. The two cases need opposite orders of the same kind of list'
  - 'abap2UI5 9a20a1e (#3207), .github/shared/rename.mjs: the dependencies of the rename run are sorted by a fixed width ranking (steampunk-2305-api > its 702 intersect > open-abap-core > abaplint/deps) to get the widest definition of every API object first - the workaround'
  - 'gh search 2026-12-12 (repo:abaplint/abaplint, issues and pull requests: "dependency duplicate object", "dependencies same object twice"): nothing'
---

# Dependencies: report an object two dependencies define differently

```jsonc
"dependencies": [
  { "url": "https://github.com/abapedia/steampunk-2305-api-intersect-702", "files": "/src/**/*.*" },
  { "url": "https://github.com/abapedia/steampunk-2305-api", "files": "/src/**/*.*" }
]
// cl_abap_elemdescr is in both - the 702 intersect is used, its
// get_ddic_fixed_values does not exist, and nothing says why
```

## Motivation

API dependencies overlap by design: the 702 intersect is a subset of the
steampunk API, abaplint/deps and open-abap-core hold their own copies of
`cx_root` and friends. When two of them define one object, abaplint adds
both files to the object and uses the one loaded first. The result is a
finding about a missing method or attribute that is there - in the other
dependency - and the cause is the order of a list, which no message
names.

`errorOnDuplicateFilenames` does not help: it compares the file names of
the repository's own files as well, throws on the first one, and two API
dependencies share thousands.

## Proposal

When an object is defined by more than one dependency and the files
differ, abaplint reports it once per object - an info finding on the
configuration, or a line of the CLI output - naming the dependency whose
definition is used:

```
cl_abap_elemdescr is defined by 2 dependencies, using
steampunk-2305-api-intersect-702 (also in steampunk-2305-api)
```

Optional on top: a `"priority"` per dependency (or the documented rule
"the first listed wins" and a way to say "the last listed wins").

**Not reported.** An object of the repository itself that replaces a
dependency (that is intended, `removeDependency` handles it), and two
dependencies with identical files for the object.

**Where.** `@abaplint/core`, `Registry._addFiles` and `AbstractObject.addFile`.
**Effort:** S.

**Source.** The namespace rename of the add-ons, 2026-12-12.

Related: `abaplint-dependency-findings-option`, `abaplint-dependency-commit-pin`.
