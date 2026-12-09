---
target: abaplint
title: 'Report an XML file that abapGit would serialize differently - indentation first'
summary: '</VSEOCLASS> indented by seven blanks instead of three: content-equal, so xml_consistency is silent, but abapGit compares bytes and shows a diff on every pull; re-serializing the XML the way abapGit does and comparing would find every such format drift'
priority: medium
state: open
first_seen: 2026-12-09
checked_upstream: 2026-12-09
upstream: abaplint/abaplint
evidence:
  - 'abap-util/abap-pdf#12: a user''s pull (2026-12-09) showed a diff on zabaputil_cl_util_pdf_context.clas.xml, line 13 only: `       </VSEOCLASS>` (seven blanks) in the repository against `   </VSEOCLASS>` (three) on the system. zabaputil_cx_util_pdf_error.clas.xml had the same line and would have shown next. The repository''s abaplint (xml_consistency and xml_bom on) was green'
  - 'probed 2026-12-09 against abaplint 2.120.139, every rule on from `abaplint --default`, a control finding firing in a second class: a .clas.xml with `       </VSEOCLASS>` - no finding'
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
