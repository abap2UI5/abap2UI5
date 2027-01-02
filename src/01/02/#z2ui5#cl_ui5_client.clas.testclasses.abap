" ---------------------------------------------------------------------------
" The API contract of z2ui5_if_client as an app sees it: what each method
" answers, what it queues, what it refuses. Where a case here also proves
" the model underneath (a binding path, a cell, an omit_initial filter
" across the draft), the systematic coverage is in the structured suites of
" z2ui5_cl_ui5_srv_bind (ltcl_01_path, ltcl_02_cell, ltcl_03_options) and
" z2ui5_cl_ui5_srv_model (ltcl_01_dissolve to ltcl_05_draft); this file
" keeps the call through the client as the app writes it.
" ---------------------------------------------------------------------------
CLASS ltcl_test_app DEFINITION FINAL.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    DATA mv_name TYPE string ##NEEDED.

    TYPES:
      BEGIN OF ty_s_emp,
        name TYPE string,
        job  TYPE string,
      END OF ty_s_emp.
    TYPES temp1_f9908b1ee3 TYPE STANDARD TABLE OF ty_s_emp WITH DEFAULT KEY.
DATA mt_emp TYPE temp1_f9908b1ee3 ##NEEDED.
    " a table typed at runtime - the attribute _bind( ) takes as a reference
    DATA mr_tab TYPE REF TO data ##NEEDED.
ENDCLASS.

CLASS ltcl_test_app IMPLEMENTATION.
  METHOD /z2ui5/if_app~main.
  ENDMETHOD.
ENDCLASS.


CLASS ltcl_test_client DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION LONG.

  PRIVATE SECTION.
    DATA mo_client TYPE REF TO /z2ui5/cl_ui5_client.
    DATA mo_action TYPE REF TO /z2ui5/cl_ui5_action.
    " typed handle on the app instance - _bind( ) resolves its argument as an
    " ATTRIBUTE of the running app, so a local variable cannot stand in
    DATA mo_test_app TYPE REF TO ltcl_test_app.

    METHODS setup.

    "! The collected view-lifecycle calls, joined as slot|method|xml[|options].
    "! They are asserted as a SEQUENCE: the order they leave in, and which of
    "! them survive a second call for the same slot, is the whole contract.
    METHODS system_actions
      RETURNING
        VALUE(result) TYPE string
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    METHODS test_instantiation        FOR TESTING RAISING cx_static_check.
    METHODS test_view_display         FOR TESTING RAISING cx_static_check.
    METHODS test_view_destroy         FOR TESTING RAISING cx_static_check.
    METHODS test_popup_display        FOR TESTING RAISING cx_static_check.
    METHODS test_popup_destroy        FOR TESTING RAISING cx_static_check.
    METHODS test_popover_display      FOR TESTING RAISING cx_static_check.
    METHODS test_popover_destroy      FOR TESTING RAISING cx_static_check.
    METHODS test_nest_view_display    FOR TESTING RAISING cx_static_check.
    METHODS test_nest_view_destroy    FOR TESTING RAISING cx_static_check.
    METHODS test_nest2_view_display   FOR TESTING RAISING cx_static_check.
    METHODS test_nest2_view_destroy   FOR TESTING RAISING cx_static_check.
    METHODS test_message_box_display  FOR TESTING RAISING cx_static_check.
    METHODS test_message_box_dependent FOR TESTING RAISING cx_static_check.
    METHODS test_message_box_type     FOR TESTING RAISING cx_static_check.
    METHODS test_message_box_data     FOR TESTING RAISING cx_static_check.
    METHODS test_message_box_no_data  FOR TESTING RAISING cx_static_check.
    METHODS test_message_box_messages FOR TESTING RAISING cx_static_check.
    METHODS test_message_toast        FOR TESTING RAISING cx_static_check.
    METHODS test_hash_routing         FOR TESTING RAISING cx_static_check.
    METHODS test_hash_routing_lower   FOR TESTING RAISING cx_static_check.
    METHODS test_hash_routing_default FOR TESTING RAISING cx_static_check.
    METHODS test_hash_attach_changed  FOR TESTING RAISING cx_static_check.
    METHODS test_hash_replace         FOR TESTING RAISING cx_static_check.
    METHODS test_hash_set             FOR TESTING RAISING cx_static_check.
    METHODS test_app_state_get_href   FOR TESTING RAISING cx_static_check.
    METHODS test_app_state_href_flp   FOR TESTING RAISING cx_static_check.
    METHODS test_follow_up_action     FOR TESTING RAISING cx_static_check.
    METHODS test_follow_up_action_ev  FOR TESTING RAISING cx_static_check.
    METHODS test_follow_up_action_wired FOR TESTING RAISING cx_static_check.
    METHODS test_follow_up_action_nav FOR TESTING RAISING cx_static_check.
    METHODS test_follow_up_action_ctrl FOR TESTING RAISING cx_static_check.
    METHODS test_ctrl_global_opt      FOR TESTING RAISING cx_static_check.
    METHODS test_check_on_init        FOR TESTING RAISING cx_static_check.
    METHODS test_check_on_init_done   FOR TESTING RAISING cx_static_check.
    METHODS test_check_on_event       FOR TESTING RAISING cx_static_check.
    METHODS test_check_on_event_empty FOR TESTING RAISING cx_static_check.
    METHODS test_check_on_navigated   FOR TESTING RAISING cx_static_check.
    METHODS test_nav_app_call         FOR TESTING RAISING cx_static_check.
    METHODS test_nav_app_call_id_stable FOR TESTING RAISING cx_static_check.
    METHODS test_nav_app_leave_event  FOR TESTING RAISING cx_static_check.
    METHODS test_nav_app_leave_r_data FOR TESTING RAISING cx_static_check.
    METHODS test_nav_leave_r_data_empty FOR TESTING RAISING cx_static_check.
    METHODS test_nav_leave_r_data_not_sup FOR TESTING RAISING cx_static_check.
    METHODS test_nav_leave_r_data_unbound FOR TESTING RAISING cx_static_check.
    METHODS test_check_app_prev_stack FOR TESTING RAISING cx_static_check.
    METHODS test_get_app_own_id FOR TESTING RAISING cx_static_check.
    METHODS test_get_event            FOR TESTING RAISING cx_static_check.
    METHODS test_get_event_arg        FOR TESTING RAISING cx_static_check.
    METHODS test_app_state_set_active FOR TESTING RAISING cx_static_check.
    " the follow_up_action form: abap_false in t_arg switches it OFF
    METHODS test_app_state_follow_up  FOR TESTING RAISING cx_static_check.
    METHODS test_omit_initial_paths   FOR TESTING RAISING cx_static_check.
    METHODS test_omit_initial_keeps_rows FOR TESTING RAISING cx_static_check.
    METHODS test_omit_initial_decimals FOR TESTING RAISING cx_static_check.
    METHODS test_omit_initial_stamps FOR TESTING RAISING cx_static_check.
    METHODS test_omit_filters_serial  FOR TESTING RAISING cx_static_check.
    METHODS test_omit_initial_db_save FOR TESTING RAISING cx_static_check.
    " what _bind( ) WIRES, as opposed to what the filter classes do
    METHODS test_omit_paths_wired     FOR TESTING RAISING cx_static_check.
    METHODS test_bind_tab_cell        FOR TESTING RAISING cx_static_check.
    METHODS test_bind_tab_cell_assign FOR TESTING RAISING cx_static_check.
    " _bind( ) takes a data reference
    METHODS test_bind_dref_to_attribute FOR TESTING RAISING cx_static_check.
    METHODS test_bind_dref_attribute  FOR TESTING RAISING cx_static_check.
    METHODS test_bind_dref_tab_cell   FOR TESTING RAISING cx_static_check.
    METHODS test_bind_dref_initial    FOR TESTING RAISING cx_static_check.
    METHODS test_event_arg_shorthand  FOR TESTING RAISING cx_static_check.
    METHODS test_event_arg_appends    FOR TESTING RAISING cx_static_check.
    METHODS test_event_arg_empty      FOR TESTING RAISING cx_static_check.
    METHODS test_bind_path_alias      FOR TESTING RAISING cx_static_check.
    METHODS test_get_comp_params_memo FOR TESTING RAISING cx_static_check.
    " get_start_param( ): the URL query first, then the launchpad's
    " startupParameters, then the query of the launchpad intent in the hash
    METHODS test_start_param_order    FOR TESTING RAISING cx_static_check.
    METHODS test_start_param_sources  FOR TESTING RAISING cx_static_check.
    " a parameter name with a slash - a namespaced field
    METHODS test_start_param_slash    FOR TESTING RAISING cx_static_check.
    METHODS test_get_nav_flags_live   FOR TESTING RAISING cx_static_check.
    METHODS test_check_nav_pending    FOR TESTING RAISING cx_static_check.
    " a platform without a stateful session: the switch-on does nothing
    METHODS test_stateful_unavailable FOR TESTING RAISING cx_static_check.
ENDCLASS.

CLASS /z2ui5/cl_ui5_client DEFINITION LOCAL FRIENDS ltcl_test_client.

