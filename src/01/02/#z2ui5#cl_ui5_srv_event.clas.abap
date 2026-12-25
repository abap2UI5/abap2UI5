CLASS /z2ui5/cl_ui5_srv_event DEFINITION PUBLIC.

  PUBLIC SECTION.
    METHODS get_event
      IMPORTING
        val           TYPE clike                              OPTIONAL
        t_arg         TYPE string_table                       OPTIONAL
        s_cnt         TYPE /z2ui5/if_client=>ty_s_event_control OPTIONAL
          PREFERRED PARAMETER val
      RETURNING
        VALUE(result) TYPE string.

    METHODS get_event_client
      IMPORTING
        val           TYPE clike
        view          TYPE clike        DEFAULT /z2ui5/if_client=>cs_view-main
        t_arg         TYPE string_table OPTIONAL
      RETURNING
        VALUE(result) TYPE string.

    "! The JSON-array form of a frontend action, as the ajson it is built
    "! in - the response embeds it as a real nested array, so no string
    "! round trip happens on the way out.
    METHODS get_event_client_ajson
      IMPORTING
        val           TYPE clike
        view          TYPE clike        DEFAULT /z2ui5/if_client=>cs_view-main
        t_arg         TYPE string_table OPTIONAL
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_ui5_ajs.

  PROTECTED SECTION.
    TYPES:
      BEGIN OF ty_s_client_event,
        val   TYPE string,
        t_arg TYPE string_table,
      END OF ty_s_client_event.

    METHODS map_client_event
      IMPORTING
        val           TYPE clike
        view          TYPE clike
        t_arg         TYPE string_table
      RETURNING
        VALUE(result) TYPE ty_s_client_event.

    METHODS get_t_arg
      IMPORTING
        val           TYPE string_table
        iv_literal    TYPE abap_bool DEFAULT abap_false
      RETURNING
        VALUE(result) TYPE string.

    " The arguments as they travel, in BOTH forms of an action - the handler
    " expression of a view (get_t_arg) and the JSON array of a response
    " (get_event_client_ajson): an empty argument between filled ones keeps
    " its position, the empty ones behind the last filled one are dropped.
    " Dropping one in the middle would shift every argument behind it into
    " the wrong slot (a CONTROL_BY_ID action without a view lost its method
    " name this way); keeping one at the end would turn open( ) into
    " open( '' ), because the frontend casts exactly the arguments it was
    " sent. One method, so the two forms cannot come to disagree
    CLASS-METHODS args_trim_trailing
      IMPORTING
        val           TYPE string_table
      RETURNING
        VALUE(result) TYPE string_table.

    " abap_true when an argument goes into the handler expression RAW - a
    " binding, an expression, an event expression - and abap_false when it
    " is quoted as a string. See the method body
    CLASS-METHODS check_arg_raw
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_srv_event IMPLEMENTATION.

  METHOD get_event.

    " preventDefault() only has an effect while the control's own handler is
    " running, so it cannot be a follow-up action from the response: the
    " event is bound to .eBP instead, which cancels the default and then
    " roundtrips like .eB. It needs the UI5 event object, which UI5 resolves
    " for the reserved $event argument in the handler expression.
    "
    " eBP's second argument is the veto CONDITION. The flag form sends the
    " constant `true`; prevent_default_expr sends an expression instead, which
    " UI5 resolves per firing like any other $-prefixed argument - so one wire
    " can veto one row/column and let the rest through.
    DATA lv_func TYPE string.
    DATA lv_event_arg TYPE string.
    DATA temp127 TYPE string.
      DATA temp128 TYPE string.
      DATA lv_opt LIKE temp128.
    IF s_cnt-prevent_default_expr IS NOT INITIAL.
      lv_func = /z2ui5/if_ui5_types=>cs_ui5-event_backend_prevent.
      lv_event_arg = |$event,{ s_cnt-prevent_default_expr },|.
    ELSEIF s_cnt-check_prevent_default = abap_true.
      lv_func = /z2ui5/if_ui5_types=>cs_ui5-event_backend_prevent.
      lv_event_arg = `$event,true,`.
    ELSE.
      lv_func = /z2ui5/if_ui5_types=>cs_ui5-event_backend_function.
    ENDIF.

    temp127 = val.
    result = |{ lv_func }({ lv_event_arg }['{ /z2ui5/cl_ui5_util_context=>ui5_escape_handler_string( temp127 ) }'|.

    " The event array is ['NAME'] or ['NAME', { options }] - the name, and
    " behind it the flags of the wire as ONE object View1.eB reads by key:
    " queueLast (check_queue_last), noBusy (check_no_busy) and debounceMs
    " (debounce_ms). Only a flag that is set travels,
    " and a wire without one stays the bare ['NAME']. UI5 parses the object
    " with its own expression parser, as it does an object an app passes as
    " an argument (a map literal, in 1.71 as well).
    IF s_cnt-check_queue_last = abap_true OR s_cnt-check_no_busy = abap_true OR s_cnt-debounce_ms > 0.
      IF s_cnt-check_queue_last = abap_true.
        temp128 = `queueLast:true`.
      ELSE.
        CLEAR temp128.
      ENDIF.
      lv_opt = temp128.
      IF s_cnt-check_no_busy = abap_true.
        IF lv_opt IS NOT INITIAL.
          lv_opt = |{ lv_opt },|.
        ENDIF.
        lv_opt = |{ lv_opt }noBusy:true|.
      ENDIF.
      IF s_cnt-debounce_ms > 0.
        IF lv_opt IS NOT INITIAL.
          lv_opt = |{ lv_opt },|.
        ENDIF.
        lv_opt = |{ lv_opt }debounceMs:{ s_cnt-debounce_ms }|.
      ENDIF.
      result = |{ result },\{{ lv_opt }\}|.
    ENDIF.

    result = |{ result }]{ get_t_arg( val       = t_arg
                                     iv_literal = s_cnt-check_arg_literal ) }|.

  ENDMETHOD.

  METHOD get_event_client.

    DATA ls_event TYPE /z2ui5/cl_ui5_srv_event=>ty_s_client_event.
    ls_event = map_client_event( val   = val
                                       view  = view
                                       t_arg = t_arg ).

    result = |{ /z2ui5/if_ui5_types=>cs_ui5-event_frontend_function }('{ /z2ui5/cl_ui5_util_context=>ui5_escape_handler_string( ls_event-val ) }'{ get_t_arg( ls_event-t_arg ) }|.

  ENDMETHOD.

  METHOD map_client_event.

    DATA temp129 TYPE string.
    DATA lv_val LIKE temp129.
    DATA lt_arg LIKE t_arg.
        DATA temp130 TYPE string_table.
        DATA temp5 TYPE string.
        DATA temp132 TYPE string.
          DATA temp6 TYPE string.
        DATA lv_view_slot LIKE temp132.
        DATA temp133 TYPE string.
        DATA temp134 TYPE string.
        DATA lv_bind_path LIKE temp133.
        DATA temp135 TYPE string_table.
        DATA temp7 LIKE LINE OF temp135.
        DATA temp8 TYPE string.
        DATA temp9 TYPE string.
    temp129 = val.
    lv_val = temp129.
    lt_arg = t_arg.

    " cs_event has no NavContainer constants: an app writes the
    " control_by_id `to` call itself, which also reaches every other
    " NavContainer method, not only `to`.
    CASE lv_val.

      WHEN /z2ui5/if_client=>cs_event-popup_close
        OR /z2ui5/if_client=>cs_event-popover_close.
        " Closing a popup IS tearing its slot down - the same call the
        " framework itself queues for a popup_destroy( ) or an app switch. The
        " two public constants stay ( an app closes its dialog with
        " follow_up_action( cs_event-popup_close ) wired in the view,
        " round-trip free, and that is the whole point of them ), but they
        " are formatted as the one VIEW_SLOTS call here, so the frontend has
        " a single teardown path
        " rather than a second handler that happens to do the same thing.
        CLEAR temp130.
        INSERT /z2ui5/if_ui5_types=>cs_slot_action-target INTO TABLE temp130.
        INSERT /z2ui5/if_ui5_types=>cs_slot_action-destroy INTO TABLE temp130.
        IF lv_val = /z2ui5/if_client=>cs_event-popup_close.
          temp5 = /z2ui5/if_client=>cs_view-popup.
        ELSE.
          temp5 = /z2ui5/if_client=>cs_view-popover.
        ENDIF.
        INSERT temp5 INTO TABLE temp130.
        lt_arg = temp130.
        lv_val = /z2ui5/if_client=>cs_event-control_global.

      WHEN /z2ui5/if_client=>cs_event-control_by_id.
        " the view is passed as its own parameter, not as a positional t_arg
        " slot; inject it at position 2 so the frontend still reads
        " args = id, view, method, ... . cs_view-main maps to the empty slot,
        " keeping the default where the id resolves across all open views
        " (resolveById); a concrete view scopes the lookup to that slot.
        IF view = /z2ui5/if_client=>cs_view-main.
          temp132 = ``.
        ELSE.
          temp6 = view.
          temp132 = temp6.
        ENDIF.
        lv_view_slot = temp132.
        " an INSERT at index 2 into an EMPTY table is a no-op (sy-subrc 4)
        " and the view went missing from the wire; a wire without an id
        " keeps the empty id slot in front of the view instead
        IF lt_arg IS INITIAL.
          INSERT `` INTO TABLE lt_arg.
        ENDIF.
        INSERT lv_view_slot INTO lt_arg INDEX 2.

      WHEN /z2ui5/if_client=>cs_event-bind_element.
        " element-bind a whole view slot to a table row: args = slot, index,
        " path. The path comes from client->_bind( table ); _bind returns the
        " binding with braces ({/MT_TAB}), which would be an invalid raw JS
        " argument, so strip the braces here to a plain path ('/MT_TAB') that
        " get_t_arg then quotes. The slot is the follow_up_action view
        " parameter.
        CLEAR temp133.
        READ TABLE t_arg INTO temp134 INDEX 2.
        IF sy-subrc = 0.
          temp133 = temp134.
        ENDIF.
        lv_bind_path = temp133.
        lv_bind_path = replace( val  = lv_bind_path
                                sub  = `{`
                                with = ``
                                occ  = 0 ).
        lv_bind_path = replace( val  = lv_bind_path
                                sub  = `}`
                                with = ``
                                occ  = 0 ).
        " ... and the `$` of the expression-binding spelling ${/MT_TAB}, which
        " the follow_up_action doc teaches for a bound argument: `$/MT_TAB`
        " was taken for a raw argument and written unquoted into the view's
        " handler, which UI5 could not parse - the press never fired
        IF strlen( lv_bind_path ) > 1 AND lv_bind_path(1) = `$`.
          lv_bind_path = substring( val = lv_bind_path
                                    off = 1 ).
        ENDIF.
        CLEAR temp135.
        temp7 = view.
        INSERT temp7 INTO TABLE temp135.
        CLEAR temp8.
        READ TABLE t_arg INTO temp9 INDEX 1.
        IF sy-subrc = 0.
          temp8 = temp9.
        ENDIF.
        INSERT temp8 INTO TABLE temp135.
        INSERT lv_bind_path INTO TABLE temp135.
        lt_arg = temp135.

      WHEN OTHERS.
        " every other event travels as the app wrote it

    ENDCASE.

    result-val   = lv_val.
    result-t_arg = lt_arg.

  ENDMETHOD.

  METHOD get_event_client_ajson.

    " Serialize a framework follow-up action as DATA - a JSON array
    " ["EVENT", arg1, ...] - instead of an executable eF( ) JS snippet. The
    " backend owns the whole serialization including the escaping (via AJSON);
    " the frontend only dispatches the array (FrontendAction.runCustom),
    " so no code is built here or parsed there on this path. The
    " XML-bound handler strings (get_event_client) keep the JS form - they
    " live inside view XML, where UI5 itself parses the handler expression.
    DATA ls_event TYPE /z2ui5/cl_ui5_srv_event=>ty_s_client_event.
        DATA temp137 TYPE REF TO /z2ui5/if_ui5_ajs.
        DATA li_json LIKE temp137.
        DATA lv_arg LIKE LINE OF ls_event-t_arg.
          DATA lv_is_embedded LIKE abap_false.
        DATA lx_error TYPE REF TO cx_root.
    ls_event = map_client_event( val   = val
                                       view  = view
                                       t_arg = t_arg ).

    " the same arguments as the handler expression carries - see
    " args_trim_trailing
    ls_event-t_arg = args_trim_trailing( ls_event-t_arg ).

    TRY.
        temp137 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
        li_json = temp137.
        li_json->touch_array( `/` ).
        li_json->push( iv_path = `/`
                       iv_val  = ls_event-val ).

        LOOP AT ls_event-t_arg INTO lv_arg.
          lv_is_embedded = abap_false.
          IF lv_arg IS NOT INITIAL AND ( lv_arg(1) = `{` OR lv_arg(1) = `[` ).
            " a JSON object/array argument (the STORE_DATA payload, the
            " compound filter groups, ...) is embedded as real JSON so the
            " frontend receives a ready-to-use object - the counterpart of
            " the raw (unquoted) branch in get_t_arg. Values that only look
            " like JSON ({0} message placeholders, {/PATH} bindings) fail to
            " parse and stay plain strings, exactly what the frontend's own
            " JSON.parse fallback produced for them before.
            TRY.
                li_json->push( iv_path = `/`
                               iv_val  = /z2ui5/cl_ui5_ajs=>parse( lv_arg ) ).
                lv_is_embedded = abap_true.
              CATCH cx_root ##NO_HANDLER.
            ENDTRY.
          ENDIF.
          IF lv_is_embedded = abap_false.
            li_json->push( iv_path = `/`
                           iv_val  = lv_arg ).
          ENDIF.
        ENDLOOP.

        result = li_json.
      CATCH cx_root INTO lx_error.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = lx_error.
    ENDTRY.

  ENDMETHOD.

  METHOD args_trim_trailing.
    DATA lv_index TYPE i.
      FIELD-SYMBOLS <temp138> LIKE LINE OF result.
      DATA temp139 LIKE sy-tabix.

    result = val.
    lv_index = lines( result ).
    WHILE lv_index > 0.
      temp139 = sy-tabix.
      READ TABLE result INDEX lv_index ASSIGNING <temp138>.
      sy-tabix = temp139.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      IF <temp138> IS NOT INITIAL.
        EXIT.
      ENDIF.
      DELETE result INDEX lv_index.
      lv_index = lv_index - 1.
    ENDWHILE.

  ENDMETHOD.

  METHOD get_t_arg.

    DATA lv_new TYPE string.
    " which empty arguments travel is args_trim_trailing's decision - what
    " is left here is an empty one BETWEEN filled ones, an empty literal
    DATA temp140 TYPE string_table.
    temp140 = args_trim_trailing( val ).
    LOOP AT temp140 INTO lv_new.

      IF lv_new IS INITIAL.
        result = |{ result }, ''|.
        CONTINUE.
      ENDIF.
      " iv_literal: the wire carries DATA, and every argument is quoted -
      " a value that happens to start with `$` or `{` is a string then, not
      " an expression the client evaluates (see ty_s_event_control)
      IF iv_literal = abap_true OR check_arg_raw( lv_new ) = abap_false.
        " a quoted arg becomes a single-quoted JS string literal; escape it in
        " full (backslash, quote, CR/LF) so no value - including one carrying a
        " literal backslash or ending in '\' - can close the '...' wrapper and
        " inject JS. The raw branch (check_arg_raw) stays unescaped by design,
        " since those are real bindings/expressions, not string data.
        lv_new = |'{ /z2ui5/cl_ui5_util_context=>ui5_escape_handler_string( lv_new ) }'|.
      ENDIF.
      result = |{ result }, { lv_new }|.
    ENDLOOP.

    result = |{ result })|.

  ENDMETHOD.

  METHOD check_arg_raw.
      DATA lv_len TYPE i.
      DATA lv_off TYPE i.

    IF val IS INITIAL.
      RETURN.
    ENDIF.

    " only a value that starts with `$` or `{`, or an .eB/.eBP/.eF event
    " expression, is a candidate - every other value is string data
    " The three names as they are written: a pattern comparison (NP) does
    " not tell `.eB(` from `.eb(` or `.EB(`, and a text argument that merely
    " looks like one went into the handler unquoted
    " The first character decides for nearly every argument - all three
    " names start with a dot, so nothing else is searched for them
    IF val(1) <> `$` AND val(1) <> `{`
        AND ( val(1) <> `.`
              OR ( find( val = val
                         sub = `.eB(` ) <> 0
                   AND find( val = val
                             sub = `.eBP(` ) <> 0
                   AND find( val = val
                             sub = `.eF(` ) <> 0 ) ).
      RETURN.
    ENDIF.

    " a message template that starts with a bare positional placeholder
    " ({0}, {1}, ... - either immediately closed {0} or a conditional
    " {0?a:b}) is a plain string, not a binding or object literal, so it must
    " still be quoted - the `{`-raw exception is only for real
    " bindings/object literals like {/PATH} or {..}. {0/field} (relative
    " binding) keeps a `/` after the digits and is therefore not matched, so
    " it stays raw. A plain digit scan, not a regex: this runs once
    " per binding argument of every _event( ) on every render, and a POSIX
    " regex would be compiled on each of those calls
    IF val(1) = `{`.
      lv_len = strlen( val ).
      lv_off = 1.
      WHILE lv_off < lv_len AND val+lv_off(1) CO `0123456789`.
        lv_off = lv_off + 1.
      ENDWHILE.
      IF lv_off > 1 AND lv_off < lv_len
          AND ( val+lv_off(1) = `?` OR val+lv_off(1) = `}` ).
        RETURN.
      ENDIF.
    ENDIF.

    " the raw value is spliced into the handler expression UI5 parses, and
    " a brace that does not close - a lone `{`, a truncated `{0`, text a
    " user typed - broke the parse of the WHOLE expression, so the wire
    " never fired. What does not balance is no binding and no expression
    result = /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( val ).

  ENDMETHOD.

ENDCLASS.
