---
target: open-abap
title: 'core: CALL TRANSFORMATION id SOURCE … writes an object reference whose class does not implement IF_SERIALIZABLE_OBJECT as an empty element - a system raises CX_XSLT_SERIALIZATION_ERROR'
summary: 'REOPENED 2026-12-18 - open-abap-core#1396 (merged 2026-12-14) raises CX_XSLT_SERIALIZATION_ERROR for every object without IF_SERIALIZABLE_OBJECT, which is too strict: every abap2UI5 app holding `client` (Z2UI5_CL_UI5_CLIENT) fails at its first roundtrip, while that works on real systems; the ajson filter case did fail on a system. Neither the old behaviour (always an empty element) nor #1396 (always raise) matches SAP. NEXT: run the probe report Z_XSLT_SERIALIZE_PROBE below on a system (maintainer, when one is available), then fix open-abap-core to the measured rule - or revert #1396 first. abap2UI5 is safe while node/setup/fetch-deps.mjs pins open-abap-core 73e0289 (before #1396); do not move that pin before this is settled'
priority: high
state: open
first_seen: 2026-10-22
upstream: open-abap/open-abap-core
evidence:
  - 'open-abap/open-abap-core#1396 merged 2026-12-14: lcl_heap->add_object raises cx_xslt_serialization_error for an object of a class without IF_SERIALIZABLE_OBJECT, directly, in a structure and as an attribute; the three tests failed without the change'
  - 'measured 2026-12-14 with open-abap-core df18c48 and @abaplint/runtime 2.15.2: no exception, the document holds `<DATA><REF href="#o1"/></DATA>`; add_object still writes an empty element in the ELSE branch. cx_xslt_serialization_error exists in src/exceptions since #1342 and is raised for a data reference to a type without a name, not here'
  - 'read 2026-10-22 in open-abap-core main 239b817 - `src/kernel/call_transformation/kernel_call_transformation.clas.locals_imp.abap:116-145` (`lcl_heap->add_object`): `is_serializable` is set from the interface list; the `ELSE` branch writes `|<prg:{ lv_name } … id="o{ mv_counter }"/>|` and returns an id, no exception'
  - 'abap2UI5 `src/01/02/z2ui5_cl_ui5_client.clas.locals_imp.abap:189-193` (2026-09): the vendored ajson AND-filter ''does not compose if_serializable_object, so every filter class'' passed every check and failed only on a real system with APP_SERIALIZATION_ERROR; `src/01/02/z2ui5_cl_ui5_serializer.clas.abap:1-5` (''open-abap skips what a system refuses'' - the class is non-FINAL only so a test can inject the failure); `z2ui5_cl_ui5_client.clas.testclasses.abap:29-33`, `:1380-1382`, `:1505-1507`'
  - 'the workaround in abap2UI5: `rtti_check_serializable` at bind time (`z2ui5_cl_ui5_util_context`), which re-implements the check the transformation should make'
  - 'prepared 2026-10-23 as `oblomov-dev/fork-open-abap-core` branch `fix/call-transformation-serializable` (4a4c8c9, not pushed): lcl_heap->add_object raises cx_xslt_serialization_error for a class without IF_SERIALIZABLE_OBJECT, two tests replaced; core suite 1172 green, abaplint clean. HELD: abap2UI5''s own transpiled suite then fails at the first roundtrip because every app holds `client`, a z2ui5_cl_ui5_client that does not implement the interface, and that serializes fine on real systems - so a system must treat a nested reference to a plain object differently from the SOURCE object itself; the system check ZTEST_SERIALIZABLE (cases C1 to C3) decides what the branch must do before it is filed'
  - 'checked 2026-12-11: held - on real systems a class without IF_SERIALIZABLE_OBJECT serializes in the cases tried so far; needs a system check before a change to open-abap-core'
  - 'measured 2026-12-18: abap2UI5 main 8271fe0c downported and transpiled against open-abap-core HEAD 7aae1a1 (pin replaced in node/setup/fetch-deps.mjs): npm run unit stops at Z2UI5_CL_UI5_APP_HI_WORLD->test_post_names_input with APP_SERIALIZATION_ERROR; a log line at the CX_XSLT_SERIALIZATION_ERROR raise of kernel_call_transformation names Z2UI5_CL_UI5_CLIENT, the app''s `DATA client TYPE REF TO z2ui5_if_client`'
  - 'abap2UI5/samples-controls e2e-nightly red from 2026-12-15 (167/167 ports HTTP 500 APP_SERIALIZATION_ERROR per shard): its e2e-build cloned open-abap-core at HEAD; fixed by building against the framework''s pins (abap2UI5/samples-controls#334)'
  - 'the item''s own earlier evidence (2026-10-23 held, 2026-12-11 "needs a system check before a change to open-abap-core") was not acted on before #1396 was filed - the system check is still missing'
