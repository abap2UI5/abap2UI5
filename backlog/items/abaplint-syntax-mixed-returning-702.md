---
target: abaplint
title: 'check_syntax at v702 does not report RETURNING next to EXPORTING or CHANGING, and downport does not lower such a call'
summary: 'a method with RETURNING and EXPORTING/CHANGING, and its functional call x = m( IMPORTING e = y ), only activate from 7.40; at v702 check_syntax and parser_error accept both and downport leaves them as they are - only the opt-in rules mix_returning and parser_702_chaining find them'
priority: medium
state: done
done: 2026-12-07
filed: https://github.com/abaplint/abaplint/pull/4987
first_seen: 2026-11-30
upstream: abaplint/abaplint
evidence:
  - 'a utility library downported to 7.02 with abaplint --fix (downport, check_syntax at v702) carried a method declared with CHANGING and RETURNING and called functionally; its 7.02 lint, unit tests and syntax check passed, the 7.02 branch did not activate. Found by a consumer that lints its vendored copy at v702 with parser_702_chaining'
  - 'probed 2026-11-30 with abaplint 2.120.125, syntax v702, one class: METHODS m EXPORTING e TYPE i RETURNING VALUE(r) TYPE i, the same with CHANGING, and the calls x = m( IMPORTING e = y ) and x = m( CHANGING c = y ) - check_syntax and parser_error report nothing, downport --fix changes nothing. mix_returning reports the declarations, parser_702_chaining the calls'
  - 'abap2UI5 main enabled parser_702_chaining in abaplint.jsonc at v750, where the rule is inactive (only v702 and v700); it now runs in .github/abaplint/abap_702.jsonc together with mix_returning'
  - 'abap2UI5-addons/app-admin-cockpit z2ui5_cl_cockpit_wire, methods read_exchange and mark_pressed: RETURNING next to EXPORTING, and a functional call passing EXPORTING/CHANGING (reported by parser_702_chaining); lint and check:702 were green, only the downport in npm run unit failed. Fixed 2026-11-30 (app-admin-cockpit #47)'
  - 'filed 2026-12-06 as abaplint/abaplint#4987 (check_syntax part only, below v740sp02: the METHODS declaration and a functional call passing IMPORTING or CHANGING; the downport is left as it is). A build of the branch over the published 702 branches of the ecosystem: 95 findings in business-api (17 declarations, 78 calls), 4 in lock-manager, 9 in abap-cloud-gui, none in the other eleven - the declarations match mix_returning, parser_702_chaining sees 11 of the 78 calls'
  - 'merged 2026-12-07 as abaplint/abaplint#4987, after the regression run: declarations are checked for objects in the error namespace only (a stub of a delivered interface in abaplint/deps came from a later release); the downport still leaves these shapes as they are'
---

# `RETURNING` next to `EXPORTING` or `CHANGING` at v702

```abap
CLASS-METHODS m
  EXPORTING e        TYPE i
  RETURNING VALUE(r) TYPE i.

x = m( IMPORTING e = y ).
```

Before 7.40 a method cannot have a `RETURNING` parameter together with
`EXPORTING` or `CHANGING` parameters, and a functional call cannot pass
`EXPORTING`/`IMPORTING`/`CHANGING`. At v702 `check_syntax` and `parser_error`
accept both, and `downport` leaves them unchanged. Only two opt-in rules find
them: `mix_returning` (the declaration, at any version) and
`parser_702_chaining` (the call, at v702 and v700). A project that downports
with `check_syntax` and trusts it as its 7.02 gate ships code that does not
activate.

## Proposal

1. **check_syntax**, before v740: report a method definition with `RETURNING`
   and `EXPORTING` or `CHANGING`, and a functional call that passes
   `EXPORTING`, `IMPORTING` or `CHANGING`, as the 7.02 compiler does.
2. **downport**: lower such a call to the statement form,

   ```abap
   m( IMPORTING e = y RECEIVING r = x ).
   ```

   or, inside an expression, to that statement in front of it with a helper
   variable. The declaration itself cannot be downported; it stays a
   `check_syntax` error.

## Must not report

A method with `RETURNING` and only `IMPORTING` parameters; a call in statement
form with `RECEIVING`; v740 and newer (there the declaration is allowed, and
`mix_returning` stays the style rule it is today).
