---
target: abaplint
title: 'Report a RAISE in a CATCH that puts the caught exception''s text into the message instead of passing it as previous'
summary: 'CATCH cx_root INTO x. RAISE EXCEPTION ... EXPORTING val = |... { x->get_text( ) }|. flattens the cause to one line - its class, its position and its attributes are gone, and the chain stops; previous = x keeps all of it. abap2UI5 decides it with a gate script today'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5248
done: 2026-12-22
first_seen: 2026-12-05
checked_upstream: 2026-12-21
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5 .github/scripts/exception-cause-gate.mjs (115 lines, a statement splitter, no parser): five raises in one framework class put get_text( ) of the caught exception into a string template - the four option marshallers and the action builder; the caught exception''s position was the only thing that said which option was malformed, and the 500 body no longer carried it'
  - 'gh search 2026-12-05 in abaplint/abaplint ("previous get_text"): nothing'
  - 'abaplint/abaplint#5248 (opened 2026-12-21): new rule exception_cause_inlined - RAISE EXCEPTION TYPE / NEW and THROW in CATCH ... INTO x whose arguments call x->get_text( ) or get_longtext( ) without previous = x; quick fix adds previous = x. Narrower than abap2UI5''s exception-cause-gate.mjs, which also refuses the text when previous is passed and does not need INTO: the gate stays. Probe: 0 issues in abap2UI5, samples, samples-stack, technical-api'
  - 'abaplint/abaplint#5248 merged 2026-12-22; not yet in a release (2.120.151 is the latest)'
---

# Report a cause inlined into the message of a new exception

## Motivation

```abap
CATCH cx_root INTO DATA(x).
  RAISE EXCEPTION TYPE zcx_error
    EXPORTING val = |could not parse option: { x->get_text( ) }|.   " finding
```

```abap
CATCH cx_root INTO DATA(x).
  RAISE EXCEPTION TYPE zcx_error
    EXPORTING val      = `could not parse option`
              previous = x.                                       " what to write
```

The first form keeps one line of text and loses the rest: the class of the
cause, where it was raised (`get_source_position`), its attributes, and its own
`previous` chain. Every handler that renders the chain (a 500 body, an
application log, ST22) shows the wrapper and nothing below it. It is also the
form a reader takes for "the cause is included", which is why it comes back.

## Proposal

A rule (`exception_cause_inlined`) for a `RAISE EXCEPTION` / `RAISE EXCEPTION
NEW` / `THROW` inside a `CATCH ... INTO x` block, that reports when

- an argument of the raise contains `x->get_text( )` or
  `x->get_longtext( )` (directly or in a string template / `&&`), and
- the raise does not pass `x` (or a variable assigned from it) as `previous`.

Quick fix: add `previous = x` and drop the `get_text( )` part (or leave it,
the rule is satisfied by `previous` alone).

## Not reported

- `previous = x` is passed - then the text is redundant, but not lost.
- The text goes to a `MESSAGE`, a log or a return value, not into a new
  exception (that may be all the caller can show).
- The exception class has no `previous` parameter in its constructor.

## Where

`packages/core/src/rules/` (a new rule over the CATCH structure; the syntax
information of `x` gives its type). **Effort:** S-M.
