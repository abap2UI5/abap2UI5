CLASS zcl_demo_table_crud DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    TYPES: BEGIN OF ty_row,
             id TYPE string,
             name TYPE string,
             quantity TYPE i,
           END OF ty_row.
    DATA rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.
    DATA product TYPE string.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
    DATA editing_id TYPE string.
    DATA next_id TYPE i.
    DATA pending_id TYPE string.
    DATA catalog LIKE rows.
    METHODS view_display.
    METHODS on_event.
    METHODS refresh.
ENDCLASS.


CLASS zcl_demo_table_crud IMPLEMENTATION.

  METHOD z2ui5_if_app~main.
    me->client = client.
    IF client->check_on_init( ).
      rows = VALUE #( ( id = `11` name = `Paper` quantity = 4 )
                      ( id = `22` name = `Pen` quantity = 7 )
                      ( id = `33` name = `Pencil` quantity = 2 ) ).
      next_id = 33.
      catalog = rows.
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
    page->tag( `Label` ).
    page->a( n = `text` v = `Product name` ).
    page->a( n = `labelFor` v = `product` ).
    page->tag( `Input` ).
    page->a( n = `id` v = `product` ).
    page->a( n = `value` v = client->_bind( product ) ).
    page->tag( `Button` ).
    page->a( n = `text` v = `Save` ).
    page->a( n = `press` v = client->_event( `SAVE` ) ).
    page->tag( `Button` ).
    page->a( n = `text` v = `Cancel` ).
    page->a( n = `press` v = client->_event( `CANCEL` ) ).
    page->tag( `Button` ).
    page->a( n = `text` v = `Add` ).
    page->a( n = `press` v = client->_event( `ADD` ) ).
    DATA(grid) = page->ele( `Table` ).
    grid->a( n = `items` v = client->_bind( rows ) ).
    DATA(columns) = grid->ele( `columns` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `ID` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `Product` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `Quantity` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `Change` ).
    columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = `Remove` ).
    DATA(cells) = grid->ele( `items` )->ele( `ColumnListItem` )->ele( `cells` ).
    cells->tag( `Text` ).
    cells->a( n = `text` v = `{ID}` ).
    cells->tag( `Text` ).
    cells->a( n = `text` v = `{NAME}` ).
    cells->tag( `Text` ).
    cells->a( n = `text` v = `{QUANTITY}` ).
    cells->tag( `Button` ).
    cells->a( n = `text` v = `Edit` ).
    cells->a( n = `press` v = client->_event( val = `EDIT` arg = `${ID}` ) ).
    cells->tag( `Button` ).
    cells->a( n = `text` v = `Delete` ).
    cells->a( n = `press` v = client->_event( val = `ASK` arg = `${ID}` ) ).
    client->view_display( root->stringify( ) ).
  ENDMETHOD.

  METHOD on_event.
    CASE client->get_event( ).
      WHEN `EDIT`.
        DATA(current) = VALUE ty_row( catalog[ id = client->get_event_arg( ) ] OPTIONAL ).
        IF current-id IS NOT INITIAL.
          editing_id = current-id.
          product = current-name.
        ENDIF.
      WHEN `CANCEL`.
        CLEAR: product, editing_id.
      WHEN `SAVE`.
        IF condense( product ) IS INITIAL.
          client->message_box_display( text = `Enter a product` type = `error` ).
          RETURN.
        ENDIF.
        LOOP AT catalog REFERENCE INTO DATA(entry) WHERE id = editing_id.
          entry->name = product.
        ENDLOOP.
        CLEAR: product, editing_id.
        refresh( ).
      WHEN `ADD`.
        IF condense( product ) IS INITIAL.
          client->message_box_display( text = `Enter a product` type = `error` ).
          RETURN.
        ENDIF.
        next_id = next_id + 1.
        APPEND VALUE #( id = |{ next_id }| name = product quantity = 1 ) TO catalog.
        CLEAR: product, editing_id.
        refresh( ).
      WHEN `ASK`.
        pending_id = client->get_event_arg( ).
        IF line_exists( catalog[ id = pending_id ] ).
          client->message_box_display( text = `Delete this product?` type = `confirm`
                                       actions = VALUE #( ( `Yes` ) ( `No` ) )
                                       onclose = `ANSWER` initialfocus = `No` ).
        ELSE.
          CLEAR pending_id.
        ENDIF.
      WHEN `ANSWER`.
        IF to_upper( client->get_event_arg( ) ) = `YES` AND pending_id IS NOT INITIAL.
          DELETE catalog WHERE id = pending_id.
          IF pending_id = editing_id.
            CLEAR: product, editing_id.
          ENDIF.
          refresh( ).
        ENDIF.
        CLEAR pending_id.
    ENDCASE.
  ENDMETHOD.

  METHOD refresh.
    rows = catalog.
  ENDMETHOD.

ENDCLASS.
