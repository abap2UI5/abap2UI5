CLASS zcl_flight_search DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.

    TYPES:
      BEGIN OF ty_s_flight,
        carrid    TYPE string,
        carrname  TYPE string,
        connid    TYPE string,
        cityfrom  TYPE string,
        cityto    TYPE string,
        fldate    TYPE d,
        deptime   TYPE t,
        planetype TYPE string,
        price     TYPE p LENGTH 10 DECIMALS 2,
        currency  TYPE string,
        seatsmax  TYPE i,
        seatsocc  TYPE i,
      END OF ty_s_flight.
    TYPES ty_t_flight TYPE STANDARD TABLE OF ty_s_flight WITH EMPTY KEY.

    TYPES:
      BEGIN OF ty_s_detail,
        title     TYPE string,
        flight    TYPE ty_s_flight,
        seatsfree TYPE i,
        occupancy TYPE i,
        occ_text  TYPE string,
        occ_state TYPE string,
      END OF ty_s_detail.

    "! the flights the search lets through - the rows of the table
    DATA t_flight TYPE ty_t_flight.
    "! what the user typed into the search field
    DATA search TYPE string.
    "! the table title with the number of hits
    DATA table_title TYPE string.
    "! the flight the detail dialog shows
    DATA s_detail TYPE ty_s_detail.

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.

    METHODS view_display.
    METHODS on_event.
    METHODS on_detail.
    METHODS detail_set
      IMPORTING
        flight TYPE ty_s_flight.
    METHODS detail_display.
    METHODS flights_load.
    "! the "database" - in a real app a SELECT over SFLIGHT, SPFLI and SCARR
    METHODS flights_select
      RETURNING
        VALUE(result) TYPE ty_t_flight.

  PRIVATE SECTION.
ENDCLASS.


