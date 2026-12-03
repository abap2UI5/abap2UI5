---
target: abaplint
title: 'forbidden_types: refuse configured type names, known or void'
summary: 'forbidden_statement has no counterpart for types - forbidden_void_type reports void references only, so with a dependency loaded TYPE boolean / char1 / xsdboolean / int4 cannot be refused by any rule, and "no dictionary types except these" cannot be said at all; abap2UI5 uses a generic_regex line pattern for the first and a convention for the second'
priority: low
state: open
first_seen: 2026-12-03
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 abaplint.jsonc, generic_regex: a line pattern over TYPE <name> stands in for the missing rule, with a self-made "#EC BOOL_OK marker for the one accepted declaration'
  - 'probed 2026-12-03 with abaplint 2.120.125 and the steampunk-2305-api-intersect-702 dependency: forbidden_void_type with ^boolean$, ^char1$, ^xfeld$, ^xsdboolean$ in check reports nothing for DATA x TYPE boolean etc. - the dependency defines them, so the references are not void'
  - 'the same run: every entry of the existing forbidden_void_type list that the dependency defines (flag, int4, stringtab, ...) is equally silent - the list reads as a ban and decides nothing for those names'
  - 'counted 2026-12-03 in abap2UI5 src (text search for TYPE <name>, vendored packages left out): next to built-in, local and class-based types the framework names string_table (77), timestampl (23), timestamp (9), int1, int2 and one xsdboolean from the dictionary, and abap_bool (221), abap_component_tab (5), abap_attrdescr_tab (2) from the type group - a list short enough to write down, and nothing holds the code to it'
  - 'read in the rule source (forbidden_void_type.js, 2.120.125): only ReferenceType.VoidType, TableVoidReference and ObjectOrientedVoidReference are matched'
---

# `forbidden_types`: the counterpart of `forbidden_statement`

A repository can say "no `READ TABLE` here" with `forbidden_statement`. It
cannot say "no `TYPE boolean` here". The closest rule, `forbidden_void_type`,
matches void references only - and whether a type is void depends on the
dependencies of the run, not on the repository's intent.

## Current behaviour

```jsonc
"forbidden_void_type": { "check": ["^boolean$", "^int4$"] }
```

```abap
DATA lv_a TYPE boolean.   " reported without dependencies, silent with them
DATA lv_b TYPE int4.      " the same
```

Loading a dependency - the recommended setup, and what `unknown_types` needs -
turns the configured ban off for every name the dependency defines, without a
message. A list written before the dependency was added keeps looking like a
rule.

The workaround is `generic_regex` over raw lines: it matches comments and
string literals too, and misses a type that stands on the next line.

## Proposal

A rule `forbidden_types`, configured like `forbidden_void_type`:

```jsonc
"forbidden_types": { "check": ["^boolean$", "^xsdboolean$", "^char1$"] }
```

- Matches every type reference the syntax run resolves - `TYPE`, `TYPE REF
  TO`, `TYPE ... TABLE OF`, `LIKE` is out (it names data, not a type) - in
  declarations, signatures, `CAST` / `CONV` / `NEW` / `VALUE` and inline
  declarations alike, **void or known**.
- Case-insensitive regular expressions against the type name, as today.
- A pseudo comment (`"#EC FORBIDDEN_TYPE`, or a configurable one) that accepts
  one statement, so a deliberate use does not cost a file exclude.

Alternatively an option on the existing rule (`"alsoKnown": true`) - the
smaller change, but the rule name then says "void" for a check that is not.

## Second mode: no dictionary types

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

- A repository's own type whose name merely contains an entry: the patterns
  are the author's, anchoring (`^...$`) is theirs to write.
- The component or domain behind a type: `TYPE zs-flag_field` or a data
  element built on domain `BOOLEAN` is not a use of the name.
- A reference inside a dependency.

## Relation to other rules

- `forbidden_void_type` keeps its use for runs without dependencies.
- `prefer_abap_bool` stays the opinionated default with a quick fix; with
  this rule its list would not need to be configurable
  (`abaplint-prefer-abap-bool-signatures-and-types`).

**Where.** a new rule next to `forbidden_void_type`, on the same reference
walk. **Effort:** S-M for the name list, M with the dictionary mode.
