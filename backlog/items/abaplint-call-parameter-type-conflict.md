---
target: abaplint
title: 'Report actual parameters incompatible with a function module''s formal parameter'
summary: 'string passed to a CHAR formal, the wrong length - CALL_FUNCTION_CONFLICT_TYPE / CX_SY_DYN_CALL_ILLEGAL_TYPE at runtime'
priority: medium
state: done
done: 2026-12-12
filed: https://github.com/abaplint/abaplint/pull/5082
first_seen: 2026-10-11
checked_upstream: 2026-12-12
upstream: abaplint/abaplint
evidence:
  - 'abapGit/abapGit 7ecea07 (#5906, 702), 68ec17a (#3686), 9a85ff4 (#6272), 18cf907 (#7162); abap2UI5/abap2UI5 04958e0 (#1083)'
  - 'abap2UI5-addons/table-maintenance 2f6d2e3 (2026-11-25): ENQUEUE_E_TABLE called by name with VARKEY as a C250 field failed on S/4 816 - the formal is RSTABLE-VARKEY; abaplint was green. abap2UI5-addons/popups z2ui5_cl_popup_context passes a local rebuild of SHLP_DESCR (ty_shlp_descr) to F4IF_EXPAND_SEARCHHELP - the same shape, not yet seen failing'
  - 'the 2026-10-11 harvest (other linters, 18 ABAP repositories'' fix history, the abaplint tracker): checked against abaplint 2.120.74 - most examples probed with every rule on, the rest against the rule sources; no rule covers the shape'
  - 'abaplint/abaplint#5082 (2026-12-11): check_syntax compares actual and formal parameters for a CALL FUNCTION of a function module in the registry; the 4 error tests fail on main, the full core suite passes (19961)'
  - 'abaplint/abaplint#5082 reworked 2026-12-12 on the maintainer''s yes: a new rule function_parameter_type instead of check_syntax (check_syntax unchanged); literals and expressions as actuals are no longer checked; 7 rule tests, the full core suite passes (20011)'
  - 'abaplint/abaplint#5082 merged 2026-12-12 as the rule function_parameter_type; not in a release yet, the latest is 2.120.144'
---

# Report actual parameters incompatible with a function module's formal parameter

```abap
CALL FUNCTION 'Z_SET' EXPORTING iv_name = lv_string.   " formal TYPE char30
```

**Proposal.** With function module signatures from the DDIC dependencies, report incompatible actual parameters.

**Not reported.** Generic formals.

**Where.** a new rule (or an option of the closest existing one). **Effort:** L.

**Source.** abapGit, abap2UI5 fix history.