checked_upstream: 2026-12-18
---

# core: refuse a non-serializable object in `CALL TRANSFORMATION id`

## What happens

```abap
CLASS lcl_plain DEFINITION. ENDCLASS.          " no if_serializable_object
DATA: BEGIN OF ls_state, ref TYPE REF TO object, END OF ls_state.
ls_state-ref = NEW lcl_plain( ).
CALL TRANSFORMATION id SOURCE data = ls_state RESULT XML lv_xml.
" system:            CX_XSLT_SERIALIZATION_ERROR
" open-abap-core:    <prg:LCL_PLAIN … id="o1"/>, no error
```

`lcl_heap->add_object` in `kernel_call_transformation.clas.locals_imp.abap`
tests the interface list and, for a class without
`IF_SERIALIZABLE_OBJECT`, writes an empty element and goes on. The
asXML then deserialises to an initial reference, so even a round-trip
test is green. abap2UI5 learned it from a user's system: a filter class
of the vendored ajson lacked the interface and every state that held one
failed with APP_SERIALIZATION_ERROR - after a transpiled suite of some
thousand tests had passed.

## Proposed change

In the `ELSE` branch raise `cx_xslt_serialization_error` (exists in
open-abap-core? if not, add it under `src/exceptions`, inheriting from
`cx_xslt_runtime_error`/`cx_transformation_error` as on a system) with
the class name in the text. `CALL TRANSFORMATION` on a system raises
`CX_XSLT_SERIALIZATION_ERROR` for exactly this case; the existing kernel
test classes gain one test with a plain class.

## How to file

An issue or PR against open-abap/open-abap-core with the snippet.

## The system check (open, 2026-12-18)

Run this report on a system (SE38, `Z_XSLT_SERIALIZE_PROBE`) and record its
output here. Each case serializes a serializable container whose attribute
points to an object of a class WITHOUT `IF_SERIALIZABLE_OBJECT`: typed with a
local interface, with the class, `REF TO object`, private, a global class
(`CL_ABAP_ELEMDESCR`) and `Z2UI5_CL_UI5_CLIENT` itself (created dynamically,
`P_CLASS`). It prints per case whether `CALL TRANSFORMATION id` raised or
which XML came out. Checked with abaplint 2.120.148 at v750: 0 issues.

