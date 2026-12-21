CLASS zcl_demo_file_upload DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA content TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    METHODS view_display.
    METHODS on_event.
ENDCLASS.


CLASS zcl_demo_file_upload IMPLEMENTATION.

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
    view->a( n = `xmlns:cc` v = `z2ui5.cc` ).
    view->a( n = `displayBlock` v = `true` ).
    view->a( n = `height` v = `100%` ).
    DATA(page) = view->ele( `Page` ).
    page->a( n = `title` v = `Upload` ).
    page->tag( n = `FileUploader` ns = `cc` ).
    page->a( n = `value` v = client->_bind( content ) ).
    page->a( n = `maximumFileSize` v = `1` ).
    page->a( n = `checkDirectUpload` v = `true` ).
    page->a( n = `upload` v = client->_event( `UPLOAD` ) ).
    page->a( n = `fileSizeExceed` v = client->_event( `LIMIT` ) ).
    client->view_display( root->stringify( ) ).
  ENDMETHOD.

  METHOD on_event.
    CASE client->get_event( ).
      WHEN `UPLOAD`.
        IF content IS NOT INITIAL.
          CLEAR content.
          client->message_toast_display( `File received` ).
        ENDIF.
      WHEN `LIMIT`.
        client->message_toast_display( `Maximum size is 1 MB` ).
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
