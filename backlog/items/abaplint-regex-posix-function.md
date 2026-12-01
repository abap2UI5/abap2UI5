---
target: abaplint
title: 'Report a POSIX regex in the built-in functions (regex = ) - deprecated'
summary: 'replace( val = v regex = `[^0-9]` with = `` occ = 0 ) - SLIN "The regex standard POSIX is deprecated"; abaplint reports nothing, #2132 asks for the statements only'
priority: low
state: open
first_seen: 2026-11-30
checked_upstream: 2026-11-30
upstream: abaplint/abaplint
evidence:
  - 'abap-util/technical-api#147: a user''s pull (2026-11-30) warned on zabaputil_cl_util_context->bal_cloud_stamp: "The regex standard POSIX is deprecated (see long text)" - `replace( val = val regex = `[^0-9]` with = `` occ = 0 )`. abap-util targets 7.02 to ABAP Cloud, so PCRE (7.55) was no option; replaced by a loop'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: the replace( ) above - no finding'
  - 'a second downstream addon''s pull the same day warned on the same function and on `FIND ALL OCCURRENCES OF REGEX ... IN lv_xml RESULTS lt_decl` in a v750 codebase: obsolete_statement reports the statement only from syntax version v756 on (where PCRE exists), so a repository that targets 7.50 gets no finding for either form while the system warns on both'
  - 'abaplint/abaplint#2132 (open since 2021) asks for POSIX in obsolete_statement - for the statements FIND/REPLACE ... REGEX; the built-in functions (replace, find, count, match, matches, contains, substring_from/after/before/to with regex =) are not mentioned there'
---

# Report a POSIX regex in the built-in functions

```abap
DATA(lv_digits) = replace( val = val regex = `[^0-9]` with = `` occ = 0 ).
" SLIN: The regex standard POSIX is deprecated
```

From 7.55 on, `regex =` of the built-in string functions is POSIX, and the
extended check reports it as deprecated; `pcre =` is the replacement. The same
holds for `FIND/REPLACE ... REGEX`, which abaplint/abaplint#2132 asks to add to
`obsolete_statement`.

**Proposal.** Extend #2132 (or `obsolete_statement`'s regex check once it
exists) to the built-in functions: `replace`, `find`, `find_end`, `count`,
`match`, `matches`, `contains`, `substring_from`/`_after`/`_before`/`_to`
with a `regex =` argument - only when `syntax.version` is 7.55 or higher,
since `pcre =` does not exist before.

**Not reported.** `pcre =`, `sub =`, a target below 7.55, a statement with
`##REGEX_POSIX`.

**Where.** `obsolete_statement`. **Effort:** S.

**Source.** abap-util, a user's pull on a system (2026-11-30).

Related upstream: abaplint/abaplint#2132.
