" the drafts of one test, in memory - no row reaches Z2UI5_T_01
CLASS ltcl_store DEFINITION FINAL FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_ui5_draft_store.

  PROTECTED SECTION.
  PRIVATE SECTION.
    DATA mt_db TYPE STANDARD TABLE OF /z2ui5/if_ui5_draft_store=>ty_s_db WITH EMPTY KEY.
ENDCLASS.


CLASS ltcl_store IMPLEMENTATION.

  METHOD /z2ui5/if_ui5_draft_store~count_entries.
    result = lines( mt_db ).
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~count_entries_total.
    result = lines( mt_db ).
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~create.
    INSERT VALUE #( id                = draft-id
                    id_prev           = draft-id_prev
                    id_prev_app       = draft-id_prev_app
                    id_prev_app_stack = draft-id_prev_app_stack
                    uname             = /z2ui5/cl_ui5_util_context=>sy_get( )-uname
                    data              = model_xml ) INTO TABLE mt_db.
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~read_draft.
    LOOP AT mt_db REFERENCE INTO DATA(lr_db) WHERE id = id. "#EC CI_SORTSEQ
      result = lr_db->*.
      RETURN.
    ENDLOOP.
    RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
      EXPORTING val = `NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND`.
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_draft_store~read_info.
    DATA(ls_db) = /z2ui5/if_ui5_draft_store~read_draft( id ).
    result = VALUE #( id                = ls_db-id
                      id_prev           = ls_db-id_prev
                      id_prev_app       = ls_db-id_prev_app
                      id_prev_app_stack = ls_db-id_prev_app_stack ).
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
    DATA mt_rows TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_controls IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    IF client->check_on_init( ) = abap_true.
      INSERT VALUE #( name = `a` && /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( CONV xstring( `0C` ) ) && `b` )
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

    IF client->check_on_init( ) = abap_true.
      client->follow_up_action( val   = client->cs_event-hash_routing
                                t_arg = VALUE #( ( client->cs_nav_mode-keep ) ) ).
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

    IF client->check_on_init( ) = abap_true OR client->check_on_navigated( ) = abap_true.
      client->view_display(
          `<mvc:View xmlns:mvc="sap.ui.core.mvc" xmlns="sap.m"><Text text="plain"/></mvc:View>` ).
      RETURN.
    ENDIF.
    IF client->get( )-event = `GO`.
      client->nav_app_call( NEW ltcl_app_routed( ) ).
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

    mi_store_before = /z2ui5/cl_ui5_srv_draft=>get_instance( ).
    /z2ui5/cl_ui5_srv_draft=>set_instance( NEW ltcl_store( ) ).

  ENDMETHOD.

  METHOD teardown.

    /z2ui5/cl_ui5_srv_draft=>set_instance( mi_store_before ).

  ENDMETHOD.

  METHOD id_of.

    result = /z2ui5/cl_ui5_ajs=>parse( iv_response )->get_string( `/S_FRONT/ID` ).

  ENDMETHOD.

  METHOD test_nothing_yet.

    " before the first request there is no app, no session and no draft
    DATA(lo_tab) = NEW /z2ui5/cl_ui5_headless( ).
    cl_abap_unit_assert=>assert_not_bound( lo_tab->get_app( ) ).
    cl_abap_unit_assert=>assert_false( lo_tab->check_sticky( ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_headless=>draft_check( `` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_headless=>draft_check( `NO_SUCH_DRAFT` ) ).

  ENDMETHOD.

  METHOD test_start_and_draft.

    " the first POST of a page - no id - runs the instance it is handed
    DATA(lo_app) = NEW /z2ui5/cl_ui5_app_hi_world( ).
    DATA(lo_tab) = NEW /z2ui5/cl_ui5_headless( ).
    DATA(lv_response) = lo_tab->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = lo_app ).

    cl_abap_unit_assert=>assert_true( act = xsdbool( lv_response CS `abap2UI5 - Hello World` )
                                      msg = lv_response ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_tab->get_app( ) = lo_app ) ).
    cl_abap_unit_assert=>assert_false( lo_tab->check_sticky( ) ).

    " the draft it saved is what a new tab continues from
    DATA(lv_id) = id_of( lv_response ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_headless=>draft_check( lv_id ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Z2UI5_CL_UI5_APP_HI_WORLD`
                                        act = /z2ui5/cl_ui5_headless=>draft_read( lv_id )-app ).

  ENDMETHOD.

  METHOD test_sticky_after_failure.

    DATA(lo_tab) = NEW /z2ui5/cl_ui5_headless( ).
    DATA(lv_id) = id_of( lo_tab->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = NEW ltcl_app_sticky( ) ) ).
    cl_abap_unit_assert=>assert_true( lo_tab->check_sticky( ) ).

    " the roundtrip right after the switch fails: the held handler puts
    " back the action it started with (session_roll_back) ...
    TRY.
        lo_tab->request( |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"BOOM"\}\}\}| ).
        cl_abap_unit_assert=>fail( `the app raises on BOOM` ).
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.
    cl_abap_unit_assert=>assert_true( lo_tab->check_sticky( ) ).

    " ... and with it the state the FAILED request started in, which is
    " stateful. Put back to the start state of the request before it - the
    " one that switched the session on, so abap_false - the next roundtrip
    " ran as a stateless one and the instance was let go, in a session the
    " server still held
    lo_tab->request( |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"HIT"\}\}\}| ).
    cl_abap_unit_assert=>assert_true( lo_tab->check_sticky( ) ).

  ENDMETHOD.

  METHOD test_event_on_draft.

    DATA(lo_tab) = NEW /z2ui5/cl_ui5_headless( ).
    DATA(lv_id) = id_of( lo_tab->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = NEW /z2ui5/cl_ui5_app_hi_world( ) ) ).

    " an event of a stateless app restores it from its draft - a new tab
    " that knows only the id is the same as the one that started it
    DATA(lv_response) = NEW /z2ui5/cl_ui5_headless( )->request(
        |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"BUTTON_POST"\},"MODEL":\{"NAME":"Ada"\}\}\}| ).

    cl_abap_unit_assert=>assert_true( act = xsdbool( lv_response CS `Ada` )
                                      msg = lv_response ).
    cl_abap_unit_assert=>assert_differs( exp = lv_id
                                         act = id_of( lv_response ) ).

  ENDMETHOD.

  METHOD test_draft_read_continued.

    DATA(lv_id) = id_of( NEW /z2ui5/cl_ui5_headless( )->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = NEW /z2ui5/cl_ui5_app_hi_world( ) ) ).
    DATA(lv_next) = id_of( NEW /z2ui5/cl_ui5_headless( )->request(
        |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"BUTTON_POST"\},"MODEL":\{"NAME":"Ada"\}\}\}| ) ).

    " The request loaded the draft it continued and went on working with
    " that very container - which the request buffer still holds under the
    " OLD id. A second tab, a Back step or the retry of a lost response
    " reads that draft: it is what the store holds, without the name
    DATA(lv_before) = /z2ui5/cl_ui5_headless=>draft_read( lv_id )-model.
    cl_abap_unit_assert=>assert_false( act = xsdbool( lv_before CS `Ada` )
                                       msg = lv_before ).
    DATA(lv_after) = /z2ui5/cl_ui5_headless=>draft_read( lv_next )-model.
    cl_abap_unit_assert=>assert_true( act = xsdbool( lv_after CS `Ada` )
                                      msg = lv_after ).

  ENDMETHOD.

  METHOD test_leave_to_plain_app.

    " the whole flow, draft by draft: the mode is inherited where the hop is
    " built (z2ui5_cl_ui5_action=>prepare_app_stack), which a handler set
    " up by hand never runs through
    DATA(lo_tab) = NEW /z2ui5/cl_ui5_headless( ).
    DATA(lv_id) = id_of( lo_tab->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = NEW ltcl_app_plain( ) ) ).

    DATA(lv_called) = lo_tab->request( |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"GO"\}\}\}| ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lv_called CS `"setNavRouting":"KEEP"` )
                                      msg = lv_called ).

    " back on the app that never asked for routing: the hop switches it
    " off. It used to take the leaving app's KEEP, keep its draft route in
    " the address bar and hand the mode on with every later nav_app_call( )
    DATA(lv_left) = lo_tab->request(
        |\{"value":\{"S_FRONT":\{"ID":"{ id_of( lv_called ) }","EVENT":"BACK"\}\}\}| ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lv_left CS `"APP":"LTCL_APP_PLAIN"` )
                                      msg = lv_left ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lv_left CS `"setNavRouting":"DEFAULT"` )
                                      msg = lv_left ).

    " and it stays off: a plain event of that app names no mode
    DATA(lv_next) = lo_tab->request(
        |\{"value":\{"S_FRONT":\{"ID":"{ id_of( lv_left ) }","EVENT":"NOP"\}\}\}| ).
    cl_abap_unit_assert=>assert_false( act = xsdbool( lv_next CS `setNavRouting` )
                                       msg = lv_next ).

  ENDMETHOD.

  METHOD test_draft_model_controls.

    DATA(lv_id) = id_of( NEW /z2ui5/cl_ui5_headless( )->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = NEW ltcl_app_controls( ) ) ).

    " the response escapes a raw control character at its one door
    " (z2ui5_cl_ui5_handler); the model read off the draft goes past that
    " door and is "the view model, as JSON" all the same
    DATA(lv_model) = /z2ui5/cl_ui5_headless=>draft_read( lv_id )-model.
    DATA(lv_ctrl) = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( CONV xstring( `0C` ) ).

    cl_abap_unit_assert=>assert_true( act = xsdbool( lv_model CS `a\u000Cb` )
                                      msg = lv_model ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_model CA lv_ctrl ) ).

  ENDMETHOD.

ENDCLASS.
