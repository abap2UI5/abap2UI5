---
target: abaplint
title: 'check_syntax: a string template after WHEN - "String calculation not permitted here"'
summary: '`CASE lv_char. WHEN |\n|.` does not activate - "String calculation not permitted here": a WHEN operand is a data object, a string template is a calculation; abaplint reports nothing, and the transpiled runtime compares it'
priority: medium
state: done
done: 2026-12-08
filed: https://github.com/abaplint/abaplint/pull/5007
first_seen: 2026-12-07
checked_upstream: 2026-12-07
upstream: abaplint/abaplint
evidence:
  - 'a user''s pull of abap2UI5-addons/app-admin-cockpit (2026-12-07, release 816) did not activate z2ui5_cl_cockpit_jira: "String calculation not permitted here." three times in json_string, for `WHEN |\n|.`, `WHEN |\r|.` and `WHEN |\t|.` in a CASE over one character. The class had passed the repository''s abaplint v750, ABAP Cloud and 7.02 gates and its transpiled unit tests. Fixed in abap2UI5-addons/app-admin-cockpit `504e419` by comparing with local variables filled from cl_abap_char_utilities'
  - 'probed 2026-12-07 against abaplint 2.120.125 and 2.120.136, syntax v750, check_syntax and parser_error on, one isolated class with `WHEN |\n|.` and `WHEN |a{ val }|.` and a control finding firing in the same class (`"lv_undefined" not found, findTop (check_syntax)`): no finding for either WHEN'
  - 'probed again 2026-12-07 against abaplint main 7d91fad79 (after 2.120.137): `WHEN |\\n|.` in a CASE, syntax v750 - still no finding, a control finding in the same class fires'
  - 'filed 2026-12-08 as abaplint/abaplint#5007'
  - 'merged 2026-12-08 as abaplint/abaplint#5007'
---

# check_syntax: a string template after WHEN

```abap
CASE lv_char.
  WHEN |\n|.
    lv_out = |{ lv_out }\\n|.
ENDCASE.
" system: String calculation not permitted here.
```

The operands after `WHEN` are data objects (literals, constants, variables),
not expression positions. A string template is a string calculation even when
it holds no embedded expression, so the compiler refuses it and the class does
not activate. abaplint parses the statement and `check_syntax` accepts it; the
transpiled runtime evaluates the template and compares, so the unit tests pass
as well.

What activates - the value in a variable or constant:

```abap
DATA(lv_lf) = cl_abap_char_utilities=>newline.
CASE lv_char.
  WHEN lv_lf.
    ...
ENDCASE.
```

**Proposal.** `check_syntax` reports a string template (`|...|`) as a WHEN
operand: *String calculation not permitted here*.

**Not reported.** A backquoted or quoted literal, a constant, a variable.

**Where.** `check_syntax`. **Effort:** S.

**Source.** abap2UI5-addons/app-admin-cockpit, a user's pull on a system
(2026-12-07).
