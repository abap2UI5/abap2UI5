---
target: abaplint
title: 'generic_regex: do not report a regex pattern inside a comment or a text literal that is not a regex argument'
summary: 'generic_regex matches the text of comments and literals; abap-cloud-gui keeps its own scripts/check-regex.mjs because the rule gives a finding where its script gives none'
priority: low
state: open
first_seen: 2026-11-29
checked_upstream: 2026-11-29
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/abap-cloud-gui scripts/check-regex.mjs: generic_regex on src gives 1 finding (cgui_context:745) that the script does not - the pattern sits in a comment or a literal that is not passed to FIND/REPLACE REGEX'
  - 'probed 2026-11-29 (ecosystem workaround audit) with abaplint 2.120.125 and abaplint main 126de9d, both the same'
---

# `generic_regex` reads comments and literals

The rule matches its patterns against the source text, including comments and
text literals that are no regex argument. A repository that wants the check
keeps a script of its own that only looks at `FIND ... REGEX`,
`REPLACE ... REGEX`, `matches( )` and the like.

## Proposal

Look at the regex operand of those statements and functions only.
