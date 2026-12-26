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

  METHOD test_url_param_startup_enc.

    " a value that was percent-encoded before the launchpad packed it comes
    " out as a query string carries it - one level is the wrapper's
    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    FIELD-SYMBOLS <temp15> LIKE LINE OF lt_params.
    DATA temp16 LIKE sy-tabix.
    FIELD-SYMBOLS <temp17> LIKE LINE OF lt_params.
    DATA temp18 LIKE sy-tabix.
    lt_params = /z2ui5/cl_ui5_util_context=>url_param_get_tab(
                          `?sap-startup-params=app_start%3D%252FNS%252FCL_X%26a%3Dx%2526y%253Dz` ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_params ) ).
    temp16 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `app_start` ASSIGNING <temp15>.
    sy-tabix = temp16.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `%2FNS%2FCL_X`
                                        act = <temp15>-v ).
    temp18 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `a` ASSIGNING <temp17>.
    sy-tabix = temp18.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `x%26y%3Dz`
                                        act = <temp17>-v ).

  ENDMETHOD.

  METHOD test_url_param_startup.
    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    FIELD-SYMBOLS <temp19> LIKE LINE OF lt_params.
    DATA temp20 LIKE sy-tabix.
    FIELD-SYMBOLS <temp21> LIKE LINE OF lt_params.
    DATA temp22 LIKE sy-tabix.
    FIELD-SYMBOLS <temp23> LIKE LINE OF lt_params.
    DATA temp24 LIKE sy-tabix.
    FIELD-SYMBOLS <temp25> LIKE LINE OF lt_params.
    DATA temp26 LIKE sy-tabix.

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
    temp20 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `x` ASSIGNING <temp19>.
    sy-tabix = temp20.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `1`
                                        act = <temp19>-v ).
    temp22 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `sap-client` ASSIGNING <temp21>.
    sy-tabix = temp22.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `100`
                                        act = <temp21>-v ).
    temp24 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `app_start` ASSIGNING <temp23>.
    sy-tabix = temp24.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `foo`
                                        act = <temp23>-v ).
    temp26 = sy-tabix.
    READ TABLE lt_params WITH KEY n = `y` ASSIGNING <temp25>.
    sy-tabix = temp26.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `2`
                                        act = <temp25>-v ).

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
    DATA temp27 TYPE xstring.
    DATA lv_ff TYPE string.
    DATA lv_raw TYPE string.
    DATA temp28 TYPE xstring.
    DATA lv_nonchar TYPE string.
    temp27 = `0C`.
    lv_ff = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( temp27 ).
    lv_raw = |a&b<c>d"e'f{ /z2ui5/cl_ui5_util_context=>cv_char_util_newline }| &&
                   |{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }{ lv_ff }g|.
    cl_abap_unit_assert=>assert_equals( exp = `a&amp;b&lt;c&gt;d&quot;e'f&#xA;&#x9;g`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_xml( lv_raw ) ).

    " the non-characters U+FFFE and U+FFFF are dropped like a control
    " character - the XMLView parser refuses the document for one of them
    temp28 = `EFBFBE` && `EFBFBF`.
    lv_nonchar = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( temp28 ).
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

    DATA temp29 TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    DATA temp30 LIKE LINE OF temp29.
    CLEAR temp29.
    temp30-n = `a`.
    temp30-v = `1`.
    INSERT temp30 INTO TABLE temp29.
    temp30-n = `b`.
    temp30-v = `2`.
    INSERT temp30 INTO TABLE temp29.
    lt_params = temp29.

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

    DATA lt_comp TYPE abap_component_tab.
    FIELD-SYMBOLS <temp31> LIKE LINE OF lt_comp.
    DATA temp32 LIKE sy-tabix.
    FIELD-SYMBOLS <temp33> LIKE LINE OF lt_comp.
    DATA temp34 LIKE sy-tabix.
    FIELD-SYMBOLS <temp35> LIKE LINE OF lt_comp.
    DATA temp36 LIKE sy-tabix.
    DATA temp5 TYPE xsdboolean.
    DATA temp1 LIKE sy-subrc.
    lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( ls_with_incl ).

    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lt_comp ) ).
    temp32 = sy-tabix.
    READ TABLE lt_comp INDEX 1 ASSIGNING <temp31>.
    sy-tabix = temp32.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `NAME`
                                        act = <temp31>-name ).
    temp34 = sy-tabix.
    READ TABLE lt_comp INDEX 2 ASSIGNING <temp33>.
    sy-tabix = temp34.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `CITY`
                                        act = <temp33>-name ).
    temp36 = sy-tabix.
    READ TABLE lt_comp INDEX 3 ASSIGNING <temp35>.
    sy-tabix = temp36.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ZIP`
                                        act = <temp35>-name ).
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
    FIELD-SYMBOLS <temp37> LIKE LINE OF lt_comp.
    DATA temp38 LIKE sy-tabix.
    FIELD-SYMBOLS <temp39> LIKE LINE OF lt_comp.
    DATA temp40 LIKE sy-tabix.
    FIELD-SYMBOLS <temp41> LIKE LINE OF lt_comp.
    DATA temp42 LIKE sy-tabix.
    FIELD-SYMBOLS <temp43> LIKE LINE OF lt_comp.
    DATA temp44 LIKE sy-tabix.
    DATA temp45 LIKE LINE OF lt_comp.
    DATA lr_comp LIKE REF TO temp45.
      FIELD-SYMBOLS <lv_field> TYPE any.
    lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( ls_struc ).

    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = lines( lt_comp ) ).
    temp38 = sy-tabix.
    READ TABLE lt_comp INDEX 1 ASSIGNING <temp37>.
    sy-tabix = temp38.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ID`
                                        act = <temp37>-name ).
    temp40 = sy-tabix.
    READ TABLE lt_comp INDEX 2 ASSIGNING <temp39>.
    sy-tabix = temp40.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `NAME_IN`
                                        act = <temp39>-name ).
    temp42 = sy-tabix.
    READ TABLE lt_comp INDEX 3 ASSIGNING <temp41>.
    sy-tabix = temp42.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `CITY_IN`
                                        act = <temp41>-name ).
    temp44 = sy-tabix.
    READ TABLE lt_comp INDEX 4 ASSIGNING <temp43>.
    sy-tabix = temp44.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ZIP`
                                        act = <temp43>-name ).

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
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `<p>a</p>` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `a</DIV>` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `a<br>b` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `a<BR/>b` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `a<br />b` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `<hr>` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `<img src="x.png">` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>html_check( `a<br` ) ).
    " a business text whose placeholder only starts like one is no markup
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>html_check( `Amount <Gross> missing` ) ).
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
    DATA temp46 TYPE cl_abap_structdescr=>component_table.
    DATA temp47 LIKE LINE OF temp46.
    DATA temp1 TYPE REF TO cl_abap_datadescr.
    DATA lt_comp LIKE temp46.
    DATA lo_tab TYPE REF TO cl_abap_tabledescr.
    DATA lr_tab TYPE REF TO data.
    DATA temp6 TYPE xsdboolean.
    DATA temp7 TYPE xsdboolean.
    DATA lr_back TYPE REF TO data.
    CLEAR temp46.
    temp47-name = `COL1`.
    temp1 ?= cl_abap_datadescr=>describe_by_data( lv_col ).
    temp47-type = temp1.
    INSERT temp47 INTO TABLE temp46.
    lt_comp = temp46.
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

  METHOD test_printable_xstring.

    " both byte-like kinds render as their hex digits: an xstring handed to
    " the framework exception as its text was UNKNOWN_ERROR, a fixed-length
    " x beside it was not
    DATA lv_xstring TYPE xstring.
    DATA lv_hex     TYPE x LENGTH 2.
    lv_xstring = `0AFF`.

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_printable( lv_xstring ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_printable( lv_hex ) ).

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

    cl_abap_unit_assert=>assert_equals( exp = abap_true act =
        /z2ui5/cl_ui5_util_context=>rtti_check_same_type( a = lr_int
                                                         b = lr_int2 ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act =
        /z2ui5/cl_ui5_util_context=>rtti_check_same_type( a = lr_int
                                                         b = lr_string ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act =
        /z2ui5/cl_ui5_util_context=>rtti_check_same_type( a = lr_tab
                                                         b = lr_string ) ).
    " a reference that is not bound has no type to be the same
    cl_abap_unit_assert=>assert_equals( exp = abap_false act =
        /z2ui5/cl_ui5_util_context=>rtti_check_same_type( a = lr_int
                                                         b = lr_none ) ).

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
    FIELD-SYMBOLS <temp48> LIKE LINE OF lt_attri.
    DATA temp49 LIKE sy-tabix.
    FIELD-SYMBOLS <temp50> LIKE LINE OF lt_attri.
    DATA temp51 LIKE sy-tabix.
    TRY.
        RAISE EXCEPTION TYPE ltcl_rtti_cx
          EXPORTING
            detail = `  the detail  `.
      CATCH cx_root INTO lx ##NO_HANDLER.
    ENDTRY.

    lt_attri = /z2ui5/cl_ui5_util_context=>error_get_attributes( lx ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_attri ) ).
    temp49 = sy-tabix.
    READ TABLE lt_attri INDEX 1 ASSIGNING <temp48>.
    sy-tabix = temp49.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MV_DETAIL`
                                        act = <temp48>-n ).
    temp51 = sy-tabix.
    READ TABLE lt_attri INDEX 1 ASSIGNING <temp50>.
    sy-tabix = temp51.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `the detail`
                                        act = <temp50>-v ).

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

    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    DATA temp2 TYPE REF TO ltcl_msg_cx_const.
    FIELD-SYMBOLS <temp52> LIKE LINE OF lt_msg.
    DATA temp53 LIKE sy-tabix.
    FIELD-SYMBOLS <temp54> LIKE LINE OF lt_msg.
    DATA temp55 LIKE sy-tabix.
    FIELD-SYMBOLS <temp56> LIKE LINE OF lt_msg.
    DATA temp57 LIKE sy-tabix.
    FIELD-SYMBOLS <temp58> LIKE LINE OF lt_msg.
    DATA temp59 LIKE sy-tabix.
    CREATE OBJECT temp2 TYPE ltcl_msg_cx_const.
    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( temp2 ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    temp53 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp52>.
    sy-tabix = temp53.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = <temp52>-type ).
    temp55 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp54>.
    sy-tabix = temp55.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `the text of get_text`
                                        act = <temp54>-text ).
    temp57 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp56>.
    sy-tabix = temp57.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_differs( exp = ltcl_msg_cx_const=>type
                                         act = <temp56>-type ).
    temp59 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp58>.
    sy-tabix = temp59.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_differs( exp = ltcl_msg_cx_const=>text
                                         act = <temp58>-text ).

  ENDMETHOD.

  METHOD test_msg_cx_empty_attri.

    " TEXT and TYPE are public attributes the class does not fill: the
    " message keeps what the exception itself says - it was an entry with
    " neither a text nor a type, a message box with nothing in it
    DATA lx TYPE REF TO ltcl_msg_cx.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp60> LIKE LINE OF lt_msg.
    DATA temp61 LIKE sy-tabix.
    FIELD-SYMBOLS <temp62> LIKE LINE OF lt_msg.
    DATA temp63 LIKE sy-tabix.
    FIELD-SYMBOLS <temp64> LIKE LINE OF lt_msg.
    DATA temp65 LIKE sy-tabix.
    FIELD-SYMBOLS <temp66> LIKE LINE OF lt_msg.
    DATA temp67 LIKE sy-tabix.
    CREATE OBJECT lx TYPE ltcl_msg_cx.
    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( lx ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    temp61 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp60>.
    sy-tabix = temp61.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `the text of get_text`
                                        act = <temp60>-text ).
    temp63 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp62>.
    sy-tabix = temp63.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = <temp62>-type ).

    " an attribute that IS filled still says it over the exception's own
    lx->text = `the attribute's text`.
    lx->type = `W`.
    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( lx ).

    temp65 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp64>.
    sy-tabix = temp65.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `the attribute's text`
                                        act = <temp64>-text ).
    temp67 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp66>.
    sy-tabix = temp67.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `W`
                                        act = <temp66>-type ).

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

    DATA temp68 TYPE ty_s_msg_like.
    DATA ls_empty LIKE temp68.
    CLEAR temp68.
    ls_empty = temp68.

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
    DATA temp69 TYPE ty_s_item.
    DATA temp70 TYPE ty_s_item.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp71> LIKE LINE OF lt_msg.
    DATA temp72 LIKE sy-tabix.
    FIELD-SYMBOLS <temp73> LIKE LINE OF lt_msg.
    DATA temp74 LIKE sy-tabix.
    FIELD-SYMBOLS <temp75> LIKE LINE OF lt_msg.
    DATA temp76 LIKE sy-tabix.
    FIELD-SYMBOLS <temp77> LIKE LINE OF lt_msg.
    DATA temp78 LIKE sy-tabix.
    " the envelope's own type says Success and must NOT reach the messages
    ls_env-type = `S`.
    CLEAR temp69.
    temp69-type = `E`.
    temp69-message = `first`.
    INSERT temp69 INTO TABLE ls_env-item.
    CLEAR temp70.
    temp70-type = `W`.
    temp70-message = `second`.
    INSERT temp70 INTO TABLE ls_env-item.

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( ls_env ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_msg ) ).
    temp72 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp71>.
    sy-tabix = temp72.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `first`
                                        act = <temp71>-text ).
    temp74 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp73>.
    sy-tabix = temp74.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = <temp73>-type ).
    temp76 = sy-tabix.
    READ TABLE lt_msg INDEX 2 ASSIGNING <temp75>.
    sy-tabix = temp76.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `second`
                                        act = <temp75>-text ).
    temp78 = sy-tabix.
    READ TABLE lt_msg INDEX 2 ASSIGNING <temp77>.
    sy-tabix = temp78.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `W`
                                        act = <temp77>-type ).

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

    DATA temp79 TYPE ty_s_mesg.
    DATA ls_mesg LIKE temp79.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp80> LIKE LINE OF lt_msg.
    DATA temp81 LIKE sy-tabix.
    FIELD-SYMBOLS <temp82> LIKE LINE OF lt_msg.
    DATA temp83 LIKE sy-tabix.
    FIELD-SYMBOLS <temp84> LIKE LINE OF lt_msg.
    DATA temp85 LIKE sy-tabix.
    FIELD-SYMBOLS <temp86> LIKE LINE OF lt_msg.
    DATA temp87 LIKE sy-tabix.
    CLEAR temp79.
    temp79-msgty = `W`.
    temp79-arbgb = `VL`.
    temp79-txtnr = `042`.
    temp79-text = `a warning`.
    ls_mesg = temp79.

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( ls_mesg ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    temp81 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp80>.
    sy-tabix = temp81.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `W`
                                        act = <temp80>-type ).
    temp83 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp82>.
    sy-tabix = temp83.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `VL`
                                        act = <temp82>-id ).
    temp85 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp84>.
    sy-tabix = temp85.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `042`
                                        act = <temp84>-no ).
    temp87 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp86>.
    sy-tabix = temp87.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `a warning`
                                        act = <temp86>-text ).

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

    DATA temp88 TYPE ty_s_t100.
    DATA ls_t100 LIKE temp88.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp89> LIKE LINE OF lt_msg.
    DATA temp90 LIKE sy-tabix.
    FIELD-SYMBOLS <temp91> LIKE LINE OF lt_msg.
    DATA temp92 LIKE sy-tabix.
    FIELD-SYMBOLS <temp93> LIKE LINE OF lt_msg.
    DATA temp94 LIKE sy-tabix.
    FIELD-SYMBOLS <temp95> LIKE LINE OF lt_msg.
    DATA temp96 LIKE sy-tabix.
    CLEAR temp88.
    temp88-id = `z2ui5_test`.
    temp88-number = '001'.
    temp88-type = `E`.
    temp88-message_v1 = `4711`.
    ls_t100 = temp88.

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( ls_t100 ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    " the parts the walk mapped by name, whatever the message class says
    temp90 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp89>.
    sy-tabix = temp90.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Z2UI5_TEST`
                                        act = <temp89>-id ).
    temp92 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp91>.
    sy-tabix = temp92.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = <temp91>-type ).
    temp94 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp93>.
    sy-tabix = temp94.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `4711`
                                        act = <temp93>-v1 ).
    " and a text was assembled rather than left blank
    temp96 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp95>.
    sy-tabix = temp96.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_not_initial( <temp95>-text ).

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
    DATA temp97 TYPE string_table.
    DATA lv_name LIKE LINE OF lt_name.
      DATA lv_cause TYPE i.
      DATA temp8 TYPE xsdboolean.
      DATA lv_text TYPE string.
      DATA temp9 TYPE xsdboolean.
    CLEAR temp97.
    INSERT `UNSPECIFIC` INTO TABLE temp97.
    INSERT `UNAUTHORIZED` INTO TABLE temp97.
    INSERT `NOT_FOUND` INTO TABLE temp97.
    INSERT `CONFLICT` INTO TABLE temp97.
    INSERT `LOCKED` INTO TABLE temp97.
    INSERT `DEPENDENCY` INTO TABLE temp97.
    INSERT `NOT_IMPLEMENTED` INTO TABLE temp97.
    INSERT `DISABLED` INTO TABLE temp97.
    INSERT `READONLY` INTO TABLE temp97.
    lt_name = temp97.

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
    DATA temp99 TYPE ty_s_plain.
    DATA ls_plain LIKE temp99.
    CLEAR temp99.
    temp99-name = `Ada`.
    temp99-city = `London`.
    ls_plain = temp99.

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
    DATA temp100 TYPE abap_component_tab.
    DATA temp101 LIKE LINE OF temp100.
    DATA temp102 TYPE abap_component_tab.
    DATA temp103 LIKE LINE OF temp102.
    DATA temp104 TYPE abap_component_tab.
    DATA temp105 LIKE LINE OF temp104.
    DATA temp106 TYPE abap_component_tab.
    DATA temp107 LIKE LINE OF temp106.

    lo_str = cl_abap_elemdescr=>get_string( ).

    CLEAR temp100.
    temp101-name = `PRODUCT_ID`.
    temp101-type = lo_str.
    INSERT temp101 INTO TABLE temp100.
    lo_key  = cl_abap_structdescr=>create( temp100 ).
    CLEAR temp102.
    temp103-name = `CAUSE`.
    temp103-type = cl_abap_elemdescr=>get_i( ).
    INSERT temp103 INTO TABLE temp102.
    lo_fail = cl_abap_structdescr=>create( temp102 ).

    CLEAR temp104.
    temp105-name = `%FAIL`.
    temp105-type = lo_fail.
    INSERT temp105 INTO TABLE temp104.
    temp105-name = `%TKY`.
    temp105-type = lo_key.
    INSERT temp105 INTO TABLE temp104.
    temp105-name = `%PID`.
    temp105-type = lo_str.
    INSERT temp105 INTO TABLE temp104.
    temp105-name = `%CID`.
    temp105-type = lo_str.
    INSERT temp105 INTO TABLE temp104.
    lt_comp = temp104.
    lo_row  = cl_abap_structdescr=>create( lt_comp ).
    lo_rows = cl_abap_tabledescr=>create( lo_row ).
    CLEAR temp106.
    temp107-name = `BOOKINGS`.
    temp107-type = lo_rows.
    INSERT temp107 INTO TABLE temp106.
    lo_top  = cl_abap_structdescr=>create( temp106 ).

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
    FIELD-SYMBOLS <temp3> LIKE LINE OF lt_msg.
    DATA temp4 LIKE sy-tabix.
    DATA lt_any TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp108> LIKE LINE OF lt_any.
    DATA temp109 LIKE sy-tabix.
    lr_failed = failed_bookings( ).
    ASSIGN lr_failed->* TO <failed>.

    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = /z2ui5/cl_ui5_util_context=>check_is_rap_struct( <failed> ) ).

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_rap( <failed> ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_msg ) ).
    temp4 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp3>.
    sy-tabix = temp4.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_msg = <temp3>.
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = ls_msg-type ).
    cl_abap_unit_assert=>assert_equals( exp = `BOOKINGS: Entity is locked`
                                        act = ls_msg-text ).
    " marked as a RAP message - what text_default reads it by
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = ls_msg-is_rap ).

    " the same rows through the generic door every popup takes
    lt_any = /z2ui5/cl_ui5_util_context=>msg_get_t( <failed> ).
    temp109 = sy-tabix.
    READ TABLE lt_any INDEX 1 ASSIGNING <temp108>.
    sy-tabix = temp109.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = ls_msg-text
                                        act = <temp108>-text ).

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
    DATA temp110 TYPE REF TO cl_abap_classdescr.
    DATA temp111 TYPE abap_component_tab.
    DATA temp112 LIKE LINE OF temp111.
    DATA temp113 TYPE abap_component_tab.
    DATA temp114 LIKE LINE OF temp113.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp115> LIKE LINE OF lt_msg.
    DATA temp116 LIKE sy-tabix.
    FIELD-SYMBOLS <temp117> LIKE LINE OF lt_msg.
    DATA temp118 LIKE sy-tabix.

    lo_str = cl_abap_elemdescr=>get_string( ).
    temp110 ?= cl_abap_typedescr=>describe_by_name( `CX_ROOT` ).
    lo_ref = cl_abap_refdescr=>create(
      temp110 ).
    CLEAR temp111.
    temp112-name = `%MSG`.
    temp112-type = lo_ref.
    INSERT temp112 INTO TABLE temp111.
    temp112-name = `%PID`.
    temp112-type = lo_str.
    INSERT temp112 INTO TABLE temp111.
    lo_row  = cl_abap_structdescr=>create( temp111 ).
    lo_rows = cl_abap_tabledescr=>create( lo_row ).
    CLEAR temp113.
    temp114-name = `BOOKINGS`.
    temp114-type = lo_rows.
    INSERT temp114 INTO TABLE temp113.
    lo_top  = cl_abap_structdescr=>create( temp113 ).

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
    temp116 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp115>.
    sy-tabix = temp116.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_char_cp( exp = `*booking date in the past*`
                                         act = <temp115>-text ).
    temp118 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp117>.
    sy-tabix = temp118.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = <temp117>-is_rap ).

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

    DATA temp119 TYPE ltcl_data_box=>ty_t_row.
    DATA temp120 LIKE LINE OF temp119.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    CLEAR temp119.
    temp120-carrid = `LH`.
    temp120-seats = 12.
    INSERT temp120 INTO TABLE temp119.
    lt_row = temp119.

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
    DATA temp5 TYPE ltcl_data_box=>ty_t_row.
    DATA temp6 LIKE LINE OF temp5.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.

    CLEAR ls_node.
    ls_node-name = `root`.
    CLEAR temp5.
    temp6-carrid = `LH`.
    temp6-seats = 1.
    INSERT temp6 INTO TABLE temp5.
    ls_node-nodes = temp5.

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

    DATA temp121 TYPE ltcl_data_box=>ty_t_row.
    DATA temp122 LIKE LINE OF temp121.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    CLEAR temp121.
    temp122-carrid = `</ul><script>`.
    INSERT temp122 INTO TABLE temp121.
    lt_row = temp121.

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
      DATA temp123 TYPE ltcl_data_box=>ty_s_row.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    DATA temp10 TYPE xsdboolean.

    DO 105 TIMES.
      CLEAR temp123.
      temp123-seats = sy-index.
      INSERT temp123 INTO TABLE lt_row.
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
    DATA temp7 TYPE ty_t_row.
    DATA temp8 LIKE LINE OF temp7.
    DATA lr_outer TYPE REF TO data.
    DATA lr_2 TYPE REF TO data.
    DATA lr_3 TYPE REF TO data.
    DATA lr_4 TYPE REF TO data.
    DATA lr_5 TYPE REF TO data.
    DATA ls_box TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg_box.
    CREATE DATA lr_six.
    CLEAR lr_six->*.
    lr_six->*-name = `l1`.
    CLEAR temp7.
    temp8-carrid = `l2`.
    INSERT temp8 INTO TABLE temp7.
    lr_six->*-nodes = temp7.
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
    FIELD-SYMBOLS <temp124> LIKE LINE OF lt_param.
    DATA temp125 LIKE sy-tabix.
    FIELD-SYMBOLS <temp126> LIKE LINE OF lt_param.
    DATA temp127 LIKE sy-tabix.
    FIELD-SYMBOLS <temp128> LIKE LINE OF lt_param.
    DATA temp129 LIKE sy-tabix.
    lt_param = /z2ui5/cl_ui5_util_context=>url_param_get_tab( `?debug&a=1` ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_param ) ).
    temp125 = sy-tabix.
    READ TABLE lt_param INDEX 1 ASSIGNING <temp124>.
    sy-tabix = temp125.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `debug`
                                        act = <temp124>-n ).
    temp127 = sy-tabix.
    READ TABLE lt_param INDEX 1 ASSIGNING <temp126>.
    sy-tabix = temp127.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp126>-v ).
    temp129 = sy-tabix.
    READ TABLE lt_param INDEX 2 ASSIGNING <temp128>.
    sy-tabix = temp129.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `1`
                                        act = <temp128>-v ).

  ENDMETHOD.

  METHOD test_url_create_empty_value.

    " an empty LAST value keeps its `=` - only the separator behind it goes
    DATA lt_params TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.

    DATA temp130 TYPE /z2ui5/cl_ui5_util_context=>ty_t_name_value.
    DATA temp131 LIKE LINE OF temp130.
    CLEAR temp130.
    temp131-n = `a`.
    temp131-v = `1`.
    INSERT temp131 INTO TABLE temp130.
    temp131-n = `b`.
    temp131-v = ``.
    INSERT temp131 INTO TABLE temp130.
    lt_params = temp130.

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
        DATA temp132 TYPE xstring.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.

    " bytes that are no UTF-8 - a lone continuation byte - are reported as
    " such, not as a missing codepage API
    TRY.
        temp132 = `41FF42`.
        /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( temp132 ).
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

    DATA temp133 LIKE REF TO lt_std.
    DATA temp134 LIKE REF TO lt_sorted.
    DATA temp135 LIKE REF TO ls_flat.
    GET REFERENCE OF lt_std INTO temp133.
cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( temp133 ) ).
    GET REFERENCE OF lt_sorted INTO temp134.
cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( temp134 ) ).
    GET REFERENCE OF ls_flat INTO temp135.
cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( temp135 ) ).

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
    DATA temp136 LIKE REF TO lt_flat.
DATA lt_comp TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp.
    FIELD-SYMBOLS <temp137> LIKE LINE OF lt_comp.
    DATA temp138 LIKE sy-tabix.
    FIELD-SYMBOLS <temp139> LIKE LINE OF lt_comp.
    DATA temp140 LIKE sy-tabix.
    FIELD-SYMBOLS <temp141> LIKE LINE OF lt_comp.
    DATA temp142 LIKE sy-tabix.
    FIELD-SYMBOLS <temp143> LIKE LINE OF lt_comp.
    DATA temp144 LIKE sy-tabix.
    FIELD-SYMBOLS <temp145> LIKE LINE OF lt_comp.
    DATA temp146 LIKE sy-tabix.
    FIELD-SYMBOLS <temp147> LIKE LINE OF lt_comp.
    DATA temp148 LIKE sy-tabix.
    GET REFERENCE OF lt_flat INTO temp136.
lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp136 ).

    cl_abap_unit_assert=>assert_equals( exp = 5
                                        act = lines( lt_comp ) ).
    temp138 = sy-tabix.
    READ TABLE lt_comp INDEX 1 ASSIGNING <temp137>.
    sy-tabix = temp138.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `TEXT`
                                        act = <temp137>-name ).
    temp140 = sy-tabix.
    READ TABLE lt_comp INDEX 1 ASSIGNING <temp139>.
    sy-tabix = temp140.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `S`
                                        act = <temp139>-json_kind ).
    temp142 = sy-tabix.
    READ TABLE lt_comp INDEX 2 ASSIGNING <temp141>.
    sy-tabix = temp142.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `D`
                                        act = <temp141>-json_kind ).
    temp144 = sy-tabix.
    READ TABLE lt_comp INDEX 3 ASSIGNING <temp143>.
    sy-tabix = temp144.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `T`
                                        act = <temp143>-json_kind ).
    temp146 = sy-tabix.
    READ TABLE lt_comp INDEX 4 ASSIGNING <temp145>.
    sy-tabix = temp146.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = <temp145>-json_kind ).
    temp148 = sy-tabix.
    READ TABLE lt_comp INDEX 5 ASSIGNING <temp147>.
    sy-tabix = temp148.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `N`
                                        act = <temp147>-json_kind ).

  ENDMETHOD.

  METHOD test_flat_components_none.

    TYPES temp1 TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
DATA lt_scalar TYPE temp1.
    DATA lt_sorted_nested TYPE ty_t_sorted_nested.
    DATA ls_nested TYPE ty_s_nested.
    DATA lv_text TYPE string.

    " a table of scalars, a table of nested rows, a nested structure, a
    " scalar: none is flat - whatever the table kind
    DATA temp149 LIKE REF TO lt_scalar.
    DATA temp150 LIKE REF TO lt_sorted_nested.
    DATA temp151 LIKE REF TO ls_nested.
    DATA temp152 LIKE REF TO lv_text.
    GET REFERENCE OF lt_scalar INTO temp149.
cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp149 ) ).
    GET REFERENCE OF lt_sorted_nested INTO temp150.
cl_abap_unit_assert=>assert_initial(
        /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp150 ) ).
    GET REFERENCE OF ls_nested INTO temp151.
cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp151 ) ).
    GET REFERENCE OF lv_text INTO temp152.
cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp152 ) ).

  ENDMETHOD.

  METHOD test_flat_components_incl.

    DATA ls_incl   TYPE ty_s_with_incl.
    DATA ls_suffix TYPE ty_s_with_suffix.
    DATA ls_deep   TYPE ty_s_with_deep.

    " the fields of an include in its place, under the names the structure
    " addresses them by - the name of the include itself is none of them
    DATA temp153 LIKE REF TO ls_incl.
DATA lt_comp TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp.
    DATA temp12 TYPE xsdboolean.
    DATA temp2 LIKE sy-subrc.
    DATA temp3 LIKE sy-subrc.
    DATA temp4 LIKE sy-tabix.
    DATA temp13 TYPE xsdboolean.
    DATA temp5 LIKE sy-subrc.
    DATA temp6 LIKE sy-subrc.
    DATA temp7 LIKE sy-tabix.
    DATA temp154 LIKE REF TO ls_suffix.
    FIELD-SYMBOLS <temp155> LIKE LINE OF lt_comp.
    DATA temp156 LIKE sy-tabix.
    FIELD-SYMBOLS <temp157> LIKE LINE OF lt_comp.
    DATA temp158 LIKE sy-tabix.
    FIELD-SYMBOLS <temp159> LIKE LINE OF lt_comp.
    DATA temp160 LIKE sy-tabix.
    FIELD-SYMBOLS <temp161> LIKE LINE OF lt_comp.
    DATA temp162 LIKE sy-tabix.
    DATA temp14 TYPE xsdboolean.
    DATA temp8 LIKE sy-subrc.
    FIELD-SYMBOLS <cell> TYPE any.
    DATA temp163 LIKE LINE OF lt_comp.
    DATA lr_comp LIKE REF TO temp163.
      DATA temp15 TYPE xsdboolean.
    DATA temp164 LIKE REF TO ls_deep.
    GET REFERENCE OF ls_incl INTO temp153.
lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp153 ).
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

    GET REFERENCE OF ls_suffix INTO temp154.
lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp154 ).
    cl_abap_unit_assert=>assert_equals( exp = 6
                                        act = lines( lt_comp ) ).
    temp156 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `TEXT_X` ASSIGNING <temp155>.
    sy-tabix = temp156.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `S`
                                        act = <temp155>-json_kind ).
    temp158 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `DATE_X` ASSIGNING <temp157>.
    sy-tabix = temp158.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `D`
                                        act = <temp157>-json_kind ).
    temp160 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `FLAG_X` ASSIGNING <temp159>.
    sy-tabix = temp160.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = <temp159>-json_kind ).
    temp162 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `NUM_X` ASSIGNING <temp161>.
    sy-tabix = temp162.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `N`
                                        act = <temp161>-json_kind ).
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
    GET REFERENCE OF ls_deep INTO temp164.
cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp164 ) ).

  ENDMETHOD.

  METHOD test_flat_components_stamp.

    DATA ls_stamps TYPE ty_s_stamps.

    DATA temp165 LIKE REF TO ls_stamps.
DATA lt_comp TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp.
    FIELD-SYMBOLS <temp166> LIKE LINE OF lt_comp.
    DATA temp167 LIKE sy-tabix.
    FIELD-SYMBOLS <temp168> LIKE LINE OF lt_comp.
    DATA temp169 LIKE sy-tabix.
    GET REFERENCE OF ls_stamps INTO temp165.
lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp165 ).

    temp167 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `TS` ASSIGNING <temp166>.
    sy-tabix = temp167.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `U`
                                        act = <temp166>-json_kind ).
    temp169 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `TSL` ASSIGNING <temp168>.
    sy-tabix = temp169.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `L`
                                        act = <temp168>-json_kind ).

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

    DATA temp170 TYPE REF TO cl_abap_datadescr.
    DATA lt_comp TYPE abap_component_tab.
    FIELD-SYMBOLS <temp171> LIKE LINE OF lt_comp.
    DATA temp172 LIKE sy-tabix.
    FIELD-SYMBOLS <temp173> LIKE LINE OF lt_comp.
    DATA temp174 LIKE sy-tabix.
        DATA temp175 TYPE REF TO cl_abap_datadescr.
    temp170 ?= cl_abap_typedescr=>describe_by_data( ls_with_incl ).
    lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_include(
        temp170 ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_comp ) ).
    temp172 = sy-tabix.
    READ TABLE lt_comp INDEX 1 ASSIGNING <temp171>.
    sy-tabix = temp172.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `NAME`
                                        act = <temp171>-name ).
    temp174 = sy-tabix.
    READ TABLE lt_comp INDEX 2 ASSIGNING <temp173>.
    sy-tabix = temp174.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ZIP`
                                        act = <temp173>-name ).

    " no structure: the error names it, it is no dump
    TRY.
        temp175 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
        /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_include(
            temp175 ).
        cl_abap_unit_assert=>fail( `a non-structure include must raise` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD test_attri_by_include_view.

    DATA ls_all TYPE ty_s_incl_all.
    DATA lt_name TYPE string_table.
    FIELD-SYMBOLS <cell> TYPE any.

    DATA temp176 TYPE REF TO cl_abap_structdescr.
    DATA lo_struct LIKE temp176.
    DATA lt_comp TYPE abap_component_tab.
    DATA temp177 LIKE LINE OF lt_comp.
    DATA lr_comp LIKE REF TO temp177.
      DATA temp16 TYPE xsdboolean.
    FIELD-SYMBOLS <temp178> LIKE LINE OF lt_comp.
    DATA temp179 LIKE sy-tabix.
    FIELD-SYMBOLS <temp180> LIKE LINE OF lt_comp.
    DATA temp181 LIKE sy-tabix.
    FIELD-SYMBOLS <temp182> LIKE LINE OF lt_comp.
    DATA temp183 LIKE sy-tabix.
    DATA lt_view TYPE abap_component_view_tab.
    DATA temp184 LIKE LINE OF lt_view.
    DATA lr_view LIKE REF TO temp184.
      DATA lv_tabix LIKE sy-tabix.
      FIELD-SYMBOLS <temp185> LIKE LINE OF lt_comp.
      DATA temp186 LIKE sy-tabix.
      FIELD-SYMBOLS <temp187> LIKE LINE OF lt_comp.
      DATA temp188 LIKE sy-tabix.
      DATA temp17 TYPE xsdboolean.
    DATA lt_any TYPE abap_component_tab.
    temp176 ?= cl_abap_typedescr=>describe_by_data( ls_all ).
    lo_struct = temp176.
    lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_include( lo_struct ).

    " a plain include, an include of an include, and an include with a
    " suffix that has an include itself: every field once, in the order of
    " the structure, under the name the structure addresses it by - the
    " suffix on the fields of the inner include too, and the names of the
    " includes themselves (S_STREET, S_PHONE) are none of them.
    " Not in here: an include that has a NAME inside an include with a
    " suffix. The transpiled runtime describes that one shape differently
    " from a system - its included view lists the inner name as a field -
    " so the test would pin the runtime, not the method
    LOOP AT lt_comp REFERENCE INTO lr_comp.
      INSERT lr_comp->name INTO TABLE lt_name.
      cl_abap_unit_assert=>assert_equals( exp = abap_false act = lr_comp->as_include
                                         msg = lr_comp->name ).
      cl_abap_unit_assert=>assert_initial( act = lr_comp->suffix
                                           msg = lr_comp->name ).
      UNASSIGN <cell>.
      ASSIGN COMPONENT lr_comp->name OF STRUCTURE ls_all TO <cell>.
      temp16 = boolc( <cell> IS ASSIGNED ).
      cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp16
                                        msg = lr_comp->name ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = `ID NAME STREET CITY PHONE_O FAX_O ZIP`
                                        act = concat_lines_of( table = lt_name
                                                               sep   = ` ` ) ).

    " the types are those of the fields, not of the includes
    temp179 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `PHONE_O` ASSIGNING <temp178>.
    sy-tabix = temp179.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_date
                                        act = <temp178>-type->type_kind ).
    temp181 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `FAX_O` ASSIGNING <temp180>.
    sy-tabix = temp181.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_int
                                        act = <temp180>-type->type_kind ).
    temp183 = sy-tabix.
    READ TABLE lt_comp WITH KEY name = `CITY` ASSIGNING <temp182>.
    sy-tabix = temp183.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_string
                                        act = <temp182>-type->type_kind ).

    " row for row the included view of the structure - the source
    " rtti_get_flat_components and ajson read
    lt_view = lo_struct->get_included_view( ).
    cl_abap_unit_assert=>assert_equals( exp = lines( lt_view )
                                        act = lines( lt_comp ) ).
    LOOP AT lt_view REFERENCE INTO lr_view.
      lv_tabix = sy-tabix.
      temp186 = sy-tabix.
      READ TABLE lt_comp INDEX lv_tabix ASSIGNING <temp185>.
      sy-tabix = temp186.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = lr_view->name
                                          act = <temp185>-name ).
      temp188 = sy-tabix.
      READ TABLE lt_comp INDEX lv_tabix ASSIGNING <temp187>.
      sy-tabix = temp188.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp17 = boolc( <temp187>-type = lr_view->type ).
      cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp17
                                        msg = lr_view->name ).
    ENDLOOP.

    " and what rtti_get_t_attri_by_any answers for the structure
    lt_any = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( ls_all ).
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
    DATA temp189 LIKE REF TO ls_flat.
