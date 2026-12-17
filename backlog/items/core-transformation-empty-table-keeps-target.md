---
target: open-abap
title: 'CALL TRANSFORMATION id: an empty internal table in the XML leaves the rows of the target - RESULT data = lt_full keeps what it held'
summary: 'the asXML of an empty table is `<DATA></DATA>`; read back with CALL TRANSFORMATION id SOURCE XML ... RESULT data = itab into a table that has rows, the rows stay - for a table of strings and for a table of structures. An elementary field is overwritten (an initial i over 420 gives 0). The target has to be cleared by hand to get what the document says. The ABAP side was not measured on a system for this item'
priority: medium
state: done
filed: https://github.com/open-abap/open-abap-core/pull/1398
first_seen: 2026-12-01
checked_upstream: 2026-12-14
upstream: open-abap/open-abap-core
done: 2026-12-16
evidence:
  - 'PR open-abap/open-abap-core#1398 (2026-12-14): kernel_ixml_xml_to_data clears a table before reading the rows of its node; 4 tests fail without the change. The ABAP documentation of CALL TRANSFORMATION (7.58) states the empty case: an empty XML element assigned to a tabular data object sets it to its initial value; that rows replace instead of append follows from the same rule and was not checked on a system'
  - 'measured 2026-12-14 with open-abap-core df18c48 and @abaplint/runtime 2.15.2: lines( lt_full ) = 2 after the read-back'
  - 'abap2UI5-addons/abap-cloud-gui - a report keeps the values of its global fields as asXML and writes them back before it runs again; with a table that was empty when the copy was taken, the rows of the first run were still there in the second, and the runtime test of a report that sums twenty numbers read "Sum: 420" where it expected "Sum: 210" (2026-12-01, @abap2ui5/node-runtime 1.152.0). The report clears each field before it reads the document now'
  - 'measured 2026-12-01 with @abaplint/runtime 2.14.41 against open-abap-core main in a unit test: `CALL TRANSFORMATION id SOURCE data = lt_empty RESULT XML lv_xml.` gives `<asx:values><DATA></DATA></asx:values>`; after two INSERTs into lt_full, `CALL TRANSFORMATION id SOURCE XML lv_xml RESULT data = lt_full.` leaves `lines( lt_full )` at 2 - for `string_table` and for a table of a structure with an i and a string. The same round trip with `lv_empty TYPE i` into `lv_full TYPE i VALUE 420` gives 0'
  - 'fix prepared 2026-12-11 on oblomov-dev/fork-open-abap-core branch transformation-empty-table-clears-target (882fbdf): CLEAR of the target table in kernel_ixml_xml_to_data=>traverse; 4 tests failed before, unit 1288 -> 1292 OK. PR to open-abap/open-abap-core not opened yet. The JSON reader has the same pattern'
  - 'merged 2026-12-16 14:58 as open-abap/open-abap-core#1398'
---

# CALL TRANSFORMATION id: an empty table does not empty the target

## What happens

```abap
DATA lt_empty TYPE string_table.
DATA lt_full  TYPE string_table.
DATA lv_xml   TYPE string.

CALL TRANSFORMATION id SOURCE data = lt_empty RESULT XML lv_xml.
" <asx:values><DATA></DATA></asx:values>

INSERT `a` INTO TABLE lt_full.
INSERT `b` INTO TABLE lt_full.
CALL TRANSFORMATION id SOURCE XML lv_xml RESULT data = lt_full.
" transpiled: lines( lt_full ) = 2
" expected:   lines( lt_full ) = 0
```

The document names the node `DATA` and gives it no rows. Deserializing a node
that is there sets the data object bound to it to the value of the node - an
empty table - and only a node that is missing leaves the target alone. The
runtime treats the empty node like a missing one for a table, and like a value
for an elementary field (an `i` comes back as 0).

**The ABAP side is from the rules of asXML, not from a system.** Confirm it
with the assertion below on a system before filing.

Whatever restores state from a document it wrote earlier is hit: a table that
was empty when the state was saved comes back with the rows the object has
grown since.

## The change

In the deserialization of `kernel_call_transformation`, for a node of the XML
that is bound to an internal table: clear the table before the rows of the
node are appended, also when the node has none.

## Example

```abap
DATA lt_empty TYPE string_table.
DATA lt_full  TYPE string_table.
DATA lv_xml   TYPE string.
CALL TRANSFORMATION id SOURCE data = lt_empty RESULT XML lv_xml.
INSERT `a` INTO TABLE lt_full.
CALL TRANSFORMATION id SOURCE XML lv_xml RESULT data = lt_full.
cl_abap_unit_assert=>assert_initial( lt_full ).
```
