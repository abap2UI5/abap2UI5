---
target: abap2ui5-linter
title: 'A finding about an unknown name says "typo?" and does not name the one it is close to'
summary: 'The rules about a name outside a closed set (unknown-property, unknown-aggregation, unknown-control, unknown-icon, invalid-property-value, …) suggest a name only when the written one differs in case or in - and _ (caseMatch in lib/suggest.mjs), because the suggestion is also the fix. A transposed or doubled letter - valeu, acceptt, Emphasised - gets "typo?" or the whole list of allowed values. Proposed: a nearest name in the MESSAGE only, never as a fix. This argues with a decision written down at that helper'
priority: low
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/255
first_seen: 2026-12-10
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), 2026-12-10, a throwaway app class: `valeu` on sap.m.Input -> "sap.m.Input has no property/event/association valeu — typo?"; `sap-icon://acceptt` -> "is in no release of the SAP icon font … — typo?"; `type = Emphasised` on sap.m.Button -> "is not a valid value (allowed: Default, Back, Accept, Reject, Transparent, Ghost, Up, Unstyled, Emphasized, Critical, Negative, Success, Neutral, Attention)". None of the three names `value`, `accept` or `Emphasized`'
  - 'read in the same commit: lib/suggest.mjs holds the one helper, `caseMatch( )`, used by sixteen rules and by the config reader for an unknown rule id; its comment declines anything fuzzier on purpose ("an edit distance would offer `Button` for `Buttom` and `Text` for `Test` alike, and the second is a guess")'
  - 'filed 2026-12-11 as abap2UI5/linter#249; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#249 closed in favour of #255, which carries #246-#254 together; #255 merged 2026-12-11, after v0.13.3'
---

# "typo?" without the name it is a typo of

## Current behaviour

```
25:24  error  sap.m.Input has no property/event/association valeu — typo?             unknown-property
22:79  error  sap-icon://acceptt is in no release of the SAP icon font … — typo?      unknown-icon
21:24  error  sap.m.Button type="Emphasised" is not a valid value (allowed: Default,
              Back, Accept, Reject, Transparent, Ghost, Up, Unstyled, Emphasized,
              Critical, Negative, Success, Neutral, Attention)                       invalid-property-value
```

A suggestion exists - `f.suggestion`, printed as "did you mean …?" - and it
is filled by `caseMatch( )`: the unique known name that is the written one
up to letter case and the `-`/`_` separators. `Value` finds `value`; `valeu`
finds nothing.

## The decision this argues with

`lib/suggest.mjs` says why it stops there: the finding that names a
suggestion **carries a fix that writes it**, and a name one edit away is a
guess - `Text` for `Test`. That reasoning holds, and nothing here asks for a
fuzzy fix (AGENTS.md rule 6 of the linter: a fix that has to guess is worse
than a finding that stays).

What it also decides, as a side effect, is that the MESSAGE may not say more
than the fix can do. Those are two questions. The message already guesses -
it says "typo?" - and then leaves the reader to find the name in the API
reference.

## The change

A second field beside `suggestion`, for the message only - `near` - filled
where `caseMatch( )` found nothing:

- the nearest known name by edit distance, a transposition counted as one
  step;
- offered at distance 1, or 2 for a written name of eight characters or
  more;
- only when exactly one known name is that close.

The message ends "— typo? (closest: `value`)" instead of "— typo?". For
`invalid-property-value` it stands in front of the allowed list. No `fixes`
entry is attached, `--fix` does nothing with it, and `fixNote` stays as it
is; an editor may offer it as a choice the author makes.

The set searched is the one each rule already compares against.

## What it must not do

- attach a fix, or change what `suggestion` means;
- name a candidate when two are equally close;
- name a member the target release does not have yet, where the rule knows
  the floor - the reader would trade one finding for `member-too-new`;
- change a finding's `value` or `member` (both are part of the baseline key).

## If the answer is no

Then the item becomes `deferred` with the reason, and the remedy lines of
the cards could say where the names are listed (`--explain` prints none of
the members of a control today).
