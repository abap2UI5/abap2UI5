---
target: open-abap
title: 'runtime: comparing a text that is no number with a number answers false - a system ends in CONVT_NO_NUMBER'
summary: '`IF a = b` with generic operands, a text `LH` against the number 100: the runtime answers false; a system converts the text for the comparison and ends in the runtime error CONVT_NO_NUMBER, also inside TRY ... CATCH cx_root'
priority: medium
state: done
done: 2026-12-11
filed: https://github.com/abaplint/transpiler/pull/2349
first_seen: 2026-12-10
checked_upstream: 2026-12-11
upstream: abaplint/transpiler
evidence:
  - 'abap-util/technical-api#181 (2026-12-10): a unit test ended on a consumer system on S/4HANA with CONVT_NO_NUMBER `"LH" cannot be interpreted as a number` - a method compares every component of a structure with a value (`TRY. result = xsdbool( a = b ). CATCH cx_root.`, both `TYPE any`), and the first component was a text. Green in the transpiled unit run'
  - 'measured 2026-12-10 with @abaplint/runtime 2.14.41 and open-abap-core 73e0289: the example below answers false, the CATCH is not reached'
  - 'abaplint/transpiler#2349 (opened 2026-12-11): a text that is no number against i, int8, p, f or decfloat34 raises the non-catchable CONVT_NO_NUMBER in every comparison operator; 128 tests, 113 failed before. Left open: empty string = p 0 answers false (separate bug in the generic eq path)'
  - 'abaplint/transpiler#2349 merged 2026-12-11 (not yet in a release on that day)'
---

# A text against a number: false in the runtime, a runtime error on a system

```abap
METHODS is_equal
  IMPORTING a             TYPE any
            b             TYPE any
  RETURNING VALUE(result) TYPE abap_bool.

METHOD is_equal.
  TRY.
      IF a = b.
        result = abap_true.
      ENDIF.
    CATCH cx_root.
      " neither runtime nor system gets here
  ENDTRY.
ENDMETHOD.

is_equal( a = `LH` b = 100 ).
" transpiled: abap_false
" system:     runtime error CONVT_NO_NUMBER
```

For a comparison of a character-like operand with a numeric one the kernel
converts the text to the numeric type. A text that is no number fails that
conversion, and inside a comparison the failure is not the catchable
`CX_SY_CONVERSION_NO_NUMBER` an assignment raises but the runtime error. The
runtime compares without failing, so a generic "is equal" is tested green and
takes down the first system run that meets mixed data.

`runtime-returning-conversion-catchable` is the sibling case: a conversion
the runtime makes catchable that a system does not.

## The change

In the comparison operators, when one operand is character-like (`c`,
`string`) and the other numeric (`i`, `int8`, `p`, `f`, `decfloat`), convert
the text as the assignment does and end in a non-catchable runtime error
(`CONVT_NO_NUMBER`) when it is no number.

What the change must NOT touch: two character-like operands, a text that is
a number (`'100' = 100` is true), and the assignment `num = text`, which
stays the catchable exception.
