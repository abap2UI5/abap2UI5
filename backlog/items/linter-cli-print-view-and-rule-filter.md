---
target: abap2ui5-linter
title: 'CLI: print the view a class was judged as, and run one rule'
summary: 'The run summary says how many values the reconstructor could not read and --verbose names each expression, but nothing prints the reconstructed document - the view every view rule judged. And a run cannot be narrowed to one rule: adopting a rule on an existing code base, or asking why one rule is silent, means every other finding in the output'
priority: low
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/245
first_seen: 2026-12-10
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), 2026-12-10, over this repository''s own app classes: "read in part  9 sources with 35 values or calls the reconstructor could not read - they are missing from the view the rules judged (--verbose lists them)". --verbose lists the expressions; the view they are missing from can be read through the library (`./reconstruct`) only. The flags of lib/cli/args.mjs hold no rule filter and nothing that prints a document; `--format json` carries counts per file, no document'
  - 'the same day, checking whether a rule existed for a shape: the answer for one rule had to be picked out of a run with every default rule on'
  - 'filed 2026-12-11 as abap2UI5/linter#245; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#245 merged 2026-12-11, after v0.13.3'
---

# Two flags for the question "what did the linter see?"

## `--print-view`

Print the reconstructed document(s) of the files named, as XML, and exit:

```sh
abap2ui5lint src/zcl_my_app.clas.abap --print-view
```

One document after another, each under a line naming the file and the method
that displays it (on stderr beside a machine format, as the notes are). An
attribute whose value was dropped is shown as dropped - a comment on the
element, `<!-- text: unresolved (lv_txt) -->` - so that the output answers
the question "read in part" raises. A class that yields no document says why
(calls outside any chain, the frozen builder).

It is what a developer asks for at the first finding that looks wrong, and
what an issue against the linter needs: `--report-false-positives` prints
the source around a finding, and the document is the other half.

## `--rule <id>` (repeatable)

Run the rules named and nothing else:

```sh
abap2ui5lint src --rule unknown-property --rule member-too-new
```

The exit code and the summary follow the rules that ran. An unknown id fails
as an unknown id does in the config; an alias is accepted
(`lib/rule-aliases.mjs`). Not a way to switch a rule ON that the config
switched off for a path - `exclude` still applies - but an opt-in rule named
here runs.

## What they must not do

- `--print-view` writes no file and changes no verdict;
- `--rule` must not report a stale baseline entry or an unused directive for
  a rule it did not run;
- neither goes into the cache key as a setting that changes a verdict of the
  rules that did run.
