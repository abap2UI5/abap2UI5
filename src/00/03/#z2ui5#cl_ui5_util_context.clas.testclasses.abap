CLASS ltcl_test DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    METHODS test_url_param_case       FOR TESTING RAISING cx_static_check.
    METHODS test_url_param_no_phantom FOR TESTING RAISING cx_static_check.
    METHODS test_url_param_startup    FOR TESTING RAISING cx_static_check.
    METHODS test_url_param_startup_enc FOR TESTING RAISING cx_static_check.
    METHODS test_url_param_encoded    FOR TESTING RAISING cx_static_check.
    METHODS test_c_trim_mixed          FOR TESTING RAISING cx_static_check.
    METHODS test_copy_ref_object       FOR TESTING RAISING cx_static_check.
    METHODS test_url_param_question   FOR TESTING RAISING cx_static_check.
    METHODS test_url_param_full_url   FOR TESTING RAISING cx_static_check.
    METHODS test_impl_intf_app        FOR TESTING RAISING cx_static_check.
    METHODS test_impl_intf_lower_case FOR TESTING RAISING cx_static_check.
    METHODS test_impl_intf_no_app     FOR TESTING RAISING cx_static_check.
    METHODS test_impl_intf_no_class   FOR TESTING RAISING cx_static_check.
    METHODS test_class_load_error_none FOR TESTING RAISING cx_static_check.
    METHODS test_impl_intf_interface  FOR TESTING RAISING cx_static_check.
    METHODS test_ref_type_name_intf   FOR TESTING RAISING cx_static_check.
    METHODS test_ref_type_name_class  FOR TESTING RAISING cx_static_check.
    METHODS test_ref_type_name_lookup FOR TESTING RAISING cx_static_check.
    METHODS test_ref_type_name_no_ref FOR TESTING RAISING cx_static_check.
    METHODS test_rtti_initial_reference FOR TESTING RAISING cx_static_check.

ENDCLASS.


