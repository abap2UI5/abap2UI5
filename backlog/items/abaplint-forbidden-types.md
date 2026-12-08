---
target: abaplint
title: 'forbidden_types: refuse configured type names, known or void'
summary: 'forbidden_statement has no counterpart for types - forbidden_void_type reports void references only, so with a dependency loaded TYPE boolean / char1 / xsdboolean / int4 cannot be refused by any rule; abap2UI5 uses a generic_regex line pattern instead'
priority: low
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4928
first_seen: 2026-12-03
upstream: abaplint/abaplint
evidence:
  - 'abaplint/abaplint#4928 (opened 2026-12-03) adds the rule with the name list: dictionary types, tables, classes, interfaces and built-in types, known or void, read from the scope and the DDIC references; over abap2UI5 src with its dependency it reports the one xsdboolean. It carries no pseudo comment - an exception stays a file exclude until one is added'
  - 'abap2UI5 abaplint.jsonc, generic_regex: a line pattern over TYPE <name> stands in for the missing rule, with a self-made "#EC BOOL_OK marker for the one accepted declaration'
  - 'probed 2026-12-03 with abaplint 2.120.125 and the steampunk-2305-api-intersect-702 dependency: forbidden_void_type with ^boolean$, ^char1$, ^xfeld$, ^xsdboolean$ in check reports nothing for DATA x TYPE boolean etc. - the dependency defines them, so the references are not void'
  - 'the same run: every entry of the existing forbidden_void_type list that the dependency defines (flag, int4, stringtab, ...) is equally silent - the list reads as a ban and decides nothing for those names'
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

## Must not report

- A repository's own type whose name merely contains an entry: the patterns
  are the author's, anchoring (`^...$`) is theirs to write.
- The component or domain behind a type: `TYPE zs-flag_field` or a data
  element built on domain `BOOLEAN` is not a use of the name.
- A reference inside a dependency.

## Relation to other rules

- A mode that refuses every dictionary type except a named few is its own
  item: `abaplint-forbidden-types-dictionary-mode`.
- `forbidden_void_type` keeps its use for runs without dependencies.
- `prefer_abap_bool` stays the opinionated default with a quick fix; with
  this rule its list would not need to be configurable
  (`abaplint-prefer-abap-bool-signatures-and-types`).

**Where.** a new rule next to `forbidden_void_type`, on the same reference
walk. **Effort:** S-M.
