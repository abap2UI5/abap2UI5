---
target: abaplint
title: 'forbidden_types: a mode that refuses every dictionary type except the ones named'
summary: 'a name list cannot say "no dictionary types except string_table and timestampl" - it would have to enumerate the dictionary; the rule knows where a type comes from and could refuse by origin, with switches for type groups and system fields'
priority: low
state: open
checked_upstream: 2026-12-14
first_seen: 2026-12-03
upstream: abaplint/abaplint
evidence:
  - 'counted 2026-12-03 in abap2UI5 src (text search for TYPE <name>, vendored packages left out): next to built-in, local and class-based types the framework names string_table (77), timestampl (23), timestamp (9), int1, int2 and one xsdboolean from the dictionary, and abap_bool (221), abap_component_tab (5), abap_attrdescr_tab (2) from the type group - a list short enough to write down, and nothing holds the code to it'
  - 'abaplint/abaplint#4928 (opened 2026-12-03) is the name list this builds on; the mode is not part of it'
  - 'checked 2026-12-14: forbidden_types exists (#4928, released 2.120.136) with the option check (name patterns) only; the dictionary / allowed / typeGroups / systemFields mode is missing'
---

# `forbidden_types`: no dictionary types

Builds on the name list of `forbidden_types` (`abaplint-forbidden-types`).

A repository that keeps its types in classes and interfaces wants the
opposite list: every type **from the dictionary** is refused, except the few
it names. A name list cannot say that - it would have to enumerate the
dictionary. The rule can, because after the syntax run it knows where a type
comes from:

| Origin | Example | In this mode |
|---|---|---|
| built-in ABAP type, generic type | `i`, `string`, `decfloat34`, `any`, `clike` | never reported |
| local type (`TYPES` in the program or class) | `ty_s_row` | never reported |
| type of a global class or interface, the class itself | `zif_x=>ty_row`, `REF TO cl_abap_typedescr` | never reported |
| type group | `abap_bool`, `abap_component_tab` | option, default not reported |
| dictionary: data element, structure, table, table type, view, CDS entity | `timestampl`, `syst`, `string_table` | reported unless allowed |

```jsonc
"forbidden_types": {
  "dictionary": true,
  "allowed": ["^string_table$", "^timestampl?$"],
  "typeGroups": false,     // true: a type-group type counts as dictionary
  "systemFields": false    // true: TYPE sy-uname / syst-datum is reported too
}
```

- `check` and `dictionary` combine: a name in `check` is refused whatever its
  origin, `allowed` only lifts the dictionary ban.
- A void type has no known origin. With `dictionary` on it is reported as
  well (the cautious reading) - `unknown_types` usually has it already.
- A component reference (`TYPE zs_row-field`, `TYPE sy-uname`) is a use of the
  structure it names.

Open points for whoever writes it:

- `int1` and `int2` - dictionary names for types ABAP has no keyword for.
  Where abaplint files them decides whether they need an `allowed` entry.
- Whether this is an option here or a rule of its own (`no_dictionary_types`).
  The walk over the references is the same, the decision differs (a name
  against an origin); one rule with an option is the smaller surface.

## Must not report

- Anything in the first three rows of the table, whatever its name.
- A reference inside a dependency.

**Where.** `forbidden_types`, or a rule of its own on the same reference walk.
**Effort:** M.
