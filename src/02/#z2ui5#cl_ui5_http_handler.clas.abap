CLASS /z2ui5/cl_ui5_http_handler DEFINITION PUBLIC CREATE PROTECTED.

  PUBLIC SECTION.

    TYPES:
      BEGIN OF ty_s_http_req,
        method   TYPE string,
        body     TYPE string,
        path     TYPE string,
        t_params TYPE /z2ui5/if_client=>ty_t_name_value,
      END OF ty_s_http_req.

    CLASS-METHODS run
      IMPORTING
        server TYPE REF TO object                    OPTIONAL
        req    TYPE REF TO object                    OPTIONAL
        res    TYPE REF TO object                    OPTIONAL
          PREFERRED PARAMETER server.

    CLASS-METHODS factory_cloud
      IMPORTING
        req           TYPE REF TO object
        res           TYPE REF TO object
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_http_handler.

    CLASS-METHODS factory
      IMPORTING
        server        TYPE REF TO object OPTIONAL
        req           TYPE REF TO object OPTIONAL
        res           TYPE REF TO object OPTIONAL
          PREFERRED PARAMETER server
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_http_handler.

    METHODS main.

    " One roundtrip for a caller that holds no ICF server object: the
    " request comes in as a structure, the response goes out as one, and
    " any exception is already a 500 in it. Public, with its result type:
    " abap2UI5-addons/connector-rfc runs every request it receives through
    " the function module Z2UI5_FM_RFC_CONNECTOR with it - an RFC carries
    " no if_http_server, so run( ) and factory( )->main( ) do not fit
    " (maintainer decision 2026-11-28 closed the class; this is the same
    " exception as _check_csrf_rejected below)
    TYPES:
      BEGIN OF ty_s_http_res,
        body          TYPE string,
        status_code   TYPE i,
        status_reason TYPE string,
        BEGIN OF s_stateful,
          active   TYPE i,
          switched TYPE abap_bool,
        END OF s_stateful,
      END OF ty_s_http_res.

    CLASS-METHODS _main
      IMPORTING
        is_req        TYPE ty_s_http_req
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " CSRF defense (on by default; an app can opt out via z2ui5_if_ui5_exit~
    " set_config_http_post -> check_csrf_active = abap_false). Public: a
    " node in front of the framework applies the same rule to the request
    " the browser sent - the consumer nodes of abap2UI5-addons/
    " connector-http and connector-rfc, which forward the call without
    " the browser's Origin. Pure and
    " side-effect free so it is unit-testable
    " without a server mock: the caller reads the header values off the
    " request and passes them in. Returns abap_true only when the request is
    " to be rejected, i.e. csrf is active AND an Origin/Referer is present
    " AND its host authority differs from the app's own one - the Host
    " header, or X-Forwarded-Host when the exit trusts it
    " (check_trust_forwarded_host, see check_csrf_rejected_request).
    CLASS-METHODS _check_csrf_rejected
      IMPORTING
        active        TYPE abap_bool
        origin        TYPE clike
        referer       TYPE clike
        host          TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

  PROTECTED SECTION.

    CLASS-METHODS _http_post
      IMPORTING
        is_req        TYPE ty_s_http_req
        model_patch   TYPE string OPTIONAL
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    CLASS-METHODS _http_get
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    CLASS-DATA so_sticky_handler TYPE REF TO /z2ui5/cl_ui5_handler.

    DATA mo_server TYPE REF TO /z2ui5/cl_ui5_util_http.
    DATA ms_req    TYPE ty_s_http_req.
    DATA ms_res    TYPE ty_s_http_res.

    " the raw if_http_response of the ON-PREM ICF stack, captured dynamically
    " in factory( ) - only that stack carries the set_compression( ) hook
    " (see set_response). Stays unbound on the cloud stack, whose response
    " type does not exist in the cloud language version.
    DATA mo_response_onprem TYPE REF TO object.

    METHODS set_response.

    " The exit's own security headers, guarded like the config read in
    " _error_response. set_response runs AFTER the outer TRY of main( ), on
    " the error path too, and config_http_get( ) latches its cache only once
    " the exit returned: a GET whose set_config_http_get raised while the
    " page was built (a 500 by now) asked the exit a second time here, it raised
    " again, and the ICF stack dumped with no body and no status; on a POST
    " the GET exit ran here for the first time, unguarded. A raising exit now
    " costs its headers, not the response.
    " The page's response takes the headers from the config the page was
    " built from. Every other response - a roundtrip, a bundle, a HEAD, an
    " error - asks z2ui5_cl_ui5_user_exit=>security_headers( ), which does
    " not assemble the page config where no exit could have changed it.
    METHODS set_response_exit_headers.

    " A 405 names the methods the resource does take: RFC 9110 15.5.6 asks
    " for the Allow header on it, and a client or a proxy that probed with
    " OPTIONS reads the answer there. HEAD is one of them: the frontend's
    " own keep-alive and session end (main)
    METHODS set_response_allow.

    " What _main( ) does once the request is open: the verb decides, and
    " one catch turns whatever is raised into a 500. main( ) opens the
    " request itself - the CSRF gate asks the exit before anything is
    " routed - and comes here directly; _main( ) is the same for a caller
    " that hands over a request without a server object.
    CLASS-METHODS _dispatch
      IMPORTING
        is_req        TYPE ty_s_http_req
        model_patch   TYPE string OPTIONAL
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " The CSRF gate over THIS request: reads the headers the decision needs
    " and hands them to _check_csrf_rejected. Split off so the reads happen
    " only when the gate is active and only as far as the rule looks -
    " origin, referer just when origin is absent, the host only when there
    " is a source to compare it with. Each read is a dynamic call into the
    " ICF request, and a POST should not pay all four up front
    METHODS check_csrf_rejected_request
      IMPORTING
        is_config     TYPE /z2ui5/if_ui5_exit=>ty_s_http_config_post
      RETURNING
        VALUE(result) TYPE abap_bool.

    " The plain-text body of a 500 response: one header line naming the
    " framework version and the request method, then the full exception dump
    " (see z2ui5_cx_ui5_util_error=>get_text_full). Only reached when the exit
    " did not ask for hidden error details.
    CLASS-METHODS _error_body
      IMPORTING
        !val          TYPE REF TO cx_root
        !method       TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    " The whole 500 response for an exception that reached one of the three
    " top-level catches - main( ), _main( ) and _dispatch( ) share it. Everything it does is
    " guarded, because it RUNS INSIDE A CATCH BLOCK and a raise there is not
    " caught by its own TRY: it would replace the error report with an
    " unhandled dump. Two things can fail here. Reading
    " check_hide_error_details calls the user exit, which is arbitrary customer
    " code and a plausible cause of the very exception being reported; and
    " rendering the dump walks the exception chain. Both fall back rather than
    " raise. Same belt-and-braces as z2ui5_cl_ui5_handler=>main around
    " request_context_info( ) - an annotation that fails must not replace the
    " error it was meant to describe.
    CLASS-METHODS _error_response
      IMPORTING
        !val          TYPE REF TO cx_root
        !method       TYPE clike
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " Whether an exception chain carries the draft store's 'not found'
    " (NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND, z2ui5_cl_ui5_srv_draft=>read)
    " - the draft a request continued from expired, was cleaned up, or is
    " another user's. Answered as a 410 (_error_response)
    CLASS-METHODS _check_draft_gone
      IMPORTING
        !val          TYPE REF TO cx_root
      RETURNING
        VALUE(result) TYPE abap_bool.
  PRIVATE SECTION.
