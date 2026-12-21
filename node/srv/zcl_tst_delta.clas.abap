CLASS zcl_tst_delta DEFINITION PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    TYPES BEGIN OF ty_row.
    TYPES name     TYPE string.
    TYPES plant    TYPE string.
    TYPES quantity TYPE i.
    TYPES END OF ty_row.
    DATA rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.
    DATA status TYPE i.
    DATA note TYPE string.
  PRIVATE SECTION.
    METHODS init_rows.
ENDCLASS.

CLASS zcl_tst_delta IMPLEMENTATION.
  METHOD init_rows.
    IF rows IS INITIAL.
      DO 10000 TIMES.
        INSERT VALUE #( name = |Item { sy-index }| plant = 'Berlin' quantity = sy-index ) INTO TABLE rows.
      ENDDO.
    ENDIF.
  ENDMETHOD.

  METHOD z2ui5_if_app~main.
    IF client->check_on_navigated( ).
      init_rows( ).
      DATA ls_ctrl TYPE z2ui5_if_client=>ty_s_event_control.
      ls_ctrl-debounce_ms = 80.
      client->_bind( rows ).
      client->view_display(
          |<mvc:View xmlns:mvc="sap.ui.core.mvc" xmlns="sap.m"><Page title="Model updates"><VBox>|
       && |<Text text="Count { client->_bind( status ) }"/><Text text="\{/ROWS/0/NAME\}"/>|
       && |<Input value="{ client->_bind( note ) }"/>|
       && |<Button text="Increment" press="{ client->_event( `NEXT` ) }"/>|
       && |<Button text="Change row" press="{ client->_event( `ROW` ) }"/>|
       && |<Button text="Change cell" press="{ client->_event( `CELL` ) }"/>|
       && |<Button text="Burst" press="{ client->_event( val = `NEXT` s_ctrl = ls_ctrl ) }"/>|
       && |<Button text="Stateful" press="{ client->_event( `STICKY` ) }"/>|
       && |<Button text="Tail" press="{ client->_event( `TAIL` ) }"/>|
       && |<Button text="Grow" press="{ client->_event( `GROW` ) }"/>|
       && |<Button text="Idle" press="{ client->_event( `IDLE` ) }"/>|
       && |</VBox></Page></mvc:View>| ).
    ELSEIF client->check_on_event( `NEXT` ).
      status = status + 1.
    ELSEIF client->check_on_event( `ROW` ).
      rows[ 1 ]-name = |Changed { note }|.
    ELSEIF client->check_on_event( `CELL` ).
      IF rows[ 1 ]-name = `One`.
        rows[ 1 ]-name = `Two`.
      ELSE.
        rows[ 1 ]-name = `One`.
      ENDIF.
    ELSEIF client->check_on_event( `STICKY` ).
      client->set_session_stateful( ).
    ELSEIF client->check_on_event( `TAIL` ).
      rows[ lines( rows ) ]-name = `Last`.
    ELSEIF client->check_on_event( `BULK` ).
      LOOP AT rows ASSIGNING FIELD-SYMBOL(<row>) TO 129.
        <row>-quantity = 0.
      ENDLOOP.
    ELSEIF client->check_on_event( `GROW` ).
      INSERT VALUE #( name = `Last` ) INTO TABLE rows.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