```abap
REPORT z_xslt_serialize_probe.

* Which object references does CALL TRANSFORMATION id refuse on this system?
* Each case serializes a SERIALIZABLE container whose attribute points to an
* object of a class WITHOUT if_serializable_object, typed in different ways.
* The output says per case: raised <exception> - or the XML that came out.

PARAMETERS p_class TYPE seoclsname DEFAULT 'Z2UI5_CL_UI5_CLIENT'.

INTERFACE lif_probe.
  METHODS m.
ENDINTERFACE.

CLASS lcl_plain DEFINITION.
  PUBLIC SECTION.
    INTERFACES lif_probe.
    DATA mv_value TYPE i VALUE 1.
ENDCLASS.

CLASS lcl_plain IMPLEMENTATION.
  METHOD lif_probe~m.
  ENDMETHOD.
ENDCLASS.

* the attribute typed with a LOCAL interface
CLASS lcl_cont_intf DEFINITION.
  PUBLIC SECTION.
    INTERFACES if_serializable_object.
    DATA mv_name TYPE string VALUE `intf`.
    DATA mo_ref  TYPE REF TO lif_probe.
ENDCLASS.

* the attribute typed with the class itself
CLASS lcl_cont_class DEFINITION.
  PUBLIC SECTION.
    INTERFACES if_serializable_object.
    DATA mv_name TYPE string VALUE `class`.
    DATA mo_ref  TYPE REF TO lcl_plain.
ENDCLASS.

* the attribute typed REF TO object
CLASS lcl_cont_object DEFINITION.
  PUBLIC SECTION.
    INTERFACES if_serializable_object.
    DATA mv_name TYPE string VALUE `object`.
    DATA mo_ref  TYPE REF TO object.
ENDCLASS.

* the attribute in the PRIVATE section
CLASS lcl_cont_private DEFINITION.
  PUBLIC SECTION.
    INTERFACES if_serializable_object.
    METHODS set IMPORTING io TYPE REF TO object.
  PRIVATE SECTION.
    DATA mv_name TYPE string VALUE `private`.
    DATA mo_ref  TYPE REF TO object.
ENDCLASS.

CLASS lcl_cont_private IMPLEMENTATION.
  METHOD set.
    mo_ref = io.
  ENDMETHOD.
ENDCLASS.

CLASS lcl_probe DEFINITION.
  PUBLIC SECTION.
    CLASS-METHODS run
      IMPORTING iv_case TYPE string
                io_src  TYPE REF TO object.
    CLASS-METHODS serializable
      IMPORTING io            TYPE REF TO object
      RETURNING VALUE(result) TYPE string.
    CLASS-METHODS create_global
      IMPORTING iv_class      TYPE seoclsname
      RETURNING VALUE(result) TYPE REF TO object.
ENDCLASS.

CLASS lcl_probe IMPLEMENTATION.

  METHOD run.
    DATA lv_xml TYPE string.
    DATA lx    TYPE REF TO cx_root.
    TRY.
        CALL TRANSFORMATION id SOURCE data = io_src RESULT XML lv_xml.
        WRITE: / iv_case, ': no exception'.
        WRITE: / `   `, substring( val = lv_xml len = nmin( val1 = 300 val2 = strlen( lv_xml ) ) ).
      CATCH cx_root INTO lx.
        WRITE: / iv_case, ': raised', cl_abap_classdescr=>get_class_name( lx ).
        WRITE: / `   `, lx->get_text( ).
        IF lx->previous IS BOUND.
          WRITE: / `    previous:`, cl_abap_classdescr=>get_class_name( lx->previous ),
                   lx->previous->get_text( ).
        ENDIF.
    ENDTRY.
    ULINE.
  ENDMETHOD.

  METHOD serializable.
    DATA lo_descr TYPE REF TO cl_abap_classdescr.
    lo_descr ?= cl_abap_typedescr=>describe_by_object_ref( io ).
    READ TABLE lo_descr->interfaces TRANSPORTING NO FIELDS
         WITH KEY name = 'IF_SERIALIZABLE_OBJECT'.
    IF sy-subrc = 0.
      result = |{ lo_descr->get_relative_name( ) } implements IF_SERIALIZABLE_OBJECT|.
    ELSE.
      result = |{ lo_descr->get_relative_name( ) } does NOT implement IF_SERIALIZABLE_OBJECT|.
    ENDIF.
  ENDMETHOD.

  METHOD create_global.
    " every non-optional IMPORTING parameter of the constructor gets an
    " initial value of its type, so the probe compiles without the class
    DATA lo_descr TYPE REF TO cl_abap_classdescr.
    DATA lt_par   TYPE abap_parmbind_tab.
    DATA ls_par   TYPE abap_parmbind.
    DATA lo_type  TYPE REF TO cl_abap_datadescr.
    DATA lx       TYPE REF TO cx_root.

    cl_abap_typedescr=>describe_by_name( EXPORTING  p_name         = iv_class
                                         RECEIVING  p_descr_ref    = DATA(lo_any)
                                         EXCEPTIONS type_not_found = 1 ).
    IF sy-subrc <> 0.
      WRITE: / iv_class, 'not found - the global case is skipped'.
      RETURN.
    ENDIF.
    lo_descr ?= lo_any.

    READ TABLE lo_descr->methods INTO DATA(ls_method) WITH KEY name = 'CONSTRUCTOR'.
    IF sy-subrc = 0.
      LOOP AT ls_method-parameters INTO DATA(ls_param)
           WHERE parm_kind = cl_abap_objectdescr=>importing AND is_optional = abap_false.
        lo_type = lo_descr->get_method_parameter_type( p_method_name    = 'CONSTRUCTOR'
                                                       p_parameter_name = ls_param-name ).
        ls_par-name = ls_param-name.
        ls_par-kind = cl_abap_objectdescr=>exporting.
        CREATE DATA ls_par-value TYPE HANDLE lo_type.
        INSERT ls_par INTO TABLE lt_par.
      ENDLOOP.
    ENDIF.

    TRY.
        CREATE OBJECT result TYPE (iv_class) PARAMETER-TABLE lt_par.
      CATCH cx_root INTO lx.
        WRITE: / iv_class, 'could not be created:', lx->get_text( ).
    ENDTRY.
  ENDMETHOD.

ENDCLASS.

START-OF-SELECTION.

  DATA(lo_plain) = NEW lcl_plain( ).
  WRITE: / lcl_probe=>serializable( lo_plain ).
  ULINE.

  " 0. the non-serializable object itself, at the top level
  lcl_probe=>run( iv_case = `0 top level, local class`
                  io_src  = lo_plain ).

  " 1. REF TO a local interface (the shape of an app's `client` attribute)
  DATA(lo_intf) = NEW lcl_cont_intf( ).
  lo_intf->mo_ref = lo_plain.
  lcl_probe=>run( iv_case = `1 attribute REF TO interface, local class`
                  io_src  = lo_intf ).

  " 2. REF TO the class itself
  DATA(lo_class) = NEW lcl_cont_class( ).
  lo_class->mo_ref = lo_plain.
  lcl_probe=>run( iv_case = `2 attribute REF TO class, local class`
                  io_src  = lo_class ).

  " 3. REF TO object, the same local object
  DATA(lo_obj) = NEW lcl_cont_object( ).
  lo_obj->mo_ref = lo_plain.
  lcl_probe=>run( iv_case = `3 attribute REF TO object, local class`
                  io_src  = lo_obj ).

  " 4. a private attribute
  DATA(lo_priv) = NEW lcl_cont_private( ).
  lo_priv->set( lo_plain ).
  lcl_probe=>run( iv_case = `4 private attribute, local class`
                  io_src  = lo_priv ).

  " 5. a GLOBAL class without the interface - CL_ABAP_ELEMDESCR
  DATA(lo_td) = cl_abap_typedescr=>describe_by_name( 'I' ).
  WRITE: / lcl_probe=>serializable( lo_td ).
  DATA(lo_obj2) = NEW lcl_cont_object( ).
  lo_obj2->mo_ref = lo_td.
  lcl_probe=>run( iv_case = `5 attribute REF TO object, global CL_ABAP_ELEMDESCR`
                  io_src  = lo_obj2 ).

  " 6. the abap2UI5 client (or the class named in P_CLASS)
  DATA(lo_global) = lcl_probe=>create_global( p_class ).
  IF lo_global IS BOUND.
    WRITE: / lcl_probe=>serializable( lo_global ).
    DATA(lo_obj3) = NEW lcl_cont_object( ).
    lo_obj3->mo_ref = lo_global.
    lcl_probe=>run( iv_case = |6 attribute REF TO object, global { p_class }|
                    io_src  = lo_obj3 ).
  ENDIF.

  " 7. an initial reference, for comparison
  lcl_probe=>run( iv_case = `7 attribute REF TO interface, initial`
                  io_src  = NEW lcl_cont_intf( ) ).
```

