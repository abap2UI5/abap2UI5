---
target: abap2ui5-linter
title: 'Move the reconstructor''s own regex readers onto the ABAP model, and split the module'
summary: 'lib/reconstruct.mjs is 3,302 lines with about 200 lines that build or apply a regular expression, next to lib/abap-model.mjs (tokens, statements, methods, attributes), which every rule is asked to prefer. The roadmap names the move as the measurement for "the rest of the reconstructor''s regex readers" and lists it under no candidate, so it happens when a defect forces it'
priority: low
state: done
first_seen: 2026-12-10
filed: https://github.com/abap2UI5/linter/pull/271
checked_upstream: 2026-12-16
done: 2026-12-16
evidence:
  - 'abap2UI5-linter 0.13.3 (commit db09ae5), counted 2026-12-10: lib/reconstruct.mjs 3,302 lines and 49 top-level functions, about 200 lines that build or apply a regular expression (a grep, not a parse); lib/abap-model.mjs 541 lines. The next largest module, lib/properties.mjs, is 1,680 lines'
  - 'a defect of exactly this kind, the same day: one closing parenthesis too many makes "the statement reader here run the chain into the statement behind it" (the message of chain-unbalanced-parens), and three false unknown-builder-method errors follow - backlog item linter-findings-behind-unbalanced-chain. A statement boundary is something the model has and the reader re-derives'
  - 'docs/agents/roadmap.md of that commit, "Rules of the trade": declarationElements( ), the resolver''s signatures and its locals already moved onto lib/abap-model.mjs, held byte-identical by scripts/corpus-snapshot.mjs - "and it is the measurement for the rest of the reconstructor''s own regex readers"'
  - 'filed 2026-12-11 as abap2UI5/linter#254 - step 1 and one reader only; the further steps are one pull request each; npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#254 closed in favour of #255, which carries #246-#254 together; #255 merged 2026-12-11, after v0.13.3 - step 1 and one reader only, the further steps of this item are still open'
  - 'step "statement boundaries" opened 2026-12-14 as abap2UI5/linter#263: the resolver, the chain replay, the helper readers and the statement runner read statementSpans( ) of lib/abap-model.mjs instead of splitStatements( ); corpus snapshots of samples-controls, samples, samples-stack and abap2UI5 byte-identical, 1,194 files split the same; on a class with a ) too many a value written behind the chain is read again (title="" before, "Hello" after); npm run check green. Left: assignment targets and handles, the branch reader (ARMS), the seeds of deriveModel( ), then the split of the module'
  - 'abap2UI5/linter#263 merged 2026-12-14. Step "assignment targets and handles" opened the same day as abap2UI5/linter#264: assignmentHead( ) reads the target from the tokens in the resolver and the replay, attributeHandles( ) and handleEscapes( ) read the model; corpus snapshots of samples-controls, samples, samples-stack, abap2UI5 and abap-cloud-gui byte-identical; a chained DATA: of two builder handles held only the first, so what another method built on the second was missing from the view (<Page/> before, <Page><Button/></Page> after); npm run check green (800). Left: the routing count in reconstructClass( ), the branch reader (ARMS), the seeds of deriveModel( ), then the split of the module'
  - 'routing count opened 2026-12-14 as abap2UI5/linter#265 (stacked on #264): handleCounts( ) reads captures and reuses from the model''s statements and tokens - the old regex counted a named argument as a capture (z2ui5_cl_cgui_list 7/15 -> 6/3); no class of 1,043 changes path, corpus snapshots byte-identical. It surfaced a second defect, fixed in its own commit: the linear scanner read builder calls inside string literals (a quoted factory chain opened an empty </> document); npm run check green (802). Left: the branch reader (ARMS), the seeds of deriveModel( ), then the split of the module'
  - 'abap2UI5/linter#264 and #265 merged 2026-12-14 (7503966e, 438629bf on main). Left of the change: the branch reader (ARMS), the seeds of deriveModel( ), then the split of the module'
  - 'step "the branch reader" opened 2026-12-16 as abap2UI5/linter#269: runStatements( ) reads the IF / CASE keywords of ARMS and the handle frames from the first token of statementSpans( ) (branchKeyword( )); 104,206 statements of 1,138 files classified the same by both readers, corpus snapshots of samples-controls, samples, samples-stack, abap2UI5 and abap-cloud-gui byte-identical. A second commit fixes what the old ELSE\b did: else-x = 1. (a component) was read as an ELSE, so duplicate-property missed a second write in one arm; npm run check green (806). Left: the seeds of deriveModel( ), then the split of the module'
  - 'step "the seeds of deriveModel( )" opened 2026-12-16 as abap2UI5/linter#270 (stacked on #269): scalarSeeds( ) and unconditionalSeeds( ) read statementSpans( ), assignmentHead( ) and the first token; seed maps and unconditional seeds identical on 1,138 corpus files (3,492 start-path spans) and 105 fixtures, corpus snapshots byte-identical after each commit. Two commits fix the old readers: a line closing a CALL or a WHERE seeded the name of its parameter (3 corpus files, names no view binds), and a seed beside another statement on its line, do-x = 1. read as a DO, and SINGLE in a literal of a SELECT loop; npm run check green (812). Left: the split of the module'
  - 'step "split the module" opened 2026-12-16 as abap2UI5/linter#271 (stacked on #270, #269): lib/reconstruct.mjs keeps prepareAbap( ) (208 lines) and re-exports ./reconstruct name for name; the value resolver (lib/reconstruct-resolve.mjs, 882), the replay (-replay, 1,253), the model derivation (-model, 1,247) and the serializer (-xml, 31) are modules of their own, the resolver imports no other part. Every line moved unchanged (a line-multiset comparison), corpus snapshots byte-identical, npm run check green (812); CodeQL reports 3 alerts on lines the PR moves verbatim or does not change. With #269, #270 and this the steps of the item are done; left as line regexes outside it: scalarWrites( ) and the table and derived seeds of buildModel( )'
  - 'abap2UI5/linter#269, #270 and #271 merged 2026-12-16 (main 703efb8f4): lib/reconstruct.mjs keeps prepareAbap( ), the resolver, replay, model and serializer are lib/reconstruct-*.mjs; CodeQL reports lib/reconstruct-replay.mjs:1155 (incomplete string escaping, the line moved verbatim, name matched by [\w/]+); left outside the item: scalarWrites( ) and the table and derived seeds of buildModel( )'