CLASS ltcl_test_client IMPLEMENTATION.

  METHOD system_actions.

    DATA ls_action LIKE LINE OF mo_action->ms_next-t_action_front.
    LOOP AT mo_action->ms_next-t_action_front INTO ls_action.
      IF result IS NOT INITIAL.
        result = |{ result }\||.
      ENDIF.
      result = result && |{ ls_action-slot }\|{ ls_action-method }\|{ ls_action-xml }|.
      IF ls_action-options IS BOUND AND ls_action-options->is_empty( ) = abap_false.
        result = result && |\|{ ls_action-options->stringify( ) }|.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD setup.

    DATA lo_http TYPE REF TO /z2ui5/cl_ui5_handler.
    CREATE OBJECT lo_http EXPORTING VAL = ``.
    CREATE OBJECT mo_action EXPORTING VAL = lo_http.
    CREATE OBJECT mo_test_app.
    mo_action->mo_app->mo_app = mo_test_app.
    mo_action->mo_app->mv_check_initialized = abap_false.
    CREATE OBJECT mo_client EXPORTING ACTION = mo_action.

  ENDMETHOD.

  METHOD test_stateful_unavailable.

    " ABAP Cloud, as the HTTP handler reports it
    mo_action->mo_handler->mv_session_stateless_only = abap_true.

    mo_client->/z2ui5/if_client~set_session_stateful( abap_true ).

    " the container's flag stays down: with it up the roundtrip saves no
    " draft (z2ui5_cl_ui5_handler=>main_end_save), and on a platform
    " without a stateful session the next event of the app found none -
    " "session expired" on the second roundtrip
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = mo_action->mo_app->mv_check_sticky ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = mo_action->ms_next-s_stateful-switched ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = mo_action->ms_next-s_stateful-active ).

    " a switch-off is what it is anywhere else
    mo_client->/z2ui5/if_client~set_session_stateful( abap_false ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = mo_action->mo_app->mv_check_sticky ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = mo_action->ms_next-s_stateful-switched ).

    " ... and where the platform has one, the switch-on goes through
    mo_action->mo_handler->mv_session_stateless_only = abap_false.

    mo_client->/z2ui5/if_client~set_session_stateful( abap_true ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = mo_action->mo_app->mv_check_sticky ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = mo_action->ms_next-s_stateful-switched ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = mo_action->ms_next-s_stateful-active ).

  ENDMETHOD.

  METHOD test_instantiation.

    cl_abap_unit_assert=>assert_bound( mo_client ).
    cl_abap_unit_assert=>assert_bound( mo_client->mo_action ).
    cl_abap_unit_assert=>assert_bound( mo_client->mo_srv_bind ).
    cl_abap_unit_assert=>assert_bound( mo_client->mo_srv_event ).

  ENDMETHOD.

  METHOD test_view_display.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->view_display( `<View></View>` ).

    cl_abap_unit_assert=>assert_equals(
        exp = `MAIN|display|<View></View>`
        act = system_actions( ) ).

  ENDMETHOD.

  METHOD test_view_destroy.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->view_destroy( ).

    cl_abap_unit_assert=>assert_equals( exp = `MAIN|destroy|`
                                        act = system_actions( ) ).

  ENDMETHOD.

  METHOD test_popup_display.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->popup_display( `<Dialog/>` ).

    cl_abap_unit_assert=>assert_equals(
        exp = `POPUP|display|<Dialog/>`
        act = system_actions( ) ).

  ENDMETHOD.

  METHOD test_popup_destroy.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->popup_destroy( ).

    cl_abap_unit_assert=>assert_equals(
        exp = `POPUP|destroy|`
        act = system_actions( ) ).

  ENDMETHOD.

  METHOD test_popover_display.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->popover_display( xml   = `<Popover/>`
                                by_id = `btn1` ).

    cl_abap_unit_assert=>assert_equals(
        exp = `POPOVER|display|<Popover/>|{"openById":"btn1"}`
        act = system_actions( ) ).

  ENDMETHOD.

  METHOD test_popover_destroy.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->popover_display( xml   = `<Popover/>`
                                by_id = `btn1` ).
    li_client->popover_destroy( ).

    " the destroy replaces the display queued before it - the frontend
    " receives one teardown and no build at all, never a build it would have
    " to undo again
    cl_abap_unit_assert=>assert_equals(
        exp = `POPOVER|destroy|`
        act = system_actions( ) ).

  ENDMETHOD.

  METHOD test_nest_view_display.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->nest_view_destroy( ).
    li_client->nest_view_display( val            = `<NestView/>`
                                  id             = `nest1`
                                  method_insert  = `addMidColumnPage`
                                  method_destroy = `removeMidColumnPage` ).

    " display after destroy: the display replaces it - the frontend tears
    " the slot down implicitly, so ONE display action is the whole sequence
    cl_abap_unit_assert=>assert_equals(
        exp = |NEST\|display\|<NestView/>\|| &&
              |\{"id":"nest1","methodDestroy":"removeMidColumnPage","methodInsert":"addMidColumnPage"\}|
        act = system_actions( ) ).

  ENDMETHOD.

  METHOD test_nest_view_destroy.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->nest_view_display( val           = `<NestView/>`
                                  id            = `nest1`
                                  method_insert = `addMidColumnPage` ).
    li_client->nest_view_destroy( ).

    cl_abap_unit_assert=>assert_equals( exp = `NEST|destroy|`
                                        act = system_actions( ) ).

  ENDMETHOD.

  METHOD test_nest2_view_display.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->nest2_view_display( val           = `<Nest2View/>`
                                   id            = `nest2`
                                   method_insert = `addEndColumnPage` ).

    cl_abap_unit_assert=>assert_equals(
        exp = |NEST2\|display\|<Nest2View/>\|\{"id":"nest2","methodInsert":"addEndColumnPage"\}|
        act = system_actions( ) ).

  ENDMETHOD.

  METHOD test_nest2_view_destroy.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->nest2_view_destroy( ).

    cl_abap_unit_assert=>assert_equals( exp = `NEST2|destroy|`
                                        act = system_actions( ) ).

  ENDMETHOD.

  METHOD test_message_box_display.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    FIELD-SYMBOLS <temp1> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp2 LIKE sy-tabix.

    li_client ?= mo_client.
    li_client->message_box_display( `Hello World` ).

    temp2 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp1>.
    sy-tabix = temp2.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["MESSAGE_BOX","information","Hello World"]`
        act = <temp1>-o_json->stringify( ) ).

  ENDMETHOD.

  METHOD test_message_box_type.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    FIELD-SYMBOLS <temp3> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp4 LIKE sy-tabix.

    li_client ?= mo_client.
    li_client->message_box_display( text = `Error occurred`
                                    type = `error` ).

    temp4 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp3>.
    sy-tabix = temp4.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["MESSAGE_BOX","error","Error occurred"]`
        act = <temp3>-o_json->stringify( ) ).

  ENDMETHOD.

  METHOD test_message_box_data.

    " a business table carries no messages at all - it must not reach the
    " box as one blank line per row. The whole point of the API is that an app
    " hands over what it has without pre-formatting it
    TYPES:
      BEGIN OF ty_s_row,
        carrid TYPE string,
      END OF ty_s_row.
    TYPES temp2 TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.
DATA lt_row TYPE temp2.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp5 LIKE lt_row.
    DATA temp6 LIKE LINE OF temp5.
    FIELD-SYMBOLS <temp7> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp8 LIKE sy-tabix.

    li_client ?= mo_client.
    CLEAR temp5.
    temp6-carrid = `LH`.
    INSERT temp6 INTO TABLE temp5.
    lt_row = temp5.

    li_client->message_box_display( lt_row ).

    temp8 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp7>.
    sy-tabix = temp8.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = |["MESSAGE_BOX","information","Table with 1 entry",| &&
              |\{"details":"<ol><li><ul><li><strong>CARRID</strong>: LH</li></ul></li></ol>"\}]|
        act = <temp7>-o_json->stringify( ) ).

  ENDMETHOD.

  METHOD test_message_box_no_data.

    " ...and an empty one still queues nothing: an app that shows the result
    " of a call it just made must not get a popup when there was no result
    TYPES:
      BEGIN OF ty_s_row,
        carrid TYPE string,
      END OF ty_s_row.
    TYPES temp3 TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.
DATA lt_row TYPE temp3.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.

    li_client->message_box_display( lt_row ).

    cl_abap_unit_assert=>assert_initial( mo_action->ms_next-s_action-t_custom ).

  ENDMETHOD.

  METHOD test_message_box_messages.

    " a message table: one box for all of them, its type and title taken
    " from the most severe message, every text a bullet of the details -
    " escaped, so a field name in angle brackets and a quote survive as text
    TYPES:
      BEGIN OF ty_s_msg,
        type    TYPE string,
        message TYPE string,
      END OF ty_s_msg.
    TYPES temp4 TYPE STANDARD TABLE OF ty_s_msg WITH DEFAULT KEY.
