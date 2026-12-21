CLASS zcl_demo_navigation DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA product TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    METHODS view_display.
    METHODS on_event.
ENDCLASS.


CLASS zcl_demo_navigation IMPLEMENTATION.

  METHOD z2ui5_if_app~main.
    me->client = client.
    IF client->check_on_navigated( ).
      view_display( ).
    ELSEIF client->check_on_event( ).
      on_event( ).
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
    page->a( n = `title` v = `Home` ).
    page->tag( `Label` ).
    page->a( n = `text` v = `Product` ).
    page->a( n = `labelFor` v = `product` ).
    page->tag( `Input` ).
    page->a( n = `id` v = `product` ).
    page->a( n = `value` v = client->_bind( product ) ).
    page->tag( `Button` ).
    page->a( n = `text` v = `Open` ).
    page->a( n = `press` v = client->_event( `OPEN` ) ).
    client->view_display( root->stringify( ) ).
  ENDMETHOD.

  METHOD on_event.
    CASE client->get_event( ).
      WHEN `OPEN`.
        DATA(child) = NEW zcl_demo_navigation_detail( ).
        child->product = product.
        client->nav_app_call( child ).
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
