---
target: abaplint
title: 'check_syntax: a component named SPACE in a CONSTANTS structure is a syntax error'
summary: 'CONSTANTS: BEGIN OF cs_type, ..., space TYPE string VALUE `SPACE`, END OF cs_type. - the system reads the built-in constant and stops with "," expected after "STRING", which cancels every class that uses the constant; abaplint reports nothing'
priority: high
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4959
first_seen: 2026-11-30
checked_upstream: 2026-12-06
upstream: abaplint/abaplint
evidence:
  - 'abap-util/technical-api#147: a user''s pull (2026-11-30) refused zabaputil_cl_pdf_form at its public section with "," expected after "STRING" and "Compilation was canceled", together with a warning on the same line: "space" is not supported as a constant within structures in the OO context - the component `space TYPE string VALUE `SPACE`,` of the constant structure cs_type. The same pull reported the identical error for every class that uses the form (zabaputil_cl_pdf_source, _reader, _font_ttf) and for the four classes of a downstream copy (abap2UI5-addons/pdf-forms#15). Renamed to `spacer`'
  - 'probed 2026-11-30 against abaplint 2.120.127, every rule on from `abaplint --default`, a control finding firing: the structure above - no finding from any rule'
  - 'searched abaplint/abaplint issues 2026-11-30 for "space constant structure": nothing on this'
  - 'fix ready on fork branch oblomov-dev/fork-abaplint constants-component-space (85169a4, 2026-12-06), opened as abaplint/abaplint#4959: structures/constants.ts reports a component SPACE when the scope is OO; 6 tests; over abap2UI5, samples, abap2UI5-ext, open-abap-core and an older abap-util checkout it finds exactly zabaputil_cl_pdf_form line 74, the class of the case above'
---

# check_syntax: a component named SPACE in a CONSTANTS structure is a syntax error

```abap
CONSTANTS:
  BEGIN OF cs_type,
    text  TYPE string VALUE `TEXT`,
    space TYPE string VALUE `SPACE`,   " system: "," expected after "STRING"
  END OF cs_type.
```

The system refuses the declaration: *"space" is not supported as a constant
within structures in the OO context* (a warning), then *"," expected after
"STRING"* and *Compilation was canceled* (errors). The class does not
activate, and neither does any class that uses it - in the case above five
classes failed at the same line of another class. abaplint accepts it.

`space` is the predefined constant; inside a `BEGIN OF ... END OF` of
`CONSTANTS` (and, by the message, of anything in the OO context) the kernel
does not let a component take that name. Not verified: whether `me` or other
predefined names behave the same - the case that happened is `space`.

**Proposal.** In `check_syntax`, report a component named `space` in a
structure declared with `CONSTANTS` (and `DATA`/`TYPES` if they behave the
same - to be confirmed on a system before widening).

**Not reported.** `space` as a value (`VALUE space`), as a component of a
DDIC structure, and a name that merely contains it (`spacer`, `space_h`).

**Where.** `check_syntax` (structure components). **Effort:** S.

**Source.** abap-util, a user's pull on a system (2026-11-30).
