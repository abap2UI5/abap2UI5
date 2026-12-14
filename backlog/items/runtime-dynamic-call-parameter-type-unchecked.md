---
target: open-abap
title: 'runtime: a dynamic method call takes an actual parameter of another type - a system raises CX_SY_DYN_CALL_ILLEGAL_TYPE'
summary: '`CALL METHOD (class)=>(meth) EXPORTING iv = lv_c10` for a formal typed `string` runs transpiled and converts; on a system a dynamic call does not convert its actual parameters and raises CX_SY_DYN_CALL_ILLEGAL_TYPE - behind a CATCH cx_root every hash of a utility class failed there'
priority: high
state: done
done: 2026-12-11
filed: https://github.com/abaplint/transpiler/pull/2344
first_seen: 2026-12-10
checked_upstream: 2026-12-11
upstream: abaplint/transpiler
evidence:
  - 'abap-util/technical-api#181 (2026-12-10): three hash methods called CL_ABAP_MESSAGE_DIGEST / CL_ABAP_HMAC by name with the algorithm in a `c LENGTH 10` field (the formal is `string`). On a consumer system on S/4HANA every call ended in the method''s own error text - 14 unit tests of a consumer (abap-util/abap-pdf) failed with it - while the sibling method that declares the algorithm as `string` passed on the same system. The exception itself was swallowed by the CATCH cx_root around the call, so the cause is read from that difference; the transpiled unit run was green'
  - 'measured 2026-12-10 with @abaplint/runtime 2.14.41 and open-abap-core 73e0289: the example below returns `MD5`, no exception'
  - 'fix filed 2026-12-11 as abaplint/transpiler#2344: a dynamic method name checks the EXPORTING actuals that are variables, components or field symbols against an IMPORTING formal of an elementary type (c, n, x, p, i, int8, string, xstring, f, d, t; length for c/n/x, length and decimals for p) from the class METHODS description and raises CX_SY_DYN_CALL_ILLEGAL_TYPE; generic formals, literals, constants, CHANGING and unknown signatures untouched; 16 tests, 11 fail without the change, same failure set in the full suite'
  - 'abaplint/transpiler#2344 merged 2026-12-11'
---

# A dynamic method call does not check the type of its actual parameters

```abap
CLASS-METHODS take_string
  IMPORTING iv            TYPE string
  RETURNING VALUE(result) TYPE string.

DATA lv_c TYPE c LENGTH 10 VALUE 'MD5'.
TRY.
    CALL METHOD ('ZCL_PROBE')=>('TAKE_STRING')
      EXPORTING iv     = lv_c
      RECEIVING result = lv_result.
    " transpiled: lv_result = `MD5`
  CATCH cx_sy_dyn_call_illegal_type.
    " system: here
ENDTRY.
```

In a static call the syntax check refuses a `c` field for a formal typed
`string`. In a dynamic call the same check runs when the statement does, and
fails as `CX_SY_DYN_CALL_ILLEGAL_TYPE`. The runtime performs no check, so code
that calls an API by name - which is how portable code reaches a class that
is not on every release - is green in every transpiled test with a type the
system refuses.

## The change

In the dynamic `CALL METHOD`, compare each actual parameter with the formal
it is bound to, where the called method's signature is known to the runtime,
and raise `CX_SY_DYN_CALL_ILLEGAL_TYPE` when a fully typed formal gets a
data object of another type (at least: `c`/`n`/`string` mixed, a different
length, a number for a text).

What the change must NOT touch: generic formals (`any`, `clike`, `csequence`,
`simple`, `numeric`, `data`), literals where the static call accepts them,
and calls of a method whose signature the runtime does not have.
