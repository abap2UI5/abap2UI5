---
target: abaplint
title: 'Report a POSIX regex in the built-in functions (regex = ) - deprecated'
summary: 'replace( val = v regex = `[^0-9]` with = `` occ = 0 ) - SLIN "The regex standard POSIX is deprecated"; abaplint reports nothing, #2132 asks for the statements only'
priority: low
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/5049
first_seen: 2026-11-30
checked_upstream: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'abap-util/technical-api#147: a user''s pull (2026-11-30) warned on zabaputil_cl_util_context->bal_cloud_stamp: "The regex standard POSIX is deprecated (see long text)" - `replace( val = val regex = `[^0-9]` with = `` occ = 0 )`. abap-util targets 7.02 to ABAP Cloud, so PCRE (7.55) was no option; replaced by a loop'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: the replace( ) above - no finding'
  - 'a second downstream addon''s pull the same day warned on the same function and on `FIND ALL OCCURRENCES OF REGEX ... IN lv_xml RESULTS lt_decl` in a v750 codebase: obsolete_statement reports the statement only from syntax version v756 on (where PCRE exists), so a repository that targets 7.50 gets no finding for either form while the system warns on both'
  - 'abaplint/abaplint#2132 (open since 2021) asks for POSIX in obsolete_statement - for the statements FIND/REPLACE ... REGEX; the built-in functions (replace, find, count, match, matches, contains, substring_from/after/before/to with regex =) are not mentioned there'
  - 'four pulls of 2026-12-09 into one system (7.55 or later) warned "The regex standard POSIX is deprecated" ten times over four repositories: `match( regex = )` and `replace( regex = )` in a sample class of abap2UI5-addons/custom-controls, `matches( regex = )` and `FIND REGEX ... SUBMATCHES` in a private downstream repository, `FIND REGEX ... MATCH OFFSET` in a test class of abap2UI5-addons/ui-toolkit. All four target 7.40 or 7.50 with a 7.02 downport, so `pcre =` is no option there; fixed with `##REGEX_POSIX`, as abap2UI5 does'
  - 'probed 2026-12-09 against abaplint 2.120.139, every rule on from `abaplint --default`, obsolete_statement with regex on, syntax v757: `FIND REGEX` is reported ("REGEX obsolete, use PCRE"), `match( val = txt regex = ... )` and `IF matches( val = txt regex = ... )` in the same method are not. With the syntax versions of the repositories (v740sp08, v750) neither form is reported - the statement check starts at v756, the system warns from 7.55'
  - 'fix filed 2026-12-10 as abaplint/abaplint#5049: obsolete_statement (option regex, from v756) reports regex = of count, contains, find, find_end, match, matches, replace, substring_after/before/from/to, nested calls included; pcre =, ##REGEX_POSIX and same-named object or class methods are not reported; 4 new tests, 2 fail without the change, the full core suite passes (19643)'
  - 'abaplint/abaplint#5049 merged 2026-12-10 (after v2.120.141); on review the list of functions moved to _builtin.ts (BuiltIn.hasOptionalParameter(name, "regex"))'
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
