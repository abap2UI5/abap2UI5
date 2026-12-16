CLASS zcl_tst_nav_hub DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA input TYPE string.

  PROTECTED SECTION.
    DATA client  TYPE REF TO z2ui5_if_client.
    DATA counter TYPE i.
    METHODS view_display.
  PRIVATE SECTION.
ENDCLASS.


CLASS zcl_tst_nav_hub IMPLEMENTATION.

  METHOD z2ui5_if_app~main.
    DATA lo_detail TYPE REF TO zcl_tst_nav_detail.

    me->client = client.

    IF client->check_on_navigated( ).
      view_display( ).

    ELSEIF client->check_on_event( ).
      CASE client->get_event( ).
        WHEN `INC`.
          counter = counter + 1.
          view_display( ).
        WHEN `GO_DETAIL`.
          lo_detail = NEW #( ).
          client->nav_app_call( lo_detail ).
      ENDCASE.
    ENDIF.

  ENDMETHOD.


  METHOD view_display.
    DATA view TYPE REF TO z2ui5_cl_ui5_view_builder.
    DATA page TYPE REF TO z2ui5_cl_ui5_view_builder.

    client->follow_up_action( val   = client->cs_event-hash_routing
                              t_arg = VALUE #( ( client->cs_nav_mode-fresh ) ) ).

    view = z2ui5_cl_ui5_view_builder=>factory( ).
    page = view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`        v = `sap.m`
        )->a( n = `xmlns:mvc`    v = `sap.ui.core.mvc`
        )->a( n = `displayBlock` v = `true`
        )->a( n = `height`       v = `100%`
        )->ele( `Shell`
            )->ele( `Page`
                )->a( n = `title` v = `NAV HUB FRESH` ).

    page->tag( `Label`
        )->a( n = `text` v = `hub-marker` ).
    page->tag( `Input`
        )->a( n = `value` v = client->_bind( input ) ).
    page->tag( `Button`
        )->a( n = `text`  t = |increment ({ counter })|
        )->a( n = `press` v = client->_event( `INC` ) ).
    page->tag( `Button`
        )->a( n = `text`  v = `go-detail`
        )->a( n = `press` v = client->_event( `GO_DETAIL` ) ).
    " cs_event-hash_back wired in the view (no roundtrip): embedded on a
    " host's page it must leave the host's history alone (embedded spec)
    page->tag( `Button`
        )->a( n = `text`  v = `hash-back`
        )->a( n = `press` v = client->follow_up_action( val = client->cs_event-hash_back ) ).

    client->view_display( view->stringify( ) ).
  ENDMETHOD.

ENDCLASS.
