CLASS z2ui5_cl_ui5_http_handler DEFINITION PUBLIC.

  PUBLIC SECTION.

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

    TYPES:
      BEGIN OF ty_s_http_req,
        method   TYPE string,
        body     TYPE string,
        path     TYPE string,
        t_params TYPE z2ui5_if_client=>ty_t_name_value,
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
        VALUE(result) TYPE REF TO z2ui5_cl_ui5_http_handler.

    CLASS-METHODS factory
      IMPORTING
        server        TYPE REF TO object OPTIONAL
        req           TYPE REF TO object OPTIONAL
        res           TYPE REF TO object OPTIONAL
          PREFERRED PARAMETER server
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_cl_ui5_http_handler.

    CLASS-METHODS _http_post
      IMPORTING
        is_req        TYPE ty_s_http_req
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    CLASS-METHODS _http_get
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    METHODS main.

    CLASS-METHODS _main
      IMPORTING
        is_req        TYPE ty_s_http_req
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " NO caller in this repository - public API kept for app code that reads
    " the raw request outside a roundtrip (rule 5 guards the signature).
    " Candidate for the next deliberate API revision if it stays unused
    CLASS-METHODS get_request
      IMPORTING
        server        TYPE REF TO object OPTIONAL
        req           TYPE REF TO object OPTIONAL
        res           TYPE REF TO object OPTIONAL
          PREFERRED PARAMETER server
      RETURNING
        VALUE(result) TYPE ty_s_http_req.

    " CSRF defense (on by default; an app can opt out via z2ui5_if_ui5_exit~
    " set_config_http_post -> check_csrf_active = abap_false). Pure and
    " side-effect free so it is unit-testable
    " without a server mock: the caller reads the header values off the
    " request and passes them in. Returns abap_true only when the request is
    " to be rejected, i.e. csrf is active AND an Origin/Referer is present
    " AND its host authority differs from the app's own Host header.
    CLASS-METHODS _check_csrf_rejected
      IMPORTING
        active        TYPE abap_bool
        origin        TYPE clike
        referer       TYPE clike
        host          TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

  PROTECTED SECTION.
    CLASS-DATA so_sticky_handler TYPE REF TO z2ui5_cl_ui5_handler.

    DATA mo_server TYPE REF TO z2ui5_cl_ui5_util_http.
    DATA ms_req    TYPE ty_s_http_req.
    DATA ms_res    TYPE ty_s_http_res.

    " the raw if_http_response of the ON-PREM ICF stack, captured dynamically
    " in factory( ) - only that stack carries the set_compression( ) hook
    " (see set_response). Stays unbound on the cloud stack, whose response
    " type does not exist in the cloud language version.
    DATA mo_response_onprem TYPE REF TO object.

    METHODS set_response.

  PRIVATE SECTION.
    " The URL parameter that turns a GET of this node into the frontend as a
    " script of its own, for a page that embeds the component (see
    " _http_get_bundle). Without it a GET is the page, as it always was - the
    " one ICF node stays the direct way into abap2UI5.
    CONSTANTS c_bundle_param TYPE string VALUE `z2ui5-bundle`.

    " The value of c_bundle_param that asks for the DEVTOOLS bundle instead:
    " GET <node>?z2ui5-bundle=devtools answers the files of the developer
    " tools the page does not carry (z2ui5_cl_ui5f_preload=>get_devtools),
    " which z2ui5/devtools/DevTools.js loads with a <script> element the
    " first time the tools are opened. A value of the one parameter, not a
    " parameter of its own: ?z2ui5-devtools is the page's auto-open switch
    " (the tools open on load), and a GET with it is the page as always.
    CONSTANTS c_bundle_devtools TYPE string VALUE `devtools`.

    " The value of c_bundle_param that asks for the CUSTOM CONTROLS bundle:
    " GET <node>?z2ui5-bundle=cc answers the files of bundle/webapp/cc/
    " (z2ui5_cl_ui5f_preload=>get_cc), which the frontend bundle does not
    " carry - about one app in forty uses a control, and every page paid
    " for all of them. z2ui5/core/CustomControls loads it with a <script>
    " element before the first view that names a control is built.
    CONSTANTS c_bundle_cc TYPE string VALUE `cc`.

    " The parameter the custom controls bundle is asked BY ITS VERSION with:
    " ?z2ui5-bundle=cc&z2ui5-version=<z2ui5_cl_ui5f_preload=>cc_hash>. The
    " frontend bundle knows that digest (it is generated into its z2ui5/embed
    " module), so the answer may be kept without asking again - see
    " _is_bundle_versioned. A parameter of its own, not a part of the value:
    " the value stays the one word _is_cc_request compares.
    CONSTANTS c_bundle_version TYPE string VALUE `z2ui5-version`.

    " The value of c_bundle_param that asks for a file of the COMMUNITY
    " CONTROLS (abap2UI5-addons/custom-controls, the frontend namespace
    " z2ui5_cci): GET <node>?z2ui5-bundle=cci&z2ui5-name=<name> - see
    " _http_get_cci. Not a text of this repository: the addon generates its
    " controls and their libraries into classes of its own and this node
    " serves them, so the addon needs no BSP and no ICF node, and what a
    " page loads comes from the one endpoint it already talks to.
    CONSTANTS c_bundle_cci TYPE string VALUE `cci`.

    " ...and the parameter that names WHAT of them: a list of controls
    " (`ChartJs,Gauge`) or one library file (`lib/chart.umd.js`). The
    " grammar is the addon's; this class hands the value over and reads
    " one thing off it, the content type (_is_css_request).
    CONSTANTS c_bundle_name TYPE string VALUE `z2ui5-name`.

    " The class of the addon that answers, without its prefix: static
    " methods HASH and GET, each IMPORTING name TYPE string RETURNING
    " VALUE(result) TYPE string. The prefix is this installation's own
    " (_cci_class): the addon is renamed with the same name as the core
    " (its build-rename), so a core renamed to ZMYUI5 asks for
    " ZMYUI5_CL_CCI_BUNDLE, one in /CA2UI5/ for /CA2UI5/CL_CCI_BUNDLE - a
    " literal of the full name is not rewritten by the rename and would
    " ask for the original. A system without the addon, or with one from
    " before it had the class, has no such class - the request is a 404
    " then (_cci_call).
    CONSTANTS c_class_cci_bundle TYPE string VALUE `CL_CCI_BUNDLE`.

    " The token in the bundle's tail (bundle/tail/embed.js, NODE_PATH_TOKEN
    " in tools/app2abap/trans2abap.js) that _http_get_bundle replaces with
    " the path of the request as the system saw it.
    CONSTANTS c_bundle_node_path TYPE string VALUE `@z2ui5-node-path@`.

    " Per-request cache of the HTTP-GET exit config. Both _http_get (page body)
    " and set_response (security headers) need it; without the cache the user
    " exit set_config_http_get( ) would run twice on every GET of the page.
    " Reset where a request begins - main( ), or _main( ) when it is called
    " directly - after init_context( ), so the exit always sees the current
    " request context. Only the page fills it: every other response asks for
    " the exit's headers alone (set_response_exit_headers).
    CLASS-DATA ss_config_http_get     TYPE z2ui5_if_ui5_exit=>ty_s_http_config.
    CLASS-DATA sv_config_http_get_set TYPE abap_bool.

    CLASS-METHODS config_http_get
      RETURNING
        VALUE(result) TYPE z2ui5_if_ui5_exit=>ty_s_http_config.

    " The exit's own security headers, guarded like the config read in
    " _error_response. set_response runs AFTER the outer TRY of main( ), on
    " the error path too, and config_http_get( ) latches its cache only once
    " the exit returned: a GET whose set_config_http_get raised inside
    " _http_get (a 500 by now) asked the exit a second time here, it raised
    " again, and the ICF stack dumped with no body and no status; on a POST
    " the GET exit ran here for the first time, unguarded. A raising exit now
    " costs its headers, not the response.
    " The page's response takes the headers from the config the page was
    " built from. Every other response - a roundtrip, a bundle, a HEAD, an
    " error - asks z2ui5_cl_ui5_user_exit=>security_headers( ), which does
    " not assemble the page config where no exit could have changed it.
    METHODS set_response_exit_headers.

    " What _main( ) does once the request is open: the verb decides, and
    " one catch turns whatever is raised into a 500. main( ) opens the
    " request itself - the CSRF gate asks the exit before anything is
    " routed - and comes here directly; _main( ) is the same for a caller
    " that hands over a request without a server object.
    CLASS-METHODS _dispatch
      IMPORTING
        is_req        TYPE ty_s_http_req
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " The CSRF gate over THIS request: reads the headers the decision needs
    " and hands them to _check_csrf_rejected. Split off so the reads happen
    " only when the gate is active and only as far as the rule looks -
    " origin, referer just when origin is absent, the host only when there
    " is a source to compare it with. Each read is a dynamic call into the
    " ICF request, and every POST used to pay all four up front
    METHODS check_csrf_rejected_request
      IMPORTING
        is_config     TYPE z2ui5_if_ui5_exit=>ty_s_http_config_post
      RETURNING
        VALUE(result) TYPE abap_bool.

    " Cache of the assembled GET shell, per internal session. The body is a
    " pure function of the embedded frontend (constant per class load) and
    " the exit-supplied config parts, so it is rebuilt only when those parts
    " change - a system whose exit answers per-user (theme by user) simply
    " thrashes the key back to the rebuild that ran on every GET before the
    " cache existed. CLASS-DATA dies with the internal session, and on
    " stateless ICF (the overwhelming deployment) every GET IS a fresh
    " session: the cache hits inside a stateful session only, everywhere
    " else the miss path runs per page load - which is why nothing on it
    " may cost more than the rebuild itself (see _get_etag).
    " sv_get_etag doubles as the ETag set_response sends with the page and
    " compares against If-None-Match: version constant, build hash of the
    " embedded frontend and a digest of the cache key, so a redeployed
    " frontend (new embedded classes, same version constant) changes it
    " even between releases - a version-only tag would 304 a browser into
    " keeping a stale shell.
    CLASS-DATA sv_get_cache_key  TYPE string.
    CLASS-DATA sv_get_cache_body TYPE string.
    CLASS-DATA sv_get_etag       TYPE string.
    " ...and the key sv_get_etag was computed FOR. It cannot be read off
    " sv_get_cache_key: that one describes the cached BODY and is written
    " at the very end of _http_get( ), which a 304 never reaches - so after
    " one 304 for config A the body cache still said B while sv_get_etag
    " said A, and the next GET of B matched the BODY key, reused A's tag and
    " shipped `ETag: <A>` with body B. A browser that stored B under A's
    " validator is then 304'd into keeping it the next time A is current:
    " the stale shell this whole tag exists to prevent. One slot per fact
    CLASS-DATA sv_get_etag_key   TYPE string.

    " The If-None-Match header of THIS request, read in main( ) - the one
    " place that holds the server object - for the class-level _http_get( ),
    " which answers a matching validator with a bodyless 304 BEFORE the shell
    " is assembled. Consumed there (read once, then cleared), so a later
    " direct _main( ) call never meets the header of an earlier request.
    " Per request like ss_config_http_get, and reset with it
    CLASS-DATA sv_if_none_match  TYPE string.

    " a GET that asks for the bundle - the c_bundle_param in its URL
    CLASS-METHODS _is_bundle_request
      IMPORTING
        it_params     TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " a GET that asks for a bundle by its version: the frontend bundle with
    " the current build hash as the value of c_bundle_param, the custom
    " controls bundle with its own digest in c_bundle_version
    CLASS-METHODS _is_bundle_versioned
      IMPORTING
        it_params     TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " a GET that asks for the devtools bundle - c_bundle_param with the
    " value c_bundle_devtools
    CLASS-METHODS _is_devtools_request
      IMPORTING
        it_params     TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " a GET that asks for the custom controls bundle - c_bundle_param with
    " the value c_bundle_cc
    CLASS-METHODS _is_cc_request
      IMPORTING
        it_params     TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " a GET that asks for a file of the community controls - c_bundle_param
    " with the value c_bundle_cci
    CLASS-METHODS _is_cci_request
      IMPORTING
        it_params     TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " ...and whether what it names is a stylesheet (a name ending in .css)
    CLASS-METHODS _is_css_request
      IMPORTING
        it_params     TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " the value of c_bundle_name as the addon reads it - see the method
    CLASS-METHODS _cci_name
      IMPORTING
        it_params     TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE string.

    " the full name of the addon's class: c_class_cci_bundle behind the
    " prefix this class itself carries (Z2UI5_, ZMYUI5_, /CA2UI5/)
    CLASS-METHODS _cci_class
      RETURNING
        VALUE(result) TYPE string.

    " one of the two methods of the addon's class (HASH, GET) - initial
    " when the class or the method is not there
    CLASS-METHODS _cci_call
      IMPORTING
        iv_method     TYPE string
        iv_name       TYPE string
      RETURNING
        VALUE(result) TYPE string.

    " the validator of what a request for the community controls names -
    " initial when the addon does not know the name
    CLASS-METHODS _cci_etag
      IMPORTING
        it_params     TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE string.

    " a file of the community controls - see the method
    CLASS-METHODS _http_get_cci
      IMPORTING
        it_params     TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " the frontend as a script of its own - see the method. iv_path is the
    " path of THIS request as the system saw it (ty_s_http_req-path), which
    " the module at the end of the script tells the embedding page
    CLASS-METHODS _http_get_bundle
      IMPORTING
        iv_path       TYPE string
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " the developer tools as a script of their own - see the method
    CLASS-METHODS _http_get_devtools
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " the custom controls as a script of their own - see the method
    CLASS-METHODS _http_get_cc
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " the bodyless 304 for a request whose If-None-Match (sv_if_none_match,
    " consumed here) holds iv_etag - initial when it does not, and the GET
    " assembles its body
    CLASS-METHODS _http_not_modified
      IMPORTING
        iv_etag       TYPE string
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " the validator of a bundle response: the frontend bundle's, the
    " devtools bundle's, which changes with the devtools files alone, or
    " the custom controls bundle's, which changes with the controls alone
    CLASS-METHODS _bundle_etag
      IMPORTING
        iv_devtools   TYPE abap_bool
        iv_cc         TYPE abap_bool DEFAULT abap_false
      RETURNING
        VALUE(result) TYPE string.

    " a cache validator, not a cryptographic hash - see the method
    CLASS-METHODS _get_etag
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE string.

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

    " The whole 500 response for an exception that reached one of the two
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

    "! the extra attributes of the bootstrap script tag from the exit's
    "! t_add_config - a row whose name is no attribute name is left out
    CLASS-METHODS _bootstrap_attributes
      IMPORTING
        t_add_config  TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE string.

    " the page itself - _http_get( ) for a request whose path is known.
    " iv_path is the path of THIS request as the system saw it
    " (ty_s_http_req-path), which decides the bundle hint (_bundle_preload);
    " empty when nobody knows it
    CLASS-METHODS _http_get_page
      IMPORTING
        iv_path       TYPE string
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    " the <link rel="preload"> that announces the frontend bundle with the
    " page - or nothing, for a path the hint is not guaranteed to match on
    " (see the method)
    CLASS-METHODS _bundle_preload
      IMPORTING
        iv_path       TYPE string
      RETURNING
        VALUE(result) TYPE string.

    " data-sap-ui-libs for the bootstrap tag - or nothing, when the exit
    " names the libraries itself (see the method)
    CLASS-METHODS _bootstrap_libs
      IMPORTING
        t_add_config  TYPE z2ui5_if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE string.

    " the directive the shell script's hash goes into - and, with -elem,
    " its element-only twin; _csp_add_script_hash finds it in a policy and
    " _csp_script_src_end measures past it
    CONSTANTS c_csp_script_src TYPE string VALUE `script-src`.

    " a content security policy - the exit's meta tag or a header value -
    " with the shell script's hash added to its script-src (see the method)
    CLASS-METHODS _csp_add_script_hash
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE string.

    " the offset right behind the directive name script-src or
    " script-src-elem that starts at iv_hit of the lower-cased policy - or -1
    " when the match is part of another name, or is script-src-attr
    CLASS-METHODS _csp_script_src_end
      IMPORTING
        iv_lower      TYPE string
        iv_hit        TYPE i
      RETURNING
        VALUE(result) TYPE i.

    " where the sources of the directive whose name ends at iv_off stop: at
    " the next ; - or at the quote that closes a meta tag's content
    " attribute, or at the end of a header value
    CLASS-METHODS _csp_directive_stop
      IMPORTING
        iv_lower      TYPE string
        iv_off        TYPE i
      RETURNING
        VALUE(result) TYPE i.

