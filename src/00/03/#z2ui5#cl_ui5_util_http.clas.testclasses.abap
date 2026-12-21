" client_target( ) is PRIVATE - the URL arithmetic it does is what the
" tests below assert on, so the test class needs friendship (checked by
" npm run check_visibility).
CLASS ltcl_test DEFINITION DEFERRED.
CLASS /z2ui5/cl_ui5_util_http DEFINITION LOCAL FRIENDS ltcl_test.

" a server object that carries neither REQUEST nor RESPONSE - what the
" wrapper meets when a host hands it the wrong object
CLASS ltcl_fake_bare_server DEFINITION FINAL.
  PUBLIC SECTION.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_fake_bare_server IMPLEMENTATION.
ENDCLASS.

CLASS ltcl_fake_request DEFINITION FINAL.
  PUBLIC SECTION.
    DATA mv_cdata  TYPE string.
    DATA mt_header TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.

    METHODS get_cdata
      RETURNING
        VALUE(data) TYPE string.

    METHODS get_header_field
      IMPORTING
        !name        TYPE clike
      RETURNING
        VALUE(value) TYPE string.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_fake_request IMPLEMENTATION.

  METHOD get_cdata.

    data = mv_cdata.

  ENDMETHOD.

  METHOD get_header_field.
        FIELD-SYMBOLS <temp1> LIKE LINE OF mt_header.
        DATA temp2 LIKE sy-tabix.

    TRY.
        temp2 = sy-tabix.
        READ TABLE mt_header WITH KEY n = name ASSIGNING <temp1>.
        sy-tabix = temp2.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        value = <temp1>-v.
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_fake_response DEFINITION FINAL.
  PUBLIC SECTION.
    DATA mv_cdata          TYPE string.
    DATA mt_header         TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    DATA mt_cookie         TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    DATA mv_cookie_deleted TYPE string.

    METHODS set_cdata
      IMPORTING
        !data TYPE clike.

    METHODS set_header_field
      IMPORTING
        !name  TYPE clike
        !value TYPE clike.

    METHODS get_cookie
      IMPORTING
        !name  TYPE clike
      EXPORTING
        !value TYPE any.

    METHODS delete_cookie
      IMPORTING
        !name TYPE clike.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_fake_response IMPLEMENTATION.

  METHOD set_cdata.

    mv_cdata = data.

  ENDMETHOD.

  METHOD set_header_field.

    DATA temp3 TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.
    CLEAR temp3.
    temp3-n = name.
    temp3-v = value.
    INSERT temp3 INTO TABLE mt_header.

  ENDMETHOD.

  METHOD get_cookie.
        FIELD-SYMBOLS <temp4> LIKE LINE OF mt_cookie.
        DATA temp5 LIKE sy-tabix.

    CLEAR value.
    TRY.
        temp5 = sy-tabix.
        READ TABLE mt_cookie WITH KEY n = name ASSIGNING <temp4>.
        sy-tabix = temp5.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
        value = <temp4>-v.
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD delete_cookie.

    mv_cookie_deleted = name.

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_fake_server DEFINITION FINAL.
  PUBLIC SECTION.
    DATA request     TYPE REF TO ltcl_fake_request.
    DATA response    TYPE REF TO ltcl_fake_response.
    DATA mv_stateful TYPE i VALUE -1.

    METHODS constructor.

    METHODS set_session_stateful
      IMPORTING
        stateful TYPE i.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_fake_server IMPLEMENTATION.

  METHOD constructor.

    CREATE OBJECT request.
    CREATE OBJECT response.

  ENDMETHOD.

  METHOD set_session_stateful.

    mv_stateful = stateful.

  ENDMETHOD.

ENDCLASS.


