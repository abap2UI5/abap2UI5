---
target: abaplint
title: 'check_syntax: the formatting option NUMBER = needs a numeric operand - refused for a field symbol TYPE any'
summary: '|{ <number> NUMBER = USER }| with FIELD-SYMBOLS <number> TYPE any is refused on the system ("Format directive NUMBER cannot be applied to the embedded expression") - the kernel checks the static type; abaplint reports nothing'
priority: medium
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4979
first_seen: 2026-11-30
checked_upstream: 2026-11-30
upstream: abaplint/abaplint
evidence:
  - 'abap-util/technical-api#147 and abap2UI5-addons/pdf-forms#15: a user''s pull (2026-11-30) refused zabaputil_cl_util_context->conv_get_text_by_user (and its renamed copy in pdf-forms) with "Format directive "NUMBER" cannot be applied to the embedded expression" - the field symbol points at a CREATE DATA ... TYPE p LENGTH 16 DECIMALS n, but is typed TYPE any. Typed TYPE p, it activates'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: `result = |{ <number> NUMBER = USER }|.` with <number> TYPE any - no finding'
  - 'searched abaplint/abaplint issues 2026-11-30 for "NUMBER = USER": nothing on this'
  - 'filed 2026-12-06 as abaplint/abaplint#4979 (NUMBER = on an operand typed any, data, simple, clike or csequence); a check_syntax build of the branch reports only the refused statement in the history of abap-util across the 15 ecosystem repositories'
  - 'merged 2026-12-06 as abaplint/abaplint#4979'
---

# check_syntax: NUMBER = needs a numeric operand

```abap
DATA lr_number TYPE REF TO data.
FIELD-SYMBOLS <number> TYPE any.
CREATE DATA lr_number TYPE p LENGTH 16 DECIMALS 2.
ASSIGN lr_number->* TO <number>.
result = |{ <number> NUMBER = USER }|.
" system: Format directive "NUMBER" cannot be applied to the embedded expression
```

The formatting options of an embedded expression are checked against the
**static** type of the operand. `NUMBER =` is allowed for numeric types only;
a field symbol `TYPE any` (or `data`, `simple`, `clike`, a character type) is
refused even when it points at a number at runtime. `TYPE p`, `TYPE numeric`,
`TYPE decfloat34` activate. abaplint accepts any operand.

The same kernel check applies to the other type-bound options - `DECIMALS`,
`SIGN`, `EXPONENT`, `ZERO`, `STYLE`, `CURRENCY` (numeric), `DATE =` (type d),
`TIME =` (type t), `TIMESTAMP =` / `TIMEZONE =` (a time stamp). Only `NUMBER`
is the case that happened; the others are listed so a rule can cover the
family, to be confirmed one by one.

**Proposal.** In `check_syntax`, for an embedded expression with `NUMBER =`,
report an operand whose static type is not numeric (including the generic
`any`, `data`, `simple`, `clike`, `csequence`).

**Not reported.** A numeric operand, a generic numeric field symbol (`TYPE p`,
`TYPE numeric`, `TYPE decfloat`), an arithmetic expression as operand.

**Where.** `check_syntax`, string templates. **Effort:** S-M.

**Source.** abap-util and its copy in pdf-forms, a user's pull (2026-11-30).
