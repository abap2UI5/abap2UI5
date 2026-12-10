---
target: abaplint
title: 'strict_sql: a dynamic SELECT with INTO in front of WHERE below syntax v750'
summary: 'SELECT ... FROM (lv_table) INTO ... WHERE ... - the system warns "Possible runtime error: INTO/APPENDING clause should be at the end of the SELECT" on any release; strict_sql runs only from v750 on, so a repository that targets 7.40 SP08 gets nothing'
priority: low
state: done
done: 2026-12-10
filed: https://github.com/abaplint/abaplint/pull/5046
first_seen: 2026-12-09
checked_upstream: 2026-12-10
upstream: abaplint/abaplint
evidence:
  - 'a user''s pull of a private downstream repository into a system (2026-12-09) warned four times "Possible runtime error: INTO/APPENDING clause should be at the end of the SELECT" - all four dynamic (`FROM (lv_table)`), with INTO in front of WHERE. The repository targets 7.40 SP08 and has strict_sql on; the rule returns at once below v750 (`releaseAtLeast( ..., v750 )` in strict_sql.ts)'
  - 'the same repository at v750: strict_sql reports these four and 31 static SELECTs with INTO in front of WHERE, which the system did not warn about'
  - 'probed 2026-12-09 against abaplint 2.120.125 and 2.120.139: three SELECTs with INTO in front of WHERE (two dynamic, one static) - reported at v750, nothing at v740sp08'
  - 'abaplint/abaplint#5046 (2026-12-10): strict_sql checks INTO-last from v740sp08 for a SELECT with a dynamic table, field list or condition (a dynamic CONNECTION alone does not count); static SELECTs and the BYPASSING BUFFER/CONNECTION check stay at v750; 2 cases fail before, 3 negative cases pass in both, 19628 passing'
  - 'abaplint/abaplint#5046 merged 2026-12-10'
---

# strict_sql: a dynamic SELECT with INTO in front of WHERE below v750

```abap
SELECT SINGLE structure, paramtype FROM (lv_table) INTO (@lv_type, @lv_paramtype)
  WHERE funcname = @lv_function.
" system: Possible runtime error: INTO/APPENDING clause should be at the end of the SELECT.
```

`strict_sql` asks for INTO last and is a good rule - but it starts at syntax
v750. A repository that targets 7.40 SP08 (where INTO last is already
allowed) and runs on a newer system gets the warning from the system for a
**dynamic** SELECT and nothing from abaplint. A static SELECT with INTO in
front of WHERE draws no warning there, so lowering the release gate for all
of them would report more than the system does.

**Proposal.** Run the INTO-last check of `strict_sql` from v740sp08 on for a
SELECT with a dynamic part (a `( ... )` table, field list or WHERE), the case
the system reports as a possible runtime error; keep v750 for the rest.

**Not reported.** A static SELECT below v750; anything below v740sp08,
where INTO last does not parse.

**Where.** `strict_sql`. **Effort:** S.

**Source.** A private downstream repository, a user's pull on a system
(2026-12-09).
