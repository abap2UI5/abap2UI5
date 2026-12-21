CLASS zcl_demo_master_detail_detail DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA product TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    METHODS view_display.
ENDCLASS.


CLASS zcl_demo_master_detail_detail IMPLEMENTATION.

  METHOD z2ui5_if_app~main.
    me->client = client.
    IF client->check_on_navigated( ).
      view_display( ).
    ENDIF.
  ENDMETHOD.

  METHOD view_display.
    DATA(root) = z2ui5_cl_ui5_view_builder=>factory( ).
    DATA(view) = root->ele( n = `View` ns = `mvc` ).
    view->a( n = `xmlns` v = `sap.m` ).
    view->a( n = `xmlns:mvc` v = `sap.ui.core.mvc` ).
    view->a( n = `displayBlock` v = `true` ).
    view->a( n = `height` v = `100%` ).
    DATA(page) = view->ele( `Page` ).
    page->a( n = `title` v = `Details` ).
    page->tag( `Text` ).
    page->a( n = `text` v = client->_bind( product ) ).
    page->tag( `Button` ).
    page->a( n = `text` v = `Back` ).
    page->a( n = `press` v = client->_event_nav_app_leave( ) ).
    client->view_display( root->stringify( ) ).
  ENDMETHOD.

ENDCLASS.
