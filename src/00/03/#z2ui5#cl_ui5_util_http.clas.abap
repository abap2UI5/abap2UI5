CLASS /z2ui5/cl_ui5_util_http DEFINITION PUBLIC.

  PUBLIC SECTION.

    TYPES:
      BEGIN OF ty_s_http_req,
        method   TYPE string,
        body     TYPE string,
        path     TYPE string,
        t_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value,
        " the raw query string t_params was parsed from, see get_query
        query    TYPE string,
      END OF ty_s_http_req.

    CLASS-METHODS factory
      IMPORTING
        server        TYPE REF TO object
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_util_http.

    CLASS-METHODS factory_cloud
      IMPORTING
        req           TYPE REF TO object
        res           TYPE REF TO object
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_util_http.

    METHODS get_req_info
      RETURNING
        VALUE(result) TYPE ty_s_http_req.

    " the query string of the request, raw - everything after the FIRST `?`
    " of its URI, not decoded. What a proxy forwards: parsing it into
    " t_params and encoding it again is not guaranteed to give the same
    " string back (sap-startup-params, see url_param_get_tab)
    METHODS get_query
      RETURNING
        VALUE(result) TYPE string.

    METHODS get_header_field
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    METHODS get_cdata
      RETURNING
        VALUE(result) TYPE string.

    METHODS get_method
      RETURNING
        VALUE(result) TYPE string.

    METHODS set_cdata
      IMPORTING
        val TYPE clike.

    METHODS set_status
      IMPORTING
        !code  TYPE i
        reason TYPE clike.

    METHODS set_session_stateful
      IMPORTING
        val TYPE i.

    METHODS get_response_cookie
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    METHODS delete_response_cookie
      IMPORTING
        val TYPE clike.

    METHODS set_header_field
      IMPORTING
        !n TYPE clike
        v  TYPE clike.

    DATA mo_server_onprem  TYPE REF TO object.
    DATA mo_request_cloud  TYPE REF TO object.
    DATA mo_response_cloud TYPE REF TO object.

  PROTECTED SECTION.
    " resolved once per instance - every accessor would otherwise repeat
    " the dynamic ASSIGN on the server object
    DATA mo_request_onprem  TYPE REF TO object.
    DATA mo_response_onprem TYPE REF TO object.

    METHODS get_request_onprem
      RETURNING
        VALUE(result) TYPE REF TO object.

    METHODS get_response_onprem
      RETURNING
        VALUE(result) TYPE REF TO object.
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_util_http IMPLEMENTATION.

  METHOD delete_response_cookie.

    DATA temp14 TYPE string.
    DATA lv_val LIKE temp14.
      DATA object TYPE REF TO object.
    temp14 = val.
    lv_val = temp14.

    IF mo_server_onprem IS BOUND.

      object = get_response_onprem( ).

      CALL METHOD object->(`DELETE_COOKIE`)
        EXPORTING
          name = lv_val.

    ENDIF.

  ENDMETHOD.

  METHOD get_response_cookie.

    DATA temp15 TYPE string.
    DATA lv_val LIKE temp15.
      DATA object TYPE REF TO object.
    temp15 = val.
    lv_val = temp15.

    IF mo_server_onprem IS BOUND.

      object = get_response_onprem( ).

      CALL METHOD object->(`GET_COOKIE`)
        EXPORTING
          name  = lv_val
        IMPORTING
          value = result.

    ENDIF.

  ENDMETHOD.

  METHOD get_header_field.

    DATA temp16 TYPE string.
    DATA lv_val LIKE temp16.
      DATA object TYPE REF TO object.
    temp16 = val.
    lv_val = temp16.

    IF mo_server_onprem IS BOUND.

      object = get_request_onprem( ).

      CALL METHOD object->(`GET_HEADER_FIELD`)
        EXPORTING
          name  = lv_val
        RECEIVING
          value = result.

    ELSE.

      CALL METHOD mo_request_cloud->(`IF_WEB_HTTP_REQUEST~GET_HEADER_FIELD`)
        EXPORTING
          i_name  = lv_val
        RECEIVING
          r_value = result.

    ENDIF.

  ENDMETHOD.

  METHOD set_header_field.

    DATA temp17 TYPE string.
    DATA lv_n LIKE temp17.
    DATA temp18 TYPE string.
    DATA lv_v LIKE temp18.
      DATA temp19 TYPE string.
      DATA lv_cr LIKE temp19.
      DATA temp20 TYPE string.
      DATA lv_lf LIKE temp20.
      DATA object TYPE REF TO object.
    temp17 = n.
    lv_n = temp17.
    temp18 = v.
    lv_v = temp18.

    " strip CR/LF from both halves before they reach the stack: header names
    " and values are exit-suppliable (t_security_header), and an exit that
    " derives one from the request would otherwise hand a response-splitting
    " primitive to the client - the same reasoning as the attribute
    " escaping of z2ui5_cl_ui5_http_handler's GET page, applied to the header channel. The stack
    " may reject embedded CRLF itself, but nothing here should depend on it
    IF lv_n CA /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf
        OR lv_v CA /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf.
      temp19 = /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf(1).
      lv_cr = temp19.
      temp20 = /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf+1(1).
      lv_lf = temp20.
      lv_n = replace( val  = lv_n
                      sub  = lv_cr
                      with = ``
                      occ  = 0 ).
      lv_n = replace( val  = lv_n
                      sub  = lv_lf
                      with = ``
                      occ  = 0 ).
      lv_v = replace( val  = lv_v
                      sub  = lv_cr
                      with = ``
                      occ  = 0 ).
      lv_v = replace( val  = lv_v
                      sub  = lv_lf
                      with = ``
                      occ  = 0 ).
    ENDIF.

    IF mo_server_onprem IS BOUND.

      object = get_response_onprem( ).

      CALL METHOD object->(`SET_HEADER_FIELD`)
        EXPORTING
          name  = lv_n
          value = lv_v.

    ELSE.

      CALL METHOD mo_response_cloud->(`IF_WEB_HTTP_RESPONSE~SET_HEADER_FIELD`)
        EXPORTING
          i_name  = lv_n
          i_value = lv_v.

    ENDIF.

  ENDMETHOD.

  METHOD factory.

    CREATE OBJECT result.
    result->mo_server_onprem = server.

  ENDMETHOD.

  METHOD factory_cloud.

    CREATE OBJECT result.
    result->mo_request_cloud  = req.
    result->mo_response_cloud = res.

  ENDMETHOD.

  METHOD get_cdata.
      DATA object TYPE REF TO object.

    IF mo_server_onprem IS BOUND.

      object = get_request_onprem( ).

      CALL METHOD object->(`GET_CDATA`)
        RECEIVING
          data = result.

    ELSE.

      CALL METHOD mo_request_cloud->(`IF_WEB_HTTP_REQUEST~GET_TEXT`)
        RECEIVING
          r_value = result.

    ENDIF.

  ENDMETHOD.

  METHOD get_method.
      DATA object TYPE REF TO object.

    IF mo_server_onprem IS BOUND.

      object = get_request_onprem( ).

      CALL METHOD object->(`IF_HTTP_REQUEST~GET_METHOD`)
        RECEIVING
          method = result.

    ELSE.

      CALL METHOD mo_request_cloud->(`IF_WEB_HTTP_REQUEST~GET_METHOD`)
        RECEIVING
          r_value = result.

    ENDIF.

  ENDMETHOD.

  METHOD set_cdata.

    " a string, whatever clike the caller passed: IF_HTTP_RESPONSE~SET_CDATA
    " and IF_WEB_HTTP_RESPONSE~SET_TEXT both take a STRING, and a dynamic
    " call with a C actual for it is CX_SY_DYN_CALL_ILLEGAL_TYPE - the typed
    " call would have converted. Converted ONCE, above the branch, so both
    " halves get a string - passing the generic value through makes a CHAR
    " caller work on-prem and fail on cloud only
    DATA temp21 TYPE string.
    DATA lv_data LIKE temp21.
      DATA object TYPE REF TO object.
    temp21 = val.
    lv_data = temp21.

    IF mo_server_onprem IS BOUND.

      object = get_response_onprem( ).

      CALL METHOD object->(`SET_CDATA`)
        EXPORTING
          data = lv_data.

    ELSE.

      CALL METHOD mo_response_cloud->(`IF_WEB_HTTP_RESPONSE~SET_TEXT`)
        EXPORTING
          i_text = lv_data.

    ENDIF.

  ENDMETHOD.

  METHOD set_status.

    DATA temp22 TYPE string.
    DATA lv_reason LIKE temp22.
      DATA object TYPE REF TO object.
    temp22 = reason.
    lv_reason = temp22.

    IF mo_server_onprem IS BOUND.

      object = get_response_onprem( ).

      CALL METHOD object->(`IF_HTTP_RESPONSE~SET_STATUS`)
        EXPORTING
          code   = code
          reason = lv_reason.

    ELSE.

      CALL METHOD mo_response_cloud->(`IF_WEB_HTTP_RESPONSE~SET_STATUS`)
        EXPORTING
          i_code   = code
          i_reason = lv_reason.

    ENDIF.

  ENDMETHOD.

  METHOD set_session_stateful.

    IF mo_server_onprem IS BOUND.

      CALL METHOD mo_server_onprem->(`SET_SESSION_STATEFUL`)
        EXPORTING
          stateful = val.

      " stateful sessions are not released in ABAP Cloud - no-op there
    ENDIF.

  ENDMETHOD.

  METHOD get_request_onprem.
      FIELD-SYMBOLS <any> TYPE any.

    IF mo_request_onprem IS NOT BOUND.
      " IS ASSIGNED, not sy-subrc, and a RAISE rather than an ASSERT - see
      " the note at get_response_onprem below, which both share
      ASSIGN mo_server_onprem->(`REQUEST`) TO <any>.
      IF <any> IS NOT ASSIGNED.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING val = `HTTP_SERVER_REQUEST_NOT_FOUND - the server object has no REQUEST attribute`.
      ENDIF.
      mo_request_onprem = <any>.
    ENDIF.

    result = mo_request_onprem.

  ENDMETHOD.

  METHOD get_response_onprem.
      FIELD-SYMBOLS <any> TYPE any.

    IF mo_response_onprem IS NOT BOUND.
      " Both halves of this guard changed together, and both matter on the
      " path every single request takes (get_cdata / get_method /
      " get_header_field all come through here):
      "
      " IS ASSIGNED, not sy-subrc - a successful dynamic ASSIGN does not
      " reset sy-subrc on every release (#1937,
      " z2ui5_cl_ui5_util_context=>unassign_data), so a stale 4 left by an
      " earlier statement read as "the server has no RESPONSE" on the one
      " statement of the handler that cannot fail.
      "
      " ...and a RAISE rather than an ASSERT, because of what the failure
      " then costs: ASSERTION_FAILED is a short dump no TRY can take (the
      " reasoning is written out at z2ui5_cl_ui5_view_builder=>a), so it
      " bypasses the outer TRY of z2ui5_cl_ui5_http_handler=>main and the
      " request is answered with no body, no status code and none of the
      " security headers - the exact state that TRY exists to prevent.
      " The framework exception travels into it and comes back as a 500
      " naming the cause
      ASSIGN mo_server_onprem->(`RESPONSE`) TO <any>.
      IF <any> IS NOT ASSIGNED.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING val = `HTTP_SERVER_RESPONSE_NOT_FOUND - the server object has no RESPONSE attribute`.
      ENDIF.
      mo_response_onprem = <any>.
    ENDIF.

    result = mo_response_onprem.

  ENDMETHOD.

  METHOD get_req_info.

    " ~request_uri is read ONCE for the two fields taken from it: every
    " header read is a dynamic call into the request object, and this
    " method runs on every request. get_query( ) reads the header itself
    " and stays for a caller that wants the query alone
    DATA lv_uri TYPE string.
    lv_uri = get_header_field( `~request_uri` ).

    result-body     = get_cdata( ).
    result-method   = get_method( ).
    result-path     = get_header_field( `~path` ).
    IF lv_uri CS `?`.
      result-query = substring_after( val = lv_uri
                                      sub = `?` ).
      " the parameters of the query only: a URI without `?` is all path,
      " and url_param_get_tab read `/sap/bc/z2ui5` as a parameter of that
      " name. The `?` goes back in front, so a later one inside a value
      " (`title=why?`) is not taken for the start of the query
      result-t_params = /z2ui5/cl_ui5_util_context=>url_param_get_tab( |?{ result-query }| ).
    ENDIF.

  ENDMETHOD.

  METHOD get_query.

    DATA lv_uri TYPE string.
    lv_uri = get_header_field( `~request_uri` ).
    IF lv_uri CS `?`.
      result = substring_after( val = lv_uri
                                sub = `?` ).
    ENDIF.

  ENDMETHOD.

ENDCLASS.
