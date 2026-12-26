CLASS /z2ui5/cl_ui5_handler DEFINITION PUBLIC.

  PUBLIC SECTION.
    DATA mo_action       TYPE REF TO /z2ui5/cl_ui5_action.
    DATA mv_request_json TYPE string.
    DATA mv_model_patch  TYPE string.
    DATA ms_request      TYPE /z2ui5/if_ui5_types=>ty_s_request.
    DATA ms_response     TYPE /z2ui5/if_ui5_types=>ty_s_response.
    DATA mv_response     TYPE string.

    " whether THIS request runs in a stateful (sticky) session - set by
    " z2ui5_cl_ui5_http_handler=>_http_post before main( ): true for the
    " handler it kept across requests, false for one built for the request.
    " A draft restored into a session that is NOT stateful (F5, a bookmark, a
    " new tab - no context id travels) carries the persisted mv_check_sticky
    " of the session it was saved in; left standing, every later
    " set_session_stateful( abap_true ) of the app is a no-op (the flag
    " already says so) and the session is never switched - the app believes
    " it is stateful and is not. The two factories that load a draft read
    " this and drop the flag when it is false. PUBLIC because both the HTTP
    " handler and z2ui5_cl_ui5_action reach it - neither is a friend
    DATA mv_session_sticky TYPE abap_bool.

    " whether the platform this request is served on HAS a stateful session
    " at all - set by z2ui5_cl_ui5_http_handler=>_http_post, the one place
    " that knows the server. ABAP Cloud has none: the released HTTP
    " interface offers no switch, z2ui5_cl_ui5_util_http=>
    " set_session_stateful does nothing there and every request lands in a
    " fresh session. set_session_stateful( abap_true ) of an app is dropped
    " while this is up (z2ui5_cl_ui5_client), so the app runs stateless
    " instead of sticky without a session. Down everywhere else, and for
    " the test harness (z2ui5_cl_ui5_headless), which keeps the handler
    " itself and so has a stateful session on any platform
    DATA mv_session_stateless_only TYPE abap_bool.

    " the app INSTANCE a first start runs, in place of a new instance of
    " the class the request names - set by z2ui5_cl_ui5_headless->request(
    " app ) only (the core's tests and the harness z2ui5_cl_ui5_test go
    " through it), which hands in an app its test has prepared. Never set
    " from a request: a request names a class, and app_create checks that
    " name before anything is created. Bound, it
    " makes a request without a draft id a first start (main_begin) whether
    " or not the request names an app - the harness names none, a local test
    " class has no name a URL could carry
    DATA mo_app_start TYPE REF TO /z2ui5/if_app.

    METHODS constructor
      IMPORTING
        val TYPE string.

    METHODS main
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_types=>ty_s_http_res.

    "! The request of a KEPT handler failed: put back what it started with.
    "! A kept handler answers the NEXT request from whatever action it
    "! holds when this one ends. main( ) replaces the action on every nav
    "! hop, so an exception mid-hop would leave the CALLED app's action in
    "! place - the next request (factory_by_frontend ignores the id while
    "! the sticky container holds an app) would run against an app the
    "! frontend never saw, with the state main( ) had left it in. The action
    "! the request started with is put back and its queues cleared; the
    "! app's own state stays what main( ) made of it, like in any stateful
    "! ABAP session.
    "! The sticky flag the app may have switched in this roundtrip
    "! (set_session_stateful) goes back to the request's start state too:
    "! the switch is applied to the ICF session only on the 200 path, so
    "! after a 500 the session is still stateful while a flag left at
    "! abap_false would let the host drop the handler - the next event then
    "! ran on a fresh stateless handler against a draft that was never
    "! written.
    "! Called from a CLEANUP block by whoever keeps handlers
    "! (z2ui5_cl_ui5_http_handler=>_http_post, z2ui5_cl_ui5_headless), so it
    "! raises nothing
    METHODS session_roll_back
      IMPORTING
        io_action_before TYPE REF TO /z2ui5/cl_ui5_action.

    "! Whether the host keeps this handler for the next request - the app
    "! the answered action holds asked for a stateful session. No app (a
    "! request that failed before one was there) is no session
    METHODS check_session_keep
      RETURNING
        VALUE(result) TYPE abap_bool.

    METHODS request_json_to_abap
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_types=>ty_s_request.

    " The launchpad's part of a browser hash - public because
    " z2ui5_cl_ui5_client->app_state_get_href needs it. What a hash asks an
    " app START to restore is not read here: the frontend sends it
    " parsed, as S_FRONT.ROUTE (core/Router.js startRoute).
    " check_bare_is_shell decides the one ambiguous shape: a hash with
    " neither a leading '/' nor a '&/' separator. Coming from the FLP's
    " HashChanger the shell was already stripped, so the bare form is an app
    " hash and the canonical Router.splitHash answer is 'no shell' - the
    " default. Coming from the RAW browser location (s_front-hash) the bare
    " form is a launchpad intent, i.e. ALL shell - those callers pass
    " abap_true. The caller knows its input's provenance; this parameter is
    " what keeps that knowledge from becoming a second split implementation
    CLASS-METHODS hash_get_shell_part
      IMPORTING
        iv_hash             TYPE string
        check_bare_is_shell TYPE abap_bool DEFAULT abap_false
      RETURNING
        VALUE(result)       TYPE string.

    " The absolute URL that starts the given app class via ?app_start=,
    " composed from the browser's own location parts. Lives HERE, next to
    " the hash owners, because its one subtle decision is a hash split:
    " the app-owned part (route/app-state) must be dropped - the backend
    " prefers it over app_start, so appending it verbatim would re-open the
    " CURRENT app instead of the requested one - while the launchpad shell
    " part has to survive, or the link lands on the FLP home page.
    " (Moved out of z2ui5_cl_ui5_util_context: it knows app_start and FLP
    " hash anatomy, which is framework vocabulary the generic utility
    " catalog must not carry - see "Utilities" in AGENTS.md.)
    CLASS-METHODS app_get_url
      IMPORTING
        classname     TYPE clike
        origin        TYPE clike
        pathname      TYPE clike
        !search       TYPE clike
        hash          TYPE clike OPTIONAL
      RETURNING
        VALUE(result) TYPE string.

    " An app class name the way the framework reads it off a request:
    " trimmed, upper-cased, a percent-encoded namespace (%2Fns%2Fclass)
    " unpacked, the launchpad spelling -ns-class (a startup parameter
    " cannot carry a slash) spelled back to /ns/class. The ONE
    " normalisation - request_app_start reads every source through it and
    " z2ui5_cl_ui5_user_exit=>init_context hands the exit the same name,
    " so an exit keyed on the app sees exactly the class the handler
    " starts
    CLASS-METHODS app_start_normalize
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

  PROTECTED SECTION.

    " Everything about the failing roundtrip that only this class knows:
    " the running app, the event that was dispatched, the draft ids and the
    " request origin. Rendered as the outermost entry of the error chain.
    " Must never raise itself - it runs while an exception is being handled.
    METHODS request_context_info
      RETURNING
        VALUE(result) TYPE string.

    " a client-controlled value on its way into the error body, capped so
    " a crafted request cannot pad it with kilobytes of noise - the url,
    " the event name and the draft id all come off the request
    CLASS-METHODS context_info_cap
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE string.

    " the request url as it may be quoted in the error body - stripped to
    " the characters a url is made of and that cannot be read as markup or
    " close a quoted value (the reasoning is on the method)
    CLASS-METHODS context_info_url_safe
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE string.

    METHODS main_begin.

    METHODS main_loop.

    METHODS main_process
      RETURNING
        VALUE(check_go_client) TYPE abap_bool.

    METHODS main_end.
    " the URL intent of this response - routing mode and app-state hash -
    " re-asserted from what the app remembers
    METHODS main_end_nav.
    " the declarative timer of the app answering (client->timer_set): armed
    " when the browser may not run it, stopped when it was taken back
    METHODS main_end_timer.

    "! the draft save at the end of main_end - a sticky app saves only when
    "! a route or app-state link carries its draft id
    METHODS main_end_save.

    "! whether this roundtrip answers with the draft it continued instead
    "! of saving a new one - an unchanged timer tick, see the method body
    METHODS main_end_reuse
      RETURNING
        VALUE(result) TYPE abap_bool.

    " set by main_end when main_end_reuse said yes - main_end_save then
    " writes no draft
    DATA mv_draft_reused TYPE abap_bool.

    METHODS response_abap_to_json
      IMPORTING
        val           TYPE /z2ui5/if_ui5_types=>ty_s_response
      RETURNING
        VALUE(result) TYPE string.

    " upper bound for nav_app_call/nav_app_leave hops within a single
    " request - an app that navigates unconditionally in main( ) would
    " otherwise loop the work process forever. Writable instance DATA, not a
    " CONSTANTS like the event-argument limit below, because the loop-guard
    " test lowers it (ltcl_03_dispatch): the alternative is 1000 real hops,
    " each of them a draft save. Nothing in production writes it
    DATA mv_dispatch_limit TYPE i VALUE 1000.

    " how old the draft an unchanged tick answers with may get before its
    " time is renewed (main_end_save) - well below the shortest expiry the
    " exit allows (one hour)
    CONSTANTS c_reuse_touch_seconds TYPE i VALUE 300.

    " whether THIS request's body has been parsed into ms_request - see
    " main_begin and request_context_info
    DATA mv_request_parsed TYPE abap_bool.

    " upper bound for the event arguments one request may carry. The
    " frontend fills T_EVENT_ARG from the view's own argument list, so a
    " legitimate event has a handful - and every object or array argument
    " costs a slice( ) over the whole S_FRONT node table (a CP walk, the
    " sorted key cannot serve it), which made the parse quadratic in the
    " count: 50,000 `[]` entries in a 150 KB POST held a dialog work
    " process for minutes. Nothing else bounded the request's shape.
    CONSTANTS c_event_arg_limit TYPE i VALUE 100.

    " automatic model update: the snapshot of the bound values taken in
    " main_process BEFORE main( ) ran, compared in main_end. The taken flag
    " exists because an empty snapshot cannot distinguish "not taken" from
    " an app without bindings, and a snapshot is only comparable when it was
    " taken in the SAME dispatch iteration main_end responds for (a
    " nav_app_call/leave hop re-snapshots for the app that then answers).
    DATA mt_model_before       TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_snapshot.
    DATA mv_model_before_taken TYPE abap_bool.

    " The roundtrip monitor of THIS request (z2ui5_cl_ui5_srv_monitor), asked
    " once at the start of main( ), and the instants the roundtrip is measured
    " at. Unbound and initial while no monitor is installed - a system without
    " one pays the latched lookup and nothing else: no clock reading, no
    " error text, no structure
    TYPES:
      BEGIN OF ty_s_monitor_time,
        start        TYPE timestampl,
        loaded       TYPE timestampl,
        render_start TYPE timestampl,
        render_end   TYPE timestampl,
      END OF ty_s_monitor_time.
    DATA mi_monitor      TYPE REF TO /z2ui5/if_ui5_monitor.
    DATA ms_monitor_time TYPE ty_s_monitor_time.

    "! Hand this roundtrip to the monitor, if one is installed - ix_error is
    "! the exception the 500 body will render, unbound on success. Never
    "! raises: it also runs inside the CATCH block of main( )
    METHODS monitor_notify
      IMPORTING
        ix_error TYPE REF TO cx_root OPTIONAL.

    "! Drop what only the roundtrip just answered needed - a sticky handler
    "! outlives the request (see the method)
    METHODS release_roundtrip.

    "! What the monitor receives - see z2ui5_if_ui5_monitor=>ty_s_roundtrip
    METHODS monitor_roundtrip
      IMPORTING
        ix_error      TYPE REF TO cx_root OPTIONAL
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_monitor=>ty_s_roundtrip.

    "! the fields of the roundtrip that come off the request and the app -
    "! filled as far as the request got before it ended, on both paths
    METHODS monitor_request_info
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_monitor=>ty_s_roundtrip.

    "! the four durations, measured up to iv_now - a phase the request never
    "! reached stays 0, the phase it failed in ends at iv_now
    METHODS monitor_durations
      IMPORTING
        iv_now       TYPE timestampl
      CHANGING
        cs_roundtrip TYPE /z2ui5/if_ui5_monitor=>ty_s_roundtrip.

    "! the clock for the monitor - initial while none is installed
    METHODS monitor_clock
      RETURNING
        VALUE(result) TYPE timestampl.

    "! Reconcile what this request says about the browser with what the draft
    "! already knows - see the method body.
    METHODS session_merge.

    "! Derive the launchpad flag from the request's CURRENT location fields -
    "! called from session_merge, after the draft-stored location was merged
    "! back (pathname/search only travel on app-start-shaped requests).
    METHODS launchpad_derive.

    "! Write one action queue into the response JSON - each action as the
    "! real nested array it was built as.
    METHODS actions_serialize
      IMPORTING
        ajson    TYPE REF TO /z2ui5/if_ui5_ajs
        path     TYPE string
        t_action TYPE /z2ui5/if_ui5_types=>ty_t_queued_action
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    METHODS request_parse_body
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_types=>ty_s_request
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! The CONFIG block of S_FRONT - the device, the focus, the scroll
    "! positions, the UI5 build and the launchpad ComponentData - read field
    "! by field below iv_config, the path of the block in the request tree
    "! (see request_parse_body for why nothing is sliced)
    METHODS request_parse_config
      IMPORTING
        io_json   TYPE REF TO /z2ui5/if_ui5_ajs
        iv_config TYPE string
      CHANGING
        cs_front  TYPE /z2ui5/if_ui5_types=>ty_s_request-s_front
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! the OS name as z2ui5_if_client=>cs_device-os spells it
    CLASS-METHODS device_os_name
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE string.

    "! A number of the request that the app only reads as a diagnostic -
    "! the device size, the caret, a scroll offset, the browser's last
    "! roundtrip time. Initial when the node is missing, of another type,
    "! or a number type i cannot hold (see the method body)
    CLASS-METHODS request_get_int
      IMPORTING
        io_json       TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path       TYPE string
      RETURNING
        VALUE(result) TYPE i.

    "! one scroll position of S_SCROLL, iv_path naming its slot node
    METHODS scroll_pos_read
      IMPORTING
        io_json       TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path       TYPE string
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_types=>ty_s_scroll_pos.

    "! The event arguments below iv_front, the S_FRONT node of the request
    "! tree - every one of them as the string the app receives
    METHODS request_parse_event_args
      IMPORTING
        io_json       TYPE REF TO /z2ui5/if_ui5_ajs
        iv_front      TYPE string
      RETURNING
        VALUE(result) TYPE string_table
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    METHODS request_app_start
      IMPORTING
        iv_search     TYPE string
        io_comp_data  TYPE REF TO /z2ui5/if_ui5_ajs
      RETURNING
        VALUE(result) TYPE string
      RAISING
        /z2ui5/cx_ui5_ajs_error.
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_handler IMPLEMENTATION.

  METHOD request_json_to_abap.
        DATA x TYPE REF TO cx_root.
    TRY.
        result = request_parse_body( val ).

        IF result-s_front-id IS NOT INITIAL.
          RETURN.
        ENDIF.

        " What the URL hash asks this start to restore arrives PARSED, as
        " S_FRONT.ROUTE (core/Router.js startRoute) - the backend reads no
        " hash structure of its own. A route (UI5 Router style) takes
        " precedence: once a session runs with routing on, the live hash
        " '#/app/<CLASS>/<DRAFTID>' is the navigation state (browser
        " Back/Forward, bookmark, reload), while the '?app_start=' query is
        " only the initial boot value and would otherwise always win over
        " it. The route's draft restores the exact preserved app state; when
        " it is absent or expired the app starts fresh from the class.
        " Without a route the app comes from the query. The app state's link
        " is a route as well (z2ui5_if_client~app_state_get_href); its former
        " format '#/z2ui5-xapp-state=<DRAFTID>' is read no more since
        " 2026-12-14 and starts the app the query names, fresh.
        IF result-s_front-s_route-app IS NOT INITIAL.
          result-s_control-app_start       = /z2ui5/cl_ui5_util_context=>c_trim_upper( result-s_front-s_route-app ).
          result-s_control-app_start_draft = /z2ui5/cl_ui5_util_context=>c_trim_upper( result-s_front-s_route-draft ).
        ELSE.
          result-s_control-app_start       =
            request_app_start( iv_search    = result-s_front-search
                               io_comp_data = result-s_front-o_comp_data ).
        ENDIF.

      CATCH cx_root INTO x.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING val = x.
    ENDTRY.
  ENDMETHOD.

  METHOD request_parse_body.
    DATA temp154 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_ajson LIKE temp154.
    DATA temp155 TYPE string.
    DATA lv_root LIKE temp155.
    DATA lv_model_path TYPE string.
    DATA lv_front TYPE string.
    DATA lv_config TYPE string.

    " A POST with NO body at all is the same request as a POST carrying
    " `{}` - one that names no S_FRONT - and has to be answered the same
    " way: with the empty result, so main_begin takes its system-startup
    " branch. The parse below refuses an empty string, so without this
    " branch the availability probe every monitor and load balancer sends
    " would get the framework's own 500 while `{}`, `null` and even `42`
    " render the start page. The server stack produces
    " exactly this shape - node/srv/express.mjs substitutes an empty buffer
    " for a missing body, and a gateway that strips the envelope can leave
    " nothing behind. A body that is NOT empty and not JSON stays a 500:
    " that is a client sending something wrong, and it is worth seeing.
    " o_model is filled the way the no-S_FRONT path below fills it: every
    " reader of ty_s_request may dereference it without asking.
    "
    " `CO space` and not condense( ): the question is only whether the body
    " holds anything but blanks, and CO answers it at the first character
    " that is not one, while condense( ) COPIED the whole body - a mass-edit
    " delta of megabytes - into a second string on every request just to
    " test that copy for emptiness. It is also what keeps a 7.02 built-in out
    " of the operand of IS INITIAL, which is not an expression position there
    " (the compiler reads `condense( val ) IS` as a method call and answers
    " `Unexpected operator "IS"`, a SYNTAX_ERROR of the whole class pool,
    " reported from a system's SYNTAX_CHECK run - see check:downport)
    IF val IS INITIAL OR val CO space.
      result-o_model = /z2ui5/cl_ui5_ajs=>create_empty( ).
      RETURN.
    ENDIF.

    temp154 ?= /z2ui5/cl_ui5_ajs=>parse( val ).
    lo_ajson = temp154.

    " standalone requests arrive wrapped as { "value": <payload> } (see
    " bundle/webapp/core/Server.js), launchpad/gateway proxies may strip the
    " envelope - a keyed lookup detects it, slicing the whole tree only to
    " unwrap it would walk and copy every node of the request
    IF lo_ajson->exists( `/value` ) = abap_true.
      temp155 = `/value`.
    ELSE.
      CLEAR temp155.
    ENDIF.
    lv_root = temp155.

    " the whole view model is transported back under the MODEL container
    " (symmetric to the response); the frontend ships only the edited delta.
    " The container is not sliced off: slice( ) walks every node of the
    " parsed request (a CP compare per node - the sorted key is no help)
    " and copies the whole subtree, and on a mass edit the model IS most of
    " the request, so the delta would be materialized twice. The root tree
    " travels with the path of its MODEL node instead, and the model service
    " reads the attributes below that path (z2ui5_if_ui5_types names the
    " contract). The one slice left is the launchpad ComponentData, taken
    " only when a request carries it (request_parse_config)
    lv_model_path = |{ lv_root }/MODEL|.
    IF lo_ajson->exists( lv_model_path ) = abap_true.
      result-o_model    = lo_ajson.
      result-model_path = lv_model_path.
    ELSE.
      result-o_model = /z2ui5/cl_ui5_ajs=>create_empty( ).
    ENDIF.

    " S_FRONT is read IN PLACE too, by keyed lookups on the request tree,
    " the way the model is, not sliced off and converted with to_abap( ):
    " slice( ) walks every node of the tree it is called on with a CP
    " compare - the MODEL nodes included, which on a mass edit are nearly
    " all of them - so a container of a few dozen fixed fields would cost a
    " walk over the whole delta on every such request. Each field is one
    " keyed read (a binary search on the sorted node table), whatever the
    " model carries next to it; a missing node leaves its field initial, as
    " to_abap( ) with iv_corresponding would
    lv_front = |{ lv_root }/S_FRONT|.

    " valid JSON without an S_FRONT container (health-check POST, rewrapping
    " proxy) - return the empty result so main_begin takes its system-startup
    " branch
    IF lo_ajson->exists( lv_front ) = abap_false.
      RETURN.
    ENDIF.

    result-s_front-id          = lo_ajson->get_string( lv_front && `/ID` ).
    result-cell_patch          = lo_ajson->get_boolean( lv_front && `/CELL_PATCH` ).
    result-model_base          = lo_ajson->get_string( lv_front && `/MODEL_BASE` ).
    result-s_front-event       = lo_ajson->get_string( lv_front && `/EVENT` ).
    result-s_front-hash        = lo_ajson->get_string( lv_front && `/HASH` ).
    result-s_front-origin      = lo_ajson->get_string( lv_front && `/ORIGIN` ).
    result-s_front-pathname    = lo_ajson->get_string( lv_front && `/PATHNAME` ).
    result-s_front-search      = lo_ajson->get_string( lv_front && `/SEARCH` ).
    " what the hash asks an app start to restore, as the frontend parsed it
    " - absent on an event roundtrip and whenever the hash names nothing
    result-s_front-s_route-app       = lo_ajson->get_string( lv_front && `/ROUTE/APP` ).
    result-s_front-s_route-draft     = lo_ajson->get_string( lv_front && `/ROUTE/DRAFT` ).
    result-s_front-t_event_arg = request_parse_event_args( io_json  = lo_ajson
                                                           iv_front = lv_front ).

    " a diagnostic the browser sends for the monitor - a value that does not
    " read as a non-negative integer is dropped, never the request
    result-s_front-ms_client_prev = request_get_int( io_json = lo_ajson
                                                     iv_path = lv_front && `/MS_CLIENT_PREV` ).
    IF result-s_front-ms_client_prev < 0.
      CLEAR result-s_front-ms_client_prev.
    ENDIF.
    " a flag, nothing else: whatever is not the JSON true reads as false
    result-s_front-check_timer = lo_ajson->get_boolean( lv_front && `/TIMER` ).

    lv_config = |{ lv_front }/CONFIG|.
    IF lo_ajson->exists( lv_config ) = abap_true.
      request_parse_config( EXPORTING io_json   = lo_ajson
                                      iv_config = lv_config
                            CHANGING  cs_front  = result-s_front ).
    ENDIF.

    " check_launchpad is NOT derived here: pathname/search only travel on
    " app-start-shaped requests - an event roundtrip restores them from the
    " draft, so the flag is computed in session_merge, from the MERGED values
  ENDMETHOD.

  METHOD request_parse_config.
    DATA lv_device TYPE string.
    DATA lv_focus TYPE string.
    DATA lv_scroll TYPE string.
    DATA lv_ui5 TYPE string.

    " the launchpad ComponentData is arbitrary and stays a tree of its own:
    " the one slice left in the parse, taken only when the request carries
    " the block - the first roundtrip of a page load, whose model is empty
    IF io_json->exists( iv_config && `/ComponentData` ) = abap_true.
      cs_front-o_comp_data = io_json->slice( iv_config && `/ComponentData` ).
    ENDIF.

    " the typed reads answer initial for a missing node and for a node of
    " another type, which is what the frontend never sends: the numbers are
    " numbers (Device.resize, the caret, scrollTop) and the flags booleans
    lv_device = |{ iv_config }/S_DEVICE|.
    cs_front-s_device-system          = io_json->get_string( lv_device && `/SYSTEM` ).
    cs_front-s_device-orientation     = io_json->get_string( lv_device && `/ORIENTATION` ).
    cs_front-s_device-browser-name    = io_json->get_string( lv_device && `/BROWSER/NAME` ).
    cs_front-s_device-browser-version = io_json->get_string( lv_device && `/BROWSER/VERSION` ).
    cs_front-s_device-os-name         = device_os_name( io_json->get_string( lv_device && `/OS/NAME` ) ).
    cs_front-s_device-os-version      = io_json->get_string( lv_device && `/OS/VERSION` ).
    cs_front-s_device-resize-width    = request_get_int( io_json = io_json
                                                         iv_path = lv_device && `/RESIZE/WIDTH` ).
    cs_front-s_device-resize-height   = request_get_int( io_json = io_json
                                                         iv_path = lv_device && `/RESIZE/HEIGHT` ).
    cs_front-s_device-support-touch   = io_json->get_boolean( lv_device && `/SUPPORT/TOUCH` ).
    cs_front-s_device-support-pointer = io_json->get_boolean( lv_device && `/SUPPORT/POINTER` ).
    cs_front-s_device-support-retina  = io_json->get_boolean( lv_device && `/SUPPORT/RETINA` ).

    lv_focus = |{ iv_config }/S_FOCUS|.
    cs_front-s_focus-id              = io_json->get_string( lv_focus && `/ID` ).
    cs_front-s_focus-selection_start = request_get_int( io_json = io_json
                                                        iv_path = lv_focus && `/SELECTION_START` ).
    cs_front-s_focus-selection_end   = request_get_int( io_json = io_json
                                                        iv_path = lv_focus && `/SELECTION_END` ).

    lv_scroll = |{ iv_config }/S_SCROLL|.
    cs_front-s_scroll-main    = scroll_pos_read( io_json = io_json
                                                 iv_path = lv_scroll && `/MAIN` ).
    cs_front-s_scroll-nest    = scroll_pos_read( io_json = io_json
                                                 iv_path = lv_scroll && `/NEST` ).
    cs_front-s_scroll-nest2   = scroll_pos_read( io_json = io_json
                                                 iv_path = lv_scroll && `/NEST2` ).
    cs_front-s_scroll-popup   = scroll_pos_read( io_json = io_json
                                                 iv_path = lv_scroll && `/POPUP` ).
    cs_front-s_scroll-popover = scroll_pos_read( io_json = io_json
                                                 iv_path = lv_scroll && `/POPOVER` ).

    lv_ui5 = |{ iv_config }/S_UI5|.
    cs_front-s_ui5-version         = io_json->get_string( lv_ui5 && `/VERSION` ).
    cs_front-s_ui5-build_timestamp = io_json->get_string( lv_ui5 && `/BUILDTIMESTAMP` ).
    cs_front-s_ui5-gav             = io_json->get_string( lv_ui5 && `/GAV` ).
    cs_front-s_ui5-theme           = io_json->get_string( lv_ui5 && `/THEME` ).

  ENDMETHOD.

  METHOD device_os_name.

    " sap.ui.Device.os.name reports `iOS` and `Android` - mixed case, the
    " values of sap.ui.Device.os.OS from 1.71 to today - while the constants
    " z2ui5_if_client=>cs_device-os are lower case, so a comparison of the raw
    " value against cs_device-os-ios or -android never matches. The constants are the
    " contract an app compares with and a released value, so the wire is
    " mapped onto them: a name equal to one of them but for case becomes the
    " constant (win, mac and linux arrive like that already), and anything
    " else - bb, winphone, another shell's own name - passes unchanged
    DATA lv_lower TYPE string.
    lv_lower = to_lower( val ).

    IF lv_lower = /z2ui5/if_client=>cs_device-os-windows
        OR lv_lower = /z2ui5/if_client=>cs_device-os-macintosh
        OR lv_lower = /z2ui5/if_client=>cs_device-os-linux
        OR lv_lower = /z2ui5/if_client=>cs_device-os-ios
        OR lv_lower = /z2ui5/if_client=>cs_device-os-android.
      result = lv_lower.
    ELSE.
      result = val.
    ENDIF.

  ENDMETHOD.

  METHOD request_get_int.

    " ajson's get_integer assigns the node's text to the integer, so a number
    " the browser can write and type i cannot hold - 1e10, 3000000000 -
    " raised a conversion error out of the parse, and the whole roundtrip
    " ended in a 500 over a scroll offset or a window width. These numbers
    " only inform the app; a value that does not fit is dropped like a
    " missing one, never the request
    TRY.
        result = io_json->get_integer( iv_path ).
      CATCH cx_root.
        CLEAR result.
    ENDTRY.

  ENDMETHOD.

  METHOD scroll_pos_read.

    result-id = io_json->get_string( iv_path && `/ID` ).
    result-x  = request_get_int( io_json = io_json
                                 iv_path = iv_path && `/X` ).
    result-y  = request_get_int( io_json = io_json
                                 iv_path = iv_path && `/Y` ).

  ENDMETHOD.

  METHOD request_parse_event_args.

    " object event arguments arrive as raw JSON - the frontend sends them
    " unserialized so the request body is only encoded once - and reach the
    " app serialized, so every argument is a string there. The JSON text of
    " a sub-tree needs a tree of its own (stringify renders whole
    " instances), so the S_FRONT container is sliced when the FIRST such
    " argument shows up - once, and the per-argument slices then walk the
    " S_FRONT nodes only, as before. A request without an object argument,
    " the common one, slices nothing
    DATA lo_front TYPE REF TO /z2ui5/if_ui5_ajs.

    DATA lv_arg_index TYPE i.
      DATA lv_arg_path TYPE string.
      DATA lv_node_type TYPE /z2ui5/if_ui5_ajs_types=>ty_node_type.
          DATA temp156 LIKE LINE OF result.
    lv_arg_index = 1.
    DO.
      lv_arg_path = |{ iv_front }/T_EVENT_ARG/{ lv_arg_index }|.
      lv_node_type = io_json->get_node_type( lv_arg_path ).
      IF lv_node_type = ``.
        EXIT.
      ENDIF.
      IF lv_arg_index > c_event_arg_limit.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = |EVENT_ARG_LIMIT_ERROR - more than { c_event_arg_limit } event arguments in one request|.
      ENDIF.
      CASE lv_node_type.
        WHEN /z2ui5/if_ui5_ajs_types=>node_type-object OR /z2ui5/if_ui5_ajs_types=>node_type-array.
          IF lo_front IS NOT BOUND.
            lo_front = io_json->slice( iv_front ).
          ENDIF.
          INSERT lo_front->slice( |/T_EVENT_ARG/{ lv_arg_index }| )->stringify( ) INTO TABLE result.
        WHEN /z2ui5/if_ui5_ajs_types=>node_type-boolean.
          " the string a boolean node became on the to_abap path: X or empty
          temp156 = io_json->get_boolean( lv_arg_path ).
          INSERT temp156 INTO TABLE result.
        WHEN OTHERS.
          INSERT io_json->get_string( lv_arg_path ) INTO TABLE result.
      ENDCASE.
      lv_arg_index = lv_arg_index + 1.
    ENDDO.

  ENDMETHOD.

  METHOD request_app_start.
    TRY.
        IF io_comp_data IS BOUND.
          result = app_start_normalize( io_comp_data->get( `/startupParameters/app_start/1` ) ).
        ENDIF.
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.

    result = app_start_normalize( /z2ui5/cl_ui5_util_context=>url_param_get( val = `app_start`
                                                                            url = iv_search ) ).
  ENDMETHOD.

  METHOD app_start_normalize.

    result = /z2ui5/cl_ui5_util_context=>c_trim_upper( val ).

    " a namespaced class name carries slashes, and a client that
    " percent-encodes the value (%2Fns%2Fclass) is well within the URL
    " rules; url_param_get leaves values encoded, so the one encoding a
    " class name can carry is unpacked here
    result = replace( val  = result
                      sub  = `%2F`
                      with = `/`
                      occ  = 0 ).

    " a launchpad startup parameter cannot carry a slash, so a namespaced
    " class travels as `-ns-class` in the intent and is spelled back to
    " `/ns/class` here - the first two hyphens only, a hyphen inside the
    " class name itself is not one an ABAP name can have anyway
    IF result IS INITIAL.
      RETURN.
    ENDIF.
    IF result(1) = `-`.
      result = replace( val  = result
                        sub  = `-`
                        with = `/` ).
      result = replace( val  = result
                        sub  = `-`
                        with = `/` ).
    ENDIF.

  ENDMETHOD.

  METHOD hash_get_shell_part.
    " The part of a browser hash the
    " launchpad SHELL owns - everything in front of '&/'
    " ('#<SemanticObject>-<action>&/<app hash>'). Standalone, or when the
    " hash is all app, there is no shell part and the result is empty.
    " Mirrors the shell half of Router.splitHash;
    " z2ui5_cl_ui5_client->app_state_get_href keeps the shell part in the
    " link it composes, so the recipient lands in this app instead of on the
    " launchpad home page.
    DATA lv_hash LIKE iv_hash.
    DATA lv_off TYPE i.
    lv_hash = iv_hash.
    IF lv_hash IS INITIAL.
      RETURN.
    ENDIF.
    IF lv_hash(1) = `#`.
      lv_hash = substring( val = lv_hash
                           off = 1 ).
      IF lv_hash IS INITIAL.
        RETURN.
      ENDIF.
    ENDIF.

    " an app hash starts with '/', a shell hash never does - decided BEFORE
    " the '&/' search, because an app hash may itself contain '&/' in a
    " parameter, and splitting on that would truncate it (or fabricate a
    " shell part out of an app-owned prefix)
    IF lv_hash(1) = `/`.
      RETURN.
    ENDIF.

    lv_off = find( val = lv_hash
                         sub = `&/` ).
    IF lv_off < 0.
      " no separator: an inner hash reads as app (canonical, the default),
      " a raw location hash as a bare launchpad intent - all shell. See the
      " parameter's comment in the class definition
      IF check_bare_is_shell = abap_true.
        result = lv_hash.
      ENDIF.
      RETURN.
    ENDIF.

    result = substring( val = lv_hash
                        len = lv_off ).
  ENDMETHOD.

  METHOD app_get_url.

    DATA lt_param TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    DATA temp157 TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.
    DATA temp158 TYPE string.
    DATA lv_shell TYPE string.
    DATA temp159 TYPE string.
    DATA lv_hash LIKE temp159.
    lt_param = /z2ui5/cl_ui5_util_context=>url_param_get_tab( search ).
    DELETE lt_param WHERE n = `app_start`.
    CLEAR temp157.
    temp157-n = `app_start`.
    temp157-v = to_lower( classname ).
    INSERT temp157 INTO TABLE lt_param.

    " only the launchpad shell part of the hash survives into the link; the
    " raw location hash is this caller's input, so a bare intent counts as
    " shell (see hash_get_shell_part's parameter comment)
    temp158 = hash.
    lv_shell = hash_get_shell_part( iv_hash             = temp158
                                          check_bare_is_shell = abap_true ).
    IF lv_shell IS NOT INITIAL.
      temp159 = |#{ lv_shell }|.
    ELSE.
      CLEAR temp159.
    ENDIF.
    lv_hash = temp159.

    result = |{ origin }{ pathname }?| && /z2ui5/cl_ui5_util_context=>url_param_create_url( lt_param ) && lv_hash.

  ENDMETHOD.

  METHOD response_abap_to_json.
        DATA temp160 TYPE REF TO /z2ui5/if_ui5_ajs.
        DATA li_ajson_result LIKE temp160.
        DATA lv_frontend TYPE string.
        DATA temp161 TYPE string.
        DATA lv_cells LIKE temp161.
        DATA temp162 TYPE string.
        DATA x TYPE REF TO cx_root.
    TRY.

        " the shared upper-case mapping, not one built here: it is stateless,
        " and this method runs once per response - see
        " z2ui5_cl_ui5_util_json_fl, which holds the one instance
        temp160 ?= /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
        li_ajson_result = temp160.

        " Every field by name. The generic conversion of the structure wrote
        " its two references as well - "O_VIEWS":null,"O_NAV":null on every
        " response, next to the sections written below - and needed the
        " no-empty-values filter for the fields that were not set; set( )
        " leaves an empty ID or APP off by itself.
        li_ajson_result->set( iv_path = `/ID`
                              iv_val  = val-s_front-id ).
        li_ajson_result->set( iv_path = `/APP`
                              iv_val  = val-s_front-app ).
        " Every response declares the wire it speaks - see
        " z2ui5_if_ui5_types=>c_protocol. Stamped here rather than by each
        " caller so no response can leave without it.
        li_ajson_result->set_integer( iv_path = `/PROTOCOL`
                                      iv_val  = /z2ui5/if_ui5_types=>c_protocol ).
        " check_hide_error_details of the exit, for the frontend's error
        " dialog - only when it is set, like every other key that says
        " nothing. The frontend keeps the last answer: the failure the
        " switch is for (no response at all) cannot carry it
        IF val-s_front-check_hide_error_details = abap_true.
          li_ajson_result->set_boolean( iv_path = `/HIDE_ERROR_DETAILS`
                                        iv_val  = abap_true ).
        ENDIF.

        " The sections are taken over as they are: an action array carries
        " empty strings as positional placeholders and a display may carry
        " an empty view. A section that says nothing is left off
        IF val-s_front-o_views IS BOUND AND val-s_front-o_views->is_empty( ) = abap_false.
          li_ajson_result->set( iv_path = `/VIEWS`
                                iv_val  = val-s_front-o_views ).
        ENDIF.
        IF val-s_front-o_nav IS BOUND AND val-s_front-o_nav->is_empty( ) = abap_false.
          li_ajson_result->set( iv_path = `/NAV`
                                iv_val  = val-s_front-o_nav ).
        ENDIF.
        actions_serialize( ajson    = li_ajson_result
                           path     = `/ACTIONS`
                           t_action = val-s_front-s_action-t_custom ).

        lv_frontend = li_ajson_result->stringify( ).

        " An unchanged model is not sent at all - the key is left off rather
        " than carrying an empty object. Most round-trips are events that
        " change nothing bound, so this is the common case, and the frontend
        " reads a missing MODEL exactly as it read the empty one.
        IF val-model_cells IS NOT INITIAL.
          temp161 = `,"CELLS":{` && val-model_cells && `}`.
        ELSE.
          CLEAR temp161.
        ENDIF.
        lv_cells = temp161.
        IF ( val-model IS INITIAL OR val-model = `{}` ) AND lv_cells IS INITIAL.
          temp162 = |\{"S_FRONT":{ lv_frontend }\}|.
        ELSEIF val-model_base IS NOT INITIAL.
          temp162 = |\{"S_FRONT":{ lv_frontend },"MODEL_PATCH":\{| &&
|"BASE_ID":"{ /z2ui5/cl_ui5_util_context=>c_escape_json( val-model_base ) }","SET":{ val-model }{ lv_cells }\}\}|.
        ELSE.
          temp162 = |\{"S_FRONT":{ lv_frontend },"MODEL":{ val-model }\}|.
        ENDIF.
        result = temp162.

        " the one door to the browser's JSON.parse: a raw U+0001 in a bound
        " value would make it refuse the whole response - see escape_controls
        result = /z2ui5/cl_ui5_util_json_fl=>escape_controls( result ).

      CATCH cx_root INTO x.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING val = x.
    ENDTRY.
  ENDMETHOD.

  METHOD constructor.

    mv_request_json = val.
    CREATE OBJECT mo_action TYPE /z2ui5/cl_ui5_action EXPORTING VAL = me.

  ENDMETHOD.

  METHOD main.
        DATA x TYPE REF TO cx_root.
        DATA lv_context TYPE string.
        DATA lx_error TYPE REF TO /z2ui5/cx_ui5_util_error.

    " the monitor first, so the roundtrip is measured from here on - a sticky
    " handler answers several requests, so nothing of the previous one's
    " instants may stand
    mi_monitor = /z2ui5/cl_ui5_srv_monitor=>get_monitor( ).
    CLEAR ms_monitor_time.
    ms_monitor_time-start = monitor_clock( ).

    " The exception itself only says WHAT went wrong. Which app, which event
    " and which draft it went wrong in is known here and nowhere above, so
    " annotate it on the way out - the top-level catch in
    " z2ui5_cl_ui5_http_handler=>_main renders the whole chain, this frame
    " included, into the 500 body.
    TRY.
        main_begin( ).
        ms_monitor_time-loaded = monitor_clock( ).
        main_loop( ).
      CATCH cx_root INTO x.
        " belt and braces: an annotation that fails must not replace the
        " error it was meant to describe
        TRY.
            lv_context = request_context_info( ).
          CATCH cx_root ##NO_HANDLER.
        ENDTRY.
        " built before it is raised so the monitor sees the very object the
        " 500 body renders - the error id get_text_full stamps on it is then
        " the same in the monitor's log and on the user's screen
        CREATE OBJECT lx_error TYPE /z2ui5/cx_ui5_util_error EXPORTING val = lv_context previous = x.
        " A failed roundtrip of an app that is not sticky leaves the LUW as
        " the failure left it: the db_rollback that follows the app's main( )
        " in main_process never ran, and the end of the ICF dialog step
        " COMMITS whatever the app wrote before it raised - a row that the
        " same code without the raise would have rolled back. Rolled back
        " here, as the success path would have, before the monitor runs (a
        " monitor that commits its log entry then commits nothing of the
        " app) and whether or not one is installed. Never for a sticky app,
        " whose LUW the framework does not touch on the error path. "Sticky"
        " is the state the REQUEST started in, not the container's flag: the
        " app may have called set_session_stateful( ) in the very main( ) that
        " raised, and a 500 never switches the session - an app that switched
        " it on and then raised kept its writes for the implicit commit, one
        " that switched it off rolled back the LUW of its sticky session
        IF mv_session_sticky = abap_false.
          /z2ui5/cl_ui5_util_context=>db_rollback( ).
        ENDIF.
        monitor_notify( lx_error ).
        release_roundtrip( ).
        RAISE EXCEPTION lx_error.
    ENDTRY.

    " `OK`, the reason phrase every other 200 of this handler carries
    CLEAR result.
    result-body = mv_response.
    result-s_stateful = mo_action->ms_next-s_stateful.
    result-status_code = 200.
    result-status_reason = `OK`.

    " A request that started in a stateful session and is answered by a
    " container whose flag is down, with no switch on the way: an app
    " start inside the session - Back/Forward restoring a route, a hash
    " edited by hand, the start page - whose app never touched the switch.
    " The host drops its handler for such a container (check_session_keep),
    " so nothing holds the session any more; left as it was, the server
    " kept it stateful - the locks and the roll area of the app that was
    " left - until it timed out, and no later set_session_stateful(
    " abap_false ) could reach it, every following request starting
    " stateless. The server is told here what the host is about to do
    IF mv_session_sticky = abap_true
        AND result-s_stateful-switched = abap_false
        AND check_session_keep( ) = abap_false.
      result-s_stateful-active   = 0.
      result-s_stateful-switched = abap_true.
    ENDIF.

    " after the draft save (main_end_save) and its commit - see the LUW note
    " on z2ui5_if_ui5_monitor
    monitor_notify( ).

    " the handler may be sticky and answer the next request too - nothing of
    " this roundtrip's queues and intents may leak into it
    CLEAR mo_action->ms_next.
    release_roundtrip( ).

  ENDMETHOD.

  METHOD session_roll_back.

    IF io_action_before IS NOT BOUND.
      RETURN.
    ENDIF.
    mo_action = io_action_before.
    CLEAR mo_action->ms_next.
    " the state the FAILED request started in is the session's
    " (mv_session_sticky), which the host sets before every main( ). Not the
    " start state of the action put back: that one is the request BEFORE
    " this one, and for the roundtrip that switched the session on it reads
    " abap_false - the first failure after set_session_stateful( ) then
    " dropped the handler of a session the server still held stateful
    IF mo_action->mo_app IS BOUND.
      mo_action->mo_app->mv_check_sticky = mv_session_sticky.
    ENDIF.

  ENDMETHOD.

  METHOD check_session_keep.

    IF mo_action IS NOT BOUND OR mo_action->mo_app IS NOT BOUND.
      RETURN.
    ENDIF.
    result = mo_action->mo_app->mv_check_sticky.

  ENDMETHOD.

  METHOD release_roundtrip.

    " A sticky handler is pinned to the session and outlives the request:
    " what only this roundtrip needed - the request body with its deltas
    " and the tree it was parsed into (on a mass edit the larger of the
    " two), the response text and structure (view XML and model JSON) and
    " the snapshot of every bound value - would stay in the roll area until the
    " next request or the session timeout. The monitor has read them by
    " now, and the next roundtrip sets every one of them anew (the rest of
    " ms_request is small and replaced whole by the next parse, main_begin)
    CLEAR mv_request_json.
    CLEAR ms_request-o_model.
    CLEAR ms_request-model_path.
    CLEAR mv_response.
    CLEAR ms_response.
    CLEAR mt_model_before.
    CLEAR mv_model_before_taken.

  ENDMETHOD.

  METHOD request_context_info.

    DATA lv_app   TYPE string.
    DATA lv_event TYPE string.
    DATA lv_draft TYPE string.
    DATA lv_url TYPE string.
    DATA lv_app_start TYPE string.
    DATA temp163 TYPE string.
    DATA temp53 TYPE string.
    DATA temp2 TYPE string.
    DATA temp1 TYPE string.
    DATA temp3 TYPE string.

    " The request may have died before any of this existed - a bad JSON body
    " leaves the action without an app, an unknown app class leaves the app
    " without an instance. Check every reference before following it: a
    " missing detail must shorten the context line, never replace the
    " original error with a follow-up dump. Nested IFs, not a chained AND -
    " the guard must hold on every target the sources are compiled for.
    " ...and only once THIS request was parsed: before that, a sticky
    " handler's action is the previous roundtrip's, whose event and draft
    " have nothing to do with the body that just failed
    " The event name and the draft id come off the request as well: the
    " same strip as the
    " url below, then the cap - an event or a draft id of a real app is
    " letters, digits and _ - and keeps its spelling.
    IF mo_action IS BOUND AND mv_request_parsed = abap_true.
      lv_event = context_info_cap( context_info_url_safe( mo_action->ms_actual-event ) ).

      IF mo_action->mo_app IS BOUND.
        lv_draft = context_info_cap( context_info_url_safe( mo_action->mo_app->ms_draft-id_prev ) ).

        IF mo_action->mo_app->mo_app IS BOUND.
          lv_app = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( mo_action->mo_app->mo_app ).
        ENDIF.
      ENDIF.
    ENDIF.

    " the url comes from the client - stripped to safe characters like
    " app_start below and the event and the draft id above
    " (context_info_url_safe), then capped like them (context_info_cap)
    lv_url = context_info_cap( context_info_url_safe( ms_request-s_front-pathname && ms_request-s_front-search ) ).

    " app_start is client-controlled and is reflected into the error body:
    " the same class-name-safe strip (app_start_safe) z2ui5_cl_ui5_action=>app_create
    " applies, so a crafted value cannot smuggle markup into the response
    lv_app_start = /z2ui5/cl_ui5_action=>app_start_safe( ms_request-s_control-app_start ).

    IF lv_app IS NOT INITIAL.
      temp163 = | in app { lv_app }|.
    ELSE.
      CLEAR temp163.
    ENDIF.
    IF mv_request_parsed = abap_false.
      temp53 = |, request not parsed|.
    ELSEIF lv_event IS NOT INITIAL.
      temp53 = |, event { lv_event }|.
    ELSE.
      temp53 = |, no event (initial rendering)|.
    ENDIF.
    IF lv_draft IS NOT INITIAL.
      temp2 = |, draft { lv_draft }|.
    ELSE.
      CLEAR temp2.
    ENDIF.
    IF lv_app_start IS NOT INITIAL.
      temp1 = |, app_start { lv_app_start }|.
    ELSE.
      CLEAR temp1.
    ENDIF.
    IF lv_url IS NOT INITIAL.
      temp3 = |, url { lv_url }|.
    ELSE.
      CLEAR temp3.
    ENDIF.
    result = |Request failed| &&
             temp163 &&
             temp53 &&
             temp2 &&
             temp1 &&
             temp3.

  ENDMETHOD.

  METHOD context_info_cap.

    " 300 characters of the value, then the ellipsis
    result = /z2ui5/cl_ui5_util_context=>c_truncate( val = val
                                                    max = 303 ).

  ENDMETHOD.

  METHOD context_info_url_safe.

    " The url is client-controlled, and a crafted request - not a browser,
    " which percent-encodes location.search - can put markup and quotes into
    " it. The error body quotes it for diagnosis, and a body that is logged,
    " mailed or pasted into a ticket leaves its text/plain and nosniff
    " headers behind, so what it repeats from the request must not be
    " readable as markup on its own (abap2UI5/protocol spec/errors.md, open
    " question 3, decided as "a backend MUST NOT reflect request data it did
    " not validate"). An allow-list, not an escape: the body is plain text,
    " an escape would show &lt; to its reader, while a stripped url keeps a
    " real typo readable. Kept: letters, digits and the url delimiters
    " / ? & = . _ - ~ : % + - every percent-encoded character stays encoded,
    " so a browser's url arrives unchanged. Dropped: everything else, among
    " it < > " ' ` and blanks. The same strip as
    " z2ui5_cl_ui5_action=>app_start_safe, the strip of the class name.
    result = /z2ui5/cl_ui5_util_context=>c_filter_chars(
        val     = val
        allowed = `ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789/?&=._-~:%+` ).

  ENDMETHOD.

  METHOD main_loop.

    DATA lv_dispatch_count TYPE i.
    lv_dispatch_count = 0.

    DO.
      IF main_process( ) IS NOT INITIAL.
        RETURN.
      ENDIF.
      lv_dispatch_count = lv_dispatch_count + 1.
      IF lv_dispatch_count >= mv_dispatch_limit.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = |Dispatch limit of { mv_dispatch_limit } app navigations in one request reached - check for an endless nav_app_call/nav_app_leave loop in main( )|.
      ENDIF.
    ENDDO.

  ENDMETHOD.

  METHOD main_begin.
      DATA temp99 TYPE xsdboolean.

    " Reset the static app-load buffer at the start of every request. It is a
    " per-request read cache (repeated db_load of the same draft id within one
    " roundtrip), keyed by draft id. In stateless ICF the class-data resets on
    " its own, but in a stateful/long-lived work process it would otherwise
    " accumulate one dead entry per roundtrip (each roundtrip mints a new draft
    " id, so earlier entries are never read again). Clearing here keeps the
    " intra-request cache while preventing cross-request growth.
    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).

    " a sticky handler still holds the PREVIOUS roundtrip's action while this
    " body is parsed; the flag keeps request_context_info from annotating a
    " parse failure with that roundtrip's event and draft
    CLEAR mv_request_parsed.
    ms_request = request_json_to_abap( mv_request_json ).
    " Legacy JSON offers retain their explicit base and stale-base checks.
    IF ms_request-model_base IS INITIAL AND ( mv_model_patch = `cells` OR mv_model_patch = `roots` ).
      ms_request-model_base = ms_request-s_front-id.
      temp99 = boolc( mv_model_patch = `cells` ).
      ms_request-cell_patch = temp99.
    ENDIF.
    mv_request_parsed = abap_true.

    IF ms_request-s_front-id IS NOT INITIAL.
      mo_action = mo_action->factory_by_frontend( ).

    " an app-state bookmark is a first start too when the URL names no
    " app: app_state_get_href keeps the page's own query, and a session
    " that reached its app by navigation (the start page, nav_app_call)
    " has no ?app_start= in it - without this branch such a link would open
    " the start page and drop the saved state without a word
    ELSEIF ms_request-s_control-app_start IS NOT INITIAL
        OR ms_request-s_control-app_start_draft IS NOT INITIAL
        OR mo_app_start IS BOUND.
      " on every first start, a bookmark or route restore included (each
      " Back/Forward under KEEP routing re-creates the app and lands here):
      " one DELETE and a COMMIT WORK per such request, inside an existing
      " stateful session too - the first start of an app is the one request
      " on which a sticky app's LUW is empty by definition, and a restore
      " builds a fresh instance the same way (decisions.md, "The draft of a
      " sticky app")
      /z2ui5/cl_ui5_srv_draft=>get_instance( )->cleanup( ).
      mo_action = mo_action->factory_first_start( ).

    ELSE.
      mo_action = mo_action->factory_system_startup( ).
    ENDIF.

    session_merge( ).

  ENDMETHOD.

  METHOD launchpad_derive.

    DATA temp100 TYPE xsdboolean.
    temp100 = boolc( ms_request-s_front-search CS `scenario=LAUNCHPAD`
OR ms_request-s_front-pathname CS `/ui2/flp`
OR ms_request-s_front-pathname CS `test/flpSandbox` ).
    ms_request-s_control-check_launchpad = temp100.

  ENDMETHOD.

  METHOD session_merge.
    DATA ls_device LIKE mo_action->mo_app->ms_session-s_device.

    IF mo_action->mo_app IS NOT BOUND.
      launchpad_derive( ).
      RETURN.
    ENDIF.

    " The page location (origin, pathname, query) is session-constant too,
    " but travels on its own cadence: with every app-start-shaped request
    " (no draft id - the backend parses ?app_start= from SEARCH there) and
    " on the first roundtrip of a page load. Event roundtrips omit it and
    " are answered from the draft. The hash is NOT part of this: it carries
    " the live routing state and stays a per-request field.
    IF ms_request-s_front-origin IS NOT INITIAL.
      mo_action->mo_app->ms_session-origin   = ms_request-s_front-origin.
      mo_action->mo_app->ms_session-pathname = ms_request-s_front-pathname.
      mo_action->mo_app->ms_session-search   = ms_request-s_front-search.
    ELSE.
      ms_request-s_front-origin   = mo_action->mo_app->ms_session-origin.
      ms_request-s_front-pathname = mo_action->mo_app->ms_session-pathname.
      ms_request-s_front-search   = mo_action->mo_app->ms_session-search.
    ENDIF.

    " the launchpad flag comes from the MERGED location - the raw request
    " carries pathname/search only on app-start-shaped requests, and a flag
    " frozen from the raw fields would read abap_false on every event
    " roundtrip inside the FLP
    launchpad_derive( ).

    " A request that CARRIES the device block wins: that is the first
    " roundtrip of a page load, and it is also how a draft reopened on a
    " different device gets the new device's data instead of the one that
    " created the draft. Every later roundtrip omits it and is answered from
    " the draft. The UI5 version info is read below, on its own: the
    " frontend loads it asynchronously and sends it alone on the first
    " roundtrip that finds it loaded (core/Session.js), so a request
    " carrying S_UI5 without the device block MERGES it into the stored
    " block instead of standing in for the whole block (which wiped the
    " stored device profile with an empty one).
    IF ms_request-s_front-s_device-system IS NOT INITIAL.

      " keep the location trio: the block above has already merged it into
      " the request (stored or restored), and the first roundtrip of a page
      " load carries BOTH blocks - rebuilding without it would wipe what was
      " just stored
      " ... and keep the nav_mode_sent latch: block-carrying requests are
      " app-start-shaped today (main_end re-sends the mode anyway), but a
      " wiped latch would cost a redundant NAV section if that ever changes.
      " comp_data is kept for the same reason as the location trio: the
      " launchpad ComponentData travels on its own session cadence, so a
      " block-carrying request WITHOUT it must not wipe what the draft
      " stored - the IF below only overwrites when the request carries one
      " So the block's own five fields are assigned one by one and the two
      " kept ones are simply not touched. A VALUE #( ) naming them from
      " the structure it is assigned to does NOT keep them: the target is
      " cleared before its operands are evaluated, and both arrived empty
      mo_action->mo_app->ms_session-s_ui5    = ms_request-s_front-s_ui5.
      mo_action->mo_app->ms_session-s_device = ms_request-s_front-s_device.
      mo_action->mo_app->ms_session-origin   = ms_request-s_front-origin.
      mo_action->mo_app->ms_session-pathname = ms_request-s_front-pathname.
      mo_action->mo_app->ms_session-search   = ms_request-s_front-search.
      IF ms_request-s_front-o_comp_data IS BOUND.
        TRY.
            mo_action->mo_app->ms_session-comp_data = ms_request-s_front-o_comp_data->stringify( ).
          CATCH cx_root ##NO_HANDLER.
        ENDTRY.
      ENDIF.
      RETURN.
    ENDIF.

    " the version info that arrived after the device block - stored, and
    " read back for every later roundtrip like the rest of the block
    IF ms_request-s_front-s_ui5-version IS NOT INITIAL.
      mo_action->mo_app->ms_session-s_ui5 = ms_request-s_front-s_ui5.
    ENDIF.

    " Answer this roundtrip from the draft - but let the two device fields
    " that are NOT session-constant win from the request WHEN IT CARRIES
    " them: the window can be resized and a phone rotated while the app
    " runs. The frontend only sends them when they changed since the last
    " send (core/Session.js), so an absent field means "unchanged" - the
    " stored value stays, it is never wiped.
    ls_device = mo_action->mo_app->ms_session-s_device.
    IF ms_request-s_front-s_device-orientation IS NOT INITIAL.
      ls_device-orientation = ms_request-s_front-s_device-orientation.
    ENDIF.
    IF ms_request-s_front-s_device-resize-width > 0.
      ls_device-resize = ms_request-s_front-s_device-resize.
    ENDIF.

    " a value that DID arrive is stored back with the draft: the frontend
    " will not repeat it while it stays unchanged, so the merged record is
    " the only place that remembers the rotation/resize
    mo_action->mo_app->ms_session-s_device = ls_device.

    ms_request-s_front-s_device = ls_device.
    ms_request-s_front-s_ui5    = mo_action->mo_app->ms_session-s_ui5.

    " the stored launchpad ComponentData is NOT parsed back into
    " o_comp_data here: its only reader after the merge is
    " z2ui5_cl_ui5_client=>get( ), which parses the session string itself
    " when it needs it - parsing it here would cost every event roundtrip
    " of an FLP session a tree nobody looks at (z2ui5_if_ui5_types names
    " the contract)

  ENDMETHOD.

  METHOD actions_serialize.
    DATA temp164 LIKE LINE OF t_action.
    DATA lr_action LIKE REF TO temp164.

    IF t_action IS INITIAL.
      RETURN.
    ENDIF.

    ajson->touch_array( path ).
    LOOP AT t_action REFERENCE INTO lr_action.
      ajson->push( iv_path = path
                   iv_val  = lr_action->o_json ).
    ENDLOOP.

  ENDMETHOD.

  METHOD main_end_nav.

    " An app whose app state is active routes in KEEP mode (app_state_set_active
    " sets both since 2026-12-14). A draft saved before that carries only the
    " flag - it gets the mode here, and the re-send below writes the route
    " into the URL
    IF mo_action->mo_app->mv_app_state_active = abap_true
        AND mo_action->mo_app->mv_nav_mode <> /z2ui5/if_client=>cs_nav_mode-keep
        AND mo_action->ms_next-s_nav-set_nav_routing IS INITIAL.
      mo_action->mo_app->mv_nav_mode = /z2ui5/if_client=>cs_nav_mode-keep.
    ENDIF.

    " Hash routing is configured once and then belongs to the app, not to the
    " session: re-send the app's own mode whenever this roundtrip did not set
    " one itself, so an app that queued cs_event-hash_routing in check_on_init
    " stays routed in its chosen mode - even after the user visited another
    " app that runs with a different one (see z2ui5_cl_ui5_app_cont->mv_nav_mode).
    " NOT on every roundtrip though: the frontend keeps the mode in session
    " state, so a plain event roundtrip of the SAME app repeats no mode (it
    " would repeat the NAV section for a constant). It has to travel
    " again whenever the frontend may not hold it: an app-start-shaped
    " request (page load, Back/Forward route restore), a navigation hop
    " (check_on_navigated - the previous app may have run another mode), or
    " a mode that differs from what this app last sent.
    IF mo_action->ms_next-s_nav-set_nav_routing IS INITIAL
        AND ( ms_request-s_front-id IS INITIAL
           OR mo_action->ms_actual-check_on_navigated = abap_true
           OR mo_action->mo_app->mv_nav_mode <> mo_action->mo_app->ms_session-nav_mode_sent ).
      mo_action->ms_next-s_nav-set_nav_routing = mo_action->mo_app->mv_nav_mode.
    ENDIF.

    " An app WITHOUT a mode of its own must still turn routing OFF after a
    " navigation hop: its initial mv_nav_mode travels as empty = "no change",
    " so the PREVIOUS app's KEEP/FRESH would stay live and every response
    " here keep writing '#/app/<CLASS>/<DRAFT>' for an app that never opted in
    " (seen live: the samples overview kept its draft route after
    " nav_app_leave from a routed sample). The mode follows the app - like a
    " manifest - so the hop says DEFAULT explicitly; a called app that
    " should keep routing INHERITS the caller's mode before this runs (see
    " z2ui5_cl_ui5_action), and a fresh page load needs nothing because the
    " frontend state starts clean (AppState.reset on component init).
    " Only a HOP says so - a request that carries a draft id. A fresh start
    " (no id: a reload, or Back/Forward under FRESH routing re-creating an
    " app that only INHERITED its mode) sets check_on_navigated as well, and
    " an explicit DEFAULT there would switch routing off for the rest of the
    " session: the next event would wipe '#/app/<CLASS>' and Back/Forward
    " stop navigating between the apps. The frontend already is in the mode that
    " produced the route, so a fresh start leaves it alone.
    IF mo_action->ms_next-s_nav-set_nav_routing IS INITIAL
        AND mo_action->mo_app->mv_nav_mode IS INITIAL
        AND mo_action->ms_actual-check_on_navigated = abap_true
        AND ms_request-s_front-id IS NOT INITIAL.
      mo_action->ms_next-s_nav-set_nav_routing = /z2ui5/if_client=>cs_nav_mode-default.
    ENDIF.

    IF mo_action->ms_next-s_nav-set_nav_routing IS NOT INITIAL.
      mo_action->mo_app->ms_session-nav_mode_sent = mo_action->ms_next-s_nav-set_nav_routing.
    ENDIF.

    " There is no NAV option of the app state's own: it is KEEP routing
    " (above). Until 2026-12-14 it was setAppStateActive, re-asserted here
    " with every response.

  ENDMETHOD.

  METHOD main_end_timer.

    " The timer an app declared with client->timer_set( ) is the repeating
    " START_TIMER (ViewOps.evStartTimer, fourth argument X), sent by the
    " framework in the response of the app it belongs to - the same latch as
    " the routing mode in main_end_nav. The browser ends a repeating timer
    " on its own on every app switch, Back/Forward restore, error overlay and
    " component end, and keeps it running otherwise; so it is sent whenever
    " the browser may not run it, and on no other roundtrip:
    " - a request without a draft id (a page load, a Back/Forward restore,
    "   an app-state link - the page holds no timer of this app),
    " - a hop to this app (check_on_navigated: first display, the return from
    "   a called app, a popup app closing),
    " - a declaration other than the one last sent (ms_timer_sent).
    " An unchanged running timer sends nothing, so a tick that changed
    " nothing still answers with the draft it continued (main_end_reuse).
    " The frontend is created where an event is queued, not up here: this
    " runs at the end of every roundtrip, nearly all of them have no timer,
    " and a frontend brings an event service with it
    DATA lo_app LIKE mo_action->mo_app.
        DATA temp165 TYPE REF TO /z2ui5/cl_ui5_frontend.
        DATA ls_stop TYPE /z2ui5/if_ui5_types=>ty_s_queued_action.
        FIELD-SYMBOLS <temp54> LIKE LINE OF mo_action->ms_next-s_action-t_custom.
        DATA temp55 LIKE sy-tabix.
    DATA temp166 TYPE string_table.
    DATA temp56 LIKE LINE OF temp166.
    DATA temp57 TYPE string.
    DATA temp58 TYPE REF TO /z2ui5/cl_ui5_frontend.
    lo_app = mo_action->mo_app.

    IF lo_app->ms_timer IS INITIAL.
      " no timer: stop the one this app had running, and the one
      " of an app a hop of this request left (check_timer_end - another
      " instance of the same class keeps it running in the browser). At the
      " FRONT of the actions, so a START_TIMER this app queued itself in the
      " same roundtrip still wins
      IF lo_app->ms_timer_sent IS NOT INITIAL
          OR mo_action->ms_next-check_timer_end = abap_true.
        CREATE OBJECT temp165 TYPE /z2ui5/cl_ui5_frontend EXPORTING ACTION = mo_action.
        temp165->queue_app_event( /z2ui5/if_client=>cs_event-stop_timer ).
        temp55 = sy-tabix.
        READ TABLE mo_action->ms_next-s_action-t_custom INDEX lines( mo_action->ms_next-s_action-t_custom ) ASSIGNING <temp54>.
        sy-tabix = temp55.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        ls_stop = <temp54>.
        DELETE mo_action->ms_next-s_action-t_custom INDEX lines( mo_action->ms_next-s_action-t_custom ).
        INSERT ls_stop INTO mo_action->ms_next-s_action-t_custom INDEX 1.
        CLEAR lo_app->ms_timer_sent.
      ENDIF.
      RETURN.
    ENDIF.

    IF ms_request-s_front-id IS NOT INITIAL
        AND mo_action->ms_actual-check_on_navigated = abap_false
        AND lo_app->ms_timer = lo_app->ms_timer_sent.
      RETURN.
    ENDIF.

    CLEAR temp166.
    INSERT lo_app->ms_timer-event INTO TABLE temp166.
    temp56 = |{ lo_app->ms_timer-delay_ms }|.
    INSERT temp56 INTO TABLE temp166.
    IF lo_app->ms_timer-no_busy = abap_true.
      temp57 = `X`.
    ELSE.
      CLEAR temp57.
    ENDIF.
    INSERT temp57 INTO TABLE temp166.
    INSERT `X` INTO TABLE temp166.
    CREATE OBJECT temp58 TYPE /z2ui5/cl_ui5_frontend EXPORTING ACTION = mo_action.
    temp58->queue_app_event(
        val   = /z2ui5/if_client=>cs_event-start_timer
        t_arg = temp166 ).
    lo_app->ms_timer_sent = lo_app->ms_timer.

  ENDMETHOD.

  METHOD main_end.
    DATA lo_front TYPE REF TO /z2ui5/cl_ui5_frontend.
    DATA li_views TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lv_model TYPE string.
    DATA lv_base TYPE string.
    DATA lv_cells TYPE string.
    DATA lv_check_display TYPE abap_bool.
    DATA temp59 LIKE sy-subrc.
    DATA temp101 TYPE xsdboolean.
    DATA li_nav TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp168 TYPE /z2ui5/if_ui5_exit=>ty_s_http_config_post.
    DATA ls_config LIKE temp168.

    ms_monitor_time-render_start = monitor_clock( ).

    " the URL intent first - see main_end_nav
    main_end_nav( ).
    " the app's declarative timer - before main_end_reuse compares the
    " container with the draft it continued
    main_end_timer( ).

    CREATE OBJECT lo_front TYPE /z2ui5/cl_ui5_frontend EXPORTING ACTION = mo_action.

    " what the slots show after this roundtrip
    li_views = lo_front->slots_serialize( ).

    " The model of this roundtrip. A slot that shipped new XML always needs
    " the model with it - all five slots, the nested ones included. Derived
    " from the collected view-lifecycle calls themselves: a display that was
    " later voided by a destroy (slot_reset) counts as no view.
    lv_model = `{}`.
    READ TABLE mo_action->ms_next-t_action_front WITH KEY method = /z2ui5/if_ui5_types=>cs_slot_action-display TRANSPORTING NO FIELDS.
    temp59 = sy-subrc.
    temp101 = boolc( temp59 = 0 ).
    lv_check_display = temp101. "#EC CI_SORTSEQ
    IF lv_check_display = abap_true.
      lv_model = mo_action->mo_app->model_json_stringify( ).
    ELSEIF mv_model_before_taken = abap_true.
      " automatic model update: main( ) neither displayed nor asked for a
      " push - send the model only when main( ) itself changed it; an
      " unchanged model still responds `{}` as before. The compare is value against snapshot
      " (main_snapshot_changed): the model is serialized only when it will
      " be sent. A change this app made and never pushed - it left through
      " nav_app_call, see mv_model_client_stale - counts as changed too
      " Only a continuation of the exact loaded draft can use a patch.
      " A live continuation must match the id before the action advanced it.
      IF mo_action->mo_app->mv_model_client_stale = abap_true
          OR ( ms_request-model_base IS NOT INITIAL AND ( ms_request-model_base <> ms_request-s_front-id
          OR ( mo_action->mv_live_base IS NOT INITIAL AND mo_action->mv_live_base <> ms_request-model_base ) ) ).
        lv_model = mo_action->mo_app->model_json_stringify( ).
      ELSEIF ms_request-model_base IS NOT INITIAL AND ( mo_action->ms_loaded-id = ms_request-model_base
          OR mo_action->mv_live_base = ms_request-model_base )
          AND mo_action->ms_actual-t_model_skipped IS INITIAL
          AND mo_action->ms_next-t_action_front IS INITIAL AND mo_action->ms_next-s_nav IS INITIAL.
        mo_action->mo_app->model_update( EXPORTING it_before = mt_model_before
                                                  is_request = ms_request
                                       IMPORTING ev_model    = lv_model
                                                 ev_base     = lv_base
                                                 ev_cells    = lv_cells ).
      ELSEIF mo_action->mo_app->model_snapshot_changed( mt_model_before ) = abap_true.
        lv_model = mo_action->mo_app->model_json_stringify( ).
      ENDIF.
    ENDIF.
    " No instruction travels with it: a MODEL key in the response IS
    " the push - the frontend pushes into every open model-owning slot after
    " the views were applied (View1). That covers the nested re-display
    " (inherits the MAIN model by propagation - three-column samples) and a
    " popup left open across a roundtrip that rebuilt no view alike, without
    " spelling a derivable instruction into every model-carrying response.

    " a display or a push leaves the client holding the current model: the
    " unpushed-change flag is settled either way (a display whose model is
    " `{}` leaves the fresh view's model empty, which `{}` says too)
    IF lv_check_display = abap_true OR lv_model <> `{}`.
      CLEAR mo_action->mo_app->mv_model_client_stale.
    ENDIF.

    " the URL intent - a section of its own only when the roundtrip carries
    " one; the frontend syncs the URL once per response either way (View1
    " injects the response id)
    li_nav = lo_front->nav_serialize( ).

    " the last change to the container before it is saved - the response
    " names the id main_end_reuse settled on
    mv_draft_reused = main_end_reuse( ).

    " the request's POST config - the exit has usually answered it already
    " (the CSRF gate), then this is no call into customer code. Read before
    " the response is built: check_hide_error_details travels with it
    CLEAR temp168.
    ls_config = temp168.
    /z2ui5/cl_ui5_user_exit=>config_http_post( CHANGING cs_config = ls_config ).

    CLEAR ms_response.
    ms_response-s_front-s_action = mo_action->ms_next-s_action.
    ms_response-s_front-o_views = li_views.
    ms_response-s_front-o_nav = li_nav.
    ms_response-s_front-id = mo_action->mo_app->ms_draft-id.
    ms_response-s_front-app = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( mo_action->mo_app->mo_app ).
    ms_response-s_front-check_hide_error_details = ls_config-check_hide_error_details.
    ms_response-model_cells = lv_cells.
    ms_response-model_base = lv_base.
    ms_response-model = lv_model.

    mv_response = response_abap_to_json( ms_response ).

    main_end_save( ).

    ms_monitor_time-render_end = monitor_clock( ).

  ENDMETHOD.

  METHOD main_end_reuse.

    " A START_TIMER tick (S_FRONT.TIMER) whose main( ) left the app exactly
    " as the draft it continued answers with THAT draft's id and writes
    " nothing: a poll every two seconds does not write a row of the whole
    " app state per tick, and the chain stops growing while nothing happens.
    "
    " Only a tick. The protocol (abap2UI5/protocol, spec/sessions.md "Draft
    " ids", check session.new-id) has every 2xx response name an id other
    " than the one its request continued, decided in revision 0.3 so that a
    " frontend sees whether an event changed anything. For a click or a
    " keystroke that holds as it was. A tick is the one roundtrip the user
    " did not ask for, and the one that repeats without end - so it is the
    " one exception, stated so by the protocol since revision 0.7 (spec/
    " sessions.md; S_FRONT.TIMER in spec/request.md "The timer tick"). What
    " the rule protects holds for it all the same: a draft is a snapshot,
    " so the retry of a lost response and the browser history continue the
    " same id as before; the hash of a route or an app state link does not
    " change because nothing did.
    "
    " Not for a sticky app (it saves no draft per roundtrip anyway), not
    " after a hop (the action of a hop loaded nothing, ms_loaded is empty),
    " not for a draft read in another request. And not when main( ) handed
    " out the new id: app_state_get_href( ) puts it on the app's keep list,
    " so the state differs and the draft is written. The id get( )-s_draft-id
    " shows during such a tick is the one minted for it and is not written -
    " a link is made with app_state_get_href( ), never from that field.
    IF ms_request-s_front-check_timer = abap_false
        OR mo_action->mo_app->mv_check_sticky = abap_true
        OR mo_action->ms_loaded-data IS INITIAL
        OR mo_action->ms_loaded-id <> ms_request-s_front-id.
      RETURN.
    ENDIF.

    result = mo_action->mo_app->db_check_unchanged( mo_action->ms_loaded ).

  ENDMETHOD.

  METHOD main_end_save.

    DATA temp169 LIKE sy-subrc.
      DATA lv_due TYPE timestampl.
    READ TABLE mo_action->mo_app->mt_draft_keep WITH KEY table_line = mo_action->mo_app->ms_draft-id TRANSPORTING NO FIELDS.
    temp169 = sy-subrc.
    IF mv_draft_reused = abap_true.
      " nothing to write - but cleanup( ) counts a draft's age from its
      " write, and a poll that finds nothing new for longer than
      " draft_exp_time_in_hours would lose the draft it keeps answering
      " with. So its time is renewed - at most every c_reuse_touch_seconds,
      " an UPDATE of one field instead of an INSERT of the app's state
      lv_due = /z2ui5/cl_ui5_util_context=>time_subtract_seconds(
                         time    = /z2ui5/cl_ui5_util_context=>time_get_timestampl( )
                         seconds = c_reuse_touch_seconds ).
      IF mo_action->ms_loaded-timestampl < lv_due.
        /z2ui5/cl_ui5_srv_draft=>get_instance( )->touch( mo_action->ms_loaded-id ).
      ENDIF.
    ELSEIF mo_action->mo_app->mv_check_sticky = abap_false.
      mo_action->mo_app->db_save( ).
    ELSEIF mo_action->mo_app->mv_nav_mode = /z2ui5/if_client=>cs_nav_mode-keep
        OR mo_action->mo_app->mv_app_state_active = abap_true
        OR temp169 = 0. "#EC CI_SORTSEQ
      " a sticky app whose route (KEEP) or app-state link carries this
      " draft id: the id is written into the URL and into copied links
      " either way, and without a saved draft every Back/Forward, reload or
      " shared link landed in factory_first_start's CATCH - "bookmarked app
      " state expired" and a fresh app. The draft is saved for exactly
      " these two modes, and for a roundtrip that handed out a link to its
      " own state (app_state_get_href puts this id on mt_draft_keep) - a
      " sticky app that did none of it keeps skipping the serialization. The save is a COMMIT WORK AND WAIT (srv_draft),
      " and so is the one prepare_app_stack does on every nav hop: a LUW the
      " sticky app keeps open across roundtrips ends on these paths, and
      " the locks it holds go with it. Decided to stay so (decisions.md,
      " "The draft of a sticky app"): the draft is what makes the URL and
      " the hop survivable, the store is a seam an installation can put on
      " a connection of its own, and z2ui5_if_client=>set_session_stateful
      " tells the app which roundtrips commit
      mo_action->mo_app->db_save( ).
    ELSE.
      " a sticky session skips the draft save, but the lifecycle latch must
      " not be skipped with it - db_save is otherwise the only place that
      " sets it, and without it every event roundtrip of a sticky app reads
      " check_on_init( ) = true and re-runs its init block. The same holds
      " for z2ui5_if_app~id_draft: db_save is the other place that makes it
      " follow ms_draft-id, which is minted anew on every roundtrip, and
      " without it a sticky app reads the id of its first start for the rest
      " of the session - one the response, client->get( )-s_draft-id and the
      " frontend do not name
      mo_action->mo_app->mv_check_initialized = abap_true.
      mo_action->mo_app->app_refresh_draft_id( ).
    ENDIF.

  ENDMETHOD.

  METHOD main_process.

    DATA temp170 TYPE REF TO /z2ui5/if_client.
    DATA li_client LIKE temp170.
    DATA temp171 TYPE REF TO /z2ui5/if_app.
    DATA li_app LIKE temp171.
    CREATE OBJECT temp170 TYPE /z2ui5/cl_ui5_client EXPORTING ACTION = mo_action.
    li_client = temp170.
    temp171 ?= mo_action->mo_app->mo_app.
    li_app = temp171.

    " automatic model update: snapshot the bound values AFTER the incoming
    " client deltas were applied (factory_by_frontend) and BEFORE main( )
    " runs - what the client already knows must never trigger a push. Taken
    " per dispatch iteration, so after a nav_app_call/leave the snapshot
    " belongs to the app main_end responds for.
    "
    " The snapshot is a copy of the values, not a serialization of the
    " model (z2ui5_cl_ui5_srv_mdl_out=>main_snapshot): table sharing makes
    " the copy free for every attribute main( ) does not write, and the
    " compare in main_end is a memory compare. A digest of the serialized
    " model would still cost a delta roundtrip a serialization of the whole
    " model before main( ) and, with a display, one more for the response.
    " The snapshot itself cannot be dropped:
    " every variant without it turns the saved pass into a FULL-MODEL PUSH
    " on every edit roundtrip whose main( ) changed nothing bound, which is
    " exactly the transfer the compare in main_end exists to suppress.
    " A stale client already needs a full push. Do not copy or compare
    " its values, including on an intermediate app hop.
    CLEAR mt_model_before.
    IF mo_action->mo_app->mv_model_client_stale = abap_false.
      mt_model_before = mo_action->mo_app->model_snapshot( ).
    ENDIF.
    mv_model_before_taken = abap_true.

    IF mo_action->mo_app->mv_check_sticky = abap_false.
      /z2ui5/cl_ui5_util_context=>db_rollback( ).
    ENDIF.

    " exceptions from main( ) are intentionally not caught here - they bubble
    " up to the CATCH in main( ) of this class, which rolls the LUW back,
    " annotates them with the app, event and draft, tells the monitor and
    " re-raises for the top-level catch in z2ui5_cl_ui5_http_handler=>_main( ),
    " which turns them into a 500 response carrying the exception chain
    CASE mo_action->ms_actual-event.
      WHEN /z2ui5/if_ui5_types=>cs_event_nav_app_leave.
        " no popup/popover teardown is queued here: every app switch ends up
        " in z2ui5_cl_ui5_action=>prepare_app_stack, which queues it for the
        " hop - the one place that does
        li_client->nav_app_leave( ).
      WHEN OTHERS.
        li_app->main( li_client ).
    ENDCASE.

    IF mo_action->mo_app->mv_check_sticky = abap_false.
      /z2ui5/cl_ui5_util_context=>db_rollback( ).
    ENDIF.

    " a ROOT app leaving without a target: nav_app_leave( ) resolves the
    " target through get_app( id_prev_app_stack ), and with nothing on the
    " stack get_app( ) answers the CURRENT app - so the leave went to itself:
    " a second container chained to its own draft (id_prev = its own id),
    " main( ) run once more with check_on_navigated and no event, the draft
    " parsed and saved twice. A leave with nowhere to go is the end of the
    " roundtrip instead; check_app_prev_stack( ) is the question an app with
    " a back button asks first. The intent stays recorded on ms_next (the
    " popups of the extension repository assert on it), only the hop is not taken
    IF mo_action->ms_next-o_app_leave IS NOT INITIAL
        AND mo_action->ms_next-o_app_leave = mo_action->mo_app->mo_app
        AND mo_action->mo_app->ms_draft-id_prev_app_stack IS INITIAL.
      CLEAR mo_action->ms_next-o_app_leave.
    ENDIF.

    IF mo_action->ms_next-o_app_leave IS NOT INITIAL.
      mo_action = mo_action->factory_stack_leave( ).

    ELSEIF mo_action->ms_next-o_app_call IS NOT INITIAL.
      " this app answers nothing in this roundtrip: a bound value its main( )
      " changed right before the hop would never reach the client. Remember
      " it on the app - the draft prepare_app_stack saves carries it - so the
      " roundtrip that brings the user back pushes the model
      IF mo_action->mo_app->mv_model_client_stale = abap_false
          AND mo_action->mo_app->model_snapshot_changed( mt_model_before ) = abap_true.
        mo_action->mo_app->mv_model_client_stale = abap_true.
      ENDIF.
      mo_action = mo_action->factory_stack_call( ).

    ELSE.
      main_end( ).
      check_go_client = abap_true.
    ENDIF.

  ENDMETHOD.

  METHOD monitor_clock.

    IF mi_monitor IS BOUND.
      result = /z2ui5/cl_ui5_util_context=>time_get_timestampl( ).
    ENDIF.

  ENDMETHOD.

  METHOD monitor_notify.
        DATA ls_roundtrip TYPE /z2ui5/if_ui5_monitor=>ty_s_roundtrip.

    IF mi_monitor IS NOT BOUND.
      RETURN.
    ENDIF.

    " Everything below is guarded, and the monitor's own call above all: this
    " runs inside the CATCH block of main( ) too, where a raise would replace
    " the error report, and a monitor must never break a roundtrip - it fails
    " open, see z2ui5_cl_ui5_srv_monitor=>get_monitor
    TRY.
        " on the error path the app's LUW has already been rolled back by
        " the CATCH in main( ) (for an app that is not sticky), so a monitor
        " that commits its log entry commits nothing of the app
        ls_roundtrip = monitor_roundtrip( ix_error ).
        mi_monitor->on_roundtrip( ls_roundtrip ).
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD monitor_roundtrip.

    DATA lv_now TYPE timestampl.
    DATA lx_root LIKE ix_error.
    lv_now = /z2ui5/cl_ui5_util_context=>time_get_timestampl( ).

    result = monitor_request_info( ).
    result-timestampl    = ms_monitor_time-start.
    result-bytes_request = strlen( mv_request_json ).
    " shared, not copied - release_roundtrip clears this handler's
    " reference after the monitor ran, the monitor's stays valid
    result-body_request  = mv_request_json.
    monitor_durations( EXPORTING iv_now       = lv_now
                       CHANGING  cs_roundtrip = result ).

    IF ix_error IS NOT BOUND.
      " the response of THIS request - on the error path a sticky handler
      " still holds the previous one's, which is why nothing reads it there
      result-app            = ms_response-s_front-app.
      result-draft_id       = ms_response-s_front-id.
      result-bytes_response = strlen( mv_response ).
      result-body_response  = mv_response.
      IF ms_response-model IS NOT INITIAL AND ms_response-model <> `{}`.
        result-bytes_model = strlen( ms_response-model ).
      ENDIF.
      RETURN.
    ENDIF.

    result-check_error = abap_true.
    result-error_text  = /z2ui5/cx_ui5_util_error=>get_text_full( ix_error ).
    " whose LUW it is on the error path is decided by the state the request
    " STARTED in - the CATCH of main( ) rolls back by it - and not by the
    " container's flag, which the app may have switched in the very main( )
    " that raised: an app that switched the session off and failed still
    " holds its uncommitted work (a monitor told "not sticky" would commit
    " it), one that switched it on and failed was rolled back
    result-check_sticky = mv_session_sticky.

    " the root cause is the innermost link - bounded like get_text_full's
    " walk, so a chain that loops cannot hold the request
    lx_root = ix_error.
    DO 50 TIMES.
      IF lx_root->previous IS NOT BOUND.
        EXIT.
      ENDIF.
      lx_root = lx_root->previous.
    ENDDO.
    result-error_class = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( lx_root ).

  ENDMETHOD.

  METHOD monitor_request_info.
      DATA temp102 TYPE xsdboolean.

    result-uname = /z2ui5/cl_ui5_util_context=>sy_get( )-uname.

    " the same guards as request_context_info: the request may have died
    " before any of this existed, and before THIS body was parsed a sticky
    " handler still holds the previous roundtrip's action. The client-
    " controlled values are capped like there
    IF mv_request_parsed = abap_true.
      result-event          = context_info_cap( ms_request-s_front-event ).
      result-draft_id_prev  = context_info_cap( ms_request-s_front-id ).
      temp102 = boolc( ms_request-s_front-id IS INITIAL ).
      result-check_start    = temp102.
      result-ms_client_prev = ms_request-s_front-ms_client_prev.
    ENDIF.

    IF mo_action IS NOT BOUND.
      RETURN.
    ENDIF.
    IF mo_action->mo_app IS NOT BOUND.
      RETURN.
    ENDIF.

    " read before the parse check on purpose: on an unparsed body of a
    " sticky session the app it holds still owns the LUW - which is what
    " monitor_notify and the implementation decide by
    result-check_sticky = mo_action->mo_app->mv_check_sticky.

    IF mv_request_parsed = abap_true AND mo_action->mo_app->mo_app IS BOUND.
      result-app = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( mo_action->mo_app->mo_app ).
    ENDIF.

  ENDMETHOD.

  METHOD monitor_durations.
    DATA temp172 TYPE timestampl.
    DATA lv_render_end LIKE temp172.

    cs_roundtrip-ms_total = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = ms_monitor_time-start
                                                                              time_to    = iv_now ).

    IF ms_monitor_time-loaded IS INITIAL.
      cs_roundtrip-ms_load = cs_roundtrip-ms_total.
      RETURN.
    ENDIF.

    cs_roundtrip-ms_load = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = ms_monitor_time-start
                                                                             time_to    = ms_monitor_time-loaded ).

    IF ms_monitor_time-render_start IS INITIAL.
      cs_roundtrip-ms_main = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = ms_monitor_time-loaded
                                                                               time_to    = iv_now ).
      RETURN.
    ENDIF.

    cs_roundtrip-ms_main = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = ms_monitor_time-loaded
                                                                             time_to    = ms_monitor_time-render_start ).

    IF ms_monitor_time-render_end IS INITIAL.
      temp172 = iv_now.
    ELSE.
      temp172 = ms_monitor_time-render_end.
    ENDIF.
    lv_render_end = temp172.
    cs_roundtrip-ms_render = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = ms_monitor_time-render_start
                                                                               time_to    = lv_render_end ).

  ENDMETHOD.

ENDCLASS.