" A transport with the dynamic methods client_send_std uses. Nothing
" leaves the test process and the timeout default is deliberately distinct.
CLASS ltcl_transport DEFINITION FINAL.
  PUBLIC SECTION.
    DATA request TYPE REF TO ltcl_transport.
    DATA mv_method TYPE string.
    DATA mv_body TYPE string.
    DATA mt_headers TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    DATA mv_timeout TYPE i.
    DATA mv_received TYPE abap_bool.
    METHODS set_method IMPORTING !method TYPE string.
    METHODS set_cdata IMPORTING !data TYPE string.
    METHODS set_header_field IMPORTING !name  TYPE string
                                       !value TYPE string.
    " the classic exceptions client_send_std names in its dynamic calls, as
    " IF_HTTP_CLIENT declares them: a real kernel refuses a dynamic call that
    " names one the method does not declare (DYN_CALL_METH_EXCP_NOT_FOUND)
    METHODS send IMPORTING  timeout TYPE i DEFAULT -1
                 EXCEPTIONS http_communication_failure
                            http_invalid_state
                            http_processing_failed
                            http_invalid_timeout.
    METHODS receive EXCEPTIONS http_communication_failure
                               http_invalid_state
                               http_processing_failed.
ENDCLASS.

CLASS ltcl_transport IMPLEMENTATION.
  METHOD set_method.
    mv_method = method.
  ENDMETHOD.

  METHOD set_cdata.
    mv_body = data.
  ENDMETHOD.

  METHOD set_header_field.
    DATA temp6 TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.
    CLEAR temp6.
    temp6-n = name.
    temp6-v = value.
    INSERT temp6 INTO TABLE mt_headers.
  ENDMETHOD.

  METHOD send.
    mv_timeout = timeout.
  ENDMETHOD.

  METHOD receive.
    mv_received = abap_true.
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_test DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    DATA mo_server TYPE REF TO ltcl_fake_server.
    DATA mo_cut    TYPE REF TO /z2ui5/cl_ui5_util_http.

    METHODS setup.

    METHODS send_with_timeout FOR TESTING RAISING cx_static_check.
    METHODS send_default_timeout FOR TESTING RAISING cx_static_check.
    METHODS send_missing_request FOR TESTING RAISING cx_static_check.
    METHODS response_and_session FOR TESTING RAISING cx_static_check.
    METHODS test_factory              FOR TESTING RAISING cx_static_check.
    METHODS test_factory_cloud        FOR TESTING RAISING cx_static_check.
    METHODS test_get_cdata            FOR TESTING RAISING cx_static_check.
    METHODS test_get_header_field     FOR TESTING RAISING cx_static_check.
    METHODS test_set_cdata            FOR TESTING RAISING cx_static_check.
    METHODS test_set_header_field     FOR TESTING RAISING cx_static_check.
    METHODS test_get_response_cookie  FOR TESTING RAISING cx_static_check.
    METHODS test_delete_resp_cookie   FOR TESTING RAISING cx_static_check.
    METHODS test_set_session_stateful FOR TESTING RAISING cx_static_check.
    METHODS test_request_cached       FOR TESTING RAISING cx_static_check.
    METHODS test_get_query            FOR TESTING RAISING cx_static_check.
    METHODS test_get_query_none       FOR TESTING RAISING cx_static_check.
    METHODS test_target_no_query      FOR TESTING RAISING cx_static_check.
    METHODS test_target_destination   FOR TESTING RAISING cx_static_check.
    METHODS test_target_url_query     FOR TESTING RAISING cx_static_check.
    METHODS test_target_url_has_query FOR TESTING RAISING cx_static_check.
    METHODS test_target_none_is_url   FOR TESTING RAISING cx_static_check.
    METHODS test_client_create_url    FOR TESTING RAISING cx_static_check.
    METHODS test_request_missing      FOR TESTING RAISING cx_static_check.
    METHODS test_response_missing     FOR TESTING RAISING cx_static_check.
    METHODS test_header_strips_crlf   FOR TESTING RAISING cx_static_check.

ENDCLASS.


