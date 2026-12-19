CLASS ltcl_test DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    METHODS test_url_param_case       FOR TESTING RAISING cx_static_check.
    METHODS test_url_param_no_phantom FOR TESTING RAISING cx_static_check.
    METHODS test_url_param_startup    FOR TESTING RAISING cx_static_check.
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

    cl_abap_unit_assert=>assert_equals( exp = abap_true act =
        /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf( class = `Z2UI5_CL_UI5_APP_HI_WORLD`
                                                               intf  = `Z2UI5_IF_APP` ) ).

  ENDMETHOD.

  METHOD test_impl_intf_lower_case.

    " the interface name is normalised the way a class name is
    cl_abap_unit_assert=>assert_equals( exp = abap_true act =
        /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf( class = `Z2UI5_CL_UI5_APP_HI_WORLD`
                                                               intf  = `z2ui5_if_app` ) ).

  ENDMETHOD.

  METHOD test_impl_intf_no_app.

    " exists, is a class, implements something else entirely
    cl_abap_unit_assert=>assert_equals( exp = abap_false act =
        /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf( class = `Z2UI5_CL_UI5_UTIL_CONTEXT`
                                                               intf  = `Z2UI5_IF_APP` ) ).

  ENDMETHOD.

  METHOD test_impl_intf_no_class.

    cl_abap_unit_assert=>assert_equals( exp = abap_false act =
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
    cl_abap_unit_assert=>assert_equals( exp = abap_false act =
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

    CREATE OBJECT lo_app TYPE /z2ui5/cl_ui5_app_hi_world.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act =
        /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf(
            class = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( lo_app )
            intf  = /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( li_app ) ) ).

  ENDMETHOD.

  METHOD test_ref_type_name_no_ref.

    " a value that is no reference is a programming error at the caller -
    " it raises, it never answers with a name
    DATA lv_text TYPE string.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp1 TYPE xsdboolean.

    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( lv_text ).
        cl_abap_unit_assert=>fail( `a string is no typed reference` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp1 = boolc( lx->get_text( ) CS `RTTI_NOT_AN_OBJECT_REFERENCE` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp1 ).
    ENDTRY.

  ENDMETHOD.

  METHOD test_rtti_initial_reference.

    " describe_by_*_ref raise the classic exception REFERENCE_IS_INITIAL for an
    " initial reference, a runtime error no CATCH reaches - the helpers answer
    " empty where every failure means "no", and raise the framework error where
    " a result is owed
    DATA lr_data TYPE REF TO data.
    DATA lo_obj  TYPE REF TO object.
        DATA lx_data TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp2 TYPE xsdboolean.
        DATA lx_obj TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp3 TYPE xsdboolean.

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( lr_data ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( lr_data ) ).

    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( lr_data ).
        cl_abap_unit_assert=>fail( `an initial data reference has no type` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_data.
        temp2 = boolc( lx_data->get_text( ) CS `RTTI_REFERENCE_IS_INITIAL` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp2 ).
    ENDTRY.

    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_oref( lo_obj ).
        cl_abap_unit_assert=>fail( `an initial object reference has no attributes` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_obj.
        temp3 = boolc( lx_obj->get_text( ) CS `RTTI_REFERENCE_IS_INITIAL` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp3 ).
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
    DATA lo_obj TYPE REF TO /z2ui5/cl_ui5_util_context.
    DATA lv_text TYPE string VALUE `x`.
    DATA lr_text LIKE REF TO lv_text.
    DATA lr_copy TYPE REF TO data.
    FIELD-SYMBOLS <copy> TYPE any.
    CREATE OBJECT lo_obj TYPE /z2ui5/cl_ui5_util_context.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_ref_data( lo_obj ) ).

    GET REFERENCE OF lv_text INTO lr_text.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_ref_data( lr_text ) ).

    lr_copy = /z2ui5/cl_ui5_util_context=>conv_copy_ref_data( lo_obj ).
    cl_abap_unit_assert=>assert_bound( lr_copy ).
    ASSIGN lr_copy->* TO <copy>.
    cl_abap_unit_assert=>assert_equals( exp = lo_obj
                                        act = <copy> ).

  ENDMETHOD.

  METHOD test_c_trim_mixed.

    DATA lv_tab LIKE /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab.
    lv_tab = /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab.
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
    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    FIELD-SYMBOLS <temp1> LIKE LINE OF lt_params.
    DATA temp2 LIKE sy-tabix.
    FIELD-SYMBOLS <temp3> LIKE LINE OF lt_params.
    DATA temp4 LIKE sy-tabix.
    FIELD-SYMBOLS <temp5> LIKE LINE OF lt_params.
    DATA temp6 LIKE sy-tabix.
    FIELD-SYMBOLS <temp7> LIKE LINE OF lt_params.
    DATA temp8 LIKE sy-tabix.
    FIELD-SYMBOLS <temp9> LIKE LINE OF lt_params.
    DATA temp10 LIKE sy-tabix.
    lt_params = /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?a=x%26y&b=1%3D2` ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_params ) ).
    temp2 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `a` ASSIGNING <temp1>.
    sy-tabix = temp2.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `x%26y`
                                        act = <temp1>-v ).
    temp4 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `b` ASSIGNING <temp3>.
    sy-tabix = temp4.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `1%3D2`
                                        act = <temp3>-v ).

    " ...and a parameter AFTER the wrapper is still a parameter of its own
    lt_params = /z2ui5/cl_ui5_util_context=>url_param_get_tab(
                    `?sap-startup-params=app_start%3Dfoo%26x%3D1&sap-ui-theme=dark` ).

    temp6 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `app_start` ASSIGNING <temp5>.
    sy-tabix = temp6.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `foo`
                                        act = <temp5>-v ).
    temp8 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `x` ASSIGNING <temp7>.
    sy-tabix = temp8.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `1`
                                        act = <temp7>-v ).
    temp10 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `sap-ui-theme` ASSIGNING <temp9>.
    sy-tabix = temp10.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `dark`
                                        act = <temp9>-v ).

  ENDMETHOD.

  METHOD test_url_param_question.

    " a literal ? in a value is legal and left unencoded by browsers - it
    " must not cut away the parameters before it
    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    FIELD-SYMBOLS <temp11> LIKE LINE OF lt_params.
    DATA temp12 LIKE sy-tabix.
    FIELD-SYMBOLS <temp13> LIKE LINE OF lt_params.
    DATA temp14 LIKE sy-tabix.
    lt_params = /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?app_start=zcl_x&title=why?` ).

    temp12 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `app_start` ASSIGNING <temp11>.
    sy-tabix = temp12.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `zcl_x`
                                        act = <temp11>-v ).
    temp14 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `title` ASSIGNING <temp13>.
    sy-tabix = temp14.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `why?`
                                        act = <temp13>-v ).

  ENDMETHOD.

  METHOD test_url_param_full_url.

    " a request URI / full URL: the path before the query is not a parameter
    cl_abap_unit_assert=>assert_equals(
        exp = `zcl_x`
        act = /z2ui5/cl_ui5_util_context=>url_param_get(
                  val = `app_start`
                  url = `/sap/bc/z2ui5?app_start=zcl_x&b=2` ) ).

  ENDMETHOD.

  METHOD test_url_param_startup.
    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    FIELD-SYMBOLS <temp15> LIKE LINE OF lt_params.
    DATA temp16 LIKE sy-tabix.
    FIELD-SYMBOLS <temp17> LIKE LINE OF lt_params.
    DATA temp18 LIKE sy-tabix.
    FIELD-SYMBOLS <temp19> LIKE LINE OF lt_params.
    DATA temp20 LIKE sy-tabix.
    FIELD-SYMBOLS <temp21> LIKE LINE OF lt_params.
    DATA temp22 LIKE sy-tabix.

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
    lt_params = /z2ui5/cl_ui5_util_context=>url_param_get_tab(
                          `?x=1&sap-client=100&sap-startup-params=app_start%3Dfoo&y=2` ).

    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = lines( lt_params ) ).
    temp16 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `x` ASSIGNING <temp15>.
    sy-tabix = temp16.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `1`
                                        act = <temp15>-v ).
    temp18 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `sap-client` ASSIGNING <temp17>.
    sy-tabix = temp18.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `100`
                                        act = <temp17>-v ).
    temp20 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `app_start` ASSIGNING <temp19>.
    sy-tabix = temp20.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `foo`
                                        act = <temp19>-v ).
    temp22 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `y` ASSIGNING <temp21>.
    sy-tabix = temp22.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `2`
                                        act = <temp21>-v ).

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

    DATA lv_tag TYPE string.
    lv_tag = `"1.0-11-22-33"`.

    " exact, weak, listed, any, the Apache suffix - all a match
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `"1.0-11-22-33"`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `W/"1.0-11-22-33"`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `"a" , "1.0-11-22-33" ,"b"`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `*`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `"1.0-11-22-33-gzip"`
        etag          = lv_tag ) ).

    " another tag, a tag that merely starts like ours, nothing at all
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `"1.0-99-99-99"`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `"1.0-11-22-33-x"`
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = ``
        etag          = lv_tag ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>http_check_etag_match(
        if_none_match = `*`
        etag          = `` ) ).

  ENDMETHOD.

  METHOD test_escape_json.

    DATA lv_raw TYPE string.
    lv_raw = |a"b\\c{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }| &&
                   |{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }d|.
    cl_abap_unit_assert=>assert_equals( exp = `a\"b\\c\t\r\nd`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_json( lv_raw ) ).
    cl_abap_unit_assert=>assert_equals( exp = `plain </b>`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_json( `plain </b>` ) ).

  ENDMETHOD.

  METHOD test_escape_js.

    " both quotes, the backslash, the line terminators and the end of an
    " inline script - the backslash first, or it would double the others
    DATA lv_raw TYPE string.
    lv_raw = |a"b'c\\d</e{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }f|.
    cl_abap_unit_assert=>assert_equals( exp = `a\"b\'c\\d<\/e\r\nf`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_js( lv_raw ) ).
    cl_abap_unit_assert=>assert_equals( exp = `/sap/bc/z2ui5`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_js( `/sap/bc/z2ui5` ) ).

  ENDMETHOD.

  METHOD test_escape_xml.

    " the entities, the whitespace as character references, and a form feed
    " (illegal in XML 1.0 even as a reference) dropped
    DATA temp23 TYPE xstring.
    DATA lv_ff TYPE string.
    DATA lv_raw TYPE string.
    DATA temp24 TYPE xstring.
    DATA lv_nonchar TYPE string.
    temp23 = `0C`.
    lv_ff = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( temp23 ).
    lv_raw = |a&b<c>d"e'f{ /z2ui5/cl_ui5_util_context=>cv_char_util_newline }| &&
                   |{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }{ lv_ff }g|.
    cl_abap_unit_assert=>assert_equals( exp = `a&amp;b&lt;c&gt;d&quot;e'f&#xA;&#x9;g`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_xml( lv_raw ) ).

    " the non-characters U+FFFE and U+FFFF are dropped like a control
    " character - the XMLView parser refuses the document for one of them
    temp24 = `EFBFBE` && `EFBFBF`.
    lv_nonchar = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( temp24 ).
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

    DATA lv_raw TYPE string.
    lv_raw = |it's a\\b{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }c|.
    cl_abap_unit_assert=>assert_equals( exp = `it\'s a\\b\nc`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_escape_handler_string( lv_raw ) ).
    cl_abap_unit_assert=>assert_equals( exp = `EVENT_ID`
                                        act = /z2ui5/cl_ui5_util_context=>ui5_escape_handler_string( `EVENT_ID` ) ).

  ENDMETHOD.

  METHOD test_ui5_braces_balanced.

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( `{/A}` ) ).
    " a brace inside a string of the expression is text
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( `{= ${/A} === '}' }` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( `{0` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( `}{` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>ui5_check_braces_balanced( `{'a}` ) ).

  ENDMETHOD.

  METHOD test_hash_checksum.

    DATA lv_a TYPE string.
    DATA lv_b TYPE string.
    DATA temp4 TYPE xsdboolean.
    lv_a = /z2ui5/cl_ui5_util_context=>hash_checksum( `<html>shell content A</html>` ).
    lv_b = /z2ui5/cl_ui5_util_context=>hash_checksum( `<html>shell content B</html>` ).
    cl_abap_unit_assert=>assert_not_initial( lv_a ).
    cl_abap_unit_assert=>assert_differs( exp = lv_a
                                         act = lv_b ).
    cl_abap_unit_assert=>assert_equals( exp = lv_a
                                        act = /z2ui5/cl_ui5_util_context=>hash_checksum( `<html>shell content A</html>` ) ).
    " the byte count leads
    temp4 = boolc( lv_a CP `28-*` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp4 ).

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

    DATA temp25 TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    DATA temp26 LIKE LINE OF temp25.
    CLEAR temp25.
    temp26-n = `a`.
    temp26-v = `1`.
    INSERT temp26 INTO TABLE temp25.
    temp26-n = `b`.
    temp26-v = `2`.
    INSERT temp26 INTO TABLE temp25.
    lt_params = temp25.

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
    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    lt_params = /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?a=1&b=2` ).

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

    DATA lt_comp TYPE abap_component_tab.
    FIELD-SYMBOLS <temp27> LIKE LINE OF lt_comp.
    DATA temp28 LIKE sy-tabix.
    FIELD-SYMBOLS <temp29> LIKE LINE OF lt_comp.
    DATA temp30 LIKE sy-tabix.
    FIELD-SYMBOLS <temp31> LIKE LINE OF lt_comp.
    DATA temp32 LIKE sy-tabix.
    DATA temp5 TYPE xsdboolean.
    DATA temp1 LIKE sy-subrc.
    lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( ls_with_incl ).

    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lt_comp ) ).
    temp28 = sy-tabix.
    READ TABLE lt_comp INDEX 1 ASSIGNING <temp27>.
    sy-tabix = temp28.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `NAME`
                                        act = <temp27>-name ).
    temp30 = sy-tabix.
    READ TABLE lt_comp INDEX 2 ASSIGNING <temp29>.
    sy-tabix = temp30.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `CITY`
                                        act = <temp29>-name ).
    temp32 = sy-tabix.
    READ TABLE lt_comp INDEX 3 ASSIGNING <temp31>.
    sy-tabix = temp32.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ZIP`
                                        act = <temp31>-name ).
    " no include entry survives the expansion
    READ TABLE lt_comp WITH KEY as_include = abap_true TRANSPORTING NO FIELDS.
    temp1 = sy-subrc.
    temp5 = boolc( temp1 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp5 ).

  ENDMETHOD.

  METHOD test_attri_include_suffix.

    " RENAMING WITH SUFFIX names the components <name><suffix> on the
    " structure - an expansion reporting the bare include names would make
    " every binding path built from them (srv_model diss_struc,
    " srv_bind bind_tab_cell) name a component that does not exist
    DATA ls_struc TYPE ty_s_with_suffix.

    DATA lt_comp TYPE abap_component_tab.
    FIELD-SYMBOLS <temp33> LIKE LINE OF lt_comp.
    DATA temp34 LIKE sy-tabix.
    FIELD-SYMBOLS <temp35> LIKE LINE OF lt_comp.
    DATA temp36 LIKE sy-tabix.
    FIELD-SYMBOLS <temp37> LIKE LINE OF lt_comp.
    DATA temp38 LIKE sy-tabix.
    FIELD-SYMBOLS <temp39> LIKE LINE OF lt_comp.
    DATA temp40 LIKE sy-tabix.
    DATA temp41 LIKE LINE OF lt_comp.
    DATA lr_comp LIKE REF TO temp41.
      FIELD-SYMBOLS <lv_field> TYPE any.
    lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( ls_struc ).

    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = lines( lt_comp ) ).
    temp34 = sy-tabix.
    READ TABLE lt_comp INDEX 1 ASSIGNING <temp33>.
    sy-tabix = temp34.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ID`
                                        act = <temp33>-name ).
    temp36 = sy-tabix.
    READ TABLE lt_comp INDEX 2 ASSIGNING <temp35>.
    sy-tabix = temp36.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `NAME_IN`
                                        act = <temp35>-name ).
    temp38 = sy-tabix.
    READ TABLE lt_comp INDEX 3 ASSIGNING <temp37>.
    sy-tabix = temp38.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `CITY_IN`
                                        act = <temp37>-name ).
    temp40 = sy-tabix.
    READ TABLE lt_comp INDEX 4 ASSIGNING <temp39>.
    sy-tabix = temp40.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ZIP`
                                        act = <temp39>-name ).

    " every reported name is a component the structure really has
    LOOP AT lt_comp REFERENCE INTO lr_comp.
      ASSIGN COMPONENT lr_comp->name OF STRUCTURE ls_struc TO <lv_field> ##NEEDED.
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

  ENDMETHOD.

  METHOD test_html_check.

    " markup: a closing tag or one of the void elements, in any case
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `<p>a</p>` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `a</DIV>` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `a<br>b` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `a<BR/>b` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `a<br />b` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `<hr>` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `<img src="x.png">` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `a<br` ) ).
    " a business text whose placeholder only starts like one is no markup
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>html_check( `Betrag <Brutto> fehlt` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>html_check( `8 <hrs> left` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>html_check( `<image_id> missing` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>html_check( `1 < 2` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>html_check( `plain` ) ).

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
    DATA temp42 TYPE cl_abap_structdescr=>component_table.
    DATA temp43 LIKE LINE OF temp42.
    DATA temp1 TYPE REF TO cl_abap_datadescr.
    DATA lt_comp LIKE temp42.
    DATA lo_tab TYPE REF TO cl_abap_tabledescr.
    DATA lr_tab TYPE REF TO data.
    DATA temp6 TYPE xsdboolean.
    DATA temp7 TYPE xsdboolean.
    DATA lr_back TYPE REF TO data.
    CLEAR temp42.
    temp43-name = `COL1`.
    temp1 ?= cl_abap_datadescr=>describe_by_data( lv_col ).
    temp43-type = temp1.
    INSERT temp43 INTO TABLE temp42.
    lt_comp = temp42.
    lo_tab = cl_abap_tabledescr=>create( p_line_type  = cl_abap_structdescr=>create( lt_comp )
                                               p_table_kind = cl_abap_tabledescr=>tablekind_std ).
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
    temp6 = boolc( lv_type CS `payload-value` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp6 ).
    temp7 = boolc( lv_data CS `payload-value` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp7 ).

    lr_back = /z2ui5/cl_ui5_util_context=>xml_srtti_parse_pair( iv_type = lv_type
                                                                     iv_data = lv_data ).
    ASSIGN lr_back->* TO <back>.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <back> ) ).
    READ TABLE <back> INDEX 1 ASSIGNING <row>.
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

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_printable( lv_d34 ) ).

  ENDMETHOD.

  METHOD test_check_clike.

    DATA lv_int  TYPE i VALUE 5.
    DATA lv_char TYPE c LENGTH 4.
    DATA lv_numc TYPE n LENGTH 4.
    DATA lv_date TYPE d.
    DATA ls_row  TYPE ty_s_row.

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_clike( `abc` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_clike( lv_char ) ).
    " n, d and t are character-like too and must be accepted
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_clike( lv_numc ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_clike( lv_date ) ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_clike( lv_int ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_clike( ls_row ) ).

  ENDMETHOD.

  METHOD test_check_ref_data.

    DATA lr_data TYPE REF TO data.

    CREATE DATA lr_data TYPE string.

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_ref_data( lr_data ) ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_ref_data( `abc` ) ).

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

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>check_bound_a_not_initial( lr_unbound ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>check_bound_a_not_initial( lr_initial ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>check_bound_a_not_initial( lr_filled ) ).

  ENDMETHOD.

  METHOD test_error_attributes.

    " the attributes of an exception, as name/value pairs for the error
    " popup: public, printable and filled - the table, the private one and
    " cx_root's own bookkeeping (PREVIOUS, TEXTID, ...) stay out
    DATA lx TYPE REF TO cx_root.
    DATA lt_attri TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    FIELD-SYMBOLS <temp44> LIKE LINE OF lt_attri.
    DATA temp45 LIKE sy-tabix.
    FIELD-SYMBOLS <temp46> LIKE LINE OF lt_attri.
    DATA temp47 LIKE sy-tabix.
    TRY.
        RAISE EXCEPTION TYPE ltcl_rtti_cx
          EXPORTING
            detail = `  the detail  `.
      CATCH cx_root INTO lx ##NO_HANDLER.
    ENDTRY.

    lt_attri = /z2ui5/cl_ui5_util_context=>error_get_attributes( lx ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_attri ) ).
    temp45 = sy-tabix.
    READ TABLE lt_attri INDEX 1 ASSIGNING <temp44>.
    sy-tabix = temp45.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MV_DETAIL`
                                        act = <temp44>-n ).
    temp47 = sy-tabix.
    READ TABLE lt_attri INDEX 1 ASSIGNING <temp46>.
    sy-tabix = temp47.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `the detail`
                                        act = <temp46>-v ).

  ENDMETHOD.

  METHOD test_error_unbound.

    " no exception, no attributes and no position - both answer nothing
    DATA lx TYPE REF TO cx_root.

    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>error_get_attributes( lx ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>error_get_source_position( lx ) ).

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_msg DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    METHODS test_msg_type_mapping FOR TESTING RAISING cx_static_check.
    " what msg_get_internal does with a STRUCTURE the caller handed in
    METHODS test_msg_initial_struct   FOR TESTING RAISING cx_static_check.
    METHODS test_msg_item_component   FOR TESTING RAISING cx_static_check.
    METHODS test_msg_id_without_text  FOR TESTING RAISING cx_static_check.
    METHODS test_msg_mesg_shape       FOR TESTING RAISING cx_static_check.

ENDCLASS.


CLASS ltcl_msg IMPLEMENTATION.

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

    DATA temp48 TYPE ty_s_msg_like.
    DATA ls_empty LIKE temp48.
    CLEAR temp48.
    ls_empty = temp48.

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
    TYPES ty_t_item TYPE STANDARD TABLE OF ty_s_item WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_envelope,
        type TYPE c LENGTH 1,
        item TYPE ty_t_item,
      END OF ty_s_envelope.

    DATA ls_env TYPE ty_s_envelope.
    DATA temp49 TYPE ty_s_item.
    DATA temp50 TYPE ty_s_item.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp51> LIKE LINE OF lt_msg.
    DATA temp52 LIKE sy-tabix.
    FIELD-SYMBOLS <temp53> LIKE LINE OF lt_msg.
    DATA temp54 LIKE sy-tabix.
    FIELD-SYMBOLS <temp55> LIKE LINE OF lt_msg.
    DATA temp56 LIKE sy-tabix.
    FIELD-SYMBOLS <temp57> LIKE LINE OF lt_msg.
    DATA temp58 LIKE sy-tabix.
    " the envelope's own type says Success and must NOT reach the messages
    ls_env-type = `S`.
    CLEAR temp49.
    temp49-type = `E`.
    temp49-message = `first`.
    INSERT temp49 INTO TABLE ls_env-item.
    CLEAR temp50.
    temp50-type = `W`.
    temp50-message = `second`.
    INSERT temp50 INTO TABLE ls_env-item.

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( ls_env ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_msg ) ).
    temp52 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp51>.
    sy-tabix = temp52.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `first`
                                        act = <temp51>-text ).
    temp54 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp53>.
    sy-tabix = temp54.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = <temp53>-type ).
    temp56 = sy-tabix.
    READ TABLE lt_msg INDEX 2 ASSIGNING <temp55>.
    sy-tabix = temp56.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `second`
                                        act = <temp55>-text ).
    temp58 = sy-tabix.
    READ TABLE lt_msg INDEX 2 ASSIGNING <temp57>.
    sy-tabix = temp58.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `W`
                                        act = <temp57>-type ).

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

    DATA temp59 TYPE ty_s_mesg.
    DATA ls_mesg LIKE temp59.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp60> LIKE LINE OF lt_msg.
    DATA temp61 LIKE sy-tabix.
    FIELD-SYMBOLS <temp62> LIKE LINE OF lt_msg.
    DATA temp63 LIKE sy-tabix.
    FIELD-SYMBOLS <temp64> LIKE LINE OF lt_msg.
    DATA temp65 LIKE sy-tabix.
    FIELD-SYMBOLS <temp66> LIKE LINE OF lt_msg.
    DATA temp67 LIKE sy-tabix.
    CLEAR temp59.
    temp59-msgty = `W`.
    temp59-arbgb = `VL`.
    temp59-txtnr = `042`.
    temp59-text = `a warning`.
    ls_mesg = temp59.

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( ls_mesg ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    temp61 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp60>.
    sy-tabix = temp61.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `W`
                                        act = <temp60>-type ).
    temp63 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp62>.
    sy-tabix = temp63.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `VL`
                                        act = <temp62>-id ).
    temp65 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp64>.
    sy-tabix = temp65.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `042`
                                        act = <temp64>-no ).
    temp67 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp66>.
    sy-tabix = temp67.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `a warning`
                                        act = <temp66>-text ).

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

    DATA temp68 TYPE ty_s_t100.
    DATA ls_t100 LIKE temp68.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp69> LIKE LINE OF lt_msg.
    DATA temp70 LIKE sy-tabix.
    FIELD-SYMBOLS <temp71> LIKE LINE OF lt_msg.
    DATA temp72 LIKE sy-tabix.
    FIELD-SYMBOLS <temp73> LIKE LINE OF lt_msg.
    DATA temp74 LIKE sy-tabix.
    FIELD-SYMBOLS <temp75> LIKE LINE OF lt_msg.
    DATA temp76 LIKE sy-tabix.
    CLEAR temp68.
    temp68-id = `z2ui5_test`.
    temp68-number = '001'.
    temp68-type = `E`.
    temp68-message_v1 = `4711`.
    ls_t100 = temp68.

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( ls_t100 ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    " the parts the walk mapped by name, whatever the message class says
    temp70 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp69>.
    sy-tabix = temp70.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Z2UI5_TEST`
                                        act = <temp69>-id ).
    temp72 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp71>.
    sy-tabix = temp72.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = <temp71>-type ).
    temp74 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp73>.
    sy-tabix = temp74.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `4711`
                                        act = <temp73>-v1 ).
    " and a text was assembled rather than left blank
    temp76 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp75>.
    sy-tabix = temp76.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_not_initial( <temp75>-text ).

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
    DATA lv_text TYPE string.
    lv_text = /z2ui5/cl_ui5_util_context=>msg_get_rap_fail_text( 99 ).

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
    DATA temp77 TYPE string_table.
    DATA lv_name LIKE LINE OF lt_name.
      DATA lv_cause TYPE i.
      DATA temp8 TYPE xsdboolean.
      DATA lv_text TYPE string.
      DATA temp9 TYPE xsdboolean.
    CLEAR temp77.
    INSERT `UNSPECIFIC` INTO TABLE temp77.
    INSERT `UNAUTHORIZED` INTO TABLE temp77.
    INSERT `NOT_FOUND` INTO TABLE temp77.
    INSERT `CONFLICT` INTO TABLE temp77.
    INSERT `LOCKED` INTO TABLE temp77.
    INSERT `DEPENDENCY` INTO TABLE temp77.
    INSERT `NOT_IMPLEMENTED` INTO TABLE temp77.
    INSERT `DISABLED` INTO TABLE temp77.
    INSERT `READONLY` INTO TABLE temp77.
    lt_name = temp77.

    LOOP AT lt_name INTO lv_name.
      lv_cause = /z2ui5/cl_ui5_util_context=>msg_get_rap_cause_value( lv_name ).

      temp8 = boolc( lv_cause < 0 ).
      cl_abap_unit_assert=>assert_equals( exp = abap_false
          act = temp8
          msg = |cause { lv_name } has no base value| ).

      lv_text = /z2ui5/cl_ui5_util_context=>msg_get_rap_fail_text( lv_cause ).

      temp9 = boolc( lv_text CS `cause code` ).
      cl_abap_unit_assert=>assert_equals( exp = abap_false
          act = temp9
          msg = |cause { lv_name } fell through to the ELSE branch| ).
    ENDLOOP.

    cl_abap_unit_assert=>assert_equals( exp = -1
                                        act = /z2ui5/cl_ui5_util_context=>msg_get_rap_cause_value( `NO_SUCH_CAUSE` ) ).

  ENDMETHOD.

  METHOD test_is_rap_struct_plain.

    " a structure with no %MSG / %FAIL / %OTHER component and no message table
    " is not RAP-shaped: box_resolve has to fall through to the plain path
    DATA temp79 TYPE ty_s_plain.
    DATA ls_plain LIKE temp79.
    CLEAR temp79.
    temp79-name = `Ada`.
    temp79-city = `London`.
    ls_plain = temp79.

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
    DATA temp80 TYPE abap_component_tab.
    DATA temp81 LIKE LINE OF temp80.
    DATA temp82 TYPE abap_component_tab.
    DATA temp83 LIKE LINE OF temp82.
    DATA temp84 TYPE abap_component_tab.
    DATA temp85 LIKE LINE OF temp84.
    DATA temp86 TYPE abap_component_tab.
    DATA temp87 LIKE LINE OF temp86.

    lo_str = cl_abap_elemdescr=>get_string( ).

    CLEAR temp80.
    temp81-name = `PRODUCT_ID`.
    temp81-type = lo_str.
    INSERT temp81 INTO TABLE temp80.
    lo_key  = cl_abap_structdescr=>create( temp80 ).
    CLEAR temp82.
    temp83-name = `CAUSE`.
    temp83-type = cl_abap_elemdescr=>get_i( ).
    INSERT temp83 INTO TABLE temp82.
    lo_fail = cl_abap_structdescr=>create( temp82 ).

    CLEAR temp84.
    temp85-name = `%FAIL`.
    temp85-type = lo_fail.
    INSERT temp85 INTO TABLE temp84.
    temp85-name = `%TKY`.
    temp85-type = lo_key.
    INSERT temp85 INTO TABLE temp84.
    temp85-name = `%PID`.
    temp85-type = lo_str.
    INSERT temp85 INTO TABLE temp84.
    temp85-name = `%CID`.
    temp85-type = lo_str.
    INSERT temp85 INTO TABLE temp84.
    lt_comp = temp84.
    lo_row  = cl_abap_structdescr=>create( lt_comp ).
    lo_rows = cl_abap_tabledescr=>create( lo_row ).
    CLEAR temp86.
    temp87-name = `BOOKINGS`.
    temp87-type = lo_rows.
    INSERT temp87 INTO TABLE temp86.
    lo_top  = cl_abap_structdescr=>create( temp86 ).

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
    DATA lr_failed TYPE REF TO data.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    DATA ls_msg LIKE LINE OF lt_msg.
    FIELD-SYMBOLS <temp2> LIKE LINE OF lt_msg.
    DATA temp3 LIKE sy-tabix.
    DATA lt_any TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp88> LIKE LINE OF lt_any.
    DATA temp89 LIKE sy-tabix.
    lr_failed = failed_bookings( ).
    ASSIGN lr_failed->* TO <failed>.

    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = /z2ui5/cl_ui5_util_context=>check_is_rap_struct( <failed> ) ).

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_rap( <failed> ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    temp3 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp2>.
    sy-tabix = temp3.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_msg = <temp2>.
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = ls_msg-type ).
    cl_abap_unit_assert=>assert_equals( exp = `BOOKINGS: Entity is locked`
                                        act = ls_msg-text ).
    " marked as a RAP message - what text_default reads it by
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = ls_msg-is_rap ).

    " the same rows through the generic door every popup takes
    lt_any = /z2ui5/cl_ui5_util_context=>msg_get_t( <failed> ).
    temp89 = sy-tabix.
    READ TABLE lt_any INDEX 1 ASSIGNING <temp88>.
    sy-tabix = temp89.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = ls_msg-text
                                        act = <temp88>-text ).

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
    DATA temp90 TYPE REF TO cl_abap_classdescr.
    DATA temp91 TYPE abap_component_tab.
    DATA temp92 LIKE LINE OF temp91.
    DATA temp93 TYPE abap_component_tab.
    DATA temp94 LIKE LINE OF temp93.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp95> LIKE LINE OF lt_msg.
    DATA temp96 LIKE sy-tabix.
    FIELD-SYMBOLS <temp97> LIKE LINE OF lt_msg.
    DATA temp98 LIKE sy-tabix.

    lo_str = cl_abap_elemdescr=>get_string( ).
    temp90 ?= cl_abap_typedescr=>describe_by_name( `CX_ROOT` ).
    lo_ref = cl_abap_refdescr=>create(
      temp90 ).
    CLEAR temp91.
    temp92-name = `%MSG`.
    temp92-type = lo_ref.
    INSERT temp92 INTO TABLE temp91.
    temp92-name = `%PID`.
    temp92-type = lo_str.
    INSERT temp92 INTO TABLE temp91.
    lo_row  = cl_abap_structdescr=>create( temp91 ).
    lo_rows = cl_abap_tabledescr=>create( lo_row ).
    CLEAR temp93.
    temp94-name = `BOOKINGS`.
    temp94-type = lo_rows.
    INSERT temp94 INTO TABLE temp93.
    lo_top  = cl_abap_structdescr=>create( temp93 ).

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

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_rap( <reported> ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    temp96 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp95>.
    sy-tabix = temp96.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_char_cp( exp = `*booking date in the past*`
                                         act = <temp95>-text ).
    temp98 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp97>.
    sy-tabix = temp98.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = <temp97>-is_rap ).

  ENDMETHOD.

  METHOD test_rap_not_a_struct.

    " msg_get_rap on something that is not a structure answers nothing -
    " it is called on whatever box_resolve decided was RAP-shaped
    DATA lv_text TYPE string.
    DATA lt_lines TYPE string_table.
    lv_text = `plain text`.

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
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.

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
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( `Hello World` ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_box-skip ).
    cl_abap_unit_assert=>assert_equals( exp = `Hello World`
                                        act = ls_box-text ).
    cl_abap_unit_assert=>assert_initial( ls_box-details ).

  ENDMETHOD.

  METHOD test_text_html.

    " markup in the box TEXT would be shown as the tags it is written with,
    " so it moves to the details ( a FormattedText in UI5 ) and the headline
    " becomes the plain text behind it
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format(
                       `<p>Order <strong>4711</strong> booked</p>` ).

    cl_abap_unit_assert=>assert_equals( exp = `Order 4711 booked`
                                        act = ls_box-text ).
    cl_abap_unit_assert=>assert_equals( exp = `<p>Order <strong>4711</strong> booked</p>`
                                        act = ls_box-details ).

  ENDMETHOD.

  METHOD test_number.

    " a number is shown as the number, not as a right-aligned char field
    DATA lv_int TYPE i.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    DATA lv_amount TYPE p LENGTH 8 DECIMALS 2 VALUE '-12.50'.

    lv_int = 42.

    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lv_int ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_box-skip ).
    cl_abap_unit_assert=>assert_equals( exp = `42`
                                        act = ls_box-text ).

    " ... with its sign in front: the assignment wrote `5-` and `12.50-`
    lv_int = -5.
    cl_abap_unit_assert=>assert_equals(
        exp = `-5`
        act = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lv_int )-text ).
    cl_abap_unit_assert=>assert_equals(
        exp = `-12.50`
        act = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lv_amount )-text ).

  ENDMETHOD.

  METHOD test_table.

    " a business table: the headline counts, the details carry every row
    " with its component names
    DATA lt_row TYPE ty_t_row.

    DATA temp99 TYPE ltcl_data_box=>ty_t_row.
    DATA temp100 LIKE LINE OF temp99.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    CLEAR temp99.
    temp100-carrid = `LH`.
    temp100-seats = 12.
    INSERT temp100 INTO TABLE temp99.
    lt_row = temp99.

    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lt_row ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_box-skip ).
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
    DATA temp4 TYPE ltcl_data_box=>ty_t_row.
    DATA temp5 LIKE LINE OF temp4.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.

    CLEAR ls_node.
    ls_node-name = `root`.
    CLEAR temp4.
    temp5-carrid = `LH`.
    temp5-seats = 1.
    INSERT temp5 INTO TABLE temp4.
    ls_node-nodes = temp4.

    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( ls_node ).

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

    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lt_row ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = ls_box-skip ).

  ENDMETHOD.

  METHOD test_escapes_markup.

    " a value that looks like markup is data, not markup - it must not be
    " able to close the list the renderer is building
    DATA lt_row TYPE ty_t_row.

    DATA temp101 TYPE ltcl_data_box=>ty_t_row.
    DATA temp102 LIKE LINE OF temp101.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    CLEAR temp101.
    temp102-carrid = `</ul><script>`.
    INSERT temp102 INTO TABLE temp101.
    lt_row = temp101.

    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lt_row ).

    cl_abap_unit_assert=>assert_equals(
        exp = |<ol><li><ul><li><strong>CARRID</strong>: &lt;/ul&gt;&lt;script&gt;</li>| &&
              |<li><strong>SEATS</strong>: 0</li></ul></li></ol>|
        act = ls_box-details ).

  ENDMETHOD.

  METHOD test_row_limit.

    " a dump is a diagnostic, not a report: the box stops after 100 rows and
    " says how many it left out
    DATA lt_row TYPE ty_t_row.
      DATA temp103 TYPE ltcl_data_box=>ty_s_row.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    DATA temp10 TYPE xsdboolean.

    DO 105 TIMES.
      CLEAR temp103.
      temp103-seats = sy-index.
      INSERT temp103 INTO TABLE lt_row.
    ENDDO.

    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lt_row ).

    cl_abap_unit_assert=>assert_equals( exp = `Table with 105 entries`
                                        act = ls_box-text ).
    temp10 = boolc( ls_box-details CS `... 5 more entries` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp10 ).

  ENDMETHOD.

  METHOD test_object.

    " an object renders its public instance attributes as a list - the
    " constant, the class attribute and the private one stay out
    DATA lo_obj TYPE REF TO ltcl_data_box_obj.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    CREATE OBJECT lo_obj TYPE ltcl_data_box_obj.

    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lo_obj ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_box-skip ).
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
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    TRY.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = `a <b>bold</b> failure`.
      CATCH cx_root INTO lx ##NO_HANDLER.
    ENDTRY.

    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lx ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_box-skip ).
    cl_abap_unit_assert=>assert_char_cp( exp = `*a &lt;b&gt;bold&lt;/b&gt; failure*`
                                         act = ls_box-details ).
    cl_abap_unit_assert=>assert_char_np( exp = `*<b>bold*`
                                         act = ls_box-details ).

  ENDMETHOD.

  METHOD test_data_ref.

    " a reference to data renders what it points to, as if the value had
    " been passed itself
    DATA lr_row TYPE REF TO ty_s_row.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    CREATE DATA lr_row.
    CLEAR lr_row->*.
    lr_row->*-carrid = `LH`.
    lr_row->*-seats = 2.

    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lr_row ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = ls_box-skip ).
    cl_abap_unit_assert=>assert_equals(
        exp = `<ul><li><strong>CARRID</strong>: LH</li><li><strong>SEATS</strong>: 2</li></ul>`
        act = ls_box-details ).

  ENDMETHOD.

  METHOD test_unbound_refs.

    " an unbound reference of either kind has nothing to show and must not
    " dereference
    DATA lr_row TYPE REF TO ty_s_row.
    DATA lo_obj TYPE REF TO object.

    DATA ls_data TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    DATA ls_obj TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    ls_data = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lr_row ).
    cl_abap_unit_assert=>assert_initial( ls_data-details ).

    ls_obj = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lo_obj ).
    cl_abap_unit_assert=>assert_initial( ls_obj-details ).

  ENDMETHOD.

  METHOD test_depth_limit.

    " the recursion stops at cv_data_max_depth with an ellipsis instead of
    " rendering a deep structure to the bottom - a tree six levels deep
    " shows its first levels and `...` where the limit cuts
    DATA lr_six TYPE REF TO ty_s_node.
    DATA temp6 TYPE ty_t_row.
    DATA temp7 LIKE LINE OF temp6.
    DATA lr_outer TYPE REF TO data.
    DATA lr_2 TYPE REF TO data.
    DATA lr_3 TYPE REF TO data.
    DATA lr_4 TYPE REF TO data.
    DATA lr_5 TYPE REF TO data.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    CREATE DATA lr_six.
    CLEAR lr_six->*.
    lr_six->*-name = `l1`.
    CLEAR temp6.
    temp7-carrid = `l2`.
    INSERT temp7 INTO TABLE temp6.
    lr_six->*-nodes = temp6.
    " every reference level adds one to the depth - five hops around the
    " structure are enough to pass the limit
    GET REFERENCE OF lr_six INTO lr_outer.
    GET REFERENCE OF lr_outer INTO lr_2.
    GET REFERENCE OF lr_2 INTO lr_3.
    GET REFERENCE OF lr_3 INTO lr_4.
    GET REFERENCE OF lr_4 INTO lr_5.

    ls_box = /z2ui5/cl_ui5_util_context=>ui5_data_box_format( lr_5 ).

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
    DATA lt_param TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    FIELD-SYMBOLS <temp104> LIKE LINE OF lt_param.
    DATA temp105 LIKE sy-tabix.
    FIELD-SYMBOLS <temp106> LIKE LINE OF lt_param.
    DATA temp107 LIKE sy-tabix.
    FIELD-SYMBOLS <temp108> LIKE LINE OF lt_param.
    DATA temp109 LIKE sy-tabix.
    lt_param = /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?debug&a=1` ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_param ) ).
    temp105 = sy-tabix.
    READ TABLE lt_param INDEX 1 ASSIGNING <temp104>.
    sy-tabix = temp105.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `debug`
                                        act = <temp104>-n ).
    temp107 = sy-tabix.
    READ TABLE lt_param INDEX 1 ASSIGNING <temp106>.
    sy-tabix = temp107.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp106>-v ).
    temp109 = sy-tabix.
    READ TABLE lt_param INDEX 2 ASSIGNING <temp108>.
    sy-tabix = temp109.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `1`
                                        act = <temp108>-v ).

  ENDMETHOD.

  METHOD test_url_create_empty_value.

    " an empty LAST value keeps its `=` - only the separator behind it goes
    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.

    DATA temp110 TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    DATA temp111 LIKE LINE OF temp110.
    CLEAR temp110.
    temp111-n = `a`.
    temp111-v = `1`.
    INSERT temp111 INTO TABLE temp110.
    temp111-n = `b`.
    temp111-v = ``.
    INSERT temp111 INTO TABLE temp110.
    lt_params = temp110.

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
    DATA lv_lower TYPE string.
    DATA lv_upper TYPE string.
    lv_lower = utf8( `C3A4C3B6C3BC` ).
    lv_upper = utf8( `C384C396C39C` ).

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
    DATA lv_text TYPE string.
    DATA lv_xstr TYPE xstring.
    lv_text = |a { utf8( `C3A4` ) } { utf8( `E282AC` ) } <&>|.

    lv_xstr = /z2ui5/cl_ui5_util_context=>conv_get_xstring_by_string( lv_text ).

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
        DATA temp112 TYPE xstring.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.

    " bytes that are no UTF-8 - a lone continuation byte - are reported as
    " such, not as a missing codepage API
    TRY.
        temp112 = `41FF42`.
        /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( temp112 ).
        cl_abap_unit_assert=>fail( `invalid UTF-8 was accepted` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        cl_abap_unit_assert=>assert_char_cp( act = lx->get_text( )
                                             exp = `INVALID_UTF8*` ).
    ENDTRY.

  ENDMETHOD.

  METHOD test_escape_html_entity.
    DATA lv_wide TYPE string.

    " an entity in the input is text and escaped again - the method has no
    " notion of "already escaped", which is what makes it safe to apply once
    cl_abap_unit_assert=>assert_equals( exp = `&amp;amp; &amp;lt;`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_html( `&amp; &lt;` ) ).
    cl_abap_unit_assert=>assert_equals( exp = ``
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_html( `` ) ).
    " outside ASCII nothing is markup - an umlaut, the euro sign, an emoji
    lv_wide = utf8( `C3A420E282AC20F09F9880` ).
    cl_abap_unit_assert=>assert_equals( exp = lv_wide
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_html( lv_wide ) ).

  ENDMETHOD.

  METHOD test_class_exists_lower.

    " the answer is cached under the upper-case name, and RTTI is asked in
    " that spelling too - asked in the caller's, a class first asked in
    " lower case could be cached as missing for the whole roll area. The name comes from a typed reference (a namespace rename
    " rewrites it) and is asked here first - no other test asks for it
    DATA lo_class TYPE REF TO /z2ui5/cl_ui5_util_http.
    DATA lv_name TYPE string.
    lv_name = /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( lo_class ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( to_lower( lv_name ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( lv_name ) ).

  ENDMETHOD.

  METHOD test_class_exists_case.

    " the answer is cached per upper-case name, so the spelling of the FIRST
    " question must not decide the answer to every later one
    DATA li_app TYPE REF TO /z2ui5/if_app.
    DATA lv_name TYPE string.
    lv_name = /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( li_app ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( `zz_no_such_class_4711` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( `ZZ_NO_SUCH_CLASS_4711` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( `` ) ).
    " an interface resolves too - describe_by_name answers for every
    " global type - and the lower-case spelling gets the same answer
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( lv_name ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_class_exists( to_lower( lv_name ) ) ).

  ENDMETHOD.

  METHOD test_uuid_shape.

    DATA lv_first TYPE string.
    DATA lv_second TYPE string.
    DATA temp11 TYPE xsdboolean.
    lv_first = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    lv_second = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).

    cl_abap_unit_assert=>assert_equals( exp = 32
                                        act = strlen( lv_first ) ).
    temp11 = boolc( to_upper( lv_first ) CO `0123456789ABCDEF` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp11 ).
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
    TYPES ty_t_flat TYPE STANDARD TABLE OF ty_s_flat WITH DEFAULT KEY.
    TYPES ty_t_sorted TYPE SORTED TABLE OF ty_s_flat WITH UNIQUE KEY text.
    TYPES:
      BEGIN OF ty_s_nested,
        id   TYPE string,
        flat TYPE ty_s_flat,
      END OF ty_s_nested.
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

    METHODS test_check_table_standard FOR TESTING RAISING cx_static_check.
    METHODS test_typedescr_by_data    FOR TESTING RAISING cx_static_check.
    METHODS test_flat_components      FOR TESTING RAISING cx_static_check.
    METHODS test_flat_components_none FOR TESTING RAISING cx_static_check.
    METHODS test_flat_components_incl FOR TESTING RAISING cx_static_check.
    METHODS test_flat_components_stamp FOR TESTING RAISING cx_static_check.
    METHODS test_iso_by_stamp         FOR TESTING RAISING cx_static_check.
    METHODS test_attri_by_include     FOR TESTING RAISING cx_static_check.
    METHODS test_expand_components    FOR TESTING RAISING cx_static_check.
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

    DATA temp113 LIKE REF TO lt_std.
    DATA temp114 LIKE REF TO lt_sorted.
    DATA temp115 LIKE REF TO ls_flat.
    GET REFERENCE OF lt_std INTO temp113.
cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( temp113 ) ).
    GET REFERENCE OF lt_sorted INTO temp114.
cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( temp114 ) ).
    GET REFERENCE OF ls_flat INTO temp115.
cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( temp115 ) ).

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
    DATA temp116 LIKE REF TO lt_flat.
DATA lt_comp TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp.
    FIELD-SYMBOLS <temp117> LIKE LINE OF lt_comp.
    DATA temp118 LIKE sy-tabix.
    FIELD-SYMBOLS <temp119> LIKE LINE OF lt_comp.
    DATA temp120 LIKE sy-tabix.
    FIELD-SYMBOLS <temp121> LIKE LINE OF lt_comp.
    DATA temp122 LIKE sy-tabix.
    FIELD-SYMBOLS <temp123> LIKE LINE OF lt_comp.
    DATA temp124 LIKE sy-tabix.
    FIELD-SYMBOLS <temp125> LIKE LINE OF lt_comp.
    DATA temp126 LIKE sy-tabix.
    FIELD-SYMBOLS <temp127> LIKE LINE OF lt_comp.
    DATA temp128 LIKE sy-tabix.
    GET REFERENCE OF lt_flat INTO temp116.
lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp116 ).

    cl_abap_unit_assert=>assert_equals( exp = 5
                                        act = lines( lt_comp ) ).
    temp118 = sy-tabix.
    READ TABLE lt_comp INDEX 1 ASSIGNING <temp117>.
    sy-tabix = temp118.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `TEXT`
                                        act = <temp117>-name ).
    temp120 = sy-tabix.
    READ TABLE lt_comp INDEX 1 ASSIGNING <temp119>.
    sy-tabix = temp120.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `S`
                                        act = <temp119>-json_kind ).
    temp122 = sy-tabix.
    READ TABLE lt_comp INDEX 2 ASSIGNING <temp121>.
    sy-tabix = temp122.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `D`
                                        act = <temp121>-json_kind ).
    temp124 = sy-tabix.
    READ TABLE lt_comp INDEX 3 ASSIGNING <temp123>.
    sy-tabix = temp124.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `T`
                                        act = <temp123>-json_kind ).
    temp126 = sy-tabix.
    READ TABLE lt_comp INDEX 4 ASSIGNING <temp125>.
    sy-tabix = temp126.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = <temp125>-json_kind ).
    temp128 = sy-tabix.
    READ TABLE lt_comp INDEX 5 ASSIGNING <temp127>.
    sy-tabix = temp128.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `N`
                                        act = <temp127>-json_kind ).

  ENDMETHOD.

  METHOD test_flat_components_none.

    DATA lt_sorted TYPE ty_t_sorted.
    DATA ls_nested TYPE ty_s_nested.
    DATA lv_text TYPE string.

    " a sorted table, a nested structure, a scalar: none is flat
    DATA temp129 LIKE REF TO lt_sorted.
    DATA temp130 LIKE REF TO ls_nested.
    DATA temp131 LIKE REF TO lv_text.
    GET REFERENCE OF lt_sorted INTO temp129.
cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp129 ) ).
    GET REFERENCE OF ls_nested INTO temp130.
cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp130 ) ).
    GET REFERENCE OF lv_text INTO temp131.
cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp131 ) ).

  ENDMETHOD.

  METHOD test_flat_components_incl.

    DATA ls_incl   TYPE ty_s_with_incl.
    DATA ls_suffix TYPE ty_s_with_suffix.
    DATA ls_deep   TYPE ty_s_with_deep.

    " the fields of an include in its place, under the names the structure
    " addresses them by - the name of the include itself is none of them
    DATA temp132 LIKE REF TO ls_incl.
DATA lt_comp TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp.
    DATA temp12 TYPE xsdboolean.
    DATA temp2 LIKE sy-subrc.
    DATA temp3 LIKE sy-subrc.
    DATA temp4 LIKE sy-tabix.
    DATA temp13 TYPE xsdboolean.
    DATA temp5 LIKE sy-subrc.
    DATA temp6 LIKE sy-subrc.
    DATA temp7 LIKE sy-tabix.
    DATA temp133 LIKE REF TO ls_suffix.
    FIELD-SYMBOLS <temp134> LIKE LINE OF lt_comp.
    DATA temp135 LIKE sy-tabix.
    FIELD-SYMBOLS <temp136> LIKE LINE OF lt_comp.
    DATA temp137 LIKE sy-tabix.
    FIELD-SYMBOLS <temp138> LIKE LINE OF lt_comp.
    DATA temp139 LIKE sy-tabix.
    FIELD-SYMBOLS <temp140> LIKE LINE OF lt_comp.
    DATA temp141 LIKE sy-tabix.
    DATA temp14 TYPE xsdboolean.
    DATA temp8 LIKE sy-subrc.
    FIELD-SYMBOLS <cell> TYPE any.
    DATA temp142 LIKE LINE OF lt_comp.
    DATA lr_comp LIKE REF TO temp142.
      DATA temp15 TYPE xsdboolean.
    DATA temp143 LIKE REF TO ls_deep.
    GET REFERENCE OF ls_incl INTO temp132.
lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp132 ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_comp ) ).
    temp3 = sy-subrc.
    temp4 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `NAME` TRANSPORTING NO FIELDS.
    temp2 = sy-subrc.
    sy-subrc = temp3.
    sy-tabix = temp4.
    temp12 = boolc( temp2 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp12 ).
    temp6 = sy-subrc.
    temp7 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `ZIP` TRANSPORTING NO FIELDS.
    temp5 = sy-subrc.
    sy-subrc = temp6.
    sy-tabix = temp7.
    temp13 = boolc( temp5 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp13 ).

    GET REFERENCE OF ls_suffix INTO temp133.
lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp133 ).
    cl_abap_unit_assert=>assert_equals( exp = 6
                                        act = lines( lt_comp ) ).
    temp135 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `TEXT_X` ASSIGNING <temp134>.
    sy-tabix = temp135.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `S`
                                        act = <temp134>-json_kind ).
    temp137 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `DATE_X` ASSIGNING <temp136>.
    sy-tabix = temp137.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `D`
                                        act = <temp136>-json_kind ).
    temp139 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `FLAG_X` ASSIGNING <temp138>.
    sy-tabix = temp139.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = <temp138>-json_kind ).
    temp141 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `NUM_X` ASSIGNING <temp140>.
    sy-tabix = temp141.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `N`
                                        act = <temp140>-json_kind ).
    READ TABLE lt_comp WITH KEY name = `S_FLAT` TRANSPORTING NO FIELDS.
    temp8 = sy-subrc.
    temp14 = boolc( temp8 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp14 ).
    " every name is one the row can be read by
    LOOP AT lt_comp REFERENCE INTO lr_comp.
      UNASSIGN <cell>.
      ASSIGN COMPONENT lr_comp->name OF STRUCTURE ls_suffix TO <cell>.
      temp15 = boolc( <cell> IS ASSIGNED ).
      cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp15
                                        msg = lr_comp->name ).
    ENDLOOP.

    " an include that brings a nested structure: not flat
    GET REFERENCE OF ls_deep INTO temp143.
cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp143 ) ).

  ENDMETHOD.

  METHOD test_flat_components_stamp.

    DATA ls_stamps TYPE ty_s_stamps.

    DATA temp144 LIKE REF TO ls_stamps.
DATA lt_comp TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp.
    FIELD-SYMBOLS <temp145> LIKE LINE OF lt_comp.
    DATA temp146 LIKE sy-tabix.
    FIELD-SYMBOLS <temp147> LIKE LINE OF lt_comp.
    DATA temp148 LIKE sy-tabix.
    GET REFERENCE OF ls_stamps INTO temp144.
lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp144 ).

    temp146 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `TS` ASSIGNING <temp145>.
    sy-tabix = temp146.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `U`
                                        act = <temp145>-json_kind ).
    temp148 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `TSL` ASSIGNING <temp147>.
    sy-tabix = temp148.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `L`
                                        act = <temp147>-json_kind ).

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

    DATA temp149 TYPE REF TO cl_abap_datadescr.
    DATA lt_comp TYPE abap_component_tab.
    FIELD-SYMBOLS <temp150> LIKE LINE OF lt_comp.
    DATA temp151 LIKE sy-tabix.
    FIELD-SYMBOLS <temp152> LIKE LINE OF lt_comp.
    DATA temp153 LIKE sy-tabix.
        DATA temp154 TYPE REF TO cl_abap_datadescr.
    temp149 ?= cl_abap_typedescr=>describe_by_data( ls_with_incl ).
    lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_include(
        temp149 ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_comp ) ).
    temp151 = sy-tabix.
    READ TABLE lt_comp INDEX 1 ASSIGNING <temp150>.
    sy-tabix = temp151.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `NAME`
                                        act = <temp150>-name ).
    temp153 = sy-tabix.
    READ TABLE lt_comp INDEX 2 ASSIGNING <temp152>.
    sy-tabix = temp153.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ZIP`
                                        act = <temp152>-name ).

    " no structure: the error names it, it is no dump
    TRY.
        temp154 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
        /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_include(
            temp154 ).
        cl_abap_unit_assert=>fail( `a non-structure include must raise` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD test_expand_components.

    DATA ls_with_incl TYPE ty_s_with_incl.

    DATA temp155 TYPE REF TO cl_abap_structdescr.
    DATA lt_raw TYPE abap_component_tab.
    DATA lt_comp TYPE abap_component_tab.
    DATA temp16 TYPE xsdboolean.
    DATA temp9 LIKE sy-subrc.
    temp155 ?= cl_abap_typedescr=>describe_by_data( ls_with_incl ).
    lt_raw = temp155->get_components( ).
    lt_comp = /z2ui5/cl_ui5_util_context=>expand_components( lt_raw ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_comp ) ).
    READ TABLE lt_comp WITH KEY as_include = abap_true TRANSPORTING NO FIELDS.
    temp9 = sy-subrc.
    temp16 = boolc( temp9 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp16 ).

    " the recursion guard: past 16 levels the expansion refuses
    TRY.
        /z2ui5/cl_ui5_util_context=>expand_components( val   = lt_raw
                                                      depth = 17 ).
        cl_abap_unit_assert=>fail( `the depth guard must raise` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD test_unassign_initial.

    DATA lv_empty TYPE string.
    DATA lv_full TYPE string VALUE `x`.
    DATA lr_none TYPE REF TO data.
    DATA temp156 LIKE REF TO lv_empty.
    DATA temp157 LIKE REF TO lv_full.

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>check_unassign_initial( lr_none ) ).
    GET REFERENCE OF lv_empty INTO temp156.
cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>check_unassign_initial( temp156 ) ).
    GET REFERENCE OF lv_full INTO temp157.
cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>check_unassign_initial( temp157 ) ).

  ENDMETHOD.

  METHOD test_unassign_object.

    DATA lo_probe TYPE REF TO ltcl_attri_probe.
    DATA lr_oref TYPE REF TO data.
    DATA lo_back TYPE REF TO object.
    DATA temp17 TYPE xsdboolean.
    CREATE OBJECT lo_probe.
    GET REFERENCE OF lo_probe INTO lr_oref.

    lo_back = /z2ui5/cl_ui5_util_context=>unassign_object( lr_oref ).

    cl_abap_unit_assert=>assert_bound( lo_back ).
    temp17 = boolc( lo_back = lo_probe ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp17 ).

  ENDMETHOD.

  METHOD test_unassign_data.

    DATA lv_text TYPE string VALUE `x`.
    DATA lr_text TYPE REF TO data.
    DATA lr_outer TYPE REF TO data.
    DATA lr_back TYPE REF TO data.
    DATA temp18 TYPE xsdboolean.
    GET REFERENCE OF lv_text INTO lr_text.
    GET REFERENCE OF lr_text INTO lr_outer.

    lr_back = /z2ui5/cl_ui5_util_context=>unassign_data( lr_outer ).

    temp18 = boolc( lr_back = lr_text ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp18 ).

  ENDMETHOD.

  METHOD test_as_data_ref.

    DATA lv_text TYPE string VALUE `x`.

    DATA lr_ref TYPE REF TO data.
    FIELD-SYMBOLS <val> TYPE data.
    lr_ref = /z2ui5/cl_ui5_util_context=>conv_get_as_data_ref( lv_text ).

    cl_abap_unit_assert=>assert_bound( lr_ref ).
    ASSIGN lr_ref->* TO <val>.
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = <val> ).

  ENDMETHOD.

  METHOD test_timestampl.

    DATA lv_first TYPE timestampl.
    DATA lv_second TYPE timestampl.
    DATA temp19 TYPE xsdboolean.
    lv_first = /z2ui5/cl_ui5_util_context=>time_get_timestampl( ).
    lv_second = /z2ui5/cl_ui5_util_context=>time_get_timestampl( ).

    cl_abap_unit_assert=>assert_not_initial( lv_first ).
    temp19 = boolc( lv_second >= lv_first ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp19 ).

  ENDMETHOD.

  METHOD test_attri_by_oref.

    DATA lo_probe TYPE REF TO ltcl_attri_probe.
    DATA lt_attri TYPE abap_attrdescr_tab.
    DATA temp20 TYPE xsdboolean.
    DATA temp10 LIKE sy-subrc.
    CREATE OBJECT lo_probe.

    lt_attri = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_oref( lo_probe ).

    READ TABLE lt_attri WITH KEY name = `MV_TEXT` TRANSPORTING NO FIELDS.
    temp10 = sy-subrc.
    temp20 = boolc( temp10 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp20 ).

  ENDMETHOD.

  METHOD test_check_abap_cloud.

    " the answer is latched - the second call gives the first one's answer
    DATA lv_first TYPE abap_bool.
    lv_first = /z2ui5/cl_ui5_util_context=>check_abap_cloud( ).

    cl_abap_unit_assert=>assert_equals( exp = lv_first
                                        act = /z2ui5/cl_ui5_util_context=>check_abap_cloud( ) ).

  ENDMETHOD.

  METHOD test_sy_get.

    " the one reader of the system fields hands out what SYST holds - the
    " user the draft service binds a draft to, and a date and a time the
    " error context can print
    DATA ls_sy TYPE /z2ui5/cl_ui5_util_context=>ty_s_sy.
    ls_sy = /z2ui5/cl_ui5_util_context=>sy_get( ).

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
    DATA temp21 TYPE xsdboolean.
    DATA temp11 LIKE sy-subrc.
    DATA temp22 TYPE xsdboolean.
    DATA temp12 LIKE sy-subrc.
    TRY.
        lt_classes = /z2ui5/cl_ui5_util_context=>rtti_get_classes_impl_intf( `Z2UI5_IF_UI5_EXIT` ).
      CATCH cx_root.
        RETURN.
    ENDTRY.
    IF lt_classes IS INITIAL.
      RETURN.
    ENDIF.

    READ TABLE lt_classes WITH KEY classname = `Z2UI5_CL_UI5_USER_EXIT` TRANSPORTING NO FIELDS.
    temp11 = sy-subrc.
    temp21 = boolc( temp11 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp21 ).
    READ TABLE lt_classes WITH KEY classname = `` TRANSPORTING NO FIELDS.
    temp12 = sy-subrc.
    temp22 = boolc( temp12 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp22 ).

  ENDMETHOD.

ENDCLASS.
