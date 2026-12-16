---
target: open-abap
title: 'CALL TRANSFORMATION id numbers <asx:heap> entries from 1 on every call - a system uses ids that change after a parse and re-serialize'
summary: 'the runtime writes `href="#d1"`/`id="d1"` (and o1, ...) counted per call, so serializing, parsing back and serializing again gives the identical string; a system writes internal object and data-box ids (o29, d120) that differ after the round trip, so code that compares two serializations of the same state with = passes transpiled and fails on a system'
priority: low
state: deferred
first_seen: 2026-12-08
checked_upstream: 2026-12-16
upstream: open-abap/open-abap-core
evidence:
  - 'open-abap/open-abap-core#1403 merged 2026-12-16: reading accepts any heap key (object vs data reference by the type of the target). The numbering from 1 per call is unchanged and stays unchanged - SAP leaves the key values unspecified - so abap2UI5 keeps comparing through xml_norm_heap_ids; deferred: nothing left to file'
  - '2026-12-16: #1403 merged with main after #1400 (larshp: "check conflicts"), both new tests fail on main cdba45b and pass with it, full suite no failure, abaplint 0'
  - 'filed 2026-12-15 as open-abap/open-abap-core#1403'
  - 'deferred 2026-12-15: nothing to change in open-abap-core for the id values (SAP leaves them unspecified); abap2UI5 keeps normalizing them (xml_norm_heap_ids); the reading-side fix (any key) waits on branch transformation-heap-ids until the PR is opened'
  - 'SAP keyword documentation 7.58, asXML - Named Reference Variables: "The key key is set by the ABAP runtime framework in serializations and in deserializations, any key can be used" - the id values are unspecified, numbering from 1 per call is not a deviation. Found on the way: reading decided object vs data reference by the #o key prefix (object under key29: CREATE_DATA_REFERENCE_EXPECTED; data ref under o7: left initial); branch transformation-heap-ids a9685cd on oblomov-dev/fork-open-abap-core decides by the type of the reference variable, 2 new tests fail without it, suite 1349/0, PR not opened yet'
  - 'measured 2026-12-14 with open-abap-core df18c48 and @abaplint/runtime 2.15.2: both documents still carry href="#d1" / id="d1" (the heap counter mv_counter is per lcl_heap instance, one per call)'
  - 'abap2UI5#3179 (2026-12-08): three ABAP Unit tests of z2ui5_cl_ui5_app_cont failed on a real SAP system (A4H25) and passed in `npm run unit` - TICK_REPEAT_REUSES_ID, TICK_UNCHANGED_REUSES_ID, TICK_REUSES_DRAFT. db_check_unchanged compared `all_xml_stringify( )` with the stored draft as strings; after the draft was read back the heap ids differed though nothing had changed. The fix renumbers heap ids in order of first appearance before it compares (xml_norm_heap_ids)'
  - 'measured 2026-12-08 with @abaplint/runtime 2.15.0 and open-abap-core main (5875fae): `CALL TRANSFORMATION id SOURCE dref = lr_d RESULT XML lv_xml`, back with `SOURCE XML lv_xml RESULT dref = lr_d`, out again into lv_xml2 - both documents carry `href="#d1"` and `id="d1"`, `lv_xml = lv_xml2`'
---

# CALL TRANSFORMATION id: heap ids are stable per call

```abap
CALL TRANSFORMATION id SOURCE dref = lr_d RESULT XML lv_xml.
CALL TRANSFORMATION id SOURCE XML lv_xml RESULT dref = lr_d.
CALL TRANSFORMATION id SOURCE dref = lr_d RESULT XML lv_xml2.
" transpiled: lv_xml = lv_xml2 (both href="#d1")
" system:     the ids of the second document can differ - nothing changed
"             but the internal ids of the objects and data boxes
```

On a system the ids in `<asx:heap>` come from the internal session (`o29`,
`d120`) and are not a function of the data. Code that treats the asXML of a
state as its fingerprint is right in the transpiled build and wrong on a
system.

## The change

Number heap entries the way the system does it in spirit: derive the id from
the identity of the object or data box (a counter kept per instance for the
life of the runtime) instead of a counter that starts at 1 on every call. A
round trip through parse and serialize then yields new ids, as on a system,
and a string comparison of two serializations fails there too.

This makes the runtime less deterministic on purpose. If that is not wanted,
the item can be closed as deferred with that reason - the skill entry in
abap2UI5 (`abap-check`, section 5) stays the warning either way.
