---
target: abaplint
title: 'check_syntax: PARAMETER-TABLE and EXCEPTION-TABLE in RFC before 7.57'
summary: 'CALL FUNCTION ... DESTINATION with PARAMETER-TABLE or EXCEPTION-TABLE does not activate before 7.57 ("Use of PARAMETER-TABLE and EXCEPTION-TABLE is not allowed in RFC and bgRFC"), and check_syntax reported nothing'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5167
done: 2026-12-17
first_seen: 2026-12-17
upstream: abaplint/abaplint
evidence:
  - 'seen on 7.40 and 7.50 in abap2UI5-addons/ui-toolkit#73 with every abaplint gate green; the ABAP keyword documentation lists the two additions for the sRFC parameter list from 7.57 on'
  - 'merged 2026-12-17 13:38 as abaplint/abaplint#5167 (filed from another session): check_syntax reports "PARAMETER-TABLE and EXCEPTION-TABLE in RFC require 7.57" below 7.57, not for Cloud and open-abap; a local dynamic call and RFC with a static parameter list stay as they are; in no release yet (latest 2.120.147)'
  - 'released 2026-12-17 in @abaplint/core and @abaplint/cli 2.120.148 (git tag --contains of the merge commit)'
---

# check_syntax: PARAMETER-TABLE and EXCEPTION-TABLE in RFC before 7.57

```abap
CALL FUNCTION 'Z_REMOTE' DESTINATION lv_dest
  PARAMETER-TABLE lt_params
  EXCEPTION-TABLE lt_exceptions.
```

does not activate before 7.57. Reported by `check_syntax` from
abaplint/abaplint#5167 on.
