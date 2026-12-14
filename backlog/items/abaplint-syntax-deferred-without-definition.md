---
target: abaplint
title: 'check_syntax: a local class DEFINITION DEFERRED that is never defined - "does not have a CLASS ... DEFINITION statement"'
summary: '`CLASS ltc_x DEFINITION DEFERRED.` in a class pool whose includes have no `CLASS ltc_x DEFINITION` does not activate; abaplint 2.120.125 reports nothing, also when the deferred class is named in a FRIENDS list'
priority: medium
state: done
done: 2026-12-11
filed: https://github.com/abaplint/abaplint/pull/5073
first_seen: 2026-12-11
checked_upstream: 2026-12-11
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/app-sql-console#90 / #91 (2026-12-11): two empty local test classes were deleted from the test include of a class; their `CLASS ... DEFINITION DEFERRED` and their entries in a `FRIENDS` list stayed in the local implementations. On a consumer system on S/4HANA the class did not activate - "CLASS LTC_... DEFINITION DEFERRED" does not have a "CLASS LTC_... DEFINITION" statement, once per class, on the DEFERRED lines. The repository''s abaplint gates were green; with `check_syntax` switched on for the test include (excluded there for its SAP types) the findings were the same before and after the fix'
  - 'probed 2026-12-11 against abaplint 2.120.125 with every default rule on (`abaplint -d`, 245 rules, check_syntax among them) on an isolated class: `CLASS ltc_removed DEFINITION DEFERRED.` in the local implementations, `ltc_removed` in the FRIENDS list of a local class, no definition in any include - no finding; the same with the second deferred class removed from the test include too'
  - 'fix filed 2026-12-11 as abaplint/abaplint#5073: check_syntax reports a local CLASS ... DEFINITION DEFERRED (not PUBLIC) with no CLASS ... DEFINITION in the includes of the class pool or the INCLUDEs a program reaches, once at the DEFERRED; names outside the errorNamespace are void and not reported, so `ltc_` needs LTC_ in the errorNamespace; 15 tests, 5 fail without the change, the full core suite passes (19899), 0 findings in 20 repositories with 144 DEFERRED statements'
  - 'review 2026-12-11: the check now reads the deferred classes from the scope (DeferredInformation carries the file and DEFERRED PUBLIC) and runs after the normal traversal instead of its own include walk; skipped on parser errors, an INCLUDE not found or a stopped traversal; full core suite passes (19912)'
  - 'abaplint/abaplint#5073 merged 2026-12-11 (not yet in a release on that day)'
---

# check_syntax: a local class DEFINITION DEFERRED that is never defined

```abap
" locals_imp
CLASS ltc_kept DEFINITION DEFERRED.
CLASS ltc_removed DEFINITION DEFERRED.          " no CLASS ltc_removed DEFINITION anywhere

CLASS lcl_helper DEFINITION FINAL CREATE PUBLIC FRIENDS ltc_kept ltc_removed.
  ...
ENDCLASS.

" testclasses: only ltc_kept
" system: "CLASS LTC_REMOVED DEFINITION DEFERRED" does not have a
"         "CLASS LTC_REMOVED DEFINITION" statement.
```

A `DEFINITION DEFERRED` promises a definition later in the same program. In
a class pool the test classes are defined in the test include and announced
in the local implementations, so deleting a test class from one include and
not the other leaves the promise without its definition, and the class pool
does not compile. abaplint accepts the deferred name as a class and lets the
`FRIENDS` list name it.

**Proposal.** `check_syntax` reports a `CLASS ... DEFINITION DEFERRED` (local,
without `PUBLIC`) for which the program - for a class pool: all its includes -
has no `CLASS ... DEFINITION`. With it, a `FRIENDS` entry that names such a
class is reported once, at the DEFERRED.

**Not reported.** `CLASS zcl_global DEFINITION DEFERRED PUBLIC` and a
deferred global class (`DEFINITION DEFERRED` of a class of the repository or
a void one, the old-release idiom for a forward reference); a local class
defined in any include of the same class pool, wherever it stands.

**Where.** `check_syntax`, at the end of the class pool, where the local
classes of all includes are known. **Effort:** S.

**Source.** abap2UI5-addons/app-sql-console#91, the activation log of a
consumer system (2026-12-11).
