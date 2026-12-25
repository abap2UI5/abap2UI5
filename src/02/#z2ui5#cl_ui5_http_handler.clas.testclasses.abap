CLASS ltcl_test_http_handler DEFINITION DEFERRED.
CLASS ltcl_test_http_response DEFINITION DEFERRED.
CLASS /z2ui5/cl_ui5_http_handler DEFINITION LOCAL FRIENDS ltcl_test_http_handler ltcl_test_http_response.

CLASS ltcl_test_http_handler DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION LONG.

  PRIVATE SECTION.
    " the UI5 namespace the frontend is registered under: z2ui5 here, the
    " installation's own in a renamed one (npm run rename) - a test takes it
    " from the generated class and never spells it out
    CONSTANTS c_ns TYPE string VALUE /z2ui5/cl_ui5f_preload=>ui5_namespace.

    METHODS test_http_get_status   FOR TESTING RAISING cx_static_check.
    METHODS test_http_get_html     FOR TESTING RAISING cx_static_check.
    METHODS test_http_get_ui5_boot FOR TESTING RAISING cx_static_check.
    METHODS test_http_get_title    FOR TESTING RAISING cx_static_check.
    METHODS test_http_post_ok      FOR TESTING RAISING cx_static_check.
    METHODS test_http_post_error   FOR TESTING RAISING cx_static_check.
    " the first line of the 500 body, with and without a known method
    METHODS test_error_body_method FOR TESTING RAISING cx_static_check.
    METHODS test_main_post_no_app  FOR TESTING RAISING cx_static_check.
    " a draft that is gone (expired, cleaned up, another user's) answers a
    " 410 with a fixed text, not the 500 dump
    METHODS test_main_post_no_draft FOR TESTING RAISING cx_static_check.
    METHODS test_main_get_routing  FOR TESTING RAISING cx_static_check.
    METHODS test_main_post_routing FOR TESTING RAISING cx_static_check.
    METHODS test_main_unsupported  FOR TESTING RAISING cx_static_check.
    METHODS test_post_no_s_front   FOR TESTING RAISING cx_static_check.
    METHODS test_post_no_body      FOR TESTING RAISING cx_static_check.
    METHODS test_post_blank_body   FOR TESTING RAISING cx_static_check.
    METHODS test_csrf_inactive     FOR TESTING RAISING cx_static_check.
    METHODS test_csrf_same_origin  FOR TESTING RAISING cx_static_check.
    METHODS test_csrf_cross_origin FOR TESTING RAISING cx_static_check.
    METHODS test_csrf_no_headers   FOR TESTING RAISING cx_static_check.
    METHODS test_csrf_referer      FOR TESTING RAISING cx_static_check.
    METHODS test_csrf_default_port FOR TESTING RAISING cx_static_check.
    METHODS test_preload_literals  FOR TESTING RAISING cx_static_check.
    " GET ?z2ui5-bundle is the frontend as a script, every other GET the page
    METHODS test_main_get_bundle   FOR TESTING RAISING cx_static_check.
    METHODS test_main_get_bundle_path FOR TESTING RAISING cx_static_check.
    METHODS test_main_get_no_bundle FOR TESTING RAISING cx_static_check.
    " GET ?z2ui5-bundle=devtools is the developer tools as a script; the
    " page's own ?z2ui5-devtools (the auto open) stays the page
    METHODS test_main_get_devtools  FOR TESTING RAISING cx_static_check.
    METHODS test_devtools_not_in_shell FOR TESTING RAISING cx_static_check.
    " GET ?z2ui5-bundle=cc is the custom controls as a script, and the
    " frontend bundle carries none of them
    METHODS test_main_get_cc        FOR TESTING RAISING cx_static_check.
    " GET ?z2ui5-bundle=cci is a file of the community controls, answered
    " by the addon's class - what that does not know is a 404, never the
    " page and never the frontend bundle
    METHODS test_main_get_cci_unknown FOR TESTING RAISING cx_static_check.
    METHODS test_cc_not_in_bundle   FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_test_http_handler IMPLEMENTATION.

  METHOD test_http_get_status.

    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_result = /z2ui5/cl_ui5_http_handler=>_http_get( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).

    cl_abap_unit_assert=>assert_equals( exp = `OK`
                                        act = ls_result-status_reason ).

  ENDMETHOD.

  METHOD test_http_get_html.

    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_result = /z2ui5/cl_ui5_http_handler=>_http_get( ).

    cl_abap_unit_assert=>assert_not_initial( ls_result-body ).

    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `<!DOCTYPE html>` ) ).

    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `<html` ) ).

    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `</html>` ) ).

  ENDMETHOD.

  METHOD test_http_get_ui5_boot.

    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_result = /z2ui5/cl_ui5_http_handler=>_http_get( ).

    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `sap-ui-bootstrap` ) ).

    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `z2ui5` ) ).

  ENDMETHOD.

  METHOD test_http_get_title.

    " The tab title is constant: the exit has no title field, and an app that
    " wants its own title sets it while it runs, with cs_event-set_title.
    " Pinned as the literal tag - an empty one would leave the URL in the tab
    " during the UI5 boot.

    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_result = /z2ui5/cl_ui5_http_handler=>_http_get( ).

    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `<title>abap2UI5</title>` ) ).

  ENDMETHOD.

  METHOD test_http_post_ok.

    DATA ls_req TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_req.
    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_req-method = `POST`.
    ls_req-body = `{"value":{"S_FRONT":{"ORIGIN":"O","PATHNAME":"/p","SEARCH":""}}}`.

    ls_result = /z2ui5/cl_ui5_http_handler=>_http_post( ls_req ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).

    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `S_FRONT` ) ).

  ENDMETHOD.

  METHOD test_error_body_method.

    DATA(lx) = NEW /z2ui5/cx_ui5_util_error( `BOOM` ).

    cl_abap_unit_assert=>assert_char_cp(
        exp = `* - unhandled exception in a POST request*`
        act = /z2ui5/cl_ui5_http_handler=>_error_body( val    = lx
                                                      method = `POST` ) ).
    " a failure before the request was read knows no method: no gap where
    " its name would stand
    DATA(lv_body) = /z2ui5/cl_ui5_http_handler=>_error_body( val    = lx
                                                            method = `` ).
    cl_abap_unit_assert=>assert_char_cp( exp = `* - unhandled exception in an HTTP request*`
                                         act = lv_body ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_body CS `in a  request` ) ).

  ENDMETHOD.

  METHOD test_http_post_error.

    DATA ls_req TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_req.
    DATA lv_raised TYPE abap_bool.

    ls_req-method = `POST`.
    ls_req-body = `not valid json at all!!!`.

    " _http_post itself does not catch - the exception propagates to the caller
    " (the single catch lives one level up in _main, see test_main_post_no_app)
    TRY.
        /z2ui5/cl_ui5_http_handler=>_http_post( ls_req ).
      CATCH cx_root.
        lv_raised = abap_true.
    ENDTRY.

    cl_abap_unit_assert=>assert_true( lv_raised ).

  ENDMETHOD.

  METHOD test_main_post_no_app.

    " a wrong/mistyped app name in the URL raises in the framework; the single
    " top-level catch in _main turns it into a 500 whose body states the reason
    DATA ls_req TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_req.
    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_req-method = `POST`.
    ls_req-body = `{"value":{"S_FRONT":{"ORIGIN":"O","PATHNAME":"/p","SEARCH":"?app_start=Z2UI5_CL_APP_DOES_NOT_EXIST"}}}`.

    ls_result = /z2ui5/cl_ui5_http_handler=>_main( ls_req ).

    cl_abap_unit_assert=>assert_equals( exp = 500
                                        act = ls_result-status_code ).
    cl_abap_unit_assert=>assert_char_cp( act = ls_result-body
                                         exp = `*Z2UI5_CL_APP_DOES_NOT_EXIST*does not exist*` ).

  ENDMETHOD.

  METHOD test_main_post_no_draft.

    DATA ls_req TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_req.
    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_req-method = `POST`.
    ls_req-body = `{"value":{"S_FRONT":{"ID":"0123456789ABCDEF0123456789ABCDEF","EVENT":"SAVE"}}}`.

    ls_result = /z2ui5/cl_ui5_http_handler=>_main( ls_req ).

    cl_abap_unit_assert=>assert_equals( exp = 410
                                        act = ls_result-status_code ).
    cl_abap_unit_assert=>assert_char_cp( act = ls_result-body
                                         exp = `NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND - the session expired*` ).
    " the fixed text only - no dump, no source position
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS `unhandled exception` ) ).

  ENDMETHOD.

  METHOD test_main_unsupported.

    " OPTIONS/PUT/... must answer 405, not fall through with status code 0
    DATA ls_req TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_req.
    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_req-method = `OPTIONS`.

    ls_result = /z2ui5/cl_ui5_http_handler=>_main( ls_req ).

    cl_abap_unit_assert=>assert_equals( exp = 405
                                        act = ls_result-status_code ).
    cl_abap_unit_assert=>assert_equals( exp = `Method Not Allowed`
                                        act = ls_result-status_reason ).

  ENDMETHOD.

  METHOD test_post_no_s_front.

    " valid JSON without an S_FRONT container (health-check POST, rewrapping
    " proxy) must take the system-startup path, not answer 500
    DATA ls_req TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_req.
    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_req-method = `POST`.
    ls_req-body = `{"value":{}}`.

    ls_result = /z2ui5/cl_ui5_http_handler=>_main( ls_req ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).

  ENDMETHOD.

  METHOD test_post_no_body.

    " ...and a POST with NO body at all is the same request: it names no
    " S_FRONT either, so it takes the same system-startup path instead of the
    " JSON parse, which refuses an empty string - the availability probe a
    " monitor or a load balancer sends gets the start page like `{}`, `null`
    " and `42` do, not the framework's own 500. node/srv/express.mjs produces
    " exactly this shape (an empty buffer for a missing body)
    DATA ls_req TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_req.
    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_req-method = `POST`.

    ls_result = /z2ui5/cl_ui5_http_handler=>_main( ls_req ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).

  ENDMETHOD.

  METHOD test_post_blank_body.

    " a body of blanks is the same thing one proxy further on
    DATA ls_req TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_req.
    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_req-method = `POST`.
    ls_req-body = `   `.

    ls_result = /z2ui5/cl_ui5_http_handler=>_main( ls_req ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).

  ENDMETHOD.

  METHOD test_main_get_routing.

    DATA ls_req TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_req.
    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_req-method = `GET`.

    ls_result = /z2ui5/cl_ui5_http_handler=>_main( ls_req ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).

    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `<!DOCTYPE html>` ) ).

  ENDMETHOD.

  METHOD test_main_post_routing.

    DATA ls_req TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_req.
    DATA ls_result TYPE /z2ui5/cl_ui5_http_handler=>ty_s_http_res.

    ls_req-method = `POST`.
    ls_req-body = `{"value":{"S_FRONT":{"ORIGIN":"O","PATHNAME":"/p","SEARCH":""}}}`.

    ls_result = /z2ui5/cl_ui5_http_handler=>_main( ls_req ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).

  ENDMETHOD.

  METHOD test_csrf_inactive.

    " opt-out: with csrf disabled even a cross-origin request is allowed
    DATA(lv_rejected) = /z2ui5/cl_ui5_http_handler=>_check_csrf_rejected(
                            active  = abap_false
                            origin  = `https://evil.example.com`
                            referer = ``
                            host    = `app.corp:44300` ).

    cl_abap_unit_assert=>assert_false( lv_rejected ).

  ENDMETHOD.

  METHOD test_csrf_same_origin.

    " same host authority (scheme/case ignored) -> allowed
    DATA(lv_rejected) = /z2ui5/cl_ui5_http_handler=>_check_csrf_rejected(
                            active  = abap_true
                            origin  = `https://App.Corp:44300`
                            referer = ``
                            host    = `app.corp:44300` ).

    cl_abap_unit_assert=>assert_false( lv_rejected ).

  ENDMETHOD.

  METHOD test_csrf_cross_origin.

    " different host authority -> rejected
    DATA(lv_rejected) = /z2ui5/cl_ui5_http_handler=>_check_csrf_rejected(
                            active  = abap_true
                            origin  = `https://evil.example.com`
                            referer = ``
                            host    = `app.corp:44300` ).

    cl_abap_unit_assert=>assert_true( lv_rejected ).

  ENDMETHOD.

  METHOD test_csrf_no_headers.

    " lenient: no Origin and no Referer -> allowed (proxies / old clients)
    DATA(lv_rejected) = /z2ui5/cl_ui5_http_handler=>_check_csrf_rejected(
                            active  = abap_true
                            origin  = ``
                            referer = ``
                            host    = `app.corp:44300` ).

    cl_abap_unit_assert=>assert_false( lv_rejected ).

  ENDMETHOD.

  METHOD test_csrf_referer.

    " Origin absent -> fall back to Referer (with a path), cross-site -> rejected
    DATA(lv_rejected) = /z2ui5/cl_ui5_http_handler=>_check_csrf_rejected(
                            active  = abap_true
                            origin  = ``
                            referer = `https://evil.example.com/attack?x=1`
                            host    = `app.corp:44300` ).

    cl_abap_unit_assert=>assert_true( lv_rejected ).

  ENDMETHOD.

  METHOD test_csrf_default_port.

    " the port a scheme implies is no difference in authority: the browser
    " writes the Origin without it, a proxy forwards the Host with it
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_http_handler=>_check_csrf_rejected(
                            active  = abap_true
                            origin  = `https://app.corp`
                            referer = ``
                            host    = `app.corp:443` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_http_handler=>_check_csrf_rejected(
                            active  = abap_true
                            origin  = `http://app.corp:80`
                            referer = ``
                            host    = `app.corp` ) ).
    " ...while a real port still counts
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_http_handler=>_check_csrf_rejected(
                            active  = abap_true
                            origin  = `https://app.corp:8443`
                            referer = ``
                            host    = `app.corp` ) ).
    " and a host that merely ENDS in the digits is not a default port
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_http_handler=>_check_csrf_rejected(
                            active  = abap_true
                            origin  = `https://App443/x`
                            referer = ``
                            host    = `app443` ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_http_handler=>_check_csrf_rejected(
                            active  = abap_true
                            origin  = `https://app443`
                            referer = ``
                            host    = `app` ) ).

  ENDMETHOD.

  " The next test exercises z2ui5_cl_ui5f_preload rather than this class.
  " That class is generated (see tools/app2abap/trans2abap.js) and its
  " package is wiped on every regeneration, so it cannot carry a test include
  " of its own - and _http_get_bundle( ) above is the consumer that breaks: it
  " answers with the preload as one script, which the GET page's control loads.

  METHOD test_preload_literals.

    " Every non-.js resource is embedded as a JS single-quoted string literal.
    " On such a line, once the escaped apostrophes are taken out, the only ones
    " left must be the two delimiters - one extra ends its literal early, and
    " that is a syntax error for the whole bundle script, so no module of
    " the frontend is registered and the page stays blank. A UI5 expression binding is
    " the everyday source of such an apostrophe:
    "   title="{= ${/appName} ? 'a' : 'b' }"
    " The .js entries are skipped on purpose: their content is the function
    " body, JavaScript rather than a string, and its apostrophes are its own.
    DATA lt_lines  TYPE string_table.
    DATA lt_quotes TYPE string_table.
    DATA lv_rest   TYPE string.
    DATA lv_checked TYPE i.

    DATA(lv_preload) = /z2ui5/cl_ui5f_preload=>get_bundle( ).

    SPLIT lv_preload AT |\n| INTO TABLE lt_lines.

    LOOP AT lt_lines INTO DATA(lv_line).

      IF lv_line NP |      "{ c_ns }/*": '*',|.
        CONTINUE.
      ENDIF.

      lv_rest = replace( val  = lv_line
                         sub  = `\'`
                         with = ``
                         occ  = 0 ).

      " n separators produce n + 1 parts, so two delimiters leave three parts
      SPLIT lv_rest AT `'` INTO TABLE lt_quotes.
      cl_abap_unit_assert=>assert_equals(
          exp = 3
          act = lines( lt_quotes )
          msg = `a preload text resource carries an unescaped apostrophe` ).

      lv_checked = lv_checked + 1.

    ENDLOOP.

    " guard the guard: the entries have to be there at all
    cl_abap_unit_assert=>assert_differs( exp = 0
                                         act = lv_checked ).

  ENDMETHOD.

  METHOD test_main_get_bundle.

    DATA(ls_result) = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle` ) ) ) ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).
    " the page's preload registration and nothing of the page around it
    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = ls_result-body
                       sub = `(function () {` ) = 0 ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |"{ c_ns }/Component.js": function()| ) ).
    " (the modules, the tail among them, are delivered minified - the texts
    " below are terser's print of bundle/tail/embed.js, not its source lines)
    " ...the component a second time, under the name the control creates it
    " by when the page's own component is z2ui5 (the BSP of src/03/02 and
    " the app of the branch cloud)
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |"{ c_ns }/embed/frontend/Component.js": entries["{ c_ns }/Component.js"]| ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |componentName:"{ c_ns }.embed.frontend",| ) ).
    " ...and the one call the embedding control makes: the app is made by
    " the bundle's own module, with the installation's settings
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS `create:function(settings){` ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS `resolve(Embed.create(settings,installation))` ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |"{ c_ns }/core/Embed.js": function()| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS `<!DOCTYPE` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS `onInitComponent` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS `ComponentSupport` ) ).
    " ...and the module the embedding page recognises it by, with the
    " sibling BSPs the page itself hands the component as well
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |sap.ui.define("{ c_ns }/embed",function()\{| ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS `ccResourceRoot:"/sap/bc/ui5_ui5/sap/z2ui5_cci",` ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS `cccResourceRoot:"/sap/bc/ui5_ui5/sap/z2ui5_ccc"` ) ).
    " ...and the path the node has on the system, for a page that reaches
    " it through a proxy's prefix (Component.init rebases the roots by it)
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS `nodePath:"/sap/bc/z2ui5",` ) ).

  ENDMETHOD.

  METHOD test_main_get_bundle_path.

    " the path reaches the module as it came - a node under another name, a
    " trailing slash - so the embedding page can compare it with the
    " endpoint it loaded the bundle from
    DATA(ls_result) = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5_other/`
        t_params = VALUE #( ( n = `z2ui5-bundle` ) ) ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS `nodePath:"/sap/bc/z2ui5_other/",` ) ).

    " a stack that reports no path - a direct call, a shim without the
    " header - leaves the field empty rather than out; Component.init reads
    " an empty one as none and keeps the roots as they are
    ls_result = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        t_params = VALUE #( ( n = `z2ui5-bundle` ) ) ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS `nodePath:"",` ) ).

    " the path is what the stack reports of the request URL, and an ICF node
    " matches on its prefix - what could end the string literal of a script
    " the host's page runs cannot
    ls_result = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5/a"b\c</script>`
        t_params = VALUE #( ( n = `z2ui5-bundle` ) ) ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS `nodePath:"/sap/bc/z2ui5/a\"b\\c<\/script>",` ) ).
    cl_abap_unit_assert=>assert_false(
        xsdbool( ls_result-body CS `a"b\c</script>` ) ).

  ENDMETHOD.

  METHOD test_main_get_devtools.

    DATA(ls_result) = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle` v = `devtools` ) ) ) ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).
    " the devtools bundle, as generated, and nothing of the page or of the
    " embed module around it
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5f_preload=>get_devtools( )
                                        act = ls_result-body ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |"{ c_ns }/devtools/DeveloperTools.js": function()| ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |"{ c_ns }/devtools/DeveloperTools.fragment.xml": '| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS `<!DOCTYPE` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS |{ c_ns }/embed| ) ).
    " the eager half of the tools is the shell's, not the bundle's
    cl_abap_unit_assert=>assert_false(
        xsdbool( ls_result-body CS |"{ c_ns }/devtools/DevTools.js"| ) ).
    cl_abap_unit_assert=>assert_false(
        xsdbool( ls_result-body CS |"{ c_ns }/devtools/Recorder.js"| ) ).

    " the page's auto-open parameter is not the bundle's
    ls_result = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-devtools` v = `1` ) ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `<!DOCTYPE html>` ) ).

    " any other value of the parameter is the frontend bundle
    ls_result = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle` v = `x` ) ) ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |sap.ui.define("{ c_ns }/embed",function()\{| ) ).

  ENDMETHOD.

  METHOD test_devtools_not_in_shell.

    DATA(lv_page) = replace( val  = /z2ui5/cl_ui5f_preload=>page_namespace
                             sub  = `.`
                             with = `/` ).

    " the frontend bundle carries the eager half of the developer tools and
    " none of the bundled files - and the devtools bundle carries exactly
    " the rest, under its own digest. The page's inline script carries
    " nothing of the frontend at all: the app of app_source/webapp - a
    " component with one view - and the control that view holds
    DATA(lv_shell)  = /z2ui5/cl_ui5f_preload=>get( ).
    DATA(lv_bundle) = /z2ui5/cl_ui5f_preload=>get_bundle( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_shell CS |"{ c_ns }/Component.js": function()| ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_shell CS |"{ lv_page }/view/Main.view.xml": '| ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_shell CS `\x3cz2ui5:Container` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_shell CS |"{ c_ns }/embed/Container.js": function()| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_shell CS |"{ c_ns }/core/| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_shell CS |"{ c_ns }/devtools/| ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_bundle CS |"{ c_ns }/devtools/DevTools.js"| ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_bundle CS |"{ c_ns }/devtools/Console.js"| ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_bundle CS |"{ c_ns }/devtools/Recorder.js"| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_bundle CS |"{ c_ns }/devtools/DeveloperTools.js"| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_bundle CS |"{ c_ns }/devtools/Picker.js"| ) ).
    cl_abap_unit_assert=>assert_not_initial( /z2ui5/cl_ui5f_preload=>devtools_hash ).
    cl_abap_unit_assert=>assert_differs( exp = /z2ui5/cl_ui5f_preload=>build_hash
                                         act = /z2ui5/cl_ui5f_preload=>devtools_hash ).

  ENDMETHOD.

  METHOD test_main_get_cc.

    DATA(ls_result) = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle` v = `cc` ) ) ) ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).
    " the custom controls bundle, as generated, and nothing of the page, of
    " the frontend or of the embed module around it
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5f_preload=>get_cc( )
                                        act = ls_result-body ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = ls_result-body
                       sub = `sap.ui.require.preload({` ) = 0 ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |"{ c_ns }/cc/Dirty.js": function()| ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |"{ c_ns }/cc/Websocket.js": function()| ) ).
    " ...and the module the frontend tells this bundle from any other 200
    " answer by (z2ui5/core/CustomControls)
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |sap.ui.define("{ c_ns }/cc/bundle", function () \{| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS `<!DOCTYPE` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS |{ c_ns }/embed| ) ).
    " (a control names modules of the frontend bundle as its dependencies -
    " what the bundle does not do is carry one)
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS |"{ c_ns }/Component.js"| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS |"{ c_ns }/core/Lib.js"| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS |"{ c_ns }/devtools/| ) ).

    " the version the frontend asks with changes nothing about the answer:
    " a page loaded before a redeployment still gets the controls of today
    ls_result = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle`  v = `cc` )
                            ( n = `z2ui5-version` v = `0000000000000000` ) ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5f_preload=>get_cc( )
                                        act = ls_result-body ).

    " the version parameter alone asks for no bundle: the page, as always
    ls_result = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-version` v = /z2ui5/cl_ui5f_preload=>cc_hash ) ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `<!DOCTYPE html>` ) ).

  ENDMETHOD.

  METHOD test_main_get_cci_unknown.

    " Holds with and without abap2UI5-addons/custom-controls on the system:
    " no class at all, or a class that does not know the name, is the same
    " answer. (The answer for a name it knows is the addon's to test; the
    " browser half is node/tests/e2e/cci-bundle.spec.js.)
    DATA(ls_result) = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle` v = `cci` )
                            ( n = `z2ui5-name`   v = `NoSuchControl%2Clib%2Fno-such-file.js` ) ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 404
                                        act = ls_result-status_code ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS `<!DOCTYPE` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS `sap.ui.require.preload` ) ).

    " ...and so is a request that names nothing
    ls_result = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle` v = `cci` ) ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 404
                                        act = ls_result-status_code ).

  ENDMETHOD.

  METHOD test_cc_not_in_bundle.

    " the frontend bundle carries no custom control - they are the third
    " bundle - but it names that bundle by its digest, in the module a
    " page finds the frontend by: z2ui5/core/CustomControls asks for the
    " controls under it, and its presence is how the frontend knows there
    " is a bundle to ask for
    DATA(lv_bundle) = /z2ui5/cl_ui5f_preload=>get_bundle( ).
    DATA(lv_cc)     = /z2ui5/cl_ui5f_preload=>get_cc( ).
    " (the shell names two of them - the probe of cc/Dirty, the module the
    " controls bundle ends in - and registers none)
    cl_abap_unit_assert=>assert_false( xsdbool( lv_bundle CS |"{ c_ns }/cc/Dirty.js"| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_bundle CS |"{ c_ns }/cc/InputExt.js"| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_bundle CS |"{ c_ns }/cc/UITableExt.js"| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_bundle CS |"{ c_ns }/cc/Websocket.js"| ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_bundle CS |"{ c_ns }/core/CustomControls.js": function()| ) ).
    cl_abap_unit_assert=>assert_not_initial( /z2ui5/cl_ui5f_preload=>cc_hash ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( lv_bundle CS |ccBundle:"{ /z2ui5/cl_ui5f_preload=>cc_hash }",| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_bundle CS `@z2ui5-cc-version@` ) ).
    " ...and the controls are all there, in the bundle of their own
    cl_abap_unit_assert=>assert_true( xsdbool( lv_cc CS |"{ c_ns }/cc/CameraPicture.js": function()| ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_cc CS |"{ c_ns }/cc/InputExt.js": function()| ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_cc CS |"{ c_ns }/cc/MultiInputExt.js": function()| ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_cc CS |"{ c_ns }/cc/UITableExt.js": function()| ) ).
    cl_abap_unit_assert=>assert_differs( exp = /z2ui5/cl_ui5f_preload=>build_hash
                                         act = /z2ui5/cl_ui5f_preload=>cc_hash ).
    cl_abap_unit_assert=>assert_differs( exp = /z2ui5/cl_ui5f_preload=>devtools_hash
                                         act = /z2ui5/cl_ui5f_preload=>cc_hash ).

  ENDMETHOD.

  METHOD test_main_get_no_bundle.

    DATA(lv_page) = replace( val  = /z2ui5/cl_ui5f_preload=>page_namespace
                             sub  = `.`
                             with = `/` ).

    " any other parameter - an app_start above all - keeps the page: the node
    " stays the direct way into abap2UI5
    DATA(ls_result) = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        t_params = VALUE #( ( n = `app_start`
                              v = `z2ui5_cl_ui5_app_hi_world` ) ) ) ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).
    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS `<!DOCTYPE html>` ) ).
    " ...which is the app with the one view and the embed control in it,
    " told that it runs on the node itself, and carries nothing of the
    " frontend: neither its modules nor the module the bundle is recognised
    " by. Which class starts is not the page's business - no name in it
    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS |"{ c_ns }/embed/Container.js": function()| ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( ls_result-body CS |"{ lv_page }/view/Main.view.xml": '| ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( ls_result-body CS |data-settings='\{"id" : "{ c_ns }", "componentData" : \{"checkLocal" : true, "bundle" : "| &&
                                    /z2ui5/cl_ui5f_preload=>build_hash && `"}}'` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS |"{ c_ns }/core/| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS |sap.ui.define("{ c_ns }/embed"| ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( to_upper( ls_result-body ) CS `Z2UI5_CL_UI5_APP_HI_WORLD` ) ).

  ENDMETHOD.

ENDCLASS.


" Recording double for the layer-0 HTTP wrapper. set_response( ) and main( )
" talk to the stack only through z2ui5_cl_ui5_util_http, whose methods are
" all redefinable - so the double records what the handler sends (headers,
" status, body) and answers the request headers a test seeded, and the
" response path runs without any ICF stack behind it.
CLASS ltcl_http_mock DEFINITION INHERITING FROM /z2ui5/cl_ui5_util_http
  FINAL FOR TESTING.

  PUBLIC SECTION.
    DATA ms_req_info   TYPE ty_s_http_req.
    DATA mt_req_header TYPE /z2ui5/if_client=>ty_t_name_value.
    DATA mt_res_header TYPE /z2ui5/if_client=>ty_t_name_value.
    DATA mv_cdata      TYPE string.
    DATA mv_status     TYPE i.
    DATA mv_reason     TYPE string.
    " the contextid handover: the cookie the stack would have set, whether
    " the handler took it off again, and what it asked for statefulness
    DATA mv_res_cookie     TYPE string.
    DATA mv_cookie_deleted TYPE abap_bool.
    DATA mv_stateful       TYPE i.
    DATA mv_stateful_set   TYPE abap_bool.

    METHODS get_req_info           REDEFINITION.
    METHODS get_header_field       REDEFINITION.
    METHODS set_header_field       REDEFINITION.
    METHODS set_cdata              REDEFINITION.
    METHODS set_status             REDEFINITION.
    METHODS set_session_stateful   REDEFINITION.
    METHODS get_response_cookie    REDEFINITION.
    METHODS delete_response_cookie REDEFINITION.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_http_mock IMPLEMENTATION.

  METHOD get_req_info.
    result = ms_req_info.
  ENDMETHOD.

  METHOD get_header_field.
    DATA(lv_name) = to_lower( val ).
    ASSIGN mt_req_header[ n = lv_name ] TO FIELD-SYMBOL(<header>).
    IF <header> IS ASSIGNED.
      result = <header>-v.
    ENDIF.
  ENDMETHOD.

  METHOD set_header_field.
    " last write wins, like the real stack - replace an existing entry
    DATA(lv_name) = to_lower( n ).
    DELETE mt_res_header WHERE n = lv_name.
    INSERT VALUE #( n = lv_name
                    v = v ) INTO TABLE mt_res_header.
  ENDMETHOD.

  METHOD set_cdata.
    mv_cdata = val.
  ENDMETHOD.

  METHOD set_status.
    mv_status = code.
    mv_reason = reason.
  ENDMETHOD.

  METHOD set_session_stateful.
    mv_stateful     = val.
    mv_stateful_set = abap_true.
  ENDMETHOD.

  METHOD get_response_cookie.
    IF to_lower( val ) = `sap-contextid`.
      result = mv_res_cookie.
    ENDIF.
  ENDMETHOD.

  METHOD delete_response_cookie.
    IF to_lower( val ) = `sap-contextid`.
      CLEAR mv_res_cookie.
      mv_cookie_deleted = abap_true.
    ENDIF.
  ENDMETHOD.

ENDCLASS.


" Exit stub for the CSRF/forwarded-host tests: the seeded defaults the real
" z2ui5_cl_ui5_user_exit=>set_config_http_post would provide, with the
" trust-forwarded-host switch under test control.
CLASS ltcl_exit_stub DEFINITION FINAL FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_ui5_exit.
    DATA mv_trust_forwarded TYPE abap_bool.
    " a customer exit whose GET config raises - the shape set_response has
    " to survive (test_exit_get_raises_answers)
    DATA mv_raise_get       TYPE abap_bool.
    " how often the handler asked - once per request each
    " (test_post_asks_exit_once)
    DATA mv_calls_get       TYPE i.
    DATA mv_calls_post      TYPE i.
    " check_hide_error_details (test_devtools_hidden_refused)
    DATA mv_hide_error_details TYPE abap_bool.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_exit_stub IMPLEMENTATION.

  METHOD /z2ui5/if_ui5_exit~set_config_http_get.
    mv_calls_get = mv_calls_get + 1.
    IF mv_raise_get = abap_true.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = `EXIT_GET_BROKEN`.
    ENDIF.
    cs_config-theme = `sap_horizon`.
  ENDMETHOD.

  METHOD /z2ui5/if_ui5_exit~set_config_http_post.
    mv_calls_post = mv_calls_post + 1.
    cs_config-draft_exp_time_in_hours    = 4.
    cs_config-check_csrf_active          = abap_true.
    cs_config-check_trust_forwarded_host = mv_trust_forwarded.
    cs_config-check_hide_error_details   = mv_hide_error_details.
  ENDMETHOD.

ENDCLASS.


" The exit singleton (gi_me) is PROTECTED class-data of the default exit, so
" a subclass is the smallest door for swapping in the stub above - the tests
" cannot be LOCAL FRIENDS of a class in another pool.
CLASS ltcl_exit_injector DEFINITION INHERITING FROM /z2ui5/cl_ui5_user_exit
  FINAL FOR TESTING.

  PUBLIC SECTION.
    CLASS-METHODS inject
      IMPORTING
        ii_exit TYPE REF TO /z2ui5/if_ui5_exit.

    CLASS-METHODS reset.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_exit_injector IMPLEMENTATION.

  METHOD inject.
    gi_me = ii_exit.
  ENDMETHOD.

  METHOD reset.
    CLEAR gi_me.
    CLEAR gi_user_exit.
  ENDMETHOD.

ENDCLASS.


" the server object an ICF handler hands over, reduced to what factory( )
" reads from it: a RESPONSE attribute. The request side is not touched by
" factory( ) itself
CLASS ltcl_server_shape DEFINITION FINAL.
  PUBLIC SECTION.
    DATA response TYPE REF TO object.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_server_shape IMPLEMENTATION.
ENDCLASS.


CLASS ltcl_test_http_response DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION LONG.

  PRIVATE SECTION.
    " the UI5 namespace the frontend is registered under: z2ui5 here, the
    " installation's own in a renamed one (npm run rename) - a test takes it
    " from the generated class and never spells it out
    CONSTANTS c_ns TYPE string VALUE /z2ui5/cl_ui5f_preload=>ui5_namespace.

    DATA mo_handler TYPE REF TO /z2ui5/cl_ui5_http_handler.
    DATA mo_mock    TYPE REF TO ltcl_http_mock.

    METHODS setup.
    METHODS teardown.

    "! Reset the per-work-process caches so every test starts from a cold
    "! shell cache and the default exit - and leaves the other test classes
    "! the same state.
    METHODS caches_clear.

    METHODS handler_create.

    METHODS header_value
      IMPORTING
        name          TYPE string
      RETURNING
        VALUE(result) TYPE string.

    "! Run _http_get( ) against exactly this exit config (the per-request
    "! config cache is pre-filled, so the user exit is never asked) and hand
    "! back the shell body; the cache key is read off the class afterwards.
    METHODS shell_for_config
      IMPORTING
        is_config     TYPE /z2ui5/if_ui5_exit=>ty_s_http_config
      RETURNING
        VALUE(result) TYPE string.

    "! The same for a request that has a path: _http_get_page( ), which
    "! _main( ) asks for the page of the request it routes.
    METHODS page_for_path
      IMPORTING
        is_config     TYPE /z2ui5/if_ui5_exit=>ty_s_http_config
        iv_path       TYPE string
      RETURNING
        VALUE(result) TYPE string.

    "! how often sub stands in val
    METHODS occurrences
      IMPORTING
        val           TYPE string
        sub           TYPE string
      RETURNING
        VALUE(result) TYPE i.

    METHODS test_cache_key_covers_inputs FOR TESTING RAISING cx_static_check.
    METHODS test_cache_hit_same_config   FOR TESTING RAISING cx_static_check.
    METHODS test_get_304_on_if_none_match FOR TESTING RAISING cx_static_check.
    METHODS test_get_304_weak_tag FOR TESTING RAISING cx_static_check.
    METHODS test_get_no_304_on_stale_tag FOR TESTING RAISING cx_static_check.
    METHODS test_cache_control_post      FOR TESTING RAISING cx_static_check.
    METHODS test_cache_control_error     FOR TESTING RAISING cx_static_check.
    " a 405 names the methods the resource takes
    METHODS test_allow_on_405            FOR TESTING RAISING cx_static_check.
    METHODS test_cache_control_head      FOR TESTING RAISING cx_static_check.
    " the two HEADs: only the terminate ping ends the stateful session, the
    " X-CSRF-Token fetch a token layer forwards leaves it running
    METHODS test_head_terminate_ping     FOR TESTING RAISING cx_static_check.
    METHODS test_head_token_fetch_keeps  FOR TESTING RAISING cx_static_check.
    METHODS test_fwd_host_trusted        FOR TESTING RAISING cx_static_check.
    METHODS test_fwd_host_padded         FOR TESTING RAISING cx_static_check.
    " an X-Forwarded-Host whose first entry is empty does not switch the
    " origin comparison off - the Host header decides
    METHODS test_fwd_host_empty_entry    FOR TESTING RAISING cx_static_check.
    " the contextid handover, cookie -> header and back
    METHODS test_ctxid_cookie_to_header  FOR TESTING RAISING cx_static_check.
    METHODS test_ctxid_cookie_kept       FOR TESTING RAISING cx_static_check.
    METHODS test_ctxid_echoed            FOR TESTING RAISING cx_static_check.
    METHODS test_ctxid_absent_no_header  FOR TESTING RAISING cx_static_check.
    METHODS test_fwd_host_opt_out        FOR TESTING RAISING cx_static_check.
    " a roundtrip asks the exit once per config, and nothing of the answer
    " outlives the request
    METHODS test_post_asks_exit_once     FOR TESTING RAISING cx_static_check.
    METHODS test_devtools_hidden_refused FOR TESTING RAISING cx_static_check.
    METHODS test_etag_equal_length       FOR TESTING RAISING cx_static_check.
    METHODS test_etag_position_mix       FOR TESTING RAISING cx_static_check.
    METHODS test_etag_follows_cache_key  FOR TESTING RAISING cx_static_check.
    METHODS test_exit_get_raises_answers FOR TESTING RAISING cx_static_check.
    METHODS test_get_304_skips_build     FOR TESTING RAISING cx_static_check.
    METHODS test_get_stale_tag_builds    FOR TESTING RAISING cx_static_check.
    METHODS test_get_304_end_to_end      FOR TESTING RAISING cx_static_check.
    METHODS test_etag_after_304_of_other FOR TESTING RAISING cx_static_check.
    " the inline script of the shell is allowed by its hash, not by
    " 'unsafe-inline' - see _csp_add_script_hash
    METHODS test_csp_hash_default        FOR TESTING RAISING cx_static_check.
    METHODS test_csp_hash_unsafe_inline  FOR TESTING RAISING cx_static_check.
    METHODS test_csp_hash_directives     FOR TESTING RAISING cx_static_check.
    METHODS test_csp_hash_header_value   FOR TESTING RAISING cx_static_check.
    METHODS test_csp_hash_once           FOR TESTING RAISING cx_static_check.
    METHODS test_csp_hash_per_directive  FOR TESTING RAISING cx_static_check.
    METHODS test_csp_hash_security_hdr   FOR TESTING RAISING cx_static_check.
    METHODS test_shell_script_is_preload FOR TESTING RAISING cx_static_check.
    METHODS test_style_exit_element      FOR TESTING RAISING cx_static_check.
    " the preconnect to the UI5 origin: for an absolute src only, outside
    " the hashed script
    METHODS test_preconnect_cdn          FOR TESTING RAISING cx_static_check.
    METHODS test_preconnect_relative     FOR TESTING RAISING cx_static_check.
    " the two hints that start the frontend while UI5 boots: the bundle
    " preload, only for a path it is certain to match on, and sap.m on the
    " bootstrap tag, unless the exit names the libraries itself
    METHODS test_bundle_preload_hint     FOR TESTING RAISING cx_static_check.
    METHODS test_bundle_preload_paths    FOR TESTING RAISING cx_static_check.
    METHODS test_bundle_preload_routed   FOR TESTING RAISING cx_static_check.
    METHODS test_bundle_preload_in_key   FOR TESTING RAISING cx_static_check.
    METHODS test_bootstrap_libs_default  FOR TESTING RAISING cx_static_check.
    METHODS test_bootstrap_libs_exit     FOR TESTING RAISING cx_static_check.
    " the bundle: sent as JavaScript under a tag of its own, revalidated to a
    " bodyless 304, and without touching the page's tag
    METHODS test_bundle_response         FOR TESTING RAISING cx_static_check.
    METHODS test_bundle_304              FOR TESTING RAISING cx_static_check.
    " the devtools bundle: the same headers, a tag of its own that is not
    " the frontend bundle's
    METHODS test_devtools_response       FOR TESTING RAISING cx_static_check.
    METHODS test_bundle_versioned        FOR TESTING RAISING cx_static_check.
    METHODS test_bundle_two_kinds        FOR TESTING RAISING cx_static_check.
    METHODS test_devtools_304            FOR TESTING RAISING cx_static_check.
    " the custom controls bundle: the same headers under a tag of its own,
    " kept for good when asked for by its version, revalidated to a 304
    " otherwise
    METHODS test_cc_response             FOR TESTING RAISING cx_static_check.
    METHODS test_cc_versioned            FOR TESTING RAISING cx_static_check.
    METHODS test_cc_304                  FOR TESTING RAISING cx_static_check.
    METHODS test_factory_onprem      FOR TESTING RAISING cx_static_check.
    METHODS test_factory_cloud       FOR TESTING RAISING cx_static_check.
    METHODS test_factory_nothing     FOR TESTING RAISING cx_static_check.
    " the addon's class carries the prefix of this installation - not a
    " literal of the full name, which the namespace rename would leave
    " asking for the original
    METHODS test_cci_class           FOR TESTING RAISING cx_static_check.
ENDCLASS.



CLASS ltcl_test_http_response IMPLEMENTATION.

  METHOD setup.
    caches_clear( ).
  ENDMETHOD.

  METHOD teardown.
    caches_clear( ).
    ltcl_exit_injector=>reset( ).
  ENDMETHOD.

  METHOD caches_clear.
    CLEAR /z2ui5/cl_ui5_http_get=>ss_config_http_get.
    CLEAR /z2ui5/cl_ui5_http_get=>sv_config_http_get_set.
    CLEAR /z2ui5/cl_ui5_http_get=>sv_get_cache_key.
    CLEAR /z2ui5/cl_ui5_http_get=>sv_get_cache_body.
    CLEAR /z2ui5/cl_ui5_http_get=>sv_get_etag.
    CLEAR /z2ui5/cl_ui5_http_get=>sv_get_etag_key.
    CLEAR /z2ui5/cl_ui5_http_get=>sv_if_none_match.
  ENDMETHOD.

  METHOD handler_create.
    mo_handler = NEW #( ).
    mo_mock    = NEW #( ).
    mo_handler->mo_server = mo_mock.
  ENDMETHOD.

  METHOD header_value.
    ASSIGN mo_mock->mt_res_header[ n = name ] TO FIELD-SYMBOL(<header>).
    IF <header> IS ASSIGNED.
      result = <header>-v.
    ENDIF.
  ENDMETHOD.

  METHOD shell_for_config.
    /z2ui5/cl_ui5_http_get=>ss_config_http_get     = is_config.
    /z2ui5/cl_ui5_http_get=>sv_config_http_get_set = abap_true.
    DATA(ls_res) = /z2ui5/cl_ui5_http_handler=>_http_get( ).
    result = ls_res-body.
  ENDMETHOD.

  METHOD page_for_path.
    /z2ui5/cl_ui5_http_get=>ss_config_http_get     = is_config.
    /z2ui5/cl_ui5_http_get=>sv_config_http_get_set = abap_true.
    DATA(ls_res) = /z2ui5/cl_ui5_http_get=>_http_get_page( iv_path ).
    result = ls_res-body.
  ENDMETHOD.

  METHOD occurrences.
    result = count( val = val
                    sub = sub ).
  ENDMETHOD.

  METHOD test_cache_key_covers_inputs.

    " every input the shell body is built from must be part of the cache
    " key: a changed input that leaves the key unchanged would serve the
    " previous page to the whole work process
    DATA(ls_base) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config(
        theme                   = `sap_horizon`
        src                     = `https://sdk.example/sap-ui-core.js`
        content_security_policy = `<meta http-equiv="Content-Security-Policy" content="default-src 'self'"/>` ).

    DATA(lv_body_base) = shell_for_config( ls_base ).
    DATA(lv_key_base)  = /z2ui5/cl_ui5_http_get=>sv_get_cache_key.
    cl_abap_unit_assert=>assert_not_initial( lv_key_base ).

    DATA(ls_config) = ls_base.
    ls_config-theme = `sap_fiori_3`.
    DATA(lv_body) = shell_for_config( ls_config ).
    cl_abap_unit_assert=>assert_differs( exp = lv_key_base
                                         act = /z2ui5/cl_ui5_http_get=>sv_get_cache_key ).
    cl_abap_unit_assert=>assert_differs( exp = lv_body_base
                                         act = lv_body ).

    ls_config = ls_base.
    ls_config-src = `https://other.example/sap-ui-core.js`.
    lv_body = shell_for_config( ls_config ).
    cl_abap_unit_assert=>assert_differs( exp = lv_key_base
                                         act = /z2ui5/cl_ui5_http_get=>sv_get_cache_key ).
    cl_abap_unit_assert=>assert_differs( exp = lv_body_base
                                         act = lv_body ).

    ls_config = ls_base.
    ls_config-content_security_policy = `<meta http-equiv="Content-Security-Policy" content="default-src 'none'"/>`.
    lv_body = shell_for_config( ls_config ).
    cl_abap_unit_assert=>assert_differs( exp = lv_key_base
                                         act = /z2ui5/cl_ui5_http_get=>sv_get_cache_key ).
    cl_abap_unit_assert=>assert_differs( exp = lv_body_base
                                         act = lv_body ).

    ls_config = ls_base.
    ls_config-styles_css = `.z2ui5-test { color: red; }`.
    lv_body = shell_for_config( ls_config ).
    cl_abap_unit_assert=>assert_differs( exp = lv_key_base
                                         act = /z2ui5/cl_ui5_http_get=>sv_get_cache_key ).
    cl_abap_unit_assert=>assert_differs( exp = lv_body_base
                                         act = lv_body ).

    ls_config = ls_base.
    ls_config-t_add_config = VALUE #( ( n = `data-sap-ui-language`
                                        v = `EN` ) ).
    lv_body = shell_for_config( ls_config ).
    cl_abap_unit_assert=>assert_differs( exp = lv_key_base
                                         act = /z2ui5/cl_ui5_http_get=>sv_get_cache_key ).
    cl_abap_unit_assert=>assert_differs( exp = lv_body_base
                                         act = lv_body ).
    cl_abap_unit_assert=>assert_char_cp( exp = `* data-sap-ui-language='EN'*`
                                         act = lv_body ).

    " a name that is no attribute name is left out - escaping the quotes
    " alone let a blank or an `=` split it into several attributes
    ls_config = ls_base.
    ls_config-t_add_config = VALUE #( ( n = `data-x onload=alert(1) data-y` v = `1` )
                                      ( n = `1abc` v = `2` )
                                      ( n = `data-ok` v = `3` ) ).
    lv_body = shell_for_config( ls_config ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_body CS `onload=alert(1)` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_body CS ` data-y='1'` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_body CS ` 1abc='2'` ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `* data-ok='3'*`
                                         act = lv_body ).

  ENDMETHOD.

  METHOD test_cache_hit_same_config.

    DATA(ls_config) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config(
        theme = `sap_horizon`
        src   = `https://sdk.example/sap-ui-core.js` ).

    shell_for_config( ls_config ).

    " prove the second call is answered from the cache, not rebuilt: plant a
    " sentinel as the cached body - an unchanged key must hand it back
    /z2ui5/cl_ui5_http_get=>sv_get_cache_body = `CACHED_SENTINEL`.
    DATA(lv_body) = shell_for_config( ls_config ).

    cl_abap_unit_assert=>assert_equals( exp = `CACHED_SENTINEL`
                                        act = lv_body ).

  ENDMETHOD.

  METHOD test_get_304_on_if_none_match.

    handler_create( ).
    mo_handler->ms_req-method = `GET`.
    mo_handler->ms_res = VALUE #( body          = `<html>shell</html>`
                                  status_code   = 200
                                  status_reason = `OK` ).
    /z2ui5/cl_ui5_http_get=>sv_get_etag = `"1.0-11-22-33"`.
    INSERT VALUE #( n = `if-none-match`
                    v = `"1.0-11-22-33"` ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->set_response( ).

    " matching validator: bodyless 304 with the ETag and revalidation policy
    cl_abap_unit_assert=>assert_equals( exp = 304
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_initial( mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = `"1.0-11-22-33"`
                                        act = header_value( `etag` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `private, no-cache`
                                        act = header_value( `cache-control` ) ).

  ENDMETHOD.

  METHOD test_get_304_weak_tag.

    " the validator as a recompressing proxy hands it back: weak-marked, in
    " a list, with whitespace - still the bodyless 304 of an exact match
    handler_create( ).
    mo_handler->ms_req-method = `GET`.
    mo_handler->ms_res = VALUE #( body          = `<html>shell</html>`
                                  status_code   = 200
                                  status_reason = `OK` ).
    /z2ui5/cl_ui5_http_get=>sv_get_etag = `"1.0-11-22-33"`.
    INSERT VALUE #( n = `if-none-match`
                    v = `"1.0-00-00-00", W/"1.0-11-22-33"` ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->set_response( ).

    cl_abap_unit_assert=>assert_equals( exp = 304
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_initial( mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = `"1.0-11-22-33"`
                                        act = header_value( `etag` ) ).

  ENDMETHOD.

  METHOD test_get_no_304_on_stale_tag.

    handler_create( ).
    mo_handler->ms_req-method = `GET`.
    mo_handler->ms_res = VALUE #( body          = `<html>shell</html>`
                                  status_code   = 200
                                  status_reason = `OK` ).
    /z2ui5/cl_ui5_http_get=>sv_get_etag = `"1.0-11-22-33"`.
    INSERT VALUE #( n = `if-none-match`
                    v = `"1.0-99-99-99"` ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->set_response( ).

    " stale validator: the full 200 travels, carrying the CURRENT tag
    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_equals( exp = `<html>shell</html>`
                                        act = mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = `"1.0-11-22-33"`
                                        act = header_value( `etag` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `private, no-cache`
                                        act = header_value( `cache-control` ) ).

  ENDMETHOD.

  METHOD test_cache_control_post.

    handler_create( ).
    mo_handler->ms_req-method = `POST`.
    mo_handler->ms_res = VALUE #( body          = `{}`
                                  status_code   = 200
                                  status_reason = `OK` ).
    " even with a shell tag cached, a POST reply must never carry it
    /z2ui5/cl_ui5_http_get=>sv_get_etag = `"1.0-11-22-33"`.

    mo_handler->set_response( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_equals( exp = `no-cache, no-store, must-revalidate`
                                        act = header_value( `cache-control` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `no-cache`
                                        act = header_value( `pragma` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `0`
                                        act = header_value( `expires` ) ).
    cl_abap_unit_assert=>assert_initial( header_value( `etag` ) ).

  ENDMETHOD.

  METHOD test_allow_on_405.

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `PUT` ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 405
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_equals( exp = `GET, HEAD, POST`
                                        act = header_value( `allow` ) ).

    " ... and only a 405 does
    handler_create( ).
    mo_handler->ms_req-method = `GET`.
    mo_handler->ms_res = VALUE #( body          = `Internal Server Error`
                                  status_code   = 500
                                  status_reason = `Internal Server Error` ).
    mo_handler->set_response( ).
    cl_abap_unit_assert=>assert_initial( header_value( `allow` ) ).

  ENDMETHOD.

  METHOD test_cache_control_error.

    handler_create( ).
    mo_handler->ms_req-method = `GET`.
    mo_handler->ms_res = VALUE #( body          = `Internal Server Error`
                                  status_code   = 500
                                  status_reason = `Internal Server Error` ).
    /z2ui5/cl_ui5_http_get=>sv_get_etag = `"1.0-11-22-33"`.
    INSERT VALUE #( n = `if-none-match`
                    v = `"1.0-11-22-33"` ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->set_response( ).

    " an error body must never be revalidated into staying: no 304, no ETag,
    " the no-store trio
    cl_abap_unit_assert=>assert_equals( exp = 500
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_equals( exp = `no-cache, no-store, must-revalidate`
                                        act = header_value( `cache-control` ) ).
    cl_abap_unit_assert=>assert_initial( header_value( `etag` ) ).

  ENDMETHOD.

  METHOD test_cache_control_head.

    handler_create( ).
    " HEAD is the session-terminate ping, deliberately answered no-store and
    " never through the ETag/304 path - see the HEAD branch in main( )
    mo_handler->ms_req-method = `HEAD`.
    mo_handler->ms_res = VALUE #( status_code   = 200
                                  status_reason = `OK` ).
    /z2ui5/cl_ui5_http_get=>sv_get_etag = `"1.0-11-22-33"`.
    INSERT VALUE #( n = `if-none-match`
                    v = `"1.0-11-22-33"` ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->set_response( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_equals( exp = `no-cache, no-store, must-revalidate`
                                        act = header_value( `cache-control` ) ).
    cl_abap_unit_assert=>assert_initial( header_value( `etag` ) ).

  ENDMETHOD.

  METHOD test_head_terminate_ping.

    " core/Server.js endSession: the ping carries `sap-terminate: session`
    " and ends the stateful session, answered with an empty 200
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `HEAD` ).
    mo_mock->mt_req_header = VALUE #( ( n = `sap-terminate`
                                        v = `session` ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_mock->mv_stateful_set ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = mo_mock->mv_stateful ).

  ENDMETHOD.

  METHOD test_head_token_fetch_keeps.

    " the X-CSRF-Token fetch of core/Server.js, which a token layer in front
    " (an SAP approuter) answers and then forwards here: an empty 200, and
    " the stateful session is not touched - ending it would drop a stateful
    " app's session in the middle of the handshake
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `HEAD` ).
    mo_mock->mt_req_header = VALUE #( ( n = `x-csrf-token`
                                        v = `Fetch` ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_initial( mo_mock->mv_stateful_set ).

  ENDMETHOD.

  METHOD test_ctxid_cookie_to_header.

    " The stateful handover. ICF answers a stateful switch with a
    " `sap-contextid` COOKIE, and the framework's own frontend cannot read
    " one: a cookie set on the BSP path is not sent back by a fetch from
    " another path, and reading it from JS is not possible under HttpOnly.
    " So when the client says it accepts the id as a header
    " (`sap-contextid-accept: header`, which core/Server.js always sends),
    " the cookie is taken OFF the response and re-sent as a header. Both
    " halves matter: leaving the cookie on would hand the browser a second,
    " competing carrier of the same session id
    handler_create( ).
    mo_handler->ms_res = VALUE #( body          = `{}`
                                  status_code   = 200
                                  status_reason = `OK`
                                  s_stateful    = VALUE #( active   = 1
                                                           switched = abap_true ) ).
    mo_mock->mv_res_cookie = `SID:ANON:srv_A4H_00_abcdef`.
    INSERT VALUE #( n = `sap-contextid-accept`
                    v = `header` ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->set_response( ).

    cl_abap_unit_assert=>assert_equals( exp = `SID:ANON:srv_A4H_00_abcdef`
                                        act = header_value( `sap-contextid` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_mock->mv_cookie_deleted ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = mo_mock->mv_stateful ).

  ENDMETHOD.

  METHOD test_ctxid_cookie_kept.

    " a client that did NOT ask for the header form keeps the cookie: an
    " ordinary browser navigation to the BSP path carries it back by itself,
    " and deleting it there would end the session on the next request
    handler_create( ).
    mo_handler->ms_res = VALUE #( body          = `{}`
                                  status_code   = 200
                                  status_reason = `OK`
                                  s_stateful    = VALUE #( active   = 1
                                                           switched = abap_true ) ).
    mo_mock->mv_res_cookie = `SID:ANON:srv_A4H_00_abcdef`.

    mo_handler->set_response( ).

    cl_abap_unit_assert=>assert_initial( header_value( `sap-contextid` ) ).
    cl_abap_unit_assert=>assert_initial( mo_mock->mv_cookie_deleted ).
    cl_abap_unit_assert=>assert_equals( exp = `SID:ANON:srv_A4H_00_abcdef`
                                        act = mo_mock->mv_res_cookie ).

  ENDMETHOD.

  METHOD test_ctxid_echoed.

    " no switch on THIS response: the session id the request carried is
    " echoed so the frontend can keep sending it. Nothing else does that -
    " the cookie branch above only runs on the roundtrip that switched
    handler_create( ).
    mo_handler->ms_res = VALUE #( body          = `{}`
                                  status_code   = 200
                                  status_reason = `OK` ).
    INSERT VALUE #( n = `sap-contextid`
                    v = `SID:ANON:srv_A4H_00_abcdef` ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->set_response( ).

    cl_abap_unit_assert=>assert_equals( exp = `SID:ANON:srv_A4H_00_abcdef`
                                        act = header_value( `sap-contextid` ) ).
    " statefulness is not touched on a response that did not switch
    cl_abap_unit_assert=>assert_initial( mo_mock->mv_stateful_set ).

  ENDMETHOD.

  METHOD test_ctxid_absent_no_header.

    " a stateless request carries no id, and none is invented: an empty
    " `sap-contextid` header would be sent back by core/Server.js on the
    " next request (isValidContextId refuses `` and `undefined` for exactly
    " that reason) and asked ICF to resume a session that does not exist
    handler_create( ).
    mo_handler->ms_res = VALUE #( body          = `{}`
                                  status_code   = 200
                                  status_reason = `OK` ).

    mo_handler->set_response( ).

    cl_abap_unit_assert=>assert_initial( header_value( `sap-contextid` ) ).

  ENDMETHOD.

  METHOD test_fwd_host_trusted.

    " default posture: behind a proxy the external authority arrives in
    " X-Forwarded-Host (first entry), and comparing Origin against it lets
    " the legitimate request through although Host names the internal server
    DATA(lo_exit) = NEW ltcl_exit_stub( ).
    lo_exit->mv_trust_forwarded = abap_true.
    ltcl_exit_injector=>inject( lo_exit ).

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `POST`
                                    body   = `{"value":{}}` ).
    mo_mock->mt_req_header = VALUE #( ( n = `origin`
                                        v = `https://portal.corp` )
                                      ( n = `host`
                                        v = `internal.host:8000` )
                                      ( n = `x-forwarded-host`
                                        v = `portal.corp, internal.host:8000` ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).

  ENDMETHOD.

  METHOD test_fwd_host_padded.

    " a proxy that pads the entry: the blank in front of it is no part of
    " the authority, and left on it every POST of the installation was a 403
    DATA(lo_exit) = NEW ltcl_exit_stub( ).
    lo_exit->mv_trust_forwarded = abap_true.
    ltcl_exit_injector=>inject( lo_exit ).

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `POST`
                                    body   = `{"value":{}}` ).
    mo_mock->mt_req_header = VALUE #( ( n = `origin`
                                        v = `https://portal.corp` )
                                      ( n = `host`
                                        v = `internal.host:8000` )
                                      ( n = `x-forwarded-host`
                                        v = ` portal.corp , internal.host:8000` ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).

  ENDMETHOD.

  METHOD test_fwd_host_empty_entry.

    " `, internal.host:8000`: the first entry names no authority. Taken as
    " the host there was nothing to compare the Origin with - and nothing
    " to compare is an allowed request, whatever the Origin says
    DATA(lo_exit) = NEW ltcl_exit_stub( ).
    lo_exit->mv_trust_forwarded = abap_true.
    ltcl_exit_injector=>inject( lo_exit ).

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `POST`
                                    body   = `{"value":{}}` ).
    mo_mock->mt_req_header = VALUE #( ( n = `origin`
                                        v = `https://evil.example` )
                                      ( n = `host`
                                        v = `internal.host:8000` )
                                      ( n = `x-forwarded-host`
                                        v = ` , internal.host:8000` ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 403
                                        act = mo_mock->mv_status ).

    " the same header on a request of the host itself passes
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `POST`
                                    body   = `{"value":{}}` ).
    mo_mock->mt_req_header = VALUE #( ( n = `origin`
                                        v = `https://internal.host:8000` )
                                      ( n = `host`
                                        v = `internal.host:8000` )
                                      ( n = `x-forwarded-host`
                                        v = ` , internal.host:8000` ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).

  ENDMETHOD.

  METHOD test_devtools_hidden_refused.

    " an exit that hides the error details also keeps the developer tools
    " away: their bundle is refused, the page and the frontend are not
    DATA(lo_exit) = NEW ltcl_exit_stub( ).
    lo_exit->mv_hide_error_details = abap_true.
    ltcl_exit_injector=>inject( lo_exit ).

    DATA(ls_result) = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle` v = `devtools` ) ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 403
                                        act = ls_result-status_code ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_result-body CS |{ c_ns }/devtools/| ) ).

    ls_result = /z2ui5/cl_ui5_http_handler=>_main( VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle` ) ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_result-status_code ).

  ENDMETHOD.

  METHOD test_post_asks_exit_once.

    " One POST, one call into each of the exit's two methods. The POST
    " config is read by the CSRF gate, the monitor switch, the draft cleanup
    " of a first start and the error response - customer code that must not
    " run for each of them; the GET config is asked for its headers. And
    " per request: the next roundtrip asks again, so a switch the exit
    " flips takes effect there, in a stateful session too.
    "
    " Park any monitor a host or an earlier test installed BEFORE injecting
    " the stub exit: when no monitor is installed, get_monitor( ) asks the
    " user exit's POST config outside an open request context, which would
    " already count as a call on the stub before main( ) runs.
    DATA(li_monitor) = /z2ui5/cl_ui5_srv_monitor=>get_monitor( ).
    /z2ui5/cl_ui5_srv_monitor=>set_monitor( VALUE #( ) ).

    DATA(lo_exit) = NEW ltcl_exit_stub( ).
    lo_exit->mv_trust_forwarded = abap_true.
    ltcl_exit_injector=>inject( lo_exit ).

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `POST`
                                    body   = `{"value":{}}` ).
    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    " the CSRF gate asked; the monitor switch read its answer
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lo_exit->mv_calls_post ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lo_exit->mv_calls_get ).

    " the request is closed with its response: a reader behind it - a
    " caller that is not the HTTP handler - asks the exit itself
    DATA ls_config TYPE /z2ui5/if_ui5_exit=>ty_s_http_config_post.
    /z2ui5/cl_ui5_user_exit=>config_http_post( CHANGING cs_config = ls_config ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lo_exit->mv_calls_post ).

    " the next request: asked again, once
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `POST`
                                    body   = `{"value":{}}` ).
    mo_handler->main( ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lo_exit->mv_calls_post ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lo_exit->mv_calls_get ).

    " a request routed without a server object opens and closes itself -
    " no CSRF gate there, the monitor switch is the one that asks
    /z2ui5/cl_ui5_http_handler=>_main( VALUE #( method = `POST`
                                               body   = `{"value":{}}` ) ).
    DATA(lv_calls_main) = lo_exit->mv_calls_post.
    CLEAR ls_config.
    /z2ui5/cl_ui5_user_exit=>config_http_post( CHANGING cs_config = ls_config ).
    DATA(lv_calls_after) = lo_exit->mv_calls_post.

    /z2ui5/cl_ui5_srv_monitor=>set_monitor( li_monitor ).

    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = lv_calls_main ).
    cl_abap_unit_assert=>assert_equals( exp = 5
                                        act = lv_calls_after ).

  ENDMETHOD.

  METHOD test_fwd_host_opt_out.

    " hardened posture: an installation without a proxy stops trusting the
    " client-suppliable X-Forwarded-Host via the exit - the same request is
    " then compared against the transport-level Host and rejected
    DATA(lo_exit) = NEW ltcl_exit_stub( ).
    lo_exit->mv_trust_forwarded = abap_false.
    ltcl_exit_injector=>inject( lo_exit ).

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `POST`
                                    body   = `{"value":{}}` ).
    mo_mock->mt_req_header = VALUE #( ( n = `origin`
                                        v = `https://portal.corp` )
                                      ( n = `host`
                                        v = `internal.host:8000` )
                                      ( n = `x-forwarded-host`
                                        v = `portal.corp, internal.host:8000` ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 403
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_char_cp( act = mo_mock->mv_cdata
                                         exp = `*CSRF*` ).

  ENDMETHOD.

  METHOD test_etag_equal_length.

    " the tag carries the version constant, the build hash and the byte
    " count, and all three are EQUAL for two exit configs of the same length
    " - so the accumulators alone must separate two different keys of equal
    " length, or a changed config 304s the browser into keeping the old shell
    DATA(lv_tag_a) = /z2ui5/cl_ui5_http_get=>_get_etag( `<html>shell content A</html>` ).
    DATA(lv_tag_b) = /z2ui5/cl_ui5_http_get=>_get_etag( `<html>shell content B</html>` ).

    cl_abap_unit_assert=>assert_not_initial( lv_tag_a ).
    cl_abap_unit_assert=>assert_not_initial( lv_tag_b ).
    cl_abap_unit_assert=>assert_differs( exp = lv_tag_a
                                         act = lv_tag_b ).

    " and the same body twice is the same tag - a validator that drifts on
    " its own input would kill every 304
    cl_abap_unit_assert=>assert_equals(
        exp = lv_tag_a
        act = /z2ui5/cl_ui5_http_get=>_get_etag( `<html>shell content A</html>` ) ).

  ENDMETHOD.

  METHOD test_etag_position_mix.

    " same bytes, different order, equal length - a sum-style validator
    " cannot tell them apart, the position-weighted accumulator must
    DATA(lv_tag_a) = /z2ui5/cl_ui5_http_get=>_get_etag( `abcdefgh` ).
    DATA(lv_tag_b) = /z2ui5/cl_ui5_http_get=>_get_etag( `hgfedcba` ).

    cl_abap_unit_assert=>assert_not_initial( lv_tag_a ).
    cl_abap_unit_assert=>assert_differs( exp = lv_tag_a
                                         act = lv_tag_b ).

  ENDMETHOD.

  METHOD test_etag_follows_cache_key.

    " the tag is derived from the cache key and the build hash, not from
    " the assembled body: it changes with the config, comes back for the
    " same config, and names the embedded frontend's build
    DATA(ls_config_a) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config(
        theme = `sap_horizon`
        src   = `https://sdk.example/sap-ui-core.js` ).
    shell_for_config( ls_config_a ).
    DATA(lv_tag_a) = /z2ui5/cl_ui5_http_get=>sv_get_etag.

    cl_abap_unit_assert=>assert_not_initial( lv_tag_a ).
    cl_abap_unit_assert=>assert_char_cp( act = lv_tag_a
                                         exp = |*-{ /z2ui5/cl_ui5f_preload=>build_hash }-*| ).

    DATA(ls_config_b) = ls_config_a.
    ls_config_b-theme = `sap_fiori_3`.
    shell_for_config( ls_config_b ).
    cl_abap_unit_assert=>assert_differs( exp = lv_tag_a
                                         act = /z2ui5/cl_ui5_http_get=>sv_get_etag ).

    shell_for_config( ls_config_a ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tag_a
                                        act = /z2ui5/cl_ui5_http_get=>sv_get_etag ).

  ENDMETHOD.

  METHOD test_etag_after_304_of_other.

    " A 304 RETURNS before the body cache is written, so it leaves
    " sv_get_cache_key naming the config of the last BUILT page while
    " sv_get_etag names the config that was just revalidated. Reusing the
    " tag off the BODY key therefore shipped the wrong validator with the
    " right page - and a browser that stores a page under another page's
    " tag is 304'd into keeping it once that other config is current, which
    " is the stale shell the tag exists to prevent.
    DATA(ls_config_a) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config(
        theme = `sap_horizon`
        src   = `https://sdk.example/sap-ui-core.js` ).
    DATA(ls_config_b) = ls_config_a.
    ls_config_b-theme = `sap_fiori_3`.

    shell_for_config( ls_config_a ).
    DATA(lv_tag_a) = /z2ui5/cl_ui5_http_get=>sv_get_etag.
    DATA(lv_body_b) = shell_for_config( ls_config_b ).
    DATA(lv_tag_b) = /z2ui5/cl_ui5_http_get=>sv_get_etag.
    cl_abap_unit_assert=>assert_differs( exp = lv_tag_a
                                         act = lv_tag_b ).

    " a conditional GET of config A that matches - answered 304, and the
    " body cache still holds B
    /z2ui5/cl_ui5_http_get=>sv_if_none_match       = lv_tag_a.
    /z2ui5/cl_ui5_http_get=>ss_config_http_get     = ls_config_a.
    /z2ui5/cl_ui5_http_get=>sv_config_http_get_set = abap_true.
    DATA(ls_res_304) = /z2ui5/cl_ui5_http_handler=>_http_get( ).
    cl_abap_unit_assert=>assert_equals( exp = 304
                                        act = ls_res_304-status_code ).

    " ...and now config B again, unconditional: the cached body comes back
    " and it has to carry B's tag, not the one the 304 left behind
    DATA(ls_res_b) = VALUE /z2ui5/cl_ui5_http_handler=>ty_s_http_res( ).
    /z2ui5/cl_ui5_http_get=>ss_config_http_get     = ls_config_b.
    /z2ui5/cl_ui5_http_get=>sv_config_http_get_set = abap_true.
    ls_res_b = /z2ui5/cl_ui5_http_handler=>_http_get( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_res_b-status_code ).
    cl_abap_unit_assert=>assert_equals( exp = lv_body_b
                                        act = ls_res_b-body ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tag_b
                                        act = /z2ui5/cl_ui5_http_get=>sv_get_etag ).

  ENDMETHOD.

  METHOD test_get_304_skips_build.

    " the browser still holds the current shell: _http_get answers the
    " conditional GET BEFORE the page is assembled - a bodyless 304, and
    " the body cache stays empty because nothing was built. The validator
    " is a function of the config, the version and the build hash, so a
    " fresh work process (no cached body, the cache cleared below) computes
    " the same tag the previous one sent
    DATA(ls_config) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config(
        theme = `sap_horizon`
        src   = `https://sdk.example/sap-ui-core.js` ).
    shell_for_config( ls_config ).
    DATA(lv_tag) = /z2ui5/cl_ui5_http_get=>sv_get_etag.
    cl_abap_unit_assert=>assert_not_initial( lv_tag ).

    caches_clear( ).
    /z2ui5/cl_ui5_http_get=>sv_if_none_match       = lv_tag.
    /z2ui5/cl_ui5_http_get=>ss_config_http_get     = ls_config.
    /z2ui5/cl_ui5_http_get=>sv_config_http_get_set = abap_true.

    DATA(ls_res) = /z2ui5/cl_ui5_http_handler=>_http_get( ).

    cl_abap_unit_assert=>assert_equals( exp = 304
                                        act = ls_res-status_code ).
    cl_abap_unit_assert=>assert_equals( exp = `Not Modified`
                                        act = ls_res-status_reason ).
    cl_abap_unit_assert=>assert_initial( ls_res-body ).
    " the proof that the build was skipped, not thrown away
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>sv_get_cache_body ).
    " the tag set_response sends with the 304 is the one that matched
    cl_abap_unit_assert=>assert_equals( exp = lv_tag
                                        act = /z2ui5/cl_ui5_http_get=>sv_get_etag ).
    " consumed: a later direct _main( ) call meets no validator of this
    " request
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>sv_if_none_match ).

  ENDMETHOD.

  METHOD test_get_stale_tag_builds.

    " a validator of another shell: the full page is built and travels,
    " and the body cache is filled by it
    DATA(ls_config) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config(
        theme = `sap_horizon`
        src   = `https://sdk.example/sap-ui-core.js` ).
    /z2ui5/cl_ui5_http_get=>sv_if_none_match       = `"1.0-stale-tag"`.
    /z2ui5/cl_ui5_http_get=>ss_config_http_get     = ls_config.
    /z2ui5/cl_ui5_http_get=>sv_config_http_get_set = abap_true.

    DATA(ls_res) = /z2ui5/cl_ui5_http_handler=>_http_get( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_res-status_code ).
    cl_abap_unit_assert=>assert_not_initial( ls_res-body ).
    cl_abap_unit_assert=>assert_not_initial( /z2ui5/cl_ui5_http_get=>sv_get_cache_body ).
    cl_abap_unit_assert=>assert_not_initial( /z2ui5/cl_ui5_http_get=>sv_get_etag ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>sv_if_none_match ).

  ENDMETHOD.

  METHOD test_get_304_end_to_end.

    " the two requests of a reload as the stack sees them: the first GET
    " answers 200 with a tag, the second - in a NEW work process, so the
    " caches are cleared in between - carries that tag back and gets the
    " bodyless 304 with the tag and the revalidation policy, without the
    " shell ever having been assembled
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `GET` ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_not_initial( mo_mock->mv_cdata ).
    DATA(lv_tag) = header_value( `etag` ).
    cl_abap_unit_assert=>assert_not_initial( lv_tag ).

    caches_clear( ).
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `GET` ).
    INSERT VALUE #( n = `if-none-match`
                    v = lv_tag ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 304
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_initial( mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tag
                                        act = header_value( `etag` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `private, no-cache`
                                        act = header_value( `cache-control` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>sv_get_cache_body ).

  ENDMETHOD.

  METHOD test_exit_get_raises_answers.

    " a customer exit whose set_config_http_get raises: the GET is a 500
    " WITH a status and a body. A second raise out of set_response( ) - after
    " the outer catch has produced the 500 - would leave the ICF stack to dump
    " with neither.
    DATA(lo_exit) = NEW ltcl_exit_stub( ).
    lo_exit->mv_raise_get = abap_true.
    ltcl_exit_injector=>inject( lo_exit ).

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `GET` ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 500
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_not_initial( mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = `text/plain; charset=UTF-8`
                                        act = header_value( `content-type` ) ).
    " the exit's headers are lost with it - nosniff, which the text/plain
    " body relies on, is the handler's own and stays
    cl_abap_unit_assert=>assert_equals( exp = `nosniff`
                                        act = header_value( `x-content-type-options` ) ).

  ENDMETHOD.

  METHOD test_csp_hash_default.

    " the default policy: the hash lands in script-src and nowhere else -
    " default-src and style-src cover UI5's inline styles, and a hash there
    " would switch 'unsafe-inline' off for them
    DATA lt_directive TYPE string_table.
    DATA lv_checked TYPE i.
    DATA(ls_config) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config( ).
    DATA(lo_user_exit) = /z2ui5/cl_ui5_user_exit=>get_instance( ).
    lo_user_exit->set_config_http_get( CHANGING cs_config = ls_config ).
    DATA(lv_source) = |'{ /z2ui5/cl_ui5f_preload=>script_hash }'|.

    DATA(lv_policy) = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash( ls_config-content_security_policy ).

    SPLIT lv_policy AT `;` INTO TABLE lt_directive.
    LOOP AT lt_directive INTO DATA(lv_directive).
      IF lv_directive CS `script-src`.
        cl_abap_unit_assert=>assert_true( xsdbool( lv_directive CS lv_source ) ).
        lv_checked = lv_checked + 1.
      ELSE.
        cl_abap_unit_assert=>assert_false( xsdbool( lv_directive CS lv_source ) ).
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lv_checked ).
    " the tag around the policy is untouched
    cl_abap_unit_assert=>assert_true( xsdbool( lv_policy CP `<meta http-equiv="Content-Security-Policy" content="*"/>` ) ).

  ENDMETHOD.

  METHOD test_csp_hash_unsafe_inline.

    DATA(lv_source) = |'{ /z2ui5/cl_ui5f_preload=>script_hash }'|.

    " a script-src that says 'unsafe-inline' is the exit's decision that
    " inline script runs - a hash next to it would take that back
    DATA(lv_policy) = `default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self'`.
    cl_abap_unit_assert=>assert_equals( exp = lv_policy
                                        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash( lv_policy ) ).

    " ...unless a hash or a nonce already switched it off: then the shell's
    " script needs its own hash like anywhere else
    lv_policy = `script-src 'self' 'unsafe-inline' 'nonce-abc'`.
    cl_abap_unit_assert=>assert_equals(
        exp = |script-src 'self' 'unsafe-inline' 'nonce-abc' { lv_source }|
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash( lv_policy ) ).

  ENDMETHOD.

  METHOD test_csp_hash_directives.

    DATA(lv_source) = |'{ /z2ui5/cl_ui5f_preload=>script_hash }'|.

    " script-src-elem governs <script> elements too and gets the hash;
    " script-src-attr governs handler attributes, which no hash allows
    cl_abap_unit_assert=>assert_equals(
        exp = |script-src-attr 'none'; script-src-elem 'self' { lv_source }; script-src 'self' { lv_source }|
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash(
                  `script-src-attr 'none'; script-src-elem 'self'; script-src 'self'` ) ).

    " the name has to stand alone - a host or another directive that only
    " contains it is no script-src
    cl_abap_unit_assert=>assert_equals(
        exp = `img-src my-script-src.example; x-script-src 'self'`
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash(
                  `img-src my-script-src.example; x-script-src 'self'` ) ).

    " ... nor a path or a host that starts with it
    cl_abap_unit_assert=>assert_equals(
        exp = `report-uri /csp/script-src; connect-src script-src.example.com`
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash(
                  `report-uri /csp/script-src; connect-src script-src.example.com` ) ).

    " two policies in one header, separated by a comma: each script-src
    " gets the hash in its own policy
    cl_abap_unit_assert=>assert_equals(
        exp = |script-src 'self' { lv_source }, script-src 'self' https://cdn.x { lv_source }|
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash(
                  `script-src 'self', script-src 'self' https://cdn.x` ) ).

    " no script-src at all: default-src decides and is left alone (it
    " covers styles as well)
    cl_abap_unit_assert=>assert_equals(
        exp = `default-src 'self' 'unsafe-inline'`
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash( `default-src 'self' 'unsafe-inline'` ) ).

    " the names are case-insensitive, and nothing else changes case
    cl_abap_unit_assert=>assert_equals(
        exp = |Script-Src 'self' Host.Example { lv_source }|
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash( `Script-Src 'self' Host.Example` ) ).

    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>_csp_add_script_hash( `` ) ).

  ENDMETHOD.

  METHOD test_csp_hash_header_value.

    DATA(lv_source) = |'{ /z2ui5/cl_ui5f_preload=>script_hash }'|.

    " a header value ends without a quote or a semicolon
    cl_abap_unit_assert=>assert_equals(
        exp = |default-src 'self'; script-src 'self' { lv_source }|
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash( `default-src 'self'; script-src 'self'` ) ).

    " in a meta tag the content attribute's quote ends the last directive
    cl_abap_unit_assert=>assert_equals(
        exp = |<meta http-equiv="Content-Security-Policy" content="script-src 'self' { lv_source }"/>|
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash(
                  `<meta http-equiv="Content-Security-Policy" content="script-src 'self'"/>` ) ).

  ENDMETHOD.

  METHOD test_csp_hash_per_directive.

    " the hash the exit listed in script-src does not count for
    " script-src-elem: the browser reads the -elem directive for <script>
    " elements when it is there, so it needs the hash of its own
    DATA(lv_source) = |'{ /z2ui5/cl_ui5f_preload=>script_hash }'|.
    cl_abap_unit_assert=>assert_equals(
        exp = |script-src 'self' { lv_source }; script-src-elem 'self' { lv_source }|
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash(
                  |script-src 'self' { lv_source }; script-src-elem 'self'| ) ).

    " ... and the mirror case
    cl_abap_unit_assert=>assert_equals(
        exp = |script-src-elem 'self' { lv_source }; script-src 'self' { lv_source }|
        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash(
                  |script-src-elem 'self' { lv_source }; script-src 'self'| ) ).

  ENDMETHOD.

  METHOD test_csp_hash_once.

    " an exit that listed the hash itself gets no second copy
    DATA(lv_policy) = |script-src 'self' '{ /z2ui5/cl_ui5f_preload=>script_hash }'|.
    cl_abap_unit_assert=>assert_equals( exp = lv_policy
                                        act = /z2ui5/cl_ui5_http_get=>_csp_add_script_hash( lv_policy ) ).

  ENDMETHOD.

  METHOD test_csp_hash_security_hdr.

    " a policy the exit sends as a response header needs the hash as much as
    " the meta tag - the enforcing header and the report-only one alike
    DATA(lv_source) = |'{ /z2ui5/cl_ui5f_preload=>script_hash }'|.
    handler_create( ).
    mo_handler->ms_req-method = `GET`.
    mo_handler->ms_res = VALUE #( body          = `<html></html>`
                                  status_code   = 200
                                  status_reason = `OK` ).
    /z2ui5/cl_ui5_http_get=>ss_config_http_get = VALUE #(
        t_security_header = VALUE #(
            ( n = `Content-Security-Policy`             v = `script-src 'self'` )
            ( n = `Content-Security-Policy-Report-Only` v = `script-src 'none'` )
            ( n = `X-Frame-Options`                     v = `SAMEORIGIN` ) ) ).
    /z2ui5/cl_ui5_http_get=>sv_config_http_get_set = abap_true.

    mo_handler->set_response( ).

    cl_abap_unit_assert=>assert_equals( exp = |script-src 'self' { lv_source }|
                                        act = header_value( `content-security-policy` ) ).
    cl_abap_unit_assert=>assert_equals( exp = |script-src 'none' { lv_source }|
                                        act = header_value( `content-security-policy-report-only` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `SAMEORIGIN`
                                        act = header_value( `x-frame-options` ) ).

  ENDMETHOD.

  METHOD test_shell_script_is_preload.

    " the page's one inline script is exactly the generated text its hash was
    " taken over - one character between the tags and the browser refuses it
    DATA(lv_body) = shell_for_config( VALUE #(
        theme                   = `sap_horizon`
        src                     = `https://sdk.example/sap-ui-core.js`
        content_security_policy = `<meta http-equiv="Content-Security-Policy" content="script-src 'self'"/>` ) ).

    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = lv_body
                       sub = |<script>{ /z2ui5/cl_ui5f_preload=>get( ) }</script>| ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = lv_body
                       sub = |script-src 'self' '{ /z2ui5/cl_ui5f_preload=>script_hash }'"| ) >= 0 ) ).
    " and it is the only inline script: the other tag is the bootstrap,
    " which loads UI5 by src (the preload itself is taken out first - an
    " embedded .js file may well spell <script in a string)
    DATA(lv_rest) = replace( val  = lv_body
                             sub  = /z2ui5/cl_ui5f_preload=>get( )
                             with = `` ).
    SPLIT lv_rest AT `<script` INTO TABLE DATA(lt_part).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lt_part ) ).

  ENDMETHOD.

  METHOD test_style_exit_element.

    " the exit's styles_css is a <style> element of its own - outside the
    " hashed script, so the hash stays fixed - and a < in it cannot end the
    " element: it becomes the CSS escape \3c
    DATA(lv_body) = shell_for_config( VALUE #(
        theme      = `sap_horizon`
        src        = `https://sdk.example/sap-ui-core.js`
        styles_css = `.a::after { content: '</style><script>x()</script>'; }` ) ).

    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = lv_body
                       sub = `<style>.a::after { content: '\3c /style>\3c script>x()\3c /script>'; }</style>` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( find( val = lv_body
                                                      sub = `x()</script>` ) >= 0 ) ).

    " no styles_css, no element: the page's own <style> is the only one
    lv_body = shell_for_config( VALUE #( theme = `sap_horizon`
                                         src   = `https://sdk.example/sap-ui-core.js` ) ).
    SPLIT lv_body AT `<style>` INTO TABLE DATA(lt_part).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_part ) ).

  ENDMETHOD.

  METHOD test_preconnect_cdn.

    " an absolute src: the two hints, in the head, in front of the title -
    " and outside the inline script, whose text (and so its CSP hash) is
    " the generated preload alone
    DATA(lv_body) = shell_for_config( VALUE #(
        theme = `sap_horizon`
        src   = `https://sdk.example/resources/sap-ui-core.js` ) ).

    DATA(lv_hints) = |<link rel="preconnect" href="https://sdk.example">\n| &&
                     |<link rel="preconnect" href="https://sdk.example" crossorigin>\n| &&
                     |<title>abap2UI5</title>|.
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_body
                                                     sub = lv_hints ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_body
                                                     sub = lv_hints ) < find( val = lv_body
                                                                              sub = `<script>` ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_body
                                                     sub = |<script>{ /z2ui5/cl_ui5f_preload=>get( ) }</script>| ) >= 0 ) ).

    " an origin out of the exit is attribute-escaped like the src itself
    lv_body = shell_for_config( VALUE #( theme = `sap_horizon`
                                         src   = `https://a"b.example/x.js` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_body
                                                     sub = `href="https://a&quot;b.example"` ) >= 0 ) ).

  ENDMETHOD.

  METHOD test_preconnect_relative.

    " a UI5 served by the system itself: no hint at all
    DATA(lv_body) = shell_for_config( VALUE #(
        theme = `sap_horizon`
        src   = `/sap/public/bc/ui5_ui5/1/resources/sap-ui-core.js` ) ).

    cl_abap_unit_assert=>assert_false( xsdbool( find( val = lv_body
                                                      sub = `rel="preconnect"` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_body
                                                     sub = |<meta http-equiv="X-UA-Compatible" content="IE=edge">\n<title>abap2UI5</title>| ) >= 0 ) ).

  ENDMETHOD.

  METHOD test_bundle_preload_hint.

    " the page of a request under a plain path announces the bundle: one
    " <link>, in the head behind the preconnects and in front of the
    " scripts, with the relative URL the control builds - the parameter and
    " the build hash the page hands its component - and without a
    " crossorigin attribute, because the control's script element has none
    DATA(ls_config) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config(
        theme                   = `sap_horizon`
        src                     = `https://sdk.example/resources/sap-ui-core.js`
        content_security_policy = `<meta http-equiv="Content-Security-Policy" content="script-src 'self'"/>` ).
    DATA(lv_body) = page_for_path( is_config = ls_config
                                   iv_path   = `/sap/bc/z2ui5` ).

    DATA(lv_hint) = |<link rel="preload" as="script" href="?z2ui5-bundle={ /z2ui5/cl_ui5f_preload=>build_hash }">\n|.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = occurrences( val = lv_body
                                                           sub = lv_hint ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = occurrences( val = lv_body
                                                           sub = `rel="preload"` ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = lv_body
                       sub = |<link rel="preconnect" href="https://sdk.example" crossorigin>\n{ lv_hint }<title>| ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_body
                                                     sub = lv_hint ) < find( val = lv_body
                                                                             sub = `<script>` ) ) ).

    " the hash in the hint is the version the component asks the bundle by
    " (componentData.bundle), and the URL it names is the one the node
    " answers as immutable
    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = lv_body
                       sub = |"bundle" : "{ /z2ui5/cl_ui5f_preload=>build_hash }"| ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_http_get=>_is_bundle_versioned(
        VALUE #( ( n = `z2ui5-bundle`
                   v = /z2ui5/cl_ui5f_preload=>build_hash ) ) ) ).
    " lower-case hex: nothing encodeURIComponent( ) or an attribute escape
    " would change, so the two URLs cannot differ by an encoding
    cl_abap_unit_assert=>assert_true( xsdbool( /z2ui5/cl_ui5f_preload=>build_hash CO `0123456789abcdef` ) ).

    " the hint is a <link>: the inline script is still the generated text
    " its hash was taken over, and still the only inline script
    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = lv_body
                       sub = |<script>{ /z2ui5/cl_ui5f_preload=>get( ) }</script>| ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = lv_body
                       sub = |script-src 'self' '{ /z2ui5/cl_ui5f_preload=>script_hash }'"| ) >= 0 ) ).
    DATA(lv_rest) = replace( val  = lv_body
                             sub  = /z2ui5/cl_ui5f_preload=>get( )
                             with = `` ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = occurrences( val = lv_rest
                                                           sub = `<script` ) ).

  ENDMETHOD.

  METHOD test_bundle_preload_paths.

    " The hint is the URL the control builds, or it is not there. The
    " control asks under the page's path WITHOUT its trailing slashes, a
    " relative reference keeps them - so a path that ends in one gets no
    " hint, nor does one the control refuses (//host) or one nobody knows
    DATA(lv_hint) = |<link rel="preload" as="script" href="?z2ui5-bundle={ /z2ui5/cl_ui5f_preload=>build_hash }">\n|.

    cl_abap_unit_assert=>assert_equals( exp = lv_hint
                                        act = /z2ui5/cl_ui5_http_get=>_bundle_preload( `/sap/bc/z2ui5` ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_hint
                                        act = /z2ui5/cl_ui5_http_get=>_bundle_preload( `/sap/bc/z2ui5/sub` ) ).
    " the root: the one trailing slash the control keeps
    cl_abap_unit_assert=>assert_equals( exp = lv_hint
                                        act = /z2ui5/cl_ui5_http_get=>_bundle_preload( `/` ) ).

    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>_bundle_preload( `/sap/bc/z2ui5/` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>_bundle_preload( `/sap/bc/z2ui5//` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>_bundle_preload( `//sap/bc/z2ui5` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>_bundle_preload( `//` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>_bundle_preload( `` ) ).

  ENDMETHOD.

  METHOD test_bundle_preload_routed.

    " _main( ) hands the path of the request it routes to the page: the
    " hint is there for /sap/bc/z2ui5 and not for /sap/bc/z2ui5/ ...
    DATA(ls_res) = /z2ui5/cl_ui5_http_handler=>_main( VALUE #( method = `GET`
                                                              path   = `/sap/bc/z2ui5` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_res-status_code ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = occurrences( val = ls_res-body
                                                           sub = `rel="preload"` ) ).

    caches_clear( ).
    ls_res = /z2ui5/cl_ui5_http_handler=>_main( VALUE #( method = `GET`
                                                        path   = `/sap/bc/z2ui5/` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_res-status_code ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = occurrences( val = ls_res-body
                                                           sub = `rel="preload"` ) ).

    " ... and a page built without a request - a direct _http_get( ) - has
    " no path to decide by, so it goes out without the hint
    caches_clear( ).
    ls_res = /z2ui5/cl_ui5_http_handler=>_http_get( ).
    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = ls_res-status_code ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = occurrences( val = ls_res-body
                                                           sub = `rel="preload"` ) ).

  ENDMETHOD.

  METHOD test_bundle_preload_in_key.

    " the page with the hint and the page without it are two bodies: the
    " cache key tells them apart, and so does the ETag taken over it - a
    " page cached for /node/ must not be handed to /node, nor a browser be
    " 304'd into keeping the other one
    DATA(ls_config) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config(
        theme = `sap_horizon`
        src   = `https://sdk.example/resources/sap-ui-core.js` ).

    DATA(lv_body_hint) = page_for_path( is_config = ls_config
                                        iv_path   = `/sap/bc/z2ui5` ).
    DATA(lv_key_hint)  = /z2ui5/cl_ui5_http_get=>sv_get_cache_key.
    DATA(lv_etag_hint) = /z2ui5/cl_ui5_http_get=>sv_get_etag.

    DATA(lv_body_none) = page_for_path( is_config = ls_config
                                        iv_path   = `/sap/bc/z2ui5/` ).

    cl_abap_unit_assert=>assert_differs( exp = lv_body_hint
                                         act = lv_body_none ).
    cl_abap_unit_assert=>assert_differs( exp = lv_key_hint
                                         act = /z2ui5/cl_ui5_http_get=>sv_get_cache_key ).
    cl_abap_unit_assert=>assert_not_initial( lv_etag_hint ).
    cl_abap_unit_assert=>assert_differs( exp = lv_etag_hint
                                         act = /z2ui5/cl_ui5_http_get=>sv_get_etag ).

  ENDMETHOD.

  METHOD test_bootstrap_libs_default.

    " sap.m is named on the bootstrap tag - once, between the tag's own
    " attributes and its src, whatever the path
    DATA(ls_config) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config(
        theme = `sap_horizon`
        src   = `https://sdk.example/resources/sap-ui-core.js` ).
    DATA(lv_body) = shell_for_config( ls_config ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = occurrences( val = lv_body
                                                           sub = `data-sap-ui-libs` ) ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = lv_body
                       sub = |data-sap-ui-bindingSyntax="complex" data-sap-ui-libs="sap.m"\ndata-sap-ui-theme="sap_horizon"| ) >= 0 ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_body
                                                     sub = `data-sap-ui-libs="sap.m"` ) > find( val = lv_body
                                                                                               sub  = `<script id="sap-ui-bootstrap"` ) ) ).

    " other attributes of the exit do not take it away
    ls_config-t_add_config = VALUE #( ( n = `data-sap-ui-language`
                                        v = `EN` )
                                      ( n = `data-sap-ui-config`
                                        v = `noConflict:true` ) ).
    lv_body = shell_for_config( ls_config ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = occurrences( val = lv_body
                                                           sub = `data-sap-ui-libs="sap.m"` ) ).

  ENDMETHOD.

  METHOD test_bootstrap_libs_exit.

    " an exit that names the libraries itself keeps the last word: HTML
    " takes the first of two attributes with one name, and the exit's rows
    " stand behind the tag's own - so the tag's own is not written, and the
    " exit's value goes out exactly as the exit wrote it
    DATA(ls_config) = VALUE /z2ui5/if_ui5_exit=>ty_s_http_config(
        theme        = `sap_horizon`
        src          = `https://sdk.example/resources/sap-ui-core.js`
        t_add_config = VALUE #( ( n = `data-sap-ui-libs`
                                  v = `sap.ui.table,sap.ui.layout` ) ) ).
    DATA(lv_body) = shell_for_config( ls_config ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = occurrences( val = lv_body
                                                           sub = `data-sap-ui-libs` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_body
                                                     sub = ` data-sap-ui-libs='sap.ui.table,sap.ui.layout'` ) >= 0 ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = occurrences( val = lv_body
                                                           sub = `data-sap-ui-libs="sap.m"` ) ).

    " attribute names are case-insensitive
    ls_config-t_add_config = VALUE #( ( n = `data-sap-ui-Libs`
                                        v = `sap.f` ) ).
    lv_body = shell_for_config( ls_config ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = occurrences( val = lv_body
                                                           sub = `data-sap-ui-libs="sap.m"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_body
                                                     sub = ` data-sap-ui-Libs='sap.f'` ) >= 0 ) ).

    " ... and so does one that names them in data-sap-ui-config, whose libs
    " entry a data-sap-ui-libs attribute would override
    ls_config-t_add_config = VALUE #( ( n = `data-sap-ui-config`
                                        v = `libs:'sap.ui.table'` ) ).
    lv_body = shell_for_config( ls_config ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = occurrences( val = lv_body
                                                           sub = `data-sap-ui-libs` ) ).

  ENDMETHOD.

  METHOD test_bundle_response.

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    path     = `/sap/bc/z2ui5`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` ) ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_true(
        xsdbool( find( val = mo_mock->mv_cdata
                       sub = `(function () {` ) = 0 ) ).
    " the path the stack reported (get_req_info, ~path) is the one the
    " module tells the embedding page
    cl_abap_unit_assert=>assert_true(
        xsdbool( mo_mock->mv_cdata CS `nodePath:"/sap/bc/z2ui5",` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `application/javascript; charset=UTF-8`
                                        act = header_value( `content-type` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `nosniff`
                                        act = header_value( `x-content-type-options` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `private, no-cache`
                                        act = header_value( `cache-control` ) ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5_http_get=>_get_etag( `z2ui5-bundle` )
                                        act = header_value( `etag` ) ).
    " the page's tag and cache are not the bundle's business
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>sv_get_etag ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>sv_get_cache_body ).

  ENDMETHOD.

  METHOD test_bundle_versioned.

    " asked for by its version, the bundle may be kept without asking again
    handler_create( ).
    mo_mock->ms_req_info = VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle` v = /z2ui5/cl_ui5f_preload=>build_hash ) ) ).
    mo_handler->main( ).
    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_mock->mv_cdata CS |sap.ui.define("{ c_ns }/embed"| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `private, max-age=31536000, immutable`
                                        act = header_value( `cache-control` ) ).

    " any other value is the bundle too, revalidated as without one
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    path     = `/sap/bc/z2ui5`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` v = `0000000000000000` ) ) ).
    mo_handler->main( ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_mock->mv_cdata CS |sap.ui.define("{ c_ns }/embed"| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `private, no-cache`
                                        act = header_value( `cache-control` ) ).

  ENDMETHOD.

  METHOD test_bundle_two_kinds.

    " the parameter more than once: ONE bundle is served, and the tag and
    " the cache rule are that bundle's - not the custom controls' tag, and
    " not the year a versioned bundle may be kept, on the devtools' body
    handler_create( ).
    mo_mock->ms_req_info = VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle` v = `cc` )
                            ( n = `z2ui5-bundle` v = `devtools` )
                            ( n = `z2ui5-bundle` v = /z2ui5/cl_ui5f_preload=>build_hash )
                            ( n = `z2ui5-version` v = /z2ui5/cl_ui5f_preload=>cc_hash ) ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5f_preload=>get_devtools( )
                                        act = mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5_http_get=>_bundle_etag( abap_true )
                                        act = header_value( `etag` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `private, no-cache`
                                        act = header_value( `cache-control` ) ).

  ENDMETHOD.

  METHOD test_devtools_response.

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    path     = `/sap/bc/z2ui5`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` v = `devtools` ) ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5f_preload=>get_devtools( )
                                        act = mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = `application/javascript; charset=UTF-8`
                                        act = header_value( `content-type` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `nosniff`
                                        act = header_value( `x-content-type-options` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `private, no-cache`
                                        act = header_value( `cache-control` ) ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5_http_get=>_bundle_etag( abap_true )
                                        act = header_value( `etag` ) ).
    cl_abap_unit_assert=>assert_differs( exp = /z2ui5/cl_ui5_http_get=>_bundle_etag( abap_false )
                                         act = header_value( `etag` ) ).
    " the page's tag and cache are not the bundle's business
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>sv_get_etag ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>sv_get_cache_body ).

  ENDMETHOD.

  METHOD test_devtools_304.

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` v = `devtools` ) ) ).
    mo_handler->main( ).
    DATA(lv_tag) = header_value( `etag` ).
    cl_abap_unit_assert=>assert_not_initial( lv_tag ).

    " the reload, in a new work process: the tag comes back, the script not
    caches_clear( ).
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` v = `devtools` ) ) ).
    INSERT VALUE #( n = `if-none-match`
                    v = lv_tag ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 304
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_initial( mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tag
                                        act = header_value( `etag` ) ).

    " the frontend bundle's tag is another one - it does not 304 the devtools
    caches_clear( ).
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` v = `devtools` ) ) ).
    INSERT VALUE #( n = `if-none-match`
                    v = /z2ui5/cl_ui5_http_get=>_bundle_etag( abap_false ) ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).

  ENDMETHOD.

  METHOD test_cc_response.

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    path     = `/sap/bc/z2ui5`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` v = `cc` ) ) ).

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5f_preload=>get_cc( )
                                        act = mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = `application/javascript; charset=UTF-8`
                                        act = header_value( `content-type` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `nosniff`
                                        act = header_value( `x-content-type-options` ) ).
    " without its version it is revalidated, under a tag that is neither
    " the frontend bundle's nor the devtools bundle's
    cl_abap_unit_assert=>assert_equals( exp = `private, no-cache`
                                        act = header_value( `cache-control` ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = /z2ui5/cl_ui5_http_get=>_bundle_etag( iv_devtools = abap_false
                                                       iv_cc   = abap_true )
        act = header_value( `etag` ) ).
    cl_abap_unit_assert=>assert_differs( exp = /z2ui5/cl_ui5_http_get=>_bundle_etag( abap_false )
                                         act = header_value( `etag` ) ).
    cl_abap_unit_assert=>assert_differs( exp = /z2ui5/cl_ui5_http_get=>_bundle_etag( abap_true )
                                         act = header_value( `etag` ) ).
    " the page's tag and cache are not the bundle's business
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>sv_get_etag ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_http_get=>sv_get_cache_body ).

  ENDMETHOD.

  METHOD test_cc_versioned.

    " asked for by its version - what the frontend bundle does - the
    " controls may be kept without asking again
    handler_create( ).
    mo_mock->ms_req_info = VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle`  v = `cc` )
                            ( n = `z2ui5-version` v = /z2ui5/cl_ui5f_preload=>cc_hash ) ) ).
    mo_handler->main( ).
    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5f_preload=>get_cc( )
                                        act = mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = `private, max-age=31536000, immutable`
                                        act = header_value( `cache-control` ) ).
    cl_abap_unit_assert=>assert_not_initial( header_value( `etag` ) ).

    " another version is a page from before a redeployment: the controls of
    " today, and not to be kept under a URL that does not name them
    handler_create( ).
    mo_mock->ms_req_info = VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle`  v = `cc` )
                            ( n = `z2ui5-version` v = `0000000000000000` ) ) ).
    mo_handler->main( ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5f_preload=>get_cc( )
                                        act = mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = `private, no-cache`
                                        act = header_value( `cache-control` ) ).

    " the frontend bundle's own version in that parameter keeps nothing
    " either, and the build hash as the bundle's value still does
    handler_create( ).
    mo_mock->ms_req_info = VALUE #(
        method   = `GET`
        path     = `/sap/bc/z2ui5`
        t_params = VALUE #( ( n = `z2ui5-bundle`  v = `cc` )
                            ( n = `z2ui5-version` v = /z2ui5/cl_ui5f_preload=>build_hash ) ) ).
    mo_handler->main( ).
    cl_abap_unit_assert=>assert_equals( exp = `private, no-cache`
                                        act = header_value( `cache-control` ) ).

  ENDMETHOD.

  METHOD test_cc_304.

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` v = `cc` ) ) ).
    mo_handler->main( ).
    DATA(lv_tag) = header_value( `etag` ).
    cl_abap_unit_assert=>assert_not_initial( lv_tag ).

    " the reload, in a new work process: the tag comes back, the script not
    caches_clear( ).
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` v = `cc` ) ) ).
    INSERT VALUE #( n = `if-none-match`
                    v = lv_tag ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 304
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_initial( mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tag
                                        act = header_value( `etag` ) ).

    " the devtools bundle's tag is another one - it does not 304 the controls
    caches_clear( ).
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` v = `cc` ) ) ).
    INSERT VALUE #( n = `if-none-match`
                    v = /z2ui5/cl_ui5_http_get=>_bundle_etag( abap_true ) ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).

  ENDMETHOD.

  METHOD test_bundle_304.

    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` ) ) ).
    mo_handler->main( ).
    DATA(lv_tag) = header_value( `etag` ).
    cl_abap_unit_assert=>assert_not_initial( lv_tag ).

    " the reload, in a new work process: the tag comes back, the script not
    caches_clear( ).
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method   = `GET`
                                    t_params = VALUE #( ( n = `z2ui5-bundle` ) ) ).
    INSERT VALUE #( n = `if-none-match`
                    v = lv_tag ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 304
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_initial( mo_mock->mv_cdata ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tag
                                        act = header_value( `etag` ) ).

    " the page's tag is another one - it does not 304 the page
    caches_clear( ).
    handler_create( ).
    mo_mock->ms_req_info = VALUE #( method = `GET` ).
    INSERT VALUE #( n = `if-none-match`
                    v = lv_tag ) INTO TABLE mo_mock->mt_req_header.

    mo_handler->main( ).

    cl_abap_unit_assert=>assert_equals( exp = 200
                                        act = mo_mock->mv_status ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_mock->mv_cdata CS `<!DOCTYPE html>` ) ).

  ENDMETHOD.

  METHOD test_factory_onprem.

    " an ICF server object: the layer-0 wrapper is built around it and its
    " RESPONSE is kept at hand for the compression switch set_response( )
    " flips - a server without one simply has nothing to flip
    DATA(lo_server) = NEW ltcl_server_shape( ).
    lo_server->response = NEW ltcl_server_shape( ).

    DATA(lo_handler) = /z2ui5/cl_ui5_http_handler=>factory( lo_server ).

    cl_abap_unit_assert=>assert_bound( lo_handler->mo_server ).
    cl_abap_unit_assert=>assert_bound( lo_handler->mo_server->mo_server_onprem ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_handler->mo_response_onprem = lo_server->response ) ).

  ENDMETHOD.

  METHOD test_factory_cloud.

    " the cloud pair: request and response objects, no server, so nothing
    " on-premise to keep
    DATA(lo_handler) = /z2ui5/cl_ui5_http_handler=>factory( req = NEW ltcl_server_shape( )
                                                           res = NEW ltcl_server_shape( ) ).

    cl_abap_unit_assert=>assert_bound( lo_handler->mo_server ).
    cl_abap_unit_assert=>assert_bound( lo_handler->mo_server->mo_request_cloud ).
    cl_abap_unit_assert=>assert_bound( lo_handler->mo_server->mo_response_cloud ).
    cl_abap_unit_assert=>assert_not_bound( lo_handler->mo_server->mo_server_onprem ).
    cl_abap_unit_assert=>assert_not_bound( lo_handler->mo_response_onprem ).

  ENDMETHOD.

  METHOD test_factory_nothing.

    " neither a server nor the cloud pair is a programming error of the
    " caller, named as such
    TRY.
        /z2ui5/cl_ui5_http_handler=>factory( ).
        cl_abap_unit_assert=>fail( `factory( ) without any object must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        cl_abap_unit_assert=>assert_char_cp( exp = `*EMPTY_HTTP_HANDLER_CALL_ERROR*`
                                             act = lx->get_text( ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD test_cci_class.

    cl_abap_unit_assert=>assert_equals( exp = `Z2UI5_CL_CCI_BUNDLE`
                                        act = /z2ui5/cl_ui5_http_get=>_cci_class( ) ).

  ENDMETHOD.

ENDCLASS.