CLASS ltcl_test IMPLEMENTATION.

  METHOD test_impl_intf_app.

    cl_abap_unit_assert=>assert_true(
        /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf( class = `Z2UI5_CL_UI5_APP_HI_WORLD`
                                                               intf  = `Z2UI5_IF_APP` ) ).

  ENDMETHOD.

  METHOD test_impl_intf_lower_case.

    " the interface name is normalised the way a class name is
    cl_abap_unit_assert=>assert_true(
        /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf( class = `Z2UI5_CL_UI5_APP_HI_WORLD`
                                                               intf  = `z2ui5_if_app` ) ).

  ENDMETHOD.

  METHOD test_impl_intf_no_app.

    " exists, is a class, implements something else entirely
    cl_abap_unit_assert=>assert_false(
        /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf( class = `Z2UI5_CL_UI5_UTIL_CONTEXT`
                                                               intf  = `Z2UI5_IF_APP` ) ).

  ENDMETHOD.

  METHOD test_impl_intf_no_class.

    cl_abap_unit_assert=>assert_false(
        /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf( class = `ZCL_THIS_CLASS_DOES_NOT_EXIST`
                                                               intf  = `Z2UI5_IF_APP` ) ).

  ENDMETHOD.

  METHOD test_class_load_error_none.

    " a class that describes fine and one that does not exist at all have
    " no load error - only a class that exists and fails to load has one
    cl_abap_unit_assert=>assert_not_bound(
        /z2ui5/cl_ui5_util_context=>rtti_get_class_load_error( `Z2UI5_CL_UI5_APP_HI_WORLD` ) ).
    cl_abap_unit_assert=>assert_not_bound(
        /z2ui5/cl_ui5_util_context=>rtti_get_class_load_error( `ZCL_THIS_CLASS_DOES_NOT_EXIST` ) ).

  ENDMETHOD.

  METHOD test_impl_intf_interface.

    " an interface is not a class - it cannot be created, so it is no app
    cl_abap_unit_assert=>assert_false(
        /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf( class = `Z2UI5_IF_APP`
                                                               intf  = `Z2UI5_IF_APP` ) ).

  ENDMETHOD.

  METHOD test_ref_type_name_intf.

    " the name a dynamic lookup needs, taken from a declaration - which a
    " namespace rename rewrites - instead of a literal, which it does not
    DATA li_app TYPE REF TO /z2ui5/if_app.

    cl_abap_unit_assert=>assert_equals(
        exp = `Z2UI5_IF_APP`
        act = /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( li_app ) ).

  ENDMETHOD.

  METHOD test_ref_type_name_class.

    DATA lo_exit TYPE REF TO /z2ui5/cl_ui5_user_exit.

    cl_abap_unit_assert=>assert_equals(
        exp = `Z2UI5_CL_UI5_USER_EXIT`
        act = /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( lo_exit ) ).

  ENDMETHOD.

  METHOD test_ref_type_name_lookup.

    " what the framework does with it: the app pre-check of
    " z2ui5_cl_ui5_action=>app_create, with no name spelled out at all
    DATA li_app TYPE REF TO /z2ui5/if_app.
    DATA lo_app TYPE REF TO object.

    lo_app = NEW /z2ui5/cl_ui5_app_hi_world( ).
    cl_abap_unit_assert=>assert_true(
        /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf(
            class = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( lo_app )
            intf  = /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( li_app ) ) ).

  ENDMETHOD.

  METHOD test_ref_type_name_no_ref.

    " a value that is no reference is a programming error at the caller -
    " it raises, it never answers with a name
    DATA lv_text TYPE string.

    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( lv_text ).
        cl_abap_unit_assert=>fail( `a string is no typed reference` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        cl_abap_unit_assert=>assert_true( xsdbool( lx->get_text( ) CS `RTTI_NOT_AN_OBJECT_REFERENCE` ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD test_rtti_initial_reference.

    " describe_by_*_ref raise the classic exception REFERENCE_IS_INITIAL for an
    " initial reference, a runtime error no CATCH reaches - the helpers answer
    " empty where every failure means "no", and raise the framework error where
    " a result is owed
    DATA lr_data TYPE REF TO data.
    DATA lo_obj  TYPE REF TO object.

    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( lr_data ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( lr_data ) ).

    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( lr_data ).
        cl_abap_unit_assert=>fail( `an initial data reference has no type` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx_data).
        cl_abap_unit_assert=>assert_true( xsdbool( lx_data->get_text( ) CS `RTTI_REFERENCE_IS_INITIAL` ) ).
    ENDTRY.

    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_oref( lo_obj ).
        cl_abap_unit_assert=>fail( `an initial object reference has no attributes` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx_obj).
        cl_abap_unit_assert=>assert_true( xsdbool( lx_obj->get_text( ) CS `RTTI_REFERENCE_IS_INITIAL` ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD test_url_param_case.

    " the parameter-name lookup is case-insensitive on every input shape -
    " with a full URL and with a bare query string; the value keeps its case
    cl_abap_unit_assert=>assert_equals(
        exp = `MixedCase`
        act = /z2ui5/cl_ui5_util_context=>url_param_get(
                  val = `app_start`
                  url = `https://h/p?APP_START=MixedCase` ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `MixedCase`
        act = /z2ui5/cl_ui5_util_context=>url_param_get(
                  val = `app_start`
                  url = `?APP_START=MixedCase` ) ).

  ENDMETHOD.

  METHOD test_url_param_no_phantom.

    " an empty search string yields no parameters at all - the former
    " phantom nameless row leaked back out of url_param_create_url as `=&`
    cl_abap_unit_assert=>assert_initial(
        /z2ui5/cl_ui5_util_context=>url_param_get_tab( `` ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = 1
        act = lines( /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?a=1&` ) ) ).

  ENDMETHOD.

  METHOD test_copy_ref_object.

    " an OBJECT reference handed to nav_app_leave( r_data = ... ): not a data
    " reference to dereference, copied as the value it is - the previous
    " app gets a reference to a copy of the reference variable
    DATA(lo_obj) = NEW /z2ui5/cl_ui5_util_context( ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_ref_data( lo_obj ) ).

    DATA lv_text TYPE string VALUE `x`.
    DATA(lr_text) = REF #( lv_text ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_ref_data( lr_text ) ).

    DATA(lr_copy) = /z2ui5/cl_ui5_util_context=>conv_copy_ref_data( lo_obj ).
    cl_abap_unit_assert=>assert_bound( lr_copy ).
    FIELD-SYMBOLS <copy> TYPE any.
    ASSIGN lr_copy->* TO <copy>.
    cl_abap_unit_assert=>assert_equals( exp = lo_obj
                                        act = <copy> ).

  ENDMETHOD.

  METHOD test_c_trim_mixed.

    DATA(lv_tab) = /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab.
    cl_abap_unit_assert=>assert_equals(
        exp = `x`
        act = /z2ui5/cl_ui5_util_context=>c_trim( |{ lv_tab } { lv_tab } x { lv_tab } { lv_tab }| ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `a b`
        act = /z2ui5/cl_ui5_util_context=>c_trim( `  a b  ` ) ).

  ENDMETHOD.

  METHOD test_url_param_encoded.

    " a percent-encoded & or = inside a value is that value's own - only
    " the sap-startup-params wrapper is decoded, nothing else is split
    DATA(lt_params) = /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?a=x%26y&b=1%3D2` ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_params ) ).
    cl_abap_unit_assert=>assert_equals( exp = `x%26y`
                                        act = lt_params[ n = `a` ]-v ).
    cl_abap_unit_assert=>assert_equals( exp = `1%3D2`
                                        act = lt_params[ n = `b` ]-v ).

    " ...and a parameter AFTER the wrapper is still a parameter of its own
    lt_params = /z2ui5/cl_ui5_util_context=>url_param_get_tab(
                    `?sap-startup-params=app_start%3Dfoo%26x%3D1&sap-ui-theme=dark` ).

    cl_abap_unit_assert=>assert_equals( exp = `foo`
                                        act = lt_params[ n = `app_start` ]-v ).
    cl_abap_unit_assert=>assert_equals( exp = `1`
                                        act = lt_params[ n = `x` ]-v ).
    cl_abap_unit_assert=>assert_equals( exp = `dark`
                                        act = lt_params[ n = `sap-ui-theme` ]-v ).

  ENDMETHOD.

  METHOD test_url_param_question.

    " a literal ? in a value is legal and left unencoded by browsers - it
    " must not cut away the parameters before it
    DATA(lt_params) = /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?app_start=zcl_x&title=why?` ).

    cl_abap_unit_assert=>assert_equals( exp = `zcl_x`
                                        act = lt_params[ n = `app_start` ]-v ).
    cl_abap_unit_assert=>assert_equals( exp = `why?`
                                        act = lt_params[ n = `title` ]-v ).

  ENDMETHOD.

  METHOD test_url_param_full_url.

    " a request URI / full URL: the path before the query is not a parameter
    cl_abap_unit_assert=>assert_equals(
        exp = `zcl_x`
        act = /z2ui5/cl_ui5_util_context=>url_param_get(
                  val = `app_start`
                  url = `/sap/bc/z2ui5?app_start=zcl_x&b=2` ) ).

  ENDMETHOD.

  METHOD test_url_param_startup_enc.

    " a value that was percent-encoded before the launchpad packed it comes
    " out as a query string carries it - one level is the wrapper's
    DATA(lt_params) = /z2ui5/cl_ui5_util_context=>url_param_get_tab(
                          `?sap-startup-params=app_start%3D%252FNS%252FCL_X%26a%3Dx%2526y%253Dz` ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_params ) ).
    cl_abap_unit_assert=>assert_equals( exp = `%2FNS%2FCL_X`
                                        act = lt_params[ n = `app_start` ]-v ).
    cl_abap_unit_assert=>assert_equals( exp = `x%26y%3Dz`
                                        act = lt_params[ n = `a` ]-v ).

  ENDMETHOD.

  METHOD test_url_param_startup.

    " sap-startup-params is unwrapped wherever it sits in the query string -
    " as a later parameter, as the first/only parameter (typical FLP target
    " mapping), and with lowercase percent-encoding
    cl_abap_unit_assert=>assert_equals(
        exp = `foo`
        act = /z2ui5/cl_ui5_util_context=>url_param_get(
                  val = `app_start`
                  url = `?x=1&sap-startup-params=app_start%3Dfoo` ) ).

    " ...and a parameter BEFORE the wrapper survives the unwrapping - it used
    " to be dropped, so `?app_start=x&sap-startup-params=...` lost the app
    " and a sap-client in front of the wrapper vanished from every rebuilt link
    DATA(lt_params) = /z2ui5/cl_ui5_util_context=>url_param_get_tab(
                          `?x=1&sap-client=100&sap-startup-params=app_start%3Dfoo&y=2` ).

    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = lines( lt_params ) ).
    cl_abap_unit_assert=>assert_equals( exp = `1`
                                        act = lt_params[ n = `x` ]-v ).
    cl_abap_unit_assert=>assert_equals( exp = `100`
                                        act = lt_params[ n = `sap-client` ]-v ).
    cl_abap_unit_assert=>assert_equals( exp = `foo`
                                        act = lt_params[ n = `app_start` ]-v ).
    cl_abap_unit_assert=>assert_equals( exp = `2`
                                        act = lt_params[ n = `y` ]-v ).

    cl_abap_unit_assert=>assert_equals(
        exp = `foo`
        act = /z2ui5/cl_ui5_util_context=>url_param_get(
                  val = `app_start`
                  url = `?sap-startup-params=app_start%3Dfoo` ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `foo`
        act = /z2ui5/cl_ui5_util_context=>url_param_get(
                  val = `app_start`
                  url = `?sap-startup-params=app_start%3dfoo` ) ).

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_string DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    METHODS test_trim_spaces       FOR TESTING RAISING cx_static_check.
    METHODS test_trim_tabs         FOR TESTING RAISING cx_static_check.
    METHODS test_trim_inner_kept   FOR TESTING RAISING cx_static_check.
    METHODS test_trim_case         FOR TESTING RAISING cx_static_check.
    METHODS test_url_create        FOR TESTING RAISING cx_static_check.
    METHODS test_url_create_empty  FOR TESTING RAISING cx_static_check.
    METHODS test_url_roundtrip     FOR TESTING RAISING cx_static_check.
    METHODS test_escape_html       FOR TESTING RAISING cx_static_check.
    METHODS test_escape_json       FOR TESTING RAISING cx_static_check.
    METHODS test_escape_js         FOR TESTING RAISING cx_static_check.
    METHODS test_escape_xml        FOR TESTING RAISING cx_static_check.
    METHODS test_truncate          FOR TESTING RAISING cx_static_check.
    METHODS test_filter_chars      FOR TESTING RAISING cx_static_check.
    METHODS test_url_origin        FOR TESTING RAISING cx_static_check.
    METHODS test_url_authority     FOR TESTING RAISING cx_static_check.
    METHODS test_etag_match_rules  FOR TESTING RAISING cx_static_check.
    METHODS test_hash_checksum     FOR TESTING RAISING cx_static_check.
    METHODS test_ui5_binding_literal FOR TESTING RAISING cx_static_check.
    METHODS test_ui5_handler_string FOR TESTING RAISING cx_static_check.
    METHODS test_ui5_braces_balanced FOR TESTING RAISING cx_static_check.

ENDCLASS.


CLASS ltcl_string IMPLEMENTATION.

  METHOD test_url_origin.

    cl_abap_unit_assert=>assert_equals( exp = `https://sdk.openui5.org`
                                        act = /z2ui5/cl_ui5_util_context=>url_get_origin(
                                                  `https://sdk.openui5.org/resources/sap-ui-cachebuster/sap-ui-core.js` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `https://cdn.example:8443`
                                        act = /z2ui5/cl_ui5_util_context=>url_get_origin(
                                                  `https://cdn.example:8443/ui5/resources/sap-ui-core.js?x=1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `http://cdn.example`
                                        act = /z2ui5/cl_ui5_util_context=>url_get_origin( `HTTP://cdn.example?q` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `//cdn.example`
                                        act = /z2ui5/cl_ui5_util_context=>url_get_origin( `//cdn.example/resources/sap-ui-core.js` ) ).
    " the host alone, no path at all
    cl_abap_unit_assert=>assert_equals( exp = `https://cdn.example`
                                        act = /z2ui5/cl_ui5_util_context=>url_get_origin( `https://cdn.example` ) ).
    " relative: the page's own origin, nothing to announce
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>url_get_origin(
                                             `/sap/public/bc/ui5_ui5/1/resources/sap-ui-core.js` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>url_get_origin( `resources/sap-ui-core.js` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>url_get_origin( `` ) ).
    " no host, or userinfo in front of it: nothing rather than a guess
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>url_get_origin( `https:///x.js` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>url_get_origin( `https://u:p@cdn.example/x.js` ) ).

  ENDMETHOD.

  METHOD test_etag_match_rules.

    DATA(lv_tag) = `"1.0-11-22-33"`.

    " exact, weak, listed, any, the Apache suffix - all a match
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `"1.0-11-22-33"`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `W/"1.0-11-22-33"`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `"a" , "1.0-11-22-33" ,"b"`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `*`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `"1.0-11-22-33-gzip"`
        etag          = lv_tag ) ).

    " another tag, a tag that merely starts like ours, nothing at all
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `"1.0-99-99-99"`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `"1.0-11-22-33-x"`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = ``
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `*`
        etag          = `` ) ).

  ENDMETHOD.

  METHOD test_escape_json.

    DATA(lv_raw) = |a"b\\c{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }| &&
                   |{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }d|.
    cl_abap_unit_assert=>assert_equals( exp = `a\"b\\c\t\r\nd`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_json( lv_raw ) ).
    cl_abap_unit_assert=>assert_equals( exp = `plain </b>`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_json( `plain </b>` ) ).

  ENDMETHOD.

  METHOD test_escape_js.

    " both quotes, the backslash, the line terminators and the end of an
    " inline script - the backslash first, or it would double the others
    DATA(lv_raw) = |a"b'c\\d</e{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }f|.
    cl_abap_unit_assert=>assert_equals( exp = `a\"b\'c\\d<\/e\r\nf`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_js( lv_raw ) ).
    cl_abap_unit_assert=>assert_equals( exp = `/sap/bc/z2ui5`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_js( `/sap/bc/z2ui5` ) ).

  ENDMETHOD.

  METHOD test_escape_xml.

    " the entities, the whitespace as character references, and a form feed
    " (illegal in XML 1.0 even as a reference) dropped
    DATA(lv_ff) = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( CONV xstring( `0C` ) ).
    DATA(lv_raw) = |a&b<c>d"e'f{ /z2ui5/cl_ui5_util_context=>cv_char_util_newline }| &&
                   |{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }{ lv_ff }g|.
    cl_abap_unit_assert=>assert_equals( exp = `a&amp;b&lt;c&gt;d&quot;e'f&#xA;&#x9;g`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_xml( lv_raw ) ).

    " the non-characters U+FFFE and U+FFFF are dropped like a control
    " character - the XMLView parser refuses the document for one of them
    DATA(lv_nonchar) = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( CONV xstring( `EFBFBE` && `EFBFBF` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `ab`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_xml( `a` && lv_nonchar && `b` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `plain`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_xml( `plain` ) ).

  ENDMETHOD.

  METHOD test_truncate.

    cl_abap_unit_assert=>assert_equals( exp = `abcdefg...`
                                        act = /z2ui5/cl_ui5_util_context=>c_truncate( val = `abcdefghijklmn`
                                                                                     max = 10 ) ).
    cl_abap_unit_assert=>assert_equals( exp = `abcdefghij`
                                        act = /z2ui5/cl_ui5_util_context=>c_truncate( val = `abcdefghij`
                                                                                     max = 10 ) ).
    " no room for the ellipsis: a plain cut
    cl_abap_unit_assert=>assert_equals( exp = `ab`
                                        act = /z2ui5/cl_ui5_util_context=>c_truncate( val = `abcdef`
                                                                                     max = 2 ) ).

  ENDMETHOD.

  METHOD test_filter_chars.

    cl_abap_unit_assert=>assert_equals( exp = `ZCL_X`
                                        act = /z2ui5/cl_ui5_util_context=>c_filter_chars(
                                                  val     = `ZCL_X"><script>`
                                                  allowed = `ABCDEFGHIJKLMNOPQRSTUVWXYZ_` ) ).
    " nothing to strip: the value itself
    cl_abap_unit_assert=>assert_equals( exp = `abc`
                                        act = /z2ui5/cl_ui5_util_context=>c_filter_chars( val     = `abc`
                                                                                         allowed = `abc` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>c_filter_chars( val     = ``
                                                                                    allowed = `abc` ) ).

  ENDMETHOD.

  METHOD test_url_authority.

    cl_abap_unit_assert=>assert_equals( exp = `host.example:8443`
                                        act = /z2ui5/cl_ui5_util_context=>url_get_authority(
                                                  `HTTPS://Host.Example:8443/path?q#f` ) ).
    " a default port is no port, whatever the scheme
    cl_abap_unit_assert=>assert_equals( exp = `host.example`
                                        act = /z2ui5/cl_ui5_util_context=>url_get_authority( `host.example:443` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `host.example`
                                        act = /z2ui5/cl_ui5_util_context=>url_get_authority( `http://host.example:80/` ) ).

  ENDMETHOD.

  METHOD test_ui5_binding_literal.

    cl_abap_unit_assert=>assert_equals( exp = `a \{/PATH\} \\\\server`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_escape_binding_literal( `a {/PATH} \\server` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `plain`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_escape_binding_literal( `plain` ) ).

  ENDMETHOD.

  METHOD test_ui5_handler_string.

    DATA(lv_raw) = |it's a\\b{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }c|.
    cl_abap_unit_assert=>assert_equals( exp = `it\'s a\\b\nc`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_escape_handler_string( lv_raw ) ).
    cl_abap_unit_assert=>assert_equals( exp = `EVENT_ID`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_escape_handler_string( `EVENT_ID` ) ).

  ENDMETHOD.

  METHOD test_ui5_braces_balanced.

    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( `{/A}` ) ).
    " a brace inside a string of the expression is text
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( `{= ${/A} === '}' }` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( `{0` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( `}{` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( `{'a}` ) ).

  ENDMETHOD.

  METHOD test_hash_checksum.

    DATA(lv_a) = /z2ui5/cl_ui5_util_context=>hash_checksum( `<html>shell content A</html>` ).
    DATA(lv_b) = /z2ui5/cl_ui5_util_context=>hash_checksum( `<html>shell content B</html>` ).
    cl_abap_unit_assert=>assert_not_initial( lv_a ).
    cl_abap_unit_assert=>assert_differs( exp = lv_a
                                         act = lv_b ).
    cl_abap_unit_assert=>assert_equals( exp = lv_a
                                        act = /z2ui5/cl_ui5_util_context=>hash_checksum( `<html>shell content A</html>` ) ).
    " the byte count leads
    cl_abap_unit_assert=>assert_true( xsdbool( lv_a CP `28-*` ) ).

  ENDMETHOD.

  METHOD test_escape_html.

    " All five characters, and the ampersand FIRST: escaping it after the
    " others would hit the ones they just wrote (`&lt;` would become
    " `&amp;lt;`). The quote pair is what makes this the catalog's method
    " rather than a three-character escape - a value that lands in an
    " attribute must not be able to close it.
    cl_abap_unit_assert=>assert_equals(
        exp = `Tom &amp; Jerry &lt;b&gt; said &quot;it&#39;s fine&quot;`
        act = /z2ui5/cl_ui5_util_context=>c_escape_html( `Tom & Jerry <b> said "it's fine"` ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `nothing to escape`
        act = /z2ui5/cl_ui5_util_context=>c_escape_html( `nothing to escape` ) ).

  ENDMETHOD.

  METHOD test_trim_spaces.

    cl_abap_unit_assert=>assert_equals( exp = `abc`
                                        act = /z2ui5/cl_ui5_util_context=>c_trim( `   abc   ` ) ).

  ENDMETHOD.

  METHOD test_trim_tabs.

    " leading and trailing tabs are trimmed as well - a value pasted from a
    " spreadsheet arrives tab-padded and must not keep the padding
    DATA lv_val TYPE string.

    lv_val = |{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }abc| &&
             /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab.

    cl_abap_unit_assert=>assert_equals( exp = `abc`
                                        act = /z2ui5/cl_ui5_util_context=>c_trim( lv_val ) ).

  ENDMETHOD.

  METHOD test_trim_inner_kept.

    " only the edges are trimmed, inner whitespace is data
    cl_abap_unit_assert=>assert_equals( exp = `a b`
                                        act = /z2ui5/cl_ui5_util_context=>c_trim( ` a b ` ) ).

  ENDMETHOD.

  METHOD test_trim_case.

    cl_abap_unit_assert=>assert_equals( exp = `ABC`
                                        act = /z2ui5/cl_ui5_util_context=>c_trim_upper( ` aBc ` ) ).

    cl_abap_unit_assert=>assert_equals( exp = `abc`
                                        act = /z2ui5/cl_ui5_util_context=>c_trim_lower( ` aBc ` ) ).

  ENDMETHOD.

  METHOD test_url_create.

    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.

    lt_params = VALUE #( ( n = `a` v = `1` )
                         ( n = `b` v = `2` ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `a=1&b=2`
        act = /z2ui5/cl_ui5_util_context=>url_param_create_url( lt_params ) ).

  ENDMETHOD.

  METHOD test_url_create_empty.

    " no parameters must produce an empty string, not a stray separator
    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.

    cl_abap_unit_assert=>assert_equals(
        exp = ``
        act = /z2ui5/cl_ui5_util_context=>url_param_create_url( lt_params ) ).

  ENDMETHOD.

  METHOD test_url_roundtrip.

    " parsing a query string and rebuilding it has to be stable - the phantom
    " nameless row that once leaked out as `=&` broke exactly this
    DATA(lt_params) = /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?a=1&b=2` ).

    cl_abap_unit_assert=>assert_equals(
        exp = `a=1&b=2`
        act = /z2ui5/cl_ui5_util_context=>url_param_create_url( lt_params ) ).

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_rtti DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_s_row,
        name TYPE string,
        city TYPE string,
      END OF ty_s_row.

    " a structure with an include, for the component expansion: the
    " include's own components are expanded in place of the include entry
    TYPES BEGIN OF ty_s_incl.
    TYPES name TYPE string.
    TYPES city TYPE string.
    TYPES END OF ty_s_incl.
    TYPES BEGIN OF ty_s_with_incl.
    INCLUDE TYPE ty_s_incl.
    TYPES zip TYPE string.
    TYPES END OF ty_s_with_incl.

    " the same include renamed with a suffix. One level only: a suffix
    " inside a suffixed include chains on a system, but the transpiled
    " runtime's structdescr does not model the nesting
    TYPES BEGIN OF ty_s_with_suffix.
    TYPES id TYPE string.
    INCLUDE TYPE ty_s_incl AS inner RENAMING WITH SUFFIX _in.
    TYPES zip TYPE string.
    TYPES END OF ty_s_with_suffix.

    METHODS test_attri_include    FOR TESTING RAISING cx_static_check.
    METHODS test_attri_include_suffix FOR TESTING RAISING cx_static_check.
    METHODS test_check_clike     FOR TESTING RAISING cx_static_check.
    METHODS test_printable_decfloat FOR TESTING RAISING cx_static_check.
    METHODS test_printable_xstring  FOR TESTING RAISING cx_static_check.
    METHODS test_same_type          FOR TESTING RAISING cx_static_check.
    METHODS test_srtti_pair_roundtrip FOR TESTING RAISING cx_static_check.
    METHODS test_html_get_plain FOR TESTING RAISING cx_static_check.
    METHODS test_html_check FOR TESTING RAISING cx_static_check.
    METHODS test_check_ref_data  FOR TESTING RAISING cx_static_check.
    METHODS test_bound_not_init  FOR TESTING RAISING cx_static_check.
    METHODS test_error_attributes FOR TESTING RAISING cx_static_check.
    METHODS test_error_unbound    FOR TESTING RAISING cx_static_check.

ENDCLASS.


" an exception with attributes of its own - the public printable one is what
" the error dump shows, the table and the private one are not
CLASS ltcl_rtti_cx DEFINITION FINAL INHERITING FROM cx_static_check.
  PUBLIC SECTION.
    DATA mv_detail TYPE string.
    DATA mv_empty  TYPE string ##NEEDED.
    DATA mt_rows   TYPE string_table ##NEEDED.
    METHODS constructor
      IMPORTING
        detail TYPE string.
  PROTECTED SECTION.
  PRIVATE SECTION.
    DATA mv_secret TYPE string.
ENDCLASS.

CLASS ltcl_rtti_cx IMPLEMENTATION.
  METHOD constructor ##ADT_SUPPRESS_GENERATION.
    super->constructor( ).
    mv_detail = detail.
    mv_secret = `secret`.
    INSERT `row` INTO TABLE mt_rows.
  ENDMETHOD.
ENDCLASS.


CLASS /z2ui5/cl_ui5_util_context DEFINITION LOCAL FRIENDS ltcl_rtti.


CLASS ltcl_rtti IMPLEMENTATION.

  METHOD test_attri_include.

    " the include is expanded into its own components, in place, and the
    " components after it follow - rtti_get_t_attri_by_include must not
    " re-describe the include by its absolute name, which a local type
    " like this one need not resolve; the descriptor the component carries
    " is the include's own
    DATA ls_with_incl TYPE ty_s_with_incl.

    DATA(lt_comp) = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( ls_with_incl ).

    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lt_comp ) ).
    cl_abap_unit_assert=>assert_equals( exp = `NAME`
                                        act = lt_comp[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `CITY`
                                        act = lt_comp[ 2 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `ZIP`
                                        act = lt_comp[ 3 ]-name ).
    " no include entry survives the expansion
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lt_comp[ as_include = abap_true ] ) ) ).

  ENDMETHOD.

  METHOD test_attri_include_suffix.

    " RENAMING WITH SUFFIX names the components <name><suffix> on the
    " structure - an expansion reporting the bare include names would make
    " every binding path built from them (srv_model diss_struc,
    " srv_bind bind_tab_cell) name a component that does not exist
    DATA ls_struc TYPE ty_s_with_suffix.

    DATA(lt_comp) = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( ls_struc ).

    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = lines( lt_comp ) ).
    cl_abap_unit_assert=>assert_equals( exp = `ID`
                                        act = lt_comp[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `NAME_IN`
                                        act = lt_comp[ 2 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `CITY_IN`
                                        act = lt_comp[ 3 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `ZIP`
                                        act = lt_comp[ 4 ]-name ).

    " every reported name is a component the structure really has
    LOOP AT lt_comp REFERENCE INTO DATA(lr_comp).
      ASSIGN COMPONENT lr_comp->name OF STRUCTURE ls_struc TO FIELD-SYMBOL(<lv_field>) ##NEEDED.
      cl_abap_unit_assert=>assert_subrc( exp = 0 ).
    ENDLOOP.

  ENDMETHOD.

  METHOD test_html_get_plain.

    " tags become blanks, entities their characters, an unclosed tag takes
    " the rest with it - the contract the one-pass rewrite has to keep
    cl_abap_unit_assert=>assert_equals(
        exp = `a b`
        act = /z2ui5/cl_ui5_util_context=>html_get_plain( `<td>a</td><td>b</td>` ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `x < y & z`
        act = /z2ui5/cl_ui5_util_context=>html_get_plain( `<p>x &lt; y &amp; z</p>` ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `a`
        act = /z2ui5/cl_ui5_util_context=>html_get_plain( `a <b` ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `plain`
        act = /z2ui5/cl_ui5_util_context=>html_get_plain( `plain` ) ).
    " a `<` of the text is no tag: neither the text up to the next tag
    " nor the rest of it goes
    cl_abap_unit_assert=>assert_equals(
        exp = `1 < 2 3`
        act = /z2ui5/cl_ui5_util_context=>html_get_plain( `1 < 2<br>3` ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `a < b > c`
        act = /z2ui5/cl_ui5_util_context=>html_get_plain( `a < b > c` ) ).
    " the two entities c_escape_html writes for the quotes, and `&amp;` last:
    " an escaped entity is text
    cl_abap_unit_assert=>assert_equals(
        exp = `"a" isn't`
        act = /z2ui5/cl_ui5_util_context=>html_get_plain( `<p>&quot;a&quot; isn&#39;t</p>` ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `&quot;`
        act = /z2ui5/cl_ui5_util_context=>html_get_plain( `<p>&amp;quot;</p>` ) ).

  ENDMETHOD.

  METHOD test_html_check.

    " markup: a closing tag or one of the void elements, in any case
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>html_check( `<p>a</p>` ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>html_check( `a</DIV>` ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>html_check( `a<br>b` ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>html_check( `a<BR/>b` ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>html_check( `a<br />b` ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>html_check( `<hr>` ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>html_check( `<img src="x.png">` ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>html_check( `a<br` ) ).
    " a business text whose placeholder only starts like one is no markup
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>html_check( `Amount <Gross> missing` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>html_check( `8 <hrs> left` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>html_check( `<image_id> missing` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>html_check( `1 < 2` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>html_check( `plain` ) ).

  ENDMETHOD.

  METHOD test_srtti_pair_roundtrip.

    " type and data as two documents: neither carries the other, and the
    " pair parses back into the same table - the combined document is the
    " legacy draft shape, which xml_srtti_parse still reads
    FIELD-SYMBOLS <tab>  TYPE STANDARD TABLE.
    FIELD-SYMBOLS <back> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>  TYPE any.
    FIELD-SYMBOLS <col>  TYPE any.
    DATA lv_col   TYPE string.
    DATA lv_type  TYPE string.
    DATA lv_data  TYPE string.

    " a runtime-built line type, like a table an app creates dynamically
    DATA(lt_comp) = VALUE cl_abap_structdescr=>component_table(
        ( name = `COL1` type = CAST #( cl_abap_datadescr=>describe_by_data( lv_col ) ) ) ).
    DATA(lo_tab) = cl_abap_tabledescr=>create( p_line_type  = cl_abap_structdescr=>create( lt_comp )
                                               p_table_kind = cl_abap_tabledescr=>tablekind_std ).
    DATA lr_tab TYPE REF TO data.
    CREATE DATA lr_tab TYPE HANDLE lo_tab.
    ASSIGN lr_tab->* TO <tab>.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    ASSIGN COMPONENT `COL1` OF STRUCTURE <row> TO <col>.
    cl_abap_unit_assert=>assert_subrc( ).
    <col> = `payload-value`.

    /z2ui5/cl_ui5_util_context=>xml_srtti_stringify_pair( EXPORTING data    = <tab>
                                                         IMPORTING ev_type = lv_type
                                                                   ev_data = lv_data ).
    cl_abap_unit_assert=>assert_not_initial( lv_type ).
    cl_abap_unit_assert=>assert_not_initial( lv_data ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_type CS `payload-value` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_data CS `payload-value` ) ).

    DATA(lr_back) = /z2ui5/cl_ui5_util_context=>xml_srtti_parse_pair( iv_type = lv_type
                                                                     iv_data = lv_data ).
    ASSIGN lr_back->* TO <back>.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <back> ) ).
    ASSIGN <back>[ 1 ] TO <row>.
    cl_abap_unit_assert=>assert_subrc( ).
    ASSIGN COMPONENT `COL1` OF STRUCTURE <row> TO <col>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `payload-value`
                                        act = <col> ).

  ENDMETHOD.

  METHOD test_printable_decfloat.

    " decfloat16/34 are numbers like i, p and f: printable in an exception's
    " attribute dump and as a message box headline, not a fall-through of
    " the CASE that renders as UNKNOWN_ERROR / a `Data` headline.
    " Only the 34-digit kind here: the NodeJS runtime has no decfloat16
    " type, the production CASE names both
    DATA lv_d34 TYPE decfloat34 VALUE '2.25'.

    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_printable( lv_d34 ) ).

  ENDMETHOD.

  METHOD test_printable_xstring.

    " both byte-like kinds render as their hex digits: an xstring handed to
    " the framework exception as its text was UNKNOWN_ERROR, a fixed-length
    " x beside it was not
    DATA lv_xstring TYPE xstring.
    DATA lv_hex     TYPE x LENGTH 2.
    lv_xstring = `0AFF`.

    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_printable( lv_xstring ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_printable( lv_hex ) ).

  ENDMETHOD.

  METHOD test_same_type.

    DATA lr_int    TYPE REF TO data.
    DATA lr_int2   TYPE REF TO data.
    DATA lr_string TYPE REF TO data.
    DATA lr_tab    TYPE REF TO data.
    DATA lr_none   TYPE REF TO data.

    CREATE DATA lr_int TYPE i.
    CREATE DATA lr_int2 TYPE i.
    CREATE DATA lr_string TYPE string.
    CREATE DATA lr_tab TYPE string_table.

    cl_abap_unit_assert=>assert_true(
        /z2ui5/cl_ui5_util_context=>rtti_check_same_type( a = lr_int
                                                         b = lr_int2 ) ).
    cl_abap_unit_assert=>assert_false(
        /z2ui5/cl_ui5_util_context=>rtti_check_same_type( a = lr_int
                                                         b = lr_string ) ).
    cl_abap_unit_assert=>assert_false(
        /z2ui5/cl_ui5_util_context=>rtti_check_same_type( a = lr_tab
                                                         b = lr_string ) ).
    " a reference that is not bound has no type to be the same
    cl_abap_unit_assert=>assert_false(
        /z2ui5/cl_ui5_util_context=>rtti_check_same_type( a = lr_int
                                                         b = lr_none ) ).

  ENDMETHOD.

  METHOD test_check_clike.

    DATA lv_int  TYPE i VALUE 5.
    DATA lv_char TYPE c LENGTH 4.
    DATA lv_numc TYPE n LENGTH 4.
    DATA lv_date TYPE d.
    DATA ls_row  TYPE ty_s_row.

    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_clike( `abc` ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_clike( lv_char ) ).
    " n, d and t are character-like too and must be accepted
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_clike( lv_numc ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_clike( lv_date ) ).

    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_clike( lv_int ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_clike( ls_row ) ).

  ENDMETHOD.

  METHOD test_check_ref_data.

    DATA lr_data TYPE REF TO data.

    CREATE DATA lr_data TYPE string.

    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_ref_data( lr_data ) ).

    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_ref_data( `abc` ) ).

  ENDMETHOD.

  METHOD test_bound_not_init.

    " unbound, bound-but-initial and bound-with-value are three distinct
    " states; only the last one may report true
    DATA lr_unbound TYPE REF TO data.
    DATA lr_initial TYPE REF TO data.
    DATA lr_filled  TYPE REF TO data.
    FIELD-SYMBOLS <val> TYPE string.

    CREATE DATA lr_initial TYPE string.

    CREATE DATA lr_filled TYPE string.
    ASSIGN lr_filled->* TO <val>.
    <val> = `x`.

    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>check_bound_a_not_initial( lr_unbound ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>check_bound_a_not_initial( lr_initial ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>check_bound_a_not_initial( lr_filled ) ).

  ENDMETHOD.

  METHOD test_error_attributes.

    " the attributes of an exception, as name/value pairs for the error
    " popup: public, printable and filled - the table, the private one and
    " cx_root's own bookkeeping (PREVIOUS, TEXTID, ...) stay out
    DATA lx TYPE REF TO cx_root.
    TRY.
        RAISE EXCEPTION TYPE ltcl_rtti_cx
          EXPORTING
            detail = `  the detail  `.
      CATCH cx_root INTO lx ##NO_HANDLER.
    ENDTRY.

    DATA(lt_attri) = /z2ui5/cl_ui5_util_context=>error_get_attributes( lx ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_attri ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_DETAIL`
                                        act = lt_attri[ 1 ]-n ).
    cl_abap_unit_assert=>assert_equals( exp = `the detail`
                                        act = lt_attri[ 1 ]-v ).

  ENDMETHOD.

  METHOD test_error_unbound.

    " no exception, no attributes and no position - both answer nothing
    DATA lx TYPE REF TO cx_root.

    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>error_get_attributes( lx ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>error_get_source_position( lx ) ).

  ENDMETHOD.

ENDCLASS.


" an exception whose text comes from get_text( ) and that has public
" attributes named like message parts - filled or not
CLASS ltcl_msg_cx DEFINITION FINAL INHERITING FROM cx_static_check.
  PUBLIC SECTION.
    DATA text TYPE string.
    DATA type TYPE string.
    METHODS if_message~get_text REDEFINITION.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_msg_cx_const DEFINITION FINAL INHERITING FROM cx_static_check.
  PUBLIC SECTION.
    CONSTANTS type TYPE string VALUE `BAPI`.
    CONSTANTS text TYPE string VALUE `a constant`.
    METHODS if_message~get_text REDEFINITION.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_msg_cx_const IMPLEMENTATION.
  METHOD if_message~get_text.
    result = `the text of get_text`.
  ENDMETHOD.
ENDCLASS.

CLASS ltcl_msg_cx IMPLEMENTATION.
  METHOD if_message~get_text.
    result = `the text of get_text`.
  ENDMETHOD.
ENDCLASS.


CLASS ltcl_msg DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    METHODS test_msg_type_mapping FOR TESTING RAISING cx_static_check.
    " an exception's empty public attribute does not take its text away
    METHODS test_msg_cx_empty_attri   FOR TESTING RAISING cx_static_check.
    " and a constant of its class is no part of the message
    METHODS test_msg_cx_constant      FOR TESTING RAISING cx_static_check.
    " what msg_get_internal does with a STRUCTURE the caller handed in
    METHODS test_msg_initial_struct   FOR TESTING RAISING cx_static_check.
    METHODS test_msg_item_component   FOR TESTING RAISING cx_static_check.
    METHODS test_msg_id_without_text  FOR TESTING RAISING cx_static_check.
    METHODS test_msg_mesg_shape       FOR TESTING RAISING cx_static_check.

ENDCLASS.


CLASS ltcl_msg IMPLEMENTATION.

  METHOD test_msg_cx_constant.

    DATA(lt_msg) = /z2ui5/cl_ui5_util_context=>msg_get_t( NEW ltcl_msg_cx_const( ) ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = lt_msg[ 1 ]-type ).
    cl_abap_unit_assert=>assert_equals( exp = `the text of get_text`
                                        act = lt_msg[ 1 ]-text ).
    cl_abap_unit_assert=>assert_differs( exp = ltcl_msg_cx_const=>type
                                         act = lt_msg[ 1 ]-type ).
    cl_abap_unit_assert=>assert_differs( exp = ltcl_msg_cx_const=>text
                                         act = lt_msg[ 1 ]-text ).

  ENDMETHOD.

  METHOD test_msg_cx_empty_attri.

    " TEXT and TYPE are public attributes the class does not fill: the
    " message keeps what the exception itself says - it was an entry with
    " neither a text nor a type, a message box with nothing in it
    DATA(lx) = NEW ltcl_msg_cx( ).
    DATA(lt_msg) = /z2ui5/cl_ui5_util_context=>msg_get_t( lx ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    cl_abap_unit_assert=>assert_equals( exp = `the text of get_text`
                                        act = lt_msg[ 1 ]-text ).
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = lt_msg[ 1 ]-type ).

    " an attribute that IS filled still says it over the exception's own
    lx->text = `the attribute's text`.
    lx->type = `W`.
    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( lx ).

    cl_abap_unit_assert=>assert_equals( exp = `the attribute's text`
                                        act = lt_msg[ 1 ]-text ).
    cl_abap_unit_assert=>assert_equals( exp = `W`
                                        act = lt_msg[ 1 ]-type ).

  ENDMETHOD.

  METHOD test_msg_initial_struct.

    " an all-initial structure carries no message, and says so by answering
    " NOTHING rather than one blank entry - the caller (message_box_display)
    " then falls back to the DATA renderer, which is the documented answer
    " for "nothing in here is a message"
    TYPES:
      BEGIN OF ty_s_msg_like,
        id   TYPE string,
        text TYPE string,
      END OF ty_s_msg_like.

    DATA(ls_empty) = VALUE ty_s_msg_like( ).

    cl_abap_unit_assert=>assert_initial(
        /z2ui5/cl_ui5_util_context=>msg_get_t( ls_empty ) ).

  ENDMETHOD.

  METHOD test_msg_item_component.

    " a component called ITEM is the BAPI shape: the messages are IN it, and
    " the structure around it is an envelope. So the walk hands ITEM on and
    " RETURNS - the envelope's own components are not mapped, which is what
    " keeps a TYPE or ID sitting next to ITEM out of the nested messages
    TYPES:
      BEGIN OF ty_s_item,
        type    TYPE c LENGTH 1,
        message TYPE string,
      END OF ty_s_item.
    TYPES ty_t_item TYPE STANDARD TABLE OF ty_s_item WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_s_envelope,
        type TYPE c LENGTH 1,
        item TYPE ty_t_item,
      END OF ty_s_envelope.

    DATA ls_env TYPE ty_s_envelope.
    " the envelope's own type says Success and must NOT reach the messages
    ls_env-type = `S`.
    INSERT VALUE #( type    = `E`
                    message = `first` ) INTO TABLE ls_env-item.
    INSERT VALUE #( type    = `W`
                    message = `second` ) INTO TABLE ls_env-item.

    DATA(lt_msg) = /z2ui5/cl_ui5_util_context=>msg_get_t( ls_env ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_msg ) ).
    cl_abap_unit_assert=>assert_equals( exp = `first`
                                        act = lt_msg[ 1 ]-text ).
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = lt_msg[ 1 ]-type ).
    cl_abap_unit_assert=>assert_equals( exp = `second`
                                        act = lt_msg[ 2 ]-text ).
    cl_abap_unit_assert=>assert_equals( exp = `W`
                                        act = lt_msg[ 2 ]-type ).

  ENDMETHOD.

  METHOD test_msg_mesg_shape.

    " MESG names the message class ARBGB and the number TXTNR
    TYPES:
      BEGIN OF ty_s_mesg,
        msgty TYPE c LENGTH 1,
        arbgb TYPE c LENGTH 20,
        txtnr TYPE c LENGTH 3,
        text  TYPE c LENGTH 73,
      END OF ty_s_mesg.

    DATA(ls_mesg) = VALUE ty_s_mesg( msgty = `W`
                                     arbgb = `VL`
                                     txtnr = `042`
                                     text  = `a warning` ).

    DATA(lt_msg) = /z2ui5/cl_ui5_util_context=>msg_get_t( ls_mesg ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    cl_abap_unit_assert=>assert_equals( exp = `W`
                                        act = lt_msg[ 1 ]-type ).
    cl_abap_unit_assert=>assert_equals( exp = `VL`
                                        act = lt_msg[ 1 ]-id ).
    cl_abap_unit_assert=>assert_equals( exp = `042`
                                        act = lt_msg[ 1 ]-no ).
    cl_abap_unit_assert=>assert_equals( exp = `a warning`
                                        act = lt_msg[ 1 ]-text ).

  ENDMETHOD.

  METHOD test_msg_id_without_text.

    " the T100 shape: a structure that names a message by ID and NUMBER and
    " carries no TEXT. The walk assembles the text from the message class
    " rather than handing the caller a blank box - and the ID is upper-cased
    " first, because a lower-case one finds nothing
    TYPES:
      BEGIN OF ty_s_t100,
        id         TYPE string,
        number     TYPE n LENGTH 3,
        type       TYPE c LENGTH 1,
        message_v1 TYPE string,
      END OF ty_s_t100.

    DATA(ls_t100) = VALUE ty_s_t100( id         = `z2ui5_test`
                                     number     = '001'
                                     type       = `E`
                                     message_v1 = `4711` ).

    DATA(lt_msg) = /z2ui5/cl_ui5_util_context=>msg_get_t( ls_t100 ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    " the parts the walk mapped by name, whatever the message class says
    cl_abap_unit_assert=>assert_equals( exp = `Z2UI5_TEST`
                                        act = lt_msg[ 1 ]-id ).
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = lt_msg[ 1 ]-type ).
    cl_abap_unit_assert=>assert_equals( exp = `4711`
                                        act = lt_msg[ 1 ]-v1 ).
    " and a text was assembled rather than left blank
    cl_abap_unit_assert=>assert_not_initial( lt_msg[ 1 ]-text ).

  ENDMETHOD.

  METHOD test_msg_type_mapping.

    " E and the two types above it (A abort, X exit) are errors; anything
    " that is not E/A/X/S/W falls back to Information - the UI5 MessageBox
    " has no other state to render
    cl_abap_unit_assert=>assert_equals( exp = `Error`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( `E` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Error`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( `A` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Error`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( `X` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Success`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( `S` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Warning`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( `W` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Information`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( `I` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Information`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( `Z` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Information`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( `` ) ).

  ENDMETHOD.

ENDCLASS.


" These methods are PROTECTED - they are internals of box_resolve's path, not
" API - so the test class needs friendship. abaplint's check_syntax reports
" the call without it; the transpiler and the unit runner do not enforce
" visibility, so the unit run alone would not.
CLASS ltcl_msg_rap DEFINITION DEFERRED.
CLASS /z2ui5/cl_ui5_util_context DEFINITION LOCAL FRIENDS ltcl_msg_rap.

" The RAP/message extraction family (msg_get_rap*, check_is_rap_struct).
"
" AGENTS.md names this class as the engine's real coverage gap - 35% of 3,175
" lines - and this block is the part of it that needs no system at all: it
" walks structures built from locally declared types, so it runs under the
" transpiler like any other test. It is also on a production path every app
" reaches, since client->message_box_display( ) over a BAPIRET2 or RAP result
" comes through z2ui5_cl_ui5_srv_message=>box_resolve into exactly these methods.
CLASS ltcl_msg_rap DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_s_plain,
        name TYPE string,
        city TYPE string,
      END OF ty_s_plain.

    METHODS test_fail_text_known      FOR TESTING RAISING cx_static_check.
    METHODS test_fail_text_unknown    FOR TESTING RAISING cx_static_check.
    METHODS test_fail_text_all_causes FOR TESTING RAISING cx_static_check.
    METHODS test_is_rap_struct_plain  FOR TESTING RAISING cx_static_check.
    METHODS test_rap_fail_rows        FOR TESTING RAISING cx_static_check.
    METHODS test_rap_msg_row          FOR TESTING RAISING cx_static_check.
    METHODS test_rap_not_a_struct     FOR TESTING RAISING cx_static_check.

    " a RAP-shaped `failed` structure built at runtime - component names
    " with % cannot be declared statically. One entity table BOOKINGS whose
    " row carries %FAIL-CAUSE, %PID, %CID and a %TKY key
    METHODS failed_bookings
      RETURNING
        VALUE(result) TYPE REF TO data.


ENDCLASS.


CLASS ltcl_msg_rap IMPLEMENTATION.

  METHOD test_fail_text_known.

    " the cause codes are the base values of IF_ABAP_BEHV=>T_FAIL_CAUSE, a
    " RAP contract, so the mapping is asserted by value
    cl_abap_unit_assert=>assert_equals( exp = `Entity not found`
                                        act = /z2ui5/cl_ui5_util_context=>msg_get_rap_fail_text( 404 ) ).

    cl_abap_unit_assert=>assert_equals( exp = `Authorization failure`
                                        act = /z2ui5/cl_ui5_util_context=>msg_get_rap_fail_text( 401 ) ).

    cl_abap_unit_assert=>assert_equals( exp = `Entity is read-only`
                                        act = /z2ui5/cl_ui5_util_context=>msg_get_rap_fail_text( 4222 ) ).

  ENDMETHOD.

  METHOD test_fail_text_unknown.

    " an unmapped cause still says something useful AND keeps the number, so
    " a code the framework does not know yet can still be looked up
    DATA(lv_text) = /z2ui5/cl_ui5_util_context=>msg_get_rap_fail_text( 99 ).

    cl_abap_unit_assert=>assert_char_cp( exp = `*99*`
                                         act = lv_text ).

    cl_abap_unit_assert=>assert_char_cp( exp = `*Operation failed*`
                                         act = lv_text ).

  ENDMETHOD.

  METHOD test_fail_text_all_causes.

    " every cause of IF_ABAP_BEHV=>T_FAIL_CAUSE, by name, maps to its base
    " value and renders a text that is not the fallback - one assert over
    " both SWITCHes, so a branch dropped by an edit shows
    DATA lt_name TYPE string_table.
    lt_name = VALUE #( ( `UNSPECIFIC` ) ( `UNAUTHORIZED` ) ( `NOT_FOUND` ) ( `CONFLICT` )
                       ( `LOCKED` ) ( `DEPENDENCY` ) ( `NOT_IMPLEMENTED` ) ( `DISABLED` )
                       ( `READONLY` ) ).

    LOOP AT lt_name INTO DATA(lv_name).
      DATA(lv_cause) = /z2ui5/cl_ui5_util_context=>msg_get_rap_cause_value( lv_name ).

      cl_abap_unit_assert=>assert_false(
          act = xsdbool( lv_cause < 0 )
          msg = |cause { lv_name } has no base value| ).

      DATA(lv_text) = /z2ui5/cl_ui5_util_context=>msg_get_rap_fail_text( lv_cause ).

      cl_abap_unit_assert=>assert_false(
          act = xsdbool( lv_text CS `cause code` )
          msg = |cause { lv_name } fell through to the ELSE branch| ).
    ENDLOOP.

    cl_abap_unit_assert=>assert_equals( exp = -1
                                        act = /z2ui5/cl_ui5_util_context=>msg_get_rap_cause_value( `NO_SUCH_CAUSE` ) ).

  ENDMETHOD.

  METHOD test_is_rap_struct_plain.

    " a structure with no %MSG / %FAIL / %OTHER component and no message table
    " is not RAP-shaped: box_resolve has to fall through to the plain path
    DATA(ls_plain) = VALUE ty_s_plain( name = `Ada`
                                       city = `London` ).

    cl_abap_unit_assert=>assert_equals(
        exp = abap_false
        act = /z2ui5/cl_ui5_util_context=>check_is_rap_struct( ls_plain ) ).

  ENDMETHOD.

  METHOD failed_bookings.

    DATA lo_str   TYPE REF TO cl_abap_elemdescr.
    DATA lo_key   TYPE REF TO cl_abap_structdescr.
    DATA lo_fail  TYPE REF TO cl_abap_structdescr.
    DATA lo_row   TYPE REF TO cl_abap_structdescr.
    DATA lo_rows  TYPE REF TO cl_abap_tabledescr.
    DATA lo_top   TYPE REF TO cl_abap_structdescr.
    DATA lt_comp  TYPE cl_abap_structdescr=>component_table.

    FIELD-SYMBOLS <failed> TYPE any.
    FIELD-SYMBOLS <tab>    TYPE ANY TABLE.
    FIELD-SYMBOLS <ftab>   TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>    TYPE any.
    FIELD-SYMBOLS <comp>   TYPE any.

    lo_str = cl_abap_elemdescr=>get_string( ).

    lo_key  = cl_abap_structdescr=>create( VALUE #( ( name = `PRODUCT_ID` type = lo_str ) ) ).
    lo_fail = cl_abap_structdescr=>create( VALUE #( ( name = `CAUSE` type = cl_abap_elemdescr=>get_i( ) ) ) ).

    lt_comp = VALUE #( ( name = `%FAIL` type = lo_fail )
                       ( name = `%TKY`  type = lo_key )
                       ( name = `%PID`  type = lo_str )
                       ( name = `%CID`  type = lo_str ) ).
    lo_row  = cl_abap_structdescr=>create( lt_comp ).
    lo_rows = cl_abap_tabledescr=>create( lo_row ).
    lo_top  = cl_abap_structdescr=>create( VALUE #( ( name = `BOOKINGS` type = lo_rows ) ) ).

    CREATE DATA result TYPE HANDLE lo_top.
    ASSIGN result->* TO <failed>.
    ASSIGN COMPONENT `BOOKINGS` OF STRUCTURE <failed> TO <tab>.
    cl_abap_unit_assert=>assert_subrc( ).
    ASSIGN <tab> TO <ftab>.
    INSERT INITIAL LINE INTO TABLE <ftab> ASSIGNING <row>.

    ASSIGN COMPONENT `%FAIL-CAUSE` OF STRUCTURE <row> TO <comp>.
    cl_abap_unit_assert=>assert_subrc( ).
    <comp> = 423.
    ASSIGN COMPONENT `%PID` OF STRUCTURE <row> TO <comp>.
    cl_abap_unit_assert=>assert_subrc( ).
    <comp> = `pid-1`.
    ASSIGN COMPONENT `%CID` OF STRUCTURE <row> TO <comp>.
    cl_abap_unit_assert=>assert_subrc( ).
    <comp> = `cid-1`.
    ASSIGN COMPONENT `%TKY-PRODUCT_ID` OF STRUCTURE <row> TO <comp>.
    cl_abap_unit_assert=>assert_subrc( ).
    <comp> = `4711`.

  ENDMETHOD.

  METHOD test_rap_fail_rows.

    " the `failed` response of a RAP call: one message per failed row, the
    " cause mapped to its text, the entity named in front
    FIELD-SYMBOLS <failed> TYPE any.
    DATA(lr_failed) = failed_bookings( ).
    ASSIGN lr_failed->* TO <failed>.

    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = /z2ui5/cl_ui5_util_context=>check_is_rap_struct( <failed> ) ).

    DATA(lt_msg) = /z2ui5/cl_ui5_util_context=>msg_get_rap( <failed> ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    DATA(ls_msg) = lt_msg[ 1 ].
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = ls_msg-type ).
    cl_abap_unit_assert=>assert_equals( exp = `BOOKINGS: Entity is locked`
                                        act = ls_msg-text ).
    " marked as a RAP message - what text_default reads it by
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = ls_msg-is_rap ).

    " the same rows through the generic door every popup takes
    DATA(lt_any) = /z2ui5/cl_ui5_util_context=>msg_get_t( <failed> ).
    cl_abap_unit_assert=>assert_equals( exp = ls_msg-text
                                        act = lt_any[ 1 ]-text ).

  ENDMETHOD.

  METHOD test_rap_msg_row.

    " the `reported` response: a row whose %MSG holds the message object -
    " its text is the message, the row's meta travels with it. The reference
    " component is built from cl_abap_refdescr=>create( )
    DATA lo_str  TYPE REF TO cl_abap_elemdescr.
    DATA lo_ref  TYPE REF TO cl_abap_refdescr.
    DATA lo_row  TYPE REF TO cl_abap_structdescr.
    DATA lo_rows TYPE REF TO cl_abap_tabledescr.
    DATA lo_top  TYPE REF TO cl_abap_structdescr.
    DATA lr_data TYPE REF TO data.
    DATA lx      TYPE REF TO cx_root.

    FIELD-SYMBOLS <reported> TYPE any.
    FIELD-SYMBOLS <tab>      TYPE ANY TABLE.
    FIELD-SYMBOLS <ftab>     TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>      TYPE any.
    FIELD-SYMBOLS <comp>     TYPE any.

    lo_str = cl_abap_elemdescr=>get_string( ).
    lo_ref = cl_abap_refdescr=>create(
      CAST cl_abap_classdescr( cl_abap_typedescr=>describe_by_name( `CX_ROOT` ) ) ).
    lo_row  = cl_abap_structdescr=>create( VALUE #( ( name = `%MSG` type = lo_ref )
                                                    ( name = `%PID` type = lo_str ) ) ).
    lo_rows = cl_abap_tabledescr=>create( lo_row ).
    lo_top  = cl_abap_structdescr=>create( VALUE #( ( name = `BOOKINGS` type = lo_rows ) ) ).

    CREATE DATA lr_data TYPE HANDLE lo_top.
    ASSIGN lr_data->* TO <reported>.
    ASSIGN COMPONENT `BOOKINGS` OF STRUCTURE <reported> TO <tab>.
    cl_abap_unit_assert=>assert_subrc( ).
    ASSIGN <tab> TO <ftab>.
    INSERT INITIAL LINE INTO TABLE <ftab> ASSIGNING <row>.

    TRY.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = `booking date in the past`.
      CATCH cx_root INTO lx ##NO_HANDLER.
    ENDTRY.
    ASSIGN COMPONENT `%MSG` OF STRUCTURE <row> TO <comp>.
    cl_abap_unit_assert=>assert_subrc( ).
    <comp> ?= lx.
    ASSIGN COMPONENT `%PID` OF STRUCTURE <row> TO <comp>.
    cl_abap_unit_assert=>assert_subrc( ).
    <comp> = `pid-9`.

    DATA(lt_msg) = /z2ui5/cl_ui5_util_context=>msg_get_rap( <reported> ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*booking date in the past*`
                                         act = lt_msg[ 1 ]-text ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lt_msg[ 1 ]-is_rap ).

  ENDMETHOD.

  METHOD test_rap_not_a_struct.

    " msg_get_rap on something that is not a structure answers nothing -
    " it is called on whatever box_resolve decided was RAP-shaped
    DATA(lv_text) = `plain text`.
    DATA lt_lines TYPE string_table.

    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>msg_get_rap( lv_text ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>msg_get_rap( lt_lines ) ).

  ENDMETHOD.

ENDCLASS.


" The generic renderer behind client->message_box_display( ): what an app
" throws in that is NOT a message. Every case here must reach the box as
" something - not as a blank popup, or no popup.
CLASS ltcl_data_box DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_s_row,
        carrid TYPE string,
        seats  TYPE i,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_s_node,
        name  TYPE string,
        nodes TYPE ty_t_row,
      END OF ty_s_node.

    METHODS test_text_plain      FOR TESTING RAISING cx_static_check.
    METHODS test_text_html       FOR TESTING RAISING cx_static_check.
    METHODS test_number          FOR TESTING RAISING cx_static_check.
    METHODS test_table           FOR TESTING RAISING cx_static_check.
    METHODS test_tree            FOR TESTING RAISING cx_static_check.
    METHODS test_empty_table     FOR TESTING RAISING cx_static_check.
    METHODS test_escapes_markup  FOR TESTING RAISING cx_static_check.
    METHODS test_row_limit       FOR TESTING RAISING cx_static_check.
    METHODS test_object          FOR TESTING RAISING cx_static_check.
    METHODS test_exception       FOR TESTING RAISING cx_static_check.
    METHODS test_data_ref        FOR TESTING RAISING cx_static_check.
    METHODS test_unbound_refs    FOR TESTING RAISING cx_static_check.
    METHODS test_depth_limit     FOR TESTING RAISING cx_static_check.

ENDCLASS.


" an object an app might hand to message_box_display( ) - two public
" attributes, one class attribute and one constant that must not render
CLASS ltcl_data_box_obj DEFINITION FINAL.
  PUBLIC SECTION.
    CONSTANTS cv_kind TYPE string VALUE `constant` ##NEEDED.
    CLASS-DATA gv_shared TYPE string VALUE `class-wide` ##NEEDED.
    DATA mv_name TYPE string VALUE `Ada` ##NEEDED.
    DATA mv_year TYPE i VALUE 1815 ##NEEDED.
  PROTECTED SECTION.
  PRIVATE SECTION.
    DATA mv_hidden TYPE string VALUE `private` ##NEEDED.
ENDCLASS.

CLASS ltcl_data_box_obj IMPLEMENTATION.
ENDCLASS.


CLASS ltcl_data_box IMPLEMENTATION.

  METHOD test_text_plain.

    " a character value is its own text and needs no details
    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( `Hello World` ).

    cl_abap_unit_assert=>assert_false( ls_box-skip ).
    cl_abap_unit_assert=>assert_equals( exp = `Hello World`
                                        act = ls_box-text ).
    cl_abap_unit_assert=>assert_initial( ls_box-details ).

  ENDMETHOD.

  METHOD test_text_html.

    " markup in the box TEXT would be shown as the tags it is written with,
    " so it moves to the details ( a FormattedText in UI5 ) and the headline
    " becomes the plain text behind it
    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format(
                       `<p>Order <strong>4711</strong> booked</p>` ).

    cl_abap_unit_assert=>assert_equals( exp = `Order 4711 booked`
                                        act = ls_box-text ).
    cl_abap_unit_assert=>assert_equals( exp = `<p>Order <strong>4711</strong> booked</p>`
                                        act = ls_box-details ).

  ENDMETHOD.

  METHOD test_number.

    " a number is shown as the number, not as a right-aligned char field
    DATA lv_int TYPE i.

    lv_int = 42.

    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lv_int ).

    cl_abap_unit_assert=>assert_false( ls_box-skip ).
    cl_abap_unit_assert=>assert_equals( exp = `42`
                                        act = ls_box-text ).

    " ... with its sign in front: the assignment wrote `5-` and `12.50-`
    lv_int = -5.
    cl_abap_unit_assert=>assert_equals(
        exp = `-5`
        act = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lv_int )-text ).
    DATA lv_amount TYPE p LENGTH 8 DECIMALS 2 VALUE '-12.50'.
    cl_abap_unit_assert=>assert_equals(
        exp = `-12.50`
        act = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lv_amount )-text ).

  ENDMETHOD.

  METHOD test_table.

    " a business table: the headline counts, the details carry every row
    " with its component names
    DATA lt_row TYPE ty_t_row.

    lt_row = VALUE #( ( carrid = `LH` seats = 12 ) ).

    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lt_row ).

    cl_abap_unit_assert=>assert_false( ls_box-skip ).
    cl_abap_unit_assert=>assert_equals( exp = `Table with 1 entry`
                                        act = ls_box-text ).
    cl_abap_unit_assert=>assert_equals(
        exp = |<ol><li><ul><li><strong>CARRID</strong>: LH</li><li><strong>SEATS</strong>: 12</li></ul></li></ol>|
        act = ls_box-details ).

  ENDMETHOD.

  METHOD test_tree.

    " a node with children below it - the recursion renders the nested table
    " as a nested list instead of stopping at the first level
    DATA ls_node TYPE ty_s_node.

    ls_node = VALUE #( name  = `root`
                       nodes = VALUE #( ( carrid = `LH` seats = 1 ) ) ).

    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( ls_node ).

    cl_abap_unit_assert=>assert_equals( exp = `Structure with 2 fields`
                                        act = ls_box-text ).
    cl_abap_unit_assert=>assert_equals(
        exp = |<ul><li><strong>NAME</strong>: root</li><li><strong>NODES</strong>: <ol><li><ul>| &&
              |<li><strong>CARRID</strong>: LH</li><li><strong>SEATS</strong>: 1</li></ul></li></ol></li></ul>|
        act = ls_box-details ).

  ENDMETHOD.

  METHOD test_empty_table.

    " an app that hands over the result of a call it just made expects no
    " popup when the call returned nothing - the same silence an empty
    " message table has always produced
    DATA lt_row TYPE ty_t_row.

    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lt_row ).

    cl_abap_unit_assert=>assert_true( ls_box-skip ).

  ENDMETHOD.

  METHOD test_escapes_markup.

    " a value that looks like markup is data, not markup - it must not be
    " able to close the list the renderer is building
    DATA lt_row TYPE ty_t_row.

    lt_row = VALUE #( ( carrid = `</ul><script>` ) ).

    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lt_row ).

    cl_abap_unit_assert=>assert_equals(
        exp = |<ol><li><ul><li><strong>CARRID</strong>: &lt;/ul&gt;&lt;script&gt;</li>| &&
              |<li><strong>SEATS</strong>: 0</li></ul></li></ol>|
        act = ls_box-details ).

  ENDMETHOD.

  METHOD test_row_limit.

    " a dump is a diagnostic, not a report: the box stops after 100 rows and
    " says how many it left out
    DATA lt_row TYPE ty_t_row.

    DO 105 TIMES.
      INSERT VALUE #( seats = sy-index ) INTO TABLE lt_row.
    ENDDO.

    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lt_row ).

    cl_abap_unit_assert=>assert_equals( exp = `Table with 105 entries`
                                        act = ls_box-text ).
    cl_abap_unit_assert=>assert_true( xsdbool( ls_box-details CS `... 5 more entries` ) ).

  ENDMETHOD.

  METHOD test_object.

    " an object renders its public instance attributes as a list - the
    " constant, the class attribute and the private one stay out
    DATA(lo_obj) = NEW ltcl_data_box_obj( ).

    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lo_obj ).

    cl_abap_unit_assert=>assert_false( ls_box-skip ).
    cl_abap_unit_assert=>assert_char_cp( exp = `Object *`
                                         act = ls_box-text ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*<li><strong>MV_NAME</strong>: Ada</li>*`
                                         act = ls_box-details ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*<li><strong>MV_YEAR</strong>: 1815</li>*`
                                         act = ls_box-details ).
    cl_abap_unit_assert=>assert_char_np( exp = `*constant*`
                                         act = ls_box-details ).
    cl_abap_unit_assert=>assert_char_np( exp = `*class-wide*`
                                         act = ls_box-details ).
    cl_abap_unit_assert=>assert_char_np( exp = `*private*`
                                         act = ls_box-details ).

  ENDMETHOD.

  METHOD test_exception.

    " an exception object is its text, escaped - not its attribute dump
    DATA lx TYPE REF TO cx_root.
    TRY.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = `a <b>bold</b> failure`.
      CATCH cx_root INTO lx ##NO_HANDLER.
    ENDTRY.

    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lx ).

    cl_abap_unit_assert=>assert_false( ls_box-skip ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*a &lt;b&gt;bold&lt;/b&gt; failure*`
                                         act = ls_box-details ).
    cl_abap_unit_assert=>assert_char_np( exp = `*<b>bold*`
                                         act = ls_box-details ).

  ENDMETHOD.

  METHOD test_data_ref.

    " a reference to data renders what it points to, as if the value had
    " been passed itself
    DATA lr_row TYPE REF TO ty_s_row.
    CREATE DATA lr_row.
    lr_row->* = VALUE #( carrid = `LH`
                         seats  = 2 ).

    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lr_row ).

    cl_abap_unit_assert=>assert_false( ls_box-skip ).
    cl_abap_unit_assert=>assert_equals(
        exp = `<ul><li><strong>CARRID</strong>: LH</li><li><strong>SEATS</strong>: 2</li></ul>`
        act = ls_box-details ).

  ENDMETHOD.

  METHOD test_unbound_refs.

    " an unbound reference of either kind has nothing to show and must not
    " dereference
    DATA lr_row TYPE REF TO ty_s_row.
    DATA lo_obj TYPE REF TO object.

    DATA(ls_data) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lr_row ).
    cl_abap_unit_assert=>assert_initial( ls_data-details ).

    DATA(ls_obj) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lo_obj ).
    cl_abap_unit_assert=>assert_initial( ls_obj-details ).

  ENDMETHOD.

  METHOD test_depth_limit.

    " the recursion stops at cv_data_max_depth with an ellipsis instead of
    " rendering a deep structure to the bottom - a tree six levels deep
    " shows its first levels and `...` where the limit cuts
    DATA lr_six TYPE REF TO ty_s_node.
    CREATE DATA lr_six.
    lr_six->* = VALUE #( name  = `l1`
                         nodes = VALUE ty_t_row( ( carrid = `l2` ) ) ).
    DATA lr_outer TYPE REF TO data.
    " every reference level adds one to the depth - five hops around the
    " structure are enough to pass the limit
    lr_outer = REF #( lr_six ).
    DATA lr_2 TYPE REF TO data.
    lr_2 = REF #( lr_outer ).
    DATA lr_3 TYPE REF TO data.
    lr_3 = REF #( lr_2 ).
    DATA lr_4 TYPE REF TO data.
    lr_4 = REF #( lr_3 ).
    DATA lr_5 TYPE REF TO data.
    lr_5 = REF #( lr_4 ).

    DATA(ls_box) = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lr_5 ).

    cl_abap_unit_assert=>assert_char_cp( exp = `*<em>...</em>*`
                                         act = ls_box-details ).

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_time DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    METHODS test_diff_ms_fraction    FOR TESTING RAISING cx_static_check.
    METHODS test_diff_ms_minute_wrap FOR TESTING RAISING cx_static_check.
    METHODS test_diff_ms_midnight    FOR TESTING RAISING cx_static_check.
    METHODS test_diff_ms_negative    FOR TESTING RAISING cx_static_check.
    METHODS test_diff_ms_initial     FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_time IMPLEMENTATION.

  METHOD test_diff_ms_fraction.

    " below a second - what cl_abap_tstmp=>subtract loses in the transpiled
    " runtime, which answers whole seconds there
    cl_abap_unit_assert=>assert_equals(
        exp = 250
        act = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = `20261003101500.1000000`
                                                                 time_to   = `20261003101500.3500000` ) ).

  ENDMETHOD.

  METHOD test_diff_ms_minute_wrap.

    " a timestamp is YYYYMMDDhhmmss, not a count - 10:15:59.9 to 10:16:00.1
    " is 200 ms, while the digits differ by 40.2
    cl_abap_unit_assert=>assert_equals(
        exp = 200
        act = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = `20261003101559.9000000`
                                                                 time_to   = `20261003101600.1000000` ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = 3600000
        act = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = `20261003095959.0000000`
                                                                 time_to   = `20261003105959.0000000` ) ).

  ENDMETHOD.

  METHOD test_diff_ms_midnight.

    " across midnight and a year end
    cl_abap_unit_assert=>assert_equals(
        exp = 1500
        act = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = `20261231235959.5000000`
                                                                 time_to   = `20270101000001.0000000` ) ).

  ENDMETHOD.

  METHOD test_diff_ms_negative.

    cl_abap_unit_assert=>assert_equals(
        exp = -1000
        act = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = `20261003101501.0000000`
                                                                 time_to   = `20261003101500.0000000` ) ).

  ENDMETHOD.

  METHOD test_diff_ms_initial.

    DATA lv_initial TYPE timestampl.

    cl_abap_unit_assert=>assert_equals(
        exp = 0
        act = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = lv_initial
                                                                 time_to   = `20261003101500.0000000` ) ).

  ENDMETHOD.

ENDCLASS.


" Edge cases of the public helpers apps call: initial and empty input,
" special and non-ASCII characters, signs, and calendar boundaries
CLASS ltcl_edge DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    " a string from its UTF-8 bytes - the source stays 7-bit ASCII
    CLASS-METHODS utf8
      IMPORTING
        hex           TYPE string
      RETURNING
        VALUE(result) TYPE string.

    METHODS test_url_value_with_equals  FOR TESTING RAISING cx_static_check.
    METHODS test_url_empty_input        FOR TESTING RAISING cx_static_check.
    METHODS test_url_name_without_value FOR TESTING RAISING cx_static_check.
    METHODS test_url_create_empty_value FOR TESTING RAISING cx_static_check.
    METHODS test_trim_blank_only        FOR TESTING RAISING cx_static_check.
    METHODS test_trim_case_unicode      FOR TESTING RAISING cx_static_check.
    METHODS test_trim_many_layers       FOR TESTING RAISING cx_static_check.
    METHODS test_utf8_roundtrip         FOR TESTING RAISING cx_static_check.
    METHODS test_utf8_empty             FOR TESTING RAISING cx_static_check.
    METHODS test_utf8_invalid           FOR TESTING RAISING cx_static_check.
    METHODS test_escape_html_entity     FOR TESTING RAISING cx_static_check.
    METHODS test_class_exists_case      FOR TESTING RAISING cx_static_check.
    " a lower-case name asked FIRST answers like the upper-case one
    METHODS test_class_exists_lower     FOR TESTING RAISING cx_static_check.
    METHODS test_uuid_shape             FOR TESTING RAISING cx_static_check.
    METHODS test_subtract_leap_day      FOR TESTING RAISING cx_static_check.
    METHODS test_subtract_year_end      FOR TESTING RAISING cx_static_check.
    METHODS test_diff_ms_leap_day       FOR TESTING RAISING cx_static_check.
    METHODS test_msg_type_case          FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_edge IMPLEMENTATION.

  METHOD utf8.

    DATA lv_xstr TYPE xstring.
    lv_xstr = hex.
    result = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( lv_xstr ).

  ENDMETHOD.

  METHOD test_url_value_with_equals.

    " a base64 value ends in `=` - only the FIRST `=` separates name and
    " value, the rest belongs to the value
    cl_abap_unit_assert=>assert_equals(
        exp = `ab==`
        act = /z2ui5/cl_ui5_util_context=>url_param_get( val = `token`
                                                        url = `?token=ab==&x=1` ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `1`
        act = /z2ui5/cl_ui5_util_context=>url_param_get( val = `x`
                                                        url = `?token=ab==&x=1` ) ).

  ENDMETHOD.

  METHOD test_url_empty_input.

    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>url_param_get_tab( `` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?&&` ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = ``
        act = /z2ui5/cl_ui5_util_context=>url_param_get( val = `a`
                                                        url = `` ) ).
    " a name that is not there - and the empty name, which matches no
    " parameter either
    cl_abap_unit_assert=>assert_equals(
        exp = ``
        act = /z2ui5/cl_ui5_util_context=>url_param_get( val = ``
                                                        url = `?=x&a=1` ) ).

  ENDMETHOD.

  METHOD test_url_name_without_value.

    " `?debug&a=1` - a flag without `=` is a parameter with an empty value,
    " and it does not swallow the one after it
    DATA(lt_param) = /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?debug&a=1` ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_param ) ).
    cl_abap_unit_assert=>assert_equals( exp = `debug`
                                        act = lt_param[ 1 ]-n ).
    cl_abap_unit_assert=>assert_initial( lt_param[ 1 ]-v ).
    cl_abap_unit_assert=>assert_equals( exp = `1`
                                        act = lt_param[ 2 ]-v ).

  ENDMETHOD.

  METHOD test_url_create_empty_value.

    " an empty LAST value keeps its `=` - only the separator behind it goes
    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.

    lt_params = VALUE #( ( n = `a` v = `1` )
                         ( n = `b` v = `` ) ).

    cl_abap_unit_assert=>assert_equals(
        exp = `a=1&b=`
        act = /z2ui5/cl_ui5_util_context=>url_param_create_url( lt_params ) ).

  ENDMETHOD.

  METHOD test_trim_blank_only.

    DATA lv_val TYPE string.
    lv_val = |  { /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }  |.

    cl_abap_unit_assert=>assert_equals( exp = ``
                                        act = /z2ui5/cl_ui5_util_context=>c_trim( lv_val ) ).
    cl_abap_unit_assert=>assert_equals( exp = ``
                                        act = /z2ui5/cl_ui5_util_context=>c_trim( `` ) ).
    cl_abap_unit_assert=>assert_equals( exp = ``
                                        act = /z2ui5/cl_ui5_util_context=>c_trim_upper( `   ` ) ).

  ENDMETHOD.

  METHOD test_trim_case_unicode.

    " to_upper / to_lower are not ASCII-only
    DATA(lv_lower) = utf8( `C3A4C3B6C3BC` ).
    DATA(lv_upper) = utf8( `C384C396C39C` ).

    cl_abap_unit_assert=>assert_equals( exp = lv_upper
                                        act = /z2ui5/cl_ui5_util_context=>c_trim_upper( | { lv_lower } | ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_lower
                                        act = /z2ui5/cl_ui5_util_context=>c_trim_lower( | { lv_upper } | ) ).

  ENDMETHOD.

  METHOD test_trim_many_layers.

    " spaces and tabs alternating at the edges, more layers than a fixed
    " number of passes - a pasted value is trimmed completely, whatever
    " the padding looks like
    DATA lv_pad TYPE string.
    DO 12 TIMES.
      lv_pad = |{ lv_pad } { /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }|.
    ENDDO.

    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = /z2ui5/cl_ui5_util_context=>c_trim( |{ lv_pad }x{ lv_pad }| ) ).

  ENDMETHOD.

  METHOD test_utf8_roundtrip.

    " a string beyond Latin-1 - an umlaut, the euro sign - is UTF-8 on the
    " way out and back unchanged
    DATA(lv_text) = |a { utf8( `C3A4` ) } { utf8( `E282AC` ) } <&>|.

    DATA(lv_xstr) = /z2ui5/cl_ui5_util_context=>conv_get_xstring_by_string( lv_text ).

    cl_abap_unit_assert=>assert_equals( exp = `6120C3A420E282AC203C263E`
                                        act = |{ lv_xstr }| ).
    cl_abap_unit_assert=>assert_equals( exp = lv_text
                                        act = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( lv_xstr ) ).

  ENDMETHOD.

  METHOD test_utf8_empty.

    DATA lv_empty TYPE xstring.

    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>conv_get_xstring_by_string( `` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( lv_empty ) ).

  ENDMETHOD.

  METHOD test_utf8_invalid.

    " bytes that are no UTF-8 - a lone continuation byte - are reported as
    " such, not as a missing codepage API
    TRY.
        /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( CONV xstring( `41FF42` ) ).
        cl_abap_unit_assert=>fail( `invalid UTF-8 was accepted` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        cl_abap_unit_assert=>assert_char_cp( act = lx->get_text( )
                                             exp = `INVALID_UTF8*` ).
    ENDTRY.

  ENDMETHOD.

  METHOD test_escape_html_entity.

    " an entity in the input is text and escaped again - the method has no
    " notion of "already escaped", which is what makes it safe to apply once
    cl_abap_unit_assert=>assert_equals( exp = `&amp;amp; &amp;lt;`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_html( `&amp; &lt;` ) ).
    cl_abap_unit_assert=>assert_equals( exp = ``
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_html( `` ) ).
    " outside ASCII nothing is markup - an umlaut, the euro sign, an emoji
    DATA(lv_wide) = utf8( `C3A420E282AC20F09F9880` ).
    cl_abap_unit_assert=>assert_equals( exp = lv_wide
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_html( lv_wide ) ).

  ENDMETHOD.

  METHOD test_class_exists_lower.

    " the answer is cached under the upper-case name, and RTTI is asked in
    " that spelling too - asked in the caller's, a class first asked in
    " lower case could be cached as missing for the whole roll area. The name comes from a typed reference (a namespace rename
    " rewrites it) and is asked here first - no other test asks for it
    DATA lo_class TYPE REF TO /z2ui5/cl_ui5_util_http.
    DATA(lv_name) = /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( lo_class ).

    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( to_lower( lv_name ) ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( lv_name ) ).

  ENDMETHOD.

  METHOD test_class_exists_case.

    " the answer is cached per upper-case name, so the spelling of the FIRST
    " question must not decide the answer to every later one
    DATA li_app TYPE REF TO /z2ui5/if_app.
    DATA(lv_name) = /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( li_app ).

    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( `zz_no_such_class_4711` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( `ZZ_NO_SUCH_CLASS_4711` ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( `` ) ).
    " an interface resolves too - describe_by_name answers for every
    " global type - and the lower-case spelling gets the same answer
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( lv_name ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( to_lower( lv_name ) ) ).

  ENDMETHOD.

  METHOD test_uuid_shape.

    DATA(lv_first) = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    DATA(lv_second) = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).

    cl_abap_unit_assert=>assert_equals( exp = 32
                                        act = strlen( lv_first ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( to_upper( lv_first ) CO `0123456789ABCDEF` ) ).
    cl_abap_unit_assert=>assert_differs( exp = lv_first
                                         act = lv_second ).

  ENDMETHOD.

  METHOD test_subtract_leap_day.

    " back across midnight into the 29th of February of a leap year. Compared
    " in whole seconds: the transpiled runtime's cl_abap_tstmp answers with a
    " stray fraction (20240229235950.0005376) - a runtime artefact, see the
    " packed-precision entry of the abap-check skill, section 4
    DATA lv_time TYPE timestampl.
    DATA lv_second TYPE p LENGTH 8 DECIMALS 0.
    lv_time = `20240301000010.0000000`.

    lv_second = /z2ui5/cl_ui5_util_context=>time_subtract_seconds(
                    time    = lv_time
                    seconds = 20 ).

    cl_abap_unit_assert=>assert_equals( exp = `20240229235950`
                                        act = |{ lv_second }| ).

  ENDMETHOD.

  METHOD test_subtract_year_end.

    " one second back across a year end, and a negative count goes forward
    " (in whole seconds, as above)
    DATA lv_time   TYPE timestampl.
    DATA lv_second TYPE p LENGTH 8 DECIMALS 0.
    lv_time = `20250101000000.0000000`.

    lv_second = /z2ui5/cl_ui5_util_context=>time_subtract_seconds(
                    time    = lv_time
                    seconds = 1 ).
    cl_abap_unit_assert=>assert_equals( exp = `20241231235959`
                                        act = |{ lv_second }| ).

    lv_time = `20241231235959.0000000`.
    lv_second = /z2ui5/cl_ui5_util_context=>time_subtract_seconds(
                    time    = lv_time
                    seconds = -1 ).
    cl_abap_unit_assert=>assert_equals( exp = `20250101000000`
                                        act = |{ lv_second }| ).

  ENDMETHOD.

  METHOD test_diff_ms_leap_day.

    " the 29th of February counts in a leap year and does not exist in any
    " other - a day is 86 400 000 ms either way
    cl_abap_unit_assert=>assert_equals(
        exp = 2 * 86400000
        act = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = `20240228120000.0000000`
                                                                 time_to   = `20240301120000.0000000` ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = 86400000
        act = /z2ui5/cl_ui5_util_context=>time_diff_milliseconds( time_from = `20250228120000.0000000`
                                                                 time_to   = `20250301120000.0000000` ) ).

  ENDMETHOD.

  METHOD test_msg_type_case.

    " a message type is read upper-cased and trimmed, as msg_get_type_rank
    " reads it: a lower-case `e` is an error. A word is no SAP type and
    " renders as Information
    cl_abap_unit_assert=>assert_equals( exp = `Error`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( `e` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Warning`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( ` w ` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Information`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_get_msg_type( `Error` ) ).

  ENDMETHOD.

ENDCLASS.


" an object with one public attribute, for rtti_get_t_attri_by_oref
CLASS ltcl_attri_probe DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    DATA mv_text TYPE string ##NEEDED.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_attri_probe IMPLEMENTATION.
ENDCLASS.


" the public methods the framework calls, each tested on its own rather
" than only through the core class that calls it
CLASS ltcl_coverage DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    TYPES:
      BEGIN OF ty_s_flat,
        text TYPE string,
        date TYPE d,
        time TYPE t,
        flag TYPE abap_bool,
        num  TYPE i,
      END OF ty_s_flat.
    TYPES ty_t_flat TYPE STANDARD TABLE OF ty_s_flat WITH EMPTY KEY.
    TYPES ty_t_sorted TYPE SORTED TABLE OF ty_s_flat WITH UNIQUE KEY text.
    TYPES ty_t_hashed TYPE HASHED TABLE OF ty_s_flat WITH UNIQUE KEY text.
    TYPES:
      BEGIN OF ty_s_nested,
        id   TYPE string,
        flat TYPE ty_s_flat,
      END OF ty_s_nested.
    TYPES ty_t_sorted_nested TYPE SORTED TABLE OF ty_s_nested WITH UNIQUE KEY id.
    TYPES BEGIN OF ty_s_incl.
    TYPES name TYPE string.
    TYPES END OF ty_s_incl.
    TYPES BEGIN OF ty_s_with_incl.
    INCLUDE TYPE ty_s_incl.
    TYPES zip TYPE string.
    TYPES END OF ty_s_with_incl.
    TYPES BEGIN OF ty_s_with_suffix.
    TYPES zip TYPE string.
    INCLUDE TYPE ty_s_flat AS s_flat RENAMING WITH SUFFIX _x.
    TYPES END OF ty_s_with_suffix.
    TYPES BEGIN OF ty_s_with_deep.
    TYPES zip TYPE string.
    INCLUDE TYPE ty_s_nested AS s_nested RENAMING WITH SUFFIX _x.
    TYPES END OF ty_s_with_deep.
    TYPES:
      BEGIN OF ty_s_stamps,
        ts  TYPE timestamp,
        tsl TYPE timestampl,
      END OF ty_s_stamps.
    " one structure with every kind of include: a plain one, one that has
    " an include itself, and one with a suffix that has an include itself
    TYPES BEGIN OF ty_s_incl_city.
    TYPES city TYPE string.
    TYPES END OF ty_s_incl_city.
    TYPES BEGIN OF ty_s_incl_street.
    TYPES street TYPE string.
    INCLUDE TYPE ty_s_incl_city.
    TYPES END OF ty_s_incl_street.
    TYPES BEGIN OF ty_s_incl_fax.
    TYPES fax TYPE i.
    TYPES END OF ty_s_incl_fax.
    TYPES BEGIN OF ty_s_incl_phone.
    TYPES phone TYPE d.
    INCLUDE TYPE ty_s_incl_fax.
    TYPES END OF ty_s_incl_phone.
    TYPES BEGIN OF ty_s_incl_all.
    TYPES id TYPE i.
    INCLUDE TYPE ty_s_incl.
    INCLUDE TYPE ty_s_incl_street AS s_street.
    INCLUDE TYPE ty_s_incl_phone AS s_phone RENAMING WITH SUFFIX _o.
    TYPES zip TYPE string.
    TYPES END OF ty_s_incl_all.

    METHODS test_check_table_standard FOR TESTING RAISING cx_static_check.
    METHODS test_typedescr_by_data    FOR TESTING RAISING cx_static_check.
    METHODS test_flat_components      FOR TESTING RAISING cx_static_check.
    METHODS test_flat_components_none FOR TESTING RAISING cx_static_check.
    METHODS test_flat_components_incl FOR TESTING RAISING cx_static_check.
    METHODS test_flat_components_stamp FOR TESTING RAISING cx_static_check.
    METHODS test_iso_by_stamp         FOR TESTING RAISING cx_static_check.
    METHODS test_attri_by_include     FOR TESTING RAISING cx_static_check.
    METHODS test_attri_by_include_view FOR TESTING RAISING cx_static_check.
    METHODS test_flat_components_keyed FOR TESTING RAISING cx_static_check.
    METHODS test_unassign_initial     FOR TESTING RAISING cx_static_check.
    METHODS test_unassign_object      FOR TESTING RAISING cx_static_check.
    METHODS test_unassign_data        FOR TESTING RAISING cx_static_check.
    METHODS test_as_data_ref          FOR TESTING RAISING cx_static_check.
    METHODS test_timestampl           FOR TESTING RAISING cx_static_check.
    METHODS test_attri_by_oref        FOR TESTING RAISING cx_static_check.
    METHODS test_check_abap_cloud     FOR TESTING RAISING cx_static_check.
    METHODS test_sy_get               FOR TESTING RAISING cx_static_check.
    METHODS test_classes_impl_intf    FOR TESTING RAISING cx_static_check.

ENDCLASS.


CLASS ltcl_coverage IMPLEMENTATION.

  METHOD test_check_table_standard.

    DATA lt_std TYPE ty_t_flat.
    DATA lt_sorted TYPE ty_t_sorted.
    DATA ls_flat TYPE ty_s_flat.

    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( REF #( lt_std ) ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( REF #( lt_sorted ) ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( REF #( ls_flat ) ) ).

  ENDMETHOD.

  METHOD test_typedescr_by_data.

    DATA ls_flat TYPE ty_s_flat.
    DATA lt_flat TYPE ty_t_flat.

    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>kind_struct
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data( ls_flat )->kind ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>kind_table
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data( lt_flat )->kind ).

  ENDMETHOD.

  METHOD test_flat_components.

    DATA lt_flat TYPE ty_t_flat.

    " the line of a standard table, every component with its json_kind
    DATA(lt_comp) = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( lt_flat ) ).

    cl_abap_unit_assert=>assert_equals( exp = 5
                                        act = lines( lt_comp ) ).
    cl_abap_unit_assert=>assert_equals( exp = `TEXT`
                                        act = lt_comp[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `S`
                                        act = lt_comp[ 1 ]-json_kind ).
    cl_abap_unit_assert=>assert_equals( exp = `D`
                                        act = lt_comp[ 2 ]-json_kind ).
    cl_abap_unit_assert=>assert_equals( exp = `T`
                                        act = lt_comp[ 3 ]-json_kind ).
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = lt_comp[ 4 ]-json_kind ).
    cl_abap_unit_assert=>assert_equals( exp = `N`
                                        act = lt_comp[ 5 ]-json_kind ).

  ENDMETHOD.

  METHOD test_flat_components_none.

    DATA lt_scalar TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    DATA lt_sorted_nested TYPE ty_t_sorted_nested.
    DATA ls_nested TYPE ty_s_nested.
    DATA lv_text TYPE string.

    " a table of scalars, a table of nested rows, a nested structure, a
    " scalar: none is flat - whatever the table kind
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( lt_scalar ) ) ).
    cl_abap_unit_assert=>assert_initial(
        /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( lt_sorted_nested ) ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( ls_nested ) ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( lv_text ) ) ).

  ENDMETHOD.

  METHOD test_flat_components_incl.

    DATA ls_incl   TYPE ty_s_with_incl.
    DATA ls_suffix TYPE ty_s_with_suffix.
    DATA ls_deep   TYPE ty_s_with_deep.

    " the fields of an include in its place, under the names the structure
    " addresses them by - the name of the include itself is none of them
    DATA(lt_comp) = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( ls_incl ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_comp ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lt_comp[ name = `NAME` ] ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lt_comp[ name = `ZIP` ] ) ) ).

    lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( ls_suffix ) ).
    cl_abap_unit_assert=>assert_equals( exp = 6
                                        act = lines( lt_comp ) ).
    cl_abap_unit_assert=>assert_equals( exp = `S`
                                        act = lt_comp[ name = `TEXT_X` ]-json_kind ).
    cl_abap_unit_assert=>assert_equals( exp = `D`
                                        act = lt_comp[ name = `DATE_X` ]-json_kind ).
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = lt_comp[ name = `FLAG_X` ]-json_kind ).
    cl_abap_unit_assert=>assert_equals( exp = `N`
                                        act = lt_comp[ name = `NUM_X` ]-json_kind ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lt_comp[ name = `S_FLAT` ] ) ) ).
    " every name is one the row can be read by
    FIELD-SYMBOLS <cell> TYPE any.
    LOOP AT lt_comp REFERENCE INTO DATA(lr_comp).
      UNASSIGN <cell>.
      ASSIGN COMPONENT lr_comp->name OF STRUCTURE ls_suffix TO <cell>.
      cl_abap_unit_assert=>assert_true( act = xsdbool( <cell> IS ASSIGNED )
                                        msg = lr_comp->name ).
    ENDLOOP.

    " an include that brings a nested structure: not flat
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( ls_deep ) ) ).

  ENDMETHOD.

  METHOD test_flat_components_stamp.

    DATA ls_stamps TYPE ty_s_stamps.

    DATA(lt_comp) = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( ls_stamps ) ).

    cl_abap_unit_assert=>assert_equals( exp = `U`
                                        act = lt_comp[ name = `TS` ]-json_kind ).
    cl_abap_unit_assert=>assert_equals( exp = `L`
                                        act = lt_comp[ name = `TSL` ]-json_kind ).

  ENDMETHOD.

  METHOD test_iso_by_stamp.

    DATA lv_ts  TYPE timestamp.
    DATA lv_tsl TYPE timestampl.

    cl_abap_unit_assert=>assert_equals( exp = `0000-00-00T00:00:00Z`
                                        act = /z2ui5/cl_ui5_util_context=>time_get_iso_by_stamp( lv_ts ) ).
    cl_abap_unit_assert=>assert_equals( exp = `0000-00-00T00:00:00.0Z`
                                        act = /z2ui5/cl_ui5_util_context=>time_get_iso_by_stampl( lv_tsl ) ).

    lv_ts  = '20240229230000'.
    lv_tsl = '20240229230000.5'.
    cl_abap_unit_assert=>assert_equals( exp = `2024-02-29T23:00:00Z`
                                        act = /z2ui5/cl_ui5_util_context=>time_get_iso_by_stamp( lv_ts ) ).
    cl_abap_unit_assert=>assert_equals( exp = `2024-02-29T23:00:00.5Z`
                                        act = /z2ui5/cl_ui5_util_context=>time_get_iso_by_stampl( lv_tsl ) ).
    " set from a literal, so exact on every runtime - every digit of the
    " fraction, and the trailing zeros of a shorter one dropped
    lv_tsl = '20240229235959.1234567'.
    cl_abap_unit_assert=>assert_equals( exp = `2024-02-29T23:59:59.1234567Z`
                                        act = /z2ui5/cl_ui5_util_context=>time_get_iso_by_stampl( lv_tsl ) ).
    lv_tsl = '20240229235959.1200000'.
    cl_abap_unit_assert=>assert_equals( exp = `2024-02-29T23:59:59.12Z`
                                        act = /z2ui5/cl_ui5_util_context=>time_get_iso_by_stampl( lv_tsl ) ).

  ENDMETHOD.

  METHOD test_attri_by_include.

    DATA ls_with_incl TYPE ty_s_with_incl.
    DATA lv_text TYPE string.

    DATA(lt_comp) = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_include(
        CAST cl_abap_datadescr( cl_abap_typedescr=>describe_by_data( ls_with_incl ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_comp ) ).
    cl_abap_unit_assert=>assert_equals( exp = `NAME`
                                        act = lt_comp[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `ZIP`
                                        act = lt_comp[ 2 ]-name ).

    " no structure: the error names it, it is no dump
    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_include(
            CAST cl_abap_datadescr( cl_abap_typedescr=>describe_by_data( lv_text ) ) ).
        cl_abap_unit_assert=>fail( `a non-structure include must raise` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD test_attri_by_include_view.

    DATA ls_all TYPE ty_s_incl_all.
    DATA lt_name TYPE string_table.
    FIELD-SYMBOLS <cell> TYPE any.

    DATA(lo_struct) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_data( ls_all ) ).
    DATA(lt_comp) = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_include( lo_struct ).

    " a plain include, an include of an include, and an include with a
    " suffix that has an include itself: every field once, in the order of
    " the structure, under the name the structure addresses it by - the
    " suffix on the fields of the inner include too, and the names of the
    " includes themselves (S_STREET, S_PHONE) are none of them.
    " Not in here: an include that has a NAME inside an include with a
    " suffix. The transpiled runtime describes that one shape differently
    " from a system - its included view lists the inner name as a field -
    " so the test would pin the runtime, not the method
    LOOP AT lt_comp REFERENCE INTO DATA(lr_comp).
      INSERT lr_comp->name INTO TABLE lt_name.
      cl_abap_unit_assert=>assert_false( act = lr_comp->as_include
                                         msg = lr_comp->name ).
      cl_abap_unit_assert=>assert_initial( act = lr_comp->suffix
                                           msg = lr_comp->name ).
      UNASSIGN <cell>.
      ASSIGN COMPONENT lr_comp->name OF STRUCTURE ls_all TO <cell>.
      cl_abap_unit_assert=>assert_true( act = xsdbool( <cell> IS ASSIGNED )
                                        msg = lr_comp->name ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = `ID NAME STREET CITY PHONE_O FAX_O ZIP`
                                        act = concat_lines_of( table = lt_name
                                                               sep   = ` ` ) ).

    " the types are those of the fields, not of the includes
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_date
                                        act = lt_comp[ name = `PHONE_O` ]-type->type_kind ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_int
                                        act = lt_comp[ name = `FAX_O` ]-type->type_kind ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_string
                                        act = lt_comp[ name = `CITY` ]-type->type_kind ).

    " row for row the included view of the structure - the source
    " rtti_get_flat_components and ajson read
    DATA(lt_view) = lo_struct->get_included_view( ).
    cl_abap_unit_assert=>assert_equals( exp = lines( lt_view )
                                        act = lines( lt_comp ) ).
    LOOP AT lt_view REFERENCE INTO DATA(lr_view).
      DATA(lv_tabix) = sy-tabix.
      cl_abap_unit_assert=>assert_equals( exp = lr_view->name
                                          act = lt_comp[ lv_tabix ]-name ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( lt_comp[ lv_tabix ]-type = lr_view->type )
                                        msg = lr_view->name ).
    ENDLOOP.

    " and what rtti_get_t_attri_by_any answers for the structure
    DATA(lt_any) = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( ls_all ).
    cl_abap_unit_assert=>assert_equals( exp = lt_comp
                                        act = lt_any ).

  ENDMETHOD.

  METHOD test_flat_components_keyed.

    DATA lt_std    TYPE ty_t_flat.
    DATA lt_sorted TYPE ty_t_sorted.
    DATA lt_hashed TYPE ty_t_hashed.
    DATA ls_flat   TYPE ty_s_flat.

    " the row type is what is asked: a sorted and a hashed table answer
    " what the standard table and the row itself answer - empty or filled
    DATA(lt_exp) = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( ls_flat ) ).
    cl_abap_unit_assert=>assert_equals( exp = 5
                                        act = lines( lt_exp ) ).
    cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( lt_std ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( lt_sorted ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( lt_hashed ) ) ).

    INSERT VALUE #( text = `a` ) INTO TABLE lt_sorted.
    INSERT VALUE #( text = `a` ) INTO TABLE lt_hashed.
    cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( lt_sorted ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( REF #( lt_hashed ) ) ).

    " the table kind is not in the answer - it is still asked here
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( REF #( lt_sorted ) ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( REF #( lt_hashed ) ) ).

  ENDMETHOD.

  METHOD test_unassign_initial.

    DATA lv_empty TYPE string.
    DATA lv_full TYPE string VALUE `x`.
    DATA lr_none TYPE REF TO data.

    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>check_unassign_initial( lr_none ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>check_unassign_initial( REF #( lv_empty ) ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>check_unassign_initial( REF #( lv_full ) ) ).

  ENDMETHOD.

  METHOD test_unassign_object.

    DATA lo_probe TYPE REF TO ltcl_attri_probe.
    lo_probe = NEW #( ).
    DATA lr_oref TYPE REF TO data.
    lr_oref = REF #( lo_probe ).

    DATA(lo_back) = /z2ui5/cl_ui5_util_context=>unassign_object( lr_oref ).

    cl_abap_unit_assert=>assert_bound( lo_back ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_back = lo_probe ) ).

  ENDMETHOD.

  METHOD test_unassign_data.

    DATA lv_text TYPE string VALUE `x`.
    DATA lr_text TYPE REF TO data.
    lr_text = REF #( lv_text ).
    DATA lr_outer TYPE REF TO data.
    lr_outer = REF #( lr_text ).

    DATA(lr_back) = /z2ui5/cl_ui5_util_context=>unassign_data( lr_outer ).

    cl_abap_unit_assert=>assert_true( xsdbool( lr_back = lr_text ) ).

  ENDMETHOD.

  METHOD test_as_data_ref.

    DATA lv_text TYPE string VALUE `x`.

    DATA(lr_ref) = /z2ui5/cl_ui5_util_context=>conv_get_as_data_ref( lv_text ).

    cl_abap_unit_assert=>assert_bound( lr_ref ).
    ASSIGN lr_ref->* TO FIELD-SYMBOL(<val>).
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = <val> ).

  ENDMETHOD.

  METHOD test_timestampl.

    DATA(lv_first) = /z2ui5/cl_ui5_util_context=>time_get_timestampl( ).
    DATA(lv_second) = /z2ui5/cl_ui5_util_context=>time_get_timestampl( ).

    cl_abap_unit_assert=>assert_not_initial( lv_first ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_second >= lv_first ) ).

  ENDMETHOD.

  METHOD test_attri_by_oref.

    DATA lo_probe TYPE REF TO ltcl_attri_probe.
    lo_probe = NEW #( ).

    DATA(lt_attri) = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_oref( lo_probe ).

    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lt_attri[ name = `MV_TEXT` ] ) ) ).

  ENDMETHOD.

  METHOD test_check_abap_cloud.

    " the answer is latched - the second call gives the first one's answer
    DATA(lv_first) = /z2ui5/cl_ui5_util_context=>check_abap_cloud( ).

    cl_abap_unit_assert=>assert_equals( exp = lv_first
                                        act = /z2ui5/cl_ui5_util_context=>check_abap_cloud( ) ).

  ENDMETHOD.

  METHOD test_sy_get.

    " the one reader of the system fields hands out what SYST holds - the
    " user the draft service binds a draft to, and a date and a time the
    " error context can print
    DATA(ls_sy) = /z2ui5/cl_ui5_util_context=>sy_get( ).

    cl_abap_unit_assert=>assert_equals( exp = sy-uname
                                        act = ls_sy-uname ).
    cl_abap_unit_assert=>assert_equals( exp = sy-sysid
                                        act = ls_sy-sysid ).
    cl_abap_unit_assert=>assert_not_initial( ls_sy-datum ).
    cl_abap_unit_assert=>assert_not_initial( ls_sy-saprl ).

  ENDMETHOD.

  METHOD test_classes_impl_intf.

    " the repository lookup is the environment's - where it answers, the
    " shipped exit class is among the implementations of the exit
    " interface, and every row names a class
    DATA lt_classes TYPE /z2ui5/cl_ui5_util_context=>ty_t_classes.
    TRY.
        lt_classes = /z2ui5/cl_ui5_util_context=>rtti_get_classes_impl_intf( `Z2UI5_IF_UI5_EXIT` ).
      CATCH cx_root.
        RETURN.
    ENDTRY.
    IF lt_classes IS INITIAL.
      RETURN.
    ENDIF.

    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lt_classes[ classname = `Z2UI5_CL_UI5_USER_EXIT` ] ) ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lt_classes[ classname = `` ] ) ) ).

  ENDMETHOD.

ENDCLASS.


" the lookup that reports a failed read, the one describe of a data
" reference, and the row type that decides whether a table holds messages
CLASS ltcl_shared_helpers DEFINITION DEFERRED.
CLASS /z2ui5/cl_ui5_util_context DEFINITION LOCAL FRIENDS ltcl_shared_helpers.

CLASS ltcl_shared_helpers DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.

    TYPES:
      BEGIN OF ty_s_order,
        order_id TYPE c LENGTH 10,
        customer TYPE string,
        amount   TYPE p LENGTH 8 DECIMALS 2,
        t_item   TYPE string_table,
      END OF ty_s_order.
    TYPES ty_t_order TYPE STANDARD TABLE OF ty_s_order WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_s_return,
        type    TYPE c LENGTH 1,
        id      TYPE c LENGTH 20,
        number  TYPE n LENGTH 3,
        message TYPE c LENGTH 220,
      END OF ty_s_return.
    TYPES ty_t_return TYPE STANDARD TABLE OF ty_s_return WITH EMPTY KEY.
    " TEXT is a message component by its name and not by its kind
    TYPES:
      BEGIN OF ty_s_text_tab,
        order_id TYPE c LENGTH 10,
        text     TYPE string_table,
      END OF ty_s_text_tab.
    TYPES ty_t_text_tab TYPE STANDARD TABLE OF ty_s_text_tab WITH EMPTY KEY.
    " a business row with a column that happens to be called TYPE
    TYPES:
      BEGIN OF ty_s_typed,
        order_id TYPE c LENGTH 10,
        type     TYPE c LENGTH 4,
      END OF ty_s_typed.
    TYPES ty_t_typed TYPE STANDARD TABLE OF ty_s_typed WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_s_envelope,
        position TYPE i,
        item     TYPE ty_t_return,
      END OF ty_s_envelope.
    TYPES ty_t_envelope TYPE STANDARD TABLE OF ty_s_envelope WITH EMPTY KEY.

    METHODS classes_intf_std_error       FOR TESTING.
    METHODS classes_intf_same_on_both    FOR TESTING.
    METHODS classes_intf_no_description  FOR TESTING.
    METHODS describe_by_data_ref_bound   FOR TESTING.
    METHODS describe_by_data_ref_unbound FOR TESTING.
    METHODS describe_callers_unbound     FOR TESTING.
    METHODS msg_map_target_names         FOR TESTING.
    METHODS msg_check_struct_shapes      FOR TESTING.
    METHODS msg_tab_business_rows        FOR TESTING.
    METHODS msg_tab_message_rows         FOR TESTING.
    METHODS msg_tab_named_like_a_message FOR TESTING.
    METHODS msg_tab_envelope_rows        FOR TESTING.

ENDCLASS.

CLASS ltcl_shared_helpers IMPLEMENTATION.

  METHOD classes_intf_std_error.
    " the lookup of Standard ABAP: where it fails - as in a runtime without
    " SEO_INTERFACE_IMPLEM_GET_ALL - the exception is the one of this
    " catalog with its cause, never an empty list and never an exception of
    " the runtime; where the function module is there, an interface the
    " repository does not know has no classes
    TRY.
        cl_abap_unit_assert=>assert_initial(
            /z2ui5/cl_ui5_util_context=>rtti_get_classes_intf_std( `ZIF_THIS_INTF_DOES_NOT_EXIST` ) ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_bound( lx_error->previous ).
        cl_abap_unit_assert=>assert_char_cp( act = lx_error->get_text( )
                                             exp = `*RTTI_GET_CLASSES_IMPL_INTF: ZIF_THIS_INTF_DOES_NOT_EXIST cannot be read*` ).
      CATCH cx_root.
        cl_abap_unit_assert=>fail( `expected z2ui5_cx_ui5_util_error` ).
    ENDTRY.
  ENDMETHOD.

  METHOD classes_intf_same_on_both.
    " one answer for a lookup that failed, whichever branch made it: the
    " same exception with the same text. Asked of both branches directly -
    " each fails in a runtime that has neither the function module nor XCO,
    " and each answers an empty list where its repository is there
    DATA lt_text TYPE string_table.

    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_classes_intf_std( `ZIF_THIS_INTF_DOES_NOT_EXIST` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx_std).
        INSERT lx_std->get_text( ) INTO TABLE lt_text.
    ENDTRY.
    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_classes_intf_cloud( `ZIF_THIS_INTF_DOES_NOT_EXIST` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx_cloud).
        INSERT lx_cloud->get_text( ) INTO TABLE lt_text.
    ENDTRY.

    IF lines( lt_text ) = 2.
      cl_abap_unit_assert=>assert_equals( exp = lt_text[ 1 ]
                                          act = lt_text[ 2 ] ).
    ENDIF.
  ENDMETHOD.

  METHOD classes_intf_no_description.
    " the row keeps its two components - a dynamic caller declares them -
    " and the description is filled by nobody
    DATA ls_class TYPE /z2ui5/cl_ui5_util_context=>ty_s_class_descr.

    TRY.
        DATA(lt_class) = /z2ui5/cl_ui5_util_context=>rtti_get_classes_impl_intf( `Z2UI5_IF_UI5_EXIT` ).
      CATCH /z2ui5/cx_ui5_util_error.
        RETURN.
    ENDTRY.
    LOOP AT lt_class INTO ls_class.
      cl_abap_unit_assert=>assert_not_initial( ls_class-classname ).
      cl_abap_unit_assert=>assert_initial( ls_class-description ).
    ENDLOOP.
  ENDMETHOD.

  METHOD describe_by_data_ref_bound.
    DATA lt_order TYPE ty_t_order.
    DATA ls_order TYPE ty_s_order.
    DATA lv_text  TYPE string.

    " the description of the data object behind the reference
    cl_abap_unit_assert=>assert_equals(
        exp = cl_abap_typedescr=>kind_table
        act = /z2ui5/cl_ui5_util_context=>rtti_describe_by_data_ref( REF #( lt_order ) )->kind ).
    cl_abap_unit_assert=>assert_equals(
        exp = cl_abap_typedescr=>kind_struct
        act = /z2ui5/cl_ui5_util_context=>rtti_describe_by_data_ref( REF #( ls_order ) )->kind ).
    cl_abap_unit_assert=>assert_equals(
        exp = cl_abap_typedescr=>typekind_string
        act = /z2ui5/cl_ui5_util_context=>rtti_describe_by_data_ref( REF #( lv_text ) )->type_kind ).

    " the same object describe_by_data gives - descriptions are singletons
    cl_abap_unit_assert=>assert_true( xsdbool(
        /z2ui5/cl_ui5_util_context=>rtti_describe_by_data_ref( REF #( ls_order ) )
        = cl_abap_typedescr=>describe_by_data( ls_order ) ) ).
  ENDMETHOD.

  METHOD describe_by_data_ref_unbound.
    " an unbound reference is an unbound answer - no runtime error, no
    " exception
    DATA lr_data TYPE REF TO data.

    cl_abap_unit_assert=>assert_not_bound( /z2ui5/cl_ui5_util_context=>rtti_describe_by_data_ref( lr_data ) ).
  ENDMETHOD.

  METHOD describe_callers_unbound.
    " what each caller of the one describe makes of an unbound reference:
    " an empty answer where every failure means "no", an exception of this
    " catalog where a result is owed
    DATA lr_data TYPE REF TO data.

    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( lr_data ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_namespaced( lr_data ) ).
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>rtti_check_wide_numbers( lr_data ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( lr_data ) ).
    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( lr_data ).
        cl_abap_unit_assert=>fail( `an unbound reference must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx_error).
        cl_abap_unit_assert=>assert_char_cp( act = lx_error->get_text( )
                                             exp = `*RTTI_REFERENCE_IS_INITIAL*` ).
    ENDTRY.
    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( lr_data ).
        cl_abap_unit_assert=>fail( `an unbound reference must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_error.
        cl_abap_unit_assert=>assert_char_cp( act = lx_error->get_text( )
                                             exp = `*RTTI_REFERENCE_IS_INITIAL*` ).
    ENDTRY.
  ENDMETHOD.

  METHOD msg_map_target_names.
    cl_abap_unit_assert=>assert_equals( exp = `ID`
                                        act = /z2ui5/cl_ui5_util_context=>msg_map_target( `MSGID` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `NO`
                                        act = /z2ui5/cl_ui5_util_context=>msg_map_target( `NUMBER` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `TEXT`
                                        act = /z2ui5/cl_ui5_util_context=>msg_map_target( `MESSAGE` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `TYPE`
                                        act = /z2ui5/cl_ui5_util_context=>msg_map_target( `M_SEVERITY` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `V3`
                                        act = /z2ui5/cl_ui5_util_context=>msg_map_target( `MESSAGE_V3` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `TIMESTAMPL`
                                        act = /z2ui5/cl_ui5_util_context=>msg_map_target( `TIME_STMP` ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>msg_map_target( `ORDER_ID` ) ).
    " ITEM is the envelope of msg_get_internal, no component of a message
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>msg_map_target( `ITEM` ) ).

    " msg_map sets by the same list: every name it maps has a target
    DATA(ls_msg) = /z2ui5/cl_ui5_util_context=>msg_map( name = `ARBGB`
                                                       val  = `ZMSG`
                                                       msg  = VALUE #( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `ZMSG`
                                        act = ls_msg-id ).
    ls_msg = /z2ui5/cl_ui5_util_context=>msg_map( name = `TXTNR`
                                                 val  = `007`
                                                 msg  = ls_msg ).
    cl_abap_unit_assert=>assert_equals( exp = `007`
                                        act = ls_msg-no ).
    cl_abap_unit_assert=>assert_equals( exp = `ZMSG`
                                        act = ls_msg-id ).
    ls_msg = /z2ui5/cl_ui5_util_context=>msg_map( name = `ORDER_ID`
                                                 val  = `4711`
                                                 msg  = VALUE #( ) ).
    cl_abap_unit_assert=>assert_initial( ls_msg ).
  ENDMETHOD.

  METHOD msg_check_struct_shapes.
    DATA ls_order    TYPE ty_s_order.
    DATA ls_return   TYPE ty_s_return.
    DATA ls_text_tab TYPE ty_s_text_tab.
    DATA ls_typed    TYPE ty_s_typed.
    DATA ls_envelope TYPE ty_s_envelope.

    " no component of a message: cannot carry one
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>msg_check_struct( ls_order ) ).
    " a component with the name of one that is a table: msg_map skips it
    cl_abap_unit_assert=>assert_false( /z2ui5/cl_ui5_util_context=>msg_check_struct( ls_text_tab ) ).
    " a message row, a row with one column named like a message component,
    " an envelope whose ITEM holds the messages
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>msg_check_struct( ls_return ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>msg_check_struct( ls_typed ) ).
    cl_abap_unit_assert=>assert_true( /z2ui5/cl_ui5_util_context=>msg_check_struct( ls_envelope ) ).
  ENDMETHOD.

  METHOD msg_tab_business_rows.
    DATA lt_order    TYPE ty_t_order.
    DATA lt_text_tab TYPE ty_t_text_tab.

    " a business table has no messages - none of its rows is mapped, where
    " every filled row used to come back as an entry with nothing in it
    DO 2000 TIMES.
      INSERT VALUE #( order_id = sy-index
                      customer = `ACME`
                      amount   = sy-index ) INTO TABLE lt_order.
    ENDDO.
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>msg_get_t( lt_order ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>msg_get_internal_tab( lt_order ) ).

    INSERT VALUE #( order_id = `1`
                    text     = VALUE #( ( `a` ) ) ) INTO TABLE lt_text_tab.
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>msg_get_t( lt_text_tab ) ).

    " the one structure keeps its documented row without a text
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( /z2ui5/cl_ui5_util_context=>msg_get_t( lt_order[ 1 ] ) ) ).
  ENDMETHOD.

  METHOD msg_tab_message_rows.
    DATA lt_return TYPE ty_t_return.

    " a message table is read as before: one entry per filled row
    INSERT VALUE #( type    = `E`
                    id      = `ZMSG`
                    number  = `001`
                    message = `first` ) INTO TABLE lt_return.
    INSERT VALUE #( ) INTO TABLE lt_return.
    INSERT VALUE #( type    = `W`
                    message = `second` ) INTO TABLE lt_return.

    DATA(lt_msg) = /z2ui5/cl_ui5_util_context=>msg_get_t( lt_return ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_msg ) ).
    cl_abap_unit_assert=>assert_equals( exp = `first`
                                        act = lt_msg[ 1 ]-text ).
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = lt_msg[ 1 ]-type ).
    cl_abap_unit_assert=>assert_equals( exp = `ZMSG`
                                        act = lt_msg[ 1 ]-id ).
    cl_abap_unit_assert=>assert_equals( exp = `second`
                                        act = lt_msg[ 2 ]-text ).
    cl_abap_unit_assert=>assert_equals( exp = `W`
                                        act = lt_msg[ 2 ]-type ).
  ENDMETHOD.

  METHOD msg_tab_named_like_a_message.
    DATA lt_typed TYPE ty_t_typed.

    " a row type with one column named like a message component is still
    " mapped row by row - what such an entry is, its readers decide, as
    " before (an entry without a text is dropped by the message box)
    INSERT VALUE #( order_id = `1`
                    type     = `ZOR` ) INTO TABLE lt_typed.
    INSERT VALUE #( order_id = `2`
                    type     = `ZRE` ) INTO TABLE lt_typed.

    DATA(lt_msg) = /z2ui5/cl_ui5_util_context=>msg_get_t( lt_typed ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_msg ) ).
    cl_abap_unit_assert=>assert_equals( exp = `ZRE`
                                        act = lt_msg[ 2 ]-type ).
  ENDMETHOD.

  METHOD msg_tab_envelope_rows.
    DATA lt_envelope TYPE ty_t_envelope.

    " rows whose ITEM holds the messages: the envelope has no message
    " component of its own and is read all the same
    INSERT VALUE #( position = 1
                    item     = VALUE #( ( type = `E` message = `in the item` ) ) ) INTO TABLE lt_envelope.
    INSERT VALUE #( position = 2
                    item     = VALUE #( ( type = `S` message = `and one more` ) ) ) INTO TABLE lt_envelope.

    DATA(lt_msg) = /z2ui5/cl_ui5_util_context=>msg_get_t( lt_envelope ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_msg ) ).
    cl_abap_unit_assert=>assert_equals( exp = `in the item`
                                        act = lt_msg[ 1 ]-text ).
    cl_abap_unit_assert=>assert_equals( exp = `and one more`
                                        act = lt_msg[ 2 ]-text ).
  ENDMETHOD.

ENDCLASS.
