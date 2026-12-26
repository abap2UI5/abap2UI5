---
target: abaplint
title: 'RAP behavior pools: rules that report what the RAP runtime calls or prescribes'
summary: 'unused_methods, unused_variables, check_abstract, fully_type_constants, select_single_full_key and unused_ddic report correct code of a behavior pool; a repository has to exclude the files from each rule'
priority: high
state: open
first_seen: 2026-12-26
upstream: abaplint/abaplint
evidence:
  - 'probed 2026-12-26 on 2.120.154 by lifting the excludes of a sample repository with RAP objects: unused_methods 27 findings, check_abstract 5, fully_type_constants 4, unused_variables 2, select_single_full_key 2, unused_ddic 1'
  - 'the upstream tracker was not searched (not reachable from the session that found it) - search before filing'
---

# False positives in a behavior pool

| Rule | Reports | Why it is correct |
|---|---|---|
| `unused_methods` | handler and saver methods (`FOR MODIFY`, `FOR READ`, `FOR ... FEATURES`, `FOR ... AUTHORIZATION`) | the RAP runtime calls them |
| `unused_variables` | `REQUEST requested_features RESULT result` of these methods | the signature is prescribed |
| `check_abstract` | `ABSTRACT FINAL ... FOR BEHAVIOR OF` | the form of a behavior pool |
| `fully_type_constants` | `DATA failed TYPE RESPONSE FOR FAILED EARLY ...` | the type is complete |
| `select_single_full_key` | `SELECT SINGLE MAX( ... )` without `GROUP BY` | an aggregate gives exactly one row |
| `unused_ddic` | a draft table named only in the behavior definition | `draft table` uses it |

**Proposal:** one pull request per rule. Skip methods declared with a RAP
operation, classes with `FOR BEHAVIOR OF`, aggregates without `GROUP BY`, and
count a `draft table` as a use.

## Must not change

An unused private method of a handler class without a RAP addition, a
`SELECT SINGLE` of plain columns without the full key, and an abstract final
class that is no behavior pool are still reported.
