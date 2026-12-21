CLASS zcl_demo_hello_world DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA name TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    METHODS view_display.
    METHODS on_event.
ENDCLASS.


CLASS zcl_demo_hello_world IMPLEMENTATION.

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
    page->a( n = `title` v = `Greeting` ).
    page->tag( `Label` ).
    page->a( n = `text` v = `Name` ).
    page->a( n = `labelFor` v = `name` ).
    page->tag( `Input` ).
    page->a( n = `id` v = `name` ).
    page->a( n = `value` v = client->_bind( name ) ).
    page->tag( `Button` ).
    page->a( n = `text` v = `Send` ).
    page->a( n = `press` v = client->_event( `SEND` ) ).
    client->view_display( root->stringify( ) ).
  ENDMETHOD.

  METHOD on_event.
    CASE client->get_event( ).
      WHEN `SEND`.
        client->message_toast_display( |Hello { name }| ).
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