DATA lt_msg TYPE temp4.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp9 LIKE lt_msg.
    DATA temp10 LIKE LINE OF temp9.
    FIELD-SYMBOLS <temp11> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp12 LIKE sy-tabix.
    FIELD-SYMBOLS <temp13> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp14 LIKE sy-tabix.

    li_client ?= mo_client.
    " the warning first: the error behind it still makes it an error box
    CLEAR temp9.
    temp10-type = `W`.
    temp10-message = `Plant "1000" & more`.
    INSERT temp10 INTO TABLE temp9.
    temp10-type = `E`.
    temp10-message = `Enter a value for <MATNR>`.
    INSERT temp10 INTO TABLE temp9.
    lt_msg = temp9.

    li_client->message_box_display( lt_msg ).

    temp12 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp11>.
    sy-tabix = temp12.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = |["MESSAGE_BOX","error","2 Messages found:",| &&
              |\{"details":"<ul><li>Plant &quot;1000&quot; &amp; more</li>| &&
              |<li>Enter a value for &lt;MATNR&gt;</li></ul>","title":"Error"\}]|
        act = <temp11>-o_json->stringify( ) ).

    " one message is the text itself, and a title the app passes wins
    CLEAR mo_action->ms_next-s_action-t_custom.
    DELETE lt_msg INDEX 2.
    li_client->message_box_display( text  = lt_msg
                                    title = `Check` ).

    temp14 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp13>.
    sy-tabix = temp14.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["MESSAGE_BOX","warning","Plant \"1000\" & more",{"title":"Check"}]`
        act = <temp13>-o_json->stringify( ) ).

  ENDMETHOD.

  METHOD test_message_box_dependent.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp15 TYPE string_table.
    FIELD-SYMBOLS <temp17> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp18 LIKE sy-tabix.

    li_client ?= mo_client.
    " dependentOn and contentWidth are sap.m.MessageBox options, so they are
    " set on the control: the option object of the global call, which is the
    " same object the method below builds for what an ABAP app decides. The
    " object is PARSED on its way to the wire, so its keys arrive sorted -
    " the order an app writes them in carries nothing
    CLEAR temp15.
    INSERT `MESSAGE_BOX` INTO TABLE temp15.
    INSERT `confirm` INTO TABLE temp15.
    INSERT `The quantity exceeds the plan.` INTO TABLE temp15.
    INSERT `{"dependentOn":"myPage","contentWidth":"20rem"}` INTO TABLE temp15.
    li_client->follow_up_action(
        val   = /z2ui5/if_client=>cs_event-control_global
        t_arg = temp15 ).

    temp18 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp17>.
    sy-tabix = temp18.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = |["CONTROL_GLOBAL","MESSAGE_BOX","confirm","The quantity exceeds the plan.",| &&
              |\{"contentWidth":"20rem","dependentOn":"myPage"\}]|
        act = <temp17>-o_json->stringify( ) ).

  ENDMETHOD.

  METHOD test_message_toast.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    FIELD-SYMBOLS <temp19> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp20 LIKE sy-tabix.

    li_client ?= mo_client.
    li_client->message_toast_display( `Saved` ).

    temp20 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp19>.
    sy-tabix = temp20.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["MESSAGE_TOAST","show","Saved"]`
        act = <temp19>-o_json->stringify( ) ).

  ENDMETHOD.

  METHOD test_hash_routing.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp21 TYPE string_table.
    li_client ?= mo_client.

    " hash_routing configures the app rather than calling the frontend: it
    " is remembered on the app ( so a later response of this app, and an app
    " that inherits from it, carry it again ) and queues no action of its own
    CLEAR temp21.
    INSERT /z2ui5/if_client=>cs_nav_mode-fresh INTO TABLE temp21.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-hash_routing
                                 t_arg = temp21 ).

    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-fresh
                                        act = mo_action->ms_next-s_nav-set_nav_routing ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-fresh
                                        act = mo_action->mo_app->mv_nav_mode ).
    cl_abap_unit_assert=>assert_initial( mo_action->ms_next-s_action-t_custom ).

  ENDMETHOD.

  METHOD test_hash_routing_lower.

    " the mode as an app may well write it - lower case - lands upper-cased
    " on both sides, as the constants spell it
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp23 TYPE string_table.
    li_client ?= mo_client.

    " hash_routing configures the app rather than calling the frontend: it
    " is remembered on the app ( so a later response of this app, and an app
    " that inherits from it, carry it again ) and queues no action of its own
    CLEAR temp23.
    INSERT `fresh` INTO TABLE temp23.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-hash_routing
                                 t_arg = temp23 ).

    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-fresh
                                        act = mo_action->ms_next-s_nav-set_nav_routing ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-fresh
                                        act = mo_action->mo_app->mv_nav_mode ).
    cl_abap_unit_assert=>assert_initial( mo_action->ms_next-s_action-t_custom ).

  ENDMETHOD.

  METHOD test_hash_routing_default.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    li_client ?= mo_client.

    " an empty argument list means keep
    li_client->follow_up_action( /z2ui5/if_client=>cs_event-hash_routing ).

    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-keep
                                        act = mo_action->mo_app->mv_nav_mode ).

  ENDMETHOD.

  METHOD test_hash_attach_changed.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp25 TYPE string_table.
    li_client ?= mo_client.

    " registration travels as a nav option, no custom action queued
    CLEAR temp25.
    INSERT `HASH_CHANGED` INTO TABLE temp25.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-hash_attach_changed
                                 t_arg = temp25 ).

    cl_abap_unit_assert=>assert_equals( exp = `HASH_CHANGED`
                                        act = mo_action->ms_next-s_nav-set_hash_listener ).
    cl_abap_unit_assert=>assert_initial( mo_action->ms_next-s_action-t_custom ).

    " no argument unregisters - a single space, since the frontend reads an
    " EMPTY option as "no change"
    li_client->follow_up_action( /z2ui5/if_client=>cs_event-hash_attach_changed ).

    cl_abap_unit_assert=>assert_equals( exp = ` `
                                        act = mo_action->ms_next-s_nav-set_hash_listener ).

  ENDMETHOD.

  METHOD test_hash_replace.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp27 TYPE string_table.
    li_client ?= mo_client.

    " the typed method and the constant reach the same nav option
    li_client->hash_replace( `/detail/0/OneColumn` ).

    cl_abap_unit_assert=>assert_equals( exp = `/detail/0/OneColumn`
                                        act = mo_action->ms_next-s_nav-hash_replace ).

    CLEAR temp27.
    INSERT `/other` INTO TABLE temp27.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-hash_replace
                                 t_arg = temp27 ).

    cl_abap_unit_assert=>assert_equals( exp = `/other`
                                        act = mo_action->ms_next-s_nav-hash_replace ).
    cl_abap_unit_assert=>assert_initial( mo_action->ms_next-s_action-t_custom ).

  ENDMETHOD.

  METHOD test_hash_set.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    li_client ?= mo_client.

    " the typed method writes the field the cs_event-hash_set branch of
    " follow_up_action writes, and a second call overwrites the first
    li_client->hash_set( `/Page2` ).

    cl_abap_unit_assert=>assert_equals( exp = `/Page2`
                                        act = mo_action->ms_next-s_nav-set_push_state ).

    li_client->hash_set( `/Page3` ).

    cl_abap_unit_assert=>assert_equals( exp = `/Page3`
                                        act = mo_action->ms_next-s_nav-set_push_state ).

  ENDMETHOD.

  METHOD test_app_state_get_href.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lv_class TYPE string.
    li_client ?= mo_client.

    " standalone: no shell hash - the app hash is the KEEP route of this app
    " and draft, 'app/<CLASS>/<DRAFT>' after exactly one slash, the format
    " Router.patternFor writes and Router.startRoute restores
    lv_class = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( mo_action->mo_app->mo_app ).
    mo_action->mo_handler->ms_request-s_front-origin   = `https://host:443`.
    mo_action->mo_handler->ms_request-s_front-pathname = `/sap/bc/z2ui5`.
    mo_action->mo_handler->ms_request-s_front-search   = `?sap-client=100`.
    mo_action->mo_handler->ms_request-s_front-hash     = `#/detail/1/OneColumn`.
    mo_action->mo_app->ms_draft-id = `DRAFT1`.

    cl_abap_unit_assert=>assert_equals(
        exp = |https://host:443/sap/bc/z2ui5?sap-client=100#/app/{ lv_class }/DRAFT1|
        act = li_client->app_state_get_href( ) ).

  ENDMETHOD.

  METHOD test_app_state_href_flp.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lv_class TYPE string.
    li_client ?= mo_client.

    " inside the FLP the shell hash survives and the route hangs behind
    " '&/' - the launchpad convention the router writes its routes in, so the
    " recipient lands in this app instead of on the launchpad home page
    lv_class = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( mo_action->mo_app->mo_app ).
    mo_action->mo_handler->ms_request-s_front-origin   = `https://flp`.
    mo_action->mo_handler->ms_request-s_front-pathname = `/ui2/flp/FioriLaunchpad.html`.
    mo_action->mo_handler->ms_request-s_front-search   = ``.
    mo_action->mo_handler->ms_request-s_front-hash     = `#Z2UI5App-display?p=1&/old/route`.
    mo_action->mo_app->ms_draft-id = `DRAFT2`.

    cl_abap_unit_assert=>assert_equals(
        exp = |https://flp/ui2/flp/FioriLaunchpad.html#Z2UI5App-display?p=1&/app/{ lv_class }/DRAFT2|
        act = li_client->app_state_get_href( ) ).

    " a bare intent hash (opened from the tile, no app part yet) is ALL
    " shell and must survive - dropping it would compose FLP-URL#/state,
    " which the launchpad cannot route back into this app
    mo_action->mo_handler->ms_request-s_front-hash = `#Z2UI5App-display`.
    mo_action->mo_app->ms_draft-id = `DRAFT3`.

    cl_abap_unit_assert=>assert_equals(
        exp = |https://flp/ui2/flp/FioriLaunchpad.html#Z2UI5App-display&/app/{ lv_class }/DRAFT3|
        act = li_client->app_state_get_href( ) ).

  ENDMETHOD.

  METHOD test_follow_up_action.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp29 TYPE string_table.

    li_client ?= mo_client.
    CLEAR temp29.
    INSERT `MESSAGE_TOAST` INTO TABLE temp29.
    INSERT `show` INTO TABLE temp29.
    INSERT `test` INTO TABLE temp29.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-control_global
                                 t_arg = temp29 ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_action->ms_next-s_action-t_custom ) ).

  ENDMETHOD.

  METHOD test_follow_up_action_ev.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp31 TYPE string_table.
    FIELD-SYMBOLS <temp33> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp34 LIKE sy-tabix.
    FIELD-SYMBOLS <temp35> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp36 LIKE sy-tabix.
    li_client ?= mo_client.

    CLEAR temp31.
    INSERT `My Title` INTO TABLE temp31.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-set_title
                                 t_arg = temp31 ).
    li_client->follow_up_action( /z2ui5/if_client=>cs_event-location_reload ).

    " framework events travel as pure data - a JSON array serialized in ABAP
    " (get_event_client_ajson), not as an executable eF( ) JS snippet
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_action->ms_next-s_action-t_custom ) ).
    temp34 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp33>.
    sy-tabix = temp34.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `["SET_TITLE","My Title"]`
                                        act = <temp33>-o_json->stringify( ) ).
    temp36 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 2 ASSIGNING <temp35>.
    sy-tabix = temp36.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `["LOCATION_RELOAD"]`
                                        act = <temp35>-o_json->stringify( ) ).

  ENDMETHOD.

  METHOD test_follow_up_action_wired.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp37 TYPE string_table.
    DATA lv_wire TYPE string.
    DATA lv_hash TYPE string.
    DATA temp39 TYPE string_table.
    DATA temp1 TYPE REF TO /z2ui5/cl_ui5_srv_event.
    li_client ?= mo_client.

    " the wired form: a used result is the event wire, nothing is queued as
    " a roundtrip action and no navigation option is set
    CLEAR temp37.
    INSERT `My Title` INTO TABLE temp37.
    lv_wire = li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-set_title
                                                 t_arg = temp37 ).
    lv_hash = li_client->follow_up_action( /z2ui5/if_client=>cs_event-hash_routing ).

    CLEAR temp39.
    INSERT `My Title` INTO TABLE temp39.
    CREATE OBJECT temp1 TYPE /z2ui5/cl_ui5_srv_event.
    cl_abap_unit_assert=>assert_equals(
        exp = temp1->get_event_client( val   = /z2ui5/if_client=>cs_event-set_title
                                                               t_arg = temp39 )
        act = lv_wire ).
    cl_abap_unit_assert=>assert_not_initial( lv_hash ).
    cl_abap_unit_assert=>assert_initial( mo_action->ms_next-s_action-t_custom ).
    cl_abap_unit_assert=>assert_initial( mo_action->ms_next-s_nav ).

  ENDMETHOD.

  METHOD test_follow_up_action_nav.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp41 TYPE string_table.
    DATA temp43 TYPE string_table.
    FIELD-SYMBOLS <temp45> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp46 LIKE sy-tabix.
    FIELD-SYMBOLS <temp47> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp48 LIKE sy-tabix.
    li_client ?= mo_client.

    " NavContainer navigation from the BACKEND goes through control_by_id:
    " the app names the method itself and the slot is the view parameter
    CLEAR temp41.
    INSERT `myContainer` INTO TABLE temp41.
    INSERT `to` INTO TABLE temp41.
    INSERT `myPage` INTO TABLE temp41.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-control_by_id
                                 t_arg = temp41 ).
    CLEAR temp43.
    INSERT `popContainer` INTO TABLE temp43.
    INSERT `to` INTO TABLE temp43.
    INSERT `popPage` INTO TABLE temp43.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-control_by_id
                                 view  = /z2ui5/if_client=>cs_view-popup
                                 t_arg = temp43 ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_action->ms_next-s_action-t_custom ) ).
    " the empty slot, not the literal `MAIN` the sugar injected: it resolves
    " across every open view and therefore still finds a main-view container
    temp46 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp45>.
    sy-tabix = temp46.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","","to","myPage"]`
        act = <temp45>-o_json->stringify( ) ).
    temp48 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 2 ASSIGNING <temp47>.
    sy-tabix = temp48.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","popContainer","POPUP","to","popPage"]`
        act = <temp47>-o_json->stringify( ) ).

  ENDMETHOD.

  METHOD test_follow_up_action_ctrl.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp49 TYPE string_table.
    DATA temp51 TYPE string_table.
    DATA temp53 TYPE string_table.
    FIELD-SYMBOLS <temp55> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp56 LIKE sy-tabix.
    FIELD-SYMBOLS <temp57> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp58 LIKE sy-tabix.
    FIELD-SYMBOLS <temp59> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp60 LIKE sy-tabix.
    li_client ?= mo_client.

    " the whitelisted control calls are plain follow-up events - t_arg is
    " positional: control_global = object, method, params; control_by_id =
    " id, method, params (the view is the separate view parameter, default
    " cs_view-main -> empty slot; a concrete view fills the slot)
    CLEAR temp49.
    INSERT `MESSAGE_TOAST` INTO TABLE temp49.
    INSERT `show` INTO TABLE temp49.
    INSERT `Hello` INTO TABLE temp49.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-control_global
                                 t_arg = temp49 ).
    CLEAR temp51.
    INSERT `demoPanel` INTO TABLE temp51.
    INSERT `setExpanded` INTO TABLE temp51.
    INSERT `X` INTO TABLE temp51.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-control_by_id
                                 t_arg = temp51 ).
    CLEAR temp53.
    INSERT `demoPanel` INTO TABLE temp53.
    INSERT `setExpanded` INTO TABLE temp53.
    INSERT `X` INTO TABLE temp53.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-control_by_id
                                 view  = /z2ui5/if_client=>cs_view-popover
                                 t_arg = temp53 ).

    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( mo_action->ms_next-s_action-t_custom ) ).
    " the eF( ) form KEEPS its CONTROL_GLOBAL prefix - only the framework's
    " own build_global_call drops the dispatch constant from the wire
    temp56 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp55>.
    sy-tabix = temp56.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_GLOBAL","MESSAGE_TOAST","show","Hello"]`
        act = <temp55>-o_json->stringify( ) ).
    temp58 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 2 ASSIGNING <temp57>.
    sy-tabix = temp58.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","demoPanel","","setExpanded","X"]`
        act = <temp57>-o_json->stringify( ) ).
    temp60 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 3 ASSIGNING <temp59>.
    sy-tabix = temp60.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","demoPanel","POPOVER","setExpanded","X"]`
        act = <temp59>-o_json->stringify( ) ).

  ENDMETHOD.

  METHOD test_ctrl_global_opt.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp61 TYPE string_table.
    DATA temp63 TYPE string_table.
    FIELD-SYMBOLS <temp65> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp66 LIKE sy-tabix.
    FIELD-SYMBOLS <temp67> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
    DATA temp68 LIKE sy-tabix.
    li_client ?= mo_client.

    " The UI5 options of a toast and of a message box are set on the CONTROL:
    " a t_arg that starts with a brace is embedded as REAL JSON, and the
    " frontend takes an object in last position as the option object of the
    " call ( ControlCall.js, evControlCall ). That is the path for every
    " pass-through option the signatures of message_toast_display( ) /
    " message_box_display( ) do not carry - so none of them is out of reach.
    CLEAR temp61.
    INSERT `MESSAGE_TOAST` INTO TABLE temp61.
    INSERT `show` INTO TABLE temp61.
    INSERT `Saved` INTO TABLE temp61.
    INSERT `{"my":"center center","width":"20em"}` INTO TABLE temp61.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-control_global
                                 t_arg = temp61 ).
    CLEAR temp63.
    INSERT `MESSAGE_BOX` INTO TABLE temp63.
    INSERT `error` INTO TABLE temp63.
    INSERT `Not saved.` INTO TABLE temp63.
    INSERT `{"contentWidth":"30rem","icon":"WARNING"}` INTO TABLE temp63.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-control_global
                                 t_arg = temp63 ).

    " the braces are gone from the wire - the option object is a JSON object,
    " not a string that happens to look like one
    temp66 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 1 ASSIGNING <temp65>.
    sy-tabix = temp66.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_GLOBAL","MESSAGE_TOAST","show","Saved",{"my":"center center","width":"20em"}]`
        act = <temp65>-o_json->stringify( ) ).
    temp68 = sy-tabix.
    READ TABLE mo_action->ms_next-s_action-t_custom INDEX 2 ASSIGNING <temp67>.
    sy-tabix = temp68.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_GLOBAL","MESSAGE_BOX","error","Not saved.",{"contentWidth":"30rem","icon":"WARNING"}]`
        act = <temp67>-o_json->stringify( ) ).

  ENDMETHOD.

  METHOD test_check_on_init.

    mo_action->mo_app->mv_check_initialized = abap_false.

    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_client->/z2ui5/if_client~check_on_init( ) ).

  ENDMETHOD.

  METHOD test_check_on_init_done.

    mo_action->mo_app->mv_check_initialized = abap_true.

    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = mo_client->/z2ui5/if_client~check_on_init( ) ).

  ENDMETHOD.

  METHOD test_check_on_event.
    DATA li_client TYPE REF TO /z2ui5/if_client.

    mo_action->ms_actual-event = `BUTTON_PRESS`.

    li_client ?= mo_client.

    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = li_client->check_on_event( `BUTTON_PRESS` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = li_client->check_on_event( `OTHER_EVENT` ) ).

  ENDMETHOD.

  METHOD test_check_on_event_empty.
    DATA li_client TYPE REF TO /z2ui5/if_client.

    mo_action->ms_actual-event = ``.

    li_client ?= mo_client.

    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = li_client->check_on_event( ) ).

  ENDMETHOD.

  METHOD test_check_on_navigated.
    DATA li_client TYPE REF TO /z2ui5/if_client.

    mo_action->ms_actual-check_on_navigated = abap_true.

    li_client ?= mo_client.

    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = li_client->check_on_navigated( ) ).

  ENDMETHOD.

  METHOD test_nav_app_call.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lv_id TYPE string.
    DATA temp69 TYPE REF TO ltcl_test_app.

    li_client ?= mo_client.

    CREATE OBJECT temp69 TYPE ltcl_test_app.
    lv_id = li_client->nav_app_call( temp69 ).

    cl_abap_unit_assert=>assert_not_initial( lv_id ).
    cl_abap_unit_assert=>assert_bound( mo_action->ms_next-o_app_call ).

  ENDMETHOD.

  METHOD test_nav_app_call_id_stable.

    DATA lo_new_app TYPE REF TO ltcl_test_app.
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lv_id_first TYPE string.
    DATA lv_id_second TYPE string.
    CREATE OBJECT lo_new_app.
    li_client ?= mo_client.

    lv_id_first  = li_client->nav_app_call( lo_new_app ).
    lv_id_second = li_client->nav_app_call( lo_new_app ).

    cl_abap_unit_assert=>assert_not_initial( lv_id_second ).
    cl_abap_unit_assert=>assert_equals( exp = lv_id_first
                                        act = lv_id_second ).
    cl_abap_unit_assert=>assert_equals( exp = lv_id_first
                                        act = lo_new_app->/z2ui5/if_app~id_app ).

  ENDMETHOD.

  METHOD test_nav_app_leave_event.

    DATA lo_app TYPE REF TO ltcl_test_app.
    DATA li_client TYPE REF TO /z2ui5/if_client.
    CREATE OBJECT lo_app.
    li_client ?= mo_client.

    li_client->nav_app_leave( app   = lo_app
                              event = `MY_EVENT` ).

    cl_abap_unit_assert=>assert_bound( mo_action->ms_next-o_app_leave ).
    cl_abap_unit_assert=>assert_equals( exp = `MY_EVENT`
                                        act = mo_action->ms_next-next_event ).
    " the dedicated backend event must not emit any client side JS snippet
    cl_abap_unit_assert=>assert_initial( mo_action->ms_next-s_action-t_custom ).

  ENDMETHOD.

  METHOD test_nav_app_leave_r_data.

    DATA lo_app TYPE REF TO ltcl_test_app.
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lv_data TYPE string VALUE `payload`.
    FIELD-SYMBOLS <data> TYPE data.
    CREATE OBJECT lo_app.
    li_client ?= mo_client.

    li_client->nav_app_leave( app    = lo_app
                              event  = `MY_EVENT`
                              r_data = lv_data ).

    " the value travels as a COPY (conv_copy_ref_data): the previous app
    " reads what was passed, not a reference into this app's variable
    cl_abap_unit_assert=>assert_bound( mo_action->ms_next-r_data ).
    ASSIGN mo_action->ms_next-r_data->* TO <data>.
    cl_abap_unit_assert=>assert_equals( exp = `payload`
                                        act = <data> ).
    lv_data = `changed afterwards`.
    cl_abap_unit_assert=>assert_equals( exp = `payload`
                                        act = <data> ).

  ENDMETHOD.

  METHOD test_nav_leave_r_data_empty.

    DATA lo_app TYPE REF TO ltcl_test_app.
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lv_data TYPE string.
    FIELD-SYMBOLS <data> TYPE data.
    CREATE OBJECT lo_app.
    li_client ?= mo_client.

    li_client->nav_app_leave( app    = lo_app
                              event  = `MY_EVENT`
                              r_data = lv_data ).

    " an intentionally empty return value must still reach the previous app (issue #2404)
    cl_abap_unit_assert=>assert_bound( mo_action->ms_next-r_data ).
    ASSIGN mo_action->ms_next-r_data->* TO <data>.
    cl_abap_unit_assert=>assert_initial( <data> ).

  ENDMETHOD.

  METHOD test_nav_leave_r_data_not_sup.

    DATA lo_app TYPE REF TO ltcl_test_app.
    DATA li_client TYPE REF TO /z2ui5/if_client.
    CREATE OBJECT lo_app.
    li_client ?= mo_client.

    li_client->nav_app_leave( app   = lo_app
                              event = `MY_EVENT` ).

    cl_abap_unit_assert=>assert_not_bound( mo_action->ms_next-r_data ).

  ENDMETHOD.

  METHOD test_nav_leave_r_data_unbound.

    DATA lo_app TYPE REF TO ltcl_test_app.
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lr_data TYPE REF TO data.
    CREATE OBJECT lo_app.
    li_client ?= mo_client.

    li_client->nav_app_leave( app    = lo_app
                              event  = `MY_EVENT`
                              r_data = lr_data ).

    " an unbound data reference has no value to copy and must not dump
    cl_abap_unit_assert=>assert_not_bound( mo_action->ms_next-r_data ).

  ENDMETHOD.

  METHOD test_get_app_own_id.

    " get( )-s_draft-id is this roundtrip's id, not saved yet - it names the
    " running app instead of a draft to load (it raised NO_DRAFT_ENTRY...)
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA li_app TYPE REF TO /z2ui5/if_app.
    DATA temp1 TYPE xsdboolean.
    DATA temp2 TYPE xsdboolean.

    li_client ?= mo_client.
    CREATE OBJECT li_app TYPE ltcl_test_app.
    mo_action->mo_app->mo_app = li_app.
    mo_action->mo_app->ms_draft-id = `THIS_ROUNDTRIP_ID`.

    temp1 = boolc( li_client->get_app( li_client->get( )-s_draft-id ) = li_app ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act =
        temp1 ).
    temp2 = boolc( li_client->get_app( ) = li_app ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp2 ).

  ENDMETHOD.

  METHOD test_check_app_prev_stack.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.

    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = li_client->check_app_prev_stack( ) ).

    mo_action->mo_app->ms_draft-id_prev_app_stack = `PREV_ID`.

    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = li_client->check_app_prev_stack( ) ).

  ENDMETHOD.

  METHOD test_get_event.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    mo_action->ms_actual-event = `BUTTON_PRESS`.

    li_client ?= mo_client.

    cl_abap_unit_assert=>assert_equals( exp = `BUTTON_PRESS`
                                        act = li_client->get_event( ) ).

  ENDMETHOD.


  METHOD test_event_arg_shorthand.

    " the whole contract of arg: the shorthand and the hand-written table
    " constructor produce the SAME wire, so nothing downstream - the handler,
    " get_event_arg( ), the linter rules that read these wires - can tell
    " which spelling an app used
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp70 TYPE string_table.

    li_client ?= mo_client.

    CLEAR temp70.
    INSERT `${AUTHOR}` INTO TABLE temp70.
    cl_abap_unit_assert=>assert_equals(
        exp = li_client->_event( val   = `PRESSED`
                                 t_arg = temp70 )
        act = li_client->_event( val = `PRESSED` arg = `${AUTHOR}` ) ).

  ENDMETHOD.


  METHOD test_event_arg_appends.

    " both parameters supplied: arg lands BEHIND the t_arg rows. Documented
    " composition rather than a guess between two readings - and asserted so
    " it stays that and does not silently become "arg wins"
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp72 TYPE string_table.
    DATA temp2 TYPE string_table.

    li_client ?= mo_client.

    CLEAR temp72.
    INSERT `first` INTO TABLE temp72.
    INSERT `second` INTO TABLE temp72.
    CLEAR temp2.
    INSERT `first` INTO TABLE temp2.
    cl_abap_unit_assert=>assert_equals(
        exp = li_client->_event( val   = `PRESSED`
                                 t_arg = temp72 )
        act = li_client->_event( val   = `PRESSED`
                                 t_arg = temp2
                                 arg   = `second` ) ).

  ENDMETHOD.


  METHOD test_event_arg_empty.

    " read with IS SUPPLIED, not IS NOT INITIAL: an argument passed as empty
    " on purpose is a filled slot. Were it dropped, every following position
    " would shift - the defect class this wire has produced before
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp74 TYPE string_table.

    li_client ?= mo_client.

    CLEAR temp74.
    INSERT `` INTO TABLE temp74.
    cl_abap_unit_assert=>assert_equals(
        exp = li_client->_event( val   = `PRESSED`
                                 t_arg = temp74 )
        act = li_client->_event( val = `PRESSED` arg = `` ) ).

    " arg is appended last, and the wire drops a trailing empty argument
    " (z2ui5_cl_ui5_srv_event=>get_t_arg) - passed empty and left out come
    " out the same
    cl_abap_unit_assert=>assert_equals(
        exp = li_client->_event( `PRESSED` )
        act = li_client->_event( val = `PRESSED` arg = `` ) ).

  ENDMETHOD.


  METHOD test_bind_path_alias.

    " _bind_path( ) is _bind( path = abap_true ) and nothing else
    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.

    cl_abap_unit_assert=>assert_equals(
        exp = li_client->_bind( val  = mo_test_app->mv_name
                                path = abap_true )
        act = li_client->_bind_path( mo_test_app->mv_name ) ).

    " and it really is the PATH, not the value - otherwise the assertion
    " above would also hold for two calls that both return the wrong thing
    cl_abap_unit_assert=>assert_equals(
        exp = `/MV_NAME`
        act = li_client->_bind_path( mo_test_app->mv_name ) ).

    " the braces are exactly the difference the flag makes - the value form
    " of the same attribute wraps the path, the path form hands it over bare
    cl_abap_unit_assert=>assert_equals(
        exp = `{/MV_NAME}`
        act = li_client->_bind( mo_test_app->mv_name ) ).

  ENDMETHOD.


  METHOD test_get_comp_params_memo.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA ls_get_1 TYPE /z2ui5/if_client=>ty_s_get.
    DATA temp76 TYPE /z2ui5/if_client=>ty_s_name_value-v.
    DATA temp77 TYPE /z2ui5/if_client=>ty_s_name_value.
    DATA temp78 TYPE /z2ui5/if_client=>ty_s_name_value-v.
    DATA temp79 TYPE /z2ui5/if_client=>ty_s_name_value.
    DATA ls_get_2 TYPE /z2ui5/if_client=>ty_s_get.
    li_client ?= mo_client.

    " FLP component data: one array per parameter name, first entry counts
    mo_action->mo_handler->ms_request-s_front-o_comp_data =
        /z2ui5/cl_ui5_ajs=>parse( `{"startupParameters":{"foo":["bar"],"qty":["7","8"]}}` ).

    ls_get_1 = li_client->get( ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( ls_get_1-t_comp_params ) ).
    CLEAR temp76.
    READ TABLE ls_get_1-t_comp_params INTO temp77 WITH KEY n = `foo`.
    IF sy-subrc = 0.
      temp76 = temp77-v.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `bar`
        act = temp76 ).
    CLEAR temp78.
    READ TABLE ls_get_1-t_comp_params INTO temp79 WITH KEY n = `qty`.
    IF sy-subrc = 0.
      temp78 = temp79-v.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `7`
        act = temp78 ).

    " the first call filled the memo (t_comp_params is immutable for the
    " whole roundtrip, so the node-table walk must not run again) ...
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = mo_client->mv_comp_params_set ).
    cl_abap_unit_assert=>assert_equals( exp = ls_get_1-t_comp_params
                                        act = mo_client->mt_comp_params ).

    " ... and the second call answers from it WITHOUT re-walking: with the
    " source dropped, a re-walk would come back empty - the memo must not
    CLEAR mo_action->mo_handler->ms_request-s_front-o_comp_data.
    ls_get_2 = li_client->get( ).

    cl_abap_unit_assert=>assert_equals( exp = ls_get_1-t_comp_params
                                        act = ls_get_2-t_comp_params ).

  ENDMETHOD.


  METHOD test_start_param_order.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    li_client ?= mo_client.

    " the same parameter in all three sources - the URL query answers, in
    " whatever case the name is asked or written
    mo_action->mo_handler->ms_request-s_front-search = `?sap-client=100&LGN=0001&app=menu`.
    mo_action->mo_handler->ms_request-s_front-o_comp_data =
        /z2ui5/cl_ui5_ajs=>parse( `{"startupParameters":{"lgn":["FLP1"],"App":["FLP"],"MaintenanceOrder":["4711"]}}` ).
    mo_action->mo_handler->ms_request-s_front-hash = `#EWM-display?lgn=HASH&vc=CLUSTER&/app/ZCL_X?vc=ROUTE`.

    cl_abap_unit_assert=>assert_equals( exp = `0001`
                                        act = li_client->get_start_param( `lgn` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `menu`
                                        act = li_client->get_start_param( `APP` ) ).
    " only in the startupParameters - the tile's own spelling, any case
    cl_abap_unit_assert=>assert_equals( exp = `4711`
                                        act = li_client->get_start_param( `maintenanceorder` ) ).
    " only in the launchpad intent - and the app's route behind &/ is not read
    cl_abap_unit_assert=>assert_equals( exp = `CLUSTER`
                                        act = li_client->get_start_param( `vc` ) ).
    " nowhere
    cl_abap_unit_assert=>assert_initial( li_client->get_start_param( `nothing` ) ).
    cl_abap_unit_assert=>assert_initial( li_client->get_start_param( `` ) ).

  ENDMETHOD.


  METHOD test_start_param_sources.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    li_client ?= mo_client.

    " the launchpad packs the target's parameters into sap-startup-params
    mo_action->mo_handler->ms_request-s_front-search = `?sap-startup-params=lgn%3D0002%26app%3DMENU`.
    cl_abap_unit_assert=>assert_equals( exp = `0002`
                                        act = li_client->get_start_param( `LGN` ) ).

    " an EMPTY value in the URL is no answer - the next source is asked
    mo_action->mo_handler->ms_request-s_front-search = `?lgn=`.
    mo_action->mo_handler->ms_request-s_front-o_comp_data =
        /z2ui5/cl_ui5_ajs=>parse( `{"startupParameters":{"LGN":["0003"]}}` ).
    CLEAR mo_client->mv_comp_params_set.
    cl_abap_unit_assert=>assert_equals( exp = `0003`
                                        act = li_client->get_start_param( `lgn` ) ).

    " a bare intent without &/ is all shell; an app hash (#/...) is none
    CLEAR: mo_action->mo_handler->ms_request-s_front-search,
           mo_action->mo_handler->ms_request-s_front-o_comp_data,
           mo_client->mv_comp_params_set,
           mo_client->mt_comp_params.
    mo_action->mo_handler->ms_request-s_front-hash = `#Object-action?wp=W1`.
    cl_abap_unit_assert=>assert_equals( exp = `W1`
                                        act = li_client->get_start_param( `WP` ) ).
    mo_action->mo_handler->ms_request-s_front-hash = `#/app/ZCL_X?wp=W1`.
    cl_abap_unit_assert=>assert_initial( li_client->get_start_param( `wp` ) ).

  ENDMETHOD.


  METHOD test_start_param_slash.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lo_comp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lt_param TYPE /z2ui5/if_client=>ty_t_name_value.
    DATA temp80 TYPE /z2ui5/if_client=>ty_s_name_value-v.
    DATA temp81 TYPE /z2ui5/if_client=>ty_s_name_value.
    li_client ?= mo_client.

    lo_comp = /z2ui5/cl_ui5_ajs=>parse( `{"startupParameters":{"/CWM/XCWMAT":["4711"],"vc":["CL"]}}` ).

    " the first roundtrip: the component data is part of the request
    mo_action->mo_handler->ms_request-s_front-o_comp_data = lo_comp.
    lt_param = li_client->get( )-t_comp_params.
    CLEAR temp80.
    READ TABLE lt_param INTO temp81 WITH KEY n = `/CWM/XCWMAT`.
    IF sy-subrc = 0.
      temp80 = temp81-v.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `4711`
        act = temp80 ).
    cl_abap_unit_assert=>assert_equals( exp = `4711`
                                        act = li_client->get_start_param( `/cwm/xcwmat` ) ).

  ENDMETHOD.


  METHOD test_get_nav_flags_live.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA ls_get_1 TYPE /z2ui5/if_client=>ty_s_get.
    DATA ls_get_2 TYPE /z2ui5/if_client=>ty_s_get.
    li_client ?= mo_client.

    " the memoized slice must not freeze the _s_nav flags of the same
    " structure: they answer for actions queued since the previous get( )
    ls_get_1 = li_client->get( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_get_1-_s_nav-check_call ).

    CREATE OBJECT mo_action->ms_next-o_app_call TYPE ltcl_test_app.
    ls_get_2 = li_client->get( ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = ls_get_2-_s_nav-check_call ).

  ENDMETHOD.


  METHOD test_check_nav_pending.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    li_client ?= mo_client.

    " nothing requested yet in this roundtrip
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = li_client->check_nav_pending( ) ).

    " a call counts ...
    CREATE OBJECT mo_action->ms_next-o_app_call TYPE ltcl_test_app.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = li_client->check_nav_pending( ) ).

    " ... and so does a leave on its own
    CLEAR mo_action->ms_next-o_app_call.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = li_client->check_nav_pending( ) ).
    CREATE OBJECT mo_action->ms_next-o_app_leave TYPE ltcl_test_app.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = li_client->check_nav_pending( ) ).

  ENDMETHOD.


  METHOD test_get_event_arg.
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp82 TYPE string_table.
    CLEAR temp82.
    INSERT `arg1` INTO TABLE temp82.
    INSERT `arg2` INTO TABLE temp82.
    mo_action->ms_actual-t_event_arg = temp82.

    li_client ?= mo_client.

    cl_abap_unit_assert=>assert_equals( exp = `arg1`
                                        act = li_client->get_event_arg( 1 ) ).
    cl_abap_unit_assert=>assert_equals( exp = `arg2`
                                        act = li_client->get_event_arg( 2 ) ).

  ENDMETHOD.

  METHOD test_omit_initial_paths.

    " the filter behind _bind( omit_initial_paths ): only a LISTED column is
    " dropped when initial, so an abap_false that must reach the client (itself
    " initial) survives as long as its column is not listed. That is the whole
    " reason the scoped form exists next to the blanket omit_initial.
    DATA temp84 TYPE string_table.
    DATA temp4 TYPE REF TO /z2ui5/if_ui5_ajs_filter.
    DATA li_filter LIKE temp4.
    DATA temp86 TYPE /z2ui5/if_ui5_ajs_types=>ty_node.
    DATA temp87 TYPE /z2ui5/if_ui5_ajs_types=>ty_node.
    DATA temp88 TYPE /z2ui5/if_ui5_ajs_types=>ty_node.
    DATA temp89 TYPE /z2ui5/if_ui5_ajs_types=>ty_node.
    DATA temp90 TYPE string_table.
    DATA temp92 TYPE /z2ui5/if_ui5_ajs_types=>ty_node.
    DATA temp93 TYPE /z2ui5/if_ui5_ajs_types=>ty_node.
    DATA temp94 TYPE /z2ui5/if_ui5_ajs_types=>ty_node.
    CLEAR temp84.
    INSERT `MIN` INTO TABLE temp84.
    INSERT `/ROWS/MAX/` INTO TABLE temp84.
    CREATE OBJECT temp4 TYPE lcl_initial_paths_filter EXPORTING IT_PATHS = temp84.
    li_filter = temp4.

    " listed + initial -> dropped
    CLEAR temp86.
    temp86-name = `MIN`.
    temp86-type = `num`.
    temp86-value = `0`.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_false
        act = li_filter->keep_node( temp86 ) ).
    " listed by its last path segment as well - a trailing slash must not
    " leave that segment empty and the path silently unlisted
    CLEAR temp87.
    temp87-name = `MAX`.
    temp87-type = `str`.
    temp87-value = ``.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_false
        act = li_filter->keep_node( temp87 ) ).
    " listed but filled -> kept
    CLEAR temp88.
    temp88-name = `MIN`.
    temp88-type = `num`.
    temp88-value = `5`.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = li_filter->keep_node( temp88 ) ).
    " NOT listed and initial -> kept: this is the boolean that must send false
    CLEAR temp89.
    temp89-name = `ENABLED`.
    temp89-type = `bool`.
    temp89-value = `false`.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = li_filter->keep_node( temp89 ) ).
    " a LISTED boolean is dropped when false - ajson writes abap_false as the
    " literal `false`, never empty, and an emptiness test would keep it
    " (samples-controls app 241 lists EXPANDED for exactly this) - and kept
    " when true
    CLEAR temp90.
    INSERT `EXPANDED` INTO TABLE temp90.
    CREATE OBJECT li_filter TYPE lcl_initial_paths_filter EXPORTING IT_PATHS = temp90.
    CLEAR temp92.
    temp92-name = `EXPANDED`.
    temp92-type = `bool`.
    temp92-value = `false`.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_false
        act = li_filter->keep_node( temp92 ) ).
    CLEAR temp93.
    temp93-name = `EXPANDED`.
    temp93-type = `bool`.
    temp93-value = `true`.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = li_filter->keep_node( temp93 ) ).
    " an object/array visit always passes, or the row around a dropped field would go
    CLEAR temp94.
    temp94-name = `MIN`.
    temp94-type = `object`.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = li_filter->keep_node( is_node  = temp94
                                    iv_visit = /z2ui5/if_ui5_ajs_filter=>visit_type-open ) ).

  ENDMETHOD.


  METHOD test_omit_initial_decimals.

    " the "price" column the parameter is documented for: an initial
    " p DECIMALS serializes as 0.00, which a compare against `0` would keep
    TYPES:
      BEGIN OF ty_s_row,
        name   TYPE string,
        price  TYPE p LENGTH 9 DECIMALS 2,
        weight TYPE f,
        count  TYPE i,
        " abap_false is initial too - ajson writes it as `false`, which an
        " emptiness test would keep
        flag   TYPE abap_bool,
      END OF ty_s_row.

    DATA temp95 TYPE ty_s_row.
    DATA ls_row LIKE temp95.
    DATA temp96 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_ajson LIKE temp96.
    DATA temp97 TYPE REF TO lcl_empty_filter_keep_rows.
    DATA temp98 TYPE REF TO lcl_empty_filter_keep_rows.
    CLEAR temp95.
    temp95-name = `A`.
    ls_row = temp95.

    temp96 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_ajson = temp96.
    lo_ajson->set( iv_ignore_empty = abap_false
                   iv_path         = `/row`
                   iv_val          = ls_row ).

    CREATE OBJECT temp97 TYPE lcl_empty_filter_keep_rows.
    cl_abap_unit_assert=>assert_equals(
        exp = `{"row":{"name":"A"}}`
        act = lo_ajson->filter( temp97 )->stringify( ) ).

    " a non-zero value in the same spelling survives
    ls_row-price = '0.01'.
    lo_ajson = /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_ajson->set( iv_ignore_empty = abap_false
                   iv_path         = `/row`
                   iv_val          = ls_row ).

    CREATE OBJECT temp98 TYPE lcl_empty_filter_keep_rows.
    cl_abap_unit_assert=>assert_equals(
        exp = `{"row":{"name":"A","price":0.01}}`
        act = lo_ajson->filter( temp98 )->stringify( ) ).

  ENDMETHOD.

  METHOD test_omit_initial_stamps.

    " an initial time stamp is no empty text but the zero instant ajson
    " writes for it - initial all the same, so omitted; a set one stays
    TYPES:
      BEGIN OF ty_s_row,
        name TYPE string,
        ts   TYPE timestamp,
        tsl  TYPE timestampl,
      END OF ty_s_row.

    DATA temp99 TYPE ty_s_row.
    DATA ls_row LIKE temp99.
    DATA temp100 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_ajson LIKE temp100.
    DATA temp101 TYPE REF TO lcl_empty_filter_keep_rows.
    DATA temp102 TYPE REF TO lcl_empty_filter_keep_rows.
    DATA temp103 TYPE REF TO lcl_empty_filter_keep_rows.
    DATA temp104 TYPE REF TO lcl_empty_filter_keep_rows.
    CLEAR temp99.
    temp99-name = `A`.
    ls_row = temp99.

    temp100 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_ajson = temp100.
    lo_ajson->set( iv_ignore_empty = abap_false
                   iv_path         = `/row`
                   iv_val          = ls_row ).

    CREATE OBJECT temp101 TYPE lcl_empty_filter_keep_rows.
    cl_abap_unit_assert=>assert_equals(
        exp = `{"row":{"name":"A"}}`
        act = lo_ajson->filter( temp101 )->stringify( ) ).

    ls_row-ts = '20240115123000'.
    lo_ajson = /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_ajson->set( iv_ignore_empty = abap_false
                   iv_path         = `/row`
                   iv_val          = ls_row ).

    CREATE OBJECT temp102 TYPE lcl_empty_filter_keep_rows.
    cl_abap_unit_assert=>assert_equals(
        exp = `{"row":{"name":"A","ts":"2024-01-15T12:30:00Z"}}`
        act = lo_ajson->filter( temp102 )->stringify( ) ).

    " only the zero instant itself is initial: a text that merely starts
    " like it stays, and so does one too short to be an instant
    CLEAR ls_row-ts.
    ls_row-name = `0000-00-00T12:00:00Z`.
    lo_ajson = /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_ajson->set( iv_ignore_empty = abap_false
                   iv_path         = `/row`
                   iv_val          = ls_row ).
    CREATE OBJECT temp103 TYPE lcl_empty_filter_keep_rows.
    cl_abap_unit_assert=>assert_equals(
        exp = `{"row":{"name":"0000-00-00T12:00:00Z"}}`
        act = lo_ajson->filter( temp103 )->stringify( ) ).

    ls_row-name = `0000-00-00T`.
    lo_ajson = /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_ajson->set( iv_ignore_empty = abap_false
                   iv_path         = `/row`
                   iv_val          = ls_row ).
    CREATE OBJECT temp104 TYPE lcl_empty_filter_keep_rows.
    cl_abap_unit_assert=>assert_equals(
        exp = `{"row":{"name":"0000-00-00T"}}`
        act = lo_ajson->filter( temp104 )->stringify( ) ).

  ENDMETHOD.

  METHOD test_omit_initial_keeps_rows.

    " the filter behind _bind( omit_initial = abap_true ): initial FIELDS are
    " omitted, but a table ROW that is entirely initial must survive as {} -
    " the vendored empty filter dropped it, so the client array had fewer
    " entries than the backend table and every row behind the gap was
    " shifted: whole-table write-back deleted the row from backend state and
    " a __delta row index (0-based client position, applied against the FULL
    " backend table) landed the edit one row too early
    TYPES:
      BEGIN OF ty_s_row,
        title TYPE string,
        count TYPE i,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.

    DATA temp105 TYPE ty_t_row.
    DATA temp106 LIKE LINE OF temp105.
    DATA lt_tab LIKE temp105.
    DATA temp107 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_ajson LIKE temp107.
    DATA lo_act TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp5 TYPE REF TO lcl_empty_filter_keep_rows.
    DATA temp108 TYPE ty_s_row.
    DATA ls_nest LIKE temp108.
    DATA temp109 TYPE REF TO lcl_empty_filter_keep_rows.
    CLEAR temp105.
    CLEAR temp106.
    temp106-title = `first`.
    temp106-count = 1.
    INSERT temp106 INTO TABLE temp105.
    CLEAR temp106.
    INSERT temp106 INTO TABLE temp105.
    CLEAR temp106.
    temp106-title = `third`.
    temp106-count = 3.
    INSERT temp106 INTO TABLE temp105.
    lt_tab = temp105.

    temp107 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_ajson = temp107.
    lo_ajson->set( iv_ignore_empty = abap_false
                   iv_path         = `/`
                   iv_val          = lt_tab ).
    CREATE OBJECT temp5 TYPE lcl_empty_filter_keep_rows.
    lo_act = lo_ajson->filter( temp5 ).

    " THREE entries - the all-initial middle row stays as an empty object,
    " its initial fields (and only those) are omitted
    cl_abap_unit_assert=>assert_equals(
        exp = `[{"count":1,"title":"first"},{},{"count":3,"title":"third"}]`
        act = lo_act->stringify( ) ).

    " the same shape as a struct MEMBER (not an array element) keeps the old
    " empty-filter behavior: an all-initial sub-structure vanishes entirely,
    " taking the then-empty root with it - stringify of the empty tree is ``
    CLEAR temp108.
    ls_nest = temp108.
    lo_ajson = /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_ajson->set( iv_ignore_empty = abap_false
                   iv_path         = `/sub`
                   iv_val          = ls_nest ).
    CREATE OBJECT temp109 TYPE lcl_empty_filter_keep_rows.
    cl_abap_unit_assert=>assert_equals(
        exp = ``
        act = lo_ajson->filter( temp109 )->stringify( ) ).

  ENDMETHOD.


  METHOD test_omit_filters_serial.

    " every filter the framework itself hands into a binding is serialized
    " into the draft with mt_attri, so both local classes have to pass the
    " contract check that check_raise_new applies at bind time. CALL
    " TRANSFORMATION under the transpiler does not enforce
    " if_serializable_object, so this check IS what the suite can prove -
    " a real system enforces it at db_save
    DATA li_omit TYPE REF TO /z2ui5/if_ui5_ajs_filter.
    DATA li_paths TYPE REF TO /z2ui5/if_ui5_ajs_filter.
    DATA temp110 TYPE string_table.

    CREATE OBJECT li_omit TYPE lcl_empty_filter_keep_rows.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act =
        /z2ui5/cl_ui5_util_context=>rtti_check_serializable( li_omit ) ).

    CLEAR temp110.
    INSERT `MIN` INTO TABLE temp110.
    CREATE OBJECT li_paths TYPE lcl_initial_paths_filter EXPORTING IT_PATHS = temp110.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act =
        /z2ui5/cl_ui5_util_context=>rtti_check_serializable( li_paths ) ).

  ENDMETHOD.


  METHOD test_omit_paths_wired.

    " the two filter classes are covered directly; what nothing covered is
    " the WIRING in _bind( ) - which of them a given parameter combination
    " installs on the attribute. Asserted through the stored filter's
    " behaviour rather than its class, so the test says what the binding
    " does and not how it is built
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp112 TYPE string_table.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    FIELD-SYMBOLS <temp114> TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA li_stored LIKE lr_attri->custom_filter.
    DATA temp115 TYPE /z2ui5/if_ui5_ajs_types=>ty_node.
    DATA temp116 TYPE /z2ui5/if_ui5_ajs_types=>ty_node.
    li_client ?= mo_client.

    CLEAR temp112.
    INSERT `MIN` INTO TABLE temp112.
    li_client->_bind( val                = mo_test_app->mv_name
                      omit_initial_paths = temp112 ).

    " the reference first, then the component: the v702 downport does not
    " lower `REF #( tab[ ] )->comp` as one expression
    READ TABLE mo_action->mo_app->mt_attri->* WITH KEY name = `MV_NAME` ASSIGNING <temp114>.
