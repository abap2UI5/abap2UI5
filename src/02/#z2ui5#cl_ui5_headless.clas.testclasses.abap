" the drafts of one test, in memory - no row reaches Z2UI5_T_01
CLASS ltcl_store DEFINITION FINAL FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_ui5_draft_store.

  PROTECTED SECTION.
  PRIVATE SECTION.
    TYPES temp1_62f4b38030 TYPE STANDARD TABLE OF /z2ui5/if_ui5_draft_store=>ty_s_db WITH DEFAULT KEY.
DATA mt_db TYPE temp1_62f4b38030.
ENDCLASS.


CLASS ltcl_store IMPLEMENTATION.

  METHOD /z2ui5/if_ui5_draft_store~count_entries.
    result = lines( mt_db ).
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~count_entries_total.
    result = lines( mt_db ).
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~create.
    DATA temp1 TYPE /z2ui5/if_ui5_draft_store=>ty_s_db.
    CLEAR temp1.
    temp1-id = draft-id.
    temp1-id_prev = draft-id_prev.
    temp1-id_prev_app = draft-id_prev_app.
    temp1-id_prev_app_stack = draft-id_prev_app_stack.
    temp1-uname = /z2ui5/cl_ui5_util_context=>sy_get( )-uname.
    temp1-data = model_xml.
    INSERT temp1 INTO TABLE mt_db.
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~read_draft.
    DATA temp2 LIKE LINE OF mt_db.
    DATA lr_db LIKE REF TO temp2.
    LOOP AT mt_db REFERENCE INTO lr_db WHERE id = id. "#EC CI_SORTSEQ
      result = lr_db->*.
      RETURN.
    ENDLOOP.
    RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
      EXPORTING val = `NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND`.
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~read_info.
    DATA ls_db TYPE /z2ui5/if_ui5_draft_store=>ty_s_db.
    ls_db = /z2ui5/if_ui5_draft_store~read_draft( id ).
    CLEAR result.
    result-id = ls_db-id.
    result-id_prev = ls_db-id_prev.
    result-id_prev_app = ls_db-id_prev_app.
    result-id_prev_app_stack = ls_db-id_prev_app_stack.
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~check_exists.
    LOOP AT mt_db TRANSPORTING NO FIELDS WHERE id = id. "#EC CI_SORTSEQ
      result = abap_true.
      RETURN.
    ENDLOOP.
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~cleanup ##NEEDED.
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~prune_chain ##NEEDED.
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~touch ##NEEDED.
  ENDMETHOD.

ENDCLASS.


CLASS ltcl_test DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    DATA mi_store_before TYPE REF TO /z2ui5/if_ui5_draft_store.

    METHODS setup.
    METHODS teardown.

    METHODS test_nothing_yet     FOR TESTING RAISING cx_static_check.
    METHODS test_start_and_draft FOR TESTING RAISING cx_static_check.
    METHODS test_event_on_draft  FOR TESTING RAISING cx_static_check.

    " the draft id a response names
    METHODS id_of
      IMPORTING
        iv_response   TYPE string
      RETURNING
        VALUE(result) TYPE string
      RAISING
        cx_static_check.

ENDCLASS.


CLASS ltcl_test IMPLEMENTATION.

  METHOD setup.
    DATA temp3 TYPE REF TO ltcl_store.

    mi_store_before = /z2ui5/cl_ui5_srv_draft=>get_instance( ).
    CREATE OBJECT temp3 TYPE ltcl_store.
    /z2ui5/cl_ui5_srv_draft=>set_instance( temp3 ).

  ENDMETHOD.

  METHOD teardown.

    /z2ui5/cl_ui5_srv_draft=>set_instance( mi_store_before ).

  ENDMETHOD.

  METHOD id_of.

    result = /z2ui5/cl_ui5_ajs=>parse( iv_response )->get_string( `/S_FRONT/ID` ).

  ENDMETHOD.

  METHOD test_nothing_yet.

    " before the first request there is no app, no session and no draft
    DATA lo_tab TYPE REF TO /z2ui5/cl_ui5_headless.
    CREATE OBJECT lo_tab TYPE /z2ui5/cl_ui5_headless.
    cl_abap_unit_assert=>assert_not_bound( lo_tab->get_app( ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_tab->check_sticky( ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_headless=>draft_check( `` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_headless=>draft_check( `NO_SUCH_DRAFT` ) ).

  ENDMETHOD.

  METHOD test_start_and_draft.

    " the first POST of a page - no id - runs the instance it is handed
    DATA lo_app TYPE REF TO /z2ui5/cl_ui5_app_hi_world.
    DATA lo_tab TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA lv_response TYPE string.
    DATA temp1 TYPE xsdboolean.
    DATA temp2 TYPE xsdboolean.
    DATA lv_id TYPE string.
    CREATE OBJECT lo_app TYPE /z2ui5/cl_ui5_app_hi_world.
    CREATE OBJECT lo_tab TYPE /z2ui5/cl_ui5_headless.
    lv_response = lo_tab->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = lo_app ).

    temp1 = boolc( lv_response CS `abap2UI5 - Hello World` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp1
                                      msg = lv_response ).
    temp2 = boolc( lo_tab->get_app( ) = lo_app ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp2 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_tab->check_sticky( ) ).

    " the draft it saved is what a new tab continues from
    lv_id = id_of( lv_response ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_headless=>draft_check( lv_id ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Z2UI5_CL_UI5_APP_HI_WORLD`
                                        act = /z2ui5/cl_ui5_headless=>draft_read( lv_id )-app ).

  ENDMETHOD.

  METHOD test_event_on_draft.

    DATA lo_tab TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA lv_id TYPE string.
    DATA temp1 TYPE REF TO /z2ui5/cl_ui5_app_hi_world.
    DATA lv_response TYPE string.
    DATA temp2 TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA temp3 TYPE xsdboolean.
    CREATE OBJECT lo_tab TYPE /z2ui5/cl_ui5_headless.
    CREATE OBJECT temp1 TYPE /z2ui5/cl_ui5_app_hi_world.
    lv_id = id_of( lo_tab->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = temp1 ) ).

    " an event of a stateless app restores it from its draft - a new tab
    " that knows only the id is the same as the one that started it
    CREATE OBJECT temp2 TYPE /z2ui5/cl_ui5_headless.
    lv_response = temp2->request(
        |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"BUTTON_POST"\},"MODEL":\{"NAME":"Ada"\}\}\}| ).

    temp3 = boolc( lv_response CS `Ada` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp3
                                      msg = lv_response ).
    cl_abap_unit_assert=>assert_differs( exp = lv_id
                                         act = id_of( lv_response ) ).

  ENDMETHOD.

ENDCLASS.
