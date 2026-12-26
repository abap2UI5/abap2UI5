"! The GET side of the ICF node: the HTML page that starts the frontend,
"! the frontend bundles (?z2ui5-bundle, devtools, the custom controls and
"! the community controls of an addon), their ETags and conditional GETs,
"! the per-request GET configuration of the user exit, and the CSP hash of
"! the page's one inline script. Static throughout: the caches live as long
"! as the session. z2ui5_cl_ui5_http_handler routes to this class and sets
"! the response.
"!
"! Engine-internal (Layer 1). The public members are public for the facade
"! z2ui5_cl_ui5_http_handler and its tests, not for apps.
CLASS /z2ui5/cl_ui5_http_get DEFINITION PUBLIC CREATE PROTECTED.

  PUBLIC SECTION.

    " structurally identical to z2ui5_cl_ui5_http_handler=>ty_s_http_res, which
    " the facade answers with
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

    " Per-request cache of the HTTP-GET exit config. Both _http_get (page body)
    " and set_response (security headers) need it; without the cache the user
    " exit set_config_http_get( ) would run twice on every GET of the page.
    " Reset where a request begins - main( ), or _main( ) when it is called
    " directly - after init_context( ), so the exit always sees the current
    " request context. Only the page fills it: every other response asks for
    " the exit's headers alone (set_response_exit_headers).
    CLASS-DATA ss_config_http_get     TYPE /z2ui5/if_ui5_exit=>ty_s_http_config.
    CLASS-DATA sv_config_http_get_set TYPE abap_bool.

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
    " at the very end of _http_get_page( ), which a 304 never reaches - so after
    " one 304 for config A the body cache still says B while sv_get_etag
    " says A, and the next GET of B would match the BODY key, reuse A's tag
    " and ship `ETag: <A>` with body B. A browser that stored B under A's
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
        it_params     TYPE /z2ui5/if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " WHICH bundle a GET asks for - the one answer every question about the
    " request is answered from (_is_devtools_request, _is_cc_request,
    " _is_cci_request, _is_bundle_versioned), so that what is served, under
    " which tag, with which content type and for how long it may be kept
    " are decided for the SAME bundle. A URL may carry c_bundle_param more
    " than once, and asked one by one those questions each read another of
    " its values: the body of one bundle went out under the tag of the
    " next. Empty for a GET that asks for the page, c_bundle_param itself
    " for the frontend bundle, and the value for the three that are asked
    " for by one - c_bundle_devtools before c_bundle_cc before c_bundle_cci
    CLASS-METHODS _bundle_kind
      IMPORTING
        it_params     TYPE /z2ui5/if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE string.

    " a GET that asks for a bundle by its version: the frontend bundle with
    " the current build hash as the value of c_bundle_param, the custom
    " controls bundle with its own digest in c_bundle_version
    CLASS-METHODS _is_bundle_versioned
      IMPORTING
        it_params     TYPE /z2ui5/if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " a GET that asks for the devtools bundle - c_bundle_param with the
    " value c_bundle_devtools
    CLASS-METHODS _is_devtools_request
      IMPORTING
        it_params     TYPE /z2ui5/if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " a GET that asks for the custom controls bundle - c_bundle_param with
    " the value c_bundle_cc
    CLASS-METHODS _is_cc_request
      IMPORTING
        it_params     TYPE /z2ui5/if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " a GET that asks for a file of the community controls - c_bundle_param
    " with the value c_bundle_cci
    CLASS-METHODS _is_cci_request
      IMPORTING
        it_params     TYPE /z2ui5/if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " ...and whether what it names is a stylesheet (a name ending in .css)
    CLASS-METHODS _is_css_request
      IMPORTING
        it_params     TYPE /z2ui5/if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE abap_bool.

    " the full name of the addon's class: c_class_cci_bundle behind the
    " prefix this class itself carries (Z2UI5_, ZMYUI5_, /CA2UI5/)
    CLASS-METHODS _cci_class
      RETURNING
        VALUE(result) TYPE string.

    " the validator of what a request for the community controls names -
    " initial when the addon does not know the name
    CLASS-METHODS _cci_etag
      IMPORTING
        it_params     TYPE /z2ui5/if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE string.

    " the tag of a file of the community controls whose name and digest are
    " known already - initial without a digest
    CLASS-METHODS _cci_etag_for
      IMPORTING
        iv_name       TYPE string
        iv_hash       TYPE string
      RETURNING
        VALUE(result) TYPE string.

    " a file of the community controls - see the method
    CLASS-METHODS _http_get_cci
      IMPORTING
        it_params     TYPE /z2ui5/if_client=>ty_t_name_value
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

    " a content security policy - the exit's meta tag or a header value -
    " with the shell script's hash added to its script-src (see the method)
    CLASS-METHODS _csp_add_script_hash
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE string.

  PROTECTED SECTION.
    " The URL parameter that turns a GET of this node into the frontend as a
    " script of its own, for a page that embeds the component (see
    " _http_get_bundle). Without it a GET is the page - the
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
    " ask for the original. A system without the addon, or with a version
    " of it that lacks the class, has no such class - the request is a 404
    " then (_cci_call).
    CONSTANTS c_class_cci_bundle TYPE string VALUE `CL_CCI_BUNDLE`.

    " The token in the bundle's tail (bundle/tail/embed.js, NODE_PATH_TOKEN
    " in tools/app2abap/trans2abap.js) that _http_get_bundle replaces with
    " the path of the request as the system saw it.
    CONSTANTS c_bundle_node_path TYPE string VALUE `@z2ui5-node-path@`.

    CLASS-METHODS config_http_get
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_exit=>ty_s_http_config.

    " the value of c_bundle_name as the addon reads it - see the method
    CLASS-METHODS _cci_name
      IMPORTING
        it_params     TYPE /z2ui5/if_client=>ty_t_name_value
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

    " the bodyless 304 for a request whose If-None-Match (sv_if_none_match,
    " consumed here) holds iv_etag - initial when it does not, and the GET
    " assembles its body
    CLASS-METHODS _http_not_modified
      IMPORTING
        iv_etag       TYPE string
      RETURNING
        VALUE(result) TYPE ty_s_http_res.

    "! the extra attributes of the bootstrap script tag from the exit's
    "! t_add_config - a row whose name is no attribute name is left out
    CLASS-METHODS _bootstrap_attributes
      IMPORTING
        t_add_config  TYPE /z2ui5/if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE string.

    " data-sap-ui-libs for the bootstrap tag - or nothing, when the exit
    " names the libraries itself (see the method)
    CLASS-METHODS _bootstrap_libs
      IMPORTING
        t_add_config  TYPE /z2ui5/if_client=>ty_t_name_value
      RETURNING
        VALUE(result) TYPE string.

    " the directive the shell script's hash goes into - and, with -elem,
    " its element-only twin; _csp_add_script_hash finds it in a policy and
    " _csp_script_src_end measures past it
    CONSTANTS c_csp_script_src TYPE string VALUE `script-src`.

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
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_http_get IMPLEMENTATION.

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
    " carries 'unsafe-inline' keeps its inline script running.
    " script-src-attr is not touched: it governs event handler attributes,
    " which a hash does not allow. default-src neither: it covers styles too,
    " and a hash there would switch UI5's inline styles off.
    DATA lv_offset  TYPE i.
    DATA lv_hit     TYPE i.
    DATA lv_end     TYPE i.
    DATA lv_stop    TYPE i.
    DATA lv_sources TYPE string.
    DATA lv_source TYPE string.
    DATA lv_source_lower TYPE string.
    DATA lv_lower TYPE string.

    result = val.
    lv_source = |'{ /z2ui5/cl_ui5f_preload=>script_hash }'|.
    lv_source_lower = to_lower( lv_source ).
    IF val IS INITIAL.
      RETURN.
    ENDIF.

    lv_lower = to_lower( result ).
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
      " per directive, not by one find( ) over the whole policy: a hash the
      " exit wrote into script-src would keep script-src-elem (which governs
      " <script> elements when present) from getting one, and the shell
      " would not boot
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

    DATA lv_char TYPE string.
    DATA lv_end TYPE i.

    result = -1.
    " a directive starts the policy or follows a separator - a blank, the
    " `;` between directives, the `,` between policies or the quote of a
    " meta tag's content. Anything else is a source that only contains the
    " name: a report-uri path `/csp/script-src`, a host
    " `script-src.example.com`, which got the hash appended
    IF iv_hit > 0.
      lv_char = substring( val = iv_lower
                           off = iv_hit - 1
                           len = 1 ).
      IF NOT ( lv_char = ` ` OR lv_char = `;` OR lv_char = `,` OR lv_char = `"` OR lv_char = `'`
          OR lv_char = /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab
          OR lv_char = /z2ui5/cl_ui5_util_context=>cv_char_util_newline ).
        RETURN.
      ENDIF.
    ENDIF.

    lv_end = iv_hit + strlen( c_csp_script_src ).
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

    " ... and ends before a separator or the end - `script-src.example.com`
    " is a host, `script-srcx` another name
    IF strlen( iv_lower ) > lv_end.
      lv_char = substring( val = iv_lower
                           off = lv_end
                           len = 1 ).
      IF NOT ( lv_char = ` ` OR lv_char = `;` OR lv_char = `,` OR lv_char = `"` OR lv_char = `'`
          OR lv_char = /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab
          OR lv_char = /z2ui5/cl_ui5_util_context=>cv_char_util_newline ).
        RETURN.
      ENDIF.
    ENDIF.
    result = lv_end.

  ENDMETHOD.

  METHOD _csp_directive_stop.
    DATA lv_semicolon TYPE i.
    DATA lv_quote TYPE i.
    DATA lv_comma TYPE i.

    result = strlen( iv_lower ).
    lv_semicolon = find( val = iv_lower
                               sub = `;`
                               off = iv_off ).
    IF lv_semicolon >= 0.
      result = lv_semicolon.
    ENDIF.
    lv_quote = find( val = iv_lower
                           sub = `"`
                           off = iv_off ).
    IF lv_quote >= 0 AND lv_quote < result.
      result = lv_quote.
    ENDIF.
    " a header may carry several policies, separated by a comma - the
    " directive ends there too, or the hash went into the next policy and
    " the first one, which the browser enforces as well, had none
    lv_comma = find( val = iv_lower
                           sub = `,`
                           off = iv_off ).
    IF lv_comma >= 0 AND lv_comma < result.
      result = lv_comma.
    ENDIF.

  ENDMETHOD.

  METHOD config_http_get.

    IF sv_config_http_get_set = abap_false.
      /z2ui5/cl_ui5_user_exit=>config_http_get( CHANGING cs_config = ss_config_http_get ).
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
    DATA temp1 LIKE LINE OF t_add_config.
    DATA lr_config LIKE REF TO temp1.
      DATA lv_name LIKE lr_config->n.
      DATA lv_first TYPE string.
    LOOP AT t_add_config REFERENCE INTO lr_config.
      lv_name = lr_config->n.
      lv_first = substring( val = lv_name && ` `
                                  len = 1 ).
      IF lv_name IS INITIAL
         OR lv_name CN `abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-:`
         OR lv_first CA `0123456789.-:`.
        CONTINUE.
      ENDIF.
      result = |{ result } { lv_name }='{ /z2ui5/cl_ui5_util_context=>c_escape_html( lr_config->v ) }'|.
    ENDLOOP.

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
    DATA lv_len TYPE i.
    lv_len = strlen( iv_path ).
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

    result = |<link rel="preload" as="script" href="?{ c_bundle_param }={ /z2ui5/cl_ui5f_preload=>build_hash }">\n|.

  ENDMETHOD.

  METHOD _bootstrap_libs.

    " sap.m, named on the bootstrap tag. The frontend needs the library on
    " every start (its manifest declares it), but the page's own app does
    " not - it is one view with one control - so without this UI5 learns of
    " sap.m only when the control creates the frontend's component: sap-ui-core,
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
    " is created.
    " Attribute names are case-insensitive, hence to_lower.
    DATA temp2 LIKE LINE OF t_add_config.
    DATA lr_config LIKE REF TO temp2.
      DATA lv_name TYPE string.
    LOOP AT t_add_config REFERENCE INTO lr_config.
      lv_name = to_lower( lr_config->n ).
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

    DATA ls_config TYPE /z2ui5/if_ui5_exit=>ty_s_http_config.
    DATA lv_bundle_preload TYPE string.
    DATA lv_libs TYPE string.
    DATA lv_cache_key TYPE string.
    DATA temp3 LIKE LINE OF ls_config-t_add_config.
    DATA lr_config_key LIKE REF TO temp3.
      DATA lv_etag LIKE sv_get_etag.
    DATA lv_style_exit TYPE string.
    DATA lv_settings TYPE string.
    DATA lv_preconnect TYPE string.
    DATA lv_origin TYPE string.
    DATA lv_add_config TYPE string.
    ls_config = config_http_get( ).

    " the two hints that let the browser start on the frontend while UI5
    " boots - each decided in its own method, and both part of the key
    " below: the page differs with them
    lv_bundle_preload = _bundle_preload( iv_path ).
    lv_libs = _bootstrap_libs( ls_config-t_add_config ).

    " every config part the body is built from, length-prefixed so two
    " different configs can never concatenate to the same key. The embedded
    " frontend needs no key part: it is constant for the life of this class
    " load, and the cache does not outlive it
    lv_cache_key = |{ strlen( ls_config-theme ) }:{ ls_config-theme }| &&
                         |{ strlen( ls_config-src ) }:{ ls_config-src }| &&
                         |{ strlen( ls_config-content_security_policy ) }:{ ls_config-content_security_policy }| &&
                         |{ strlen( ls_config-styles_css ) }:{ ls_config-styles_css }| &&
                         |{ strlen( lv_bundle_preload ) }:{ lv_bundle_preload }| &&
                         |{ strlen( lv_libs ) }:{ lv_libs }|.
    LOOP AT ls_config-t_add_config REFERENCE INTO lr_config_key.
      lv_cache_key = lv_cache_key &&
                     |{ strlen( lr_config_key->n ) }:{ lr_config_key->n }| &&
                     |{ strlen( lr_config_key->v ) }:{ lr_config_key->v }|.
    ENDLOOP.

    " The validator BEFORE the body. It is a function of the cache key, the
    " version constant and the embedded frontend's build hash alone
    " (_get_etag), never of the assembled page - so a browser that still
    " holds the current shell is answered right here, with a bodyless 304,
    " and the page below is not assembled (about 12 KB: it carries the
    " embed control alone). Deciding the 304 only after the body is built
    " would throw that body away; the cache below is CLASS-DATA and never
    " hits on stateless ICF, so every reload and every FLP re-entry would
    " pay the full build for a reply without a body. The tag of the cached body is
    " reused when the key still matches - a hash over the key otherwise
    IF sv_get_etag_key = lv_cache_key AND sv_get_etag IS NOT INITIAL.
      lv_etag = sv_get_etag.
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

    " The exit's own stylesheet, as a <style> element of its own - not inside
    " the inline script below as the preload entry z2ui5/css/style.css,
    " which nothing loads because manifest.json does not declare the
    " resource (AGENTS.md rule 18), and which would make the script text a
    " function of the config, so its CSP hash could not be fixed at
    " generation time. Every < becomes the CSS escape \3c (the blank ends the
    " escape), which reads back as the same character in a string, a url( )
    " or a selector - an admin-supplied </style> cannot end the element
    lv_style_exit = ``.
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
    " also leaves the class to start to the roundtrip, where it is
    " decided (?app_start= or a route of the page's URL, else the start
    " page). checkLocal tells the app's component that this page is the
    " service node itself, so its endpoint is the page's path and not the
    " manifest's (its Component.js).
    " bundle is the version the control asks the frontend by (its
    " bundleVersion), so the browser keeps the bundle without asking again -
    " see the cache policy in set_response.
    " The component's name and the resource roots are the UI5 namespace the
    " texts of z2ui5_cl_ui5f_preload were generated for - z2ui5, or the
    " name of a renamed installation (tools/app2abap/ui5-namespace.js), whose
    " page script defines its component under that name.
    lv_settings = |\{"id" : "{ /z2ui5/cl_ui5f_preload=>ui5_namespace }", "componentData" : \{"checkLocal" : true, | &&
                        |"bundle" : "{ /z2ui5/cl_ui5f_preload=>build_hash }"\}\}|.

    " The one inline script of the page - onInitComponent with the preload of
    " that app and the control - is generated together
    " with its CSP hash (z2ui5_cl_ui5f_preload, tools/app2abap/trans2abap.js),
    " and _csp_add_script_hash lists that hash in the policy's script-src.
    " Nothing may be added between the two script tags: the browser runs the
    " script only while it is byte for byte the text the hash was taken over.
    "
    " The tab title is a constant, not a field of the exit structure. The tab title belongs to the running app, which sets it through
    " cs_event-set_title at any point in its life; two mechanisms for one
    " string would let the page and the app disagree about what the tab says,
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
    lv_preconnect = ``.
    lv_origin = /z2ui5/cl_ui5_util_context=>url_get_origin( ls_config-src ).
    IF lv_origin IS NOT INITIAL.
      lv_origin = /z2ui5/cl_ui5_util_context=>c_escape_html( lv_origin ).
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
                  |<script>{ /z2ui5/cl_ui5f_preload=>get( ) }</script>\n| &&
                  |<script id="sap-ui-bootstrap" data-sap-ui-resourceroots='\{ "{ /z2ui5/cl_ui5f_preload=>ui5_namespace }": "./", "{ /z2ui5/cl_ui5f_preload=>page_namespace }": "./" \}' data-sap-ui-oninit="onInitComponent" \n| &&
                  |data-sap-ui-compatVersion="edge" data-sap-ui-async="true" data-sap-ui-frameOptions="trusted" data-sap-ui-bindingSyntax="complex"{ lv_libs }\n| &&
                  |data-sap-ui-theme="{ /z2ui5/cl_ui5_util_context=>c_escape_html( ls_config-theme ) }" src="{ /z2ui5/cl_ui5_util_context=>c_escape_html( ls_config-src ) }"|.

    " built apart and appended once. Name and value are both escaped like theme and src above:
    " the exit may derive any of them from the request (t_params reaches
    " it), and unescaped that is a quote-breakout into the bootstrap script
    " tag. The CSP value stays raw on purpose - it is a whole meta TAG, not
    " an attribute
    lv_add_config = _bootstrap_attributes( ls_config-t_add_config ).

    result-body = result-body && lv_add_config &&
                  | ></script></head>\n| &&
                  |<body class="sapUiBody sapUiSizeCompact" id="content">\n| &&
                  |    <div data-sap-ui-component data-name="{ /z2ui5/cl_ui5f_preload=>ui5_namespace }" data-id="container" data-settings='{ lv_settings }' data-handle-validation="true"></div>\n| &&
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
    DATA temp4 LIKE sy-subrc.
    DATA temp1 TYPE xsdboolean.
    READ TABLE it_params WITH KEY n = c_bundle_param TRANSPORTING NO FIELDS.
    temp4 = sy-subrc.
    temp1 = boolc( temp4 = 0 ).
    result = temp1. "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD _bundle_kind.

    " a handful of URL parameters, read sequentially
    DATA temp5 LIKE sy-subrc.
    DATA temp6 TYPE string_table.
    DATA lt_kind LIKE temp6.
      DATA temp8 LIKE sy-subrc.
    READ TABLE it_params WITH KEY n = c_bundle_param TRANSPORTING NO FIELDS.
    temp5 = sy-subrc.
    IF NOT temp5 = 0. "#EC CI_SORTSEQ
      RETURN.
    ENDIF.
    CLEAR temp6.
    INSERT c_bundle_devtools INTO TABLE temp6.
    INSERT c_bundle_cc INTO TABLE temp6.
    INSERT c_bundle_cci INTO TABLE temp6.
    lt_kind = temp6.
    LOOP AT lt_kind INTO result.
      READ TABLE it_params WITH KEY n = c_bundle_param v = result TRANSPORTING NO FIELDS.
      temp8 = sy-subrc.
      IF temp8 = 0.         "#EC CI_SORTSEQ
        RETURN.
      ENDIF.
    ENDLOOP.
    result = c_bundle_param.

  ENDMETHOD.

  METHOD _is_bundle_versioned.

    " The custom controls bundle carries its version in a parameter of its
    " own (c_bundle_version). Asked for with another digest - a page that
    " was loaded before the frontend was redeployed - it is still answered,
    " with the controls of today, and revalidated like a bundle asked for
    " without a version: the URL does not name these bytes.
    DATA lv_kind TYPE string.
      DATA temp9 LIKE sy-subrc.
      DATA temp2 TYPE xsdboolean.
      DATA lv_cci_hash TYPE string.
      DATA temp10 LIKE sy-subrc.
      DATA temp3 TYPE xsdboolean.
    DATA temp11 LIKE sy-subrc.
    DATA temp4 TYPE xsdboolean.
    lv_kind = _bundle_kind( it_params ).
    IF lv_kind = c_bundle_cc.
      READ TABLE it_params WITH KEY n = c_bundle_version v = /z2ui5/cl_ui5f_preload=>cc_hash TRANSPORTING NO FIELDS.
      temp9 = sy-subrc.
      temp2 = boolc( temp9 = 0 ).
      result = temp2. "#EC CI_SORTSEQ
      RETURN.
    ENDIF.

    " A file of the community controls the same way, with the digest the
    " addon gives for the name: its libraries are asked for by it (the
    " addon generates each URL with the digest of the file), its controls
    " without one, which revalidates.
    IF lv_kind = c_bundle_cci.
      lv_cci_hash = _cci_call( iv_method = `HASH`
                                     iv_name   = _cci_name( it_params ) ).
      READ TABLE it_params WITH KEY n = c_bundle_version v = lv_cci_hash TRANSPORTING NO FIELDS.
      temp10 = sy-subrc.
      temp3 = boolc( lv_cci_hash IS NOT INITIAL
AND temp10 = 0 ).
      result = temp3. "#EC CI_SORTSEQ
      RETURN.
    ENDIF.

    " the one parameter with the one value - the hash is lower-case hex.
    " The frontend bundle only: the devtools bundle has no version to be
    " asked by, whatever else its URL carries
    READ TABLE it_params WITH KEY n = c_bundle_param v = /z2ui5/cl_ui5f_preload=>build_hash TRANSPORTING NO FIELDS.
    temp11 = sy-subrc.
    temp4 = boolc( lv_kind = c_bundle_param
AND temp11 = 0 ).
    result = temp4. "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD _is_devtools_request.

    " the one parameter with the one value - see c_bundle_devtools
    DATA temp5 TYPE xsdboolean.
    temp5 = boolc( _bundle_kind( it_params ) = c_bundle_devtools ).
    result = temp5.

  ENDMETHOD.

  METHOD _is_cc_request.

    " the one parameter with the one value - see c_bundle_cc - on a
    " request that asks for no bundle ahead of it (_bundle_kind)
    DATA temp6 TYPE xsdboolean.
    temp6 = boolc( _bundle_kind( it_params ) = c_bundle_cc ).
    result = temp6.

  ENDMETHOD.

  METHOD _is_cci_request.

    " the one parameter with the one value - see c_bundle_cci - on a
    " request that asks for no bundle ahead of it (_bundle_kind)
    DATA temp7 TYPE xsdboolean.
    temp7 = boolc( _bundle_kind( it_params ) = c_bundle_cci ).
    result = temp7.

  ENDMETHOD.

  METHOD _is_css_request.
    DATA lv_name TYPE string.
    DATA lv_len TYPE i.
    DATA temp8 TYPE xsdboolean.

    " The one thing this class reads off the name: a stylesheet has to go
    " out as text/css - under nosniff a <link rel="stylesheet"> refuses
    " anything else. Every other name is a script.
    IF _is_cci_request( it_params ) = abap_false.
      RETURN.
    ENDIF.
    lv_name = to_lower( _cci_name( it_params ) ).
    lv_len = strlen( lv_name ).
    IF lv_len < 4.
      RETURN.
    ENDIF.
    lv_len = lv_len - 4.
    temp8 = boolc( lv_name+lv_len(4) = `.css` ).
    result = temp8.

  ENDMETHOD.

  METHOD _cci_name.

    " url_param_get_tab keeps a value as the URL carries it, and the
    " browser's URLSearchParams percent-encodes the two separators the
    " names use: the comma between controls and the slash of lib/<file>.
    " Those two are decoded and nothing else - a name is letters, digits,
    " `_`, `-` and `.`, and what the addon does not know it answers with
    " nothing (it looks the name up, it never builds anything from it).
    FIELD-SYMBOLS <ls_param> TYPE /z2ui5/if_client=>ty_s_name_value.
    READ TABLE it_params WITH KEY n = c_bundle_name ASSIGNING <ls_param>. "#EC CI_SORTSEQ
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
        DATA lv_class TYPE string.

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
        lv_class = _cci_class( ).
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
    " rename rewrites (rename-literal-gate.mjs) - Z2UI5_CL_UI5_HTTP_GET,
    " ZMYUI5_CL_UI5_HTTP_GET, /CA2UI5/CL_UI5_HTTP_GET - and of it the part
    " before CL_, the prefix both repositories are renamed with
    DATA lo_self TYPE REF TO /z2ui5/cl_ui5_http_get.

    DATA lv_self TYPE string.
    lv_self = /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( lo_self ).
    result = substring_before( val = lv_self
                               sub = `CL_UI5_HTTP_GET` ) && c_class_cci_bundle.

  ENDMETHOD.

  METHOD _cci_etag.

    DATA lv_name TYPE string.
    lv_name = _cci_name( it_params ).
    result = _cci_etag_for( iv_name = lv_name
                            iv_hash = _cci_call( iv_method = `HASH`
                                                 iv_name   = lv_name ) ).

  ENDMETHOD.

  METHOD _cci_etag_for.

    " the addon's digest of what the name answers, in the key like the
    " digests of the bundles of this repository (_bundle_etag) - with the
    " name, so two files never share a tag
    IF iv_hash IS INITIAL.
      RETURN.
    ENDIF.
    result = _get_etag( |{ c_bundle_param }={ c_bundle_cci }:{ iv_name }:{ iv_hash }| ).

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
    DATA lv_name TYPE string.
    DATA lv_hash TYPE string.
    DATA lv_etag TYPE string.
    lv_name = _cci_name( it_params ).
    lv_hash = _cci_call( iv_method = `HASH`
                               iv_name   = lv_name ).
    lv_etag = _cci_etag_for( iv_name = lv_name
                                   iv_hash = lv_hash ).

    IF lv_etag IS NOT INITIAL.
      result = _http_not_modified( lv_etag ).
      IF result IS NOT INITIAL.
        RETURN.
      ENDIF.
    ENDIF.

    " the digest and not the tag: a known name can be without a tag
    IF lv_hash IS NOT INITIAL.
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
      result = _get_etag( |{ c_bundle_param }={ c_bundle_cc }:{ /z2ui5/cl_ui5f_preload=>cc_hash }| ).
    ELSEIF iv_devtools = abap_true.
      result = _get_etag( |{ c_bundle_param }={ c_bundle_devtools }:{ /z2ui5/cl_ui5f_preload=>devtools_hash }| ).
    ELSE.
      result = _get_etag( c_bundle_param ).
    ENDIF.

  ENDMETHOD.

  METHOD _http_not_modified.

    " consumed once - see sv_if_none_match
    DATA lv_if_none_match LIKE sv_if_none_match.
    lv_if_none_match = sv_if_none_match.
    CLEAR sv_if_none_match.
    IF /z2ui5/cl_ui5_util_context=>http_check_etag_match( if_none_match = lv_if_none_match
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
    "
    " Not for a user the exit hides the error details from
    " (check_hide_error_details): the tools show every request, response
    " and error in full, so the node refuses their bundle - before the 304,
    " which would tell a browser to run its cached copy. The frontend does
    " not ask either (devtools/DevTools.js); this is the half that holds
    " when it has not heard of the switch yet. An exit that raises ends in
    " the 500 of _dispatch - closed, like every other reader of it.
    DATA temp12 TYPE /z2ui5/if_ui5_exit=>ty_s_http_config_post.
    DATA ls_config_post LIKE temp12.
    DATA lv_etag TYPE string.
    CLEAR temp12.
    ls_config_post = temp12.
    /z2ui5/cl_ui5_user_exit=>config_http_post( CHANGING cs_config = ls_config_post ).
    IF ls_config_post-check_hide_error_details = abap_true.
      result-body          = `Forbidden`.
      result-status_code   = 403.
      result-status_reason = `Forbidden`.
      RETURN.
    ENDIF.

    lv_etag = _bundle_etag( abap_true ).

    result = _http_not_modified( lv_etag ).
    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.

    result-body          = /z2ui5/cl_ui5f_preload=>get_devtools( ).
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
    DATA lv_etag TYPE string.
    lv_etag = _bundle_etag( iv_devtools = abap_false
                                  iv_cc       = abap_true ).

    result = _http_not_modified( lv_etag ).
    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.

    result-body          = /z2ui5/cl_ui5f_preload=>get_cc( ).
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
    " the paths of the sibling BSPs (the GET page carries none of it, see
    " _http_get_page) - and a page tells the bundle from anything else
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
    DATA lv_etag TYPE string.
    lv_etag = _get_etag( c_bundle_param ).

    result = _http_not_modified( lv_etag ).
    IF result IS NOT INITIAL.
      RETURN.
    ENDIF.

    " The module and its create( ) are no text of this class: they
    " are the tail of the generated bundle (bundle/tail/embed.js). The one
    " thing only this request knows goes into it here.
    " No occ: the first occurrence is the default, and the transpiled
    " runtime replaces nothing at all for an occ other than 0.
    result-body = replace( val  = /z2ui5/cl_ui5f_preload=>get_bundle( )
                           sub  = c_bundle_node_path
                           with = /z2ui5/cl_ui5_util_context=>c_escape_js( iv_path ) ).
    result-status_code   = 200.
    result-status_reason = `OK`.

  ENDMETHOD.

  METHOD _get_etag.

    " a cache VALIDATOR, not a cryptographic hash: the checksum of the CACHE
    " KEY (z2ui5_cl_ui5_util_context=>hash_checksum), joined with the version
    " constant and the build hash of the embedded frontend
    " (z2ui5_cl_ui5f_preload=>build_hash, a digest of every embedded source
    " computed once at generation time). Not a hash of the assembled BODY:
    " that gives the same guarantee, but is paid per page load - the cache
    " in _http_get_page lives in CLASS-DATA and dies with the internal session,
    " so on stateless ICF "once per cache fill" is every GET, through an
    " interpreted byte loop before set_response can even decide on a 304.
    " The key is the exit config the body is built from (a few KB), and the
    " build hash carries what a body hash would carry: a redeployed frontend
    " between releases changes the tag with the version constant unchanged.
    " On a stack where the byte conversion is unavailable the checksum is
    " empty, so is the tag, and set_response skips ETag/304 - conditional GET
    " degrades, nothing breaks.
    DATA lv_checksum TYPE string.
    lv_checksum = /z2ui5/cl_ui5_util_context=>hash_checksum( val ).
    IF lv_checksum IS INITIAL.
      RETURN.
    ENDIF.

    " quoted, as the ETag header syntax demands; the version constant and
    " the build hash ride along so a release or a redeployed frontend always
    " changes the tag even if the accumulators ever collided across it
    result = |"{ /z2ui5/if_app=>version }-{ /z2ui5/cl_ui5f_preload=>build_hash }-{ lv_checksum }"|.

  ENDMETHOD.

ENDCLASS.
