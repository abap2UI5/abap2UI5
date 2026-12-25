CLASS ltcl_test DEFINITION DEFERRED.
CLASS /z2ui5/cl_ui5_srv_event DEFINITION LOCAL FRIENDS ltcl_test.

" the TEXT form of a client action, for the specs below that pin it. The
" production shape is get_event_client_ajson( ) - the response embeds the
" array as it is - so the stringify is this helper's and not the class's
CLASS ltcl_json DEFINITION FINAL FOR TESTING.

  PUBLIC SECTION.
    CLASS-METHODS of
      IMPORTING
        io_event      TYPE REF TO /z2ui5/cl_ui5_srv_event
        val           TYPE clike
        view          TYPE clike        DEFAULT /z2ui5/if_client=>cs_view-main
        t_arg         TYPE string_table OPTIONAL
      RETURNING
        VALUE(result) TYPE string.
ENDCLASS.


CLASS ltcl_json IMPLEMENTATION.

  METHOD of.
        DATA lx_error TYPE REF TO /z2ui5/cx_ui5_ajs_error.

    TRY.
        result = io_event->get_event_client_ajson( val   = val
                                                   view  = view
                                                   t_arg = t_arg )->stringify( ).
      CATCH /z2ui5/cx_ui5_ajs_error INTO lx_error.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = lx_error.
    ENDTRY.

  ENDMETHOD.

ENDCLASS.

