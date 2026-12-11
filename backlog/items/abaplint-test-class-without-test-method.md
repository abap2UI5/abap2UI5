---
target: abaplint
title: 'Report a test class that has no test method'
summary: 'a local class `FOR TESTING` with `DURATION` / `RISK LEVEL` and no method `FOR TESTING` - left over when tests are copied or removed - is an error of the ABAP Unit run on a system; abaplint 2.120.125 reports nothing'
priority: low
state: open
first_seen: 2026-12-11
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/app-sql-console#90 (2026-12-11): the ABAP Unit run on a consumer system on S/4HANA listed two local test classes of one class as errors, with no message - each had `DURATION SHORT RISK LEVEL HARMLESS`, a `setup` and no test method (the rest of a copied test include). The test doubles of the same include, `FOR TESTING` without DURATION / RISK LEVEL and without test methods, were not listed. abaplint green; the include was not part of the transpiled unit run'
  - 'probed 2026-12-11 against abaplint 2.120.125 with every default rule on (`abaplint -d`) on an isolated class whose test include holds one such class: no finding but `unnecessary_return`'
---

# Report a test class that has no test method

## Motivation

```abap
CLASS ltc_create_where_clause DEFINITION FINAL FOR TESTING
  DURATION SHORT
  RISK LEVEL HARMLESS.
  PRIVATE SECTION.
    DATA cut TYPE REF TO zcl_cut.
    METHODS setup.                 " no method FOR TESTING
ENDCLASS.
```

A test class that runs no test is either a leftover - the tests were deleted
or never copied - or a mistake. On a system the ABAP Unit run lists it as an
error, so a suite that is green everywhere else turns red on the first run
there, and the line names nothing that failed.

## Proposal

Report a local class `FOR TESTING` that declares `DURATION` or `RISK LEVEL`,
is not `ABSTRACT`, and has no method `FOR TESTING` - neither its own nor one
it inherits from a test class of the same include.

## Not reported

- A class `FOR TESTING` without `DURATION` and `RISK LEVEL`: a test double or
  a helper, which has no test methods by design.
- An `ABSTRACT` test class: the base of others.
- A class whose test methods are inherited from a superclass (the transpiler
  item `transpiler-unit-tests-inherited-methods` has that shape).

## Where

`packages/core/src/rules/` - a rule of its own, or a check of
`local_testclass_consistency`. **Effort:** S.
