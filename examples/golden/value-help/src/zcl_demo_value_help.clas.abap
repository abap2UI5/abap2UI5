CLASS zcl_demo_value_help DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA city TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    METHODS view_display.
    METHODS on_event.
ENDCLASS.


CLASS zcl_demo_value_help IMPLEMENTATION.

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
    page->a( n = `title` v = `Cities` ).
    page->tag( `Input` ).
    page->a( n = `id` v = `city` ).
    page->a( n = `value` v = client->_bind( city ) ).
    page->a( n = `showValueHelp` v = `true` ).
    page->a( n = `valueHelpRequest` v = client->_event( `HELP` ) ).
    client->view_display( root->stringify( ) ).
  ENDMETHOD.

  METHOD on_event.
    CASE client->get_event( ).
      WHEN `HELP`.
        DATA(root) = z2ui5_cl_ui5_view_builder=>factory( ).
        DATA(fragment) = root->ele( n = `FragmentDefinition` ns = `core` ).
        fragment->a( n = `xmlns` v = `sap.m` ).
        fragment->a( n = `xmlns:core` v = `sap.ui.core` ).
        DATA(dialog) = fragment->ele( `Dialog` ).
        dialog->a( n = `title` v = `Choose a city` ).
        dialog->tag( `Button` ).
        dialog->a( n = `text` v = `Berlin` ).
        dialog->a( n = `press` v = client->_event( val = `PICK` arg = `Berlin` ) ).
        dialog->tag( `Button` ).
        dialog->a( n = `text` v = `Rome` ).
        dialog->a( n = `press` v = client->_event( val = `PICK` arg = `Rome` ) ).
        DATA(footer) = dialog->ele( `endButton` ).
        footer->tag( `Button` ).
        footer->a( n = `text` v = `Close` ).
        footer->a( n = `press` v = client->follow_up_action( val = client->cs_event-popup_close ) ).
        client->popup_display( root->stringify( ) ).
      WHEN `PICK`.
        DATA(choice) = client->get_event_arg( ).
        IF choice = `Berlin` OR choice = `Rome`.
          city = choice.
          client->popup_destroy( ).
        ENDIF.
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
