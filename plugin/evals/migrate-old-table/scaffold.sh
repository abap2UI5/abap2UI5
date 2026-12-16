#!/usr/bin/env bash
# Writes the class this case starts from into the empty workspace.
# Run by `claude plugin eval --scaffold`, in that workspace.
set -euo pipefail
mkdir -p src
cat > src/zcl_eval_stock.clas.abap <<'ABAP'
CLASS zcl_eval_stock DEFINITION PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.

    TYPES:
      BEGIN OF ty_s_item,
        name     TYPE string,
        location TYPE string,
        quantity TYPE i,
      END OF ty_s_item.

    DATA items TYPE STANDARD TABLE OF ty_s_item WITH EMPTY KEY.
    DATA selected TYPE ty_s_item.
    DATA check_initialized TYPE abap_bool.

  PROTECTED SECTION.
    METHODS view_main IMPORTING client TYPE REF TO z2ui5_if_client.
    METHODS popup_details IMPORTING client TYPE REF TO z2ui5_if_client.

  PRIVATE SECTION.
ENDCLASS.


CLASS zcl_eval_stock IMPLEMENTATION.

  METHOD z2ui5_if_app~main.

    IF check_initialized = abap_false.
      check_initialized = abap_true.
      items = VALUE #( ( name = 'Screws'  location = 'A-01' quantity = 120 )
                       ( name = 'Nuts'    location = 'A-02' quantity = 80 )
                       ( name = 'Washers' location = 'B-07' quantity = 300 ) ).
      view_main( client ).
      RETURN.
    ENDIF.

    CASE client->get( )-event.

      WHEN 'DETAILS'.
        DATA(name) = client->get( )-t_event_arg[ 1 ].
        selected = items[ name = name ].
        popup_details( client ).

      WHEN 'CLOSE'.
        client->popup_destroy( ).

      WHEN 'SAVE'.
        DATA(total) = REDUCE i( INIT sum = 0 FOR item IN items NEXT sum = sum + item-quantity ).
        client->message_toast_display( |Saved - { total } pieces in stock| ).

      WHEN 'CLEAR'.
        LOOP AT items REFERENCE INTO DATA(item).
          item->quantity = 0.
        ENDLOOP.
        client->view_model_update( ).

    ENDCASE.

  ENDMETHOD.


  METHOD view_main.

    DATA(page) = z2ui5_cl_xml_view=>factory( )->shell(
        )->page( title = 'Stock' ).

    DATA(tab) = page->table( client->_bind_edit( items ) ).
    tab->columns(
        )->column( )->text( 'Name' )->get_parent(
        )->column( )->text( 'Location' )->get_parent(
        )->column( )->text( 'Quantity' )->get_parent(
        )->column( )->text( '' ).

    tab->items( )->column_list_item( )->cells(
        )->text( '{NAME}'
        )->text( '{LOCATION}'
        )->input( '{QUANTITY}'
        )->button( text  = 'Details'
                   press = client->_event( val = 'DETAILS' t_arg = VALUE #( ( `${NAME}` ) ) ) ).

    page->footer( )->overflow_toolbar(
        )->toolbar_spacer(
        )->button( text  = 'Clear'
                   press = client->_event( 'CLEAR' )
        )->button( text  = 'Save'
                   type  = 'Emphasized'
                   press = client->_event( 'SAVE' ) ).

    client->view_display( page->stringify( ) ).

  ENDMETHOD.


  METHOD popup_details.

    DATA(popup) = z2ui5_cl_xml_view=>factory_popup( ).
    popup->dialog( title = 'Details'
        )->simple_form( editable = abap_false
            )->content( 'form'
                )->label( 'Name'
                )->text( client->_bind( selected-name )
                )->label( 'Location'
                )->text( client->_bind( selected-location )
                )->label( 'Quantity'
                )->text( client->_bind( selected-quantity )
        )->get_parent( )->get_parent(
        )->buttons(
            )->button( text  = 'Close'
                       press = client->_event( 'CLOSE' ) ).

    client->popup_display( popup->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
ABAP
cat > src/zcl_eval_stock.clas.xml <<'XML'
﻿<?xml version="1.0" encoding="utf-8"?>
<abapGit version="v1.0.0" serializer="LCL_OBJECT_CLAS" serializer_version="v1.0.0">
 <asx:abap xmlns:asx="http://www.sap.com/abapxml" version="1.0">
  <asx:values>
   <VSEOCLASS>
    <CLSNAME>ZCL_EVAL_STOCK</CLSNAME>
    <LANGU>E</LANGU>
    <DESCRIPT>Eval fixture - a stock table of an old release</DESCRIPT>
    <STATE>1</STATE>
    <CLSCCINCL>X</CLSCCINCL>
    <FIXPT>X</FIXPT>
    <UNICODE>X</UNICODE>
   </VSEOCLASS>
  </asx:values>
 </asx:abap>
</abapGit>
XML
