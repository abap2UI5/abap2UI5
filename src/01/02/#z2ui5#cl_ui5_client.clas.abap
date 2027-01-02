CLASS /z2ui5/cl_ui5_client DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_client.

    DATA mo_action TYPE REF TO /z2ui5/cl_ui5_action.

    METHODS constructor
      IMPORTING
        action TYPE REF TO /z2ui5/cl_ui5_action.

  PROTECTED SECTION.
    DATA mo_srv_bind  TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA mo_srv_event TYPE REF TO /z2ui5/cl_ui5_srv_event.
    DATA mo_frontend  TYPE REF TO /z2ui5/cl_ui5_frontend.

    " Memo of get( )'s FLP startupParameters slice. The parameters are part
    " of the parsed request, immutable for the whole roundtrip - while get( )
    " is called once per lifecycle question an app asks - so the node-table
    " walk in get( ) runs once and every later call copies the memo. The
    " _s_nav-check_call/check_leave fields of the same structure stay LIVE
    " per call on purpose: they answer for actions the app queued since.
    DATA mt_comp_params     TYPE /z2ui5/if_client=>ty_t_name_value.
    DATA mv_comp_params_set TYPE abap_bool.

    METHODS nav_app_set_id
      IMPORTING
        app           TYPE REF TO /z2ui5/if_app
      RETURNING
        VALUE(result) TYPE string.

    METHODS get_if_app
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_app.

    " The val (or tab) of a _bind*( ) call as the data reference the bind
    " service works on: the data itself, or a data reference TO it - REF #( ),
    " an attribute TYPE REF TO data. A reference is bound as what it points
    " to, because REF #( val ) of it would hand the model the reference
    " variable, which it refuses (NO DATA REFERENCES FOR BINDING ALLOWED).
    " One place for val and tab of _bind( ) - _bind_path( ) delegates to it -
    " so the whole family takes both forms alike. Unwraps ONE level: a reference to a reference is what the
    " model refuses next, as before
    METHODS val_as_data_ref
      IMPORTING
        val           TYPE data
      RETURNING
        VALUE(result) TYPE REF TO data.
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_client IMPLEMENTATION.


  METHOD constructor.

    mo_action = action.
    CREATE OBJECT mo_srv_bind EXPORTING APP = mo_action->mo_app.
    CREATE OBJECT mo_srv_event.
    CREATE OBJECT mo_frontend EXPORTING ACTION = mo_action.

  ENDMETHOD.


  METHOD /z2ui5/if_client~follow_up_action.
    DATA temp153 TYPE string.
    DATA temp154 TYPE string.
    DATA lv_arg LIKE temp153.
        DATA temp155 TYPE /z2ui5/if_ui5_types=>ty_s_nav-set_hash_listener.
        DATA lv_flag TYPE string.
        DATA temp5 TYPE xsdboolean.

    " The five navigation branches of the CASE below configure how the
    " browser URL has to look after this roundtrip. Router derives ONE
    " outcome from all of them together, so they are collected here and
    " leave as the options of the one NAV section main_end( ) writes -
    " never as actions of their own, which would make the router run
    " several times and fight over the same hash.
    "
    " the WIRED form first: `v = client->follow_up_action( ... )` in a view
    " attribute asks for an event wire and nothing else. The navigation
    " options below are roundtrip actions; wired, they would set their
    " ms_next fields as a side effect of BUILDING the view and hand the
    " attribute an empty string. The transpiler passes the returning slot
    " only to a call whose result is used (since @abaplint/transpiler
    " 2.13.81), so test_follow_up_action_wired pins this branch in the Node
    " run as well.
    IF result IS SUPPLIED.
      result = mo_srv_event->get_event_client( val   = val
                                               view  = view
                                               t_arg = t_arg ).
      RETURN.
    ENDIF.

    CLEAR temp153.
    READ TABLE t_arg INTO temp154 INDEX 1.
    IF sy-subrc = 0.
      temp153 = temp154.
    ENDIF.
    lv_arg = temp153.

    CASE val.
      WHEN /z2ui5/if_client=>cs_event-hash_routing.
        " the mode is remembered on the app ( z2ui5_cl_ui5_app_cont->mv_nav_mode )
        " and re-sent when the frontend may not still hold it - main_end gates
        " the re-send on the nav_mode_sent latch; an app called via
        " nav_app_call inherits it, and a draft restored later still knows how
        " it was routed
        " upper-cased at the one write point: the frontend upper-cases the
        " mode before it compares, the backend compares it as written
        " against cs_nav_mode (check_nav_app_call, the sticky main_end_save
        " branch) - otherwise `keep` would switch routing on in the browser
        " and leave it off on the server
        lv_arg = to_upper( lv_arg ).
        IF lv_arg IS INITIAL.
          lv_arg = /z2ui5/if_client=>cs_nav_mode-keep.
        ENDIF.
        mo_action->ms_next-s_nav-set_nav_routing = lv_arg.
        mo_action->mo_app->mv_nav_mode           = lv_arg.
        RETURN.

      WHEN /z2ui5/if_client=>cs_event-hash_set.
        " the wire value is SET_PUSH_STATE, not the event's own name - see
        " the note on cs_event
        mo_action->ms_next-s_nav-set_push_state = lv_arg.
        RETURN.

      WHEN /z2ui5/if_client=>cs_event-hash_replace.
        " HashChanger#replaceHash: the same write as hash_set, minus the
        " history entry - the router's navTo( ..., true )
        mo_action->ms_next-s_nav-hash_replace = lv_arg.
        RETURN.

      WHEN /z2ui5/if_client=>cs_event-hash_attach_changed.
        " app-owned hash routing: the event name registered for hash changes.
        " Empty on the wire means "no change", so an unregister (no t_arg)
        " travels as a single space - the app_state_set_active encoding. Not
        " remembered on the app: the registration dies with an app switch,
        " and an app asserts it in view_display( ), so every render carries it
        IF lv_arg IS INITIAL.
          temp155 = ` `.
        ELSE.
          temp155 = lv_arg.
        ENDIF.
        mo_action->ms_next-s_nav-set_hash_listener = temp155.
        RETURN.

      WHEN /z2ui5/if_client=>cs_event-app_state_set_active.
        " an empty argument list switches it ON, and so does a first
        " argument `X` (abap_true) - anything else switches it off: abap_false
        " in a string_table is the EMPTY string, which the former test
        " `lv_arg <> ` `` read as ON. The single space an app wrote for
        " `false` before still means off
        lv_flag = to_upper( condense( lv_arg ) ).
        temp5 = boolc( lines( t_arg ) = 0
OR lv_flag = `X`
OR lv_flag = `TRUE` ).
        /z2ui5/if_client~app_state_set_active( temp5 ).
        RETURN.

      WHEN /z2ui5/if_client=>cs_event-start_timer
          OR /z2ui5/if_client=>cs_event-stop_timer.
        " the app takes the one timer slot over itself: the declaration of
        " timer_set( ) goes, and so does the record of what was sent for it -
        " the browser's slot holds this action now, and main_end_timer must
        " neither stop it nor arm the declared one over it. Queued below as
        " ever
        CLEAR: mo_action->mo_app->ms_timer,
               mo_action->mo_app->ms_timer_sent.
    ENDCASE.

    " a frontend event travels as pure data - a JSON array built and escaped
    " entirely in ABAP. There is no code form: a raw JavaScript val is not
    " run, it arrives as an event name the frontend does not know
    mo_frontend->queue_app_event( val   = val
                                  view  = view
                                  t_arg = t_arg ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~check_on_event.
      DATA temp6 TYPE xsdboolean.
      DATA temp7 TYPE xsdboolean.

    IF val IS NOT INITIAL.
      temp6 = boolc( mo_action->ms_actual-event = val ).
      result = temp6.
    ELSE.
      temp7 = boolc( mo_action->ms_actual-event IS NOT INITIAL ).
      result = temp7.
    ENDIF.

  ENDMETHOD.


  METHOD /z2ui5/if_client~get.
    DATA temp8 TYPE xsdboolean.
    DATA temp9 TYPE xsdboolean.
        DATA lo_comp LIKE mo_action->mo_handler->ms_request-s_front-o_comp_data.
        DATA lo_params TYPE REF TO /z2ui5/if_ui5_ajs.
        DATA temp156 LIKE LINE OF lo_params->mt_json_tree.
        DATA lr_comp LIKE REF TO temp156.
          DATA temp157 TYPE /z2ui5/if_client=>ty_s_name_value.

    CLEAR result.
    result-event = mo_action->ms_actual-event.
    result-check_launchpad_active = mo_action->mo_handler->ms_request-s_control-check_launchpad.
    result-t_event_arg = mo_action->ms_actual-t_event_arg.
    MOVE-CORRESPONDING mo_action->mo_app->ms_draft TO result-s_draft.
    result-check_on_navigated = mo_action->ms_actual-check_on_navigated.
    MOVE-CORRESPONDING mo_action->mo_handler->ms_request-s_front TO result-s_config.
    result-s_device = mo_action->mo_handler->ms_request-s_front-s_device.
    result-s_focus = mo_action->mo_handler->ms_request-s_front-s_focus.
    result-s_scroll = mo_action->mo_handler->ms_request-s_front-s_scroll.
    result-s_ui5 = mo_action->mo_handler->ms_request-s_front-s_ui5.
    result-r_event_data = mo_action->ms_actual-r_data.
    result-t_model_skipped = mo_action->ms_actual-t_model_skipped.
    temp8 = boolc( mo_action->ms_next-o_app_call IS NOT INITIAL ).
    result-_s_nav-check_call = temp8.
    temp9 = boolc( mo_action->ms_next-o_app_leave IS NOT INITIAL ).
    result-_s_nav-check_leave = temp9.

    " the slice/walk below runs at most ONCE per roundtrip: the component
    " data is part of the parsed request and cannot change until the next
    " one, so the first get( ) fills the memo - including the common
    " memoized-empty case (no FLP, no parameters) - and every later call
    " only copies it
    IF mv_comp_params_set = abap_true.
      result-t_comp_params = mt_comp_params.
      RETURN.
    ENDIF.
    mv_comp_params_set = abap_true.

    TRY.

        " the request carries the data on the page load's first roundtrip;
        " every later one keeps it in the session as a string, parsed here
        " on demand - not in session_merge for a reader that may never come
        " (z2ui5_if_ui5_types=>ty_s_request-s_front-o_comp_data)
        lo_comp = mo_action->mo_handler->ms_request-s_front-o_comp_data.
        IF lo_comp IS NOT BOUND
            AND mo_action->mo_app->ms_session-comp_data IS NOT INITIAL.
          lo_comp = /z2ui5/cl_ui5_ajs=>parse( mo_action->mo_app->ms_session-comp_data ).
        ENDIF.
        IF lo_comp IS NOT BOUND.
          RETURN.
        ENDIF.
        lo_params = lo_comp->slice( `/startupParameters/` ).

        IF lo_params IS NOT BOUND.
          RETURN.
        ENDIF.
        " FLP startupParameters arrive as one ARRAY per parameter name
        " ({"foo":["bar"], ...}), and the names are the launchpad tile's own -
        " unknowable here, so no typed to_abap mapping can collect them. The
        " node table is walked directly instead: the array ELEMENT nodes are
        " the ones whose name is their array index, and `name = '1'` picks
        " each parameter's first value (the FLP convention; further array
        " entries of a multi-value parameter are deliberately dropped). The
        " element's path is `/foo/` - the parameter name between two slashes,
        " which the two shifts below strip off. AJSON writes a `/` INSIDE a
        " name as a tab in the path (`/CWM/XCWMAT`, a namespaced field) - it
        " is turned back, or the parameter is found under no name at all.
        LOOP AT lo_params->mt_json_tree                 "#EC CI_SORTSEQ
             REFERENCE INTO lr_comp
             WHERE name = `1`.

          CLEAR temp157.
          temp157-n = replace( val = shift_left( val = shift_right( val = lr_comp->path sub = `/` ) sub = `/` ) sub = /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab with = `/` occ = 0 ).
          temp157-v = lr_comp->value.
          INSERT temp157 INTO TABLE mt_comp_params.
        ENDLOOP.
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

    result-t_comp_params = mt_comp_params.

  ENDMETHOD.


  METHOD /z2ui5/if_client~get_start_param.

    " what the seven copies of "url_param_get( s_config-search ), else
    " t_comp_params, else ..." in the apps of one installation did, once:
    " the first source that has the parameter with a value - the order is
    " the one the interface documents
    DATA lv_name TYPE string.
    DATA ls_get TYPE /z2ui5/if_client=>ty_s_get.
    DATA temp158 LIKE LINE OF ls_get-t_comp_params.
    DATA lr_param LIKE REF TO temp158.
    DATA lv_shell TYPE string.
    lv_name = /z2ui5/cl_ui5_util_context=>c_trim_lower( name ).
    IF lv_name IS INITIAL.
      RETURN.
    ENDIF.
    ls_get = /z2ui5/if_client~get( ).

    " 1. the URL query - url_param_get_tab unpacks sap-startup-params and
    " lower-cases the names
    result = /z2ui5/cl_ui5_util_context=>url_param_get( val = lv_name
                                                       url = ls_get-s_config-search ).
    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.

    " 2. the launchpad startupParameters, under the tile's own spelling
    LOOP AT ls_get-t_comp_params REFERENCE INTO lr_param.
      IF /z2ui5/cl_ui5_util_context=>c_trim_lower( lr_param->n ) = lv_name
          AND lr_param->v IS NOT INITIAL.
        result = lr_param->v.
        RETURN.
      ENDIF.
    ENDLOOP.

    " 3. the query of the launchpad intent - the shell's part of the hash
    " (`#Object-action?p=v&/app-route`). A raw location hash: a bare
    " intent without the separator is all shell
    lv_shell = /z2ui5/cl_ui5_handler=>hash_get_shell_part( iv_hash            = ls_get-s_config-hash
                                                               check_bare_is_shell = abap_true ).
    IF lv_shell CS `?`.
      result = /z2ui5/cl_ui5_util_context=>url_param_get( val = lv_name
                                                         url = lv_shell ).
    ENDIF.

  ENDMETHOD.


  METHOD /z2ui5/if_client~get_event.

    result = mo_action->ms_actual-event.

  ENDMETHOD.


  METHOD /z2ui5/if_client~get_event_arg.

    DATA temp159 TYPE string.
    DATA temp160 TYPE string.
    CLEAR temp159.
    READ TABLE mo_action->ms_actual-t_event_arg INTO temp160 INDEX v.
    IF sy-subrc = 0.
      temp159 = temp160.
    ENDIF.
    result = temp159.

  ENDMETHOD.


  METHOD /z2ui5/if_client~get_app.
      DATA lo_app TYPE REF TO /z2ui5/cl_ui5_app_cont.
      DATA temp161 TYPE REF TO /z2ui5/if_app.

    " get( )-s_draft-id is the id minted for THIS roundtrip - its draft is
    " written only when the roundtrip ends, so loading it raised
    " NO_DRAFT_ENTRY... for an id the interface lists. It names the running
    " app, which is what it answers now
    IF id IS INITIAL OR id = mo_action->mo_app->ms_draft-id.
      result = get_if_app( ).
    ELSE.
      lo_app = /z2ui5/cl_ui5_app_cont=>db_load( id ).
      temp161 ?= lo_app->mo_app.
      result = temp161.
    ENDIF.

  ENDMETHOD.


  METHOD /z2ui5/if_client~message_box_display.

    mo_frontend->msg_box( text             = text
                          type             = type
                          title            = title
                          styleclass       = styleclass
                          onclose          = onclose
                          actions          = actions
                          emphasizedaction = emphasizedaction
                          initialfocus     = initialfocus
                          details          = details
                          icon             = icon ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~message_toast_display.

    mo_frontend->msg_toast( text     = text
                            duration = duration
                            onclose  = onclose ).

  ENDMETHOD.


  METHOD nav_app_set_id.

    IF app IS NOT BOUND.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = `NAV_APP_TARGET_NOT_BOUND - the app passed to nav_app_call/nav_app_leave is not bound`.
    ENDIF.

    IF app->id_app IS INITIAL.
      app->id_app = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    ENDIF.
    result = app->id_app.

  ENDMETHOD.


  METHOD /z2ui5/if_client~nav_app_call.

    " validated first: a NAV_APP_TARGET_NOT_BOUND an app catches must not
    " leave an earlier valid call overwritten with the unbound target
    result = nav_app_set_id( app ).
    mo_action->ms_next-o_app_call = app.

    " after nav_app_set_id( ), which raises for an unbound target: a call
    " that does not happen must not replace the tag. Written on the CALLER's
    " container, which the hop saves - see mv_nav_tag there
    mo_action->mo_app->mv_nav_tag = tag.
    mo_action->ms_next-keep_messages = keep_messages.

  ENDMETHOD.


  METHOD /z2ui5/if_client~nav_app_leave.
          DATA lx_prev TYPE REF TO cx_root.

    IF app IS NOT SUPPLIED.
      TRY.
          app = /z2ui5/if_client~get_app( mo_action->mo_app->ms_draft-id_prev_app_stack ).
        CATCH cx_root INTO lx_prev.
          " a caller draft that is there and does not restore (its class
          " changed under it) is no expiry: told as one, the cause - which
          " attribute, which source position - was lost and the stack dropped
          IF mo_action->mo_app->ms_draft-id_prev_app_stack IS NOT INITIAL
              AND /z2ui5/cl_ui5_srv_draft=>get_instance( )->check_exists(
                      mo_action->mo_app->ms_draft-id_prev_app_stack ) = abap_true.
            RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
              EXPORTING
                val      = |APP_STATE_RESTORE_ERROR - the draft { mo_action->mo_app->ms_draft-id_prev_app_stack } | &&
                           |of the calling app exists but could not be restored|
                previous = lx_prev.
          ENDIF.
          " the caller's hop-time draft was purged by cleanup( ) while THIS
          " app stayed in use (every click refreshes this app's row, never
          " the one saved at the hop, and any cold start sweeps the old
          " rows): uncaught, the leave raises NO_DRAFT_ENTRY out of the whole
          " roundtrip - the fatal overlay for pressing Back. There is
          " nothing to go back to, so the stack is dropped, the
          " user is told, and the roundtrip ends on this app the way a root
          " leave does (main_process ends a leave with nothing on the stack)
          CLEAR mo_action->mo_app->ms_draft-id_prev_app_stack.
          /z2ui5/if_client~message_toast_display( `Previous app state expired - there is nothing to go back to` ).
          app = get_if_app( ).
      ENDTRY.
    ENDIF.

    " validated first, as in nav_app_call
    result = nav_app_set_id( app ).
    mo_action->ms_next-o_app_leave = app.
    mo_action->ms_next-next_event  = event.
    mo_action->ms_next-keep_messages = keep_messages.

    " IS SUPPLIED (not IS NOT INITIAL) so an intentionally empty return
    " value still reaches the previous app (https://github.com/abap2UI5/abap2UI5/issues/2404)
    IF r_data IS SUPPLIED.
      mo_action->ms_next-r_data = /z2ui5/cl_ui5_util_context=>conv_copy_ref_data( r_data ).
    ENDIF.

  ENDMETHOD.


  METHOD /z2ui5/if_client~nest2_view_destroy.

    mo_frontend->slot_destroy( /z2ui5/if_client=>cs_view-nested2 ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~nest2_view_display.

    mo_frontend->slot_display( slot           = /z2ui5/if_client=>cs_view-nested2
                               xml            = val
                               id             = id
                               method_insert  = method_insert
                               method_destroy = method_destroy ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~nest_view_destroy.

    mo_frontend->slot_destroy( /z2ui5/if_client=>cs_view-nested ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~nest_view_display.

    mo_frontend->slot_display( slot           = /z2ui5/if_client=>cs_view-nested
                               xml            = val
                               id             = id
                               method_insert  = method_insert
                               method_destroy = method_destroy ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~popover_destroy.

    mo_frontend->slot_destroy( /z2ui5/if_client=>cs_view-popover ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~popover_display.

    mo_frontend->slot_display( slot       = /z2ui5/if_client=>cs_view-popover
                               xml        = xml
                               open_by_id = by_id ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~popup_destroy.

    mo_frontend->slot_destroy( /z2ui5/if_client=>cs_view-popup ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~popup_display.

    mo_frontend->slot_display( slot = /z2ui5/if_client=>cs_view-popup
                               xml  = val ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~view_destroy.

    mo_frontend->slot_destroy( /z2ui5/if_client=>cs_view-main ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~view_display.

    " The way back is recognized, not asked for: a roundtrip that returned to
    " its caller through nav_app_leave( ) carries check_nav_back (see
    " z2ui5_cl_ui5_action=>factory_stack_leave), and travels as navBack. It
    " is kept apart from transition_back, the app's OWN way back between its
    " screens: the frontend plays navBack only when the page on screen
    " belongs to another app instance, transition_back always. The browser
    " Back button is the frontend's to recognize (core/Router.js).
    DATA lv_nav_back LIKE mo_action->ms_actual-check_nav_back.
    DATA lv_instance TYPE string.
    lv_nav_back = mo_action->ms_actual-check_nav_back.

    " The app INSTANCE the view belongs to - what that comparison reads. An
    " app that never took the MAIN slot, a popup-as-app (the shape of every
    " built-in popup), leaves its caller's page on screen, and the return
    " from it must not animate that page away from itself. Minted only where
    " a transition is in play, so a plain display sends what it always did.
    lv_instance = ``.
    IF transition IS NOT INITIAL OR transition_back = abap_true OR lv_nav_back = abap_true.
      lv_instance = nav_app_set_id( get_if_app( ) ).
    ENDIF.

    mo_frontend->slot_display( slot                          = /z2ui5/if_client=>cs_view-main
                               xml                           = val
                               switch_default_model_path     = switch_default_model_path
                               switch_default_model_anno_uri = switch_default_model_anno_uri
                               transition                    = transition
                               transition_back               = transition_back
                               nav_back                      = lv_nav_back
                               app_instance                  = lv_instance ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~_bind.

    " omit_initial wires the framework's own ajson filter into the slot the
    " serializer evaluates (z2ui5_cl_ui5_srv_mdl_out->main_json_stringify), so
    " an initial field stays ABSENT from the model and the control keeps its
    " own default. No TRY around the construction: the two local classes
    " have no constructor that can raise
    DATA li_filter TYPE REF TO /z2ui5/if_ui5_ajs_filter.
    DATA temp162 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    IF omit_initial_paths IS NOT INITIAL.
      " scoped: only the listed columns are dropped when initial, so a
      " boolean that must send abap_false survives
      CREATE OBJECT li_filter TYPE lcl_initial_paths_filter EXPORTING IT_PATHS = omit_initial_paths.
    ELSEIF omit_initial = abap_true.
      " NOT ajson's create_empty_filter (the vendored copy does not carry
      " it, see lcl_empty_filter_keep_rows): that one also drops a table
      " ROW whose fields are all initial, which reindexes the client array
      " against the backend table and corrupts the write-back (whole-table
      " and __delta) - see the local class
      CREATE OBJECT li_filter TYPE lcl_empty_filter_keep_rows.
    ENDIF.

    " val and tab take the data or a data reference to it - see val_as_data_ref
    CLEAR temp162.
    temp162-path_only = path.
    temp162-custom_filter = li_filter.
    temp162-tab = val_as_data_ref( tab ).
    temp162-tab_index = tab_index.
    temp162-switch_default_model = switch_default_model.
    temp162-check_json = json.
    result = mo_srv_bind->main( val    = val_as_data_ref( val )
                                config = temp162 ).

  ENDMETHOD.


  METHOD val_as_data_ref.

    IF /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( val ) <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
      result = /z2ui5/cl_ui5_util_context=>conv_get_as_data_ref( val ).
      RETURN.
    ENDIF.

    result ?= val.
    " fail here, with the method's name: describe_by_data_ref on an unbound
    " reference dumps in the model service, far from the _bind( ) that
    " passed it - an attribute TYPE REF TO data that no CREATE DATA has
    " filled yet is the usual way to get here
    IF result IS INITIAL.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = `BINDING_ERROR - the data reference passed to _bind( ) is initial - create the data or point the reference at an attribute before binding it`.
    ENDIF.

  ENDMETHOD.


  METHOD /z2ui5/if_client~_bind_path.

    " delegate instead of repeating the _bind( ) call: one behaviour, so the
    " two spellings can never drift apart. Deliberately no further
    " parameters - see the interface.
    result = /z2ui5/if_client~_bind( val  = val
                                    path = abap_true ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~_event.

    " arg is folded into t_arg HERE, not in the event service: get_event( )
    " then sees exactly the table a caller would have written by hand, so the
    " two spellings cannot produce different wires. IS SUPPLIED rather than
    " IS NOT INITIAL - an argument passed as empty on purpose is a filled
    " slot, and dropping it would shift every following position.
    DATA lt_arg LIKE t_arg.
      DATA temp163 LIKE LINE OF lt_arg.
    lt_arg = t_arg.
    IF arg IS SUPPLIED.
      temp163 = arg.
      INSERT temp163 INTO TABLE lt_arg.
    ENDIF.

    result = mo_srv_event->get_event( val   = val
                                      t_arg = lt_arg
                                      s_cnt = s_ctrl ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~hash_set.

    " same field the cs_event-hash_set branch of follow_up_action writes -
    " the typed method just skips the string-argument detour
    mo_action->ms_next-s_nav-set_push_state = val.

  ENDMETHOD.


  METHOD /z2ui5/if_client~hash_replace.

    " HashChanger#replaceHash - hash_set minus the history entry
    mo_action->ms_next-s_nav-hash_replace = val.

  ENDMETHOD.


  METHOD /z2ui5/if_client~app_state_set_active.

    " The app state is KEEP routing since 2026-12-14: the URL carries
    " '#/app/<CLASS>/<DRAFT>', the route the router writes and restores, and
    " there is no hash format of its own any more (the former
    " '#/z2ui5-xapp-state=<DRAFT>' was removed the same day). Set
    " here the way follow_up_action( cs_event-hash_routing ) sets it - the
    " mode is remembered on the app and re-sent by main_end_nav.
    " mv_app_state_active stays for what KEEP routing alone does not do: the
    " chain of an app-state app is not pruned (z2ui5_cl_ui5_app_cont=>db_save),
    " because every URL it handed out names a draft a bookmark may hold
    DATA temp164 TYPE string.
    DATA lv_mode LIKE temp164.
    IF val = abap_true.
      temp164 = /z2ui5/if_client=>cs_nav_mode-keep.
    ELSE.
      temp164 = /z2ui5/if_client=>cs_nav_mode-default.
    ENDIF.
    lv_mode = temp164.
    mo_action->ms_next-s_nav-set_nav_routing = lv_mode.
    mo_action->mo_app->mv_nav_mode           = lv_mode.
    mo_action->mo_app->mv_app_state_active   = val.

  ENDMETHOD.


  METHOD /z2ui5/if_client~app_state_get_href.

    " The absolute link to the CURRENT app state, composed the way the
    " frontend's Router.hrefFor builds it - from the browser's OWN location
    " (origin/pathname/search ride with the requests and are session-merged)
    " plus this roundtrip's draft id. Inside the FLP the shell owns the front
    " of the hash - keeping that shell part is what makes the link land in
    " this app instead of on the launchpad home page. The split itself lives
    " in ONE backend place, next to its app-part half (see
    " z2ui5_cl_ui5_handler=>hash_get_shell_part, which mirrors
    " Router.splitHash) - never re-implement it here.
    DATA lr_front LIKE REF TO mo_action->mo_handler->ms_request-s_front.
    DATA lv_state TYPE string.
    DATA lv_shell TYPE string.
    DATA temp165 TYPE string.
    GET REFERENCE OF mo_action->mo_handler->ms_request-s_front INTO lr_front.
    " the KEEP route of this app and draft - 'app/<CLASS>/<DRAFT>', the
    " pattern Router.patternFor writes and Router.startRoute restores (a
    " namespaced class keeps its slashes: 'app//NS/CL_X/<DRAFT>'). Until
    " 2026-12-14 the link was 'z2ui5-xapp-state=<DRAFT>', a format of its own
    lv_state = |app/{ /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( mo_action->mo_app->mo_app ) }/{ mo_action->mo_app->ms_draft-id }|.
    " the link outlives this session: pruning the chain (draft_keep_per_chain)
    " must keep the draft it names. On the app, so it is in the draft this
    " roundtrip writes - which also makes the state differ from the draft
    " the roundtrip continued, so an unchanged timer tick that hands out a
    " link still writes the draft the link names (main_end_reuse)
    mo_action->mo_app->draft_keep( mo_action->mo_app->ms_draft-id ).

    " check_bare_is_shell: s_front-hash is the RAW location hash, so a bare
    " '#So-action' (FLP intent, no app part yet) is all shell - without it
    " the composed link would be FLP-URL#/state, which the launchpad cannot
    " route back into this app
    lv_shell = /z2ui5/cl_ui5_handler=>hash_get_shell_part(
                         iv_hash             = lr_front->hash
                         check_bare_is_shell = abap_true ).

    IF lv_shell IS INITIAL.
      temp165 = |{ lr_front->origin }{ lr_front->pathname }{ lr_front->search }#/{ lv_state }|.
    ELSE.
      temp165 = |{ lr_front->origin }{ lr_front->pathname }{ lr_front->search }#{ lv_shell }&/{ lv_state }|.
    ENDIF.
    result = temp165.

  ENDMETHOD.


  METHOD /z2ui5/if_client~set_session_stateful.
    DATA temp166 TYPE /z2ui5/if_ui5_types=>ty_s_http_res-s_stateful-active.
    DATA temp10 TYPE xsdboolean.

    " a platform without a stateful session (ABAP Cloud - see
    " mv_session_stateless_only on the handler): the switch-on is dropped
    " HERE, not only where the server would be told. With the flag up
    " main_end_save writes no draft, and the next event of the app - served
    " by a fresh session there - asked for a draft nobody wrote: "session
    " expired" on the second roundtrip. Left down, the app runs stateless,
    " which is what the platform gives it. A switch-off passes: it only
    " ever says what is already true there
    IF val = abap_true AND mo_action->mo_handler->mv_session_stateless_only = abap_true.
      RETURN.
    ENDIF.

    " no early return on the container's own flag: after a hop the called
    " app runs in a fresh container whose flag is down even in a stateful
    " session, and its switch-off was ignored - the session stayed pinned
    IF val = abap_true.
      temp166 = 1.
    ELSE.
      temp166 = 0.
    ENDIF.
    mo_action->ms_next-s_stateful-active = temp166.
    mo_action->mo_app->mv_check_sticky = val.

    " switched says "the state at the END of this roundtrip differs from the
    " state at its START", and z2ui5_cl_ui5_http_handler=>set_response calls
    " the server's set_session_stateful only then - while `active` always
    " carries the final state. Two calls in one roundtrip (on, then off)
    " cancel out to abap_false. The start state is the REQUEST's
    " (mv_check_sticky_start), not this container's: over a nav hop the
    " called app runs in a fresh container, so a toggle guarded by the
    " container's own mv_check_sticky would let app A switching on and app B
    " switching on in the same roundtrip toggle back to abap_false - the
    " session would never go stateful, B would still be marked sticky, its
    " draft never saved, and the next click a NO_DRAFT_ENTRY 500
    temp10 = boolc( val <> mo_action->mv_check_sticky_start ).
    mo_action->ms_next-s_stateful-switched = temp10.

  ENDMETHOD.


  METHOD /z2ui5/if_client~check_app_prev_stack.

    DATA temp11 TYPE xsdboolean.
    temp11 = boolc( mo_action->mo_app->ms_draft-id_prev_app_stack IS NOT INITIAL ).
    result = temp11.

  ENDMETHOD.


  METHOD /z2ui5/if_client~check_on_init.

    DATA temp12 TYPE xsdboolean.
    temp12 = boolc( mo_action->mo_app->mv_check_initialized = abap_false ).
    result = temp12.

  ENDMETHOD.


  METHOD /z2ui5/if_client~check_on_navigated.

    result = mo_action->ms_actual-check_on_navigated.

  ENDMETHOD.


  METHOD /z2ui5/if_client~get_app_prev.

    result = /z2ui5/if_client~get_app( mo_action->mo_app->ms_draft-id_prev_app ).

  ENDMETHOD.


  METHOD /z2ui5/if_client~check_nav_pending.

    " the same two references get( )-_s_nav reads, asked without building
    " the whole ty_s_get around them
    DATA temp13 TYPE xsdboolean.
    temp13 = boolc( mo_action->ms_next-o_app_call IS NOT INITIAL
OR mo_action->ms_next-o_app_leave IS NOT INITIAL ).
    result = temp13.

  ENDMETHOD.


  METHOD /z2ui5/if_client~get_nav_tag.

    " check_nav_back is the one hop that returns to an instance restored
    " from the stack (z2ui5_cl_ui5_action=>factory_stack_leave) - the only
    " roundtrip on which the container's tag answers a call of THIS app. An
    " app that is called again later arrives with check_on_navigated as
    " well, and must not read the tag of a call it made in an earlier life
    IF mo_action->ms_actual-check_nav_back = abap_true.
      result = mo_action->mo_app->mv_nav_tag.
    ENDIF.

  ENDMETHOD.


  METHOD /z2ui5/if_client~check_on_nav_back.

    " the flag factory_stack_leave sets on the hop that returns to an
    " instance restored from its draft - the same question get_nav_tag( )
    " asks before it answers. A leave to a fresh instance, a call and every
    " start (route restore and app-state bookmark included) leave it unset
    result = mo_action->ms_actual-check_nav_back.

  ENDMETHOD.


  METHOD /z2ui5/if_client~timer_set.

    " declared, not sent: main_end_timer of the handler decides at the end
    " of the roundtrip whether the browser needs it - see
    " z2ui5_cl_ui5_app_cont->ms_timer. An empty event or no delay is no timer
    IF event IS INITIAL OR delay_ms <= 0.
      /z2ui5/if_client~timer_stop( ).
      RETURN.
    ENDIF.
    CLEAR mo_action->mo_app->ms_timer.
    mo_action->mo_app->ms_timer-event = event.
    mo_action->mo_app->ms_timer-delay_ms = delay_ms.
    mo_action->mo_app->ms_timer-no_busy = no_busy.

  ENDMETHOD.


  METHOD /z2ui5/if_client~timer_stop.

    " the STOP_TIMER goes out with this response only when the browser runs
    " the declared timer (ms_timer_sent) - see main_end_timer
    CLEAR mo_action->mo_app->ms_timer.

  ENDMETHOD.


  METHOD /z2ui5/if_client~_event_nav_app_leave.

    result = /z2ui5/if_client~_event( /z2ui5/if_ui5_types=>cs_event_nav_app_leave ).

  ENDMETHOD.


  METHOD get_if_app.

    DATA temp167 TYPE REF TO /z2ui5/if_app.
    temp167 ?= mo_action->mo_app->mo_app.
    result = temp167.

  ENDMETHOD.

ENDCLASS.
