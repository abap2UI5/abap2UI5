---
target: abaplint
title: 'Report an ABAP Doc shorttext synchronized that differs from the description in the XML'
summary: 'the class header says "! <p class="shorttext synchronized">Old</p>, the .clas.xml says <DESCRIPT>New</DESCRIPT> - activation writes the shorttext into the description, so abapGit shows a diff on every pull and the XML never wins; xml_consistency compares neither'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5061
done: 2026-12-11
first_seen: 2026-12-09
checked_upstream: 2026-12-11
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/app-basis-tools#40: a user''s pull (2026-12-09) showed a diff on z2ui5_cl_asc_app_cluster.clas.xml, <DESCRIPT> "Table maintenance - view cluster" on the system against "Basis tools - view cluster" in the repository. A rename (f8d4a57, 2026-12-03) had changed the XML of every class; the first line of this class still carried `"! <p class="shorttext synchronized" lang="en">Table maintenance - view cluster</p>`, which activation writes back. Fixed by making the shorttext equal the XML'
  - 'a scan of seven ecosystem repositories the same day found one more: abap2UI5-addons/ui-toolkit#63, z2ui5_cl_utk_util_xlsx, XML "ui-kit - xlsx reader and writer (abap-util copy)", shorttext "util - xlsx reader and writer" - the diff had not shown yet only because nobody had pulled that class since'
  - 'probed 2026-12-09 against abaplint 2.120.139, every rule on from `abaplint --default` (xml_consistency among them), a control finding firing in a second class: a class whose shorttext synchronized and <DESCRIPT> differ - no finding'
  - 'fix filed 2026-12-10 as abaplint/abaplint#5061: xml_consistency compares the shorttext synchronized in front of the global CLASS ... DEFINITION / INTERFACE ... PUBLIC with <DESCRIPT> (entities resolved, a block in another language skipped), reported on the ABAP Doc line; method and attribute descriptions not covered; 10 new cases, the 3 with a finding fail without the change, the full core suite passes (19763)'
  - 'abaplint/abaplint#5061 merged 2026-12-11 (after v2.120.143)'
---

# Report a shorttext synchronized that differs from the XML description

```abap
"! <p class="shorttext synchronized" lang="en">Table maintenance - view cluster</p>
CLASS zcl_x DEFINITION PUBLIC FINAL CREATE PUBLIC.
```

```xml
<DESCRIPT>Basis tools - view cluster</DESCRIPT>
```

With `shorttext synchronized`, the ABAP Doc of the class (interface, method,
attribute ...) **is** the description: activation writes it into the
description, and the description editor writes back into the source. abapGit
serializes both - the source with the ABAP Doc and the XML with
`<DESCRIPT>`. When a change edits only one of them (a rename that rewrote the
XML descriptions, say), the pull imports the XML, the activation overwrites
the description from the source, and abapGit shows the XML as changed - on
every pull, for everyone, and no pull fixes it.

**Proposal.** In `xml_consistency` (or a rule of its own), compare the text
of a `"! <p class="shorttext synchronized" ...>` block in front of `CLASS ...
DEFINITION` / `INTERFACE` with `<DESCRIPT>` of the object's XML, HTML
entities resolved, and report a difference. The same comparison fits the
method and attribute descriptions (`DESCRIPTIONS` / `DESCRIPTIONS_SUB` in the
XML against the shorttext in front of a `METHODS` or `DATA`).

**Not reported.** An object without a shorttext synchronized block; a block
without `synchronized` (plain ABAP Doc does not reach the description).

**Where.** `xml_consistency`. **Effort:** S.

**Source.** abap2UI5-addons/app-basis-tools, a user's pull on a system
(2026-12-09).
