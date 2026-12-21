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
ENDCLASS.

CLASS zcl_tst_delta IMPLEMENTATION.
  METHOD z2ui5_if_app~main.
    IF client->check_on_navigated( ).
      IF rows IS INITIAL.
        DO 10000 TIMES.
          INSERT VALUE #( name = |Item { sy-index }| plant = 'Berlin' quantity = sy-index ) INTO TABLE rows.
        ENDDO.
      ENDIF.

      client->_bind( rows ).
      client->view_display(
          |<mvc:View xmlns:mvc="sap.ui.core.mvc" xmlns="sap.m"><Page title="Model updates"><VBox>|
       && |<Text text="Count { client->_bind( status ) }"/><Text text="\{/ROWS/0/NAME\}"/>|
       && |<Input value="{ client->_bind( note ) }"/>|
       && |<Button text="Increment" press="{ client->_event( `NEXT` ) }"/>|
       && |<Button text="Change row" press="{ client->_event( `ROW` ) }"/>|
       && |<Button text="Idle" press="{ client->_event( `IDLE` ) }"/>|
       && |</VBox></Page></mvc:View>| ).
    ELSEIF client->check_on_event( `NEXT` ).
      status = status + 1.
    ELSEIF client->check_on_event( `ROW` ).
      rows[ 1 ]-name = |Changed { note }|.
    ENDIF.
  ENDMETHOD.
ENDCLASS.
