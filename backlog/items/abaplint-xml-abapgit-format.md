---
target: abaplint
title: 'Report an XML file that abapGit would serialize differently - indentation first'
summary: '</VSEOCLASS> indented by seven blanks instead of three: content-equal, so xml_consistency is silent, but abapGit compares bytes and shows a diff on every pull; re-serializing the XML the way abapGit does and comparing would find every such format drift'
priority: medium
state: done
filed: https://github.com/abaplint/abaplint/pull/5107
done: 2026-12-13
first_seen: 2026-12-09
checked_upstream: 2026-12-13
upstream: abaplint/abaplint
evidence:
  - 'abap-util/abap-pdf#12: a user''s pull (2026-12-09) showed a diff on zabaputil_cl_util_pdf_context.clas.xml, line 13 only: `       </VSEOCLASS>` (seven blanks) in the repository against `   </VSEOCLASS>` (three) on the system. zabaputil_cx_util_pdf_error.clas.xml had the same line and would have shown next. The repository''s abaplint (xml_consistency and xml_bom on) was green'
  - 'probed 2026-12-09 against abaplint 2.120.139, every rule on from `abaplint --default`, a control finding firing in a second class: a .clas.xml with `       </VSEOCLASS>` - no finding'
  - 'filed 2026-12-13 as abaplint/abaplint#5107: rule xml_indentation, indentation only (one blank per open element in files with the root element abapGit, lines that start with a tag); the other format drifts of the proposal (header, escapes) are not in it. Over 2268 objects of 7 local abapGit repositories one finding, a hand-written test corpus file in abap-cloud-gui; 6 of 13 new tests fail without the rule, full core suite 20116'
  - 'abaplint/abaplint#5107 merged 2026-12-13 (dd09870f5), not yet released (2.120.145 is the latest). The other drifts the proposal names (header, escapes) were never seen on a pull, so no item is kept for them'
---

# Report an XML file that abapGit would serialize differently

```xml
    <UNICODE>X</UNICODE>
       </VSEOCLASS>        <!-- abapGit writes three blanks: "   </VSEOCLASS>" -->
  </asx:values>
```

abapGit writes its XML one fixed way: the UTF-8 BOM, the `<?xml ...?>`
header, one blank of indentation per level, LF line ends, a final newline,
`&apos;` for an apostrophe. On a pull it serializes the object from the
system and compares **bytes** with the repository; anything written another
way shows as a diff on every pull, for everyone, although the content is the
same. `xml_bom` covers the BOM; `xml_consistency` parses the XML and checks
its content. Nothing checks the format.

**Proposal.** A rule (or an option of `xml_consistency`) that parses the XML
file of an object, serializes it again the way abapGit does - indentation by
depth, the header, the escapes - and reports the first line that differs,
with a quick fix that replaces the file by the re-serialized text. One
check covers every object type, and every format drift, not only the
indentation measured here.

**Not reported.** A file abapGit would write the same way byte for byte.

**Where.** a new rule next to `xml_bom`. **Effort:** M.

**Source.** abap-util/abap-pdf, a user's pull on a system (2026-12-09).
