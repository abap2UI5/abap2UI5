CLASS zcl_tst_row_actions DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    TYPES: BEGIN OF ty_row,
             id    TYPE string,
             title TYPE string,
             owner TYPE string,
           END OF ty_row.
    DATA rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    DATA pending_id TYPE string.
    METHODS view_display.
    METHODS on_event.
    METHODS show_owner IMPORTING row TYPE ty_row.
ENDCLASS.


CLASS zcl_tst_row_actions IMPLEMENTATION.

  METHOD z2ui5_if_app~main.
    me->client = client.
    IF client->check_on_init( ).
      rows = VALUE #( ( id = `17` title = `Invoice` owner = `Kim` )
                      ( id = `42` title = `Invoice` owner = `Pat` ) ).
      view_display( ).
    ELSEIF client->check_on_navigated( ).
      view_display( ).
    ELSEIF client->check_on_event( ).
      on_event( ).
    ENDIF.
  ENDMETHOD.

  METHOD view_display.
    DATA(view) = z2ui5_cl_ui5_view_builder=>factory( ).
    DATA(table) = view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns`        v = `sap.m`
        )->a( n = `xmlns:mvc`    v = `sap.ui.core.mvc`
        )->a( n = `displayBlock` v = `true`
        )->a( n = `height`       v = `100%`
        )->ele( `Page`
            )->a( n = `title` v = `Documents`
            )->ele( `Table`
                )->a( n = `items` v = client->_bind( rows ) ).

    DATA(columns) = table->ele( `columns` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `ID` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `Document` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `Action` ).

    DATA(cells) = table->ele( `items` )->ele( `ColumnListItem` )->ele( `cells` ).
    cells->tag( `Text` )->a( n = `text` v = `{ID}` ).
    cells->tag( `Link`
        )->a( n = `text`  v = `{TITLE}`
        )->a( n = `press` v = client->_event( val = `OWNER` arg = `${ID}` ) ).
    cells->tag( `Button`
        )->a( n = `text`  v = `Delete`
        )->a( n = `press` v = client->_event( val = `ASK` arg = `${ID}` ) ).
    client->view_display( view->stringify( ) ).
  ENDMETHOD.

  METHOD on_event.
    CASE client->get_event( ).
      WHEN `OWNER` OR `ASK`.
        DATA(row) = VALUE ty_row( rows[ id = client->get_event_arg( ) ] OPTIONAL ).
        IF row-id IS INITIAL.
          RETURN.
        ENDIF.
        IF client->get_event( ) = `OWNER`.
          show_owner( row ).
        ELSE.
          pending_id = row-id.
          client->message_box_display( text    = |Delete document { pending_id }?|
                                       type    = `confirm`
                                       actions = VALUE #( ( `Yes` ) ( `No` ) )
                                       onclose = `ANSWER`
                                       initialfocus = `No` ).
        ENDIF.
      WHEN `ANSWER`.
        IF to_upper( client->get_event_arg( ) ) = `YES` AND pending_id IS NOT INITIAL.
          DELETE rows WHERE id = pending_id.
        ENDIF.
        CLEAR pending_id.
    ENDCASE.
  ENDMETHOD.

  METHOD show_owner.
    DATA(popup) = z2ui5_cl_ui5_view_builder=>factory(
        )->ele( n = `FragmentDefinition` ns = `core`
            )->a( n = `xmlns`      v = `sap.m`
            )->a( n = `xmlns:core` v = `sap.ui.core`
            )->ele( `Dialog`
                )->a( n = `title` v = `Owner`
                )->tag( `Text`
                    )->a( n = `text` t = row-owner
                )->ele( `endButton`
                    )->tag( `Button`
                        )->a( n = `text`  v = `Close`
                        )->a( n = `press` v = client->follow_up_action( val = client->cs_event-popup_close ) ).
    client->popup_display( popup->stringify( ) ).
  ENDMETHOD.

ENDCLASS.