IF sy-subrc <> 0.
  ASSERT 1 = 0.
ENDIF.
GET REFERENCE OF <temp114> INTO lr_attri.
    li_stored = lr_attri->custom_filter.
    cl_abap_unit_assert=>assert_bound( li_stored ).

    " the SCOPED omit: a listed name that is initial goes...
    CLEAR temp115.
    temp115-name = `MIN`.
    temp115-type = `num`.
    temp115-value = `0`.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_false
        act = li_stored->keep_node( temp115 ) ).
    " ...and an UNLISTED one that is initial stays, which is the whole
    " difference to the blanket omit_initial
    CLEAR temp116.
    temp116-name = `ENABLED`.
    temp116-type = `bool`.
    temp116-value = `false`.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = li_stored->keep_node( temp116 ) ).

  ENDMETHOD.

  METHOD test_omit_initial_db_save.

    " _bind( omit_initial ) -> db_save -> db_load: the filter object rides
    " on mt_attri into the draft (main_attri_db_save_srtti clears only DATA
    " references), so the cycle only survives with serializable filter
    " classes. Under the transpiler the serializer does not enforce that -
    " what this proves everywhere is that the cycle keeps the app state and
    " the binding metadata intact with the filter in place
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lo_app TYPE REF TO ltcl_test_app.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lo_cont_db TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lo_app_db TYPE REF TO ltcl_test_app.
    DATA lv_id TYPE string.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    FIELD-SYMBOLS <temp117> TYPE /z2ui5/if_ui5_types=>ty_s_attri.

    li_client ?= mo_client.
    lo_cont = mo_action->mo_app.
    lo_app ?= lo_cont->mo_app.
    lo_app->mv_name = `kept across the draft`.

    li_client->_bind( val          = lo_app->mv_name
                      omit_initial = abap_true ).

    " an id of this run: a fixed one is a row of whoever ran the test
    " first, and the store refuses everybody else's save of it
    lv_id = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    lo_cont->ms_draft-id = lv_id.
    lo_cont->db_save( ).
    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).

    lo_cont_db = /z2ui5/cl_ui5_app_cont=>db_load( lv_id ).
    lo_app_db ?= lo_cont_db->mo_app.

    cl_abap_unit_assert=>assert_equals( exp = `kept across the draft`
                                        act = lo_app_db->mv_name ).

    " the binding metadata came back with the draft
    READ TABLE lo_cont_db->mt_attri->* WITH KEY name = `MV_NAME` ASSIGNING <temp117>.
    IF sy-subrc = 0.
      GET REFERENCE OF <temp117> INTO lr_attri.
    ELSE.
      CLEAR lr_attri.
    ENDIF.
    cl_abap_unit_assert=>assert_bound( lr_attri ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_attri->bind ).

  ENDMETHOD.


  METHOD test_bind_tab_cell.

    " The CELL form of _bind, exactly as an app writes it: the bound value
    " is the row COMPONENT, the table and the row number travel beside it.
    " ABAP counts rows from 1, the client path from 0.
    "
    " This is the one place the app-facing form is proved, and it is the test
    " that decides whether a downport keeps the row REFERENCE this binding
    " matches on. abaplint lowered `tab[ n ]-comp` to
    " `READ TABLE ... INTO <wa>` - a copy - until 2.120.51
    " (abaplint/abaplint#4276), and this repository patched that lowering back
    " to ASSIGNING until the pin moved. Nothing is patched now, so a failure
    " here on the transpiled suite means the downport regressed upstream, not
    " that the binding changed. The cell logic itself is covered everywhere by
    " ltcl_02_cell in z2ui5_cl_ui5_srv_bind
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp118 TYPE ltcl_test_app=>ty_s_emp.
    DATA temp119 TYPE ltcl_test_app=>ty_s_emp.
    FIELD-SYMBOLS <temp120> LIKE LINE OF mo_test_app->mt_emp.
    DATA temp121 LIKE sy-tabix.
    FIELD-SYMBOLS <temp122> LIKE LINE OF mo_test_app->mt_emp.
    DATA temp123 LIKE sy-tabix.

    li_client ?= mo_client.
    CLEAR temp118.
    temp118-name = `Michael Adams`.
    temp118-job = `Scrum Master`.
    INSERT temp118 INTO TABLE mo_test_app->mt_emp.
    CLEAR temp119.
    temp119-name = `John Miller`.
    temp119-job = `Product Owner`.
    INSERT temp119 INTO TABLE mo_test_app->mt_emp.

    temp121 = sy-tabix.
    READ TABLE mo_test_app->mt_emp INDEX 1 ASSIGNING <temp120>.
    sy-tabix = temp121.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `{/MT_EMP/0/NAME}`
        act = li_client->_bind( val       = <temp120>-name
                                tab       = mo_test_app->mt_emp
                                tab_index = 1 ) ).

    temp123 = sy-tabix.
    READ TABLE mo_test_app->mt_emp INDEX 2 ASSIGNING <temp122>.
    sy-tabix = temp123.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `{/MT_EMP/1/JOB}`
        act = li_client->_bind( val       = <temp122>-job
                                tab       = mo_test_app->mt_emp
                                tab_index = 2 ) ).

  ENDMETHOD.


  METHOD test_bind_tab_cell_assign.

    " The same cell over an ASSIGNED row - the spelling the doc block on
    " _bind recommends, and the only one that survives a downport: the
    " whole-row table expression keeps its reference through it
    " (READ TABLE ... ASSIGNING), the component-level one does not. So this
    " test runs on every target, including this pipeline
    DATA li_client TYPE REF TO /z2ui5/if_client.
    FIELD-SYMBOLS <emp> TYPE ltcl_test_app=>ty_s_emp.
    DATA temp124 TYPE ltcl_test_app=>ty_s_emp.
    DATA temp125 TYPE ltcl_test_app=>ty_s_emp.

    li_client ?= mo_client.
    CLEAR temp124.
    temp124-name = `Michael Adams`.
    temp124-job = `Scrum Master`.
    INSERT temp124 INTO TABLE mo_test_app->mt_emp.
    CLEAR temp125.
    temp125-name = `John Miller`.
    temp125-job = `Product Owner`.
    INSERT temp125 INTO TABLE mo_test_app->mt_emp.

    READ TABLE mo_test_app->mt_emp INDEX 1 ASSIGNING <emp>.
    cl_abap_unit_assert=>assert_equals(
        exp = `{/MT_EMP/0/NAME}`
        act = li_client->_bind( val       = <emp>-name
                                tab       = mo_test_app->mt_emp
                                tab_index = 1 ) ).

    READ TABLE mo_test_app->mt_emp INDEX 2 ASSIGNING <emp>.
    cl_abap_unit_assert=>assert_equals(
        exp = `{/MT_EMP/1/JOB}`
        act = li_client->_bind( val       = <emp>-job
                                tab       = mo_test_app->mt_emp
                                tab_index = 2 ) ).

  ENDMETHOD.


  METHOD test_bind_dref_to_attribute.

    " a reference TO an attribute binds the attribute, not the reference -
    " no NO DATA REFERENCES FOR BINDING ALLOWED refusal
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lr_name   TYPE REF TO data.

    li_client ?= mo_client.
    GET REFERENCE OF mo_test_app->mv_name INTO lr_name.

    cl_abap_unit_assert=>assert_equals( exp = `{/MV_NAME}`
                                        act = li_client->_bind( lr_name ) ).
    " _bind_path( ) delegates, so it takes the reference too
    cl_abap_unit_assert=>assert_equals( exp = `/MV_NAME`
                                        act = li_client->_bind_path( lr_name ) ).

  ENDMETHOD.


  METHOD test_bind_dref_attribute.

    " an attribute TYPE REF TO data - a table typed at runtime - bound
    " without an ASSIGN in the app: the same path as the
    " dereferenced form, and the same attribute row behind it
    DATA li_client TYPE REF TO /z2ui5/if_client.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA temp126 TYPE ltcl_test_app=>ty_s_emp.
    DATA lv_by_ref TYPE string.
    DATA temp3 TYPE xsdboolean.

    li_client ?= mo_client.
    CREATE DATA mo_test_app->mr_tab LIKE mo_test_app->mt_emp.
    ASSIGN mo_test_app->mr_tab->* TO <tab>.
    CLEAR temp126.
    temp126-name = `Michael Adams`.
    temp126-job = `Scrum Master`.
    INSERT temp126 INTO TABLE <tab>.

    lv_by_ref = li_client->_bind( mo_test_app->mr_tab ).
    temp3 = boolc( lv_by_ref CS `/MR_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp3 ).
    cl_abap_unit_assert=>assert_equals( exp = lv_by_ref
                                        act = li_client->_bind( <tab> ) ).

  ENDMETHOD.


  METHOD test_bind_dref_tab_cell.

    " the cell form with the TABLE passed as a reference
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lr_tab    TYPE REF TO data.
    FIELD-SYMBOLS <emp> TYPE ltcl_test_app=>ty_s_emp.
    DATA temp127 TYPE ltcl_test_app=>ty_s_emp.

    li_client ?= mo_client.
    CLEAR temp127.
    temp127-name = `Michael Adams`.
    temp127-job = `Scrum Master`.
    INSERT temp127 INTO TABLE mo_test_app->mt_emp.
    GET REFERENCE OF mo_test_app->mt_emp INTO lr_tab.

    READ TABLE mo_test_app->mt_emp INDEX 1 ASSIGNING <emp>.
    cl_abap_unit_assert=>assert_equals(
        exp = `{/MT_EMP/0/NAME}`
        act = li_client->_bind( val       = <emp>-name
                                tab       = lr_tab
                                tab_index = 1 ) ).

  ENDMETHOD.


  METHOD test_bind_dref_initial.

    " a reference that points nowhere is a BINDING_ERROR naming the cause,
    " not a dump in describe_by_data_ref
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lr_none   TYPE REF TO data.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp4 TYPE xsdboolean.

    li_client ?= mo_client.
    TRY.
        li_client->_bind( lr_none ).
        cl_abap_unit_assert=>fail( `an initial data reference must be refused` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp4 = boolc( lx->get_text( ) CS `initial` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp4 ).
    ENDTRY.

  ENDMETHOD.


  METHOD test_app_state_set_active.

    DATA li_client TYPE REF TO /z2ui5/if_client.

    li_client ?= mo_client.
    li_client->app_state_set_active( abap_true ).

    " the app state is KEEP routing: the mode goes out with this response
    " and is remembered on the app, which main_end_nav re-sends
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-keep
                                        act = mo_action->ms_next-s_nav-set_nav_routing ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-keep
                                        act = mo_action->mo_app->mv_nav_mode ).
    " and the flag that keeps the chain of an app-state app unpruned
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_action->mo_app->mv_app_state_active ).

    li_client->app_state_set_active( abap_false ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-default
                                        act = mo_action->ms_next-s_nav-set_nav_routing ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = mo_action->mo_app->mv_app_state_active ).

  ENDMETHOD.

  METHOD test_app_state_follow_up.

    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA temp128 TYPE string_table.
    DATA temp6 LIKE LINE OF temp128.
    DATA temp130 TYPE string_table.
    DATA temp7 LIKE LINE OF temp130.
    DATA temp132 TYPE string_table.

    li_client ?= mo_client.
    li_client->follow_up_action( /z2ui5/if_client=>cs_event-app_state_set_active ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-keep
                                        act = mo_action->ms_next-s_nav-set_nav_routing ).

    CLEAR temp128.
    temp6 = abap_false.
    INSERT temp6 INTO TABLE temp128.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-app_state_set_active
                                 t_arg = temp128 ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-default
                                        act = mo_action->ms_next-s_nav-set_nav_routing ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = mo_action->mo_app->mv_app_state_active ).

    CLEAR temp130.
    temp7 = abap_true.
    INSERT temp7 INTO TABLE temp130.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-app_state_set_active
                                 t_arg = temp130 ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-keep
                                        act = mo_action->ms_next-s_nav-set_nav_routing ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_action->mo_app->mv_app_state_active ).

    " the single space of the former encoding still switches it off
    CLEAR temp132.
    INSERT ` ` INTO TABLE temp132.
    li_client->follow_up_action( val   = /z2ui5/if_client=>cs_event-app_state_set_active
                                 t_arg = temp132 ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_client=>cs_nav_mode-default
                                        act = mo_action->ms_next-s_nav-set_nav_routing ).

  ENDMETHOD.

ENDCLASS.


"------------------------------------------------------------------------
" The first CONSUMER of client->get( )-t_model_skipped
"
" The five tests on z2ui5_cl_ui5_srv_model reach into the model service and
" read mt_skipped there. Nothing exercised the way OUT - app_cont's
" model_json_parse, the action that carries the list for this roundtrip, and
" get( ), which is the only thing an app ever sees. So this drives the whole
" wire with an app that reacts to the trace the way an app has to.
"------------------------------------------------------------------------
CLASS ltcl_app_price_editor DEFINITION FINAL.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_pos,
        qty TYPE i,
      END OF ty_s_pos.
    TYPES ty_t_pos TYPE STANDARD TABLE OF ty_s_pos WITH DEFAULT KEY.

    TYPES:
      BEGIN OF ty_s_product,
        name  TYPE string,
        price TYPE p LENGTH 9 DECIMALS 2,
        t_pos TYPE ty_t_pos,
      END OF ty_s_product.
    TYPES ty_t_product TYPE STANDARD TABLE OF ty_s_product WITH DEFAULT KEY.

    DATA mt_product TYPE ty_t_product.
    " a bound SCALAR of a numeric type - the shape whose refusal must land
    " in the trace instead of failing the whole roundtrip
    DATA mv_discount TYPE p LENGTH 9 DECIMALS 2.

    " what the user is told - empty exactly when the write-back was complete
    DATA mv_message TYPE string.
    " the Save handler's verdict. Before the trace existed it could only ever
    " be abap_true, over discarded input included
    DATA mv_saved   TYPE abap_bool.
    " the binding path _bind gave the view. Kept because it is NOT the
    " spelling the trace uses - see test_bind_path_is_not_name
    DATA mv_bind_path TYPE string.

  PROTECTED SECTION.
  PRIVATE SECTION.
    "! `PRICE` -> `Price`. The trace names the ABAP COMPONENT, so an app that
    "! wants to name the field to a user owns this mapping itself - there is
    "! nothing in the entry a label could be derived from.
    METHODS label_of
      IMPORTING
        field         TYPE string
      RETURNING
        VALUE(result) TYPE string.

    METHODS message_add
      IMPORTING
        val TYPE string.
ENDCLASS.

CLASS ltcl_app_price_editor IMPLEMENTATION.

  METHOD label_of.

    CASE field.
      WHEN `PRICE`.
        result = `Price`.
      WHEN `QTY`.
        result = `Quantity`.
      WHEN OTHERS.
        result = field.
    ENDCASE.

  ENDMETHOD.

  METHOD message_add.

    IF mv_message IS NOT INITIAL.
      mv_message = |{ mv_message }; |.
    ENDIF.
    mv_message = mv_message && val.

  ENDMETHOD.

  METHOD /z2ui5/if_app~main.

    FIELD-SYMBOLS <row> TYPE ty_s_product.

    DATA ls_get TYPE /z2ui5/if_client=>ty_s_get.
    DATA ls_skip LIKE LINE OF ls_get-t_model_skipped.
      DATA temp5 TYPE xsdboolean.
    ls_get = client->get( ).

    " Read UNCONDITIONALLY, before any event branch. The delta travels with
    " whatever roundtrip follows the edit, and that is not necessarily the
    " Save press - an app that only looks inside its Save branch misses the
    " refusal on every other button.
    CLEAR mv_message.
    LOOP AT ls_get-t_model_skipped INTO ls_skip.

      IF ls_skip-name = `MT_PRODUCT`.
        " the row index is an ABAP table index, so the app's own table
        " expression reaches the same row with no translation
        UNASSIGN <row>.
        READ TABLE mt_product INDEX ls_skip-row ASSIGNING <row>.
        IF <row> IS NOT ASSIGNED.
          CONTINUE.
        ENDIF.
        message_add( |{ label_of( ls_skip-field ) } of '{ <row>-name }' was not accepted| ).
        CONTINUE.
      ENDIF.

      IF ls_skip-name = `MT_PRODUCT-T_POS`.
        " a NESTED table: row is the index inside T_POS, and the entry says
        " nothing about which MT_PRODUCT row owns that T_POS - so this is the
        " best an app can do
        message_add( |{ label_of( ls_skip-field ) } in a position row was not accepted| ).
      ENDIF.

    ENDLOOP.

    IF ls_get-event = `SAVE`.
      temp5 = boolc( mv_message IS INITIAL ).
      mv_saved = temp5.
    ENDIF.

    mv_bind_path = client->_bind( mt_product ).
    client->_bind( mv_discount ).

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_test_model_skipped DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    DATA mo_app    TYPE REF TO ltcl_app_price_editor.
    DATA mo_action TYPE REF TO /z2ui5/cl_ui5_action.

    METHODS setup RAISING /z2ui5/cx_ui5_ajs_error.

    "! One roundtrip, assembled the way z2ui5_cl_ui5_action=>factory_by_frontend
    "! assembles it: apply the incoming client model, carry what it could not
    "! apply on the action, then let the app run against a client over it.
    METHODS roundtrip
      IMPORTING
        model TYPE string OPTIONAL
        event TYPE string OPTIONAL
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    METHODS test_accepted_price_silent  FOR TESTING RAISING cx_static_check.
    METHODS test_refused_price_reported FOR TESTING RAISING cx_static_check.
    METHODS test_save_no_longer_lies    FOR TESTING RAISING cx_static_check.
    METHODS test_trace_is_per_roundtrip FOR TESTING RAISING cx_static_check.
    METHODS test_nested_row_unresolved  FOR TESTING RAISING cx_static_check.
    METHODS test_bind_path_is_not_name  FOR TESTING RAISING cx_static_check.
    METHODS test_refused_scalar_reported FOR TESTING RAISING cx_static_check.
ENDCLASS.

CLASS ltcl_test_model_skipped IMPLEMENTATION.

  METHOD setup.

    DATA ls_product TYPE ltcl_app_price_editor=>ty_s_product.

    DATA lo_http TYPE REF TO /z2ui5/cl_ui5_handler.
    DATA temp134 TYPE ltcl_app_price_editor=>ty_s_pos.
    CREATE OBJECT lo_http TYPE /z2ui5/cl_ui5_handler EXPORTING VAL = ``.
    CREATE OBJECT mo_action EXPORTING VAL = lo_http.
    CREATE OBJECT mo_app.

    ls_product-name  = `Notebook`.
    ls_product-price = '1249.00'.
    CLEAR temp134.
    temp134-qty = 1.
    INSERT temp134 INTO TABLE ls_product-t_pos.
    INSERT ls_product INTO TABLE mo_app->mt_product.

    CLEAR ls_product.
    ls_product-name  = `Monitor`.
    ls_product-price = '299.00'.
    INSERT ls_product INTO TABLE mo_app->mt_product.

    mo_action->mo_app->mo_app = mo_app.

    " the init roundtrip - it is what BINDS mt_product, and nothing can be
    " written back before that happened
    roundtrip( ).

  ENDMETHOD.

  METHOD roundtrip.
    DATA lo_client TYPE REF TO /z2ui5/cl_ui5_client.

    CLEAR mo_action->ms_actual.

    IF model IS NOT INITIAL.
      mo_action->ms_actual-t_model_skipped = mo_action->mo_app->model_json_parse( /z2ui5/cl_ui5_ajs=>parse( model ) ).
    ENDIF.
    mo_action->ms_actual-event = event.

    CREATE OBJECT lo_client TYPE /z2ui5/cl_ui5_client EXPORTING ACTION = mo_action.
    mo_app->/z2ui5/if_app~main( lo_client ).

  ENDMETHOD.

  METHOD test_accepted_price_silent.
    DATA temp135 TYPE decfloat34.
    DATA temp8 TYPE decfloat34.
    FIELD-SYMBOLS <temp1> LIKE LINE OF mo_app->mt_product.
    DATA temp2 LIKE sy-tabix.

    " the accepted case first - it is what proves the wire is alive, so the
    " refusal below is a conversion failure and not a dead binding
    roundtrip( model = `{"MT_PRODUCT":{"__delta":{"1":{"PRICE":"1250.00"}}}}`
               event = `SAVE` ).

    temp135 = '1250.00'.
    temp2 = sy-tabix.
    READ TABLE mo_app->mt_product INDEX 2 ASSIGNING <temp1>.
    sy-tabix = temp2.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp8 = <temp1>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp135
                                        act = temp8 ).
    cl_abap_unit_assert=>assert_initial( mo_app->mv_message ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_app->mv_saved ).

  ENDMETHOD.

  METHOD test_refused_scalar_reported.
    DATA lt_skipped LIKE mo_action->ms_actual-t_model_skipped.
    FIELD-SYMBOLS <temp136> LIKE LINE OF lt_skipped.
    DATA temp137 LIKE sy-tabix.
    FIELD-SYMBOLS <temp138> LIKE LINE OF lt_skipped.
    DATA temp139 LIKE sy-tabix.
    FIELD-SYMBOLS <temp140> LIKE LINE OF lt_skipped.
    DATA temp141 LIKE sy-tabix.
    DATA temp142 TYPE decfloat34.
    DATA temp9 TYPE decfloat34.

    " `1,250.00` typed into an Input bound to a packed SCALAR: the same
    " refusal a table cell gets - traced with the attribute name, row 0 and
    " the raw value, the old value kept, the roundtrip alive - no
    " JSON_PARSING_ERROR, no fatal overlay
    mo_app->mv_discount = '5.00'.
    roundtrip( model = `{"MV_DISCOUNT":"1,250.00"}`
               event = `SAVE` ).

    lt_skipped = mo_action->ms_actual-t_model_skipped.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_skipped ) ).
    temp137 = sy-tabix.
    READ TABLE lt_skipped INDEX 1 ASSIGNING <temp136>.
    sy-tabix = temp137.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MV_DISCOUNT`
                                        act = <temp136>-name ).
    temp139 = sy-tabix.
    READ TABLE lt_skipped INDEX 1 ASSIGNING <temp138>.
    sy-tabix = temp139.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = <temp138>-row ).
    temp141 = sy-tabix.
    READ TABLE lt_skipped INDEX 1 ASSIGNING <temp140>.
    sy-tabix = temp141.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `1,250.00`
                                        act = <temp140>-value ).
    temp142 = '5.00'.
    temp9 = mo_app->mv_discount.
    cl_abap_unit_assert=>assert_equals( exp = temp142
                                        act = temp9 ).

  ENDMETHOD.

  METHOD test_refused_price_reported.
    DATA temp143 TYPE decfloat34.
    DATA temp10 TYPE decfloat34.
    FIELD-SYMBOLS <temp3> LIKE LINE OF mo_app->mt_product.
    DATA temp4 LIKE sy-tabix.

    " the grouped thousands separator a locale-formatted Input sends
    roundtrip( model = `{"MT_PRODUCT":{"__delta":{"1":{"PRICE":"1,250.00"}}}}`
               event = `SAVE` ).

    " the cell is still skipped and nothing raised - the old value stands
    temp143 = '299.00'.
    temp4 = sy-tabix.
    READ TABLE mo_app->mt_product INDEX 2 ASSIGNING <temp3>.
    sy-tabix = temp4.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp10 = <temp3>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp143
                                        act = temp10 ).

    " ... and the app could say so, which is the whole point. Name, row and
    " field together were enough to reach the row and quote it back
    cl_abap_unit_assert=>assert_equals( exp = `Price of 'Monitor' was not accepted`
                                        act = mo_app->mv_message ).

  ENDMETHOD.

  METHOD test_save_no_longer_lies.
    DATA temp144 TYPE decfloat34.
    DATA temp11 TYPE decfloat34.
    FIELD-SYMBOLS <temp5> LIKE LINE OF mo_app->mt_product.
    DATA temp6 LIKE sy-tabix.
    DATA temp145 TYPE decfloat34.
    DATA temp12 TYPE decfloat34.
    FIELD-SYMBOLS <temp7> LIKE LINE OF mo_app->mt_product.
    DATA temp8 LIKE sy-tabix.

    " one bad cell, one good one, in the same delta and the same Save press
    roundtrip( model = `{"MT_PRODUCT":{"__delta":{"0":{"PRICE":"abc"},"1":{"PRICE":"350.00"}}}}`
               event = `SAVE` ).

    " the good cell landed - the skip did not take the delta down with it
    temp144 = '350.00'.
    temp6 = sy-tabix.
    READ TABLE mo_app->mt_product INDEX 2 ASSIGNING <temp5>.
    sy-tabix = temp6.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp11 = <temp5>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp144
                                        act = temp11 ).
    temp145 = '1249.00'.
    temp8 = sy-tabix.
    READ TABLE mo_app->mt_product INDEX 1 ASSIGNING <temp7>.
    sy-tabix = temp8.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp12 = <temp7>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp145
                                        act = temp12 ).

    " and Save reports failure over the discarded cell instead of success
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = mo_app->mv_saved ).
    cl_abap_unit_assert=>assert_equals( exp = `Price of 'Notebook' was not accepted`
                                        act = mo_app->mv_message ).

  ENDMETHOD.

  METHOD test_trace_is_per_roundtrip.

    roundtrip( model = `{"MT_PRODUCT":{"__delta":{"1":{"PRICE":"1,250.00"}}}}`
               event = `SAVE` ).
    cl_abap_unit_assert=>assert_equals( exp = `Price of 'Monitor' was not accepted`
                                        act = mo_app->mv_message ).

    " the NEXT roundtrip must not be told about the previous one's refusal -
    " the list describes this request and nothing else
    roundtrip( event = `SAVE` ).
    cl_abap_unit_assert=>assert_initial( mo_app->mv_message ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_app->mv_saved ).

  ENDMETHOD.

  METHOD test_nested_row_unresolved.
    FIELD-SYMBOLS <temp146> LIKE LINE OF mo_app->mt_product.
    DATA temp147 LIKE sy-tabix.
    FIELD-SYMBOLS <temp13> LIKE LINE OF <temp146>-t_pos.
    DATA temp14 LIKE sy-tabix.

    " a cell of the NESTED table. The trace names the path parent first, and
    " row is the index INSIDE t_pos - which MT_PRODUCT row owns that t_pos is
    " not in the entry, so an app cannot name the product
    roundtrip( model = `{"MT_PRODUCT":{"__delta":{"0":{"T_POS":{"__delta":{"0":{"QTY":"seven"}}}}}}}`
               event = `SAVE` ).

    temp147 = sy-tabix.
    READ TABLE mo_app->mt_product INDEX 1 ASSIGNING <temp146>.
    sy-tabix = temp147.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp14 = sy-tabix.
    READ TABLE <temp146>-t_pos INDEX 1 ASSIGNING <temp13>.
    sy-tabix = temp14.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = <temp13>-qty ).
    cl_abap_unit_assert=>assert_equals( exp = `Quantity in a position row was not accepted`
                                        act = mo_app->mv_message ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = mo_app->mv_saved ).

  ENDMETHOD.

  METHOD test_bind_path_is_not_name.
    FIELD-SYMBOLS <temp148> LIKE LINE OF mo_action->ms_actual-t_model_skipped.
    DATA temp149 LIKE sy-tabix.

    " the two spellings of the same table an app has to hold at once: _bind
    " hands the view a client PATH, the trace names the ABAP ATTRIBUTE, and
    " nothing public converts one into the other - so the app above had to
    " carry `MT_PRODUCT` as a literal
    cl_abap_unit_assert=>assert_equals( exp = `{/MT_PRODUCT}`
                                        act = mo_app->mv_bind_path ).

    roundtrip( model = `{"MT_PRODUCT":{"__delta":{"1":{"PRICE":"1,250.00"}}}}` ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_action->ms_actual-t_model_skipped ) ).
    temp149 = sy-tabix.
    READ TABLE mo_action->ms_actual-t_model_skipped INDEX 1 ASSIGNING <temp148>.
    sy-tabix = temp149.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MT_PRODUCT`
                                        act = <temp148>-name ).

  ENDMETHOD.

ENDCLASS.
