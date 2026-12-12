"! <p class="shorttext synchronized">abap2UI5 - one roundtrip without HTTP</p>
"!
"! The framework behind the POST of the browser, without the ICF and without
"! a browser: request( ) takes the body the frontend sends and answers the
"! body it would receive - the wire protocol as abap2UI5/protocol specifies
"! it (z2ui5_if_ui5_types=&gt;c_protocol in the core, S_FRONT.PROTOCOL of
"! every response). For code that plays the browser's side in ABAP: the test
"! harness z2ui5_cl_ui5_test, the headless frontend of abap2UI5/
"! headless-frontend, an agent that drives apps over MCP.
"!
"! One instance is one browser tab. A stateful app (set_session_stateful) is
"! kept by the instance between two requests, as the ICF session keeps it
"! for z2ui5_cl_ui5_http_handler; every other request starts a new internal
"! session and restores the app from its draft.
"!
"! No CSRF check, no user exit HTTP configuration, no response headers -
"! that is the HTTP of z2ui5_cl_ui5_http_handler, not the roundtrip. An
"! exception of the app is not turned into an error response either: it
"! reaches the caller.
CLASS /z2ui5/cl_ui5_headless DEFINITION PUBLIC CREATE PUBLIC.

  PUBLIC SECTION.

    TYPES:
      "! What a draft carries that a caller resuming a session needs before
      "! its first request: the class of the app and the view model it
      "! holds, as JSON.
      BEGIN OF ty_s_draft,
        app   TYPE string,
        model TYPE string,
      END OF ty_s_draft.

    "! One POST roundtrip. body is the request JSON the frontend sends; the
    "! result is the response JSON it receives. app, when given, is the
    "! instance an app start (a body without an id) runs instead of creating
    "! one from the URL - how a test prepares the app it drives.
    METHODS request
      IMPORTING
        body          TYPE clike
        app           TYPE REF TO /z2ui5/if_app OPTIONAL
      RETURNING
        VALUE(result) TYPE string.

    "! The app instance that answered the last request - unbound before the
    "! first one.
    METHODS get_app
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_app.

    "! abap_true while the instance holds a stateful app - the next request
    "! runs against it and not against a draft.
    METHODS check_sticky
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! abap_true when a draft with this id exists for the current user - a
    "! session that can be continued from it.
    CLASS-METHODS draft_check
      IMPORTING
        id            TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! The app class and the view model of a draft. Raises when the draft
    "! does not exist for the current user or does not restore.
    CLASS-METHODS draft_read
      IMPORTING
        id            TYPE clike
      RETURNING
        VALUE(result) TYPE ty_s_draft.

  PROTECTED SECTION.

    " the handler of a stateful app, kept across requests - unbound while
    " the app is stateless
    DATA mo_handler TYPE REF TO /z2ui5/cl_ui5_handler.
    " the handler of the last request, stateful or not - what a subclass
    " reads the navigation of that request off (z2ui5_cl_ui5_test)
    DATA mo_last    TYPE REF TO /z2ui5/cl_ui5_handler.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_headless IMPLEMENTATION.

  METHOD request.

    " a stateful session answers from the handler it kept, as
    " z2ui5_cl_ui5_http_handler=>_http_post does - read the reasoning there
    DATA lo_handler TYPE REF TO /z2ui5/cl_ui5_handler.
      DATA temp4 TYPE string.
    DATA temp1 TYPE xsdboolean.
    DATA lo_action_before LIKE lo_handler->mo_action.
    IF mo_handler IS BOUND.
      lo_handler = mo_handler.
      lo_handler->mv_request_json = body.
    ELSE.
      temp4 = body.
      CREATE OBJECT lo_handler EXPORTING VAL = temp4.
      " a stateless request starts in a new internal session: no container
      " of an earlier request is buffered there, the app comes back from
      " the draft store
      /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).
    ENDIF.
    temp1 = boolc( mo_handler IS BOUND ).
    lo_handler->mv_session_sticky = temp1.
    lo_handler->mo_app_start = app.
    mo_last = lo_handler.

    " a held handler answers the next request from the action it holds, so
    " a failed request puts back the one it started with, its queues
    " cleared, and the sticky flag the app may have switched meanwhile
    lo_action_before = lo_handler->mo_action.
    TRY.
        result = lo_handler->main( )-body.
      CLEANUP.
        CLEAR lo_handler->mo_app_start.
        IF mo_handler IS BOUND.
          lo_handler->mo_action = lo_action_before.
          CLEAR lo_handler->mo_action->ms_next.
          IF lo_action_before->mo_app IS BOUND.
            lo_action_before->mo_app->mv_check_sticky = lo_action_before->mv_check_sticky_start.
          ENDIF.
        ENDIF.
    ENDTRY.
    CLEAR lo_handler->mo_app_start.

    TRY.
        IF lo_handler->mo_action->mo_app->mv_check_sticky = abap_true.
          mo_handler = lo_handler.
        ELSE.
          CLEAR mo_handler.
        ENDIF.
      CATCH cx_root.
        CLEAR mo_handler.
    ENDTRY.

  ENDMETHOD.


  METHOD get_app.
        DATA temp5 TYPE REF TO /z2ui5/if_app.

    IF mo_last IS NOT BOUND.
      RETURN.
    ENDIF.
    TRY.
        temp5 ?= mo_last->mo_action->mo_app->mo_app.
        result = temp5.
      CATCH cx_root ##NO_HANDLER.
        " a request that failed before an app was there
    ENDTRY.

  ENDMETHOD.


  METHOD check_sticky.

    DATA temp2 TYPE xsdboolean.
    temp2 = boolc( mo_handler IS BOUND ).
    result = temp2.

  ENDMETHOD.


  METHOD draft_check.

    DATA temp6 TYPE string.
    DATA lv_id TYPE string.
    temp6 = id.
    lv_id = condense( temp6 ).
    IF lv_id IS INITIAL.
      RETURN.
    ENDIF.
    result = /z2ui5/cl_ui5_srv_draft=>get_instance( )->check_exists( lv_id ).

  ENDMETHOD.


  METHOD draft_read.

    DATA temp7 TYPE string.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    temp7 = id.
    lo_cont = /z2ui5/cl_ui5_app_cont=>db_load( condense( temp7 ) ).
    result-app   = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( lo_cont->mo_app ).
    result-model = lo_cont->model_json_stringify( ).

  ENDMETHOD.

ENDCLASS.