CLASS zcl_flight_search IMPLEMENTATION.

  METHOD z2ui5_if_app~main.

    me->client = client.
    IF client->check_on_init( ).
      flights_load( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ).
      view_display( ).
    ELSEIF client->check_on_event( ).
      on_event( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA(view) = z2ui5_cl_ui5_view_builder=>factory(
        )->ele( n = `View` ns = `mvc`
            )->a( n = `displayBlock` v = `true`
            )->a( n = `height`       v = `100%`
            )->a( n = `xmlns`        v = `sap.m`
            )->a( n = `xmlns:mvc`    v = `sap.ui.core.mvc` ).

    DATA(page) = view->ele( `Shell`
        )->ele( `Page`
            )->a( n = `title`          v = `Flights`
            )->a( n = `showNavButton`  b = client->check_app_prev_stack( )
            )->a( n = `navButtonPress` v = client->_event_nav_app_leave( ) ).

    DATA(table) = page->ele( `Table`
        )->a( n = `items`      v = client->_bind( t_flight )
        )->a( n = `noDataText` v = `No flights match the search` ).

    " the search runs in ABAP on every keystroke: check_queue_last keeps the
    " last keystroke typed while a roundtrip is in flight, check_no_busy keeps
    " the busy overlay away from the field being typed into
    table->ele( `headerToolbar`
        )->ele( `OverflowToolbar`
            )->tag( `Title`
                )->a( n = `text` v = client->_bind( table_title )
            )->tag( `ToolbarSpacer`
            )->ele( `SearchField`
                )->a( n = `placeholder` v = `Airline, flight number or city`
                )->a( n = `value`       v = client->_bind( search )
                )->a( n = `liveChange`  v = client->_event( val    = `SEARCH`
                                                            s_ctrl = VALUE #( check_queue_last = abap_true
                                                                              check_no_busy    = abap_true ) )
                )->ele( `layoutData`
                    )->tag( `OverflowToolbarLayoutData`
                        )->a( n = `maxWidth`   v = `20rem`
                        )->a( n = `shrinkable` v = `true`
                        )->a( n = `priority`   v = `NeverOverflow` ).

    table->ele( `columns`
        )->ele( `Column`
            )->tag( `Text`
                )->a( n = `text` v = `Airline`
        )->end(
        )->ele( `Column`
            )->tag( `Text`
                )->a( n = `text` v = `From`
        )->end(
        )->ele( `Column`
            )->tag( `Text`
                )->a( n = `text` v = `To`
        )->end(
        )->ele( `Column`
            )->a( n = `minScreenWidth` v = `Tablet`
            )->a( n = `demandPopin`    v = `true`
            )->tag( `Text`
                )->a( n = `text` v = `Date`
        )->end(
        )->ele( `Column`
            )->a( n = `minScreenWidth` v = `Tablet`
            )->a( n = `demandPopin`    v = `true`
            )->tag( `Text`
                )->a( n = `text` v = `Departure`
        )->end(
        )->ele( `Column`
            )->a( n = `hAlign` v = `End`
            )->tag( `Text`
                )->a( n = `text` v = `Price` ).

    " a pressed row sends its key, not its position - the handler reads the
    " flight again by it
    table->ele( `items`
        )->ele( `ColumnListItem`
            )->a( n = `type`  v = `Active`
            )->a( n = `press` v = client->_event( val   = `DETAIL`
                                                  t_arg = VALUE #( ( `${CARRID}` )
                                                                   ( `${CONNID}` )
                                                                   ( `${FLDATE}` ) ) )
            )->ele( `cells`
                )->tag( `ObjectIdentifier`
                    )->a( n = `title` v = `{CARRNAME}`
                    )->a( n = `text`  v = `{CARRID} {CONNID}`
                )->tag( `Text`
                    )->a( n = `text` v = `{CITYFROM}`
                )->tag( `Text`
                    )->a( n = `text` v = `{CITYTO}`
                )->tag( `Text`
                    )->a( n = `text` v = `{ path: 'FLDATE', type: 'sap.ui.model.type.Date', ` &&
                                         `formatOptions: { source: { pattern: 'yyyy-MM-dd' }, style: 'medium' } }`
                )->tag( `Text`
                    )->a( n = `text` v = `{ path: 'DEPTIME', type: 'sap.ui.model.type.Time', ` &&
                                         `formatOptions: { source: { pattern: 'HH:mm:ss' }, style: 'short' } }`
                )->tag( `ObjectNumber`
                    )->a( n = `number` v = `{ parts: [ 'PRICE', 'CURRENCY' ], type: 'sap.ui.model.type.Currency', ` &&
                                           `formatOptions: { showMeasure: false } }`
                    )->a( n = `unit`   v = `{CURRENCY}` ).

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD on_event.

    CASE client->get_event( ).
      WHEN `SEARCH`.
        flights_load( ).
      WHEN `DETAIL`.
        on_detail( ).
    ENDCASE.

  ENDMETHOD.


  METHOD on_detail.

    DATA lv_fldate TYPE d.

    DATA(lv_carrid) = client->get_event_arg( ).
    DATA(lv_connid) = client->get_event_arg( 2 ).
    " a TYPE d travels as yyyy-MM-dd
    lv_fldate = replace( val  = client->get_event_arg( 3 )
                         sub  = `-`
                         with = ``
                         occ  = 0 ).

    " read by key, so the dialog shows what the database holds now and not
    " what the table showed when it was loaded
    LOOP AT flights_select( ) INTO DATA(ls_flight)
         WHERE carrid = lv_carrid AND connid = lv_connid AND fldate = lv_fldate.
      detail_set( ls_flight ).
      detail_display( ).
      RETURN.
    ENDLOOP.

    client->message_toast_display( `This flight is no longer available.` ).

  ENDMETHOD.


  METHOD detail_set.

    " everything the dialog shows is computed here and bound - the view
    " carries no formatter and no threshold
    s_detail = VALUE #(
        title     = |{ flight-carrid } { flight-connid }: { flight-cityfrom } - { flight-cityto }|
        flight    = flight
        seatsfree = flight-seatsmax - flight-seatsocc
        occ_text  = |{ flight-seatsocc } of { flight-seatsmax } seats booked| ).

    IF flight-seatsmax > 0.
      s_detail-occupancy = flight-seatsocc * 100 / flight-seatsmax.
    ENDIF.

    s_detail-occ_state = COND #( WHEN s_detail-occupancy >= 90 THEN `Error`
                                 WHEN s_detail-occupancy >= 70 THEN `Warning`
                                 ELSE `Success` ).

  ENDMETHOD.


  METHOD detail_display.

    DATA(popup) = z2ui5_cl_ui5_view_builder=>factory(
        )->ele( n = `FragmentDefinition` ns = `core`
            )->a( n = `xmlns`      v = `sap.m`
            )->a( n = `xmlns:core` v = `sap.ui.core`
            )->a( n = `xmlns:form` v = `sap.ui.layout.form` ).

    DATA(dialog) = popup->ele( `Dialog`
        )->a( n = `title`        v = client->_bind( s_detail-title )
        )->a( n = `contentWidth` v = `28rem` ).

    dialog->ele( n = `SimpleForm` ns = `form`
        )->a( n = `editable`   v = `false`
        )->a( n = `layout`     v = `ResponsiveGridLayout`
        )->a( n = `labelSpanS` v = `4`
        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text` v = `Airline`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( s_detail-flight-carrname )
            )->tag( `Label`
                )->a( n = `text` v = `From`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( s_detail-flight-cityfrom )
            )->tag( `Label`
                )->a( n = `text` v = `To`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( s_detail-flight-cityto )
            )->tag( `Label`
                )->a( n = `text` v = `Date`
            )->tag( `Text`
                )->a( n = `text` v = |\{ path: '{ client->_bind_path( s_detail-flight-fldate ) }', | &&
                                     |type: 'sap.ui.model.type.Date', | &&
                                     |formatOptions: \{ source: \{ pattern: 'yyyy-MM-dd' \}, style: 'full' \} \}|
            )->tag( `Label`
                )->a( n = `text` v = `Departure`
            )->tag( `Text`
                )->a( n = `text` v = |\{ path: '{ client->_bind_path( s_detail-flight-deptime ) }', | &&
                                     |type: 'sap.ui.model.type.Time', | &&
                                     |formatOptions: \{ source: \{ pattern: 'HH:mm:ss' \}, style: 'short' \} \}|
            )->tag( `Label`
                )->a( n = `text` v = `Aircraft`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( s_detail-flight-planetype )
            )->tag( `Label`
                )->a( n = `text` v = `Price`
            )->tag( `ObjectNumber`
                )->a( n = `number` v = |\{ parts: [ '{ client->_bind_path( s_detail-flight-price ) }', | &&
                                       |'{ client->_bind_path( s_detail-flight-currency ) }' ], | &&
                                       |type: 'sap.ui.model.type.Currency', formatOptions: \{ showMeasure: false \} \}|
                )->a( n = `unit`   v = client->_bind( s_detail-flight-currency )
            )->tag( `Label`
                )->a( n = `text` v = `Free seats`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( s_detail-seatsfree )
            )->tag( `Label`
                )->a( n = `text` v = `Occupancy`
            )->tag( `ProgressIndicator`
                )->a( n = `percentValue` v = client->_bind( s_detail-occupancy )
                )->a( n = `displayValue` v = client->_bind( s_detail-occ_text )
                )->a( n = `state`        v = client->_bind( s_detail-occ_state ) ).

    " closing needs no roundtrip - the frontend tears the popup down itself
    dialog->ele( `endButton`
        )->tag( `Button`
            )->a( n = `text`  v = `Close`
            )->a( n = `press` v = client->follow_up_action( client->cs_event-popup_close ) ).

    client->popup_display( popup->stringify( ) ).

  ENDMETHOD.


  METHOD flights_load.

    " in a real app the search goes into the WHERE of the SELECT. Every word
    " typed has to occur, so "lufthansa berlin" finds the flight to Berlin
    SPLIT to_upper( condense( search ) ) AT ` ` INTO TABLE DATA(lt_word).

    CLEAR t_flight.
    LOOP AT flights_select( ) INTO DATA(ls_flight).
      DATA(lv_text) = to_upper( |{ ls_flight-carrid } { ls_flight-connid } { ls_flight-carrname } | &&
                                |{ ls_flight-cityfrom } { ls_flight-cityto }| ).
      DATA(lv_hit) = abap_true.
      LOOP AT lt_word INTO DATA(lv_word).
        IF lv_text NS lv_word.
          lv_hit = abap_false.
          EXIT.
        ENDIF.
      ENDLOOP.
      IF lv_hit = abap_true.
        INSERT ls_flight INTO TABLE t_flight.
      ENDIF.
    ENDLOOP.

    table_title = |Flights ({ lines( t_flight ) })|.

  ENDMETHOD.


  METHOD flights_select.

    result = VALUE #(
        ( carrid = `AA` carrname = `American Airlines`  connid = `0017` cityfrom = `New York`      cityto = `San Francisco`
          fldate = `20270112` deptime = `110000` planetype = `747-400`  price = `422.94`  currency = `USD` seatsmax = 385 seatsocc = 372 )
        ( carrid = `AA` carrname = `American Airlines`  connid = `0064` cityfrom = `San Francisco` cityto = `New York`
          fldate = `20270114` deptime = `090000` planetype = `A310-300` price = `422.94`  currency = `USD` seatsmax = 280 seatsocc = 131 )
        ( carrid = `AZ` carrname = `ITA Airways`        connid = `0555` cityfrom = `Rome`          cityto = `Frankfurt`
          fldate = `20270115` deptime = `190000` planetype = `737-800`  price = `185.00`  currency = `EUR` seatsmax = 140 seatsocc = 133 )
        ( carrid = `DL` carrname = `Delta Air Lines`    connid = `0106` cityfrom = `New York`      cityto = `Frankfurt`
          fldate = `20270117` deptime = `193500` planetype = `A380-800` price = `611.01`  currency = `USD` seatsmax = 475 seatsocc = 458 )
        ( carrid = `JL` carrname = `Japan Airlines`     connid = `0407` cityfrom = `Tokyo`         cityto = `Frankfurt`
          fldate = `20270118` deptime = `133000` planetype = `747-400`  price = `106136`  currency = `JPY` seatsmax = 385 seatsocc = 228 )
        ( carrid = `JL` carrname = `Japan Airlines`     connid = `0408` cityfrom = `Frankfurt`     cityto = `Tokyo`
          fldate = `20270120` deptime = `202500` planetype = `747-400`  price = `106136`  currency = `JPY` seatsmax = 385 seatsocc = 310 )
        ( carrid = `LH` carrname = `Lufthansa`          connid = `0400` cityfrom = `Frankfurt`     cityto = `New York`
          fldate = `20270118` deptime = `101000` planetype = `747-400`  price = `666.00`  currency = `EUR` seatsmax = 385 seatsocc = 371 )
        ( carrid = `LH` carrname = `Lufthansa`          connid = `0400` cityfrom = `Frankfurt`     cityto = `New York`
          fldate = `20270125` deptime = `101000` planetype = `747-400`  price = `666.00`  currency = `EUR` seatsmax = 385 seatsocc = 204 )
        ( carrid = `LH` carrname = `Lufthansa`          connid = `0402` cityfrom = `Frankfurt`     cityto = `New York`
          fldate = `20270119` deptime = `133000` planetype = `A330-300` price = `666.00`  currency = `EUR` seatsmax = 330 seatsocc = 251 )
        ( carrid = `LH` carrname = `Lufthansa`          connid = `2402` cityfrom = `Frankfurt`     cityto = `Berlin`
          fldate = `20270121` deptime = `103000` planetype = `A319-100` price = `242.00`  currency = `EUR` seatsmax = 120 seatsocc = 58 )
        ( carrid = `QF` carrname = `Qantas Airways`     connid = `0005` cityfrom = `Singapore`     cityto = `Frankfurt`
          fldate = `20270122` deptime = `225000` planetype = `A380-800` price = `1777.77` currency = `AUD` seatsmax = 475 seatsocc = 441 )
        ( carrid = `SQ` carrname = `Singapore Airlines` connid = `0002` cityfrom = `Singapore`     cityto = `San Francisco`
          fldate = `20270123` deptime = `170000` planetype = `A380-800` price = `1250.00` currency = `SGD` seatsmax = 475 seatsocc = 356 )
        ( carrid = `SQ` carrname = `Singapore Airlines` connid = `0015` cityfrom = `San Francisco` cityto = `Singapore`
          fldate = `20270126` deptime = `160000` planetype = `A380-800` price = `1250.00` currency = `SGD` seatsmax = 475 seatsocc = 195 )
        ( carrid = `UA` carrname = `United Airlines`    connid = `0941` cityfrom = `Frankfurt`     cityto = `San Francisco`
          fldate = `20270127` deptime = `143000` planetype = `767-200`  price = `879.82`  currency = `USD` seatsmax = 260 seatsocc = 247 ) ).

  ENDMETHOD.

ENDCLASS.
