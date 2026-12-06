---
target: abaplint
title: 'check_syntax: PARAMETER-TABLE and EXCEPTION-TABLE take a variable, not a constructor expression'
summary: 'CALL METHOD (cls)=>(meth) PARAMETER-TABLE VALUE abap_parmbind_tab( ... ) and CALL FUNCTION fm ... EXCEPTION-TABLE VALUE abap_func_excpbind_tab( ... ) parse in abaplint - the system refuses both with "." or "EXCEPTION-TABLE ..." expected after "VALUE"'
priority: high
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4960
first_seen: 2026-11-30
checked_upstream: 2026-12-06
upstream: abaplint/abaplint
evidence:
  - 'abap-util/technical-api#147: a user''s pull (2026-11-30) refused zabaputil_cl_util_context->rfc_ping (twice), ->mime_read and ->mime_save with "." or "EXCEPTION-TABLE ..." expected after "VALUE" - four CALL METHOD ... PARAMETER-TABLE VALUE abap_parmbind_tab( ... ), green in abaplint at v750, v702 (downport) and ABAP Cloud'
  - 'abap-util/business-api#22: the same pull refused zabaputil_cl_bus_ewm_wt->call_with_rows and zabaputil_cl_bus_qm_insp_lot->set_usage_decision with "." expected after "VALUE" - CALL FUNCTION ... PARAMETER-TABLE lt_param EXCEPTION-TABLE VALUE abap_func_excpbind_tab( ( name = ''OTHERS'' value = 99 ) )'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, an isolated project with a control finding firing (an undefined variable, check_syntax): both shapes - no finding from any rule'
  - 'searched abaplint/abaplint issues 2026-11-30 for PARAMETER-TABLE and EXCEPTION-TABLE: nothing on this'
  - 'fix with tests on the fork branch oblomov-dev/fork-abaplint parameter-table-data-object, 2026-12-06: check_syntax reports an operand of PARAMETER-TABLE or EXCEPTION-TABLE that is not a field chain (optionally dereferenced), in the dynamic CALL METHOD and CALL FUNCTION; the PR is not opened yet'
---

# check_syntax: PARAMETER-TABLE and EXCEPTION-TABLE take a variable, not a constructor expression

```abap
CALL METHOD (lv_class)=>(`GET_API`)
  PARAMETER-TABLE VALUE abap_parmbind_tab( ( name  = `R_API`
                                             kind  = cl_abap_objectdescr=>receiving
                                             value = REF #( lo_api ) ) ).
" system: "." or "EXCEPTION-TABLE ..." expected after "VALUE"

CALL FUNCTION lv_name
  PARAMETER-TABLE lt_param
  EXCEPTION-TABLE VALUE abap_func_excpbind_tab( ( name = 'OTHERS' value = 99 ) ).
" system: "." expected after "VALUE"
```

`PARAMETER-TABLE ptab` and `EXCEPTION-TABLE etab` of a dynamic `CALL METHOD`
and of `CALL FUNCTION` are not operand positions for expressions: the kernel
expects a data object (a variable, a field symbol, a dereference). A
constructor expression there is a syntax error, so the class does not
activate. abaplint's statement parser accepts any expression after both
keywords, and no rule looks at it.

The fix in the code is always the same: build the table in a variable first.

```abap
DATA(lt_param) = VALUE abap_parmbind_tab( ( ... ) ).
CALL METHOD (lv_class)=>(`GET_API`)
  PARAMETER-TABLE lt_param.
```

**Proposal.** Restrict the operand after `PARAMETER-TABLE` and
`EXCEPTION-TABLE` (in `CallFunction`, `CallTransformation` is not affected,
and the dynamic `Call`/`CallMethod` forms) to a target - a field, a field
symbol, a dereference, a component - so the parser refuses `VALUE #( )`,
`NEW`, `CONV`, `COND`, `SWITCH`, `REF`, `CORRESPONDING` and a functional
method call there. If the parser has to stay lenient, the same check in
`check_syntax`.

**Not reported.** A variable, a field symbol, `lr_tab->*`, `ls_s-tab`.

**Where.** The statement structures of `CALL FUNCTION` and `CALL METHOD`
(dynamic), or `check_syntax`. **Effort:** S.

**Source.** abap-util and business-api, a user's pull on a system (2026-11-30).
