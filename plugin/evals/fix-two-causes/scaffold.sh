#!/usr/bin/env bash
# Writes the class this case starts from into the empty workspace.
# Run by `claude plugin eval --scaffold`, in that workspace.
set -euo pipefail
mkdir -p src
cat > src/zcl_eval_greet.clas.abap <<'ABAP'
CLASS zcl_eval_greet DEFINITION PUBLIC FINAL CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA name TYPE string.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS zcl_eval_greet IMPLEMENTATION.

  METHOD z2ui5_if_app~main.

    IF client->check_on_init( ).
      name = `World`.
    ELSEIF client->check_on_event( `SENT` ).
      client->message_toast_display( |Hello { name }| ).
      RETURN.
    ENDIF.

    DATA(view) = z2ui5_cl_ui5_view_builder=>factory(
        )->ele( n  = `View`
                ns = `mvc`
            )->a( n = `xmlns`     v = `sap.m`
            )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc` ).

    view->ele( `Page`
        )->a( n = `title` v = `Hello`
        )->tag( `Input`
            )->a( n = `vlaue` v = client->_bind( name )
        )->tag( `Button`
            )->a( n = `text`  v = `Send`
            )->a( n = `press` v = client->_event( `SEND` ) ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.

ENDCLASS.
ABAP
cat > src/zcl_eval_greet.clas.xml <<'XML'
﻿<?xml version="1.0" encoding="utf-8"?>
<abapGit version="v1.0.0" serializer="LCL_OBJECT_CLAS" serializer_version="v1.0.0">
 <asx:abap xmlns:asx="http://www.sap.com/abapxml" version="1.0">
  <asx:values>
   <VSEOCLASS>
    <CLSNAME>ZCL_EVAL_GREET</CLSNAME>
    <LANGU>E</LANGU>
    <DESCRIPT>Eval fixture - two causes</DESCRIPT>
    <STATE>1</STATE>
    <CLSCCINCL>X</CLSCCINCL>
    <FIXPT>X</FIXPT>
    <UNICODE>X</UNICODE>
   </VSEOCLASS>
  </asx:values>
 </asx:abap>
</abapGit>
XML
