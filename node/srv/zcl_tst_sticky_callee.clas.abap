CLASS zcl_tst_sticky_callee DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.

    DATA hits TYPE i.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    METHODS view_display.
  PRIVATE SECTION.
ENDCLASS.


CLASS zcl_tst_sticky_callee IMPLEMENTATION.

  METHOD z2ui5_if_app~main.

    me->client = client.

    " Fixture of the stateful-session spec (node/tests/sessions.spec.js):
    " the app zcl_tst_sticky calls from inside its stateful session. It
    " never touches the session itself - a value help, a confirm popup -
    " counts its events and leaves on BACK. The session it was called in is
    " the user's, not the caller's: it must still be there on every one of
    " these roundtrips and after the leave
    IF client->check_on_navigated( ).
      view_display( ).

    ELSEIF client->check_on_event( `HIT` ).
      hits = hits + 1.

    ELSEIF client->check_on_event( `BACK` ).
      client->nav_app_leave( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.
    DATA view TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA page TYPE REF TO z2ui5_cl_ui5_view_builder.

    view = z2ui5_cl_ui5_view_builder=>factory( ).
    page = view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`        v = `sap.m`
        )->a( n = `xmlns:mvc`    v = `sap.ui.core.mvc`
        )->ele( `Page`
            )->a( n = `title` v = `STICKY CALLEE` ).

    page->tag( `Text`
        )->a( n = `text` v = client->_bind( hits ) ).
    page->tag( `Button`
        )->a( n = `text`  v = `hit`
        )->a( n = `press` v = client->_event( `HIT` ) ).
    page->tag( `Button`
        )->a( n = `text`  v = `back`
        )->a( n = `press` v = client->_event( `BACK` ) ).

    client->view_display( view->stringify( ) ).
  ENDMETHOD.

ENDCLASS.