DATA lt_exp TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp.
    DATA temp190 LIKE REF TO lt_std.
    DATA temp191 LIKE REF TO lt_sorted.
    DATA temp192 LIKE REF TO lt_hashed.
    DATA temp193 TYPE ltcl_coverage=>ty_s_flat.
    DATA temp194 TYPE ltcl_coverage=>ty_s_flat.
    DATA temp195 LIKE REF TO lt_sorted.
    DATA temp196 LIKE REF TO lt_hashed.
    DATA temp197 LIKE REF TO lt_sorted.
    DATA temp198 LIKE REF TO lt_hashed.
    GET REFERENCE OF ls_flat INTO temp189.
lt_exp = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp189 ).
    cl_abap_unit_assert=>assert_equals( exp = 5
                                        act = lines( lt_exp ) ).
    GET REFERENCE OF lt_std INTO temp190.
cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp190 ) ).
    GET REFERENCE OF lt_sorted INTO temp191.
cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp191 ) ).
    GET REFERENCE OF lt_hashed INTO temp192.
cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp192 ) ).

    CLEAR temp193.
    temp193-text = `a`.
    INSERT temp193 INTO TABLE lt_sorted.
    CLEAR temp194.
    temp194-text = `a`.
    INSERT temp194 INTO TABLE lt_hashed.
    GET REFERENCE OF lt_sorted INTO temp195.
cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp195 ) ).
    GET REFERENCE OF lt_hashed INTO temp196.
cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( temp196 ) ).

    " the table kind is not in the answer - it is still asked here
    GET REFERENCE OF lt_sorted INTO temp197.
cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( temp197 ) ).
    GET REFERENCE OF lt_hashed INTO temp198.
cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( temp198 ) ).

  ENDMETHOD.

  METHOD test_unassign_initial.

    DATA lv_empty TYPE string.
    DATA lv_full TYPE string VALUE `x`.
    DATA lr_none TYPE REF TO data.
    DATA temp199 LIKE REF TO lv_empty.
    DATA temp200 LIKE REF TO lv_full.

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>check_unassign_initial( lr_none ) ).
    GET REFERENCE OF lv_empty INTO temp199.
cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>check_unassign_initial( temp199 ) ).
    GET REFERENCE OF lv_full INTO temp200.
cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>check_unassign_initial( temp200 ) ).

  ENDMETHOD.

  METHOD test_unassign_object.

    DATA lo_probe TYPE REF TO ltcl_attri_probe.
    DATA lr_oref TYPE REF TO data.
    DATA lo_back TYPE REF TO object.
    DATA temp18 TYPE xsdboolean.
    CREATE OBJECT lo_probe.
    GET REFERENCE OF lo_probe INTO lr_oref.

    lo_back = /z2ui5/cl_ui5_util_context=>unassign_object( lr_oref ).

    cl_abap_unit_assert=>assert_bound( lo_back ).
    temp18 = boolc( lo_back = lo_probe ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp18 ).

  ENDMETHOD.

  METHOD test_unassign_data.

    DATA lv_text TYPE string VALUE `x`.
    DATA lr_text TYPE REF TO data.
    DATA lr_outer TYPE REF TO data.
    DATA lr_back TYPE REF TO data.
    DATA temp19 TYPE xsdboolean.
    GET REFERENCE OF lv_text INTO lr_text.
    GET REFERENCE OF lr_text INTO lr_outer.

    lr_back = /z2ui5/cl_ui5_util_context=>unassign_data( lr_outer ).

    temp19 = boolc( lr_back = lr_text ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp19 ).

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
    DATA temp20 TYPE xsdboolean.
    lv_first = /z2ui5/cl_ui5_util_context=>time_get_timestampl( ).
    lv_second = /z2ui5/cl_ui5_util_context=>time_get_timestampl( ).

    cl_abap_unit_assert=>assert_not_initial( lv_first ).
    temp20 = boolc( lv_second >= lv_first ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp20 ).

  ENDMETHOD.

  METHOD test_attri_by_oref.

    DATA lo_probe TYPE REF TO ltcl_attri_probe.
    DATA lt_attri TYPE abap_attrdescr_tab.
    DATA temp21 TYPE xsdboolean.
    DATA temp9 LIKE sy-subrc.
    CREATE OBJECT lo_probe.

    lt_attri = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_oref( lo_probe ).

    READ TABLE lt_attri WITH KEY name = `MV_TEXT` TRANSPORTING NO FIELDS.
    temp9 = sy-subrc.
    temp21 = boolc( temp9 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp21 ).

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
    DATA temp22 TYPE xsdboolean.
    DATA temp10 LIKE sy-subrc.
    DATA temp23 TYPE xsdboolean.
    DATA temp11 LIKE sy-subrc.
    TRY.
        lt_classes = /z2ui5/cl_ui5_util_context=>rtti_get_classes_impl_intf( `Z2UI5_IF_UI5_EXIT` ).
      CATCH cx_root.
        RETURN.
    ENDTRY.
    IF lt_classes IS INITIAL.
      RETURN.
    ENDIF.

    READ TABLE lt_classes WITH KEY classname = `Z2UI5_CL_UI5_USER_EXIT` TRANSPORTING NO FIELDS.
    temp10 = sy-subrc.
    temp22 = boolc( temp10 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp22 ).
    READ TABLE lt_classes WITH KEY classname = `` TRANSPORTING NO FIELDS.
    temp11 = sy-subrc.
    temp23 = boolc( temp11 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp23 ).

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
    TYPES ty_t_order TYPE STANDARD TABLE OF ty_s_order WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_return,
        type    TYPE c LENGTH 1,
        id      TYPE c LENGTH 20,
        number  TYPE n LENGTH 3,
        message TYPE c LENGTH 220,
      END OF ty_s_return.
    TYPES ty_t_return TYPE STANDARD TABLE OF ty_s_return WITH DEFAULT KEY.
    " TEXT is a message component by its name and not by its kind
    TYPES:
      BEGIN OF ty_s_text_tab,
        order_id TYPE c LENGTH 10,
        text     TYPE string_table,
      END OF ty_s_text_tab.
    TYPES ty_t_text_tab TYPE STANDARD TABLE OF ty_s_text_tab WITH DEFAULT KEY.
    " a business row with a column that happens to be called TYPE
    TYPES:
      BEGIN OF ty_s_typed,
        order_id TYPE c LENGTH 10,
        type     TYPE c LENGTH 4,
      END OF ty_s_typed.
    TYPES ty_t_typed TYPE STANDARD TABLE OF ty_s_typed WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_envelope,
        position TYPE i,
        item     TYPE ty_t_return,
      END OF ty_s_envelope.
    TYPES ty_t_envelope TYPE STANDARD TABLE OF ty_s_envelope WITH DEFAULT KEY.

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
        DATA lx_error TYPE REF TO /z2ui5/cx_ui5_util_error.
    " the lookup of Standard ABAP: where it fails - as in a runtime without
    " SEO_INTERFACE_IMPLEM_GET_ALL - the exception is the one of this
    " catalog with its cause, never an empty list and never an exception of
    " the runtime; where the function module is there, an interface the
    " repository does not know has no classes
    TRY.
        cl_abap_unit_assert=>assert_initial(
            /z2ui5/cl_ui5_util_context=>rtti_get_classes_intf_std( `ZIF_THIS_INTF_DOES_NOT_EXIST` ) ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_error.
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
        DATA lx_std TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA lx_cloud TYPE REF TO /z2ui5/cx_ui5_util_error.
      FIELD-SYMBOLS <temp201> LIKE LINE OF lt_text.
      DATA temp202 LIKE sy-tabix.
      FIELD-SYMBOLS <temp9> LIKE LINE OF lt_text.
      DATA temp10 LIKE sy-tabix.

    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_classes_intf_std( `ZIF_THIS_INTF_DOES_NOT_EXIST` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_std.
        INSERT lx_std->get_text( ) INTO TABLE lt_text.
    ENDTRY.
    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_classes_intf_cloud( `ZIF_THIS_INTF_DOES_NOT_EXIST` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_cloud.
        INSERT lx_cloud->get_text( ) INTO TABLE lt_text.
    ENDTRY.

    IF lines( lt_text ) = 2.
      temp202 = sy-tabix.
      READ TABLE lt_text INDEX 1 ASSIGNING <temp201>.
      sy-tabix = temp202.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp10 = sy-tabix.
      READ TABLE lt_text INDEX 2 ASSIGNING <temp9>.
      sy-tabix = temp10.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = <temp201>
                                          act = <temp9> ).
    ENDIF.
  ENDMETHOD.

  METHOD classes_intf_no_description.
    " the row keeps its two components - a dynamic caller declares them -
    " and the description is filled by nobody
    DATA ls_class TYPE /z2ui5/cl_ui5_util_context=>ty_s_class_descr.
        DATA lt_class TYPE /z2ui5/cl_ui5_util_context=>ty_t_classes.

    TRY.
        lt_class = /z2ui5/cl_ui5_util_context=>rtti_get_classes_impl_intf( `Z2UI5_IF_UI5_EXIT` ).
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
    DATA temp203 LIKE REF TO lt_order.
    DATA temp204 LIKE REF TO ls_order.
    DATA temp205 LIKE REF TO lv_text.
    DATA temp206 LIKE REF TO ls_order.
DATA temp24 TYPE xsdboolean.
    GET REFERENCE OF lt_order INTO temp203.
cl_abap_unit_assert=>assert_equals(
        exp = cl_abap_typedescr=>kind_table
        act = /z2ui5/cl_ui5_util_context=>rtti_describe_by_data_ref( temp203 )->kind ).
    GET REFERENCE OF ls_order INTO temp204.
cl_abap_unit_assert=>assert_equals(
        exp = cl_abap_typedescr=>kind_struct
        act = /z2ui5/cl_ui5_util_context=>rtti_describe_by_data_ref( temp204 )->kind ).
    GET REFERENCE OF lv_text INTO temp205.
cl_abap_unit_assert=>assert_equals(
        exp = cl_abap_typedescr=>typekind_string
        act = /z2ui5/cl_ui5_util_context=>rtti_describe_by_data_ref( temp205 )->type_kind ).

    " the same object describe_by_data gives - descriptions are singletons
    GET REFERENCE OF ls_order INTO temp206.
temp24 = boolc( /z2ui5/cl_ui5_util_context=>rtti_describe_by_data_ref( temp206 )
= cl_abap_typedescr=>describe_by_data( ls_order ) ).
cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp24 ).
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
        DATA lx_error TYPE REF TO /z2ui5/cx_ui5_util_error.

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( lr_data ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_namespaced( lr_data ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>rtti_check_wide_numbers( lr_data ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( lr_data ) ).
    TRY.
        /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( lr_data ).
        cl_abap_unit_assert=>fail( `an unbound reference must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_error.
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
    DATA temp207 TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg.
    DATA ls_msg TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg.
    DATA temp208 TYPE /z2ui5/cl_ui5_util_context=>ty_s_msg.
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
    CLEAR temp207.
    ls_msg = /z2ui5/cl_ui5_util_context=>msg_map( name = `ARBGB`
                                                       val  = `ZMSG`
                                                       msg  = temp207 ).
    cl_abap_unit_assert=>assert_equals( exp = `ZMSG`
                                        act = ls_msg-id ).
    ls_msg = /z2ui5/cl_ui5_util_context=>msg_map( name = `TXTNR`
                                                 val  = `007`
                                                 msg  = ls_msg ).
    cl_abap_unit_assert=>assert_equals( exp = `007`
                                        act = ls_msg-no ).
    cl_abap_unit_assert=>assert_equals( exp = `ZMSG`
                                        act = ls_msg-id ).
    CLEAR temp208.
    ls_msg = /z2ui5/cl_ui5_util_context=>msg_map( name = `ORDER_ID`
                                                 val  = `4711`
                                                 msg  = temp208 ).
    cl_abap_unit_assert=>assert_initial( ls_msg ).
  ENDMETHOD.

  METHOD msg_check_struct_shapes.
    DATA ls_order    TYPE ty_s_order.
    DATA ls_return   TYPE ty_s_return.
    DATA ls_text_tab TYPE ty_s_text_tab.
    DATA ls_typed    TYPE ty_s_typed.
    DATA ls_envelope TYPE ty_s_envelope.

    " no component of a message: cannot carry one
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>msg_check_struct( ls_order ) ).
    " a component with the name of one that is a table: msg_map skips it
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = /z2ui5/cl_ui5_util_context=>msg_check_struct( ls_text_tab ) ).
    " a message row, a row with one column named like a message component,
    " an envelope whose ITEM holds the messages
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>msg_check_struct( ls_return ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>msg_check_struct( ls_typed ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = /z2ui5/cl_ui5_util_context=>msg_check_struct( ls_envelope ) ).
  ENDMETHOD.

  METHOD msg_tab_business_rows.
    DATA lt_order    TYPE ty_t_order.
    DATA lt_text_tab TYPE ty_t_text_tab.
      DATA temp209 TYPE ltcl_shared_helpers=>ty_s_order.
    DATA temp210 TYPE ltcl_shared_helpers=>ty_s_text_tab.
    DATA temp11 TYPE string_table.
    FIELD-SYMBOLS <temp211> LIKE LINE OF lt_order.
    DATA temp212 LIKE sy-tabix.

    " a business table has no messages - none of its rows is mapped, where
    " every filled row used to come back as an entry with nothing in it
    DO 2000 TIMES.
      CLEAR temp209.
      temp209-order_id = sy-index.
      temp209-customer = `ACME`.
      temp209-amount = sy-index.
      INSERT temp209 INTO TABLE lt_order.
    ENDDO.
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>msg_get_t( lt_order ) ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>msg_get_internal_tab( lt_order ) ).

    CLEAR temp210.
    temp210-order_id = `1`.
    CLEAR temp11.
    INSERT `a` INTO TABLE temp11.
    temp210-text = temp11.
    INSERT temp210 INTO TABLE lt_text_tab.
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_util_context=>msg_get_t( lt_text_tab ) ).

    " the one structure keeps its documented row without a text
    temp212 = sy-tabix.
    READ TABLE lt_order INDEX 1 ASSIGNING <temp211>.
    sy-tabix = temp212.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( /z2ui5/cl_ui5_util_context=>msg_get_t( <temp211> ) ) ).
  ENDMETHOD.

  METHOD msg_tab_message_rows.
    DATA lt_return TYPE ty_t_return.

    " a message table is read as before: one entry per filled row
    DATA temp213 TYPE ltcl_shared_helpers=>ty_s_return.
    DATA temp214 TYPE ltcl_shared_helpers=>ty_s_return.
    DATA temp215 TYPE ltcl_shared_helpers=>ty_s_return.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp216> LIKE LINE OF lt_msg.
    DATA temp217 LIKE sy-tabix.
    FIELD-SYMBOLS <temp218> LIKE LINE OF lt_msg.
    DATA temp219 LIKE sy-tabix.
    FIELD-SYMBOLS <temp220> LIKE LINE OF lt_msg.
    DATA temp221 LIKE sy-tabix.
    FIELD-SYMBOLS <temp222> LIKE LINE OF lt_msg.
    DATA temp223 LIKE sy-tabix.
    FIELD-SYMBOLS <temp224> LIKE LINE OF lt_msg.
    DATA temp225 LIKE sy-tabix.
    CLEAR temp213.
    temp213-type = `E`.
    temp213-id = `ZMSG`.
    temp213-number = `001`.
    temp213-message = `first`.
    INSERT temp213 INTO TABLE lt_return.
    CLEAR temp214.
    INSERT temp214 INTO TABLE lt_return.
    CLEAR temp215.
    temp215-type = `W`.
    temp215-message = `second`.
    INSERT temp215 INTO TABLE lt_return.

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( lt_return ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_msg ) ).
    temp217 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp216>.
    sy-tabix = temp217.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `first`
                                        act = <temp216>-text ).
    temp219 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp218>.
    sy-tabix = temp219.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `E`
                                        act = <temp218>-type ).
    temp221 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp220>.
    sy-tabix = temp221.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ZMSG`
                                        act = <temp220>-id ).
    temp223 = sy-tabix.
    READ TABLE lt_msg INDEX 2 ASSIGNING <temp222>.
    sy-tabix = temp223.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `second`
                                        act = <temp222>-text ).
    temp225 = sy-tabix.
    READ TABLE lt_msg INDEX 2 ASSIGNING <temp224>.
    sy-tabix = temp225.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `W`
                                        act = <temp224>-type ).
  ENDMETHOD.

  METHOD msg_tab_named_like_a_message.
    DATA lt_typed TYPE ty_t_typed.

    " a row type with one column named like a message component is still
    " mapped row by row - what such an entry is, its readers decide, as
    " before (an entry without a text is dropped by the message box)
    DATA temp226 TYPE ltcl_shared_helpers=>ty_s_typed.
    DATA temp227 TYPE ltcl_shared_helpers=>ty_s_typed.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp228> LIKE LINE OF lt_msg.
    DATA temp229 LIKE sy-tabix.
    CLEAR temp226.
    temp226-order_id = `1`.
    temp226-type = `ZOR`.
    INSERT temp226 INTO TABLE lt_typed.
    CLEAR temp227.
    temp227-order_id = `2`.
    temp227-type = `ZRE`.
    INSERT temp227 INTO TABLE lt_typed.

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( lt_typed ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_msg ) ).
    temp229 = sy-tabix.
    READ TABLE lt_msg INDEX 2 ASSIGNING <temp228>.
    sy-tabix = temp229.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ZRE`
                                        act = <temp228>-type ).
  ENDMETHOD.

  METHOD msg_tab_envelope_rows.
    DATA lt_envelope TYPE ty_t_envelope.

    " rows whose ITEM holds the messages: the envelope has no message
    " component of its own and is read all the same
    DATA temp230 TYPE ltcl_shared_helpers=>ty_s_envelope.
    DATA temp13 TYPE ltcl_shared_helpers=>ty_t_return.
    DATA temp14 LIKE LINE OF temp13.
    DATA temp231 TYPE ltcl_shared_helpers=>ty_s_envelope.
    DATA temp15 TYPE ltcl_shared_helpers=>ty_t_return.
    DATA temp16 LIKE LINE OF temp15.
    DATA lt_msg TYPE /z2ui5/cl_ui5_util_context=>ty_t_msg.
    FIELD-SYMBOLS <temp232> LIKE LINE OF lt_msg.
    DATA temp233 LIKE sy-tabix.
    FIELD-SYMBOLS <temp234> LIKE LINE OF lt_msg.
    DATA temp235 LIKE sy-tabix.
    CLEAR temp230.
    temp230-position = 1.
    CLEAR temp13.
    temp14-type = `E`.
    temp14-message = `in the item`.
    INSERT temp14 INTO TABLE temp13.
    temp230-item = temp13.
    INSERT temp230 INTO TABLE lt_envelope.
    CLEAR temp231.
    temp231-position = 2.
    CLEAR temp15.
    temp16-type = `S`.
    temp16-message = `and one more`.
    INSERT temp16 INTO TABLE temp15.
    temp231-item = temp15.
    INSERT temp231 INTO TABLE lt_envelope.

    lt_msg = /z2ui5/cl_ui5_util_context=>msg_get_t( lt_envelope ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_msg ) ).
    temp233 = sy-tabix.
    READ TABLE lt_msg INDEX 1 ASSIGNING <temp232>.
    sy-tabix = temp233.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `in the item`
                                        act = <temp232>-text ).
    temp235 = sy-tabix.
    READ TABLE lt_msg INDEX 2 ASSIGNING <temp234>.
    sy-tabix = temp235.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `and one more`
                                        act = <temp234>-text ).
  ENDMETHOD.

ENDCLASS.
