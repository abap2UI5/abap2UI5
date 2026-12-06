---
target: abaplint
title: 'forbidden_statement: an exclude per statement, not only per rule'
summary: 'abap2UI5 allows READ TABLE ... WITH TABLE KEY in seven hot-path files; the only exclude forbidden_statement has exempts those files from all 21 forbidden statements, so an APPEND or a CHECK there would pass unseen'
priority: low
state: open
first_seen: 2026-12-05
checked_upstream: 2026-12-05
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 abaplint.jsonc (2026-12-05): forbidden_statement lists 21 statements and excludes seven files for ReadTable alone; the comment above it says "A file listed here is exempt from every statement below, so the list stays these seven"'
  - 'measured 2026-12-05 on 2.120.125: with the exclude removed and ReadTable taken out of the list, the seven files report nothing - today the exclude hides only what it is meant to; the next APPEND in one of them would not be reported'
---

# `forbidden_statement`: an exclude per statement

## Motivation

```jsonc
"forbidden_statement": {
  "exclude": ["/src/01/02/z2ui5_cl_ui5_srv_bind\\.clas\\.abap$", "..."],  // meant for ReadTable
  "statements": ["Append", "Check", "Concatenate", "ReadTable", "..."]
}
```

The exclude is the rule's generic one, so it removes the file from every
statement in the list. A rule key can appear only once in a configuration, so
there is no second instance with a narrower list either.

## Proposal

Accept an object next to the plain name in `statements`:

```jsonc
"statements": [
  "Append",
  "Check",
  { "statement": "ReadTable", "exclude": ["/src/01/02/z2ui5_cl_ui5_srv_bind\\.clas\\.abap$"] }
]
```

A plain string keeps today's meaning; the object's `exclude` applies to that
statement only, in addition to the rule's own `exclude`.

## Where

`packages/core/src/rules/forbidden_statement.ts` (the config type and the
match). **Effort:** S.