CLASS ltcl_test IMPLEMENTATION.

  METHOD setup.

    CREATE OBJECT mo_server.
    mo_cut = /z2ui5/cl_ui5_util_http=>factory( mo_server ).

  ENDMETHOD.

  METHOD send_with_timeout.

    DATA lo_client TYPE REF TO ltcl_transport.
    DATA temp7 TYPE /z2ui5/cl_ui5_util_http=>ty_s_client_req.
    DATA temp1 TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    DATA temp2 LIKE LINE OF temp1.
    FIELD-SYMBOLS <temp8> LIKE LINE OF lo_client->request->mt_headers.
    DATA temp9 LIKE sy-tabix.
    FIELD-SYMBOLS <temp10> LIKE LINE OF lo_client->request->mt_headers.
    DATA temp11 LIKE sy-tabix.
    CREATE OBJECT lo_client TYPE ltcl_transport.
    CREATE OBJECT lo_client->request.
    CLEAR temp7.
    temp7-method = `post`.
    temp7-body = `{"ok":true}`.
    temp7-timeout = 17.
    CLEAR temp1.
    temp2-n = `Accept`.
    temp2-v = `application/json`.
    INSERT temp2 INTO TABLE temp1.
    temp7-t_header = temp1.
    /z2ui5/cl_ui5_util_http=>client_send_std(
        io_client   = lo_client
        request_uri = `/items?q=a%20b`
        is_req      = temp7 ).
    cl_abap_unit_assert=>assert_equals( exp = `POST`
                                        act = lo_client->request->mv_method ).
    cl_abap_unit_assert=>assert_equals( exp = `{"ok":true}`
                                        act = lo_client->request->mv_body ).
    temp9 = sy-tabix.
    READ TABLE lo_client->request->mt_headers WITH KEY n = `~request_uri` ASSIGNING <temp8>.
    sy-tabix = temp9.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `/items?q=a%20b`
                                        act = <temp8>-v ).
    temp11 = sy-tabix.
    READ TABLE lo_client->request->mt_headers WITH KEY n = `Accept` ASSIGNING <temp10>.
    sy-tabix = temp11.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `application/json`
                                        act = <temp10>-v ).
    cl_abap_unit_assert=>assert_equals( exp = 17
                                        act = lo_client->mv_timeout ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_client->mv_received ).

  ENDMETHOD.

  METHOD send_default_timeout.

    DATA lo_client TYPE REF TO ltcl_transport.
    DATA temp12 TYPE /z2ui5/cl_ui5_util_http=>ty_s_client_req.
    CREATE OBJECT lo_client TYPE ltcl_transport.
    CREATE OBJECT lo_client->request.
    CLEAR temp12.
    temp12-method = `get`.
    /z2ui5/cl_ui5_util_http=>client_send_std( io_client   = lo_client
                                             request_uri = ``
                                             is_req      = temp12 ).
    cl_abap_unit_assert=>assert_equals( exp = -1
                                        act = lo_client->mv_timeout ).
    cl_abap_unit_assert=>assert_initial( lo_client->request->mt_headers ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_client->mv_received ).

  ENDMETHOD.

  METHOD send_missing_request.
        DATA temp13 TYPE /z2ui5/cl_ui5_util_http=>ty_s_client_req.
        DATA temp3 TYPE REF TO ltcl_fake_bare_server.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.

    TRY.
        CLEAR temp13.
        CREATE OBJECT temp3 TYPE ltcl_fake_bare_server.
        /z2ui5/cl_ui5_util_http=>client_send_std( io_client   = temp3
                                                 request_uri = ``
                                                 is_req      = temp13 ).
        cl_abap_unit_assert=>fail( `missing REQUEST must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        cl_abap_unit_assert=>assert_char_cp( exp = `*HTTP_CLIENT_REQUEST_NOT_FOUND*`
                                             act = lx->get_text( ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD response_and_session.

    DATA lo_first LIKE mo_server->response.
    lo_first = mo_server->response.
    mo_cut->set_header_field( n = `X-Mode`
                              v = `active` ).
    CREATE OBJECT mo_server->response.
    mo_cut->set_cdata( `done` ).
    cl_abap_unit_assert=>assert_equals( exp = `done`
                                        act = lo_first->mv_cdata ).
    cl_abap_unit_assert=>assert_initial( mo_server->response->mv_cdata ).
    mo_cut->set_session_stateful( 1 ).
    mo_cut->set_session_stateful( 0 ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = mo_server->mv_stateful ).

  ENDMETHOD.

  METHOD test_factory.

    cl_abap_unit_assert=>assert_bound( mo_cut ).
    cl_abap_unit_assert=>assert_bound( mo_cut->mo_server_onprem ).

  ENDMETHOD.

  METHOD test_factory_cloud.

    DATA lo_cut TYPE REF TO /z2ui5/cl_ui5_util_http.
    DATA temp4 TYPE REF TO ltcl_fake_request.
    DATA temp1 TYPE REF TO ltcl_fake_response.
    CREATE OBJECT temp4 TYPE ltcl_fake_request.
    CREATE OBJECT temp1 TYPE ltcl_fake_response.
    lo_cut = /z2ui5/cl_ui5_util_http=>factory_cloud( req = temp4
                                                      res     = temp1 ).

    cl_abap_unit_assert=>assert_bound( lo_cut->mo_request_cloud ).
    cl_abap_unit_assert=>assert_bound( lo_cut->mo_response_cloud ).
    cl_abap_unit_assert=>assert_initial( lo_cut->mo_server_onprem ).

  ENDMETHOD.

  METHOD test_get_cdata.

    mo_server->request->mv_cdata = `{"value":"payload"}`.

    cl_abap_unit_assert=>assert_equals( exp = `{"value":"payload"}`
                                        act = mo_cut->get_cdata( ) ).

  ENDMETHOD.

  METHOD test_get_header_field.

    DATA temp14 TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.
    CLEAR temp14.
    temp14-n = `~path`.
    temp14-v = `/sap/bc/z2ui5`.
    INSERT temp14 INTO TABLE mo_server->request->mt_header.

    cl_abap_unit_assert=>assert_equals( exp = `/sap/bc/z2ui5`
                                        act = mo_cut->get_header_field( `~path` ) ).

  ENDMETHOD.

  METHOD test_set_cdata.

    mo_cut->set_cdata( `<html>hello</html>` ).

    cl_abap_unit_assert=>assert_equals( exp = `<html>hello</html>`
                                        act = mo_server->response->mv_cdata ).

  ENDMETHOD.

  METHOD test_set_header_field.
    FIELD-SYMBOLS <temp15> LIKE LINE OF mo_server->response->mt_header.
    DATA temp16 LIKE sy-tabix.

    mo_cut->set_header_field( n = `content-type`
                              v = `application/json` ).

    temp16 = sy-tabix.
    READ TABLE mo_server->response->mt_header WITH KEY n = `content-type` ASSIGNING <temp15>.
    sy-tabix = temp16.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = `application/json`
        act = <temp15>-v ).

  ENDMETHOD.

  METHOD test_get_response_cookie.

    DATA temp17 TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.
    CLEAR temp17.
    temp17-n = `sap-sessionid`.
    temp17-v = `ABC123`.
    INSERT temp17 INTO TABLE mo_server->response->mt_cookie.

    cl_abap_unit_assert=>assert_equals( exp = `ABC123`
                                        act = mo_cut->get_response_cookie( `sap-sessionid` ) ).

  ENDMETHOD.

  METHOD test_delete_resp_cookie.

    mo_cut->delete_response_cookie( `sap-contextid` ).

    cl_abap_unit_assert=>assert_equals( exp = `sap-contextid`
                                        act = mo_server->response->mv_cookie_deleted ).

  ENDMETHOD.

  METHOD test_set_session_stateful.

    mo_cut->set_session_stateful( 1 ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = mo_server->mv_stateful ).

  ENDMETHOD.

  METHOD test_request_cached.

    mo_server->request->mv_cdata = `first`.

    cl_abap_unit_assert=>assert_equals( exp = `first`
                                        act = mo_cut->get_cdata( ) ).

    " the resolved request object is cached per instance - a wrapper
    " always serves exactly one request, so swapping the server's
    " request object afterwards has no effect on it
    CREATE OBJECT mo_server->request.
    mo_server->request->mv_cdata = `second`.

    cl_abap_unit_assert=>assert_equals( exp = `first`
                                        act = mo_cut->get_cdata( ) ).

  ENDMETHOD.

  METHOD test_get_query.

    " cut at the FIRST `?` and left encoded - a later `?` is part of a value,
    " and sap-startup-params keeps its %26 / %3D exactly as they came
    DATA temp18 TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.
    CLEAR temp18.
    temp18-n = `~request_uri`.
    temp18-v = `/sap/bc/z2ui5?app_start=z&title=why?&sap-startup-params=a%3D1%26b%3D2`.
    INSERT temp18
           INTO TABLE mo_server->request->mt_header.

    cl_abap_unit_assert=>assert_equals( exp = `app_start=z&title=why?&sap-startup-params=a%3D1%26b%3D2`
                                        act = mo_cut->get_query( ) ).

  ENDMETHOD.

  METHOD test_get_query_none.

    DATA temp19 TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.
    CLEAR temp19.
    temp19-n = `~request_uri`.
    temp19-v = `/sap/bc/z2ui5`.
    INSERT temp19 INTO TABLE mo_server->request->mt_header.

    cl_abap_unit_assert=>assert_initial( mo_cut->get_query( ) ).

  ENDMETHOD.

  METHOD test_target_no_query.

    " no query: the url as given, no request_uri to override
    DATA ls_target TYPE /z2ui5/cl_ui5_util_http=>ty_s_client_target.
    ls_target = /z2ui5/cl_ui5_util_http=>client_target( destination = ``
                                                           url           = `https://host/path`
                                                           query         = `` ).

    cl_abap_unit_assert=>assert_equals( exp = `https://host/path`
                                        act = ls_target-url ).
    cl_abap_unit_assert=>assert_initial( ls_target-request_uri ).

  ENDMETHOD.

  METHOD test_target_destination.

    " through an RFC destination the url is the destination's: the query
    " travels as the ~request_uri header, with the leading ? the caller may
    " or may not have written
    DATA ls_target TYPE /z2ui5/cl_ui5_util_http=>ty_s_client_target.
    ls_target = /z2ui5/cl_ui5_util_http=>client_target( destination = `MY_DEST`
                                                           url           = ``
                                                           query         = `?a=1&b=2` ).

    cl_abap_unit_assert=>assert_initial( ls_target-url ).
    cl_abap_unit_assert=>assert_equals( exp = `?a=1&b=2`
                                        act = ls_target-request_uri ).

    ls_target = /z2ui5/cl_ui5_util_http=>client_target( destination = `MY_DEST`
                                                     url           = ``
                                                     query         = `a=1` ).

    cl_abap_unit_assert=>assert_equals( exp = `?a=1`
                                        act = ls_target-request_uri ).

  ENDMETHOD.

  METHOD test_target_url_query.

    " by url the query is appended to the url itself
    DATA ls_target TYPE /z2ui5/cl_ui5_util_http=>ty_s_client_target.
    ls_target = /z2ui5/cl_ui5_util_http=>client_target( destination = ``
                                                           url           = `https://host/path`
                                                           query         = `?a=1` ).

    cl_abap_unit_assert=>assert_equals( exp = `https://host/path?a=1`
                                        act = ls_target-url ).
    cl_abap_unit_assert=>assert_initial( ls_target-request_uri ).

  ENDMETHOD.

  METHOD test_target_url_has_query.

    " a url that already carries a query takes the next one with &
    DATA ls_target TYPE /z2ui5/cl_ui5_util_http=>ty_s_client_target.
    ls_target = /z2ui5/cl_ui5_util_http=>client_target( destination = ``
                                                           url           = `https://host/path?x=0`
                                                           query         = `a=1` ).

    cl_abap_unit_assert=>assert_equals( exp = `https://host/path?x=0&a=1`
                                        act = ls_target-url ).

  ENDMETHOD.

  METHOD test_target_none_is_url.

    " the destination NONE means "by url", like no destination at all
    DATA ls_target TYPE /z2ui5/cl_ui5_util_http=>ty_s_client_target.
    ls_target = /z2ui5/cl_ui5_util_http=>client_target( destination = `NONE`
                                                           url           = `https://host/path`
                                                           query         = `a=1` ).

    cl_abap_unit_assert=>assert_equals( exp = `https://host/path?a=1`
                                        act = ls_target-url ).
    cl_abap_unit_assert=>assert_initial( ls_target-request_uri ).

  ENDMETHOD.

  METHOD test_client_create_url.
    DATA lo_client TYPE REF TO object.
    FIELD-SYMBOLS <popup> TYPE any.

    " client_create is the Standard half (client_request decides between the
    " two): ABAP Cloud has no CL_HTTP_CLIENT, so there the method can only
    " raise, and a unit run reported that as an error of this test
    IF /z2ui5/cl_ui5_util_context=>check_abap_cloud( ) = abap_true.
      RETURN.
    ENDIF.

    " by url: a client comes back without the call going anywhere - the
    " dynamic CL_HTTP_CLIENT=>create_by_url only builds the object
    lo_client = /z2ui5/cl_ui5_util_http=>client_create( url = `https://localhost/never-called` ).

    cl_abap_unit_assert=>assert_bound( lo_client ).

    " and without a logon popup (0 = IF_HTTP_CLIENT=>CO_DISABLED): a 401 of
    " the remote has to come back as a 401, not as a communication error of
    " a work process that has no dialog to show the popup in
    ASSIGN lo_client->(`PROPERTYTYPE_LOGON_POPUP`) TO <popup>.
    IF <popup> IS NOT ASSIGNED.
      ASSIGN lo_client->(`IF_HTTP_CLIENT~PROPERTYTYPE_LOGON_POPUP`) TO <popup>.
    ENDIF.
    IF <popup> IS ASSIGNED.
      cl_abap_unit_assert=>assert_equals( exp = 0
                                          act = <popup> ).
    ENDIF.

  ENDMETHOD.

  METHOD test_request_missing.

    " a server object without a REQUEST attribute is refused with the
    " wrapper's own error, not with a dynamic ASSIGN surprise later
    DATA lo_cut TYPE REF TO /z2ui5/cl_ui5_util_http.
    DATA temp5 TYPE REF TO ltcl_fake_bare_server.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
    CREATE OBJECT temp5 TYPE ltcl_fake_bare_server.
    lo_cut = /z2ui5/cl_ui5_util_http=>factory( temp5 ).

    TRY.
        lo_cut->get_cdata( ).
        cl_abap_unit_assert=>fail( `a server without REQUEST must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        cl_abap_unit_assert=>assert_char_cp( exp = `*HTTP_SERVER_REQUEST_NOT_FOUND*`
                                             act = lx->get_text( ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD test_response_missing.

    DATA lo_cut TYPE REF TO /z2ui5/cl_ui5_util_http.
    DATA temp6 TYPE REF TO ltcl_fake_bare_server.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
    CREATE OBJECT temp6 TYPE ltcl_fake_bare_server.
    lo_cut = /z2ui5/cl_ui5_util_http=>factory( temp6 ).

    TRY.
        lo_cut->set_cdata( `x` ).
        cl_abap_unit_assert=>fail( `a server without RESPONSE must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        cl_abap_unit_assert=>assert_char_cp( exp = `*HTTP_SERVER_RESPONSE_NOT_FOUND*`
                                             act = lx->get_text( ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD test_header_strips_crlf.

    " a header name or value carrying CR/LF would split the header - both
    " characters are dropped before the stack sees them
    DATA temp20 TYPE string.
    DATA lv_cr LIKE temp20.
    DATA temp21 TYPE string.
    DATA lv_lf LIKE temp21.
    DATA ls_header TYPE /z2ui5/cl_ui5_util_context=>ty_s_name_value.
    FIELD-SYMBOLS <temp7> LIKE LINE OF mo_server->response->mt_header.
    DATA temp8 LIKE sy-tabix.
    temp20 = /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf(1).
    lv_cr = temp20.
    temp21 = /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf+1(1).
    lv_lf = temp21.

    mo_cut->set_header_field( n = |x-{ lv_cr }test|
                              v = |one{ lv_lf }two| ).

    temp8 = sy-tabix.
    READ TABLE mo_server->response->mt_header INDEX 1 ASSIGNING <temp7>.
    sy-tabix = temp8.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_header = <temp7>.
    cl_abap_unit_assert=>assert_equals( exp = `x-test`
                                        act = ls_header-n ).
    cl_abap_unit_assert=>assert_equals( exp = `onetwo`
                                        act = ls_header-v ).

  ENDMETHOD.

ENDCLASS.
