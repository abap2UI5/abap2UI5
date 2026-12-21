---
target: abaplint
title: 'Report database writes, COMMIT, SUBMIT and RFC in FOR TESTING classes'
summary: 'tests that write to the database or commit change shared system data and are flaky; ATC reports them'
priority: low
state: done
filed: https://github.com/abaplint/abaplint/pull/5227
done: 2026-12-21
first_seen: 2026-10-11
checked_upstream: 2026-12-21
upstream: abaplint/abaplint
evidence:
  - 'the 2026-10-11 harvest (other linters, 18 ABAP repositories'' fix history, the abaplint tracker): checked against abaplint 2.120.74 - most examples probed with every rule on, the rest against the rule sources; no rule covers the shape'
  - 'abaplint/abaplint#5227 (opened 2026-12-21): new rule unit_test_side_effects - INSERT/UPDATE/MODIFY/DELETE on database tables, COMMIT/ROLLBACK WORK and CONNECTION, option submitAndRfc (SUBMIT, CALL TRANSACTION, CALL FUNCTION DESTINATION), option onlyRiskLevelHarmless; files using cl_osql_test_environment / cl_cds_test_environment skipped. Not covered: DELETE dbtab FROM wa (parsed as an itab statement), COMMIT ENTITIES. 40 tests'
  - 'abaplint/abaplint#5227 merged 2026-12-21; not yet in a release (2.120.150 is the latest)'
  - 'abaplint/abaplint#5227 released in 2.120.151 (2026-12-21)'
---

# Report database writes, COMMIT, SUBMIT and RFC in FOR TESTING classes

```abap
METHOD test_save.
  INSERT ztab FROM ls.
  COMMIT WORK.
ENDMETHOD.
```

**Proposal.** In FOR TESTING classes report INSERT/UPDATE/MODIFY/DELETE on database tables, COMMIT WORK, SUBMIT, CALL TRANSACTION, CALL FUNCTION … DESTINATION.

**Not reported.** Classes that set up cl_osql_test_environment or cl_cds_test_environment.

**Where.** a new rule (or an option of the closest existing one). **Effort:** S.