ENDCLASS.

CLASS /z2ui5/cl_ui5_http_handler IMPLEMENTATION.
  METHOD main.
            DATA temp80 TYPE /z2ui5/if_ui5_exit=>ty_s_http_config_post.
            DATA ls_config_post LIKE temp80.
              DATA lv_terminate TYPE string.
        DATA lx_fatal TYPE REF TO cx_root.

    " Outer top-level catch. _dispatch( ) carries one of its own and is where a
    " failing app lands, but three things run OUTSIDE it: get_req_info( ),
    " init_context( ) and the CSRF gate's call into the user exit - arbitrary
    " customer code. Without this TRY an exception in any of them leaves the
    " ICF stack to dump: no body, no status code and none of the security
    " headers - the state the WHEN OTHERS branch of _dispatch( )
    " exists to prevent. set_response( ) sits after ENDTRY so it runs on both
    " paths; this TRY does not cover it, and its own call into the user exit
    " (the security headers) is guarded where it happens.
    TRY.
        " the one place the Layer 0 request type meets the public one - both are
        " structurally identical, and the public signature stays free of
        " z2ui5_cl_ui5_util_http (see ty_s_http_req above)
        ms_req = ms_req.
MOVE-CORRESPONDING mo_server->get_req_info( ) TO ms_req.

        " open the request - the exit context, and with it the per-request
        " memo of the exit's POST config - and reset the per-request
        " GET-config cache up front: the CSRF gate below already asks the
        " user exit, and a rejected POST is never routed - without this the
        " exit would see the previous request's context and set_response( )
        " would emit the previous request's cached security headers. Once
        " per request: the routing below is _dispatch( ), not _main( ),
        " which would open the request a second time and make every reader
        " behind the gate ask the exit again
        /z2ui5/cl_ui5_user_exit=>init_context( ms_req ).
        CLEAR: /z2ui5/cl_ui5_http_get=>ss_config_http_get, /z2ui5/cl_ui5_http_get=>sv_config_http_get_set, /z2ui5/cl_ui5_http_get=>sv_if_none_match.

        " the validator of a conditional GET, for z2ui5_cl_ui5_http_get - only a GET
        " carries one worth reading: the read is a dynamic call into the ICF
        " request, and the shell is the one response that revalidates
        IF ms_req-method = `GET`.
          /z2ui5/cl_ui5_http_get=>sv_if_none_match = mo_server->get_header_field( `if-none-match` ).
        ENDIF.

        CASE ms_req-method.
          WHEN `HEAD` OR `POST`.
            " CSRF gate. It covers BOTH state-changing verbs: a POST runs the
            " app, and the HEAD below can terminate the stateful session. HEAD
            " is a CORS-simple method, so any page can send it with credentials
            " and the reply being opaque does not stop the call from executing.
            " The terminate also needs the `sap-terminate` header, which a
            " cross-origin page cannot add without a preflight - the gate is
            " the first fence there all the same. check_csrf_active defaults
            " to abap_true (seeded in z2ui5_cl_ui5_user_exit=>
            " set_config_http_post), so a cross-origin request is rejected
            " unless an app opts out via its own exit. This is the request's
            " one call into the exit's POST config: the monitor switch, the
            " draft cleanup and the error response read the same answer
            " (z2ui5_cl_ui5_user_exit=>config_http_post)
            CLEAR temp80.
            ls_config_post = temp80.
            /z2ui5/cl_ui5_user_exit=>config_http_post( CHANGING cs_config = ls_config_post ).

            IF check_csrf_rejected_request( ls_config_post ) = abap_true.
              CLEAR ms_res.
              ms_res-body = `CSRF validation failed - cross-origin request rejected`.
              ms_res-status_code = 403.
              ms_res-status_reason = `Forbidden`.
            ELSEIF ms_req-method = `HEAD`.
              " Two HEADs reach this node, both sent by the frontend
              " (core/Server.js): the session-terminate ping of endSession,
              " which carries `sap-terminate: session`, and the X-CSRF-Token
              " fetch of the token handshake, which a token layer in front -
              " an SAP approuter route with csrfProtection - answers and then
              " forwards here. Only the ping ends the stateful session: ending
              " it on the fetch would drop a stateful app's session in the
              " middle of the very handshake meant to let its next roundtrip
              " through.
              "
              " No RETURN before set_response( ) - that would send the reply
              " with status code 0 and none of the security headers. An empty
              " 200 through the normal tail keeps status and headers
              " consistent with every other reply, for both HEADs.
              "
              " Deliberate conflation, worth stating: to HTTP, HEAD on this
              " URL is "GET without a body" and should answer with the GET
              " shell's headers (a cache may fold a HEAD reply into its
              " stored GET entry). Here it is not - HEAD is repurposed as the
              " terminate ping and the token fetch, and set_response( )
              " answers both through the no-store branch (no ETag, no
              " revalidation), NOT with the shell's cache headers. That is the
              " wanted behaviour: a terminate ping answered from a cache
              " terminates nothing, and a no-store HEAD reply is what keeps
              " intermediaries from updating their stored GET shell from it.
              " Nothing but the framework's own frontend sends HEAD to this
              " node, so the generic-client reading of HEAD has no consumer
              " to serve.
              lv_terminate = mo_server->get_header_field( `sap-terminate` ).
              IF to_lower( lv_terminate ) = `session`.
                mo_server->set_session_stateful( 0 ).
              ENDIF.
              CLEAR ms_res.
              ms_res-status_code = 200.
              ms_res-status_reason = `OK`.
            ELSE.
              ms_res = _dispatch( is_req      = ms_req
                                  model_patch = mo_server->get_header_field( `x-abap2ui5-patch` ) ).
              IF ms_res-status_code = 200.
                mo_server->set_header_field( n = `x-abap2ui5-patch`
                                             v = `cells` ).
              ENDIF.
            ENDIF.
          WHEN OTHERS.
            ms_res = _dispatch( ms_req ).
        ENDCASE.

      CATCH cx_root INTO lx_fatal.
        ms_res = _error_response( val    = lx_fatal
                                  method = ms_req-method ).
    ENDTRY.

    set_response( ).

    " the request is answered: what the exit said for it is dropped here,
    " not carried in a stateful session until the next request opens
    /z2ui5/cl_ui5_user_exit=>close_context( ).

  ENDMETHOD.

  METHOD check_csrf_rejected_request.
    DATA lv_origin TYPE string.
    DATA lv_referer TYPE string.
    DATA lv_host TYPE string.
      DATA lv_rest_hosts TYPE string.

    IF is_config-check_csrf_active = abap_false.
      RETURN.
    ENDIF.

    " prefer Origin, fall back to Referer - the same order as the rule
    " below, so the second header is read only when the first is absent
    lv_origin = mo_server->get_header_field( `origin` ).
    IF lv_origin IS INITIAL.
      lv_referer = mo_server->get_header_field( `referer` ).
    ENDIF.
    " nothing to compare -> the rule allows the request (lenient by design,
    " see _check_csrf_rejected), so the host is not asked for either
    IF lv_origin IS INITIAL AND lv_referer IS INITIAL.
      RETURN.
    ENDIF.

    " behind a reverse proxy / web dispatcher that rewrites Host to the
    " internal name, Origin still carries the EXTERNAL one - comparing
    " against Host would then 403 every legitimate request. The proxy
    " puts the external authority into X-Forwarded-Host; prefer it when
    " present. First entry, deliberately: each hop appends the Host it
    " saw, so the first is the browser's and the last behind two proxies
    " is an internal name - the reasoning, and why the last entry is not
    " the fix for an appending proxy, is on the exit field
    " (z2ui5_if_ui5_exit=>ty_s_http_config_post-check_trust_forwarded_host).
    " The header is client-suppliable, so an installation without such a
    " proxy stops trusting it via that switch
    IF is_config-check_trust_forwarded_host = abap_true.
      lv_host = mo_server->get_header_field( `x-forwarded-host` ).
      SPLIT lv_host AT `,` INTO lv_host lv_rest_hosts ##NEEDED.
      " a list is written `a, b` as often as `a,b`, and a proxy may pad the
      " one entry it sends: the blank is no part of the authority, and left
      " on it the comparison with the Origin fails every POST with a 403
      lv_host = condense( lv_host ).
    ENDIF.
    " ... and a header whose first entry is EMPTY (`, internal:8000`, a lone
    " blank) names no authority at all: the Host header decides then, as
    " without the header. Left empty there was nothing to compare the
    " Origin with, and nothing to compare is an allowed request
    IF lv_host IS INITIAL.
      lv_host = mo_server->get_header_field( `host` ).
    ENDIF.

    result = _check_csrf_rejected( active  = abap_true
                                   origin  = lv_origin
                                   referer = lv_referer
                                   host    = lv_host ).

  ENDMETHOD.

  METHOD _check_csrf_rejected.
    DATA temp81 TYPE string.
    DATA lv_source LIKE temp81.
    DATA temp3 TYPE xsdboolean.

    IF active = abap_false.
      RETURN.
    ENDIF.

    " prefer Origin (sent on every cross-origin POST and on same-origin
    " fetch), fall back to Referer when Origin is absent
    IF origin IS NOT INITIAL.
      temp81 = origin.
    ELSE.
      temp81 = referer.
    ENDIF.
    lv_source = temp81.

    " lenient: nothing to compare -> allow (do not lock out proxies/old
    " clients that strip these headers); only an explicit mismatch is blocked
    IF lv_source IS INITIAL OR host IS INITIAL.
      RETURN.
    ENDIF.

    temp3 = boolc( /z2ui5/cl_ui5_util_context=>url_get_authority( lv_source ) <> /z2ui5/cl_ui5_util_context=>url_get_authority( host ) ).
    result = temp3.

  ENDMETHOD.

  METHOD factory.
      FIELD-SYMBOLS <response> TYPE any.

    IF server IS BOUND.
      CREATE OBJECT result.
      result->mo_server = /z2ui5/cl_ui5_util_http=>factory( server ).
      " generic field symbol on purpose: a typed one (REF TO object) makes
      " the dynamic ASSIGN cast, and REF TO if_http_response is not
      " IDENTICAL to REF TO object - a real stack raises an uncatchable
      " casting error there, the MOVE below widens legally instead
      " IS ASSIGNED, not sy-subrc (#1937 - see
      " z2ui5_cl_ui5_util_context=>unassign_data): a successful dynamic
      " ASSIGN does not reset sy-subrc on every release, and a stale 4 here
      " silently costs every response its compression. The symbol is
      " declared in this method and assigned once, so no UNASSIGN is needed
      ASSIGN server->(`RESPONSE`) TO <response>.
      IF <response> IS ASSIGNED.
        result->mo_response_onprem = <response>.
      ENDIF.
    ELSEIF req IS BOUND AND res IS BOUND.
      result = factory_cloud( req = req
                              res = res ).
    ELSE.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = `EMPTY_HTTP_HANDLER_CALL_ERROR - pass the ICF server object, or both req and res`.
    ENDIF.

  ENDMETHOD.

  METHOD factory_cloud.

    CREATE OBJECT result.
    result->mo_server = /z2ui5/cl_ui5_util_http=>factory_cloud( req = req
                                                               res = res ).

  ENDMETHOD.

  METHOD _http_get.

    " The page for a caller that hands over no request - and with it no
    " path: without one nothing says where the page will be opened from, so
    " it goes out without the bundle hint (_bundle_preload). _dispatch( ) asks
    " _http_get_page with the path of the request it routes.
    result = /z2ui5/cl_ui5_http_get=>_http_get_page( `` ).

  ENDMETHOD.

  METHOD run.

    DATA lo_handler TYPE REF TO /z2ui5/cl_ui5_http_handler.
    lo_handler = factory( server = server
                                req    = req
                                res    = res ).

    lo_handler->main( ).

  ENDMETHOD.

  METHOD set_response.

    " Conditional GET: the shell page travels with an ETag (see _get_etag)
    " and revalidation instead of no-store, so a browser that
    " still holds the current page gets a bodyless 304 instead of the whole
    " embedded frontend on every reload / FLP re-entry. Only the 200 shell -
    " the roundtrip data itself always travels via POST, which stays no-store
    " below, and an error body must never be revalidated into staying.
    " GET exactly, not HEAD: HEAD of this URL is the session-terminate ping,
    " deliberately answered no-store rather than as "GET without a body" -
    " the reasoning sits at the HEAD branch in main( ).
    " The 304 itself is decided in z2ui5_cl_ui5_http_get now, before the page is
    " assembled (see sv_if_none_match) - it arrives here as a bodyless 304
    " that still has to carry the tag and the revalidation policy. The
    " compare below stays for a 200 that reached this method without
    " main( ) having read the header (a direct _main( ) call), and costs one
    " header read on a full shell reply
    " The bundles (?z2ui5-bundle, ?z2ui5-bundle=devtools, ?z2ui5-bundle=cc)
    " revalidate the same way, each under its own tag - and so does a file
    " of the community controls (?z2ui5-bundle=cci), under the addon's
    DATA lv_bundle TYPE abap_bool.
    DATA temp4 TYPE xsdboolean.
    DATA lv_etag_get TYPE string.
      DATA temp82 TYPE string.
    DATA temp83 TYPE string.
    DATA lv_content_type LIKE temp83.
    DATA lv_contextid TYPE string.
    temp4 = boolc( ms_req-method = `GET`
AND /z2ui5/cl_ui5_http_get=>_is_bundle_request( ms_req-t_params ) = abap_true ).
    lv_bundle = temp4.
    lv_etag_get = ``.
    IF ms_req-method = `GET` AND ( ms_res-status_code = 200 OR ms_res-status_code = 304 ).
      IF lv_bundle = abap_true AND /z2ui5/cl_ui5_http_get=>_is_cci_request( ms_req-t_params ) = abap_true.
        temp82 = /z2ui5/cl_ui5_http_get=>_cci_etag( ms_req-t_params ).
      ELSEIF lv_bundle = abap_true.
        temp82 = /z2ui5/cl_ui5_http_get=>_bundle_etag( iv_devtools = /z2ui5/cl_ui5_http_get=>_is_devtools_request( ms_req-t_params )
iv_cc = /z2ui5/cl_ui5_http_get=>_is_cc_request( ms_req-t_params ) ).
      ELSE.
        temp82 = /z2ui5/cl_ui5_http_get=>sv_get_etag.
      ENDIF.
      lv_etag_get = temp82.
    ENDIF.
    IF lv_etag_get IS NOT INITIAL AND ms_res-status_code = 200
        AND /z2ui5/cl_ui5_util_context=>http_check_etag_match(
                if_none_match = mo_server->get_header_field( `if-none-match` )
                etag          = lv_etag_get ) = abap_true.
      ms_res-status_code   = 304.
      ms_res-status_reason = `Not Modified`.
      CLEAR ms_res-body.
    ENDIF.

    mo_server->set_cdata( ms_res-body ).

    " Always send an explicit Content-Type. Error bodies (403/500) are plain
    " text - serving them as text/plain, together with the X-Content-Type-
    " Options: nosniff header below, stops a container that defaults to
    " text/html from rendering a reflected app name / exception text as markup
    " (reflected-XSS). Success bodies are HTML for the GET shell, JavaScript
    " for the bundles and JSON for the POST roundtrip - and CSS for a
    " stylesheet of the community controls (_is_css_request).
    " nosniff is set here, not left to the exit's security headers alone: an
    " exit that ASSIGNS its own t_security_header instead of appending to it
    " (or one that raises, which costs its headers) dropped it from every
    " response, the 500 bodies with exception text included. It is never
    " wrong for any of these bodies; the exit's headers below still follow.
    IF ms_res-status_code >= 400.
      temp83 = `text/plain; charset=UTF-8`.
    ELSEIF lv_bundle = abap_true AND /z2ui5/cl_ui5_http_get=>_is_css_request( ms_req-t_params ) = abap_true.
      temp83 = `text/css; charset=UTF-8`.
    ELSEIF lv_bundle = abap_true.
      temp83 = `application/javascript; charset=UTF-8`.
    ELSEIF ms_req-method = `GET`.
      temp83 = `text/html; charset=UTF-8`.
    ELSE.
      temp83 = `application/json; charset=UTF-8`.
    ENDIF.
    lv_content_type = temp83.
    mo_server->set_header_field( n = `content-type`
                                 v = lv_content_type ).
    mo_server->set_header_field( n = `X-Content-Type-Options`
                                 v = `nosniff` ).

    " Ask the ICF runtime to gzip the response when the client accepts it.
    " Every body this handler sends is text (the frontend bundle, about
    " 354 KB; the GET page, about 12 KB; the POST roundtrip the model JSON),
    " so this is a 70-85% transfer cut on installations whose ICM profile does not
    " compress already - and a no-op on ones that do. Dynamic on purpose:
    " if_http_response does not exist in the cloud language version (the
    " platform router compresses there, mo_response_onprem stays unbound), and
    " the transpiled test backend's response shim simply lacks the method -
    " both must keep compiling and running, so a missing method is caught,
    " never declared. AFTER the content-type header: the default compression
    " mode decides based on the MIME type set at this point.
    IF mo_response_onprem IS BOUND.
      TRY.
          CALL METHOD mo_response_onprem->(`SET_COMPRESSION`).
        CATCH cx_root ##NO_HANDLER.
          " no compression support on this stack - the response stays plain
      ENDTRY.
    ENDIF.

    " Cache policy, per verb, BEFORE the exit's own headers below - so an
    " exit that sets cache-control itself still wins. The GET shell carries
    " no user or app data (everything the app shows travels via POST), so it
    " may be stored but must be revalidated - the ETag above turns that into
    " a 304. Every other response is roundtrip data, a 500 dump or a 403 and
    " stays no-store. The cache headers are this method's alone -
    " z2ui5_cl_ui5_user_exit sets none.
    "
    " A bundle asked for BY ITS VERSION - ?z2ui5-bundle=<build_hash>, which
    " the GET page hands its control (bundleVersion) - is the same bytes for
    " as long as that URL exists: a new frontend has a new hash, and the page
    " that names it is itself revalidated on every load. So it may be kept
    " without asking again, and a start costs no request for the frontend
    " at all. A bundle asked for without the version (a host that does not
    " know it) revalidates as before. The custom controls bundle is asked
    " for by ITS version (_is_bundle_versioned) and kept the same way.
    IF lv_etag_get IS NOT INITIAL AND lv_bundle = abap_true
        AND /z2ui5/cl_ui5_http_get=>_is_bundle_versioned( ms_req-t_params ) = abap_true.
      mo_server->set_header_field( n = `cache-control`
                                   v = `private, max-age=31536000, immutable` ).
      mo_server->set_header_field( n = `etag`
                                   v = lv_etag_get ).
    ELSEIF lv_etag_get IS NOT INITIAL.
      mo_server->set_header_field( n = `cache-control`
                                   v = `private, no-cache` ).
      mo_server->set_header_field( n = `etag`
                                   v = lv_etag_get ).
    ELSE.
      mo_server->set_header_field( n = `cache-control`
                                   v = `no-cache, no-store, must-revalidate` ).
      mo_server->set_header_field( n = `Pragma`
                                   v = `no-cache` ).
      mo_server->set_header_field( n = `Expires`
                                   v = `0` ).
    ENDIF.

    set_response_allow( ).

    " the exit's own headers (see set_response_exit_headers)
    set_response_exit_headers( ).

    mo_server->set_status( code   = ms_res-status_code
                           reason = ms_res-status_reason ).

    " transform cookie into header-based contextid handling
    IF ms_res-s_stateful-switched = abap_true.
      mo_server->set_session_stateful( ms_res-s_stateful-active ).
      IF mo_server->get_header_field( `sap-contextid-accept` ) = `header`.
        lv_contextid = mo_server->get_response_cookie( `sap-contextid` ).
        IF lv_contextid IS NOT INITIAL.
          mo_server->delete_response_cookie( `sap-contextid` ).
          mo_server->set_header_field( n = `sap-contextid`
                                       v = lv_contextid ).
        ENDIF.
      ENDIF.
    ELSE.
      lv_contextid = mo_server->get_header_field( `sap-contextid` ).
      IF lv_contextid IS NOT INITIAL.
        mo_server->set_header_field( n = `sap-contextid`
                                     v = lv_contextid ).
      ENDIF.
    ENDIF.

  ENDMETHOD.

  METHOD set_response_allow.

    IF ms_res-status_code = 405.
      mo_server->set_header_field( n = `Allow`
                                   v = `GET, HEAD, POST` ).
    ENDIF.

  ENDMETHOD.

  METHOD set_response_exit_headers.

    DATA lt_header TYPE /z2ui5/if_client=>ty_t_name_value.
    DATA ls_header LIKE LINE OF lt_header.
    TRY.
        IF /z2ui5/cl_ui5_http_get=>sv_config_http_get_set = abap_true.
          " the page: the config it was built from is this request's
          lt_header = /z2ui5/cl_ui5_http_get=>ss_config_http_get-t_security_header.
        ELSE.
          lt_header = /z2ui5/cl_ui5_user_exit=>security_headers( ).
        ENDIF.
      CATCH cx_root ##NO_HANDLER.
        " a raising exit costs its headers, not the response
    ENDTRY.

    LOOP AT lt_header INTO ls_header.
      " a policy the exit sends as a header (the enforcing one or the
      " -Report-Only one) has to allow the shell's inline script by its hash
      " exactly like the meta tag - see _csp_add_script_hash
      IF ls_header-n CP `content-security-policy*`.
        ls_header-v = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash( ls_header-v ).
      ENDIF.
      mo_server->set_header_field( n = ls_header-n
                                   v = ls_header-v ).
    ENDLOOP.

  ENDMETHOD.

  METHOD _http_post.
      DATA lo_post TYPE REF TO /z2ui5/cl_ui5_handler.
    DATA temp5 TYPE xsdboolean.
    DATA lo_action_before LIKE lo_post->mo_action.

    " the request itself is intentionally not wrapped - exceptions bubble up
    " to the single top-level catch in _dispatch( ), which turns them into a 500.
    " The sticky-handler bookkeeping at the end raises nothing, so it never
    " turns an already successful response into a 500
    IF so_sticky_handler IS NOT BOUND.
      CREATE OBJECT lo_post TYPE /z2ui5/cl_ui5_handler EXPORTING VAL = is_req-body.
    ELSE.
      lo_post = so_sticky_handler.
      lo_post->mv_request_json = is_req-body.
    ENDIF.
    " Reset the offer even when a sticky request carries no header.
    lo_post->mv_model_patch = model_patch.
    " a handler kept across requests IS the stateful session. Everything
    " else - F5, a bookmark, a new tab, a session the server let go - is a
    " stateless request, whatever the draft it restores says (see
    " z2ui5_cl_ui5_handler->mv_session_sticky); the app switches the session
    " on again with set_session_stateful( ), which a stale flag would turn
    " into a no-op
    temp5 = boolc( so_sticky_handler IS BOUND ).
    lo_post->mv_session_sticky = temp5.
    " ... and on ABAP Cloud there is none to switch on: the app is told so
    " through the handler and stays stateless (see
    " z2ui5_cl_ui5_handler->mv_session_stateless_only)
    lo_post->mv_session_stateless_only = /z2ui5/cl_ui5_util_context=>check_abap_cloud( ).

    " the only place the core's own response type meets the public one. Both
    " are structurally identical, so CORRESPONDING carries every field
    " including s_stateful - and the public signature stays free of a Layer 1
    " type (see ty_s_http_res above).
    "
    " A sticky handler that fails puts back the action the request started
    " with before the exception travels on to _dispatch( )'s single catch
    " (z2ui5_cl_ui5_handler->session_roll_back has the reasoning).
    " CLEANUP, not CATCH-and-RAISE: re-raising a variable typed cx_root is
    " "CX_STATIC_CHECK not caught or declared" for the extended check (the
    " static type could be one), while CLEANUP runs on the way out to the
    " handler in _dispatch( ) and lets the original exception pass untouched
    lo_action_before = lo_post->mo_action.
    TRY.
        result = result.
