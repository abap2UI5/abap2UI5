---
target: abap2ui5
title: 'member-visibility-gate and testclass-visibility-gate: check whether abaplint''s check_syntax decides them now, and retire them if it does'
summary: 'both gates exist because "neither abaplint nor the transpiler checked attribute visibility"; on 2.120.125 check_syntax reports a private or protected member read by another class and by a local test class, and accepts LOCAL FRIENDS - 773 lines of hand parsing may be redundant'
priority: low
state: open
first_seen: 2026-12-05
upstream: abap2UI5/abap2UI5
evidence:
  - 'probed 2026-12-05 on @abaplint/cli 2.120.125, check_syntax only, v750: zcl_b writing a PRIVATE attribute of zcl_a -> "Attribute "mv_x" is private and cannot be accessed"; a PROTECTED attribute of an unrelated class -> "is protected and cannot be accessed"; a local test class reading a private attribute and calling a private method -> both reported; the same test class after CLASS zcl_a DEFINITION LOCAL FRIENDS ltcl -> nothing'
  - '.github/scripts/member-visibility-gate.mjs (451 lines) and testclass-visibility-gate.mjs (322 lines) both state in their header that abaplint did not check this'
---

# Visibility gates: retire them if `check_syntax` decides them

## What to do

1. Replay the cases each gate was written for (their headers name them:
   `mv_session_sticky` written by `z2ui5_cl_ui5_http_handler`, the test classes
   without `LOCAL FRIENDS`) on the abaplint version pinned in `package.json`,
   with the configurations the CI runs (`abaplint.jsonc`,
   `.github/abaplint/abap_702.jsonc`).
2. Check the shapes the gates decide that the probe above did not cover:
   friends declared on the global class (`FRIENDS` in the definition), access
   through an interface alias, static access (`=>`), a subclass reading a
   protected member of an object of its superclass (allowed) versus of a
   sibling class (not allowed).
3. Every shape `check_syntax` decides: drop it from the gate. A gate with
   nothing left: delete it and its step in `check_gates.yaml` / `run-gates.mjs`,
   and write the decision into `docs/agents/decisions.md`.
4. A shape it does not decide: a new `abaplint-syntax-*` item, the gate stays
   for that shape only.

## Not to do

Do not delete a gate on the strength of the three probes above alone - the
gates were written after a system refused an activation, and a gap abaplint
still has would only show up there again.
