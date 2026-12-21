CLASS zcl_demo_form_validation DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA name TYPE string.
    DATA birthday TYPE string.
    DATA country TYPE string.
    DATA active TYPE abap_bool.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    METHODS view_display.
    METHODS on_event.
ENDCLASS.


CLASS zcl_demo_form_validation IMPLEMENTATION.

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
    view->a( n = `xmlns:core` v = `sap.ui.core` ).
    view->a( n = `displayBlock` v = `true` ).
    view->a( n = `height` v = `100%` ).
    DATA(page) = view->ele( `Page` ).
    page->a( n = `title` v = `Registration` ).
    page->tag( `Label` ).
    page->a( n = `text` v = `Name` ).
    page->a( n = `labelFor` v = `name` ).
    page->tag( `Input` ).
    page->a( n = `id` v = `name` ).
    page->a( n = `value` v = client->_bind( name ) ).
    page->tag( `CheckBox` ).
    page->a( n = `text` v = `Active` ).
    page->a( n = `selected` v = client->_bind( active ) ).
    page->tag( `DatePicker` ).
    page->a( n = `id` v = `birthday` ).
    page->a( n = `value` v = client->_bind( birthday ) ).
    DATA(options) = page->ele( `Select` ).
    options->a( n = `selectedKey` v = client->_bind( country ) ).
    DATA(items) = options->ele( `items` ).
    items->tag( n = `Item` ns = `core` ).
    items->a( n = `key` v = `Germany` ).
    items->a( n = `text` v = `Germany` ).
    items->tag( n = `Item` ns = `core` ).
    items->a( n = `key` v = `France` ).
    items->a( n = `text` v = `France` ).
    items->tag( n = `Item` ns = `core` ).
    items->a( n = `key` v = `Italy` ).
    items->a( n = `text` v = `Italy` ).
    page->tag( `Button` ).
    page->a( n = `text` v = `Save` ).
    page->a( n = `press` v = client->_event( `SAVE` ) ).
    client->view_display( root->stringify( ) ).
  ENDMETHOD.

  METHOD on_event.
    CASE client->get_event( ).
      WHEN `SAVE`.
        IF condense( name ) IS INITIAL.
          client->message_box_display( text = `Enter a name` type = `error` ).
        ELSE.
          client->message_toast_display( `Saved` ).
        ENDIF.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