MOVE-CORRESPONDING lo_post->main( ) TO result.
      CLEANUP.
        IF so_sticky_handler IS BOUND.
          lo_post->session_roll_back( lo_action_before ).
        ENDIF.
    ENDTRY.

    IF lo_post->check_session_keep( ) = abap_true.
      so_sticky_handler = lo_post.
    ELSE.
      CLEAR so_sticky_handler.
    ENDIF.

  ENDMETHOD.

  METHOD _main.
        DATA lx TYPE REF TO cx_root.

    " A request without a server object - a test, a host that routes
    " itself. Nobody opened it, so it is opened and closed here, exactly
    " like main( ) does around its own routing; main( ) does not come
    " through this method, or every request would be opened twice. The
    " catch is for an
    " init_context( ) that raises - _dispatch( ) has its own.
    TRY.
        /z2ui5/cl_ui5_user_exit=>init_context( is_req ).
        CLEAR: /z2ui5/cl_ui5_http_get=>ss_config_http_get, /z2ui5/cl_ui5_http_get=>sv_config_http_get_set, /z2ui5/cl_ui5_http_get=>sv_if_none_match.

        result = _dispatch( is_req ).

      CATCH cx_root INTO lx.
        result = _error_response( val    = lx
                                  method = is_req-method ).
    ENDTRY.

    /z2ui5/cl_ui5_user_exit=>close_context( ).

  ENDMETHOD.

  METHOD _dispatch.
        DATA lx TYPE REF TO cx_root.

    " Single top-level catch for the whole request. The framework may raise
    " anywhere (e.g. a wrong app name in the URL -> CREATE OBJECT of an unknown
    " class in factory_first_start); any unhandled exception is turned into a
    " 500 whose body carries the exception text, so the frontend shows the real
    " reason instead of the SAP ICF 500 page, which suppresses that text.
    TRY.
        CASE is_req-method.
          WHEN `GET`.
            IF /z2ui5/cl_ui5_http_get=>_is_devtools_request( is_req-t_params ) = abap_true.
              result = /z2ui5/cl_ui5_http_get=>_http_get_devtools( ).
            ELSEIF /z2ui5/cl_ui5_http_get=>_is_cc_request( is_req-t_params ) = abap_true.
              result = /z2ui5/cl_ui5_http_get=>_http_get_cc( ).
            ELSEIF /z2ui5/cl_ui5_http_get=>_is_cci_request( is_req-t_params ) = abap_true.
              result = /z2ui5/cl_ui5_http_get=>_http_get_cci( is_req-t_params ).
            ELSEIF /z2ui5/cl_ui5_http_get=>_is_bundle_request( is_req-t_params ) = abap_true.
              result = /z2ui5/cl_ui5_http_get=>_http_get_bundle( is_req-path ).
            ELSE.
              result = /z2ui5/cl_ui5_http_get=>_http_get_page( is_req-path ).
            ENDIF.
          WHEN `POST`.
            result = _http_post( is_req      = is_req
                                 model_patch = model_patch ).
          WHEN OTHERS.
            " OPTIONS/PUT/DELETE/... - without this branch the response
            " would go out with status code 0
            CLEAR result.
            result-body = `Method Not Allowed`.
            result-status_code = 405.
            result-status_reason = `Method Not Allowed`.
        ENDCASE.

      CATCH cx_root INTO lx.
        result = _error_response( val    = lx
                                  method = is_req-method ).
    ENDTRY.

  ENDMETHOD.

  METHOD _error_response.
    DATA temp84 TYPE /z2ui5/if_ui5_exit=>ty_s_http_config_post.
    DATA ls_config_post LIKE temp84.
    DATA lv_body TYPE string.

    " The draft is gone: the routine end of every session left idle past
    " the expiry (draft_exp_time_in_hours), or one whose user changed. Not
    " a defect, so not the dump of one - a 410 the frontend recognizes and
    " answers with "session expired - restart" instead of the fatal
    " overlay with its source positions (core/Server.js, SESSION_EXPIRED).
    " The body is a fixed text, the same with or without hidden error
    " details: it names nothing of the system
    IF _check_draft_gone( val ) = abap_true.
      CLEAR result.
      result-body = `NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND - the session expired: ` &&