---

# The reconstructor still reads ABAP its own way

## Where it stands

The linter has two readers of ABAP source. `lib/abap-model.mjs` tokenizes a
class once and answers in tokens, statements, sections, methods and
attributes; it is case-insensitive by construction (AGENTS.md rule 2) and it
is what a new rule is told to use. `lib/reconstruct.mjs` predates it and
reads the same source with regular expressions over text: assignment
targets, handles, helper signatures, branch arms, seeds.

Part of it has moved already, each step proven to change nothing by a
snapshot of every reconstructed document and every finding of a corpus,
taken before and after (`scripts/corpus-snapshot.mjs`). The rest has no
entry in the roadmap's open candidates.

## The change

1. **Name it as a candidate** in `docs/agents/roadmap.md`, with the order of
   the steps: statement and chain boundaries first (they are what the
   overrun in `chain-unbalanced-parens` is about), then assignment targets
   and handles, then the branch reader (`ARMS`), then the seeds of
   `deriveModel( )`.
2. **One reader per step, one pull request per reader**, each with the two
   corpus snapshots byte-identical. A step that changes a document is a
   finding about the old reader and gets its own change.
3. **Split the module along the exports it already has** once the readers
   are gone: the value resolver (`makeResolver( )`, `bindingOf( )`), the
   replay (`extractDocs( )`, `extractDocsWithHelpers( )`,
   `builderHelpersOf( )`), the model derivation (`declaredTypesOf( )`,
   `deriveModel( )`) and the serializer (`toXml( )`). `prepareAbap( )` stays
   the one entry point.

## What it must not do

- add a second reconstructor (AGENTS.md rule 14 of the linter) - this is the
  one reconstructor on the one model;
- change a reconstructed document or a finding without saying so: the
  snapshot is the gate, and "meant to change nothing" is held to it;
- move the builder vocabulary out of `lib/builders.mjs` (rule 3);
- introduce recursion over a tree (rule 9: every walk goes through
  `lib/tree.mjs`).

## Why it is in the stock at all

Not a rule and not a defect by itself: the case for it is the defects the
text readers keep producing at boundaries the model already knows - the
uppercase and lowercase corpora that lost their views
(`docs/agents/scope.md`), the `me->` prefix a class in that style seeded
nothing through (the comment at `OWN` in the module), a dispatch leaking
across an `ENDMETHOD` (`docs/agents/roadmap.md`), and the overrun above.
