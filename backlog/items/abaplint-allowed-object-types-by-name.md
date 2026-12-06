---
target: abaplint
title: 'allowed_object_types: accept named objects of a type that is otherwise not allowed'
summary: 'the rule takes a list of types only, so "no TABL except the one drafts table" and "no SICF except these three nodes" are written as exclude patterns over abapGit file names - for an ICF node that is a 25-character hash, and an exclude accepts every type at that path'
priority: low
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4929
first_seen: 2026-12-03
upstream: abaplint/abaplint
evidence:
  - 'abaplint/abaplint#4929 (opened 2026-12-03) adds allowedNames: regular expressions per object type against the object name, for SICF also against the URL of the service; run over abap2UI5 src it reports the table, the BSP and the three ICF nodes without the option and nothing with it'
  - 'abap2UI5 abaplint.jsonc, allowed_object_types: CLAS, DEVC, INTF allowed, the one table accepted through exclude "/src/01/01/z2ui5_t_01\\.tabl\\.xml$"'
  - 'abap2UI5 .github/abaplint/abap_service.jsonc, allowed_object_types: the BSP and three ICF nodes accepted through four exclude patterns, three of them naming the hash of the SICF file name'
  - 'probed 2026-12-03 with abaplint 2.120.125: a second table and a fourth ICF node are reported under these excludes; a folder pattern in exclude ("/src/03/02/") accepts any object type placed there'
  - 'read in the rule source (allowed_object_types.js, 2.120.125): the only option is allowed, compared with obj.getType( )'
---

# `allowed_object_types`: named exceptions

A repository that is ABAP classes and interfaces only usually carries a
handful of other objects it cannot do without - one table, one BSP, the ICF
nodes of its service. The rule can allow a type or not; it cannot say "this
type, but only these objects".

## Current behaviour

```jsonc
"allowed_object_types": {
  "exclude": [
    "/src/01/01/z2ui5_t_01\\.tabl\\.xml$",
    "/src/03/02/z2ui5 {10}cc3e0011031e2f3f4be478dc5\\.sicf\\.xml$"
  ],
  "allowed": ["CLAS", "DEVC", "INTF"]
}
```

It works, with three costs:

- The exception is a **file name**, so it names the folder layout and the
  serializer's naming, not the object. Moving the object to another package
  breaks the exception.
- An ICF node's file name is `<name padded> <hash>.sicf.xml`. The exception
  names a hash nobody can read, and a node whose path changes gets a new one.
- `exclude` is not typed: a pattern over a folder accepts every object type
  there.

Allowing the type instead (`"TABL"`) is what most configurations do, and it
accepts the second table unseen.

## Proposal

An option next to `allowed`, keyed by type, with case-insensitive regular
expressions against the object name:

```jsonc
"allowed_object_types": {
  "allowed": ["CLAS", "DEVC", "INTF"],
  "allowedNames": {
    "TABL": ["^z2ui5_t_01$"],
    "WAPA": ["^z2ui5$"],
    "SICF": ["^/sap/bc/z2ui5"]
  }
}
```

- An object passes when its type is in `allowed`, or its name matches a
  pattern under its type.
- For SICF the name to match should be the node's URL path (`ICF_NAME` and
  the parent chain as far as the file holds it), not the hash - if only the
  node name is available, that.
- The message for a refused object says which names are accepted for its
  type, when there are any.

## Must not report

- An object accepted through `allowedNames`, wherever its file lies.
- Nothing changes for a configuration without the option.

## Related

A TABL is a transparent table or a structure alike; a category option
(`"TABL": { "category": ["INTTAB"] }`) would let a repository allow
structures and refuse tables. Not needed here - mentioned because it is the
same question asked one level down.

**Where.** `allowed_object_types`. **Effort:** S (M with the SICF path).
