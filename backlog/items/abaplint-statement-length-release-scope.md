---
target: abaplint
title: 'Statement too long: the 28 KB limit of a 7.40 kernel is applied at every syntax version, and stops the downport'
summary: 'Since #4815 (2.120.128) the parser takes any statement over 28,000 condensed characters as unknown, at v702, v750 and Cloud alike - but the limit is measured only on 7.40, longer statements activate on the system samples-controls checks against, and because the statement is no longer parsed the 702 downport cannot split it into the short statements that would import'
priority: high
state: done
done: 2026-12-11
filed: https://github.com/abaplint/abaplint/pull/5079
checked_upstream: 2026-12-11
first_seen: 2026-12-11
upstream: abaplint/abaplint
evidence:
  - 'measured 2026-12-11 on one class whose method is a single VALUE #( ) of 400 rows (43,220 characters, 40,820 condensed), only check_syntax and parser_error on: 2.120.142 reports "Statement too long, refactor statement" at v702, v750 and Cloud; 2.120.127 reports nothing at v750. With downport on at v702, `abaplint --fix` and then a lint: 2.120.127 splits the statement into 400 INSERTs and reports 0 issues, 2.120.142 leaves it unparsed and reports the parser_error'
  - 'abap2UI5/samples-controls with @abaplint/cli 2.120.142, 2026-12-11: abaplint.jsonc (v750) and the cloud check 28 issues each, all "Statement too long" - mock-data VALUE #( ) of 28,535 to 68,428 condensed characters; npm run downport into a copy ends with 668 issues, the 28 classes failing with follow-up errors. 2.120.125 reports 0 on main'
  - 'abap2UI5/samples-controls scripts/pattern-lint.mjs: statements on main are budgeted at 75,000 raw characters because a 73,997-character statement (app 012, model_init) and a 63,234-character one (app 033) are live-verified there (status checked); the 28 KB limit is checked separately, on the DOWNPORTED tree, by scripts/check-statement-size-702.mjs, after a 7.40 system refused one of 40,261 condensed characters (#3048, 2026-11-25)'
  - 'abap2UI5/samples, 2026-12-11: get_catalog( ), one VALUE #( ) of 32,287 characters, reported by 2.120.142 at v750 and Cloud; split into one statement per group with VALUE #( BASE result ... ) in its generator to pass'
  - 'fix filed 2026-12-11 as abaplint/abaplint#5079: the parser parses a statement whatever its length, parser_error reports the 28000 characters only below v750; the 400-row VALUE #( ) at v702 with all downport fixes becomes 400 INSERTs and 0 issues (main: not downported); samples-controls 28 and samples 1 "Statement too long" at v750 on main, 0 with the change; 6 new tests, 4 fail before; full core suite passes (19929)'
  - 'abaplint/abaplint#5079 merged 2026-12-11 (not yet in a release on that day)'
---

# Statement too long: scope it to the release, and let the downport see it

abaplint/abaplint#4815 (2.120.128) made the parser take a statement longer
than `STATEMENT_MAX_LENGTH = 28000` condensed characters as unknown, and
`parser_error` reports *"Statement too long, refactor statement"*. That is
the limit this repository asked for (`abaplint-statement-length`), but it
was asked for **one** case: a **7.40** kernel refusing a statement of 40,261
condensed characters on import.

Applied at every syntax version and in the parser, it has two effects the
request did not mean:

1. **Newer releases.** A 73,997-character statement activates on the system
   samples-controls verifies its apps against; at v750 and Cloud abaplint
   now reports 28 such statements in that repository as errors.
2. **The downport.** The 702 downport turns `VALUE #( ( ... ) ( ... ) ... )`
   into one `INSERT` per row - exactly what makes a long statement import on
   7.40. Unparsed, the statement is not downported any more, so the tree that
   would have imported fails instead.

```abap
" 400 rows, 40,820 condensed characters
result = VALUE #(
  ( name = `name_00000_...` intro = `intro text number 00000 ...` )
  ...
  ( name = `name_00399_...` intro = `intro text number 00399 ...` ) ).
```

| | v750 | v702 + downport |
|---|---|---|
| 2.120.127 | 0 issues | 400 `INSERT`s, 0 issues |
| 2.120.142 | parser_error | not downported, parser_error |

**Proposal.** Parse the statement whatever its length and report the
length in a rule (or as a `parser_error` that does not stop the statement
from being parsed), with the limit as an option and applied by default only
where it is known to hold - up to 7.40, which is also the syntax a v702
downport produces. The downport then still splits the statement, and its
output is judged against the limit.

**Not reported / unchanged.** Statements under the limit; the measure
itself (condensed characters, comments out, whitespace outside literals
reduced to one blank) stays as #4815 defined it.

**Open.** Whether 7.50 and later have a limit, and which, is not measured
here: the live data point is a 73,997-character statement that activated,
on a system whose release the repository does not record next to it.
