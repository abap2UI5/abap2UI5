---
target: abaplint
title: 'check_syntax: a CX_NO_CHECK exception in a RAISING clause - "was not derived from either CX_STATIC_CHECK or CX_DYNAMIC_CHECK"'
summary: '`METHODS m RAISING zcx_no_check_subclass.` does not activate on 7.40 and 7.50 - "The class ... was not derived from either CX_STATIC_CHECK or CX_DYNAMIC_CHECK"; abaplint resolves the class and checks only the order of the clause, never its category'
priority: medium
state: done
done: 2026-12-08
filed: https://github.com/abaplint/abaplint/pull/4985
first_seen: 2026-12-08
checked_upstream: 2026-12-08
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/ui-toolkit#57 (2026-12-08): a user''s pull into 7.50 SP33, and of the generated 702 branch into 7.40 SP7, did not activate z2ui5_cl_utk_util_context - "The class Z2UI5_CX_UTK_UTIL_ERROR was not derived from either CX_STATIC_CHECK or CX_DYNAMIC_CHECK." z2ui5_cx_utk_util_error inherits from cx_no_check and stood in 38 RAISING clauses (methods, an interface method, test methods). The repository''s abaplint v750, ABAP Cloud and 7.02 gates (abaplint 2.120.125, check_syntax on) reported 0 issues; 670 transpiled unit tests passed'
  - 'read in abaplint 2.120.125 (cli.js, MethodDefinition): every class of MethodDefRaising is resolved and checked with findListedSuperclass (a subclass after its superclass) - the category of the class is not looked at'
  - 'abaplint/abaplint#4985 (not ours, merged 2026-12-08): check_syntax reports RAISING of CX_ROOT or a subclass of CX_NO_CHECK before 7.55. Measured 2026-12-08 with core main cf95f0f, ui-toolkit at 77b9c6b^ with its dependencies open-abap-core and abap2UI5, syntax v750: 38 check_syntax issues "RAISING Z2UI5_CX_UTK_UTIL_ERROR, only subclasses of CX_STATIC_CHECK or CX_DYNAMIC_CHECK can be declared before 7.55" in the utk files, no other check_syntax issue there'
---

# check_syntax: a CX_NO_CHECK exception in a RAISING clause

```abap
CLASS zcx_error DEFINITION PUBLIC INHERITING FROM cx_no_check FINAL CREATE PUBLIC.
ENDCLASS.

CLASS zcl_any DEFINITION PUBLIC CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS run
      RAISING
        zcx_error.
ENDCLASS.
" system (7.40 SP7, 7.50 SP33): The class "ZCX_ERROR" was not derived from
" either "CX_STATIC_CHECK" or "CX_DYNAMIC_CHECK".
```

An exception of the category CX_NO_CHECK propagates out of every procedure
without being declared, and these releases refuse a RAISING clause that names
one. abaplint resolves the class in `MethodDefRaising` and checks the order of
the clause, but not the category, so the class passes the lint and does not
activate.

**Proposal.** `check_syntax` reports a class in RAISING (of METHODS,
CLASS-METHODS, FORM, an interface method, a test method) whose class hierarchy
is known and reaches CX_NO_CHECK. Which release started to accept the clause is
not established here - measured are 7.40 SP7 and 7.50 SP33, which refuse it; a
rule bound to the configured syntax version needs that release.

**Not reported.** A subclass of CX_STATIC_CHECK or CX_DYNAMIC_CHECK; a class
whose hierarchy has a void class in it.

**Where.** `check_syntax`. **Effort:** S.

**Source.** abap2UI5-addons/ui-toolkit#57, a user's pull on a system
(2026-12-08).
