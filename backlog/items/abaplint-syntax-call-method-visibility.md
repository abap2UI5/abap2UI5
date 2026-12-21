---
target: abaplint
title: 'check_syntax: no visibility check in CALL METHOD ref->name'
summary: 'check_syntax reports a private or protected method called as ref->name( ) from another class, but not the same call written CALL METHOD ref->name. - neither for a plain method nor for an alias; a system refuses both'
priority: medium
state: done
first_seen: 2026-12-17
upstream: abaplint/abaplint
filed: https://github.com/abaplint/abaplint/pull/5163
checked_upstream: 2026-12-17
done: 2026-12-17
evidence:
  - 'measured 2026-12-17 with @abaplint/cli 2.120.147, rule check_syntax, v750 and v702: class zcl_c with METHODS priv_plain in its PRIVATE SECTION; zcl_d calls lo->priv_plain( ) - "Method priv_plain is private and cannot be accessed" - and CALL METHOD lo->priv_plain. - no issue. The same for a private ALIASES of an interface method (CALL METHOD lo->priv_m.) while lo->priv_m( ) is reported since abaplint/abaplint#5126'
  - 'abap2UI5 keeps its two visibility gates (member-visibility-gate.mjs, testclass-visibility-gate.mjs) for the ALIASES because of this form; src/ has 51 CALL METHOD ...-> statements'
  - 'filed 2026-12-17 as abaplint/abaplint#5163 on main 923bf9648: MethodSource runs the visibility check of MethodCallChain (memberNotVisible, aliasNotVisible); 7 new tests, the 4 error cases fail without it, core suite 21240 passing. Once released and pinned, ALIASES can leave member-visibility-gate.mjs and testclass-visibility-gate.mjs'
  - 'merged 2026-12-17 10:31 as abaplint/abaplint#5163, in no release yet (latest 2.120.147); ALIASES can leave the two visibility gates once a release has it and this repository pins it'
  - 'released 2026-12-17 in @abaplint/core and @abaplint/cli 2.120.148 (git tag --contains of the merge commit)'
  - 'abap2UI5 2026-12-18: @abaplint/cli ^2.120.148; a probe project at v750 and v702 (reference, =>, attribute, CALL METHOD, test class, friends and subclasses) is reported in full, so member-visibility-gate.mjs and testclass-visibility-gate.mjs were removed'
---

# check_syntax: no visibility check in `CALL METHOD ref->name`

```abap
CLASS zcl_c DEFINITION PUBLIC.
  PRIVATE SECTION.
    METHODS priv_plain.
ENDCLASS.

" in another class:
DATA lo TYPE REF TO zcl_c.
lo->priv_plain( ).          " reported: private and cannot be accessed
CALL METHOD lo->priv_plain. " not reported - a system refuses it the same way
```

**Proposal.** The visibility check of the functional call also for the
`CALL METHOD` statement (static `CALL METHOD zcl_c=>m`, instance
`CALL METHOD ref->m`, aliases included).

**Where.** `@abaplint/core`, `abap/5_syntax/statements/call.ts` (or the
method-source handling it shares with `method_call_chain.ts`). **Effort:** S.