`the state of the previous request is no longer on the server. Restart the app`.
      result-status_code = 410.
      result-status_reason = `Gone`.
      RETURN.
    ENDIF.

    " In hardened installations the exit sets check_hide_error_details, so the
    " raw exception text (RTTI/class/DDIC names, dynamic-call failures, and the
    " system/user context the full dump carries) is replaced by a generic
    " message instead of leaking to the client.
    " Default is abap_false -> the real reason is returned as before.
    " The request's POST config, which the exit has usually answered
    " already (the CSRF gate) - then this is no call into customer code at
    " all. An exit that raised was not remembered and is asked again here.
    CLEAR temp84.
    ls_config_post = temp84.
    TRY.
        /z2ui5/cl_ui5_user_exit=>config_http_post( CHANGING cs_config = ls_config_post ).
      CATCH cx_root ##NO_HANDLER.
        " the exit is customer code and may be what failed in the first place.
        " Falling through leaves check_hide_error_details at its abap_false
        " default, which is the pre-exit behaviour: report the real reason
    ENDTRY.

    " the body is the only diagnostic the developer gets - the browser shows it
    " in the fatal-error overlay and nothing of it survives the roundtrip
    " anywhere else. Ship the FULL dump (whole previous chain with class,
    " source position, kernel id and exception attributes), not just the
    " outermost message: a MOVE_CAST or a failed dynamic call says nothing
    " without the cause below it
    IF ls_config_post-check_hide_error_details = abap_true.
      lv_body = `Internal Server Error`.
    ELSE.
      TRY.
          lv_body = _error_body( val    = val
                                 method = method ).
        CATCH cx_root.
          " rendering the dump walks the chain and reads each entry's
          " attributes; if that is what breaks, the outermost message is still
          " worth more to the developer than a bare status code
          TRY.
              lv_body = |abap2UI5 - unhandled exception in a { method } request: { val->get_text( ) }|.
            CATCH cx_root.
              lv_body = `Internal Server Error`.
          ENDTRY.
      ENDTRY.
    ENDIF.

    CLEAR result.
    result-body = lv_body.
    result-status_code = 500.
    result-status_reason = `Internal Server Error`.

  ENDMETHOD.

  METHOD _check_draft_gone.

    " the whole chain: the store's error arrives wrapped by whoever re-raised
    " it on the way up (the handler's request context among them). Guarded
    " like everything this runs for - it runs inside a CATCH block
    DATA lx LIKE val.
    lx = val.
    DO 20 TIMES.
      IF lx IS NOT BOUND.
        RETURN.
      ENDIF.
      TRY.
          IF lx->get_text( ) = `NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND`.
            result = abap_true.
            RETURN.
          ENDIF.
        CATCH cx_root.
          RETURN.
      ENDTRY.
      lx = lx->previous.
    ENDDO.

  ENDMETHOD.

  METHOD _error_body.

    DATA lv_nl LIKE /z2ui5/cl_ui5_util_context=>cv_char_util_newline.
    DATA temp85 TYPE string.
    DATA lv_request LIKE temp85.
    lv_nl = /z2ui5/cl_ui5_util_context=>cv_char_util_newline.

    " a failure before the request was read (get_req_info) knows no method
    " yet - the line then says so instead of leaving a gap in its place
    IF method IS INITIAL.
      temp85 = `an HTTP request`.
    ELSE.
      temp85 = |a { method } request|.
    ENDIF.
    lv_request = temp85.
    result = |abap2UI5 { /z2ui5/if_app=>version } - unhandled exception in { lv_request }| &&
             lv_nl && lv_nl && /z2ui5/cx_ui5_util_error=>get_text_full( val ).

  ENDMETHOD.

ENDCLASS.
