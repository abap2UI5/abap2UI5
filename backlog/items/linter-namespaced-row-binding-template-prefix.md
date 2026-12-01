---
target: abap2ui5-linter
title: 'namespaced-row-binding: a template that cannot start with a slash is not a namespaced column'
summary: 'cells->tag( `Text` )->a( n = `text` v = |\{{ name }\}| ) with name = |COL{ sy-index WIDTH = 2 ... }| gets the dynamic-case hint, although the name begins with the literal COL and can never be /NS/COLUMN'
priority: low
state: done
filed: https://github.com/abap2UI5/linter/pull/232
done: 2026-12-01
first_seen: 2026-11-30
evidence:
  - 'abap2UI5/samples-stack z2ui5_cl_smps_app_027:127 (2026-11-30, @abap2ui5/linter 0.13.0): twelve columns COL01..COL12 built in a DO loop with DATA(name) = |COL{ sy-index WIDTH = 2 ALIGN = RIGHT PAD = `0` }| get the namespaced-row-binding hint "builds a row binding around name"'
  - 'lib/rules/namespaced-row-binding.mjs, case 2 (dynamic): the variable is judged unless the reconstructor resolved it or it is assigned from _bind/component_path( ); an assignment from a string template is neither, so its literal head is never looked at'
---

# `namespaced-row-binding`: a name that starts with a literal is not namespaced

The dynamic case of `namespaced-row-binding` hints at a row binding built
around a column name known only at run time:

```abap
cells->tag( `Text` )->a( n = `text` v = |\{{ name }\}| ).
```

because `name` could be `/CWM/XCWMAT`, and `{/CWM/XCWMAT}` is an absolute
path. The rule only reports what matches `^\/[A-Z0-9_]+\/` — the namespace
has to be the FIRST thing in the name. When every assignment of the variable
is a string template whose literal head is non-empty and does not start with
`/`, that cannot happen:

```abap
DO 12 TIMES.
  DATA(name) = |COL{ sy-index WIDTH = 2 ALIGN = RIGHT PAD = `0` }|.
  cells->tag( `Text` )->a( n = `text` v = |\{{ name }\}| ).
ENDDO.
```

## Proposal

In case 2, skip a variable whose every assignment in the method is a string
template (or a literal, or a concatenation) that begins with literal text
other than `/`.

## Must still report

- `DATA(name) = |{ comp-name }|` — the head is an embed, not a literal.
- A variable with one assignment of that kind and another from a component
  name (`name = ls_comp-name`).
- A literal head that starts with `/` (`|/{ ns }/{ col }|`).
