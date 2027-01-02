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


" switches the session on with its first render and fails on the event BOOM
CLASS ltcl_app_sticky DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_sticky IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    IF client->check_on_init( ) = abap_true.
      client->set_session_stateful( ).
      client->view_display(
          `<mvc:View xmlns:mvc="sap.ui.core.mvc" xmlns="sap.m"><Text text="sticky"/></mvc:View>` ).
      RETURN.
    ENDIF.
    IF client->get( )-event = `BOOM`.
      RAISE EXCEPTION TYPE cx_sy_zerodivide.
    ENDIF.

  ENDMETHOD.

ENDCLASS.


" binds a flat table with a form feed in a cell - the model's fast path
" writes the cell itself and leaves that character raw
CLASS ltcl_app_controls DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    TYPES:
      BEGIN OF ty_s_row,
        name TYPE string,
      END OF ty_s_row.
    TYPES temp2_304c222ecc TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.
DATA mt_rows TYPE temp2_304c222ecc.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_controls IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.
      DATA temp3 TYPE ltcl_app_controls=>ty_s_row.
      DATA temp1 TYPE xstring.

    IF client->check_on_init( ) = abap_true.
      CLEAR temp3.
      temp1 = `0C`.
      temp3-name = `a` && /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( temp1 ) && `b`.
      INSERT temp3
             INTO TABLE mt_rows.
      client->view_display(
          |<mvc:View xmlns:mvc="sap.ui.core.mvc" xmlns="sap.m"><List items="{ client->_bind( mt_rows ) }">| &&
          |<StandardListItem title="\{NAME\}"/></List></mvc:View>| ).
    ENDIF.

  ENDMETHOD.

ENDCLASS.


" asks for hash routing with its first render and leaves on the event BACK
CLASS ltcl_app_routed DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_routed IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.
      DATA temp4 TYPE string_table.

    IF client->check_on_init( ) = abap_true.
      CLEAR temp4.
      INSERT client->cs_nav_mode-keep INTO TABLE temp4.
      client->follow_up_action( val   = client->cs_event-hash_routing
                                t_arg = temp4 ).
      client->view_display(
          `<mvc:View xmlns:mvc="sap.ui.core.mvc" xmlns="sap.m"><Text text="routed"/></mvc:View>` ).
      RETURN.
    ENDIF.
    IF client->get( )-event = `BACK`.
      client->nav_app_leave( ).
    ENDIF.

  ENDMETHOD.

ENDCLASS.


