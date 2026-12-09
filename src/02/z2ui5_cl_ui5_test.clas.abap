"! <p class="shorttext synchronized">abap2UI5 - test harness for apps</p>
"!
"! Drives a z2ui5_if_app class from an ABAP Unit test through the REAL
"! framework - the handler, the client, _bind( ) and _event( ), the draft -
"! the way the browser drives it, one roundtrip per call, and answers what
"! the browser would then show. No test double of z2ui5_if_client, no
"! framework internals in the test:
"!
"!     DATA(test) = z2ui5_cl_ui5_test=&gt;start( NEW zcl_my_app( ) ).
"!     test-&gt;set_model( path = `/NAME` val = `World` )-&gt;event( `POST` ).
"!     DATA(messages) = test-&gt;messages( ).
"!     cl_abap_unit_assert=&gt;assert_equals( exp = `Hello World`
"!                                         act = messages[ 1 ]-text ).
"!
"! What happens is what happens in production: start( ) is the first
"! roundtrip of the app (check_on_init( ) and check_on_navigated( ) are true),
"! set_model( ) is what the user types into a bound control - it travels as
"! the model delta of the next request, the framework writes it into the
"! bound attribute before main( ) runs - and event( ) is a press of a control
"! wired with client-&gt;_event( ). Every roundtrip saves the app as a draft and
"! the next one restores it from there, so an attribute the draft cannot carry
"! fails here as it fails in a browser. The drafts live in memory, in the
"! harness - no row reaches Z2UI5_T_01 - and the store a system has
"! installed is put back after every roundtrip.
"!
"! Consequence of the draft: app( ) answers the instance that ran the LAST
"! roundtrip. The next roundtrip runs a new instance restored from the
"! draft - read app( ) again after every step, and change a value through
"! set_model( ) (a bound value) rather than on an old reference. An app that
"! switched to a stateful session (set_session_stateful) keeps its instance
"! across roundtrips, as on a system. So does the LUW: the framework runs a
"! ROLLBACK WORK before and after main( ) of an app that is not stateful, and
"! data a test inserted without COMMIT WORK is gone when main( ) reads it.
"!
"! Readers: view_xml( ), nest_xml( ), nest2_xml( ), popup_xml( ) and
"! popover_xml( ) answer what each view slot shows NOW - a slot keeps its
"! view until a roundtrip displays another or destroys it, like the
"! browser. model( ) is the view model the browser holds, set_model( ) edits
"! included. actions( ) and messages( ) are what the LAST roundtrip asked
"! the browser to do. nav_called( ) and nav_left( ) say whether the last
"! roundtrip navigated. Model paths are written as in a view binding:
"! `/NAME`, `/MS_ROW/CITY`, table rows counted from 0 - `/MT_TAB/0/NAME`
"! is the first row.
"!
"! View rules: check_view( ) answers what UI5 would refuse or misrender in
"! the views on screen and the last response - an empty enum property,
"! handler code that is no framework wire, a second timer, inputs in row
"! templates - one line per violation; check_xml( ) does the same for one
"! XML, parse_xml( ) hands out its elements.
"!
"! FOR TESTING: usable from test classes only, it never ships into a
"! production call path. Not covered: what only the browser does - a
"! wired frontend event (follow_up_action( ) in a view attribute), a popup
"! closed in the browser alone, rendering. Those need the browser, or the
"! abap2UI5 linter's render check.
CLASS z2ui5_cl_ui5_test DEFINITION PUBLIC
  INHERITING FROM z2ui5_cl_ui5_headless
  CREATE PRIVATE FOR TESTING.

  PUBLIC SECTION.

    " One follow-up action of the last response - what the app queued with
    " follow_up_action( ), message_toast_display( ), message_box_display( )
    " and friends. name is the first element of the wire array (MESSAGE_TOAST,
    " MESSAGE_BOX, SET_FOCUS, START_TIMER, CONTROL_GLOBAL, ...), t_arg the
    " further elements as text - an object or array argument as its JSON -
    " and json the whole entry.
    TYPES:
      BEGIN OF ty_s_action,
        name  TYPE string,
        t_arg TYPE string_table,
        json  TYPE string,
      END OF ty_s_action.
    TYPES ty_t_action TYPE STANDARD TABLE OF ty_s_action WITH EMPTY KEY.

    " One message the last response shows. type is `toast` for a message
    " toast, else the sap.m.MessageBox method of the box - `information`,
    " `success`, `warning`, `error`, `confirm`, `alert` or `show`.
    TYPES:
      BEGIN OF ty_s_message,
        type  TYPE string,
        text  TYPE string,
        title TYPE string,
      END OF ty_s_message.
    TYPES ty_t_message TYPE STANDARD TABLE OF ty_s_message WITH EMPTY KEY.

    "! The first roundtrip of an app - a page load that starts the given
    "! instance. Prepare the instance before (a constructor parameter, an
    "! attribute): it is the one main( ) runs.
    CLASS-METHODS start
      IMPORTING
        app           TYPE REF TO z2ui5_if_app
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_cl_ui5_test.

    "! The app as the TARGET of a nav_app_call( ) - how a popup app, a value
    "! help or a confirmation is reached. A caller of the harness's own
    "! calls it on its first start; its nav_app_leave( ) then goes back there,
    "! and nav_left( ) answers the instance that left, with its result.
    CLASS-METHODS start_called
      IMPORTING
        app           TYPE REF TO z2ui5_if_app
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_cl_ui5_test.

    "! A roundtrip for the event - what a press of a control wired with
    "! client-&gt;_event( val ) sends, with the model edits of set_model( ) since
    "! the last roundtrip. t_arg are the event arguments, as get_event_arg( )
    "! hands them to the app.
    METHODS event
      IMPORTING
        val           TYPE clike
        t_arg         TYPE string_table OPTIONAL
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_cl_ui5_test.

    "! What the user types into the control bound to the model path - the
    "! value goes into the browser's model now and to the backend with the
    "! next roundtrip, as the delta the browser sends. path as in a binding,
    "! rows from 0: `/NAME`, `/MS_ROW/CITY`, `/MT_TAB/0/NAME`. val is any
    "! elementary value - a string, a number, abap_true / abap_false.
    METHODS set_model
      IMPORTING
        path          TYPE clike
        val           TYPE any
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_cl_ui5_test.

    "! A press of a control wired with client-&gt;_event_nav_app_leave( ).
    METHODS leave
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_cl_ui5_test.

    "! The tick of the timer the app runs - declared with client->timer_set( )
    "! or armed with cs_event-start_timer: a roundtrip for its event, flagged
    "! as a tick. Raises when no timer runs: a one-shot timer is spent by
    "! every roundtrip that does not arm it again, timer_stop( ),
    "! cs_event-stop_timer and a navigation end any timer.
    METHODS timer
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_cl_ui5_test.

    "! A page reload that restores the running app from its last draft - the
    "! browser's reload or Back/Forward under hash routing. The app runs with
    "! check_on_navigated( ) and not check_on_init( ); the screen and the
    "! model start empty, as in a new page. Raises when the last roundtrip
    "! saved no draft (a stateful app that asked for no KEEP routing).
    METHODS restore
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_cl_ui5_test.

    "! The app instance that answered the last roundtrip.
    METHODS app
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_if_app.

    "! The XML of the main view on screen - empty when none is.
    METHODS view_xml
      RETURNING
        VALUE(result) TYPE string.

    "! The XML of the nested view on screen (nest_view_display).
    METHODS nest_xml
      RETURNING
        VALUE(result) TYPE string.

    "! The XML of the second nested view on screen (nest2_view_display).
    METHODS nest2_xml
      RETURNING
        VALUE(result) TYPE string.

    "! The XML of the popup on screen - empty when none is open.
    METHODS popup_xml
      RETURNING
        VALUE(result) TYPE string.

    "! The XML of the popover on screen - empty when none is open.
    METHODS popover_xml
      RETURNING
        VALUE(result) TYPE string.

    "! The view model the browser holds: without path the whole model as
    "! JSON; with one the value at that path - a string for a value, the
    "! JSON of an object or array, empty when the path is not there.
    METHODS model
      IMPORTING
        path          TYPE clike OPTIONAL
      RETURNING
        VALUE(result) TYPE string.

    "! The follow-up actions of the last response, in their order.
    METHODS actions
      RETURNING
        VALUE(result) TYPE ty_t_action.

    "! The message toasts and boxes of the last response, in their order.
    METHODS messages
      RETURNING
        VALUE(result) TYPE ty_t_message.

    "! The app the last roundtrip navigated FORWARD to - the target of a
    "! nav_app_call( ), or of a nav_app_leave( ) to a new instance. Unbound
    "! when it did not; app( ) is the same instance when it did.
    METHODS nav_called
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_if_app.

    "! The app that LEFT in the last roundtrip - its nav_app_leave( )
    "! returned to app( ), which ran with check_on_nav_back( ). Read its
    "! result from it. Unbound when the last roundtrip went back to nobody.
    METHODS nav_left
      RETURNING
        VALUE(result) TYPE REF TO z2ui5_if_app.

    "! The event of the armed timer - empty when none is armed.
    METHODS timer_event
      RETURNING
        VALUE(result) TYPE string.

    "! The last response as the browser received it (JSON).
    METHODS response
      RETURNING
        VALUE(result) TYPE string.

    " One element of a view, as parse_xml( ) reads it: the local name and
    " the namespace prefix (`Table`, `table`), the id, the attributes as
    " written (namespace declarations left out), the index of the parent
    " element (0 for the root) and whether it lies in a template that UI5
    " clones per row - below a table:template or rowSettingsTemplate
    " aggregation of sap.ui.table, or a ColumnListItem and what is below it
    TYPES:
      BEGIN OF ty_s_view_attr,
        name  TYPE string,
        value TYPE string,
      END OF ty_s_view_attr.
    TYPES ty_t_view_attr TYPE STANDARD TABLE OF ty_s_view_attr WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_s_view_node,
        name    TYPE string,
        prefix  TYPE string,
        id      TYPE string,
        parent  TYPE i,
        in_item TYPE abap_bool,
        t_attr  TYPE ty_t_view_attr,
      END OF ty_s_view_node.
    TYPES ty_t_view_node TYPE STANDARD TABLE OF ty_s_view_node WITH EMPTY KEY.

    "! The view rules on what the browser holds now - every view slot on
    "! screen (check_xml( ) on each, the line prefixed with the slot) and the
    "! follow-up actions of the last roundtrip (V4). Empty when every rule
    "! is kept. What the rules catch are views UI5 renders wrong or refuses
    "! at runtime while the backend sees nothing - an empty enum property,
    "! handler code that is no framework wire - so a test that asserts
    "! check_view( ) is initial after each step stops them before a browser:
    "!
    "!     cl_abap_unit_assert=>assert_initial( test->check_view( ) ).
    "!
    "! V4 at most one START_TIMER in the follow-up actions of one roundtrip;
    "! V1 V2 V3 V10 V11 see check_xml( ).
    "! @parameter check_items | abap_false leaves out V11 (an app whose table
    "!                          rows carry inputs or presses on purpose)
    METHODS check_view
      IMPORTING
        check_items   TYPE abap_bool DEFAULT abap_true
      RETURNING
        VALUE(result) TYPE string_table.

    "! The view rules on one view XML, one line per violation, starting
    "! with the rule:
    "! V1  the XML is well-formed (nothing else is checked when it is not);
    "! V2  an enum property (state, valueState, highlight, type, hAlign,
    "!     priority, design, buttonType, level - not the boolean state of a
    "!     Switch) is never empty: a literal value, or an expression binding
    "!     that ends with a quoted fallback ({= ${/STATE} || 'None' }) - a
    "!     plain binding {/STATE} renders the empty string of an initial
    "!     field, which UI5 refuses;
    "! V3  the arguments of a backend event (.eB( / .eBP( ) are simple: a
    "!     quoted literal, a number, true / false, ${PATH}, or a $event,
    "!     $source or $parameters path down to a value - nothing the
    "!     browser has to evaluate as code;
    "! V10 every part of a handler (split at ;) is a framework wire - .eB(,
    "!     .eBP( or .eF( with an action name - so no raw JavaScript, and no
    "!     script element in the content of a core:HTML;
    "! V11 no interactive control (Input, Button, Select, ...) and no event
    "!     handler in a row template (see ty_s_view_node-in_item); a CheckBox
    "!     with displayOnly="true" and a Link with href are fine.
    "! @parameter xml         | the view XML (a view_display( ), popup, part)
    "! @parameter check_items | abap_false leaves out V11
    CLASS-METHODS check_xml
      IMPORTING
        xml           TYPE clike
        check_items   TYPE abap_bool DEFAULT abap_true
      RETURNING
        VALUE(result) TYPE string_table.

    "! The elements of a view XML in document order. Raises
    "! z2ui5_cx_ui5_util_error when the XML is not well-formed.
    "! @parameter xml | the view XML
    CLASS-METHODS parse_xml
      IMPORTING
        xml           TYPE clike
      RETURNING
        VALUE(result) TYPE ty_t_view_node.

  PROTECTED SECTION.
    TYPES:
      BEGIN OF ty_s_slot,
        slot TYPE string,
        xml  TYPE string,
      END OF ty_s_slot.
    TYPES ty_t_slot TYPE STANDARD TABLE OF ty_s_slot WITH EMPTY KEY.

    " the page origin every start request names
    CONSTANTS c_origin   TYPE string VALUE `https://localhost`.
    CONSTANTS c_pathname TYPE string VALUE `/sap/bc/z2ui5`.

    " the drafts of this test (the local lcl_store)
    DATA mi_store       TYPE REF TO z2ui5_if_ui5_draft_store.
    DATA mv_id          TYPE string.
    DATA mv_response    TYPE string.
    DATA mv_model       TYPE string.
    DATA mt_edit        TYPE string_table.
    DATA mt_slot        TYPE ty_t_slot.
    DATA mt_action      TYPE ty_t_action.
    DATA mi_app         TYPE REF TO z2ui5_if_app.
    DATA mi_called      TYPE REF TO z2ui5_if_app.
    DATA mi_left        TYPE REF TO z2ui5_if_app.
    DATA mv_timer       TYPE string.
    DATA mv_timer_again TYPE abap_bool.

    METHODS roundtrip
      IMPORTING
        iv_request TYPE string
        io_app     TYPE REF TO z2ui5_if_app OPTIONAL.

    METHODS roundtrip_nav
      IMPORTING
        io_handler TYPE REF TO z2ui5_cl_ui5_handler
        iv_count   TYPE i.

    " the request of a new page: its origin and path, and with iv_app the
    " route '#/app/<CLASS>/<DRAFT>' as the router parses it - start( )
    " names no app, restore( ) the draft it restores
    CLASS-METHODS request_page
      IMPORTING
        iv_app        TYPE string OPTIONAL
        iv_draft      TYPE string OPTIONAL
      RETURNING
        VALUE(result) TYPE string.

    METHODS request_event
      IMPORTING
        iv_event      TYPE string
        t_arg         TYPE string_table OPTIONAL
        check_timer   TYPE abap_bool DEFAULT abap_false
      RETURNING
        VALUE(result) TYPE string.

    METHODS request_delta
      IMPORTING
        ii_request TYPE REF TO z2ui5_if_ui5_ajs
      RAISING
        z2ui5_cx_ui5_ajs_error.

    METHODS response_read
      IMPORTING
        iv_body TYPE string
      RAISING
        z2ui5_cx_ui5_ajs_error.

    METHODS response_views
      IMPORTING
        ii_json TYPE REF TO z2ui5_if_ui5_ajs.

    METHODS response_actions
      IMPORTING
        ii_json TYPE REF TO z2ui5_if_ui5_ajs
      RAISING
        z2ui5_cx_ui5_ajs_error.

    METHODS timer_read.

    METHODS slot_get
      IMPORTING
        iv_slot       TYPE string
      RETURNING
        VALUE(result) TYPE string.

    "! a model path as the browser writes it (rows from 0) as the ajson
    "! path of the same node (array items from 1)
    CLASS-METHODS path_to_json
      IMPORTING
        iv_path       TYPE string
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS node_text
      IMPORTING
        ii_json       TYPE REF TO z2ui5_if_ui5_ajs
        iv_path       TYPE string
      RETURNING
        VALUE(result) TYPE string
      RAISING
        z2ui5_cx_ui5_ajs_error.

    " the properties typed with an enum - UI5 refuses the empty string (V2)
    CONSTANTS c_view_enum TYPE string
      VALUE ` state valueState highlight type hAlign priority design buttonType level `.
    " the events of the controls - their value is a handler (V10, V11)
    CONSTANTS c_view_handler TYPE string
      VALUE ` press change liveChange search select selectionChange cellClick submit afterClose beforeClose sort filter rowSelectionChange itemPress close drop rowsUpdated `.
    " the controls a user types into or presses (V11)
    CONSTANTS c_view_input TYPE string
      VALUE ` Input Button Link Select ComboBox MultiComboBox Switch SegmentedButton DatePicker DateTimePicker TimePicker StepInput SearchField TextArea RadioButton ToggleButton MultiInput Slider RangeSlider CheckBox `.

    CLASS-METHODS view_open_node
      IMPORTING
        ii_open       TYPE REF TO if_sxml_open_element
        parent        TYPE i
        in_item       TYPE abap_bool
      RETURNING
        VALUE(result) TYPE ty_s_view_node.

    CLASS-METHODS view_attr
      IMPORTING
        node          TYPE ty_s_view_node
        attr          TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    "! Button#btnSave.press - where a violation is
    CLASS-METHODS view_where
      IMPORTING
        node          TYPE ty_s_view_node
        attr          TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS view_is_handler
      IMPORTING
        name          TYPE clike
        value         TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    CLASS-METHODS view_check_enum
      IMPORTING
        node          TYPE ty_s_view_node
      RETURNING
        VALUE(result) TYPE string_table.

    CLASS-METHODS view_check_handler
      IMPORTING
        node          TYPE ty_s_view_node
      RETURNING
        VALUE(result) TYPE string_table.

    CLASS-METHODS view_check_backend
      IMPORTING
        part          TYPE string
        where         TYPE string
      RETURNING
        VALUE(result) TYPE string_table.

    CLASS-METHODS view_check_frontend
      IMPORTING
        part          TYPE string
        where         TYPE string
      RETURNING
        VALUE(result) TYPE string_table.

    CLASS-METHODS view_check_item
      IMPORTING
        node          TYPE ty_s_view_node
      RETURNING
        VALUE(result) TYPE string_table.

    "! the quoted value an expression binding ends with - {= ${/S} || 'None' }
    "! answers None, an expression without one answers nothing
    CLASS-METHODS view_last_literal
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS view_arg_simple
      IMPORTING
        val           TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! val split at sep where sep stands outside quotes and brackets, each
    "! part condensed
    CLASS-METHODS view_split
      IMPORTING
        val           TYPE clike
        sep           TYPE clike
      RETURNING
        VALUE(result) TYPE string_table.
  PRIVATE SECTION.
