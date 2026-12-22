---
target: abaplint
title: 'unit_test_assertions: report a FOR TESTING method that asserts nothing'
summary: 'a test method that only calls the code under test passes for as long as nothing dumps - 1,071 test methods ran green in abap2UI5 while one of them proved nothing; unit_test_assertions (2.120.109) reports assertions that cannot fail, not the method without any; abap2UI5 checks it with a gate script'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5259
done: 2026-12-22
first_seen: 2026-12-05
checked_upstream: 2026-12-22
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 .github/scripts/assertion-gate.mjs (119 lines): z2ui5_cl_ui5_app_start''s test_first called factory( ) into a ##NEEDED variable and asserted nothing, for as long as the class existed; the gate asks whether the method names cl_abap_unit_assert, raises, or calls a helper of its own test class'
  - 'abaplint 2.120.125: unit_test_assertions has the options cannotFail and assertStatement (abaplint/abaplint#4583); none reports a test method without an assertion. Related open item: abaplint-unit-test-assertions (the remaining assertion checks)'
  - 'abaplint/abaplint#5259 (opened 2026-12-22): option missingAssertion of unit_test_assertions, off by default. Against assertion-gate.mjs: both report 0 in abap2UI5 (1051 test methods) and the same methods in technical-api (3) and abap-util (4); the option follows helpers where the gate goes by their name, and has no guard for zero test methods'
  - 'abaplint/abaplint#5259 merged 2026-12-22; not yet in a release (2.120.151 is the latest)'
---

# `unit_test_assertions`: a test method that asserts nothing

## Motivation

```abap
METHOD test_first.
  DATA(lo_app) = z2ui5_cl_ui5_app_start=>factory( ) ##NEEDED.
ENDMETHOD.
```

Green on every run, and it claims something its name suggests and its body
does not check. In a report of a thousand passing tests it is invisible.

## Proposal

An option `missingAssertion` of `unit_test_assertions`: report a method
declared `FOR TESTING` whose body (including the local helper methods it calls
in its own test class, one level deep) contains none of

- a call of `cl_abap_unit_assert=>*` (or `cl_aunit_assert=>*`),
- a `RAISE EXCEPTION` (the test fails by raising),
- a call of a helper of the same test class whose name or body asserts.

## Not reported

- A test method whose only purpose is "does not raise" and says so: a method
  declaring `RAISING` and containing a pseudo comment `"#EC NO_ASSERT` (or a
  pragma the rule names), so the intent is written down.
- Methods that are not `FOR TESTING` (helpers, setup, teardown).

## Where

`packages/core/src/rules/unit_test_assertions.ts`. **Effort:** S.