" never asks for routing itself; calls the routed app on the event GO
CLASS ltcl_app_plain DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_plain IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.
      DATA temp6 TYPE REF TO ltcl_app_routed.

    IF client->check_on_init( ) = abap_true OR client->check_on_navigated( ) = abap_true.
      client->view_display(
          `<mvc:View xmlns:mvc="sap.ui.core.mvc" xmlns="sap.m"><Text text="plain"/></mvc:View>` ).
      RETURN.
    ENDIF.
    IF client->get( )-event = `GO`.
      CREATE OBJECT temp6 TYPE ltcl_app_routed.
      client->nav_app_call( temp6 ).
    ENDIF.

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
    " the draft a request continued is read as it was stored, not as the
    " request left the app
    METHODS test_draft_read_continued FOR TESTING RAISING cx_static_check.
    " a routed app that leaves back to a plain one does not hand it its mode
    METHODS test_leave_to_plain_app FOR TESTING RAISING cx_static_check.
    " the model draft_read( ) hands out is JSON a parser takes, also with a
    " control character in a bound value
    METHODS test_draft_model_controls FOR TESTING RAISING cx_static_check.
    " a stateful session survives the failure of the roundtrip right
    " after the one that switched it on
    METHODS test_sticky_after_failure FOR TESTING RAISING cx_static_check.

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
    DATA temp7 TYPE REF TO ltcl_store.

    mi_store_before = /z2ui5/cl_ui5_srv_draft=>get_instance( ).
    CREATE OBJECT temp7 TYPE ltcl_store.
    /z2ui5/cl_ui5_srv_draft=>set_instance( temp7 ).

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

  METHOD test_sticky_after_failure.

    DATA lo_tab TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA lv_id TYPE string.
    DATA temp2 TYPE REF TO ltcl_app_sticky.
    CREATE OBJECT lo_tab TYPE /z2ui5/cl_ui5_headless.
    CREATE OBJECT temp2 TYPE ltcl_app_sticky.
    lv_id = id_of( lo_tab->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = temp2 ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_tab->check_sticky( ) ).

    " the roundtrip right after the switch fails: the held handler puts
    " back the action it started with (session_roll_back) ...
    TRY.
        lo_tab->request( |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"BOOM"\}\}\}| ).
        cl_abap_unit_assert=>fail( `the app raises on BOOM` ).
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_tab->check_sticky( ) ).

    " ... and with it the state the FAILED request started in, which is
    " stateful. Put back to the start state of the request before it - the
    " one that switched the session on, so abap_false - the next roundtrip
    " ran as a stateless one and the instance was let go, in a session the
    " server still held
    lo_tab->request( |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"HIT"\}\}\}| ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_tab->check_sticky( ) ).

  ENDMETHOD.

  METHOD test_event_on_draft.

    DATA lo_tab TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA lv_id TYPE string.
    DATA temp3 TYPE REF TO /z2ui5/cl_ui5_app_hi_world.
    DATA lv_response TYPE string.
    DATA temp4 TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA temp5 TYPE xsdboolean.
    CREATE OBJECT lo_tab TYPE /z2ui5/cl_ui5_headless.
    CREATE OBJECT temp3 TYPE /z2ui5/cl_ui5_app_hi_world.
    lv_id = id_of( lo_tab->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = temp3 ) ).

    " an event of a stateless app restores it from its draft - a new tab
    " that knows only the id is the same as the one that started it
    CREATE OBJECT temp4 TYPE /z2ui5/cl_ui5_headless.
    lv_response = temp4->request(
        |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"BUTTON_POST"\},"MODEL":\{"NAME":"Ada"\}\}\}| ).

    temp5 = boolc( lv_response CS `Ada` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp5
                                      msg = lv_response ).
    cl_abap_unit_assert=>assert_differs( exp = lv_id
                                         act = id_of( lv_response ) ).

  ENDMETHOD.

  METHOD test_draft_read_continued.

    DATA lv_id TYPE string.
    DATA temp5 TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA temp1 TYPE REF TO /z2ui5/cl_ui5_app_hi_world.
    DATA lv_next TYPE string.
    DATA temp6 TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA lv_before TYPE /z2ui5/cl_ui5_headless=>ty_s_draft-model.
    DATA temp7 TYPE xsdboolean.
    DATA lv_after TYPE /z2ui5/cl_ui5_headless=>ty_s_draft-model.
    DATA temp8 TYPE xsdboolean.
    CREATE OBJECT temp5 TYPE /z2ui5/cl_ui5_headless.
    CREATE OBJECT temp1 TYPE /z2ui5/cl_ui5_app_hi_world.
    lv_id = id_of( temp5->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = temp1 ) ).
    CREATE OBJECT temp6 TYPE /z2ui5/cl_ui5_headless.
    lv_next = id_of( temp6->request(
        |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"BUTTON_POST"\},"MODEL":\{"NAME":"Ada"\}\}\}| ) ).

    " The request loaded the draft it continued and went on working with
    " that very container - which the request buffer still holds under the
    " OLD id. A second tab, a Back step or the retry of a lost response
    " reads that draft: it is what the store holds, without the name
    lv_before = /z2ui5/cl_ui5_headless=>draft_read( lv_id )-model.
    temp7 = boolc( lv_before CS `Ada` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp7
                                       msg = lv_before ).
    lv_after = /z2ui5/cl_ui5_headless=>draft_read( lv_next )-model.
    temp8 = boolc( lv_after CS `Ada` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp8
                                      msg = lv_after ).

  ENDMETHOD.

  METHOD test_leave_to_plain_app.

    " the whole flow, draft by draft: the mode is inherited where the hop is
    " built (z2ui5_cl_ui5_action=>prepare_app_stack), which a handler set
    " up by hand never runs through
    DATA lo_tab TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA lv_id TYPE string.
    DATA temp7 TYPE REF TO ltcl_app_plain.
    DATA lv_called TYPE string.
    DATA temp9 TYPE xsdboolean.
    DATA lv_left TYPE string.
    DATA temp10 TYPE xsdboolean.
    DATA temp11 TYPE xsdboolean.
    DATA lv_next TYPE string.
    DATA temp12 TYPE xsdboolean.
    CREATE OBJECT lo_tab TYPE /z2ui5/cl_ui5_headless.
    CREATE OBJECT temp7 TYPE ltcl_app_plain.
    lv_id = id_of( lo_tab->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = temp7 ) ).

    lv_called = lo_tab->request( |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"GO"\}\}\}| ).
    temp9 = boolc( lv_called CS `"setNavRouting":"KEEP"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp9
                                      msg = lv_called ).

    " back on the app that never asked for routing: the hop switches it
    " off. It used to take the leaving app's KEEP, keep its draft route in
    " the address bar and hand the mode on with every later nav_app_call( )
    lv_left = lo_tab->request(
        |\{"value":\{"S_FRONT":\{"ID":"{ id_of( lv_called ) }","EVENT":"BACK"\}\}\}| ).
    temp10 = boolc( lv_left CS `"APP":"LTCL_APP_PLAIN"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp10
                                      msg = lv_left ).
    temp11 = boolc( lv_left CS `"setNavRouting":"DEFAULT"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp11
                                      msg = lv_left ).

    " and it stays off: a plain event of that app names no mode
    lv_next = lo_tab->request(
        |\{"value":\{"S_FRONT":\{"ID":"{ id_of( lv_left ) }","EVENT":"NOP"\}\}\}| ).
    temp12 = boolc( lv_next CS `setNavRouting` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp12
                                       msg = lv_next ).

  ENDMETHOD.

  METHOD test_draft_model_controls.

    DATA lv_id TYPE string.
    DATA temp9 TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA temp2 TYPE REF TO ltcl_app_controls.
    DATA lv_model TYPE /z2ui5/cl_ui5_headless=>ty_s_draft-model.
    DATA temp8 TYPE xstring.
    DATA lv_ctrl TYPE string.
    DATA temp13 TYPE xsdboolean.
    DATA temp14 TYPE xsdboolean.
    CREATE OBJECT temp9 TYPE /z2ui5/cl_ui5_headless.
    CREATE OBJECT temp2 TYPE ltcl_app_controls.
    lv_id = id_of( temp9->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = temp2 ) ).

    " the response escapes a raw control character at its one door
    " (z2ui5_cl_ui5_handler); the model read off the draft goes past that
    " door and is "the view model, as JSON" all the same
    lv_model = /z2ui5/cl_ui5_headless=>draft_read( lv_id )-model.
    temp8 = `0C`.
    lv_ctrl = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( temp8 ).

    temp13 = boolc( lv_model CS `a\u000Cb` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp13
                                      msg = lv_model ).
    temp14 = boolc( lv_model CA lv_ctrl ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp14 ).

  ENDMETHOD.

ENDCLASS.
