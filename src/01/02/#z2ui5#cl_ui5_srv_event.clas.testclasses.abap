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

    TRY.
        result = io_event->get_event_client_ajson( val   = val
                                                   view  = view
                                                   t_arg = t_arg )->stringify( ).
      CATCH /z2ui5/cx_ui5_ajs_error INTO DATA(lx_error).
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
    lo_event = NEW #( ).

    cl_abap_unit_assert=>assert_equals( exp = `.eB(['POST'])`
                                        act = lo_event->get_event( `POST` ) ).

  ENDMETHOD.

  METHOD event_arg_literal.

    " a wire that carries DATA quotes every argument: a value that starts
    " with `$` or `{` is a string on it, not an expression the client would
    " evaluate - the default keeps bindings raw, as the docs promise
    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    lo_event = NEW #( ).

    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['POST'], '${$controller>/}.eB([\'X\'])')`
        act = lo_event->get_event( val   = `POST`
                                   t_arg = VALUE #( ( `${$controller>/}.eB(['X'])` ) )
                                   s_cnt = VALUE #( check_arg_literal = abap_true ) ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['POST'], ${$source>/KEY})`
        act = lo_event->get_event( val   = `POST`
                                   t_arg = VALUE #( ( `${$source>/KEY}` ) ) ) ).

    " an event expression is raw by the names the frontend knows, as
    " written - a text in another case is data and stays quoted
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['POST'], .eB(['X']))`
        act = lo_event->get_event( val   = `POST`
                                   t_arg = VALUE #( ( `.eB(['X'])` ) ) ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['POST'], '.eb(x)')`
        act = lo_event->get_event( val   = `POST`
                                   t_arg = VALUE #( ( `.eb(x)` ) ) ) ).

  ENDMETHOD.

  METHOD event_client.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    lo_event = NEW #( ).

    cl_abap_unit_assert=>assert_equals( exp = `.eF('SET_FOCUS')`
                                        act = lo_event->get_event_client( /z2ui5/if_client=>cs_event-set_focus ) ).

  ENDMETHOD.

  METHOD event_nav_container.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    lo_event = NEW #( ).

    " NavContainer navigation is an ordinary control_by_id `to` call -
    " cs_event has no NavContainer constants. Here on the XML-bound
    " wired path (follow_up_action( ) in a view attribute): the app writes
    " the method itself, and the slot is the `view` parameter
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'myContainer', '', 'to', 'myPage')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          t_arg = VALUE #( ( `myContainer` ) ( `to` ) ( `myPage` ) ) ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'nestCon', 'NEST', 'to', 'nestPage')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          view  = /z2ui5/if_client=>cs_view-nested
                                          t_arg = VALUE #( ( `nestCon` ) ( `to` ) ( `nestPage` ) ) ) ).

  ENDMETHOD.

  METHOD event_popup_close.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    lo_event = NEW #( ).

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
    lo_event = NEW #( ).

    lv_event = lo_event->get_event( val         = `MY_EVT`
                                          t_arg = VALUE #( ( `arg1` ) ) ).


    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `MY_EVT` ) ).

    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `'arg1'` ) ).

  ENDMETHOD.

  METHOD event_multi_args.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_event TYPE string.
    lo_event = NEW #( ).

    lv_event = lo_event->get_event( val         = `EVT`
                                          t_arg = VALUE #( ( `a1` ) ( `a2` ) ( `a3` ) ) ).


    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `'a1'` ) ).

    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `'a2'` ) ).

    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `'a3'` ) ).

  ENDMETHOD.

  METHOD event_dollar_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_event TYPE string.
    lo_event = NEW #( ).

    lv_event = lo_event->get_event( val         = `EVT`
                                          t_arg = VALUE #( ( `$event` ) ) ).


    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `$event` ) ).

    cl_abap_unit_assert=>assert_false( xsdbool( lv_event CS `'$event'` ) ).

  ENDMETHOD.

  METHOD event_binding_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_event TYPE string.
    lo_event = NEW #( ).

    lv_event = lo_event->get_event( val         = `EVT`
                                          t_arg = VALUE #( ( `{/MY_PATH}` ) ) ).


    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `{/MY_PATH}` ) ).

    cl_abap_unit_assert=>assert_false( xsdbool( lv_event CS `'{/MY_PATH}'` ) ).

  ENDMETHOD.

  METHOD event_empty_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA lv_event TYPE string.
    lo_event = NEW #( ).

    lv_event = lo_event->get_event( val         = `EVT`
                                          t_arg = VALUE #( ( `` ) ( `real` ) ) ).


    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `'real'` ) ).

  ENDMETHOD.

  METHOD event_empty_middle_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    lo_event = NEW #( ).

    " for control_by_id the view is injected as the empty slot at position 2
    " (default cs_view-main), so an empty argument BETWEEN filled ones keeps
    " its position - dropping it would shift every following argument into the
    " wrong slot (a CONTROL_BY_ID action without a view lost its method name
    " this way, live find in beta samples 448/449)
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'demoPanel', '', 'setExpanded', 'X')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          t_arg = VALUE #( ( `demoPanel` ) ( `setExpanded` ) ( `X` ) ) ) ).

  ENDMETHOD.

  METHOD event_trailing_empty_arg.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    lo_event = NEW #( ).

    " trailing empties still disappear - an ABAP false boolean param
    " serializes to `` and simply ends the argument list, while the injected
    " main-view empty slot at position 2 stays
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'demoPanel', '', 'setExpanded')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          t_arg = VALUE #( ( `demoPanel` ) ( `setExpanded` ) ( `` ) ) ) ).

  ENDMETHOD.

  METHOD event_view_param.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    lo_event = NEW #( ).

    " a concrete view is injected as the (filled) slot at position 2, scoping
    " the id lookup to that view slot on the frontend
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'demoPanel', 'POPOVER', 'setExpanded', 'X')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          view  = /z2ui5/if_client=>cs_view-popover
                                          t_arg = VALUE #( ( `demoPanel` ) ( `setExpanded` ) ( `X` ) ) ) ).

    " the default view (cs_view-main) maps to the empty slot, preserving the
    " unchanged cross-view resolveById default
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('CONTROL_BY_ID', 'demoPanel', '', 'setExpanded', 'X')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-control_by_id
                                          view  = /z2ui5/if_client=>cs_view-main
                                          t_arg = VALUE #( ( `demoPanel` ) ( `setExpanded` ) ( `X` ) ) ) ).

  ENDMETHOD.

  METHOD event_queue_last.

    DATA lo_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA ls_ctrl TYPE /z2ui5/if_client=>ty_s_event_control.
    lo_event = NEW #( ).

    ls_ctrl-check_queue_last = abap_true.

    " the flag rides in the options object behind the name - View1.eB reads
    " it by key
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['LIVE_CHANGE',{queueLast:true}])`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   s_cnt = ls_ctrl ) ).

    " the arguments follow the array unchanged
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['LIVE_CHANGE',{queueLast:true}], ${$parameters>/value})`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   t_arg = VALUE #( ( `${$parameters>/value}` ) )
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
    lo_event = NEW #( ).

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
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['LIVE_CHANGE',{queueLast:true,noBusy:true}], ${$parameters>/newValue})`
        act = lo_event->get_event( val   = `LIVE_CHANGE`
                                   t_arg = VALUE #( ( `${$parameters>/newValue}` ) )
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
    lo_event = NEW #( ).

    ls_ctrl-check_prevent_default = abap_true.

    " the event is bound to .eBP and receives the UI5 event object, which the
    " frontend needs to cancel the control's built-in default before the
    " roundtrip - everything after it is the unchanged .eB payload
    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,true,['ITEM_PRESS'])`
        act = lo_event->get_event( val   = `ITEM_PRESS`
                                   s_cnt = ls_ctrl ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,true,['ITEM_PRESS'], $event.oSource.sId)`
        act = lo_event->get_event( val   = `ITEM_PRESS`
                                   t_arg = VALUE #( ( `$event.oSource.sId` ) )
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
    lo_event = NEW #( ).

    ls_ctrl-prevent_default_expr = `${$parameters>/column}.getId().indexOf('COL_DATE') >= 0`.

    " the expression takes the place of the constant `true`, so the veto is
    " decided per firing - one wire protects one column and lets the rest
    " through. The payload after it is unchanged
    cl_abap_unit_assert=>assert_equals(
        exp = `.eBP($event,${$parameters>/column}.getId().indexOf('COL_DATE') >= 0,['COLUMN_RESIZE'], ${$parameters>/width})`
        act = lo_event->get_event( val   = `COLUMN_RESIZE`
                                   t_arg = VALUE #( ( `${$parameters>/width}` ) )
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
    lo_event = NEW #( ).

    lv_event = lo_event->get_event_client( val         = `CLOSE`
                                                 t_arg = VALUE #( ( `param1` ) ) ).


    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `CLOSE` ) ).

    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `'param1'` ) ).

  ENDMETHOD.

  METHOD event_quote_escaped.

    " an embedded ' must be escaped to \' so it cannot close the '...' wrapper
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).
    DATA(lt_arg) = VALUE string_table( ( `Value changed to '{0}'` ) ).

    DATA(lv_event) = lo_event->get_event( val   = `EVT`
                                          t_arg = lt_arg ).

    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `'Value changed to \'{0}\''` ) ).

  ENDMETHOD.

  METHOD event_backslash_escaped.

    " a backslash must be escaped to \\ FIRST, so a value ending in '\' or
    " containing "\'" cannot break out of the '...' wrapper and inject JS.
    " Without it, arg `\',alert(1),'` would emit `'\\',alert(1),\''`,
    " closing the string early and evaluating alert(1) as an argument.
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).
    DATA(lt_arg) = VALUE string_table( ( `\',alert(1),'` ) ).

    DATA(lv_event) = lo_event->get_event( val   = `EVT`
                                          t_arg = lt_arg ).

    " the backslash is doubled and the quotes escaped, so the whole payload
    " stays inside one string literal - no bare alert(1) leaks out
    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `'\\\',alert(1),\''` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_event CS `',alert(1),'` ) ).

  ENDMETHOD.

  METHOD event_lone_cr_escaped.

    " a standalone CR (not part of CR+LF) is a JS line terminator like LF -
    " it must be escaped too, or the emitted '...' literal is a syntax error
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).
    DATA(lv_cr) = substring( val = /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf
                             off = 0
                             len = 1 ).
    DATA(lt_arg) = VALUE string_table( ( |before{ lv_cr }after| ) ).

    DATA(lv_event) = lo_event->get_event( val   = `EVT`
                                          t_arg = lt_arg ).

    cl_abap_unit_assert=>assert_true( xsdbool( lv_event CS `'before\rafter'` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_event CS lv_cr ) ).

  ENDMETHOD.

  METHOD event_placeholder_quoted.

    " a value-first placeholder ({0}...) and a conditional placeholder
    " ({0?a:b}...) are plain strings, so both are quoted (not emitted raw)
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    DATA(lv_plain) = lo_event->get_event( val   = `EVT`
                                          t_arg = VALUE #( ( `{0} Pressed` ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_plain CS `'{0} Pressed'` ) ).

    DATA(lv_cond) = lo_event->get_event( val   = `EVT`
                                         t_arg = VALUE #( ( `{0?Pressed:Unpressed}` ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_cond CS `'{0?Pressed:Unpressed}'` ) ).

  ENDMETHOD.

  METHOD event_placeholder_bounds.

    " the edges of the placeholder scan: a placeholder of several digits is
    " still message text and quoted, while a RELATIVE binding that starts
    " with digits ({0/NAME}) and an object literal are no placeholders and
    " go out raw - UI5 resolves them per firing
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{12} of {13}')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `{12} of {13}` ) ) ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], {0/NAME})`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `{0/NAME}` ) ) ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], {a:1})`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `{a:1}` ) ) ) ).

    " and the literal switch quotes all of them alike
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{0/NAME}')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `{0/NAME}` ) )
                                   s_cnt = VALUE #( check_arg_literal = abap_true ) ) ).

  ENDMETHOD.

  METHOD event_unbalanced_quoted.

    " a raw argument is spliced into the handler expression UI5 parses, so
    " a lone `{` - a user's text, a truncated placeholder - broke the parse
    " of the whole expression and the wire never fired. Whatever does not
    " balance is no binding and no expression: it goes out as a string
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `{` ) ) ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{0')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `{0` ) ) ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{/PATH}}')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `{/PATH}}` ) ) ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '${x')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `${x` ) ) ) ).
    " a closing brace before its opening one is unbalanced too
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], '{a}}{')`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `{a}}{` ) ) ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('EVT', '{')`
        act = lo_event->get_event_client( val   = `EVT`
                                          t_arg = VALUE #( ( `{` ) ) ) ).

  ENDMETHOD.

  METHOD event_escaped_quote_raw.

    " a backslash inside the quoted string takes the next character with it:
    " the escaped quote does not end the string, so the brace after it is
    " still text and the expression counts as balanced
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], {= ${/A} === 'it\'s}' })`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `{= ${/A} === 'it\'s}' }` ) ) ) ).

  ENDMETHOD.

  METHOD event_balanced_raw.

    " the documented raw forms keep going out raw - a brace inside a quoted
    " string of the expression does not count
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], {0/NAME}, ${$source>/KEY}, $event, {= ${/A} === '}' })`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `{0/NAME}` )
                                                    ( `${$source>/KEY}` )
                                                    ( `$event` )
                                                    ( `{= ${/A} === '}' }` ) ) ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], .eB(['INNER'], ${/X}))`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `.eB(['INNER'], ${/X})` ) ) ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eB(['EVT'], .eF('X'))`
        act = lo_event->get_event( val   = `EVT`
                                   t_arg = VALUE #( ( `.eF('X')` ) ) ) ).

  ENDMETHOD.

  METHOD json_basic.

    " the structured follow-up form: a JSON array ["EVENT", ...args] built
    " and escaped entirely in ABAP - data, not an executable eF( ) snippet
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    cl_abap_unit_assert=>assert_equals(
        exp = `["SET_TITLE","My Title"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-set_title
                             t_arg    = VALUE #( ( `My Title` ) ) ) ).

  ENDMETHOD.

  METHOD json_no_args.

    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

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
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","","to","myPage"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             t_arg    = VALUE #( ( `myContainer` ) ( `to` ) ( `myPage` ) ) ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","NEST","to","myPage"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-nested
                             t_arg    = VALUE #( ( `myContainer` ) ( `to` ) ( `myPage` ) ) ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","NEST2","to","myPage"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-nested2
                             t_arg    = VALUE #( ( `myContainer` ) ( `to` ) ( `myPage` ) ) ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","POPUP","to","myPage"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-popup
                             t_arg    = VALUE #( ( `myContainer` ) ( `to` ) ( `myPage` ) ) ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","myContainer","POPOVER","to","myPage"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-popover
                             t_arg    = VALUE #( ( `myContainer` ) ( `to` ) ( `myPage` ) ) ) ).

  ENDMETHOD.

  METHOD json_bind_element.

    " BIND_ELEMENT re-orders its arguments, which nothing covered: the app
    " passes (row index, binding), the frontend reads [_, slot, index, path]
    " and appends `/index` to the path. So the VIEW is put in front and the
    " braces client->_bind( ) answers with have to be gone by then -
    " `{/MT_TAB}/3` is no binding path (core/actions/ViewOps.js strips them
    " again, defensively; this is where it has to happen)
    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    cl_abap_unit_assert=>assert_equals(
        exp = `["BIND_ELEMENT","POPUP","3","/MT_TAB"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-bind_element
                             view     = /z2ui5/if_client=>cs_view-popup
                             t_arg    = VALUE #( ( `3` ) ( `{/MT_TAB}` ) ) ) ).

    " the default view, and a binding that carries no braces at all
    cl_abap_unit_assert=>assert_equals(
        exp = `["BIND_ELEMENT","MAIN","0","/MT_TAB"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-bind_element
                             t_arg    = VALUE #( ( `0` ) ( `/MT_TAB` ) ) ) ).

    " no binding argument at all: the third element is simply not there,
    " and the frontend's `String(args[3] ?? "")` answers the empty path
    " with a log line instead of element-binding the slot to a bare `/3`
    cl_abap_unit_assert=>assert_equals(
        exp = `["BIND_ELEMENT","MAIN","3"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-bind_element
                             t_arg    = VALUE #( ( `3` ) ) ) ).

    " an EMPTY index between the slot and the path keeps its position - the
    " positional trim only drops what TRAILS. Dropping it would shift the
    " path into the index slot and element-bind the view to `MAIN/`
    cl_abap_unit_assert=>assert_equals(
        exp = `["BIND_ELEMENT","MAIN","","/MT_TAB"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-bind_element
                             t_arg    = VALUE #( ( `` ) ( `{/MT_TAB}` ) ) ) ).

    " the expression-binding spelling ${/MT_TAB}: the path without its `$`,
    " quoted in a view handler like any other path
    cl_abap_unit_assert=>assert_equals(
        exp = `["BIND_ELEMENT","MAIN","3","/MT_TAB"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-bind_element
                             t_arg    = VALUE #( ( `3` ) ( `${/MT_TAB}` ) ) ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('BIND_ELEMENT', 'MAIN', '3', '/MT_TAB')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-bind_element
                                          t_arg = VALUE #( ( `3` ) ( `${/MT_TAB}` ) ) ) ).

  ENDMETHOD.

  METHOD json_view_param.

    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    " a concrete view fills the slot at position 2, the default main view
    " keeps it empty (cross-view resolveById on the frontend)
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","demoPanel","POPOVER","setExpanded","X"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             view     = /z2ui5/if_client=>cs_view-popover
                             t_arg    = VALUE #( ( `demoPanel` ) ( `setExpanded` ) ( `X` ) ) ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","demoPanel","","setExpanded","X"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             t_arg    = VALUE #( ( `demoPanel` ) ( `setExpanded` ) ( `X` ) ) ) ).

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

    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    " an empty argument between filled ones keeps its position, trailing
    " empties are dropped - same contract as the JS form (get_t_arg)
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_BY_ID","demoPanel","","setExpanded"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_by_id
                             t_arg    = VALUE #( ( `demoPanel` ) ( `setExpanded` ) ( `` ) ) ) ).

  ENDMETHOD.

  METHOD json_object_arg.

    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    " a JSON object argument (e.g. the STORE_DATA payload) is embedded as
    " real JSON, so the frontend receives a ready-to-use object after one
    " JSON.parse of the whole array
    cl_abap_unit_assert=>assert_equals(
        exp = `["STORE_DATA",{"KEY":"K1"}]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-store_data
                             t_arg    = VALUE #( ( `{"KEY":"K1"}` ) ) ) ).

  ENDMETHOD.

  METHOD json_placeholder_stays_string.

    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    " a message-template placeholder only looks like JSON - it fails the
    " parse and stays a plain string, like the frontend fallback produced
    cl_abap_unit_assert=>assert_equals(
        exp = `["CONTROL_GLOBAL","MESSAGE_TOAST","show","{0} Pressed"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-control_global
                             t_arg    = VALUE #( ( `MESSAGE_TOAST` ) ( `show` ) ( `{0} Pressed` ) ) ) ).

  ENDMETHOD.

  METHOD json_escaping.

    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    " quotes and backslashes in an argument are JSON-escaped by the ABAP
    " serializer - no hand-written escaping, no JS string literal to break
    " out of (the injection surface of the eF( ) string form)
    cl_abap_unit_assert=>assert_equals(
        exp = `["CLIPBOARD_COPY","he said \"hi\" \\ bye"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-clipboard_copy
                             t_arg    = VALUE #( ( `he said "hi" \ bye` ) ) ) ).

  ENDMETHOD.

  METHOD json_start_timer_no_busy.

    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    " START_TIMER's optional third argument, the tick's check_no_busy: an
    " ABAP boolean as t_arg carries every boolean, `X` for abap_true, behind
    " the delay - where the frontend reads it (core/actions/ViewOps.js,
    " evStartTimer) ...
    cl_abap_unit_assert=>assert_equals(
        exp = `["START_TIMER","TICK","5000","X"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-start_timer
                             t_arg    = VALUE #( ( `TICK` ) ( `5000` ) ( `X` ) ) ) ).

    " ... abap_false is the empty string there, a trailing empty that is
    " dropped, so the wire is the two-argument one every existing timer
    " sends ...
    cl_abap_unit_assert=>assert_equals(
        exp = `["START_TIMER","TICK","5000"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-start_timer
                             t_arg    = VALUE #( ( `TICK` ) ( `5000` ) ( `` ) ) ) ).

    " ... and the roundtrip-free wire of a view attribute carries it alike
    cl_abap_unit_assert=>assert_equals(
        exp = `.eF('START_TIMER', 'TICK', '5000', 'X')`
        act = lo_event->get_event_client( val   = /z2ui5/if_client=>cs_event-start_timer
                                          t_arg = VALUE #( ( `TICK` ) ( `5000` ) ( `X` ) ) ) ).

  ENDMETHOD.

  METHOD json_start_timer_repeat.

    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

    " START_TIMER's optional fourth argument repeats the timer
    " (core/actions/ViewOps.js, evStartTimer reads it as args[4]). A repeat
    " without the no-busy flag keeps the empty third argument in its place -
    " only TRAILING empties are dropped ...
    cl_abap_unit_assert=>assert_equals(
        exp = `["START_TIMER","TICK","5000","","X"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-start_timer
                             t_arg    = VALUE #( ( `TICK` ) ( `5000` ) ( `` ) ( `X` ) ) ) ).

    " ... both flags together ...
    cl_abap_unit_assert=>assert_equals(
        exp = `["START_TIMER","TICK","5000","X","X"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-start_timer
                             t_arg    = VALUE #( ( `TICK` ) ( `5000` ) ( `X` ) ( `X` ) ) ) ).

    " ... and abap_false for both is the wire every one-shot timer sends
    cl_abap_unit_assert=>assert_equals(
        exp = `["START_TIMER","TICK","5000"]`
        act = ltcl_json=>of( io_event = lo_event
                             val      = /z2ui5/if_client=>cs_event-start_timer
                             t_arg    = VALUE #( ( `TICK` ) ( `5000` ) ( `` ) ( `` ) ) ) ).

  ENDMETHOD.

  METHOD json_stop_timer.

    DATA(lo_event) = NEW /z2ui5/cl_ui5_srv_event( ).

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