ENDCLASS.


CLASS z2ui5_cl_ui5_http_handler IMPLEMENTATION.

  METHOD main.

    " Outer top-level catch. _dispatch( ) carries one of its own and is where a
    " failing app lands, but three things run OUTSIDE it and used to be
    " unprotected: get_req_info( ), init_context( ) and the CSRF gate's call
    " into the user exit - arbitrary customer code. An exception in any of
    " them left the ICF stack to dump: no body, no status code and none of
    " the security headers - the state the WHEN OTHERS branch of _dispatch( )
    " exists to prevent. set_response( ) sits after ENDTRY so it runs on both
    " paths; this TRY does not cover it, and its own call into the user exit
    " (the security headers) is guarded where it happens.
    TRY.
        " the one place the Layer 0 request type meets the public one - both are
        " structurally identical, and the public signature stays free of
        " z2ui5_cl_ui5_util_http (see ty_s_http_req above)
        ms_req = CORRESPONDING #( BASE ( ms_req ) mo_server->get_req_info( ) ).

        " open the request - the exit context, and with it the per-request
        " memo of the exit's POST config - and reset the per-request
        " GET-config cache up front: the CSRF gate below already asks the
        " user exit, and a rejected POST is never routed - without this the
        " exit would see the previous request's context and set_response( )
        " would emit the previous request's cached security headers. Once
        " per request: the routing below is _dispatch( ), not _main( ),
        " which would open the request a second time and make every reader
        " behind the gate ask the exit again
        z2ui5_cl_ui5_user_exit=>init_context( ms_req ).
        CLEAR: ss_config_http_get, sv_config_http_get_set, sv_if_none_match.

        " the validator of a conditional GET, for _http_get( ) - only a GET
        " carries one worth reading: the read is a dynamic call into the ICF
        " request, and the shell is the one response that revalidates
        IF ms_req-method = `GET`.
          sv_if_none_match = mo_server->get_header_field( `if-none-match` ).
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
            DATA(ls_config_post) = VALUE z2ui5_if_ui5_exit=>ty_s_http_config_post( ).
            z2ui5_cl_ui5_user_exit=>config_http_post( CHANGING cs_config = ls_config_post ).

            IF check_csrf_rejected_request( ls_config_post ) = abap_true.
              ms_res = VALUE #( body          = `CSRF validation failed - cross-origin request rejected`
                                status_code   = 403
                                status_reason = `Forbidden` ).
            ELSEIF ms_req-method = `HEAD`.
              " Two HEADs reach this node, both sent by the frontend
              " (core/Server.js): the session-terminate ping of endSession,
              " which carries `sap-terminate: session`, and the X-CSRF-Token
              " fetch of the token handshake, which a token layer in front -
              " an SAP approuter route with csrfProtection - answers and then
              " forwards here. Only the ping ends the stateful session. This
              " branch ended it on every HEAD before the handshake existed;
              " on the fetch that would drop a stateful app's session in the
              " middle of the very handshake meant to let its next roundtrip
              " through.
              "
              " The ping used to RETURN before set_response( ), which sent the
              " reply with status code 0 and none of the security headers. An
              " empty 200 through the normal tail keeps status and headers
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
              DATA(lv_terminate) = mo_server->get_header_field( `sap-terminate` ).
              IF to_lower( lv_terminate ) = `session`.
                mo_server->set_session_stateful( 0 ).
              ENDIF.
              ms_res = VALUE #( status_code   = 200
                                status_reason = `OK` ).
            ELSE.
              ms_res = _dispatch( ms_req ).
            ENDIF.
          WHEN OTHERS.
            ms_res = _dispatch( ms_req ).
        ENDCASE.

      CATCH cx_root INTO DATA(lx_fatal).
        ms_res = _error_response( val    = lx_fatal
                                  method = ms_req-method ).
    ENDTRY.

    set_response( ).

    " the request is answered: what the exit said for it is dropped here,
    " not carried in a stateful session until the next request opens
    z2ui5_cl_ui5_user_exit=>close_context( ).

  ENDMETHOD.

  METHOD check_csrf_rejected_request.

    IF is_config-check_csrf_active = abap_false.
      RETURN.
    ENDIF.

    " prefer Origin, fall back to Referer - the same order as the rule
    " below, so the second header is read only when the first is absent
    DATA(lv_origin) = mo_server->get_header_field( `origin` ).
    DATA lv_referer TYPE string.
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
    DATA(lv_host) = COND string(
        WHEN is_config-check_trust_forwarded_host = abap_true
        THEN mo_server->get_header_field( `x-forwarded-host` ) ).
    IF lv_host IS INITIAL.
      lv_host = mo_server->get_header_field( `host` ).
    ELSE.
      SPLIT lv_host AT `,` INTO lv_host DATA(lv_rest_hosts) ##NEEDED.
    ENDIF.

    result = _check_csrf_rejected( active  = abap_true
                                   origin  = lv_origin
                                   referer = lv_referer
                                   host    = lv_host ).

  ENDMETHOD.

  METHOD _check_csrf_rejected.

    IF active = abap_false.
      RETURN.
    ENDIF.

    " prefer Origin (sent on every cross-origin POST and on same-origin
    " fetch), fall back to Referer when Origin is absent
    DATA(lv_source) = COND string( WHEN origin IS NOT INITIAL
                                   THEN origin
                                   ELSE referer ).

    " lenient: nothing to compare -> allow (do not lock out proxies/old
    " clients that strip these headers); only an explicit mismatch is blocked
    IF lv_source IS INITIAL OR host IS INITIAL.
      RETURN.
    ENDIF.

    result = xsdbool( z2ui5_cl_ui5_util_context=>url_get_authority( lv_source ) <> z2ui5_cl_ui5_util_context=>url_get_authority( host ) ).

  ENDMETHOD.

  METHOD _csp_add_script_hash.

    " The shell's one inline script (z2ui5_cl_ui5f_preload=>get) is allowed
    " by its hash, not by 'unsafe-inline': every script-src and
    " script-src-elem directive of the policy gets the hash source appended.
    " The default policy carries no 'unsafe-inline' for scripts, so without
    " the hash the page would not boot - and with it, no other inline script,
    " inline event handler or javascript: URL runs, whatever reaches the page.
    "
    " A directive that says 'unsafe-inline' itself is left alone, unless it
    " already carries a hash or a nonce: there the exit decided that inline
    " script runs, and a hash would silently take that back (a browser
    " ignores 'unsafe-inline' next to any hash). That is how an exit opts
    " back in - REPLACE `script-src 'self'` WITH `script-src 'self'
    " 'unsafe-inline'` - and how a policy that replaces the whole tag and
    " still carries the old default keeps working as it did.
    " script-src-attr is not touched: it governs event handler attributes,
    " which a hash does not allow. default-src neither: it covers styles too,
    " and a hash there would switch UI5's inline styles off.
    DATA lv_offset  TYPE i.
    DATA lv_hit     TYPE i.
    DATA lv_end     TYPE i.
    DATA lv_stop    TYPE i.
    DATA lv_sources TYPE string.

    result = val.
    DATA(lv_source) = |'{ z2ui5_cl_ui5f_preload=>script_hash }'|.
    DATA(lv_source_lower) = to_lower( lv_source ).
    IF val IS INITIAL.
      RETURN.
    ENDIF.

    DATA(lv_lower) = to_lower( result ).
    DO.
      lv_hit = find( val = lv_lower
                     sub = c_csp_script_src
                     off = lv_offset ).
      IF lv_hit < 0.
        EXIT.
      ENDIF.
      lv_offset = lv_hit + strlen( c_csp_script_src ).
      lv_end = _csp_script_src_end( iv_lower = lv_lower
                                    iv_hit   = lv_hit ).
      IF lv_end < 0.
        CONTINUE.
      ENDIF.

      lv_stop = _csp_directive_stop( iv_lower = lv_lower
                                     iv_off   = lv_end ).
      lv_sources = substring( val = lv_lower
                              off = lv_end
                              len = lv_stop - lv_end ).
      IF find( val = lv_sources
               sub = `'unsafe-inline'` ) >= 0
          AND find( val = lv_sources
                    sub = `'sha` ) < 0
          AND find( val = lv_sources
                    sub = `'nonce-` ) < 0.
        lv_offset = lv_stop.
        CONTINUE.
      ENDIF.
      " an exit that listed the hash itself gets no second copy - decided
      " per directive: it used to be one find( ) over the whole policy, so a
      " hash the exit wrote into script-src kept script-src-elem (which
      " governs <script> elements when present) from getting one, and the
      " shell did not boot
      IF find( val = lv_sources
               sub = lv_source_lower ) >= 0.
        lv_offset = lv_stop.
        CONTINUE.
      ENDIF.

      result = substring( val = result
                          len = lv_stop ) && | { lv_source }| &&
               substring( val = result
                          off = lv_stop ).
      lv_lower  = to_lower( result ).
      lv_offset = lv_stop + strlen( lv_source ) + 1.
    ENDDO.

  ENDMETHOD.

  METHOD _csp_script_src_end.

    " the characters a directive name is made of - a match with one of them
    " right before or right after it is part of a longer name or host
    CONSTANTS lc_name_chars TYPE string VALUE `abcdefghijklmnopqrstuvwxyz0123456789-`.
    DATA lv_char TYPE string.

    result = -1.
    IF iv_hit > 0.
      lv_char = substring( val = iv_lower
                           off = iv_hit - 1
                           len = 1 ).
      IF lv_char CO lc_name_chars.
        RETURN.
      ENDIF.
    ENDIF.

    DATA(lv_end) = iv_hit + strlen( c_csp_script_src ).
    IF strlen( iv_lower ) >= lv_end + 5.
      lv_char = substring( val = iv_lower
                           off = lv_end
                           len = 5 ).
      CASE lv_char.
        WHEN `-elem`.
          lv_end = lv_end + 5.
        WHEN `-attr`.
          " handler attributes - a hash does not allow them, see
          " _csp_add_script_hash
          RETURN.
      ENDCASE.
    ENDIF.

    IF strlen( iv_lower ) > lv_end.
      lv_char = substring( val = iv_lower
                           off = lv_end
                           len = 1 ).
      IF lv_char CO lc_name_chars.
        RETURN.
      ENDIF.
    ENDIF.
    result = lv_end.

  ENDMETHOD.

  METHOD _csp_directive_stop.

    result = strlen( iv_lower ).
    DATA(lv_semicolon) = find( val = iv_lower
                               sub = `;`
                               off = iv_off ).
    IF lv_semicolon >= 0.
      result = lv_semicolon.
    ENDIF.
    DATA(lv_quote) = find( val = iv_lower
                           sub = `"`
                           off = iv_off ).
    IF lv_quote >= 0 AND lv_quote < result.
      result = lv_quote.
    ENDIF.

  ENDMETHOD.

  METHOD factory.

    IF server IS BOUND.
      result = NEW #( ).
      result->mo_server = z2ui5_cl_ui5_util_http=>factory( server ).
      " generic field symbol on purpose: a typed one (REF TO object) makes
      " the dynamic ASSIGN cast, and REF TO if_http_response is not
      " IDENTICAL to REF TO object - a real stack raises an uncatchable
      " casting error there, the MOVE below widens legally instead
      FIELD-SYMBOLS <response> TYPE any.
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
      RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
        EXPORTING
          val = `EMPTY_HTTP_HANDLER_CALL_ERROR`.
    ENDIF.

  ENDMETHOD.

  METHOD factory_cloud.

    result = NEW #( ).
    result->mo_server = z2ui5_cl_ui5_util_http=>factory_cloud( req = req
                                                               res = res ).

  ENDMETHOD.

  METHOD config_http_get.

    IF sv_config_http_get_set = abap_false.
      DATA(lo_user_exit) = z2ui5_cl_ui5_user_exit=>get_instance( ).
      lo_user_exit->set_config_http_get( CHANGING cs_config = ss_config_http_get ).
      sv_config_http_get_set = abap_true.
    ENDIF.
    result = ss_config_http_get.

  ENDMETHOD.

  METHOD _bootstrap_attributes.

    " The escape covers the quote characters only: a NAME with a blank or an
    " `=` in it (`data-x onload=y data-z`) still rendered as several
    " attributes of the bootstrap tag. So a name has to be an attribute
    " name - letters, digits, `_ . - :`, not starting with a digit or one of
    " `. - :` (the XML name rule the view builder holds its names to) - and
    " a row whose name is not one is left out
    LOOP AT t_add_config REFERENCE INTO DATA(lr_config).
      DATA(lv_name) = lr_config->n.
      DATA(lv_first) = substring( val = lv_name && ` `
                                  len = 1 ).
      IF lv_name IS INITIAL
         OR lv_name CN `abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-:`
         OR lv_first CA `0123456789.-:`.
        CONTINUE.
      ENDIF.
      result = |{ result } { lv_name }='{ z2ui5_cl_ui5_util_context=>c_escape_html( lr_config->v ) }'|.
    ENDLOOP.

  ENDMETHOD.

  METHOD _http_get.

    " The page for a caller that hands over no request - and with it no
    " path: without one nothing says where the page will be opened from, so
    " it goes out without the bundle hint (_bundle_preload). _dispatch( ) asks
    " _http_get_page with the path of the request it routes.
    result = _http_get_page( `` ).

  ENDMETHOD.

  METHOD _bundle_preload.

    " The frontend bundle, announced with the page. Without the hint the
    " browser learns of it last: the page, then sap-ui-core, then the
    " page's own app has to render before its z2ui5.embed.Container asks
    " for ?z2ui5-bundle=<build hash> - a third of a megabyte that could
    " have been on its way while UI5 booted. Measured in headless Chromium
    " against the transpiled dev server (cold cache, 40 ms latency), this
    " hint and the sap.m one (_bootstrap_libs) take the first view from
    " about 3.5 s to about 2.8 s.
    "
    " A preload the loader does not match is a wasted download - the reason
    " the page preloads nothing of UI5's own (see _http_get_page) - and here
    " it would be the whole frontend twice, plus a console warning. So the
    " hint is the URL the control builds, or it is not there:
    "
    " - The control (embed/Container.js, sameOriginUrl + loadFrontend) asks
    "   for <origin><path of the page>?z2ui5-bundle=<bundleVersion>, the
    "   path being window.location.pathname without its trailing slashes and
    "   bundleVersion the build hash _http_get_page hands the page's
    "   component. The hint is the RELATIVE reference ?z2ui5-bundle=<hash>,
    "   which the browser resolves against the same location: the page's
    "   path stays, its query (sap-client, app_start) and its fragment go,
    "   exactly like in the control's URL. Relative on purpose - the path
    "   the system saw is not the path the browser has behind a proxy that
    "   puts the system under a prefix of its own (see _http_get_bundle),
    "   and a relative reference needs neither.
    " - The one difference is a trailing slash: the control drops it, a
    "   relative reference keeps it. So a page asked for under a path that
    "   ends in one gets no hint - nor does a path that begins with //,
    "   which the control refuses as an endpoint altogether, and a request
    "   whose path nobody knows (a direct _http_get( )). The root path / is
    "   the exception the control makes itself.
    " - The hash is lower-case hex, so encodeURIComponent( ) leaves it as it
    "   is, and nothing has to be escaped for the attribute either.
    " - The request mode is the script element's: no crossorigin attribute
    "   on either, so both are no-cors requests with the page's credentials,
    "   and the browser hands the preloaded response to the script.
    " - The policy: a preload with as="script" is checked against script-src
    "   like the script it stands for, the same URL on the page's own
    "   origin - what the page may load, it may announce. It is a <link>
    "   outside the inline script, whose CSP hash stays what it was.
    "
    " What stays open is a proxy that adds or drops the trailing slash
    " between the browser and the system: the path here would say one thing
    " and the address bar the other. The page still works - the bundle is
    " then loaded once more, by the control.
    DATA(lv_len) = strlen( iv_path ).
    IF lv_len = 0.
      RETURN.
    ENDIF.
    IF lv_len > 1
        AND ( substring( val = iv_path
                         off = lv_len - 1
                         len = 1 ) = `/`
              OR substring( val = iv_path
                            len = 2 ) = `//` ).
      RETURN.
    ENDIF.

    result = |<link rel="preload" as="script" href="?{ c_bundle_param }={ z2ui5_cl_ui5f_preload=>build_hash }">\n|.

  ENDMETHOD.

  METHOD _bootstrap_libs.

    " sap.m, named on the bootstrap tag. The frontend needs the library on
    " every start (its manifest declares it), but the page's own app does
    " not - it is one view with one control - so UI5 used to learn of sap.m
    " only when the control created the frontend's component: sap-ui-core,
    " the page's app, the bundle, and only then sap/m/library-preload.js,
    " the largest request of the start. Named here, UI5 loads it with the
    " core, next to the bundle (_bundle_preload). No <link rel="preload">
    " for it - UI5 builds that URL, and the page cannot (see
    " _http_get_page); the bootstrap attribute lets the loader ask itself.
    "
    " An exit that names the libraries itself keeps the last word. HTML
    " takes the FIRST of two attributes with one name, and the exit's rows
    " come after this one (_bootstrap_attributes), so a second
    " data-sap-ui-libs would silently be the one that is dropped; and UI5
    " lets the single attribute override the same entry of
    " data-sap-ui-config, so a libs entry in there would lose as well.
    " Either one, and nothing is added. sap.m is NOT merged into the exit's
    " value: the list and its order are the installation's decision, and
    " nothing breaks without it - the component still loads sap.m when it
    " is created, as it always did.
    " Attribute names are case-insensitive, hence to_lower.
    LOOP AT t_add_config REFERENCE INTO DATA(lr_config).
      DATA(lv_name) = to_lower( lr_config->n ).
      IF lv_name = `data-sap-ui-libs`.
        RETURN.
      ENDIF.
      IF lv_name = `data-sap-ui-config` AND to_lower( lr_config->v ) CS `libs`.
        RETURN.
      ENDIF.
    ENDLOOP.

    result = ` data-sap-ui-libs="sap.m"`.

  ENDMETHOD.

  METHOD _http_get_page.

    DATA(ls_config) = config_http_get( ).

    " the two hints that let the browser start on the frontend while UI5
    " boots - each decided in its own method, and both part of the key
    " below: the page differs with them
    DATA(lv_bundle_preload) = _bundle_preload( iv_path ).
    DATA(lv_libs) = _bootstrap_libs( ls_config-t_add_config ).

    " every config part the body is built from, length-prefixed so two
    " different configs can never concatenate to the same key. The embedded
    " frontend needs no key part: it is constant for the life of this class
    " load, and the cache does not outlive it
    DATA(lv_cache_key) = |{ strlen( ls_config-theme ) }:{ ls_config-theme }| &&
                         |{ strlen( ls_config-src ) }:{ ls_config-src }| &&
                         |{ strlen( ls_config-content_security_policy ) }:{ ls_config-content_security_policy }| &&
                         |{ strlen( ls_config-styles_css ) }:{ ls_config-styles_css }| &&
                         |{ strlen( lv_bundle_preload ) }:{ lv_bundle_preload }| &&
                         |{ strlen( lv_libs ) }:{ lv_libs }|.
    LOOP AT ls_config-t_add_config REFERENCE INTO DATA(lr_config_key).
      lv_cache_key = lv_cache_key &&
                     |{ strlen( lr_config_key->n ) }:{ lr_config_key->n }| &&
                     |{ strlen( lr_config_key->v ) }:{ lr_config_key->v }|.
    ENDLOOP.

    " The validator BEFORE the body. It is a function of the cache key, the
    " version constant and the embedded frontend's build hash alone
    " (_get_etag), never of the assembled page - so a browser that still
    " holds the current shell is answered right here, with a bodyless 304,
    " and the page below is not assembled (about 12 KB since it carries the
    " embed control alone; about 700 KB while it carried the frontend).
    " set_response used to decide the 304 AFTER this method had built the
    " body and threw it away; the cache below is CLASS-DATA and never hits
    " on stateless ICF, so every reload and every FLP re-entry paid the
    " full build for a reply without a body. The tag of the cached body is
    " reused when the key still matches - a hash over the key otherwise
    IF sv_get_etag_key = lv_cache_key AND sv_get_etag IS NOT INITIAL.
      DATA(lv_etag) = sv_get_etag.
    ELSE.
      lv_etag = _get_etag( lv_cache_key ).
    ENDIF.
    sv_get_etag     = lv_etag.
    sv_get_etag_key = lv_cache_key.

    result = _http_not_modified( lv_etag ).
    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.

    IF sv_get_cache_body IS NOT INITIAL AND sv_get_cache_key = lv_cache_key.
      result-body          = sv_get_cache_body.
      result-status_code   = 200.
      result-status_reason = `OK`.
      RETURN.
    ENDIF.

    " The exit's own stylesheet, as a <style> element of its own. It used to
    " ride inside the inline script below, as the preload entry
    " z2ui5/css/style.css - which nothing loads since manifest.json stopped
    " declaring the resource (AGENTS.md rule 18), and which made the script
    " text a function of the config, so its CSP hash could not be fixed at
    " generation time. Every < becomes the CSS escape \3c (the blank ends the
    " escape), which reads back as the same character in a string, a url( )
    " or a selector - an admin-supplied </style> cannot end the element
    DATA(lv_style_exit) = ``.
    IF ls_config-styles_css IS NOT INITIAL.
      lv_style_exit = |<style>{ replace( val   = ls_config-styles_css
                                          sub  = `<`
                                          with = `\3c `
                                          occ  = 0 ) }</style>\n|.
    ENDIF.

    " The page is the minimal UI5 app of app_source/webapp: a component with one
    " XML view with one z2ui5.embed.Container in it. The control
    " loads the frontend from this node (?z2ui5-bundle, _http_get_bundle) and
    " runs the app in it. So the page carries nothing of the frontend: the
    " sibling BSP roots reach the frontend's component through the bundle's
    " z2ui5/embed module (bundle/tail/embed.js), and the page is
    " handed to the app by the control's ownsPage, set in the view - which
    " also leaves the class to start to the roundtrip, where it always was
    " decided (?app_start= or a route of the page's URL, else the start
    " page). checkLocal tells the app's component that this page is the
    " service node itself, so its endpoint is the page's path and not the
    " manifest's (its Component.js). The page used to embed the whole
    " preload and create the frontend's component itself (2026-11).
    " bundle is the version the control asks the frontend by (its
    " bundleVersion), so the browser keeps the bundle without asking again -
    " see the cache policy in set_response.
    DATA(lv_settings) = |\{"id" : "z2ui5", "componentData" : \{"checkLocal" : true, | &&
                        |"bundle" : "{ z2ui5_cl_ui5f_preload=>build_hash }"\}\}|.

    " The one inline script of the page - onInitComponent with the preload of
    " that app and the control - is generated together
    " with its CSP hash (z2ui5_cl_ui5f_preload, tools/app2abap/trans2abap.js),
    " and _csp_add_script_hash lists that hash in the policy's script-src.
    " Nothing may be added between the two script tags: the browser runs the
    " script only while it is byte for byte the text the hash was taken over.
    "
    " The tab title is a constant. It used to come from `cs_config-title`,
    " which is gone from the exit structure. The tab title belongs to the running app, which sets it through
    " cs_event-set_title at any point in its life; two mechanisms for one
    " string meant the page and the app could disagree about what the tab says,
    " and only one of them can react to what the app is actually showing. What
    " is left here is the name the browser shows while UI5 boots, before any
    " app can speak - and a page whose <title> is empty shows the URL.
    " The UI5 origin, announced before the browser reaches the bootstrap
    " tag, so the DNS lookup, the TCP and the TLS handshake to the CDN start
    " while the parser is still on the lines above it. Two hints for the two connection pools the browser keeps: the
    " bootstrap script, every module and the theme's library.css load
    " without CORS, UI5's own XHRs (sap-ui-version.json, the library
    " manifests, i18n) with it, and a preconnect serves only the pool its
    " crossorigin attribute names. Outside the inline script, so its CSP
    " hash is untouched; not a preload of the theme stylesheet - its URL is
    " not derivable here across versions and configs (the sap-ui-cachebuster
    " segment of the default src, library-RTL.css, a theme root, the theme
    " fallbacks), and a preload the loader does not match is a wasted
    " download. Relative src: no hint - only another host is worth one.
    " The same goes for every other resource of UI5: sap.m is named on the
    " bootstrap tag instead, so the loader builds its URL itself
    " (_bootstrap_libs). The one resource that IS preloaded is the page's
    " own: the frontend bundle, whose URL this node defines - and only
    " where that URL is certain to be the one the control asks for
    " (_bundle_preload)
    DATA(lv_preconnect) = ``.
    DATA(lv_origin) = z2ui5_cl_ui5_util_context=>url_get_origin( ls_config-src ).
    IF lv_origin IS NOT INITIAL.
      lv_origin = z2ui5_cl_ui5_util_context=>c_escape_html( lv_origin ).
      lv_preconnect = |<link rel="preconnect" href="{ lv_origin }">\n| &&
                      |<link rel="preconnect" href="{ lv_origin }" crossorigin>\n|.
    ENDIF.

    result-body = |<!DOCTYPE html>\n| &&
                  |<html lang="en">\n| &&
                  |<head>\n| &&
                  |{ _csp_add_script_hash( ls_config-content_security_policy ) }\n| &&
                  |    <meta charset="UTF-8">\n| &&
                  |    <meta name="viewport" content="width=device-width, initial-scale=1.0">\n| &&
                  |    <meta http-equiv="X-UA-Compatible" content="IE=edge">\n| &&
                  lv_preconnect &&
                  lv_bundle_preload &&
                  |<title>abap2UI5</title>\n| &&
                  " an empty icon: a page that names none makes the browser ask the
                  " host for /favicon.ico, which this node cannot serve - a 404 or,
                  " in ABAP Cloud, a 403 in the console of every start. An app
                  " sets its own with cs_event-set_favicon, which reuses this link
                  |<link rel="icon" href="data:,">\n| &&
                  | <style>        html, body, body > div, #container, #container-uiarea \{\n| &&
                  |            height: 100%;\n| &&
                  |        \}</style> \n| &&
                  lv_style_exit &&
                  |<script>{ z2ui5_cl_ui5f_preload=>get( ) }</script>\n| &&
                  |<script id="sap-ui-bootstrap" data-sap-ui-resourceroots='\{ "z2ui5": "./", "abap2ui5.page": "./" \}' data-sap-ui-oninit="onInitComponent" \n| &&
                  |data-sap-ui-compatVersion="edge" data-sap-ui-async="true" data-sap-ui-frameOptions="trusted" data-sap-ui-bindingSyntax="complex"{ lv_libs }\n| &&
                  |data-sap-ui-theme="{ z2ui5_cl_ui5_util_context=>c_escape_html( ls_config-theme ) }" src="{ z2ui5_cl_ui5_util_context=>c_escape_html( ls_config-src ) }"|.

    " built apart and appended once. Name and value are both escaped like theme and src above:
    " the exit may derive any of them from the request (t_params reaches
    " it), and unescaped that is a quote-breakout into the bootstrap script
    " tag. The CSP value stays raw on purpose - it is a whole meta TAG, not
    " an attribute
    DATA(lv_add_config) = _bootstrap_attributes( ls_config-t_add_config ).

    result-body = result-body && lv_add_config &&
                  | ></script></head>\n| &&
                  |<body class="sapUiBody sapUiSizeCompact" id="content">\n| &&
                  |    <div data-sap-ui-component data-name="z2ui5" data-id="container" data-settings='{ lv_settings }' data-handle-validation="true"></div>\n| &&
                  | </body></html>|.

    result-status_code   = 200.
    result-status_reason = `OK`.

    sv_get_cache_key  = lv_cache_key.
    sv_get_cache_body = result-body.

  ENDMETHOD.

  METHOD _is_bundle_request.

    " the name only - the parameter carries no value worth reading (the
    " names come lower-cased from url_param_get_tab); a handful of URL
    " parameters, read sequentially
    result = xsdbool( line_exists( it_params[ n = c_bundle_param ] ) ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD _is_bundle_versioned.

    " The custom controls bundle carries its version in a parameter of its
    " own (c_bundle_version). Asked for with another digest - a page that
    " was loaded before the frontend was redeployed - it is still answered,
    " with the controls of today, and revalidated like a bundle asked for
    " without a version: the URL does not name these bytes.
    IF _is_cc_request( it_params ) = abap_true.
      result = xsdbool( line_exists( it_params[ n = c_bundle_version
                                                v = z2ui5_cl_ui5f_preload=>cc_hash ] ) ). "#EC CI_SORTSEQ
      RETURN.
    ENDIF.

    " A file of the community controls the same way, with the digest the
    " addon gives for the name: its libraries are asked for by it (the
    " addon generates each URL with the digest of the file), its controls
    " without one, which revalidates.
    IF _is_cci_request( it_params ) = abap_true.
      DATA(lv_cci_hash) = _cci_call( iv_method = `HASH`
                                     iv_name   = _cci_name( it_params ) ).
      result = xsdbool( lv_cci_hash IS NOT INITIAL
                        AND line_exists( it_params[ n = c_bundle_version
                                                    v = lv_cci_hash ] ) ). "#EC CI_SORTSEQ
      RETURN.
    ENDIF.

    " the one parameter with the one value - the hash is lower-case hex
    result = xsdbool( line_exists( it_params[ n = c_bundle_param
                                              v = z2ui5_cl_ui5f_preload=>build_hash ] ) ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD _is_devtools_request.

    " the one parameter with the one value - see c_bundle_devtools
    result = xsdbool( line_exists( it_params[ n = c_bundle_param
                                              v = c_bundle_devtools ] ) ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD _is_cc_request.

    " the one parameter with the one value - see c_bundle_cc
    result = xsdbool( line_exists( it_params[ n = c_bundle_param
                                              v = c_bundle_cc ] ) ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD _is_cci_request.

    " the one parameter with the one value - see c_bundle_cci
    result = xsdbool( line_exists( it_params[ n = c_bundle_param
                                              v = c_bundle_cci ] ) ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD _is_css_request.

    " The one thing this class reads off the name: a stylesheet has to go
    " out as text/css - under nosniff a <link rel="stylesheet"> refuses
    " anything else. Every other name is a script.
    IF _is_cci_request( it_params ) = abap_false.
      RETURN.
    ENDIF.
    DATA(lv_name) = to_lower( _cci_name( it_params ) ).
    DATA(lv_len) = strlen( lv_name ).
    IF lv_len < 4.
      RETURN.
    ENDIF.
    lv_len = lv_len - 4.
    result = xsdbool( lv_name+lv_len(4) = `.css` ).

  ENDMETHOD.

  METHOD _cci_name.

    " url_param_get_tab keeps a value as the URL carries it, and the
    " browser's URLSearchParams percent-encodes the two separators the
    " names use: the comma between controls and the slash of lib/<file>.
    " Those two are decoded and nothing else - a name is letters, digits,
    " `_`, `-` and `.`, and what the addon does not know it answers with
    " nothing (it looks the name up, it never builds anything from it).
    ASSIGN it_params[ n = c_bundle_name ] TO FIELD-SYMBOL(<ls_param>). "#EC CI_SORTSEQ
    IF <ls_param> IS NOT ASSIGNED.
      RETURN.
    ENDIF.
    result = <ls_param>-v.
    result = replace( val  = result
                      sub  = `%2C`
                      with = `,`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `%2c`
                      with = `,`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `%2F`
                      with = `/`
                      occ  = 0 ).
    result = replace( val  = result
                      sub  = `%2f`
                      with = `/`
                      occ  = 0 ).

  ENDMETHOD.

  METHOD _cci_call.

    " Dynamic, because the class is the addon's: the core does not depend
    " on it, the dependency runs the other way. No class (the addon is not
    " installed, or is one that still ships its BSP) and no such method are
    " the same answer as an unknown name - nothing, which _http_get_cci
    " turns into a 404 and the frontend into "ask the loader instead"
    " (bundle/webapp/core/CustomControls.js). The method name is one of two
    " literals of this class, never a value of the request.
    IF iv_name IS INITIAL.
      RETURN.
    ENDIF.
    TRY.
        DATA(lv_class) = _cci_class( ).
        CALL METHOD (lv_class)=>(iv_method)
          EXPORTING
            name   = iv_name
          RECEIVING
            result = result.
      CATCH cx_sy_dyn_call_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD _cci_class.

    " this class's own name through a typed reference, which the namespace
    " rename rewrites (rename-literal-gate.mjs) - Z2UI5_CL_UI5_HTTP_HANDLER,
    " ZMYUI5_CL_UI5_HTTP_HANDLER, /CA2UI5/CL_UI5_HTTP_HANDLER - and of it
    " the part before CL_, the prefix both repositories were renamed with
    DATA lo_self TYPE REF TO z2ui5_cl_ui5_http_handler.

    DATA(lv_self) = z2ui5_cl_ui5_util_context=>rtti_get_ref_type_name( lo_self ).
    result = substring_before( val = lv_self
                               sub = `CL_UI5_HTTP_HANDLER` ) && c_class_cci_bundle.

  ENDMETHOD.

  METHOD _cci_etag.

    " the addon's digest of what the name answers, in the key like the
    " digests of the bundles of this repository (_bundle_etag) - with the
    " name, so two files never share a tag
    DATA(lv_name) = _cci_name( it_params ).
    DATA(lv_hash) = _cci_call( iv_method = `HASH`
                               iv_name   = lv_name ).
    IF lv_hash IS INITIAL.
      RETURN.
    ENDIF.
    result = _get_etag( |{ c_bundle_param }={ c_bundle_cci }:{ lv_name }:{ lv_hash }| ).

  ENDMETHOD.

  METHOD _http_get_cci.

    " GET <node>?z2ui5-bundle=cci&z2ui5-name=<name> - a file of the
    " community controls (abap2UI5-addons/custom-controls), which that
    " repository generates into classes and this node serves, instead of a
    " BSP next to it: a system without BSPs (ABAP Cloud) can have the
    " controls, and a page behind one destination (SAP Build Work Zone)
    " reaches them where it reaches everything else. The name is either a
    " list of controls - answered as ONE script, sap.ui.require.preload( )
    " over those modules and what they depend on, so a view loads the
    " controls it names and no others - or one library file of theirs.
    " Served like the bundles of this repository: with nosniff, under a tag
    " that a conditional GET revalidates to a bodyless 304, and, asked for
    " by its digest, kept by the browser without asking (set_response). The
    " digest is asked for first and on its own: the addon answers it from
    " constants, the text only by joining it. No user or app data, the same
    " for everybody. What the addon does not know is a 404.
    DATA(lv_name) = _cci_name( it_params ).
    DATA(lv_etag) = _cci_etag( it_params ).

    IF lv_etag IS NOT INITIAL.
      result = _http_not_modified( lv_etag ).
      IF result IS NOT INITIAL.
        RETURN.
      ENDIF.
    ENDIF.

    IF _cci_call( iv_method = `HASH`
                  iv_name   = lv_name ) IS NOT INITIAL.
      result-body = _cci_call( iv_method = `GET`
                               iv_name   = lv_name ).
    ENDIF.
    IF result-body IS INITIAL.
      result-body          = `Not Found`.
      result-status_code   = 404.
      result-status_reason = `Not Found`.
      RETURN.
    ENDIF.

    result-status_code   = 200.
    result-status_reason = `OK`.

  ENDMETHOD.

  METHOD _bundle_etag.

    " the frontend bundle's tag carries the build hash through _get_etag
    " itself; the devtools bundle's files are not part of that digest (the
    " hash is taken over the shell's script, which they are not in), so
    " their own digest goes into the key - a redeployed developer tool
    " changes the tag, a redeployed shell alone changes it too, harmlessly.
    " The custom controls bundle has its digest in the key the same way
    IF iv_cc = abap_true.
      result = _get_etag( |{ c_bundle_param }={ c_bundle_cc }:{ z2ui5_cl_ui5f_preload=>cc_hash }| ).
    ELSEIF iv_devtools = abap_true.
      result = _get_etag( |{ c_bundle_param }={ c_bundle_devtools }:{ z2ui5_cl_ui5f_preload=>devtools_hash }| ).
    ELSE.
      result = _get_etag( c_bundle_param ).
    ENDIF.

  ENDMETHOD.

  METHOD _http_not_modified.

    " consumed once - see sv_if_none_match
    DATA(lv_if_none_match) = sv_if_none_match.
    CLEAR sv_if_none_match.
    IF z2ui5_cl_ui5_util_context=>http_check_etag_match( if_none_match = lv_if_none_match
                                                         etag          = iv_etag ) = abap_true.
      result-status_code   = 304.
      result-status_reason = `Not Modified`.
    ENDIF.

  ENDMETHOD.

  METHOD _http_get_devtools.

    " GET <node>?z2ui5-bundle=devtools - the developer tools as a script of
    " their own: the dialog, its fragment, the inspectors, the tabs, the
    " picker, the live editor, the report - every file of bundle/webapp/
    " devtools/ the shell's inline script does not carry (the facade, the
    " console capture and the roundtrip recorder stay in the shell: they
    " have to run from the first roundtrip on). The same shape as the
    " frontend bundle - sap.ui.require.preload( ) over the generated
    " entries, nothing run, nothing evaluated from a string - and served
    " the same way: as JavaScript, with nosniff, under a tag of its own
    " (_bundle_etag) that a conditional GET revalidates to a bodyless 304.
    " z2ui5/devtools/DevTools.js loads it with a <script> element of the
    " page's origin the first time the tools are opened, which script-src
    " 'self' allows - the page's CSP hash covers the inline script alone,
    " and this is a file. No user or app data, the same for everybody.
    DATA(lv_etag) = _bundle_etag( abap_true ).

    result = _http_not_modified( lv_etag ).
    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.

    result-body          = z2ui5_cl_ui5f_preload=>get_devtools( ).
    result-status_code   = 200.
    result-status_reason = `OK`.

  ENDMETHOD.

  METHOD _http_get_cc.

    " GET <node>?z2ui5-bundle=cc - the custom controls as a script of their
    " own: every file of bundle/webapp/cc/, which the frontend bundle left
    " out (tools/app2abap/trans2abap.js, CC_DIR). The same shape as the
    " devtools bundle - sap.ui.require.preload( ) over the generated
    " entries, nothing run, nothing evaluated from a string - and one
    " module defined behind it that tells the frontend the script it loaded
    " was this one (z2ui5/core/CustomControls). Served the same way: as
    " JavaScript, with nosniff, under a tag of its own (_bundle_etag) that a
    " conditional GET revalidates to a bodyless 304 - and, asked for by its
    " version as the frontend does, kept by the browser without asking
    " (set_response). A <script> element of the page's origin, which
    " script-src 'self' allows. No user or app data, the same for everybody.
    DATA(lv_etag) = _bundle_etag( iv_devtools = abap_false
                                  iv_cc       = abap_true ).

    result = _http_not_modified( lv_etag ).
    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.

    result-body          = z2ui5_cl_ui5f_preload=>get_cc( ).
    result-status_code   = 200.
    result-status_reason = `OK`.

  ENDMETHOD.

  METHOD _http_get_bundle.

    " GET <node>?z2ui5-bundle - the frontend of THIS installation as a script
    " of its own, for a UI5 app that embeds the z2ui5 component instead of
    " opening the page: z2ui5.embed.Container (abap2UI5-addons/embed-ui5-control) loads
    " it with a <script> and then creates the component. The frontend then
    " always has the version of the backend it talks to, and the host ships
    " none. Everything else about the node stays as it is - without the
    " parameter a GET is the page, a POST the roundtrip.
    "
    " The script is the page's own preload, taken from the same generated
    " entries (z2ui5_cl_ui5f_preload=>get_bundle): every module registered
    " as a function, the XML and JSON resources as strings, nothing run and
    " nothing evaluated from a string - so a host with script-src 'self' and
    " no 'unsafe-eval' needs nothing extra. It carries no user or app data,
    " and it is the same for everybody; set_response sends it as JavaScript
    " with the security headers (nosniff) and a tag to revalidate against.
    "
    " The define at its end is the one thing that is not the page's preload:
    " z2ui5/embed hands the embedding page what only the installation knows -
    " the paths of the sibling BSPs, which the page passes as component data
    " as well (see _http_get) - and a page tells the bundle from anything else
    " by it: a logon page or an older abap2UI5 answering with its shell
    " defines no such module.
    "
    " Its componentName is the second name the bundle registers the
    " component under: a page whose own component is
    " z2ui5 has the name taken, and the control creates the frontend under
    " this one instead.
    "
    " Its nodePath is the path of this request as the SYSTEM saw it - the
    " ICF node, /sap/bc/z2ui5 - and it exists for the one thing the page
    " knows and the backend does not: how the page reached the node. A proxy
    " that puts the system under a path prefix of its own (the destination
    " proxy of SAP Build Work Zone, an approuter route) serves the bundle at
    " <prefix>/sap/bc/z2ui5, and the two BSP roots above, absolute on the
    " system, are not found on the page's origin until that prefix is in
    " front of them. Component.init compares the endpoint the embedding page
    " passes with nodePath and rebases the roots when the endpoint ends in
    " it; behind a proxy that rewrites the path it does not, and the roots
    " stay as they are. The path is what the stack reports (~path), so it
    " goes into the literal escaped - an ICF node matches on its prefix.
    " Caching needs nothing extra: a browser caches per URL, so the bundle
    " of one node path never answers for another, and the tag stays the
    " bundle's own.
    DATA(lv_etag) = _get_etag( c_bundle_param ).

    result = _http_not_modified( lv_etag ).
    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.

    " The module and its create( ) are no text of this class any more: they
    " are the tail of the generated bundle (bundle/tail/embed.js). The one
    " thing only this request knows goes into it here.
    " No occ: the first occurrence is the default, and the transpiled
    " runtime replaces nothing at all for an occ other than 0.
    result-body = replace( val  = z2ui5_cl_ui5f_preload=>get_bundle( )
                           sub  = c_bundle_node_path
                           with = z2ui5_cl_ui5_util_context=>c_escape_js( iv_path ) ).
    result-status_code   = 200.
    result-status_reason = `OK`.

  ENDMETHOD.

  METHOD _get_etag.

    " a cache VALIDATOR, not a cryptographic hash: the checksum of the CACHE
    " KEY (z2ui5_cl_ui5_util_context=>hash_checksum), joined with the version
    " constant and the build hash of the embedded frontend
    " (z2ui5_cl_ui5f_preload=>build_hash, a digest of every embedded source
    " computed once at generation time). It used to hash the assembled BODY
    " instead - the same guarantee, but paid per page load: the cache in
    " _http_get lives in CLASS-DATA and dies with the internal session, so on
    " stateless ICF "once per cache fill" was every GET, and the body was
    " ~700 KB then (it carried the frontend), through an interpreted byte
    " loop before set_response could even decide on a 304.
    " The key is the exit config the body is built from (a few KB), and the
    " build hash carries what the body hash carried: a redeployed frontend
    " between releases changes the tag with the version constant unchanged.
    " On a stack where the byte conversion is unavailable the checksum is
    " empty, so is the tag, and set_response skips ETag/304 - conditional GET
    " degrades, nothing breaks.
    DATA(lv_checksum) = z2ui5_cl_ui5_util_context=>hash_checksum( val ).
    IF lv_checksum IS INITIAL.
      RETURN.
    ENDIF.

    " quoted, as the ETag header syntax demands; the version constant and
    " the build hash ride along so a release or a redeployed frontend always
    " changes the tag even if the accumulators ever collided across it
    result = |"{ z2ui5_if_app=>version }-{ z2ui5_cl_ui5f_preload=>build_hash }-{ lv_checksum }"|.

  ENDMETHOD.

  METHOD run.

    DATA(lo_handler) = factory( server = server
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
    " The 304 itself is decided in _http_get( ) now, before the page is
    " assembled (see sv_if_none_match) - it arrives here as a bodyless 304
    " that still has to carry the tag and the revalidation policy. The
    " compare below stays for a 200 that reached this method without
    " main( ) having read the header (a direct _main( ) call), and costs one
    " header read on a full shell reply
    " The bundles (?z2ui5-bundle, ?z2ui5-bundle=devtools, ?z2ui5-bundle=cc)
    " revalidate the same way, each under its own tag - and so does a file
    " of the community controls (?z2ui5-bundle=cci), under the addon's
    DATA(lv_bundle) = xsdbool( ms_req-method = `GET`
                               AND _is_bundle_request( ms_req-t_params ) = abap_true ).
    DATA(lv_etag_get) = ``.
    IF ms_req-method = `GET` AND ( ms_res-status_code = 200 OR ms_res-status_code = 304 ).
      lv_etag_get = COND #( WHEN lv_bundle = abap_true AND _is_cci_request( ms_req-t_params ) = abap_true
                            THEN _cci_etag( ms_req-t_params )
                            WHEN lv_bundle = abap_true
                            THEN _bundle_etag( iv_devtools = _is_devtools_request( ms_req-t_params )
                                               iv_cc       = _is_cc_request( ms_req-t_params ) )
                            ELSE sv_get_etag ).
    ENDIF.
    IF lv_etag_get IS NOT INITIAL AND ms_res-status_code = 200
        AND z2ui5_cl_ui5_util_context=>http_check_etag_match(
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
    DATA(lv_content_type) = COND string(
        WHEN ms_res-status_code >= 400 THEN `text/plain; charset=UTF-8`
        WHEN lv_bundle = abap_true AND _is_css_request( ms_req-t_params ) = abap_true
                                       THEN `text/css; charset=UTF-8`
        WHEN lv_bundle = abap_true     THEN `application/javascript; charset=UTF-8`
        WHEN ms_req-method = `GET`     THEN `text/html; charset=UTF-8`
        ELSE `application/json; charset=UTF-8` ).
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
    " stays no-store, exactly the trio the exit default used to carry for
    " ALL responses (z2ui5_cl_ui5_user_exit leaves it to this method now).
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
        AND _is_bundle_versioned( ms_req-t_params ) = abap_true.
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

    " the exit's own headers (see set_response_exit_headers)
    set_response_exit_headers( ).

    mo_server->set_status( code   = ms_res-status_code
                           reason = ms_res-status_reason ).

    " transform cookie into header-based contextid handling
    DATA lv_contextid TYPE string.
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

  METHOD set_response_exit_headers.

    DATA lt_header TYPE z2ui5_if_client=>ty_t_name_value.
    TRY.
        IF sv_config_http_get_set = abap_true.
          " the page: the config it was built from is this request's
          lt_header = ss_config_http_get-t_security_header.
        ELSE.
          lt_header = z2ui5_cl_ui5_user_exit=>security_headers( ).
        ENDIF.
      CATCH cx_root ##NO_HANDLER.
        " a raising exit costs its headers, not the response
    ENDTRY.

    LOOP AT lt_header INTO DATA(ls_header).
      " a policy the exit sends as a header (the enforcing one or the
      " -Report-Only one) has to allow the shell's inline script by its hash
      " exactly like the meta tag - see _csp_add_script_hash
      IF ls_header-n CP `content-security-policy*`.
        ls_header-v = _csp_add_script_hash( ls_header-v ).
      ENDIF.
      mo_server->set_header_field( n = ls_header-n
                                   v = ls_header-v ).
    ENDLOOP.

  ENDMETHOD.

  METHOD _http_post.

    " the request itself is intentionally not wrapped - exceptions bubble up
    " to the single top-level catch in _dispatch( ), which turns them into a 500.
    " Only the sticky-handler bookkeeping at the end has its own catch, which
    " must never turn an already successful response into a 500
    IF so_sticky_handler IS NOT BOUND.
      DATA(lo_post) = NEW z2ui5_cl_ui5_handler( is_req-body ).
    ELSE.
      lo_post = so_sticky_handler.
      lo_post->mv_request_json = is_req-body.
    ENDIF.
    " a handler kept across requests IS the stateful session. Everything
    " else - F5, a bookmark, a new tab, a session the server let go - is a
    " stateless request, whatever the draft it restores says (see
    " z2ui5_cl_ui5_handler->mv_session_sticky); the app switches the session
    " on again with set_session_stateful( ), which a stale flag used to
    " turn into a no-op
    lo_post->mv_session_sticky = xsdbool( so_sticky_handler IS BOUND ).

    " the only place the core's own response type meets the public one. Both
    " are structurally identical, so CORRESPONDING carries every field
    " including s_stateful - and the public signature stays free of a Layer 1
    " type (see ty_s_http_res above).
    "
    " A sticky handler answers the NEXT request from whatever action it
    " holds when this one ends. main( ) replaces the action on every nav
    " hop, so an exception mid-hop used to leave the CALLED app's action in
    " place - the next request (factory_by_frontend ignores the id while
    " the sticky container holds an app) then ran against an app the
    " frontend never saw, with the state main( ) had left it in. The action
    " the request started with is put back and its queues cleared before
    " the exception travels on to _dispatch( )'s single catch; the app's own
    " state stays what main( ) made of it, like in any stateful ABAP session.
    " CLEANUP, not CATCH-and-RAISE: re-raising a variable typed cx_root is
    " "CX_STATIC_CHECK not caught or declared" for the extended check (the
    " static type could be one), while CLEANUP runs on the way out to the
    " handler in _dispatch( ) and lets the original exception pass untouched
    DATA(lo_action_before) = lo_post->mo_action.
    TRY.
        result = CORRESPONDING #( BASE ( result ) lo_post->main( ) ).
      CLEANUP.
        IF so_sticky_handler IS BOUND.
          lo_post->mo_action = lo_action_before.
          CLEAR lo_post->mo_action->ms_next.
          " ... and the sticky flag the app may have switched in this
          " roundtrip (set_session_stateful) goes back to the request's
          " start state too: the switch is applied to the ICF session only
          " on the 200 path (set_response), so after a 500 the session is
          " still stateful while a flag left at abap_false would clear
          " so_sticky_handler below - the next event then ran on a fresh
          " stateless handler against a draft that was never written
          IF lo_action_before->mo_app IS BOUND.
            lo_action_before->mo_app->mv_check_sticky = lo_action_before->mv_check_sticky_start.
          ENDIF.
        ENDIF.
    ENDTRY.

    TRY.
        IF lo_post->mo_action->mo_app->mv_check_sticky = abap_true.
          so_sticky_handler = lo_post.
        ELSE.
          CLEAR so_sticky_handler.
        ENDIF.
      CATCH cx_root.
        CLEAR so_sticky_handler.
    ENDTRY.

  ENDMETHOD.

  METHOD _main.

    " A request without a server object - a test, a host that routes
    " itself. Nobody opened it, so it is opened and closed here, exactly
    " like main( ) does around its own routing; main( ) does not come
    " through this method any more, or every request would be opened twice
    " (init_context ran twice per request until then). The catch is for an
    " init_context( ) that raises - _dispatch( ) has its own.
    TRY.
        z2ui5_cl_ui5_user_exit=>init_context( is_req ).
        CLEAR: ss_config_http_get, sv_config_http_get_set.

        result = _dispatch( is_req ).

      CATCH cx_root INTO DATA(lx).
        result = _error_response( val    = lx
                                  method = is_req-method ).
    ENDTRY.

    z2ui5_cl_ui5_user_exit=>close_context( ).

  ENDMETHOD.

  METHOD _dispatch.

    " Single top-level catch for the whole request. The framework may raise
    " anywhere (e.g. a wrong app name in the URL -> CREATE OBJECT of an unknown
    " class in factory_first_start); any unhandled exception is turned into a
    " 500 whose body carries the exception text, so the frontend shows the real
    " reason instead of the SAP ICF 500 page, which suppresses that text.
    TRY.
        CASE is_req-method.
          WHEN `GET`.
            IF _is_devtools_request( is_req-t_params ) = abap_true.
              result = _http_get_devtools( ).
            ELSEIF _is_cc_request( is_req-t_params ) = abap_true.
              result = _http_get_cc( ).
            ELSEIF _is_cci_request( is_req-t_params ) = abap_true.
              result = _http_get_cci( is_req-t_params ).
            ELSEIF _is_bundle_request( is_req-t_params ) = abap_true.
              result = _http_get_bundle( is_req-path ).
            ELSE.
              result = _http_get_page( is_req-path ).
            ENDIF.
          WHEN `POST`.
            result = _http_post( is_req ).
          WHEN OTHERS.
            " OPTIONS/PUT/DELETE/... - without this branch the response
            " would go out with status code 0
            result = VALUE #( body          = `Method Not Allowed`
                              status_code   = 405
                              status_reason = `Method Not Allowed` ).
        ENDCASE.

      CATCH cx_root INTO DATA(lx).
        result = _error_response( val    = lx
                                  method = is_req-method ).
    ENDTRY.

  ENDMETHOD.

  METHOD _error_response.

    " The draft is gone: the routine end of every session left idle past
    " the expiry (draft_exp_time_in_hours), or one whose user changed. Not
    " a defect, so not the dump of one - a 410 the frontend recognizes and
    " answers with "session expired - restart" instead of the fatal
    " overlay with its source positions (core/Server.js, SESSION_EXPIRED).
    " The body is a fixed text, the same with or without hidden error
    " details: it names nothing of the system
    IF _check_draft_gone( val ) = abap_true.
      result = VALUE #( body          = `NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND - the session expired: ` &&
                                       `the state of the previous request is no longer on the server. Restart the app`
                        status_code   = 410
                        status_reason = `Gone` ).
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
    DATA(ls_config_post) = VALUE z2ui5_if_ui5_exit=>ty_s_http_config_post( ).
    TRY.
        z2ui5_cl_ui5_user_exit=>config_http_post( CHANGING cs_config = ls_config_post ).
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
    DATA lv_body TYPE string.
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

    result = VALUE #( body          = lv_body
                      status_code   = 500
                      status_reason = `Internal Server Error` ).

  ENDMETHOD.

  METHOD _check_draft_gone.

    " the whole chain: the store's error arrives wrapped by whoever re-raised
    " it on the way up (the handler's request context among them). Guarded
    " like everything this runs for - it runs inside a CATCH block
    DATA(lx) = val.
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

    DATA(lv_nl) = z2ui5_cl_ui5_util_context=>cv_char_util_newline.

    result = |abap2UI5 { z2ui5_if_app=>version } - unhandled exception in a { method } request| &&
             lv_nl && lv_nl && z2ui5_cx_ui5_util_error=>get_text_full( val ).

  ENDMETHOD.

  METHOD get_request.

    DATA(lo_handler) = factory( server = server
                                req    = req
                                res    = res ).

    " the same one-liner main( ) uses - get_req_info( ) fills all four fields.
    " Reading only body and method left path and t_params blank, and t_params
    " is where app_start and every other URL parameter lives: the two fields
    " app code reading the raw request is most likely after
    result = CORRESPONDING #( BASE ( result ) lo_handler->mo_server->get_req_info( ) ).

  ENDMETHOD.

ENDCLASS.
