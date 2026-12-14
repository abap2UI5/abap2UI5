---
target: abap2ui5
title: 'member-visibility-gate and testclass-visibility-gate: only TYPES and ALIASES are left - check_syntax reports private TYPES since 2.120.139, so only ALIASES may remain'
summary: 'both gates were cut to TYPES and ALIASES on 2026-12-02 after check_syntax was measured to report private and protected methods, attributes and constants; on 2.120.144 it reports a private TYPES of another class too (abaplint#4990), a protected ALIASES through a reference not - replay the TYPES cases with the CI configs, drop them from the gates, keep ALIASES until abaplint reports it'
priority: low
state: open
first_seen: 2026-12-05
upstream: abap2UI5/abap2UI5
evidence:
  - 'probed 2026-12-05 on @abaplint/cli 2.120.125, check_syntax only, v750: zcl_b writing a PRIVATE attribute of zcl_a -> "Attribute "mv_x" is private and cannot be accessed"; a PROTECTED attribute of an unrelated class -> "is protected and cannot be accessed"; a local test class reading a private attribute and calling a private method -> both reported; the same test class after CLASS zcl_a DEFINITION LOCAL FRIENDS ltcl -> nothing'
  - '.github/scripts/member-visibility-gate.mjs (451 lines) and testclass-visibility-gate.mjs (322 lines) both state in their header that abaplint did not check this'
  - 'read 2026-12-14: since 521c3f4 (2026-12-02) both gate headers say "What is left to this gate: TYPES and ALIASES" - check_syntax reports the methods, attributes, constants and class-data (measured on 2.120.125, 2026-11-29)'
  - 'probed 2026-12-14 on @abaplint/cli 2.120.144, check_syntax only, v750: zcl_b declaring DATA lv TYPE zcl_a=>ty_p (PRIVATE SECTION of zcl_a) -> "Access to private type "TY_P" is not allowed"; zcl_b calling lo->pm( ) where pm is a PROTECTED ALIASES of zcl_a -> nothing. abaplint#4990 (971054f) is in v2.120.139'
---

# Visibility gates: what is left of them, and when they can go

## Where it stands (2026-12-14)

Since 2026-12-02 both gates check only `TYPES` and `ALIASES`: methods,
attributes, constants and class-data left them after `check_syntax` was
measured to report them (2.120.125, a probe class carrying each, `LOCAL
FRIENDS` and subclasses honoured). The headers of
`.github/scripts/member-visibility-gate.mjs` and
`testclass-visibility-gate.mjs` say so.

Since then abaplint 2.120.139 reports a private or protected `TYPES` of
another class as well (abaplint#4990, `abaplint-syntax-private-types-access`).
On the installed 2.120.144 a class naming `zcl_a=>ty_p` from the private
section of `zcl_a` gets "Access to private type "TY_P" is not allowed". A
protected `ALIASES` called through a reference (`lo->pm( )`) is still not
reported.

## What to do

1. Replay the `TYPES` cases each gate was written for on the pinned
   abaplint, with the configurations the CI runs (`abaplint.jsonc`,
   `.github/abaplint/abap_702.jsonc`): a private type named from another
   class, from a local test class (in a method body and in its definition
   part), and the same with `LOCAL FRIENDS`.
2. If `check_syntax` decides all of them: take `TYPES` out of both gates. What
   is left is the protected `ALIASES` through a reference.
3. For that, a new `abaplint-syntax-*` item (protected alias called from
   outside). Once abaplint reports it too, delete both gates and their steps
   in `check_gates.yaml` / `run-gates.mjs`, and write the decision into
   `docs/agents/decisions.md`.

## Not to do

Do not delete a gate on the strength of probes alone - the gates were written
after a system refused an activation, and a gap abaplint still has would only
show up there again.
