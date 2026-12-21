CLASS zcl_demo_popup_details DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    TYPES: BEGIN OF ty_row,
             id TYPE string,
             name TYPE string,
             quantity TYPE i,
           END OF ty_row.
    DATA rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    METHODS view_display.
    METHODS on_event.
ENDCLASS.


CLASS zcl_demo_popup_details IMPLEMENTATION.

  METHOD z2ui5_if_app~main.
    me->client = client.
    IF client->check_on_init( ).
      rows = VALUE #( ( id = `11` name = `Paper` quantity = 4 )
                      ( id = `22` name = `Pen` quantity = 7 )
                      ( id = `33` name = `Pencil` quantity = 2 ) ).
      view_display( ).
    ELSEIF client->check_on_navigated( ).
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
    page->a( n = `title` v = `Products` ).
    DATA(grid) = page->ele( `Table` ).
    grid->a( n = `items` v = client->_bind( rows ) ).
    DATA(columns) = grid->ele( `columns` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `ID` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `Product` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `Quantity` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `Inspect` ).
    DATA(cells) = grid->ele( `items` )->ele( `ColumnListItem` )->ele( `cells` ).
    cells->tag( `Text` ).
    cells->a( n = `text` v = `{ID}` ).
    cells->tag( `Text` ).
    cells->a( n = `text` v = `{NAME}` ).
    cells->tag( `Text` ).
    cells->a( n = `text` v = `{QUANTITY}` ).
    cells->tag( `Button` ).
    cells->a( n = `text` v = `Details` ).
    cells->a( n = `press` v = client->_event( val = `SHOW` arg = `${ID}` ) ).
    client->view_display( root->stringify( ) ).
  ENDMETHOD.

  METHOD on_event.
    CASE client->get_event( ).
      WHEN `SHOW`.
        DATA(selected) = VALUE ty_row( rows[ id = client->get_event_arg( ) ] OPTIONAL ).
        IF selected-id IS INITIAL.
          RETURN.
        ENDIF.
        DATA(root) = z2ui5_cl_ui5_view_builder=>factory( ).
        DATA(fragment) = root->ele( n = `FragmentDefinition` ns = `core` ).
        fragment->a( n = `xmlns` v = `sap.m` ).
        fragment->a( n = `xmlns:core` v = `sap.ui.core` ).
        DATA(dialog) = fragment->ele( `Dialog` ).
        dialog->a( n = `title` v = `Details` ).
        dialog->tag( `Text` ).
        dialog->a( n = `text` t = selected-name ).
        DATA(footer) = dialog->ele( `endButton` ).
        footer->tag( `Button` ).
        footer->a( n = `text` v = `Close` ).
        footer->a( n = `press` v = client->follow_up_action( val = client->cs_event-popup_close ) ).
        client->popup_display( root->stringify( ) ).
    ENDCASE.
  ENDMETHOD.

ENDCLASS.