CLASS ltcl_test DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION LONG.

  PUBLIC SECTION.
    METHODS event             FOR TESTING.
    METHODS event_arg_literal FOR TESTING RAISING cx_static_check.
    METHODS event_client     FOR TESTING.
    METHODS event_with_args   FOR TESTING.
    METHODS event_multi_args  FOR TESTING.
    METHODS event_dollar_arg  FOR TESTING.
    METHODS event_binding_arg FOR TESTING.
    METHODS event_empty_arg   FOR TESTING.
    METHODS event_empty_middle_arg FOR TESTING.
    METHODS event_trailing_empty_arg FOR TESTING.
    METHODS event_view_param FOR TESTING.
    METHODS event_queue_last  FOR TESTING.
    METHODS event_no_busy     FOR TESTING.
    METHODS event_prevent_default FOR TESTING.
    METHODS event_prevent_default_expr FOR TESTING.
    METHODS event_client_args FOR TESTING.
    METHODS event_nav_container FOR TESTING.
    METHODS event_popup_close   FOR TESTING.
    METHODS event_quote_escaped FOR TESTING.
    METHODS event_backslash_escaped FOR TESTING.
    METHODS event_lone_cr_escaped FOR TESTING.
    METHODS event_placeholder_quoted FOR TESTING.
    METHODS event_placeholder_bounds FOR TESTING.
    " an argument whose braces do not balance is quoted, the raw forms stay
    METHODS event_unbalanced_quoted FOR TESTING.
    METHODS event_escaped_quote_raw   FOR TESTING RAISING cx_static_check.
    METHODS event_balanced_raw FOR TESTING.
    METHODS json_basic FOR TESTING.
    METHODS json_no_args FOR TESTING.
    METHODS json_nav_container FOR TESTING.
    METHODS json_view_param FOR TESTING.
    METHODS json_empty_args FOR TESTING.
    METHODS json_object_arg FOR TESTING.
    METHODS json_placeholder_stays_string FOR TESTING.
    METHODS json_escaping FOR TESTING.
    METHODS json_bind_element FOR TESTING.
    METHODS json_start_timer_no_busy FOR TESTING.
    METHODS json_start_timer_repeat FOR TESTING.
    METHODS json_stop_timer FOR TESTING.

  PROTECTED SECTION.

  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_test IMPLEMENTATION.
  METHOD event.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    CREATE OBJECT lo_event.

    cl_abap_unit_assert=>assert_equals( exp = `.eB(['POST'])`
                                        act = lo_event->get_event( `POST` ) ).

  ENDMETHOD.

  METHOD event_arg_literal.

    " a wire that carries DATA quotes every argument: a value that starts
    " with `$` or `{` is a string on it, not an expression the client would
    " evaluate - the default keeps bindings raw, as the docs promise
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp1 TYPE string_table.
    DATA temp2 TYPE /z2ui5/if_client=>ty_s_event_control.
    DATA temp3 TYPE string_table.
    DATA temp5 TYPE string_table.
    DATA temp7 TYPE string_table.
    CREATE OBJECT lo_event.

    CLEAR temp1.
    INSERT `${$controller>/}.eB(['X'])` INTO TABLE temp1.
    CLEAR temp2.
    temp2-check_arg_literal = abap_true.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['POST'], '${$controller>/}.eB([\'X\'])')`
        act = lo_event->get_event( val   = `POST`
                                   t_arg = temp1
                                   s_cnt = temp2 ) ).

    CLEAR temp3.
    INSERT `${$source>/KEY}` INTO TABLE temp3.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['POST'], ${$source>/KEY})`
        act = lo_event->get_event( val   = `POST`
                                   t_arg = temp3 ) ).

    " an event expression is raw by the names the frontend knows, as
    " written - a text in another case is data and stays quoted
    CLEAR temp5.
    INSERT `.eB(['X'])` INTO TABLE temp5.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['POST'], .eB(['X']))`
        act = lo_event->get_event( val   = `POST`
                                   t_arg = temp5 ) ).
    CLEAR temp7.
    INSERT `.eb(x)` INTO TABLE temp7.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['POST'], '.eb(x)')`
        act = lo_event->get_event( val   = `POST`
                                   t_arg = temp7 ) ).

  ENDMETHOD.

  METHOD event_client.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    CREATE OBJECT lo_event.

    cl_abap_unit_assert=>assert_equals( exp = `.eF('SET_FOCUS')`
                                        act = lo_event->get_event_client( /z2ui5/if_client=>cs_event-set_focus ) ).

  ENDMETHOD.

  METHOD event_nav_container.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp9 TYPE string_table.
    DATA temp11 TYPE string_table.
    CREATE OBJECT lo_event.

    " NavContainer navigation is an ordinary control_by_id `to` call -
    " cs_event has no NavContainer constants. Here on the XML-bound
    " wired path (follow_up_action( ) in a view attribute): the app writes
    " the method itself, and the slot is the `view` parameter
    CLEAR temp9.
    INSERT `myContainer` INTO TABLE temp9.
    INSERT `to` INTO TABLE temp9.
    INSERT `myPage` INTO TABLE temp9.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'myContainer', '', 'to', 'myPage')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          t_arg = temp9 ) ).

    CLEAR temp11.
    INSERT `nestCon` INTO TABLE temp11.
    INSERT `to` INTO TABLE temp11.
    INSERT `nestPage` INTO TABLE temp11.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'nestCon', 'NEST', 'to', 'nestPage')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          view  = /z2ui5/if_client=>cs_view-nested
                                          t_arg = temp11 ) ).

  ENDMETHOD.

  METHOD event_popup_close.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    CREATE OBJECT lo_event.

    " closing a popup IS tearing its slot down, so the two close events are
    " formatted as the same VIEW_SLOTS call the framework queues for a
    " popup_destroy( ) - one teardown path, not a second handler beside it
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_GLOBAL', 'VIEW_SLOTS', 'destroy', 'POPUP')`
        act = lo_event->get_event_client( /z2ui5/if_client=>cs_event-popup_close ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_GLOBAL', 'VIEW_SLOTS', 'destroy', 'POPOVER')`
        act = lo_event->get_event_client( /z2ui5/if_client=>cs_event-popover_close ) ).

    " the follow-up action path formats the same call as pure data
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_GLOBAL","VIEW_SLOTS","destroy","POPUP"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-popup_close ) ).

  ENDMETHOD.

  METHOD event_with_args.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_event TYPE string.
    DATA temp13 TYPE string_table.
    DATA temp1 TYPE xsdboolean.
    DATA temp2 TYPE xsdboolean.
    CREATE OBJECT lo_event.

    CLEAR temp13.
    INSERT `arg1` INTO TABLE temp13.
    lv_event = lo_event->get_event( val         = `MY_EVT`
                                          t_arg = temp13 ).


    temp1 = boolc( lv_event CS `MY_EVT` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp1 ).

    temp2 = boolc( lv_event CS `'arg1'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp2 ).

  ENDMETHOD.

  METHOD event_multi_args.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_event TYPE string.
    DATA temp15 TYPE string_table.
    DATA temp3 TYPE xsdboolean.
    DATA temp4 TYPE xsdboolean.
    DATA temp5 TYPE xsdboolean.
    CREATE OBJECT lo_event.

    CLEAR temp15.
    INSERT `a1` INTO TABLE temp15.
    INSERT `a2` INTO TABLE temp15.
    INSERT `a3` INTO TABLE temp15.
    lv_event = lo_event->get_event( val         = `EVT`
                                          t_arg = temp15 ).


    temp3 = boolc( lv_event CS `'a1'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp3 ).

    temp4 = boolc( lv_event CS `'a2'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp4 ).

    temp5 = boolc( lv_event CS `'a3'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp5 ).

  ENDMETHOD.

  METHOD event_dollar_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_event TYPE string.
    DATA temp17 TYPE string_table.
    DATA temp6 TYPE xsdboolean.
    DATA temp7 TYPE xsdboolean.
    CREATE OBJECT lo_event.

    CLEAR temp17.
    INSERT `$event` INTO TABLE temp17.
    lv_event = lo_event->get_event( val         = `EVT`
                                          t_arg = temp17 ).


    temp6 = boolc( lv_event CS `$event` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp6 ).

    temp7 = boolc( lv_event CS `'$event'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp7 ).

  ENDMETHOD.

  METHOD event_binding_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_event TYPE string.
    DATA temp19 TYPE string_table.
    DATA temp8 TYPE xsdboolean.
    DATA temp9 TYPE xsdboolean.
    CREATE OBJECT lo_event.

    CLEAR temp19.
    INSERT `{/MY_PATH}` INTO TABLE temp19.
    lv_event = lo_event->get_event( val         = `EVT`
                                          t_arg = temp19 ).


    temp8 = boolc( lv_event CS `{/MY_PATH}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp8 ).

    temp9 = boolc( lv_event CS `'{/MY_PATH}'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp9 ).

  ENDMETHOD.

  METHOD event_empty_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_event TYPE string.
    DATA temp21 TYPE string_table.
    DATA temp10 TYPE xsdboolean.
    CREATE OBJECT lo_event.

    CLEAR temp21.
    INSERT `` INTO TABLE temp21.
    INSERT `real` INTO TABLE temp21.
    lv_event = lo_event->get_event( val         = `EVT`
                                          t_arg = temp21 ).


    temp10 = boolc( lv_event CS `'real'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp10 ).

  ENDMETHOD.

  METHOD event_empty_middle_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp23 TYPE string_table.
    CREATE OBJECT lo_event.

    " for control_by_id the view is injected as the empty slot at position 2
    " (default cs_view-main), so an empty argument BETWEEN filled ones keeps
    " its position - dropping it would shift every following argument into the
    " wrong slot (a CONTROL_BY_ID action without a view lost its method name
    " this way, live find in beta samples 448/449)
    CLEAR temp23.
    INSERT `demoPanel` INTO TABLE temp23.
    INSERT `setExpanded` INTO TABLE temp23.
    INSERT `X` INTO TABLE temp23.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'demoPanel', '', 'setExpanded', 'X')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          t_arg = temp23 ) ).

  ENDMETHOD.

  METHOD event_trailing_empty_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp25 TYPE string_table.
    CREATE OBJECT lo_event.

    " trailing empties still disappear - an ABAP false boolean param
    " serializes to `` and simply ends the argument list, while the injected
    " main-view empty slot at position 2 stays
    CLEAR temp25.
    INSERT `demoPanel` INTO TABLE temp25.
    INSERT `setExpanded` INTO TABLE temp25.
    INSERT `` INTO TABLE temp25.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'demoPanel', '', 'setExpanded')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          t_arg = temp25 ) ).

  ENDMETHOD.

  METHOD event_view_param.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp27 TYPE string_table.
    DATA temp29 TYPE string_table.
    CREATE OBJECT lo_event.

    " a concrete view is injected as the (filled) slot at position 2, scoping
    " the id lookup to that view slot on the frontend
    CLEAR temp27.
    INSERT `demoPanel` INTO TABLE temp27.
    INSERT `setExpanded` INTO TABLE temp27.
    INSERT `X` INTO TABLE temp27.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'demoPanel', 'POPOVER', 'setExpanded', 'X')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          view  = /z2ui5/if_client=>cs_view-popover
                                          t_arg = temp27 ) ).

    " the default view (cs_view-main) maps to the empty slot, preserving the
    " unchanged cross-view resolveById default
    CLEAR temp29.
    INSERT `demoPanel` INTO TABLE temp29.
    INSERT `setExpanded` INTO TABLE temp29.
    INSERT `X` INTO TABLE temp29.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'demoPanel', '', 'setExpanded', 'X')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          view  = /z2ui5/if_client=>cs_view-main
                                          t_arg = temp29 ) ).

  ENDMETHOD.

  METHOD event_queue_last.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA ls_ctrl TYPE /z2ui5/if_client=>ty_s_event_control.
    DATA temp31 TYPE string_table.
    CREATE OBJECT lo_event.

    ls_ctrl-check_queue_last = abap_true.

    " the flag rides in the options object behind the name - View1.eB reads
    " it by key
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['LIVE_CHANGE',{queueLast:true}])`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   s_cnt = ls_ctrl ) ).

    " the arguments follow the array unchanged
    CLEAR temp31.
    INSERT `${$parameters>/value}` INTO TABLE temp31.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['LIVE_CHANGE',{queueLast:true}], ${$parameters>/value})`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   t_arg = temp31
                                   s_cnt = ls_ctrl ) ).

    " the prevent-default form carries the same array
    CLEAR ls_ctrl.
    ls_ctrl-check_queue_last      = abap_true.
    ls_ctrl-check_prevent_default = abap_true.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,true,['LIVE_CHANGE',{queueLast:true}])`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   s_cnt = ls_ctrl ) ).

  ENDMETHOD.

  METHOD event_no_busy.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA ls_ctrl TYPE /z2ui5/if_client=>ty_s_event_control.
    DATA temp33 TYPE string_table.
    CREATE OBJECT lo_event.

    ls_ctrl-debounce_ms = 150.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['LIVE_CHANGE',{debounceMs:150}])`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   s_cnt = ls_ctrl ) ).
    CLEAR ls_ctrl.
    ls_ctrl-check_no_busy = abap_true.

    " the flag rides in the same options object - and only the flag that is
    " set: a wire that carries only this one names no queueLast
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['LIVE_CHANGE',{noBusy:true}])`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   s_cnt = ls_ctrl ) ).

    " the pair a per-keystroke wire wants: nothing lost, nothing blinking
    ls_ctrl-check_queue_last = abap_true.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['LIVE_CHANGE',{queueLast:true,noBusy:true}])`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   s_cnt = ls_ctrl ) ).

    " the arguments still follow the array unchanged
    CLEAR temp33.
    INSERT `${$parameters>/newValue}` INTO TABLE temp33.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['LIVE_CHANGE',{queueLast:true,noBusy:true}], ${$parameters>/newValue})`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   t_arg = temp33
                                   s_cnt = ls_ctrl ) ).

    " and the prevent-default form carries the same array
    CLEAR ls_ctrl.
    ls_ctrl-check_no_busy         = abap_true.
    ls_ctrl-check_prevent_default = abap_true.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,true,['LIVE_CHANGE',{noBusy:true}])`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   s_cnt = ls_ctrl ) ).

    " a wire with neither flag is untouched - the bare array every existing
    " app is rendered with
    CLEAR ls_ctrl.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['LIVE_CHANGE'])`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   s_cnt = ls_ctrl ) ).

  ENDMETHOD.

  METHOD event_prevent_default.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA ls_ctrl TYPE /z2ui5/if_client=>ty_s_event_control.
    DATA temp35 TYPE string_table.
    CREATE OBJECT lo_event.

    ls_ctrl-check_prevent_default = abap_true.

    " the event is bound to .eBP and receives the UI5 event object, which the
    " frontend needs to cancel the control's built-in default before the
    " roundtrip - everything after it is the unchanged .eB payload
    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,true,['ITEM_PRESS'])`
        act = lo_event->get_event( val   = `ITEM_PRESS`
                                   s_cnt = ls_ctrl ) ).

    CLEAR temp35.
    INSERT `$event.oSource.sId` INTO TABLE temp35.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,true,['ITEM_PRESS'], $event.oSource.sId)`
        act = lo_event->get_event( val   = `ITEM_PRESS`
                                   t_arg = temp35
                                   s_cnt = ls_ctrl ) ).

    " both flags together stay independent
    ls_ctrl-check_queue_last = abap_true.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,true,['ITEM_PRESS',{queueLast:true}])`
        act = lo_event->get_event( val   = `ITEM_PRESS`
                                   s_cnt = ls_ctrl ) ).

    " unchanged without the flag
    CLEAR ls_ctrl.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['ITEM_PRESS'])`
        act = lo_event->get_event( val   = `ITEM_PRESS`
                                   s_cnt = ls_ctrl ) ).

  ENDMETHOD.

  METHOD event_prevent_default_expr.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA ls_ctrl TYPE /z2ui5/if_client=>ty_s_event_control.
    DATA temp37 TYPE string_table.
    CREATE OBJECT lo_event.

    ls_ctrl-prevent_default_expr = `${$parameters>/column}.getId().indexOf('COL_DATE') >= 0`.

    " the expression takes the place of the constant `true`, so the veto is
    " decided per firing - one wire protects one column and lets the rest
    " through. The payload after it is unchanged
    CLEAR temp37.
    INSERT `${$parameters>/width}` INTO TABLE temp37.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,${$parameters>/column}.getId().indexOf('COL_DATE') >= 0,['COLUMN_RESIZE'], ${$parameters>/width})`
        act = lo_event->get_event( val   = `COLUMN_RESIZE`
                                   t_arg = temp37
                                   s_cnt = ls_ctrl ) ).

    " the expression wins over the flag when both are set
    ls_ctrl-check_prevent_default = abap_true.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,${$parameters>/column}.getId().indexOf('COL_DATE') >= 0,['COLUMN_RESIZE'])`
        act = lo_event->get_event( val   = `COLUMN_RESIZE`
                                   s_cnt = ls_ctrl ) ).

    " and it combines with the queue-last flag like the plain form
    CLEAR ls_ctrl.
    ls_ctrl-prevent_default_expr = `${$parameters>/on}`.
    ls_ctrl-check_queue_last     = abap_true.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,${$parameters>/on},['COLUMN_RESIZE',{queueLast:true}])`
        act = lo_event->get_event( val   = `COLUMN_RESIZE`
                                   s_cnt = ls_ctrl ) ).

  ENDMETHOD.

  METHOD event_client_args.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_event TYPE string.
    DATA temp39 TYPE string_table.
    DATA temp11 TYPE xsdboolean.
    DATA temp12 TYPE xsdboolean.
    CREATE OBJECT lo_event.

    CLEAR temp39.
    INSERT `param1` INTO TABLE temp39.
    lv_event = lo_event->get_event_client( val         = `CLOSE`
                                                 t_arg = temp39 ).


    temp11 = boolc( lv_event CS `CLOSE` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp11 ).

    temp12 = boolc( lv_event CS `'param1'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp12 ).

  ENDMETHOD.

  METHOD event_quote_escaped.

    " an embedded ' must be escaped to \' so it cannot close the '...' wrapper
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp41 TYPE string_table.
    DATA lt_arg LIKE temp41.
    DATA lv_event TYPE string.
    DATA temp13 TYPE xsdboolean.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.
    CLEAR temp41.
    INSERT `Value changed to '{0}'` INTO TABLE temp41.
    lt_arg = temp41.

    lv_event = lo_event->get_event( val   = `EVT`
                                          t_arg = lt_arg ).

    temp13 = boolc( lv_event CS `'Value changed to \'{0}\''` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp13 ).

  ENDMETHOD.

  METHOD event_backslash_escaped.

    " a backslash must be escaped to \\ FIRST, so a value ending in '\' or
    " containing "\'" cannot break out of the '...' wrapper and inject JS.
    " Without it, arg `\',alert(1),'` would emit `'\\',alert(1),\''`,
    " closing the string early and evaluating alert(1) as an argument.
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp43 TYPE string_table.
    DATA lt_arg LIKE temp43.
    DATA lv_event TYPE string.
    DATA temp14 TYPE xsdboolean.
    DATA temp15 TYPE xsdboolean.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.
    CLEAR temp43.
    INSERT `\',alert(1),'` INTO TABLE temp43.
    lt_arg = temp43.

    lv_event = lo_event->get_event( val   = `EVT`
                                          t_arg = lt_arg ).

    " the backslash is doubled and the quotes escaped, so the whole payload
    " stays inside one string literal - no bare alert(1) leaks out
    temp14 = boolc( lv_event CS `'\\\',alert(1),\''` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp14 ).
    temp15 = boolc( lv_event CS `',alert(1),'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp15 ).

  ENDMETHOD.

  METHOD event_lone_cr_escaped.

    " a standalone CR (not part of CR+LF) is a JS line terminator like LF -
    " it must be escaped too, or the emitted '...' literal is a syntax error
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_cr TYPE string.
    DATA temp45 TYPE string_table.
    DATA temp3 LIKE LINE OF temp45.
    DATA lt_arg LIKE temp45.
    DATA lv_event TYPE string.
    DATA temp16 TYPE xsdboolean.
    DATA temp17 TYPE xsdboolean.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.
    lv_cr = substring( val = /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf
                             off = 0
                             len = 1 ).
    CLEAR temp45.
    temp3 = |before{ lv_cr }after|.
    INSERT temp3 INTO TABLE temp45.
    lt_arg = temp45.

    lv_event = lo_event->get_event( val   = `EVT`
                                          t_arg = lt_arg ).

    temp16 = boolc( lv_event CS `'before\rafter'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp16 ).
    temp17 = boolc( lv_event CS lv_cr ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp17 ).

  ENDMETHOD.

  METHOD event_placeholder_quoted.

    " a value-first placeholder ({0}...) and a conditional placeholder
    " ({0?a:b}...) are plain strings, so both are quoted (not emitted raw)
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp47 TYPE string_table.
    DATA lv_plain TYPE string.
    DATA temp18 TYPE xsdboolean.
    DATA temp49 TYPE string_table.
    DATA lv_cond TYPE string.
    DATA temp19 TYPE xsdboolean.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    CLEAR temp47.
    INSERT `{0} Pressed` INTO TABLE temp47.
    lv_plain = lo_event->get_event( val   = `EVT`
                                          t_arg = temp47 ).
    temp18 = boolc( lv_plain CS `'{0} Pressed'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp18 ).

    CLEAR temp49.
    INSERT `{0?Pressed:Unpressed}` INTO TABLE temp49.
    lv_cond = lo_event->get_event( val   = `EVT`
                                         t_arg = temp49 ).
    temp19 = boolc( lv_cond CS `'{0?Pressed:Unpressed}'` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp19 ).

  ENDMETHOD.

  METHOD event_placeholder_bounds.

    " the edges of the placeholder scan: a placeholder of several digits is
    " still message text and quoted, while a RELATIVE binding that starts
    " with digits ({0/NAME}) and an object literal are no placeholders and
    " go out raw - UI5 resolves them per firing
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp51 TYPE string_table.
    DATA temp53 TYPE string_table.
    DATA temp55 TYPE string_table.
    DATA temp57 TYPE string_table.
    DATA temp4 TYPE /z2ui5/if_client=>ty_s_event_control.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    CLEAR temp51.
    INSERT `{12} of {13}` INTO TABLE temp51.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{12} of {13}')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp51 ) ).
    CLEAR temp53.
    INSERT `{0/NAME}` INTO TABLE temp53.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], {0/NAME})`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp53 ) ).
    CLEAR temp55.
    INSERT `{a:1}` INTO TABLE temp55.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], {a:1})`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp55 ) ).

    " and the literal switch quotes all of them alike
    CLEAR temp57.
    INSERT `{0/NAME}` INTO TABLE temp57.
    CLEAR temp4.
    temp4-check_arg_literal = abap_true.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{0/NAME}')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp57
                                   s_cnt = temp4 ) ).

  ENDMETHOD.

  METHOD event_unbalanced_quoted.

    " a raw argument is spliced into the handler expression UI5 parses, so
    " a lone `{` - a user's text, a truncated placeholder - broke the parse
    " of the whole expression and the wire never fired. Whatever does not
    " balance is no binding and no expression: it goes out as a string
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp59 TYPE string_table.
    DATA temp61 TYPE string_table.
    DATA temp63 TYPE string_table.
    DATA temp65 TYPE string_table.
    DATA temp67 TYPE string_table.
    DATA temp69 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    CLEAR temp59.
    INSERT `{` INTO TABLE temp59.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp59 ) ).
    CLEAR temp61.
    INSERT `{0` INTO TABLE temp61.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{0')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp61 ) ).
    CLEAR temp63.
    INSERT `{/PATH}}` INTO TABLE temp63.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{/PATH}}')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp63 ) ).
    CLEAR temp65.
    INSERT `${x` INTO TABLE temp65.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '${x')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp65 ) ).
    " a closing brace before its opening one is unbalanced too
    CLEAR temp67.
    INSERT `{a}}{` INTO TABLE temp67.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{a}}{')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp67 ) ).
    CLEAR temp69.
    INSERT `{` INTO TABLE temp69.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('EVT', '{')`
        act = lo_event->get_event_client( val   = `EVT`
                                          t_arg = temp69 ) ).

  ENDMETHOD.

  METHOD event_escaped_quote_raw.

    " a backslash inside the quoted string takes the next character with it:
    " the escaped quote does not end the string, so the brace after it is
    " still text and the expression counts as balanced
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp71 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    CLEAR temp71.
    INSERT `{= ${/A} === 'it\'s}' }` INTO TABLE temp71.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], {= ${/A} === 'it\'s}' })`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp71 ) ).

  ENDMETHOD.

  METHOD event_balanced_raw.

    " the documented raw forms keep going out raw - a brace inside a quoted
    " string of the expression does not count
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp73 TYPE string_table.
    DATA temp75 TYPE string_table.
    DATA temp77 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    CLEAR temp73.
    INSERT `{0/NAME}` INTO TABLE temp73.
    INSERT `${$source>/KEY}` INTO TABLE temp73.
    INSERT `$event` INTO TABLE temp73.
    INSERT `{= ${/A} === '}' }` INTO TABLE temp73.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], {0/NAME}, ${$source>/KEY}, $event, {= ${/A} === '}' })`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp73 ) ).
    CLEAR temp75.
    INSERT `.eB(['INNER'], ${/X})` INTO TABLE temp75.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], .eB(['INNER'], ${/X}))`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp75 ) ).
    CLEAR temp77.
    INSERT `.eF('X')` INTO TABLE temp77.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], .eF('X'))`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = temp77 ) ).

  ENDMETHOD.

  METHOD json_basic.

    " the structured follow-up form: a JSON array ["EVENT", ...args] built
    " and escaped entirely in ABAP - data, not an executable eF( ) snippet
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp79 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    CLEAR temp79.
    INSERT `My Title` INTO TABLE temp79.
    cl_abap_unit_assert=>assert_equals(
        exp = `["SET_TITLE","My Title"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-set_title
                             t_arg    = temp79 ) ).

  ENDMETHOD.

  METHOD json_no_args.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    cl_abap_unit_assert=>assert_equals(
        exp = `["LOCATION_RELOAD"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-location_reload ) ).

  ENDMETHOD.

  METHOD json_nav_container.

    " The same migration on the JSON path, one assertion per slot: the slot is
    " the only thing that differs, and a call that lands on the wrong one
    " navigates a container in a view the app never named, with nothing in the
    " response saying so. cs_view-main is the EMPTY slot, not the literal
    " `MAIN` the removed sugar injected - an empty slot resolves across every
    " open view (ViewSlots.resolveById) and therefore still finds a container
    " in the main view; it is only wider, never narrower.
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp81 TYPE string_table.
    DATA temp83 TYPE string_table.
    DATA temp85 TYPE string_table.
    DATA temp87 TYPE string_table.
    DATA temp89 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    CLEAR temp81.
    INSERT `myContainer` INTO TABLE temp81.
    INSERT `to` INTO TABLE temp81.
    INSERT `myPage` INTO TABLE temp81.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","","to","myPage"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             t_arg    = temp81 ) ).

    CLEAR temp83.
    INSERT `myContainer` INTO TABLE temp83.
    INSERT `to` INTO TABLE temp83.
    INSERT `myPage` INTO TABLE temp83.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","NEST","to","myPage"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-nested
                             t_arg    = temp83 ) ).

    CLEAR temp85.
    INSERT `myContainer` INTO TABLE temp85.
    INSERT `to` INTO TABLE temp85.
    INSERT `myPage` INTO TABLE temp85.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","NEST2","to","myPage"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-nested2
                             t_arg    = temp85 ) ).

    CLEAR temp87.
    INSERT `myContainer` INTO TABLE temp87.
    INSERT `to` INTO TABLE temp87.
    INSERT `myPage` INTO TABLE temp87.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","POPUP","to","myPage"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-popup
                             t_arg    = temp87 ) ).

    CLEAR temp89.
    INSERT `myContainer` INTO TABLE temp89.
    INSERT `to` INTO TABLE temp89.
    INSERT `myPage` INTO TABLE temp89.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","POPOVER","to","myPage"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-popover
                             t_arg    = temp89 ) ).

  ENDMETHOD.

  METHOD json_bind_element.

    " BIND_ELEMENT re-orders its arguments, which nothing covered: the app
    " passes (row index, binding), the frontend reads [_, slot, index, path]
    " and appends `/index` to the path. So the VIEW is put in front and the
    " braces client->_bind( ) answers with have to be gone by then -
    " `{/MT_TAB}/3` is no binding path (core/actions/ViewOps.js strips them
    " again, defensively; this is where it has to happen)
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp91 TYPE string_table.
    DATA temp93 TYPE string_table.
    DATA temp95 TYPE string_table.
    DATA temp97 TYPE string_table.
    DATA temp99 TYPE string_table.
    DATA temp101 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    CLEAR temp91.
    INSERT `3` INTO TABLE temp91.
    INSERT `{/MT_TAB}` INTO TABLE temp91.
    cl_abap_unit_assert=>assert_equals(
        exp = `["BIND_ELEMENT","POPUP","3","/MT_TAB"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-bind_element
                             view     = /z2ui5/if_client=>cs_view-popup
                             t_arg    = temp91 ) ).

    " the default view, and a binding that carries no braces at all
    CLEAR temp93.
    INSERT `0` INTO TABLE temp93.
    INSERT `/MT_TAB` INTO TABLE temp93.
    cl_abap_unit_assert=>assert_equals(
        exp = `["BIND_ELEMENT","MAIN","0","/MT_TAB"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-bind_element
                             t_arg    = temp93 ) ).

    " no binding argument at all: the third element is simply not there,
    " and the frontend's `String(args[3] ?? "")` answers the empty path
    " with a log line instead of element-binding the slot to a bare `/3`
    CLEAR temp95.
    INSERT `3` INTO TABLE temp95.
    cl_abap_unit_assert=>assert_equals(
        exp = `["BIND_ELEMENT","MAIN","3"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-bind_element
                             t_arg    = temp95 ) ).

    " an EMPTY index between the slot and the path keeps its position - the
    " positional trim only drops what TRAILS. Dropping it would shift the
    " path into the index slot and element-bind the view to `MAIN/`
    CLEAR temp97.
    INSERT `` INTO TABLE temp97.
    INSERT `{/MT_TAB}` INTO TABLE temp97.
    cl_abap_unit_assert=>assert_equals(
        exp = `["BIND_ELEMENT","MAIN","","/MT_TAB"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-bind_element
                             t_arg    = temp97 ) ).

    " the expression-binding spelling ${/MT_TAB}: the path without its `$`,
    " quoted in a view handler like any other path
    CLEAR temp99.
    INSERT `3` INTO TABLE temp99.
    INSERT `${/MT_TAB}` INTO TABLE temp99.
    cl_abap_unit_assert=>assert_equals(
        exp = `["BIND_ELEMENT","MAIN","3","/MT_TAB"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-bind_element
                             t_arg    = temp99 ) ).
    CLEAR temp101.
    INSERT `3` INTO TABLE temp101.
    INSERT `${/MT_TAB}` INTO TABLE temp101.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('BIND_ELEMENT', 'MAIN', '3', '/MT_TAB')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-bind_element
                                          t_arg = temp101 ) ).

  ENDMETHOD.

  METHOD json_view_param.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp103 TYPE string_table.
    DATA temp105 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    " a concrete view fills the slot at position 2, the default main view
    " keeps it empty (cross-view resolveById on the frontend)
    CLEAR temp103.
    INSERT `demoPanel` INTO TABLE temp103.
    INSERT `setExpanded` INTO TABLE temp103.
    INSERT `X` INTO TABLE temp103.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","demoPanel","POPOVER","setExpanded","X"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-popover
                             t_arg    = temp103 ) ).

    CLEAR temp105.
    INSERT `demoPanel` INTO TABLE temp105.
    INSERT `setExpanded` INTO TABLE temp105.
    INSERT `X` INTO TABLE temp105.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","demoPanel","","setExpanded","X"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             t_arg    = temp105 ) ).

    " no arguments at all: the view still lands in its slot, behind an
    " empty id - an INSERT at index 2 alone is a no-op on an empty table
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","","POPUP"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-popup ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', '', 'POPUP')`
        act = lo_event->get_event_client( val  = /z2ui5/if_client=>cs_event-control_by_id
                                          view = /z2ui5/if_client=>cs_view-popup ) ).

  ENDMETHOD.

  METHOD json_empty_args.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp107 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    " an empty argument between filled ones keeps its position, trailing
    " empties are dropped - same contract as the JS form (get_t_arg)
    CLEAR temp107.
    INSERT `demoPanel` INTO TABLE temp107.
    INSERT `setExpanded` INTO TABLE temp107.
    INSERT `` INTO TABLE temp107.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","demoPanel","","setExpanded"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             t_arg    = temp107 ) ).

  ENDMETHOD.

  METHOD json_object_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp109 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    " a JSON object argument (e.g. the STORE_DATA payload) is embedded as
    " real JSON, so the frontend receives a ready-to-use object after one
    " JSON.parse of the whole array
    CLEAR temp109.
    INSERT `{"KEY":"K1"}` INTO TABLE temp109.
    cl_abap_unit_assert=>assert_equals(
        exp = `["STORE_DATA",{"KEY":"K1"}]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-store_data
                             t_arg    = temp109 ) ).

  ENDMETHOD.

  METHOD json_placeholder_stays_string.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp111 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    " a message-template placeholder only looks like JSON - it fails the
    " parse and stays a plain string, like the frontend fallback produced
    CLEAR temp111.
    INSERT `MESSAGE_TOAST` INTO TABLE temp111.
    INSERT `show` INTO TABLE temp111.
    INSERT `{0} Pressed` INTO TABLE temp111.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_GLOBAL","MESSAGE_TOAST","show","{0} Pressed"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_global
                             t_arg    = temp111 ) ).

  ENDMETHOD.

  METHOD json_escaping.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp113 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    " quotes and backslashes in an argument are JSON-escaped by the ABAP
    " serializer - no hand-written escaping, no JS string literal to break
    " out of (the injection surface of the eF( ) string form)
    CLEAR temp113.
    INSERT `he said "hi" \ bye` INTO TABLE temp113.
    cl_abap_unit_assert=>assert_equals(
        exp = `["CLIPBOARD_COPY","he said \"hi\" \\ bye"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-clipboard_copy
                             t_arg    = temp113 ) ).

  ENDMETHOD.

  METHOD json_start_timer_no_busy.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp115 TYPE string_table.
    DATA temp117 TYPE string_table.
    DATA temp119 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    " START_TIMER's optional third argument, the tick's check_no_busy: an
    " ABAP boolean as t_arg carries every boolean, `X` for abap_true, behind
    " the delay - where the frontend reads it (core/actions/ViewOps.js,
    " evStartTimer) ...
    CLEAR temp115.
    INSERT `TICK` INTO TABLE temp115.
    INSERT `5000` INTO TABLE temp115.
    INSERT `X` INTO TABLE temp115.
    cl_abap_unit_assert=>assert_equals(
        exp = `["START_TIMER","TICK","5000","X"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-start_timer
                             t_arg    = temp115 ) ).

    " ... abap_false is the empty string there, a trailing empty that is
    " dropped, so the wire is the two-argument one every existing timer
    " sends ...
    CLEAR temp117.
    INSERT `TICK` INTO TABLE temp117.
    INSERT `5000` INTO TABLE temp117.
    INSERT `` INTO TABLE temp117.
    cl_abap_unit_assert=>assert_equals(
        exp = `["START_TIMER","TICK","5000"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-start_timer
                             t_arg    = temp117 ) ).

    " ... and the roundtrip-free wire of a view attribute carries it alike
    CLEAR temp119.
    INSERT `TICK` INTO TABLE temp119.
    INSERT `5000` INTO TABLE temp119.
    INSERT `X` INTO TABLE temp119.
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('START_TIMER', 'TICK', '5000', 'X')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-start_timer
                                          t_arg = temp119 ) ).

  ENDMETHOD.

  METHOD json_start_timer_repeat.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA temp121 TYPE string_table.
    DATA temp123 TYPE string_table.
    DATA temp125 TYPE string_table.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    " START_TIMER's optional fourth argument repeats the timer
    " (core/actions/ViewOps.js, evStartTimer reads it as args[4]). A repeat
    " without the no-busy flag keeps the empty third argument in its place -
    " only TRAILING empties are dropped ...
    CLEAR temp121.
    INSERT `TICK` INTO TABLE temp121.
    INSERT `5000` INTO TABLE temp121.
    INSERT `` INTO TABLE temp121.
    INSERT `X` INTO TABLE temp121.
    cl_abap_unit_assert=>assert_equals(
        exp = `["START_TIMER","TICK","5000","","X"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-start_timer
                             t_arg    = temp121 ) ).

    " ... both flags together ...
    CLEAR temp123.
    INSERT `TICK` INTO TABLE temp123.
    INSERT `5000` INTO TABLE temp123.
    INSERT `X` INTO TABLE temp123.
    INSERT `X` INTO TABLE temp123.
    cl_abap_unit_assert=>assert_equals(
        exp = `["START_TIMER","TICK","5000","X","X"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-start_timer
                             t_arg    = temp123 ) ).

    " ... and abap_false for both is the wire every one-shot timer sends
    CLEAR temp125.
    INSERT `TICK` INTO TABLE temp125.
    INSERT `5000` INTO TABLE temp125.
    INSERT `` INTO TABLE temp125.
    INSERT `` INTO TABLE temp125.
    cl_abap_unit_assert=>assert_equals(
        exp = `["START_TIMER","TICK","5000"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-start_timer
                             t_arg    = temp125 ) ).

  ENDMETHOD.

  METHOD json_stop_timer.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    CREATE OBJECT lo_event TYPE /z2ui5/cl_ui5_srv_event.

    " STOP_TIMER takes no argument - as a follow-up action ...
    cl_abap_unit_assert=>assert_equals(
        exp = `["STOP_TIMER"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-stop_timer ) ).

    " ... and as the roundtrip-free wire of a press
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('STOP_TIMER')`
        act = lo_event->get_event_client( /z2ui5/if_client=>cs_event-stop_timer ) ).

  ENDMETHOD.

ENDCLASS.
