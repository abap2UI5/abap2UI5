---
target: abaplint
title: 'modify_only_own_db_tables: judge a dynamic table name that is a literal or a constant by its value'
summary: 'DELETE FROM (`T000`) passes with reportDynamic off, DELETE FROM (`ZTAB`) fails with it on - the name is known statically in both, the rule looks only at "dynamic or not"'
priority: high
state: open
checked_upstream: 2026-12-14
first_seen: 2026-12-01
evidence:
  - 'a downstream app repository switched the rule on (2026-12-01): four findings, one of them a dynamic MODIFY (iv_tabname) in a generic save method whose six callers each pass the literal name of a table of the repository. The rule cannot tell it from a foreign write; to keep the rule on, the whole file went into `exclude`, which also hides the next foreign write in that class'
  - 'probed 2026-12-01 against abaplint 2.120.125, every rule on from `abaplint --default`, ownTables `^[yz]`, a control finding firing (DELETE FROM t000): with reportDynamic true DELETE FROM (`ZPROBE_TAB`) and DELETE FROM (gc_own) with gc_own VALUE `ZPROBE_TAB` are reported; with reportDynamic false DELETE FROM (`T000`) and DELETE FROM (gc_foreign) with gc_foreign VALUE `T000` are not'
  - 'probed 2026-12-26 on 2.120.154 with every rule on, a control finding firing: `DELETE FROM (`T000`)` with reportDynamic false and ownTables `^[yz]` - no finding'
---

# modify_only_own_db_tables: judge a dynamic table name that is a literal or a constant by its value

```abap
CONSTANTS gc_own     TYPE string VALUE 'ZTAB'.
CONSTANTS gc_foreign TYPE string VALUE 'T000'.

DELETE FROM ('ZTAB') WHERE ...        " reportDynamic true:  reported - an own table
DELETE FROM (gc_own) WHERE ...        " reportDynamic true:  reported - an own table
DELETE FROM ('T000') WHERE ...        " reportDynamic false: NOT reported - a foreign table
DELETE FROM (gc_foreign) WHERE ...    " reportDynamic false: NOT reported - a foreign table
```

The rule treats `(...)` as one case: with `reportDynamic` it reports every
dynamic table name, without it none. Where the name in the parentheses is a
character literal, or a constant whose `VALUE` is one, the table is known as
well as in the static form - and both settings then answer wrong: one reports
a write to an own table, the other lets a write to a foreign table through.
The second is the one that matters: a repository that switches
`reportDynamic` off because of its generic save methods loses the check for
exactly the statement a dynamic name is sometimes written for.

**Proposal.** For `DeleteDatabase`, `UpdateDatabase`, `InsertDatabase` and
`ModifyDatabase` with a dynamic table name:

1. the name is a character literal: test its value against `ownTables` like a
   static name - report a foreign one whatever `reportDynamic` says, report
   an own one never;
2. the name is a constant (`CONSTANTS`, also of the class or of another class
   or interface) with a literal `VALUE`: the same, by that value;
3. anything else (a variable, a parameter, a string template with an
   expression): as today, by `reportDynamic`.

**Not reported.** A literal or a constant that names an own table. A dynamic
name the rule cannot evaluate when `reportDynamic` is false.

**Not solved by this.** The case of the evidence itself: a parameter whose
callers all pass a literal. That needs the call sites, and a rule should not
follow them. What would help there is a way to accept one statement - today
the rule has no pseudo comment, and `exclude` takes a file, so one accepted
statement switches the rule off for every statement of its class. A pseudo
comment for this rule would let a repository keep `reportDynamic` on and name
the generic save method as the one place it stands for - the same wish as
`abaplint-db-operation-in-loop-pseudo-comment` has for its rule.

**Where.** `modify_only_own_db_tables`: the branch that tests
`Expressions.Dynamic` reads the literal, or resolves the constant through the
syntax scope the rule already builds for a static name. **Effort:** S for the
literal, M with constants.

**Source.** A downstream app repository, switching the rule on (2026-12-01).
