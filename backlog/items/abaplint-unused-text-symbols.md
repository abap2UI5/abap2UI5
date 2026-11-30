---
target: abaplint
title: 'Report text symbols of a class or program that no code references'
summary: 'check_text_elements reports a TEXT-nnn the code uses and the text pool lacks; the opposite, a TPOOL entry no TEXT-nnn or literal(nnn) refers to, is not reported - it stays translated, transported and shipped'
priority: low
state: open
first_seen: 2026-11-30
checked_upstream: 2026-11-30
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/abap-cloud-gui z2ui5_cl_cgui_alv.clas.xml: text symbol 008 ("Page &1 of &2") in the TPOOL, no TEXT-008 in the class; removed 2026-11-30 (abap-cloud-gui #102)'
  - 'probed 2026-11-30 with abaplint 2.120.127 and every rule on (abaplint --default): a class with TPOOL entries 001 and 008 and only TEXT-001 in the code - nothing reported for 008. TEXT-009 in the code is reported by check_text_elements ("Text element "009" not found"). The rule list of 2.120.127 has no unused_text_elements or similar (unused_ddic, unused_macros, unused_methods, unused_types, unused_variables)'
  - 'gh search 2026-11-30 (repo:abaplint/abaplint "unused text", "text symbol", "text elements"): #858 and #424 are about finding used texts (check_text_elements), nothing proposes the opposite'
---

# Report text symbols that no code references

```xml
<TPOOL>
 <item><ID>I</ID><KEY>001</KEY><ENTRY>Used</ENTRY><LENGTH>14</LENGTH></item>
 <item><ID>I</ID><KEY>008</KEY><ENTRY>Page &amp;1 of &amp;2</ENTRY><LENGTH>24</LENGTH></item>
</TPOOL>
```

```abap
METHOD run.
  result = TEXT-001.               " 008 is used nowhere
ENDMETHOD.
```

`check_text_elements` reports the one direction - a `TEXT-nnn` the text pool
does not have. The other direction is not checked: a text symbol left behind
after the code that used it was removed. It is translated, transported and
shipped for nothing, and it is what a reader of the text pool takes for a
live text.

## Proposal

A rule `unused_text_elements` (or an option of `check_text_elements`): for a
class, a program and a function group, report every text symbol (ID `I`) of
the `TPOOL` that no `TEXT-nnn` and no `'...'(nnn)` in the object's code
refers to. For a class that is the main class plus its local includes; for a
program and a function group every include that belongs to it.

## Must not report

Selection texts (ID `S`), the title (`R`) and list headings (`H`); a symbol
used only as `'literal'(nnn)`; an object with a dynamic text access it
cannot see through (`READ TEXTPOOL`) - or say so in the documentation.
