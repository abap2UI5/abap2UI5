
CLASS ltcl_test DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.

    METHODS test_create          FOR TESTING RAISING cx_static_check.
    METHODS test_post_names_input FOR TESTING RAISING cx_static_check.
    METHODS test_name_attribute  FOR TESTING RAISING cx_static_check.

ENDCLASS.


CLASS ltcl_test IMPLEMENTATION.

  METHOD test_create.

    DATA lo_app TYPE REF TO /z2ui5/cl_ui5_app_hi_world.
    CREATE OBJECT lo_app TYPE /z2ui5/cl_ui5_app_hi_world.
    cl_abap_unit_assert=>assert_bound( lo_app ).

  ENDMETHOD.

  METHOD test_post_names_input.

    " the one thing the app does: BUTTON_POST answers with a message box
    " that names what was typed - driven like the browser drives it, through
    " the released roundtrip z2ui5_cl_ui5_headless (request JSON in, response
    " JSON out): the first start renders the form, the press sends what the
    " user typed into the bound input as the model delta of the event
    DATA lo_tab TYPE REF TO /z2ui5/cl_ui5_headless.
    DATA lo_json TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp2 TYPE REF TO /z2ui5/cl_ui5_app_hi_world.
    DATA lv_view TYPE string.
    DATA temp3 TYPE xsdboolean.
    DATA temp4 TYPE xsdboolean.
    DATA lv_id TYPE string.
    DATA lv_response TYPE string.
    DATA temp1 TYPE REF TO /z2ui5/cl_ui5_app_hi_world.
    CREATE OBJECT lo_tab TYPE /z2ui5/cl_ui5_headless.
    CREATE OBJECT temp2 TYPE /z2ui5/cl_ui5_app_hi_world.
    lo_json = /z2ui5/cl_ui5_ajs=>parse( lo_tab->request(
        body = `{"value":{"S_FRONT":{"ORIGIN":"https://localhost","PATHNAME":"/sap/bc/z2ui5"}}}`
        app  = temp2 ) ).

    lv_view = lo_json->get_string( `/S_FRONT/VIEWS/MAIN/XML` ).
    temp3 = boolc( lv_view CS `abap2UI5 - Hello World` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp3
                                      msg = lv_view ).
    temp4 = boolc( lv_view CS `BUTTON_POST` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp4 ).
    cl_abap_unit_assert=>assert_equals( exp = ``
                                        act = lo_json->get_string( `/MODEL/NAME` ) ).

    lv_id = lo_json->get_string( `/S_FRONT/ID` ).
    lv_response = lo_tab->request(
        |\{"value":\{"S_FRONT":\{"ID":"{ lv_id }","EVENT":"BUTTON_POST"\},"MODEL":\{"NAME":"Ada"\}\}\}| ).
    lo_json = /z2ui5/cl_ui5_ajs=>parse( lv_response ).

    " one follow-up action, the message box: [ "MESSAGE_BOX", type, text, ... ]
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_json->members( `/S_FRONT/ACTIONS` ) )
                                        msg = lv_response ).
    cl_abap_unit_assert=>assert_equals( exp = `MESSAGE_BOX`
                                        act = lo_json->get_string( `/S_FRONT/ACTIONS/1/1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Your name is Ada`
                                        act = lo_json->get_string( `/S_FRONT/ACTIONS/1/3` ) ).
    " the edit reached the attribute of the instance the draft restored
    temp1 ?= lo_tab->get_app( ).
    cl_abap_unit_assert=>assert_equals( exp = `Ada`
                                        act = temp1->name ).
    " an event does not rebuild the view - the form stays on screen
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_json->exists( `/S_FRONT/VIEWS/MAIN` ) ).

  ENDMETHOD.

  METHOD test_name_attribute.

    DATA lo_app TYPE REF TO /z2ui5/cl_ui5_app_hi_world.
    CREATE OBJECT lo_app TYPE /z2ui5/cl_ui5_app_hi_world.
    lo_app->name = `Test Name`.
    cl_abap_unit_assert=>assert_equals( exp = `Test Name`
                                        act = lo_app->name ).

  ENDMETHOD.

ENDCLASS.