ENDCLASS.


CLASS z2ui5_cl_ui5_test IMPLEMENTATION.

  METHOD start.

    result = NEW #( ).
    result->mi_store = NEW lcl_store( ).

    " the request names no app - the handler starts the instance itself
    " (z2ui5_cl_ui5_handler->mo_app_start)
    result->roundtrip( iv_request = request_page( )
                       io_app     = app ).

  ENDMETHOD.

  METHOD start_called.

    result = start( NEW lcl_caller( app ) ).

  ENDMETHOD.

  METHOD event.

    roundtrip( request_event( iv_event = CONV #( val )
                              t_arg    = t_arg ) ).
    result = me.

  ENDMETHOD.

  METHOD leave.

    roundtrip( request_event( z2ui5_if_ui5_types=>cs_event_nav_app_leave ) ).
    result = me.

  ENDMETHOD.

  METHOD timer.

    IF mv_timer IS INITIAL.
      RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
        EXPORTING val = `timer( ) - no timer is armed (cs_event-start_timer)`.
    ENDIF.
    roundtrip( request_event( iv_event    = mv_timer
                              check_timer = abap_true ) ).
    result = me.

  ENDMETHOD.

  METHOD restore.

    IF mv_id IS INITIAL OR mi_store->check_exists( mv_id ) = abap_false.
      RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
        EXPORTING val = `restore( ) - the last roundtrip saved no draft (a stateful app without KEEP routing)`.
    ENDIF.

    " a route restore
    DATA(lv_request) = request_page( iv_app   = z2ui5_cl_ui5_util_context=>rtti_get_classname_by_ref( mi_app )
                                     iv_draft = mv_id ).

    " a new page: nothing on screen, no model, no session kept
    CLEAR: mt_slot, mv_model, mt_edit, mo_handler, mv_timer, mv_timer_again.
    roundtrip( lv_request ).
    result = me.

  ENDMETHOD.

  METHOD set_model.

    DATA(lv_path) = CONV string( path ).
    IF lv_path IS INITIAL OR lv_path(1) <> `/`.
      lv_path = `/` && lv_path.
    ENDIF.

    TRY.
        DATA(li_model) = CAST z2ui5_if_ui5_ajs( z2ui5_cl_ui5_ajs=>parse( COND string( WHEN mv_model IS INITIAL
                                                                                  THEN `{}`
                                                                                  ELSE mv_model ) ) ).
        li_model->set( iv_path         = path_to_json( lv_path )
                       iv_val          = val
                       iv_ignore_empty = abap_false ).
        mv_model = li_model->stringify( ).
      CATCH cx_root INTO DATA(x).
        RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
          EXPORTING val = x.
    ENDTRY.

    IF NOT line_exists( mt_edit[ table_line = lv_path ] ). "#EC CI_SORTSEQ
      INSERT lv_path INTO TABLE mt_edit.
    ENDIF.
    result = me.

  ENDMETHOD.

  METHOD request_page.

    TRY.
        DATA(li_request) = CAST z2ui5_if_ui5_ajs( z2ui5_cl_ui5_ajs=>create_empty( ) ).
        li_request->set( iv_path = `/value/S_FRONT/ORIGIN`
                         iv_val  = c_origin ).
        li_request->set( iv_path = `/value/S_FRONT/PATHNAME`
                         iv_val  = c_pathname ).
        IF iv_app IS NOT INITIAL.
          li_request->set( iv_path = `/value/S_FRONT/ROUTE/APP`
                           iv_val  = iv_app ).
          li_request->set( iv_path = `/value/S_FRONT/ROUTE/DRAFT`
                           iv_val  = iv_draft ).
        ENDIF.
        result = li_request->stringify( ).
      CATCH cx_root INTO DATA(x).
        RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
          EXPORTING val = x.
    ENDTRY.

  ENDMETHOD.

  METHOD request_event.

    TRY.
        DATA(li_request) = CAST z2ui5_if_ui5_ajs( z2ui5_cl_ui5_ajs=>create_empty( ) ).
        li_request->set( iv_path = `/value/S_FRONT/ID`
                         iv_val  = mv_id ).
        li_request->set( iv_path = `/value/S_FRONT/EVENT`
                         iv_val  = iv_event ).
        IF t_arg IS NOT INITIAL.
          li_request->touch_array( `/value/S_FRONT/T_EVENT_ARG` ).
          LOOP AT t_arg INTO DATA(lv_arg).
            li_request->push( iv_path = `/value/S_FRONT/T_EVENT_ARG`
                              iv_val  = lv_arg ).
          ENDLOOP.
        ENDIF.
        IF check_timer = abap_true.
          li_request->set_boolean( iv_path = `/value/S_FRONT/TIMER`
                                   iv_val  = abap_true ).
        ENDIF.
        request_delta( li_request ).
        result = li_request->stringify( ).
      CATCH cx_root INTO DATA(x).
        RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
          EXPORTING val = x.
    ENDTRY.
    CLEAR mt_edit.

  ENDMETHOD.

  METHOD request_delta.

    " The delta the browser builds from the edited paths (core/Lib.js,
    " buildDeltaFromPaths): a table cell - /TAB/<row>/<field>, or
    " /TAB/*/<row>/<field> behind a data reference - travels as
    " TAB.__delta.<row>.<field> (TAB.*.__delta...), anything else as the whole attribute, which
    " also covers every cell edit of it
    IF mt_edit IS INITIAL OR mv_model IS INITIAL.
      RETURN.
    ENDIF.
    DATA(li_model) = CAST z2ui5_if_ui5_ajs( z2ui5_cl_ui5_ajs=>parse( mv_model ) ).
    DATA lt_whole TYPE string_table.
    DATA lv_row   TYPE string.
    DATA lv_field TYPE string.

    LOOP AT mt_edit INTO DATA(lv_path).
      SPLIT substring( val = lv_path
                       off = 1 ) AT `/` INTO TABLE DATA(lt_part).
      DATA(lv_attr) = `/` && lt_part[ 1 ].
      IF line_exists( lt_whole[ table_line = lv_attr ] ). "#EC CI_SORTSEQ
        CONTINUE.
      ENDIF.
      " a table behind a data reference is the node <attr>/* (one `*` per
      " dereference): the browser puts the __delta there, so the harness
      " does too - shipping the whole <attr> instead is a wire the browser
      " never sends, and one the backend does not write back for a window
      " (the parts after the `*` run read into two fields - a table
      " expression in a condition is not short-circuited by the downport)
      DATA(lv_holder) = lv_attr.
      CLEAR: lv_row, lv_field.
      DATA(lv_rest) = 0.
      LOOP AT lt_part INTO DATA(lv_part) FROM 2.
        IF lv_rest = 0 AND lv_part = `*`.
          lv_holder = lv_holder && `/*`.
          CONTINUE.
        ENDIF.
        lv_rest = lv_rest + 1.
        CASE lv_rest.
          WHEN 1.
            lv_row = lv_part.
          WHEN 2.
            lv_field = lv_part.
        ENDCASE.
      ENDLOOP.
      " one level of rows: <holder>/<row>/<field>, the row a number and the
      " field a name - a deeper edit ships the field of the row whole
      IF lv_rest >= 2 AND lv_row CO `0123456789` AND lv_field CN `0123456789`.
        DATA(lv_cell) = |/{ lv_row }/{ lv_field }|.
        ii_request->set( iv_path         = |/value/MODEL{ lv_holder }/__delta{ lv_cell }|
                         iv_val          = li_model->slice( path_to_json( lv_holder && lv_cell ) )
                         iv_ignore_empty = abap_false ).
      ELSE.
        ii_request->delete( |/value/MODEL{ lv_attr }| ).
        ii_request->set( iv_path         = |/value/MODEL{ lv_attr }|
                         iv_val          = li_model->slice( lv_attr )
                         iv_ignore_empty = abap_false ).
        INSERT lv_attr INTO TABLE lt_whole.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD roundtrip.

    " the in-memory store for exactly this roundtrip; get_instance( ) answers
    " a fresh shipped store when none is installed, which is what putting
    " that answer back restores
    DATA(li_store_before) = z2ui5_cl_ui5_srv_draft=>get_instance( ).
    z2ui5_cl_ui5_srv_draft=>set_instance( mi_store ).

    TRY.
        DATA(lv_count) = mi_store->count_entries_total( ).

        " the request through the released roundtrip this class inherits -
        " it keeps a stateful app's handler and starts io_app
        DATA(lv_body) = request( body = iv_request
                                 app  = io_app ).

        mi_app = get_app( ).
        " the navigation first: it ends the timer the response of the app
        " navigated to may arm again
        roundtrip_nav( io_handler = mo_last
                       iv_count   = lv_count ).
        response_read( lv_body ).

      CATCH z2ui5_cx_ui5_ajs_error INTO DATA(lx_json).
        z2ui5_cl_ui5_srv_draft=>set_instance( li_store_before ).
        RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
          EXPORTING val = lx_json.
      CLEANUP.
        z2ui5_cl_ui5_srv_draft=>set_instance( li_store_before ).
    ENDTRY.

    z2ui5_cl_ui5_srv_draft=>set_instance( li_store_before ).

  ENDMETHOD.

  METHOD roundtrip_nav.

    CLEAR: mi_called, mi_left.

    " a navigation hop saves the app it leaves (z2ui5_cl_ui5_action=>
    " prepare_app_stack) and the app it reaches names that draft as its
    " previous app - a previous app saved in THIS roundtrip is the hop
    DATA(lo_cont) = io_handler->mo_action->mo_app.
    IF lo_cont->ms_draft-id_prev_app IS INITIAL
        OR CAST lcl_store( mi_store )->check_written_since( id    = lo_cont->ms_draft-id_prev_app
                                                            count = iv_count ) = abap_false.
      RETURN.
    ENDIF.

    IF io_handler->mo_action->ms_actual-check_nav_back = abap_true.
      " what client->get_app_prev( ) answers on that roundtrip
      mi_left = CAST #( z2ui5_cl_ui5_app_cont=>db_load( lo_cont->ms_draft-id_prev_app )->mo_app ).
    ELSE.
      mi_called = mi_app.
    ENDIF.
    " a navigation ends every timer - the response of the app navigated to
    " arms its own (timer_set( ) declares one, a STOP_TIMER says so)
    CLEAR: mv_timer, mv_timer_again.

  ENDMETHOD.

  METHOD response_read.

    DATA(li_json) = CAST z2ui5_if_ui5_ajs( z2ui5_cl_ui5_ajs=>parse( iv_body ) ).
    mv_response = iv_body.
    mv_id = li_json->get_string( `/S_FRONT/ID` ).

    response_views( li_json ).

    " a MODEL key IS the push: the browser takes it over whole; without one
    " it keeps what it has, the user's edits included
    IF li_json->exists( `/MODEL` ) = abap_true.
      mv_model = li_json->slice( `/MODEL` )->stringify( ).
    ENDIF.

    response_actions( li_json ).
    timer_read( ).

  ENDMETHOD.

  METHOD response_views.

    " the frontend's order (View1): MAIN first - a new main view takes the
    " nested views with it, they live inside it - then the others
    DATA(lt_order) = VALUE string_table( ( z2ui5_if_client=>cs_view-main )
                                         ( z2ui5_if_client=>cs_view-nested )
                                         ( z2ui5_if_client=>cs_view-nested2 )
                                         ( z2ui5_if_client=>cs_view-popup )
                                         ( z2ui5_if_client=>cs_view-popover ) ).
    LOOP AT lt_order INTO DATA(lv_slot).
      DATA(lv_path) = |/S_FRONT/VIEWS/{ lv_slot }|.
      IF ii_json->exists( lv_path ) = abap_false.
        CONTINUE.
      ENDIF.
      DELETE mt_slot WHERE slot = lv_slot.
      IF lv_slot = z2ui5_if_client=>cs_view-main.
        DELETE mt_slot WHERE slot = z2ui5_if_client=>cs_view-nested OR slot = z2ui5_if_client=>cs_view-nested2.
      ENDIF.
      IF ii_json->get_boolean( lv_path && `/DESTROY` ) = abap_false.
        INSERT VALUE #( slot = lv_slot
                        xml  = ii_json->get_string( lv_path && `/XML` ) ) INTO TABLE mt_slot.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD response_actions.

    CLEAR mt_action.
    IF ii_json->exists( `/S_FRONT/ACTIONS` ) = abap_false.
      RETURN.
    ENDIF.

    " by index, not over members( ): ajson sorts the member names as text,
    " so the eleventh action (`10`) came before the third (`2`)
    DATA lv_index TYPE i.
    DATA(lv_count) = lines( ii_json->members( `/S_FRONT/ACTIONS` ) ).
    WHILE lv_index < lv_count.
      lv_index = lv_index + 1.
      DATA(lv_entry) = |/S_FRONT/ACTIONS/{ lv_index }|.
      DATA(ls_action) = VALUE ty_s_action( name = ii_json->get_string( lv_entry && `/1` )
                                           json = ii_json->slice( lv_entry )->stringify( ) ).
      DATA(lv_arg) = 2.
      WHILE ii_json->exists( |{ lv_entry }/{ lv_arg }| ) = abap_true.
        INSERT node_text( ii_json = ii_json
                          iv_path = |{ lv_entry }/{ lv_arg }| ) INTO TABLE ls_action-t_arg.
        lv_arg = lv_arg + 1.
      ENDWHILE.
      INSERT ls_action INTO TABLE mt_action.
    ENDWHILE.

  ENDMETHOD.

  METHOD timer_read.

    " one timer per app: a START_TIMER arms it (its fourth argument `X`
    " repeats it), STOP_TIMER ends it, and a one-shot timer is spent by
    " every roundtrip that does not arm it again
    IF mv_timer_again = abap_false.
      CLEAR mv_timer.
    ENDIF.
    LOOP AT mt_action INTO DATA(ls_action).
      CASE ls_action-name.
        WHEN z2ui5_if_client=>cs_event-start_timer.
          mv_timer       = VALUE #( ls_action-t_arg[ 1 ] OPTIONAL ).
          mv_timer_again = xsdbool( VALUE string( ls_action-t_arg[ 4 ] OPTIONAL ) = abap_true ).
        WHEN z2ui5_if_client=>cs_event-stop_timer.
          CLEAR: mv_timer, mv_timer_again.
      ENDCASE.
    ENDLOOP.

  ENDMETHOD.

  METHOD node_text.

    DATA(lv_type) = ii_json->get_node_type( iv_path ).
    IF lv_type = z2ui5_if_ui5_ajs_types=>node_type-object OR lv_type = z2ui5_if_ui5_ajs_types=>node_type-array.
      result = ii_json->slice( iv_path )->stringify( ).
    ELSE.
      result = ii_json->get_string( iv_path ).
    ENDIF.

  ENDMETHOD.

  METHOD path_to_json.

    " a segment of digits is a row of a table - from 0 in the model the
    " browser binds, from 1 in an ajson path
    SPLIT iv_path AT `/` INTO TABLE DATA(lt_part).
    LOOP AT lt_part INTO DATA(lv_part).
      IF lv_part IS INITIAL.
        CONTINUE.
      ENDIF.
      IF lv_part CO `0123456789`.
        lv_part = |{ CONV i( lv_part ) + 1 }|.
      ENDIF.
      result = |{ result }/{ lv_part }|.
    ENDLOOP.
    IF result IS INITIAL.
      result = `/`.
    ENDIF.

  ENDMETHOD.

  METHOD slot_get.

    LOOP AT mt_slot INTO DATA(ls_slot) WHERE slot = iv_slot. "#EC CI_SORTSEQ
      result = ls_slot-xml.
      RETURN.
    ENDLOOP.

  ENDMETHOD.

  METHOD app.

    result = mi_app.

  ENDMETHOD.

  METHOD view_xml.

    result = slot_get( z2ui5_if_client=>cs_view-main ).

  ENDMETHOD.

  METHOD nest_xml.

    result = slot_get( z2ui5_if_client=>cs_view-nested ).

  ENDMETHOD.

  METHOD nest2_xml.

    result = slot_get( z2ui5_if_client=>cs_view-nested2 ).

  ENDMETHOD.

  METHOD popup_xml.

    result = slot_get( z2ui5_if_client=>cs_view-popup ).

  ENDMETHOD.

  METHOD popover_xml.

    result = slot_get( z2ui5_if_client=>cs_view-popover ).

  ENDMETHOD.

  METHOD model.

    IF path IS INITIAL.
      result = COND #( WHEN mv_model IS INITIAL THEN `{}` ELSE mv_model ).
      RETURN.
    ENDIF.
    IF mv_model IS INITIAL.
      RETURN.
    ENDIF.

    TRY.
        DATA(li_model) = CAST z2ui5_if_ui5_ajs( z2ui5_cl_ui5_ajs=>parse( mv_model ) ).
        DATA(lv_path) = path_to_json( CONV #( path ) ).
        IF li_model->exists( lv_path ) = abap_true.
          result = node_text( ii_json = li_model
                              iv_path = lv_path ).
        ENDIF.
      CATCH cx_root INTO DATA(x).
        RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
          EXPORTING val = x.
    ENDTRY.

  ENDMETHOD.

  METHOD actions.

    result = mt_action.

  ENDMETHOD.

  METHOD messages.

    " ["MESSAGE_TOAST","show",text,{...}] and ["MESSAGE_BOX",type,text,
    " {title,...}] as the client queues them, the same behind
    " ["CONTROL_GLOBAL",...] when the app called follow_up_action( )
    LOOP AT mt_action INTO DATA(ls_action).
      DATA(lt_arg) = ls_action-t_arg.
      DATA(lv_name) = ls_action-name.
      IF lv_name = z2ui5_if_client=>cs_event-control_global.
        lv_name = VALUE #( lt_arg[ 1 ] OPTIONAL ).
        DELETE lt_arg INDEX 1.
      ENDIF.
      IF lv_name <> z2ui5_if_ui5_types=>cs_global_target-message_toast
          AND lv_name <> z2ui5_if_ui5_types=>cs_global_target-message_box.
        CONTINUE.
      ENDIF.

      DATA(ls_message) = VALUE ty_s_message( type = VALUE #( lt_arg[ 1 ] OPTIONAL )
                                             text = VALUE #( lt_arg[ 2 ] OPTIONAL ) ).
      IF lv_name = z2ui5_if_ui5_types=>cs_global_target-message_toast.
        ls_message-type = `toast`.
      ENDIF.
      DATA(lv_opt) = VALUE string( lt_arg[ 3 ] OPTIONAL ).
      IF lv_opt IS NOT INITIAL AND lv_opt(1) = `{`.
        TRY.
            ls_message-title = z2ui5_cl_ui5_ajs=>parse( lv_opt )->z2ui5_if_ui5_ajs~get_string( `/title` ).
          CATCH cx_root ##NO_HANDLER.
        ENDTRY.
      ENDIF.
      INSERT ls_message INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD nav_called.

    result = mi_called.

  ENDMETHOD.

  METHOD nav_left.

    result = mi_left.

  ENDMETHOD.

  METHOD timer_event.

    result = mv_timer.

  ENDMETHOD.

  METHOD response.

    result = mv_response.

  ENDMETHOD.

  METHOD check_view.

    LOOP AT mt_slot INTO DATA(ls_slot).
      DATA(lt_found) = check_xml( xml         = ls_slot-xml
                                  check_items = check_items ).
      LOOP AT lt_found INTO DATA(lv_found).
        INSERT |{ ls_slot-slot }: { lv_found }| INTO TABLE result.
      ENDLOOP.
    ENDLOOP.

    " the browser runs one timer per app: a second START_TIMER of the same
    " response replaces the first, so one of them never fires
    DATA(lv_timers) = 0.
    LOOP AT mt_action TRANSPORTING NO FIELDS WHERE name = z2ui5_if_client=>cs_event-start_timer. "#EC CI_SORTSEQ
      lv_timers = lv_timers + 1.
    ENDLOOP.
    IF lv_timers > 1.
      INSERT |V4 { lv_timers } START_TIMER in the follow-up actions of one roundtrip| INTO TABLE result.
    ENDIF.

  ENDMETHOD.

  METHOD check_xml.

    DATA lt_node TYPE ty_t_view_node.
    DATA lt_found TYPE string_table.

    IF xml IS INITIAL.
      RETURN.
    ENDIF.
    TRY.
        lt_node = parse_xml( xml ).
      CATCH z2ui5_cx_ui5_util_error INTO DATA(x).
        INSERT |V1 the XML is not well-formed: { x->get_text( ) }| INTO TABLE result.
        RETURN.
    ENDTRY.

    LOOP AT lt_node INTO DATA(ls_node).
      lt_found = view_check_enum( ls_node ).
      INSERT LINES OF lt_found INTO TABLE result.
      lt_found = view_check_handler( ls_node ).
      INSERT LINES OF lt_found INTO TABLE result.
      IF check_items = abap_true AND ls_node-in_item = abap_true.
        lt_found = view_check_item( ls_node ).
        INSERT LINES OF lt_found INTO TABLE result.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD parse_xml.

    " sXML, not iXML: the reader the framework already parses its JSON with
    " (z2ui5_cl_ui5_ajs) - released on ABAP Cloud and there on 7.02. The
    " stack of the open elements names every element's parent
    DATA lt_open TYPE STANDARD TABLE OF i WITH EMPTY KEY.
    DATA lv_parent TYPE i.
    DATA lv_index TYPE i.
    DATA lv_in_item TYPE abap_bool.
    FIELD-SYMBOLS <ls_parent> TYPE ty_s_view_node.

    TRY.
        DATA(li_reader) = cl_sxml_string_reader=>create( z2ui5_cl_ui5_util_context=>conv_get_xstring_by_string( CONV string( xml ) ) ).
        DO.
          DATA(li_node) = li_reader->read_next_node( ).
          IF li_node IS NOT BOUND.
            EXIT.
          ENDIF.
          IF li_node->type = if_sxml_node=>co_nt_element_close.
            DELETE lt_open INDEX lines( lt_open ).
            CONTINUE.
          ELSEIF li_node->type <> if_sxml_node=>co_nt_element_open.
            CONTINUE.
          ENDIF.
          CLEAR: lv_parent, lv_in_item.
          IF lt_open IS NOT INITIAL.
            lv_parent = lt_open[ lines( lt_open ) ].
            ASSIGN result[ lv_parent ] TO <ls_parent>.
            " the children of a template aggregation are cloned per row
            lv_in_item = xsdbool( <ls_parent>-in_item = abap_true
                                  OR <ls_parent>-name = `template`
                                  OR <ls_parent>-name = `rowSettingsTemplate` ).
          ENDIF.
          DATA(ls_node) = view_open_node( ii_open = CAST #( li_node )
                                          parent  = lv_parent
                                          in_item = lv_in_item ).
          INSERT ls_node INTO TABLE result.
          lv_index = lines( result ).
          INSERT lv_index INTO TABLE lt_open.
        ENDDO.
      CATCH cx_root INTO DATA(x).
        RAISE EXCEPTION TYPE z2ui5_cx_ui5_util_error
          EXPORTING val = x.
    ENDTRY.

  ENDMETHOD.

  METHOD view_open_node.

    result-name    = ii_open->qname-name.
    result-prefix  = ii_open->prefix.
    result-parent  = parent.
    " a ColumnListItem is the row template of a sap.m.Table or List
    result-in_item = xsdbool( in_item = abap_true OR result-name = `ColumnListItem` ).

    DATA(lt_attr) = ii_open->get_attributes( ).
    LOOP AT lt_attr INTO DATA(li_attr).
      IF li_attr->qname-name = `xmlns` OR li_attr->prefix = `xmlns`.
        CONTINUE.
      ENDIF.
      DATA(ls_attr) = VALUE ty_s_view_attr( name  = li_attr->qname-name
                                            value = li_attr->get_value( ) ).
      INSERT ls_attr INTO TABLE result-t_attr.
      IF ls_attr-name = `id` AND li_attr->prefix IS INITIAL.
        result-id = ls_attr-value.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD view_attr.

    LOOP AT node-t_attr INTO DATA(ls_attr) WHERE name = attr. "#EC CI_SORTSEQ
      result = ls_attr-value.
      RETURN.
    ENDLOOP.

  ENDMETHOD.

  METHOD view_where.

    result = node-name.
    IF node-id IS NOT INITIAL.
      result = |{ result }#{ node-id }|.
    ENDIF.
    result = |{ result }.{ attr }|.

  ENDMETHOD.

  METHOD view_is_handler.

    DATA(lv_value) = condense( CONV string( value ) ).
    result = xsdbool( find( val = c_view_handler
                            sub = | { name } | ) >= 0
                      OR lv_value CP `.eB(*`
                      OR lv_value CP `.eBP(*`
                      OR lv_value CP `.eF(*` ).

  ENDMETHOD.

  METHOD view_check_enum.

    LOOP AT node-t_attr INTO DATA(ls_attr).
      " state of a sap.m.Switch is a boolean, not the enum ValueState
      IF find( val = c_view_enum
               sub = | { ls_attr-name } | ) < 0
          OR ( node-name = `Switch` AND ls_attr-name = `state` ).
        CONTINUE.
      ENDIF.
      DATA(lv_where) = view_where( node = node
                                   attr = ls_attr-name ).
      IF ls_attr-value IS INITIAL.
        INSERT |V2 { lv_where } is empty| INTO TABLE result.
      ELSEIF ls_attr-value(1) <> `{`.
        CONTINUE.
      ELSEIF strlen( ls_attr-value ) < 2 OR ls_attr-value+1(1) <> `=`.
        INSERT |V2 { lv_where } = "{ ls_attr-value }": a plain binding renders an initial value as an empty string|
               INTO TABLE result.
      ELSEIF view_last_literal( ls_attr-value ) IS INITIAL.
        INSERT |V2 { lv_where } = "{ ls_attr-value }": the expression does not end with a quoted fallback value|
               INTO TABLE result.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD view_check_handler.

    DATA lt_found TYPE string_table.

    LOOP AT node-t_attr INTO DATA(ls_attr).
      DATA(lv_where) = view_where( node = node
                                   attr = ls_attr-name ).
      IF node-name = `HTML` AND ls_attr-name = `content` AND ls_attr-value CS `<script`.
        INSERT |V10 { lv_where } contains a script element| INTO TABLE result.
      ENDIF.
      IF ls_attr-value IS INITIAL OR view_is_handler( name  = ls_attr-name
                                                      value = ls_attr-value ) = abap_false.
        CONTINUE.
      ENDIF.
      DATA(lt_part) = view_split( val = ls_attr-value
                                  sep = `;` ).
      LOOP AT lt_part INTO DATA(lv_part) WHERE table_line IS NOT INITIAL. "#EC CI_SORTSEQ
        IF lv_part CP `.eB(*` OR lv_part CP `.eBP(*`.
          lt_found = view_check_backend( part  = lv_part
                                         where = lv_where ).
        ELSEIF lv_part CP `.eF(*`.
          lt_found = view_check_frontend( part  = lv_part
                                          where = lv_where ).
        ELSE.
          lt_found = VALUE #( ( |V10 { lv_where }: "{ lv_part }" is no framework wire (raw JavaScript)| ) ).
        ENDIF.
        INSERT LINES OF lt_found INTO TABLE result.
      ENDLOOP.
    ENDLOOP.

  ENDMETHOD.

  METHOD view_check_backend.

    " .eB(['EVENT'], arg, ...) and .eBP($event, condition, ['EVENT'], arg,
    " ...): the event array, then the arguments up to the last bracket
    DATA lv_name TYPE string.
    DATA(lv_open) = find( val = part
                          sub = `[` ).
    DATA(lv_close) = -1.
    IF lv_open >= 0.
      lv_close = find( val = part
                       sub = `]`
                       off = lv_open ).
    ENDIF.
    DATA(lv_end) = find( val = part
                         sub = `)`
                         occ = -1 ).
    IF lv_close < 0 OR lv_end < lv_close.
      INSERT |V3 { where }: no event array in "{ part }"| INTO TABLE result.
      RETURN.
    ENDIF.

    DATA(lt_name) = view_split( val = substring( val = part
                                                 off = lv_open + 1
                                                 len = lv_close - lv_open - 1 )
                                sep = `,` ).
    IF lt_name IS NOT INITIAL.
      lv_name = lt_name[ 1 ].
    ENDIF.
    IF strlen( lv_name ) < 3 OR lv_name(1) <> `'`.
      INSERT |V3 { where }: the event has no name in "{ part }"| INTO TABLE result.
    ENDIF.

    DATA(lt_arg) = view_split( val = substring( val = part
                                                off = lv_close + 1
                                                len = lv_end - lv_close - 1 )
                               sep = `,` ).
    LOOP AT lt_arg INTO DATA(lv_arg) WHERE table_line IS NOT INITIAL. "#EC CI_SORTSEQ
      IF view_arg_simple( lv_arg ) = abap_false.
        INSERT |V3 { where }: the argument "{ lv_arg }" is not simple| INTO TABLE result.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD view_check_frontend.

    " .eF('ACTION', ...) - the action is a name the framework knows
    " (z2ui5_if_client=>cs_event), never code
    DATA lv_name TYPE string.
    DATA(lv_first) = find( val = part
                           sub = `'` ).
    DATA(lv_second) = -1.
    IF lv_first >= 0.
      lv_second = find( val = part
                        sub = `'`
                        off = lv_first + 1 ).
    ENDIF.
    IF lv_first + 1 < lv_second.
      lv_name = substring( val = part
                           off = lv_first + 1
                           len = lv_second - lv_first - 1 ).
    ENDIF.
    IF lv_name IS INITIAL OR lv_name CN `ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_`.
      INSERT |V10 { where }: "{ part }" names no framework action| INTO TABLE result.
    ENDIF.

  ENDMETHOD.

  METHOD view_check_item.

    " a control in a row template exists once per row: an input there is
    " a table the user edits, which the rule asks to keep out of the rows
    IF find( val = c_view_input
             sub = | { node-name } | ) >= 0
        AND NOT ( node-name = `CheckBox` AND view_attr( node = node
                                                       attr  = `displayOnly` ) = `true` )
        AND NOT ( node-name = `Link` AND view_attr( node = node
                                                   attr  = `href` ) IS NOT INITIAL ).
      INSERT |V11 { node-name }: an interactive control in a row template| INTO TABLE result.
    ENDIF.

    LOOP AT node-t_attr INTO DATA(ls_attr) WHERE value IS NOT INITIAL. "#EC CI_SORTSEQ
      IF view_is_handler( name  = ls_attr-name
                          value = ls_attr-value ) = abap_true.
        INSERT |V11 { view_where( node = node
                                  attr = ls_attr-name ) }: an event handler in a row template| INTO TABLE result.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD view_last_literal.

    " the closing brackets of a chain are skipped: {= a ? 'X' : (b ? 'Y' : 'Z') }
    DATA(lv_text) = shift_right( val = CONV string( val )
                                 sub = ` ` ).
    DATA(lv_len) = strlen( lv_text ).
    IF lv_len < 5 OR substring( val = lv_text
                                off = lv_len - 1
                                len = 1 ) <> `}`.
      RETURN.
    ENDIF.
    lv_text = shift_right( val = substring( val = lv_text
                                            len = lv_len - 1 )
                           sub = ` ` ).
    lv_len = strlen( lv_text ).
    WHILE lv_len > 0 AND substring( val = lv_text
                                    off = lv_len - 1
                                    len = 1 ) = `)`.
      lv_text = shift_right( val = substring( val = lv_text
                                              len = lv_len - 1 )
                             sub = ` ` ).
      lv_len = strlen( lv_text ).
    ENDWHILE.
    IF lv_len < 3 OR substring( val = lv_text
                                off = lv_len - 1
                                len = 1 ) <> `'`.
      RETURN.
    ENDIF.
    DATA(lv_start) = find( val = lv_text
                           sub = `'`
                           occ = -2 ).
    IF lv_start < 0 OR lv_len - 2 <= lv_start.
      RETURN.
    ENDIF.
    result = substring( val = lv_text
                        off = lv_start + 1
                        len = lv_len - lv_start - 2 ).

  ENDMETHOD.

  METHOD view_arg_simple.

    " a literal, ${PATH}, or a $event / $source / $parameters path down to
    " the value - what the frontend resolves through a binding, not code
    CONSTANTS lc_ctx_path TYPE string VALUE `.getBindingContext().getPath()`.
    DATA(lv_arg) = condense( CONV string( val ) ).
    DATA(lv_len) = strlen( lv_arg ).
    IF lv_len = 0 OR lv_arg CO `0123456789` OR lv_arg = `true` OR lv_arg = `false`.
      result = abap_true.
      RETURN.
    ENDIF.
    IF lv_arg(1) = `'`.
      result = xsdbool( lv_len >= 2 AND substring( val = lv_arg
                                                   off = lv_len - 1
                                                   len = 1 ) = `'` ).
      RETURN.
    ENDIF.
    " the path of the row a drop or a selection names:
    " ${$parameters>/draggedControl}.getBindingContext().getPath()
    IF strlen( lc_ctx_path ) < lv_len AND lv_arg CP |*{ lc_ctx_path }|.
      DATA(lv_head) = substring( val = lv_arg
                                 len = lv_len - strlen( lc_ctx_path ) ).
      result = xsdbool( lv_head CP `${$parameters>/*}` AND view_arg_simple( lv_head ) = abap_true ).
      RETURN.
    ENDIF.
    IF lv_len < 4 OR lv_arg(2) <> `${` OR substring( val  = lv_arg
                                                      off = lv_len - 1
                                                      len = 1 ) <> `}`.
      RETURN.
    ENDIF.
    DATA(lv_inner) = substring( val = lv_arg
                                off = 2
                                len = lv_len - 3 ).
    IF lv_inner IS INITIAL OR lv_inner CA ` ?:=()+!&|<'"{}`.
      RETURN.
    ENDIF.
    IF lv_inner(1) = `$` AND ( find( val = lv_inner
                                     sub = `>/` ) < 0
                            OR ( ( lv_inner CS `rowContext` OR lv_inner CS `rowBindingContext` )
                                 AND lv_inner NP `*/sPath` ) ).
      RETURN.
    ENDIF.
    result = abap_true.

  ENDMETHOD.

  METHOD view_split.

    DATA lv_quote TYPE string.
    DATA lv_depth TYPE i.
    DATA lv_from TYPE i.
    DATA lv_part TYPE string.
    DATA(lv_text) = CONV string( val ).
    DATA(lv_len) = strlen( lv_text ).
    DATA(lv_pos) = 0.

    WHILE lv_pos < lv_len.
      DATA(lv_char) = substring( val = lv_text
                                 off = lv_pos
                                 len = 1 ).
      IF lv_quote IS NOT INITIAL.
        CASE lv_char.
          WHEN `\`.
            lv_pos = lv_pos + 1.
          WHEN lv_quote.
            CLEAR lv_quote.
        ENDCASE.
      ELSEIF lv_char = `'` OR lv_char = `"`.
        lv_quote = lv_char.
      ELSEIF lv_char = `(` OR lv_char = `[` OR lv_char = `{`.
        lv_depth = lv_depth + 1.
      ELSEIF lv_char = `)` OR lv_char = `]` OR lv_char = `}`.
        lv_depth = lv_depth - 1.
      ELSEIF lv_char = sep AND lv_depth = 0.
        lv_part = condense( substring( val = lv_text
                                       off = lv_from
                                       len = lv_pos - lv_from ) ).
        INSERT lv_part INTO TABLE result.
        lv_from = lv_pos + 1.
      ENDIF.
      lv_pos = lv_pos + 1.
    ENDWHILE.
    IF lv_from > lv_len.
      lv_from = lv_len.
    ENDIF.
    lv_part = condense( substring( val = lv_text
                                   off = lv_from ) ).
    INSERT lv_part INTO TABLE result.

  ENDMETHOD.

ENDCLASS.
