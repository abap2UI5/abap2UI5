---
target: abaplint
title: 'Report "#EC CI_SUBRC where sy-subrc is checked right after the statement'
summary: 'the pseudo comment silences check_subrc / the extended check for a sy-subrc that is in fact read - it is noise that hides a real finding once the check moves'
priority: low
state: done
done: 2026-12-29
filed: https://github.com/abaplint/abaplint/pull/5327
first_seen: 2026-10-12
checked_upstream: 2026-12-24
upstream: abaplint/abaplint
evidence:
  - 'probed 2026-10-12 against abaplint main after v2.120.75 with every default rule on (Config.getDefault, v750): no rule reports the bad example'
  - 'checked 2026-12-14 against abaplint main bc7814cf3: unnecessary_pragma reports ##SUBRC_OK when sy-subrc is checked; the pseudo comment "#EC CI_SUBRC is not handled'
  - 'filed 2026-12-24 as abaplint/abaplint#5327, unnecessary_pragma also reports the pseudo comment, with a quick fix: six findings in abapGit, all with the check in the next statement'
  - 'abaplint/abaplint#5327 merged 2026-12-29; a check by ASSERT is exempt, since the check in abapOpenChecks does not count it'
---

# Report "#EC CI_SUBRC where sy-subrc is checked right after the statement

The pseudo comment says "sy-subrc deliberately not checked" while the next statement checks it.

```abap
READ TABLE lt INDEX 1 TRANSPORTING NO FIELDS. "#EC CI_SUBRC
IF sy-subrc <> 0.
```

**Proposal.** Report "#EC CI_SUBRC (and ##SUBRC_OK) on a statement whose sy-subrc check_subrc would see as checked; quick fix removes it. Natural home: an option of unnecessary_pragma.

**Not reported.** Statements whose sy-subrc is not read.

**Where.** a new rule (or an option of the closest existing one). **Effort:** S.
