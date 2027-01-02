"! The model IN: the MODEL of a request written back into the bound
"! attributes of the app (main_json_to_attri) - whole values and the row
"! and cell deltas of tables (delta_*). What could not be applied is
"! recorded on the owning model's mt_skipped. Part of
"! z2ui5_cl_ui5_srv_model, which owns the attribute table; the caller
"! creates the part it needs.
CLASS /z2ui5/cl_ui5_srv_model_in DEFINITION PUBLIC CREATE PUBLIC.

  PUBLIC SECTION.

    METHODS constructor
      IMPORTING
        model TYPE REF TO /z2ui5/cl_ui5_srv_model.


    "! iv_prefix is the node the bound attributes sit below - the MODEL
    "! path of the request tree (z2ui5_if_ui5_types=>ty_s_request-model_path),
    "! so the request is read in place instead of its model being sliced
    "! out; initial when `model` is the model itself
    METHODS main_json_to_attri
      IMPORTING
        model     TYPE REF TO /z2ui5/if_ui5_ajs
        iv_prefix TYPE string OPTIONAL.

    "! Apply the row delta under iv_path/__delta of io_val_front to the
    "! table attribute iv_name. iv_path is the attribute's node in the
    "! request model (name_client); left initial when io_val_front IS that
    "! node - the shape the tests hand in
    METHODS delta_apply_to_table
      IMPORTING
        io_val_front TYPE REF TO /z2ui5/if_ui5_ajs
        iv_name      TYPE string
        iv_path      TYPE string OPTIONAL
      RAISING
        /z2ui5/cx_ui5_ajs_error.

  PROTECTED SECTION.
    DATA mo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    " the owning model's attribute table - the same reference, never reassigned there
    DATA mt_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.

    " the type kind of a fixed-length character field, as
    " z2ui5_cl_ui5_util_context=>rtti_get_type_kind answers it - the kind
    " the utility class has no constant of its own for
    CONSTANTS c_type_kind_char TYPE string VALUE `C`.


    "! the row delta of a SORTED or HASHED table: applied to a standard copy
    "! in the table's own order (the order the model wrote the array in) and
    "! written back as a whole - a key the edit makes a duplicate is refused
    "! and traced, the table kept as it was. An edit that moves a row - a
    "! key column of a sorted table - leaves the client's array in an order
    "! the table no longer has: the model is flagged for a push
    "! (z2ui5_cl_ui5_srv_model->mv_client_stale)
    METHODS delta_apply_keyed
      IMPORTING
        io_delta      TYPE REF TO /z2ui5/if_ui5_ajs
        iv_base       TYPE string
        iv_table      TYPE string
        iv_row_parent TYPE i DEFAULT 0
        ir_tab        TYPE REF TO data
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! the rows of it_std, one by one, into the empty keyed table behind
    "! ir_new - first to last, or last to first with iv_backward. abap_false
    "! for a row the table refuses (a duplicate of a unique key); the table
    "! is then left half filled. Last to first is the order that keeps rows
    "! of one non-unique sorted key as they were (see delta_apply_keyed)
    METHODS delta_keyed_rebuild
      IMPORTING
        it_std        TYPE STANDARD TABLE
        ir_new        TYPE REF TO data
        iv_backward   TYPE abap_bool DEFAULT abap_false
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! iv_row_parent carries the 1-based row index of the IMMEDIATE parent
    "! into a nested-table recursion, so a skipped inner cell can name the
    "! record that owns it (ty_s_model_skip-row_parent); 0 at the top level.
    "! iv_base is the __delta node inside io_delta - the rows are its
    "! members, addressed by their full path. No sub-tree is sliced off.
    METHODS delta_apply_nodes
      IMPORTING
        io_delta      TYPE REF TO /z2ui5/if_ui5_ajs
        iv_base       TYPE string
        iv_table      TYPE string
        iv_row_parent TYPE i OPTIONAL
      CHANGING
        ct_tab        TYPE STANDARD TABLE
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    " what delta_apply_field learnt about a COLUMN of the table it is
    " writing: whether a nested table there is a standard one, and the type
    " kind of a scalar there. Both are decided by the component's type, so
    " once per column per delta, not per cell. Neither is a key component,
    " so a write through the row reference is legal
    TYPES:
      BEGIN OF ty_s_col_kind,
        field     TYPE string,
        standard  TYPE abap_bool,
        type_kind TYPE string,
      END OF ty_s_col_kind.
    TYPES ty_t_col_kind TYPE SORTED TABLE OF ty_s_col_kind WITH UNIQUE KEY field.

    "! Apply one delta field value into the referenced row component. A
    "! single malformed cell (e.g. text into a numeric target) is skipped
    "! here so it cannot abort the whole model batch - and the skip is
    "! recorded in mt_skipped, because a cell that vanishes without a word is
    "! what made a typed price disappear while the browser kept showing it.
    "! is_cell IS the trace entry: it names the cell the caller resolved
    "! (table path, 1-based row, component), so nothing has to be derived
    "! again in the handler. Only a value that ARRIVED can be recorded here -
    "! the caller reaches this method per member of the delta row, so an
    "! absent field never becomes an entry.
    "! ir_before is a scratch component of the SAME type as ir_comp, owned
    "! by the caller's work row - the old value is kept there while the
    "! write may still be refused. ct_col_kind is the caller's memory of
    "! the table kinds per column (see ty_t_col_kind)
    METHODS delta_apply_field
      IMPORTING
        io_delta    TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path     TYPE string
        is_cell     TYPE /z2ui5/if_client=>ty_s_model_skip
        ir_comp     TYPE REF TO data
        ir_before   TYPE REF TO data
      CHANGING
        ct_col_kind TYPE ty_t_col_kind
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! The cells of ONE delta row (iv_row_path) into the row ir_row, the
    "! old values kept aside in ir_work_row - see delta_apply_nodes
    METHODS delta_apply_row
      IMPORTING
        io_delta      TYPE REF TO /z2ui5/if_ui5_ajs
        iv_row_path   TYPE string
        iv_table      TYPE string
        iv_row        TYPE i
        iv_row_parent TYPE i
        ir_row        TYPE REF TO data
        ir_work_row   TYPE REF TO data
      CHANGING
        ct_col_kind   TYPE ty_t_col_kind
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! The data object the cells of one delta row go into: the row itself,
    "! or - a table of references - the row its reference
    "! points to. Nothing for a row no cell can go into: an unbound
    "! reference, a line that is no structure. iv_line_kind is the type
    "! kind of the table's line
    METHODS delta_row_target
      IMPORTING
        ir_row        TYPE REF TO data
        iv_line_kind  TYPE string
      RETURNING
        VALUE(result) TYPE REF TO data.

    "! A delta member that names no component of the row but a NAMESPACE
    "! of some (`CWM` for `/CWM/XCWMAT`, json_ns_text): every member of its
    "! object is applied to the component `/CWM/&lt;member&gt;` as a cell of
    "! its own. ev_taken abap_false when none of its members names a
    "! component - the caller goes on as before. Called for a member that is
    "! an object, with its path (iv_path)
    METHODS delta_apply_ns
      IMPORTING
        io_delta      TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path       TYPE string
        iv_fld        TYPE string
        iv_table      TYPE string
        iv_row        TYPE i
        iv_row_parent TYPE i
        ir_row        TYPE REF TO data
        ir_work_row   TYPE REF TO data
      EXPORTING
        ev_taken      TYPE abap_bool
      CHANGING
        ct_col_kind   TYPE ty_t_col_kind
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! A whole object or array value into its target: to_abap( ), and for
    "! a type with namespaced components json_ns_to_abap after it - to_abap
    "! knows no member `ABC` and leaves `/ABC/FIELD` initial
    METHODS json_to_abap
      IMPORTING
        io_json TYPE REF TO /z2ui5/if_ui5_ajs
        ir_ref  TYPE REF TO data
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    " a reference component of a structure a whole value is written into:
    " where it is, and the reference it held (json_to_abap_member)
    TYPES:
      BEGIN OF ty_s_keep,
        comp  TYPE REF TO data,
        value TYPE REF TO data,
      END OF ty_s_keep.
    TYPES ty_t_keep TYPE STANDARD TABLE OF ty_s_keep WITH DEFAULT KEY.

    "! The members of a whole value made into what to_abap( ) reads, before
    "! it reads them - see json_to_abap_member. iv_path is a node of io_json
    "! (empty: its root), ir_ref the data object it is written into (for a
    "! table line, any line: only its type is asked). iv_keep is abap_true
    "! while the path runs through structures only - the components there
    "! are the target's own, and their references are put back after
    "! to_abap( ) (json_to_abap_keep). ct_col_kind remembers the kinds of the
    "! columns of a table, so its rows do not ask RTTI per cell
    METHODS json_to_abap_prepare
      IMPORTING
        io_json     TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path     TYPE string
        ir_ref      TYPE REF TO data
        iv_keep     TYPE abap_bool
      CHANGING
        ct_col_kind TYPE ty_t_col_kind
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! one member of a structure node, see json_to_abap_prepare
    METHODS json_to_abap_member
      IMPORTING
        io_json      TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path      TYPE string
        ir_comp      TYPE REF TO data
        iv_type_kind TYPE string
        iv_keep      TYPE abap_bool
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! whether the value behind the reference is a SORTED table - the one
    "! kind whose rows are not where the client's array has them
    METHODS check_table_sorted
      IMPORTING
        ir_ref        TYPE REF TO data
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! a text member of a whole value - for a CHARACTER or a NUMERIC TEXT
    "! field - checked the way a cell of that kind is (delta_check_fits,
    "! delta_check_numc) before to_abap( ) assigns it unchecked
    METHODS json_to_abap_text
      IMPORTING
        io_json      TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path      TYPE string
        ir_comp      TYPE REF TO data
        iv_type_kind TYPE string
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! The references of the structure behind ir_ref and of the structures
    "! below it - not of table rows, which to_abap( ) builds anew - each
    "! with the reference it holds now: to_abap( ) clears the whole target,
    "! and a reference takes no value from the wire (json_to_abap_member)
    METHODS json_to_abap_keep
      IMPORTING
        ir_ref  TYPE REF TO data
      CHANGING
        ct_keep TYPE ty_t_keep.

    "! A date or a time as the wire carries it, as the digits the ABAP type
    "! holds: the ISO form (`2024-01-15`, `12:30:00`) unpacked, plain digits
    "! as they are, and EMPTY for a cleared one - the empty text of a cleared
    "! DatePicker / TimePicker, and the blanks of a date or time that was once
    "! stored as text and shipped back as `    -  -  ` / `  :  :  `. Anything
    "! else is refused (delta_check_digits). iv_type_kind is the target's,
    "! date or time
    METHODS date_time_digits
      IMPORTING
        iv_value      TYPE string
        iv_type_kind  TYPE csequence
      RETURNING
        VALUE(result) TYPE string.

    "! Whether a date or a time arrives exactly as the model wrote the one
    "! the field holds. A structure is sent whole, so the untouched `24:00:00`
    "! of a row that came from the database travels with the edit of its
    "! sibling - judged like an edit it refused that edit, every time. Digits
    "! only: what is none to_abap( ) cannot read back
    METHODS check_date_time_held
      IMPORTING
        iv_value      TYPE string
        ir_comp       TYPE REF TO data
        iv_type_kind  TYPE csequence
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! Whether a text for a packed field is an instant a TIMESTAMP(L) can
    "! hold (`2024-01-15T12:30:00Z`) - not a price, and not the initial
    "! timestamp ajson writes as `0000-00-00T00:00:00Z`. A date or a time
    "! that does not exist is refused: ajson converts it unchecked, which on
    "! a system leaves the field initial without a word
    METHODS check_instant
      IMPORTING
        iv_value      TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! An instant as get_timestampl( ) read it, with every digit of its
    "! fraction: ajson keeps six of the seven a TIMESTAMPL has (it reads the
    "! fraction through eight characters, `0.` among them), so an untouched
    "! 12:30:45.1234567 came back as 12:30:45.1234560
    METHODS instant_fraction
      IMPORTING
        iv_value      TYPE string
        iv_stamp      TYPE timestampl
      RETURNING
        VALUE(result) TYPE timestampl.

    "! The packed half of json_to_abap_member: the instant of a member read
    "! as in a cell
    METHODS json_to_abap_instant
      IMPORTING
        io_json TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path TYPE string
        ir_comp TYPE REF TO data
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! The other packed half: a number with an exponent (`5e-7`, what
    "! JSON.stringify( ) writes below 1e-6) handed to to_abap( ) in plain
    "! notation - a packed field takes no exponent from a text on a system
    METHODS json_to_abap_exponent
      IMPORTING
        io_json TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path TYPE string
        ir_comp TYPE REF TO data
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! A JSON number with an exponent assigned to a packed target through a
    "! decimal float; false when the node is no such number, and nothing is
    "! assigned then
    METHODS packed_exponent_apply
      IMPORTING
        io_json       TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path       TYPE string
        ir_comp       TYPE REF TO data
      RETURNING
        VALUE(result) TYPE abap_bool
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! A numeric text (NUMC) takes digits only, and no more of them than it
    "! has places - the assignment does not check: on a system it drops
    "! what is no digit (`12a3` became 00123), the transpiled runtime keeps
    "! it (`-5` became 000-5), and a value too long loses its leading
    "! digits. Refused like a date that is no date (delta_check_digits).
    "! Called after the assignment, with the text that was assigned
    METHODS delta_check_numc
      IMPORTING
        iv_value TYPE string
        iv_comp  TYPE any.

    "! A character field (c) takes as many characters as it has and drops
    "! the rest - no exception, no t_model_skipped entry, and the browser
    "! went on showing the whole text while the app worked with the front
    "! of it. Refused like a numeric text that does not fit
    "! (delta_check_numc): the old value stands and t_model_skipped says
    "! why. Called after the assignment, with the text that was assigned
    METHODS delta_check_fits
      IMPORTING
        iv_value TYPE string
        iv_comp  TYPE any.

    "! Whether a member name the client sent may address a component at
    "! all. ASSIGN COMPONENT reads more than a name out of a text: digits
    "! only are a POSITION (`0` the whole row), `SUB-FIELD` reaches into a
    "! nested structure, `FIELD+2(3)` into a part of a field and
    "! `OREF->ATTR` into an object a column points to. The frontend sends
    "! none of these - a cell is always addressed by the name of its column
    "! - so a name carrying one names no column, and is passed over like
    "! one that is not there
    METHODS check_member_name
      IMPORTING
        iv_name       TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! the namespaced components below ir_ref filled from the node iv_path
    "! of io_json (`/ABC/FIELD` from `&lt;iv_path&gt;/ABC/FIELD`) - the rows
    "! of a standard table and the components of a structure, at every depth
    METHODS json_ns_to_abap
      IMPORTING
        io_json TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path TYPE string
        ir_ref  TYPE REF TO data
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! The sorted and hashed tables below iv_path whose rows have
    "! namespaced components. to_abap( ) leaves those components initial
    "! until json_ns_to_abap fills them - in the KEY of such a table every
    "! row is then the duplicate of the first, and the whole value was
    "! refused. They are kept from to_abap( ) and built by json_ns_to_abap
    METHODS json_ns_keyed_paths
      IMPORTING
        io_json TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path TYPE string
        ir_ref  TYPE REF TO data
      CHANGING
        ct_path TYPE string_table
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! the sorted / hashed table half of json_ns_to_abap: rebuilt row by
    "! row from the array, each row through json_to_abap( )
    METHODS json_ns_to_abap_keyed
      IMPORTING
        io_json TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path TYPE string
        ir_ref  TYPE REF TO data
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! the structure half of json_ns_to_abap
    METHODS json_ns_to_abap_struc
      IMPORTING
        io_json TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path TYPE string
        ir_ref  TYPE REF TO data
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! Every cell of a delta the table shape refuses lands in mt_skipped -
    "! the counterpart of delta_apply_nodes for a __delta on what is no table
    "! and for a keyed table left with a duplicate key (see delta_apply_keyed)
    METHODS delta_skip_nodes
      IMPORTING
        io_delta      TYPE REF TO /z2ui5/if_ui5_ajs
        iv_base       TYPE string
        iv_table      TYPE string
        iv_row_parent TYPE i DEFAULT 0.

    "! Every cell of ONE delta row lands in mt_skipped - for a row the table
    "! cannot take (delta_skip_nodes) and for an index past the table's end
    "! (delta_apply_nodes)
    METHODS delta_skip_row
      IMPORTING
        io_delta      TYPE REF TO /z2ui5/if_ui5_ajs
        iv_row_path   TYPE string
        iv_row        TYPE i
        iv_table      TYPE string
        iv_row_parent TYPE i DEFAULT 0.

    "! The 1-based row index a delta key names, 0 for a key that names no
    "! row: the key is client-supplied, so a garbled (non-numeric) one must
    "! skip that row rather than dump the request, and a negative one
    "! converts fine but READ TABLE INDEX -1 is an uncatchable runtime
    "! error - the same skip
    METHODS delta_row_index
      IMPORTING
        iv_key        TYPE string
      RETURNING
        VALUE(result) TYPE i.

    "! iv_type_kind is the component's type kind, resolved by the caller
    "! once per column (ty_t_col_kind), not per cell
    METHODS delta_apply_scalar
      IMPORTING
        io_delta     TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path      TYPE string
        ir_comp      TYPE REF TO data
        iv_type_kind TYPE string
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! A date (8) or a time (6) as it is about to be assigned - after the
    "! ISO unpack - must be exactly that many digits, or it is refused like
    "! any other conversion failure. The c->d and c->t assignments do not
    "! check: they copy the first characters of whatever text arrives, so a
    "! DatePicker without valueFormat (`Jan 15, 2024`, `15.01.2024`) stored
    "! `Jan 15, ` / `15.01.20` without a trace, and the next serialization
    "! shipped that back. The whole-object path (ajson's to_abap) refuses
    "! such a value already
    METHODS delta_check_digits
      IMPORTING
        iv_value  TYPE string
        iv_length TYPE i
        iv_kind   TYPE string.

    METHODS check_calendar_date
      IMPORTING
        iv_digits TYPE string.

    "! the column's kinds, resolved once per column into the caller's
    "! memory (ty_t_col_kind) and answered from it after that
    METHODS delta_col_kind
      IMPORTING
        is_cell     TYPE /z2ui5/if_client=>ty_s_model_skip
        ir_comp     TYPE REF TO data
      EXPORTING
        er_col_kind TYPE REF TO ty_s_col_kind
      CHANGING
        ct_col_kind TYPE ty_t_col_kind.

    "! true when a cell of this column kind takes no value of this node
    "! type at all - decided before anything is assigned, because the
    "! assignment would not raise, it would dump (see delta_apply_field)
    METHODS delta_check_refused
      IMPORTING
        iv_type_kind  TYPE string
        iv_node_type  TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! one refused cell into mt_skipped, with the raw value when the node
    "! carries one
    METHODS delta_trace_skipped
      IMPORTING
        io_delta TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path  TYPE string
        is_cell  TYPE /z2ui5/if_client=>ty_s_model_skip.

    "! A SCALAR whole value of the request model into the bound attribute -
    "! one keyed read on the request tree, no tree of its own
    "! (main_json_to_attri). The conversions are the row delta's
    "! (delta_apply_scalar), and a target the node cannot fill at all is
    "! refused with an exception the way to_abap( ) refused it, so the
    "! caller traces it and the old value stands
    METHODS scalar_apply
      IMPORTING
        io_model     TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path      TYPE string
        iv_node_type TYPE string
        ir_ref       TYPE REF TO data
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! One carried whole value into its attribute (main_json_to_attri): an
    "! OBJECT or ARRAY through a tree of its own and to_abap( ), a SCALAR
    "! through one keyed read (scalar_apply). Answers the exception a
    "! refused value raised - the old value is put back here, the trace is
    "! the caller's - and nothing for a value that was written or an
    "! attribute that cannot be reached (a draft that outlived its class)
    METHODS whole_value_apply
      IMPORTING
        io_model      TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path       TYPE string
        ir_attri      TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
      RETURNING
        VALUE(result) TYPE REF TO cx_root.

    "! the attribute a refused whole value belongs to, into mt_skipped -
    "! with the raw value when its node carries one
    METHODS whole_value_trace
      IMPORTING
        io_model TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path  TYPE string
        iv_name  TYPE string.
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_srv_model_in IMPLEMENTATION.

  METHOD constructor.

    mo_model = model.
    mt_attri = model->mt_attri.

  ENDMETHOD.

  METHOD main_json_to_attri.

    DATA temp1 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp1.
      DATA lv_node TYPE string.
          DATA lx_refused TYPE REF TO cx_root.
    LOOP AT mt_attri->* REFERENCE INTO lr_attri
         WHERE bind = abap_true.                        "#EC CI_SORTSEQ

      " _bind( json = abap_true ) is outbound only: the attribute holds
      " configuration the client renders but never edits, and reading the
      " node back would mean writing an object into a string field. Skip it
      " rather than mangle it - the ABAP side stays the single author
      IF lr_attri->check_json = abap_true.
        CONTINUE.
      ENDIF.

      " the frontend sends only the DELTA, so most bound attributes have
      " no node in the request model at all. Every read below is a keyed
      " lookup on the request tree: the row delta is applied in place, a
      " scalar is one read, and only an object or array value takes a
      " tree of its own (whole_value_apply) - slice( ) walks and copies
      " the whole node tree per call (a CP compare on every node), so it
      " runs for exactly those. The same reasoning as the /value unwrap in
      " z2ui5_cl_ui5_handler=>request_parse_body
      lv_node = iv_prefix && lr_attri->name_client.
      IF model->exists( lv_node ) = abap_false.
        CONTINUE.
      ENDIF.

      " a READ-ONLY attribute is write-protected from here - a write is a
      " runtime error no CATCH stops. Traced like a refused value: the app
      " keeps its value and learns the edit did not arrive
      IF mo_model->check_attri_read_only( lr_attri->name ) = abap_true.
        whole_value_trace( io_model = model
                           iv_path  = lv_node
                           iv_name  = lr_attri->name ).
        CONTINUE.
      ENDIF.

      TRY.
          IF model->exists( |{ lv_node }/__delta| ) = abap_true.
            delta_apply_to_table( io_val_front = model
                                  iv_path      = lv_node
                                  iv_name      = lr_attri->name ).
            CONTINUE.
          ENDIF.
          lx_refused = whole_value_apply( io_model = model
                                                iv_path  = lv_node
                                                ir_attri = lr_attri ).
          IF lx_refused IS BOUND.
            whole_value_trace( io_model = model
                               iv_path  = lv_node
                               iv_name  = lr_attri->name ).
          ENDIF.
        CATCH cx_root.
          " a delta the request tree refused to hand over as a whole - the
          " attribute is traced like a refused whole value, see there
          whole_value_trace( io_model = model
                             iv_path  = lv_node
                             iv_name  = lr_attri->name ).
      ENDTRY.
    ENDLOOP.

  ENDMETHOD.

  METHOD delta_apply_keyed.

    FIELD-SYMBOLS <keyed> TYPE ANY TABLE.
    FIELD-SYMBOLS <new>   TYPE ANY TABLE.
    FIELD-SYMBOLS <std>   TYPE STANDARD TABLE.
    FIELD-SYMBOLS <back>  TYPE ANY TABLE.
    FIELD-SYMBOLS <line>  TYPE any.
    DATA lr_line  TYPE REF TO data.
    DATA lr_std   TYPE REF TO data.
    DATA lr_new   TYPE REF TO data.
    DATA lr_back  TYPE REF TO data.
    DATA lr_check TYPE REF TO data.

    " a __delta on what is no table at all (a malformed request, a cell
    " of another kind) - traced like a row no table can take
    FIELD-SYMBOLS <any> TYPE data.
    DATA lv_skipped_before TYPE i.
    FIELD-SYMBOLS <check> TYPE data.
      DATA temp2 TYPE REF TO cl_abap_tabledescr.
      DATA lo_tab LIKE temp2.
    ASSIGN ir_tab->* TO <any>.
    IF <any> IS NOT ASSIGNED
        OR /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <any> )
           <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
      delta_skip_nodes( io_delta      = io_delta
                        iv_base       = iv_base
                        iv_table      = iv_table
                        iv_row_parent = iv_row_parent ).
      RETURN.
    ENDIF.
    ASSIGN ir_tab->* TO <keyed>.
    CREATE DATA lr_line LIKE LINE OF <keyed>.
    ASSIGN lr_line->* TO <line>.
    CREATE DATA lr_std LIKE STANDARD TABLE OF <line>.
    ASSIGN lr_std->* TO <std>.
    CREATE DATA lr_new LIKE <keyed>.
    ASSIGN lr_new->* TO <new>.
    " LOOP order - the order the array was written in, row for row
    <std> = <keyed>.

    " what the trace held before this delta: on a duplicate key below the
    " whole delta is traced again, and a cell delta_apply_nodes already
    " refused (a PRICE `abc` next to the duplicate KEY) stood in it twice
    lv_skipped_before = lines( mo_model->mt_skipped ).

    delta_apply_nodes( EXPORTING io_delta      = io_delta
                                 iv_base       = iv_base
                                 iv_table      = iv_table
                                 iv_row_parent = iv_row_parent
                       CHANGING  ct_tab        = <std> ).

    " row by row into a fresh table of the same kind: a table assignment
    " that makes a unique key a duplicate is a runtime error no CATCH stops
    " (ITAB_DUPLICATE_KEY) - a single-row INSERT answers sy-subrc 4. An
    " edited key that another row already has: the table stays as it was,
    " and the edit is traced like any other refused cell
    IF delta_keyed_rebuild( it_std = <std>
                            ir_new = lr_new ) = abap_false.
      IF lines( mo_model->mt_skipped ) > lv_skipped_before.
        DELETE mo_model->mt_skipped FROM lv_skipped_before + 1.
      ENDIF.
      delta_skip_nodes( io_delta      = io_delta
                        iv_base       = iv_base
                        iv_table      = iv_table
                        iv_row_parent = iv_row_parent ).
      RETURN.
    ENDIF.

    " the client holds the rows in the order of <std> and addresses the
    " next delta by that position. The rebuilt table may disagree:
    " - rows that share a NON-UNIQUE sorted key: an INSERT INTO TABLE puts
    "   a row BEFORE the rows that already have its key, so the forward
    "   rebuild turned every such group round - on every delta, whether or
    "   not it touched a key. Rebuilt last row first, the group keeps its
    "   order (a hashed table, whose order is the insert order, never gets
    "   here: forward is already right for it)
    " - an edit that changed a sort key: the row moved, by design of the
    "   table. Nothing can keep the position, so the client is told - the
    "   model goes out with this response, in the new order. Without it the
    "   next edit of "row 1" landed in whatever row is first now
    CREATE DATA lr_check LIKE <std>.
    ASSIGN lr_check->* TO <check>.
    <check> = <new>.
    IF <check> <> <std>.
      " Unique sort keys fix the order regardless of insertion direction.
      temp2 ?= /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( ir_tab ).
      lo_tab = temp2.
      IF lo_tab->has_unique_key = abap_false.
        CREATE DATA lr_back LIKE <keyed>.
        ASSIGN lr_back->* TO <back>.
        IF delta_keyed_rebuild( it_std      = <std>
                                ir_new      = lr_back
                                iv_backward = abap_true ) = abap_true.
          <new>   = <back>.
          <check> = <new>.
        ENDIF.
      ENDIF.
      IF <check> <> <std>.
        mo_model->mv_client_stale = abap_true.
      ENDIF.
    ENDIF.
    <keyed> = <new>.

  ENDMETHOD.

  METHOD delta_keyed_rebuild.

    FIELD-SYMBOLS <new>  TYPE ANY TABLE.
    FIELD-SYMBOLS <line> TYPE any.
    DATA lv_index TYPE i.
    ASSIGN ir_new->* TO <new>.

    IF iv_backward = abap_false.
      LOOP AT it_std ASSIGNING <line>.
        INSERT <line> INTO TABLE <new>.
        IF sy-subrc <> 0.
          RETURN.
        ENDIF.
      ENDLOOP.
      result = abap_true.
      RETURN.
    ENDIF.

    lv_index = lines( it_std ).
    WHILE lv_index > 0.
      READ TABLE it_std INDEX lv_index ASSIGNING <line>.
      INSERT <line> INTO TABLE <new>.
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
      lv_index = lv_index - 1.
    ENDWHILE.
    result = abap_true.

  ENDMETHOD.

  METHOD delta_apply_to_table.
        DATA lr_ref_d TYPE REF TO data.
    DATA lv_delta TYPE string.
    FIELD-SYMBOLS <delta_tab> TYPE STANDARD TABLE.

    TRY.
        lr_ref_d = mo_model->attri_get_val_ref( iv_name ).
      CATCH cx_root.
        RETURN.
    ENDTRY.

    " a SORTED or HASHED table: the frontend has no notion of the table
    " kind and ships the same 0-based row delta, but a row edit through an
    " index is not a write this shape allows (a key write on a sorted
    " table is a runtime error, a hashed table has no index at all). The
    " delta goes into a standard copy instead and the copy back into the
    " table (delta_apply_keyed) - until 2026-11 every cell was refused and
    " traced, and the edits of a bound sorted table never arrived.
    " Decided by RTTI, not by the ASSIGN below: on a system an ASSIGN of a
    " sorted table to a TYPE STANDARD TABLE field symbol is the runtime
    " error ASSIGN_TYPE_CONFLICT, not sy-subrc 4 - the transpiler answers
    " with the subrc, so the suite alone does not catch it (found on a
    " user's system)
    " no slice( ) of the __delta node: slicing walks and copies every node
    " of the tree it is called on (a CP compare per node), and the rows are
    " reachable by path just as well - members( ) and the typed get_* calls
    " are keyed reads on the sorted node table
    lv_delta = |{ iv_path }/__delta|.

    IF /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( lr_ref_d ) = abap_false.
      delta_apply_keyed( io_delta = io_val_front
                         iv_base  = lv_delta
                         iv_table = iv_name
                         ir_tab   = lr_ref_d ).
      RETURN.
    ENDIF.

    " IS ASSIGNED, not sy-subrc, like every other ASSIGN of this class: a
    " successful one does not reset sy-subrc on every release (#1937), and
    " a stale 0 here would hand an UNASSIGNED symbol to delta_apply_nodes -
    " a GETWA_NOT_ASSIGNED dump instead of the trace below. The symbol is
    " declared in this method and assigned once, so no UNASSIGN is needed
    ASSIGN lr_ref_d->* TO <delta_tab>.
    IF <delta_tab> IS NOT ASSIGNED.
      " unreachable after the RTTI decision above on a system; the transpiler
      " answers a type conflict with the subrc. Either way the rows are
      " traced like a __delta on what is no table - a bare RETURN dropped the whole
      " delta with nothing in t_model_skipped
      delta_skip_nodes( io_delta = io_val_front
                        iv_base  = lv_delta
                        iv_table = iv_name ).
      RETURN.
    ENDIF.

    delta_apply_nodes( EXPORTING io_delta = io_val_front
                                 iv_base  = lv_delta
                                 iv_table = iv_name
                       CHANGING  ct_tab   = <delta_tab> ).

  ENDMETHOD.

  METHOD delta_apply_nodes.

    FIELD-SYMBOLS <work_row> TYPE any.
    DATA lr_work_row TYPE REF TO data.
    DATA lo_row_type  TYPE REF TO object.
    DATA lo_prev_type TYPE REF TO object.
    DATA lr_target   TYPE REF TO data.
    DATA lt_col_kind TYPE ty_t_col_kind.
    DATA lv_line_kind TYPE string.
    DATA lv_ref_rows TYPE abap_bool.
    DATA temp1 TYPE xsdboolean.
    DATA lt_idx TYPE string_table.
    DATA lv_idx_str LIKE LINE OF lt_idx.
      DATA lv_tabix TYPE i.
      FIELD-SYMBOLS <delta_row> TYPE any.
      DATA lv_row_path TYPE string.
        DATA temp3 TYPE REF TO data.
      DATA temp4 TYPE REF TO data.

    " ONE work row per table for the old values delta_apply_field keeps
    " aside - a select-all toggle over a thousand rows would otherwise
    " allocate a data object per cell for that copy
    CREATE DATA lr_work_row LIKE LINE OF ct_tab.
    ASSIGN lr_work_row->* TO <work_row>.
    " a table of REFERENCES to rows (STANDARD TABLE OF REF TO struc): ajson
    " writes the row each one points to, so that is what the client shows
    " and edits - the cells go into the target (delta_row_target)
    " The kind of the line, asked once: every row of the table has it, so
    " delta_row_target asks again only for the row a reference points to
    lv_line_kind = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <work_row> ).
    temp1 = boolc( lv_line_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref ).
    lv_ref_rows = temp1.

    lt_idx = io_delta->members( iv_base ).
    LOOP AT lt_idx INTO lv_idx_str.
      lv_tabix = delta_row_index( lv_idx_str ).
      IF lv_tabix = 0.
        CONTINUE.
      ENDIF.
      " no slice( ) per row: slicing walks and copies the WHOLE delta tree
      " for every changed row (O(rows^2) on a mass edit such as a
      " select-all toggle). members( ) and the typed get_* calls below are
      " keyed reads on the sorted node table, so the row is addressed by
      " its full path instead
      lv_row_path = |{ iv_base }/{ lv_idx_str }|.
      UNASSIGN <delta_row>.
      CLEAR lr_target.
      READ TABLE ct_tab INDEX lv_tabix ASSIGNING <delta_row>.
      IF <delta_row> IS ASSIGNED.
GET REFERENCE OF <delta_row> INTO temp3.
lr_target = delta_row_target( ir_row       = temp3
                                      iv_line_kind = lv_line_kind ).
      ENDIF.
      IF lr_target IS NOT BOUND.
        " an index past the table's end - the client edited a row the
        " backend no longer has (the app shrank the table without the model
        " going out again) - or a row no cell can go into (an unbound row
        " reference, a line that is no structure). Traced like a row of a
        " refused table: a bare CONTINUE would drop the edit with nothing in
        " t_model_skipped, while the browser goes on showing what the user
        " typed
        delta_skip_row( io_delta      = io_delta
                        iv_row_path   = lv_row_path
                        iv_row        = lv_tabix
                        iv_table      = iv_table
                        iv_row_parent = iv_row_parent ).
        CONTINUE.
      ENDIF.
      IF lv_ref_rows = abap_true.
        " the target, and a work row of ITS type for the old values. A typed
        " reference points every row at the same type, so both are made
        " once; a generic REF TO data may point the next row elsewhere, and
        " then the column kinds remembered in lt_col_kind no longer hold
        " (a standard table there is a sorted one here: ASSIGN_TYPE_CONFLICT)
        ASSIGN lr_target->* TO <delta_row>.
        lo_row_type = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data( <delta_row> ).
        IF lo_row_type <> lo_prev_type.
          CLEAR lt_col_kind.
          CREATE DATA lr_work_row LIKE <delta_row>.
          lo_prev_type = lo_row_type.
        ENDIF.
      ENDIF.
GET REFERENCE OF <delta_row> INTO temp4.
delta_apply_row( EXPORTING io_delta      = io_delta
                                 iv_row_path   = lv_row_path
                                 iv_table      = iv_table
                                 iv_row        = lv_tabix
                                 iv_row_parent = iv_row_parent
                                 ir_row        = temp4
                                 ir_work_row   = lr_work_row
                       CHANGING  ct_col_kind   = lt_col_kind ).
    ENDLOOP.

  ENDMETHOD.

  METHOD delta_apply_row.

    FIELD-SYMBOLS <row>    TYPE any.
    FIELD-SYMBOLS <work>   TYPE any.
    FIELD-SYMBOLS <before> TYPE any.
    DATA lt_fld TYPE string_table.
    DATA lv_fld LIKE LINE OF lt_fld.
      FIELD-SYMBOLS <comp> TYPE any.
      DATA lv_cell_path TYPE string.
        DATA lv_ns_taken TYPE abap_bool.
      DATA temp5 TYPE REF TO data.
DATA temp1 TYPE REF TO data.
DATA temp2 TYPE /z2ui5/if_client=>ty_s_model_skip.
    ASSIGN ir_row->* TO <row>.
    ASSIGN ir_work_row->* TO <work>.

    lt_fld = io_delta->members( iv_row_path ).
    LOOP AT lt_fld INTO lv_fld.
      " a component is addressed by NAME, and by nothing else a text can
      " carry (check_member_name) - skipped like an unknown name
      IF check_member_name( lv_fld ) = abap_false.
        CONTINUE.
      ENDIF.
      " a namespace of the row's columns (`CWM` for `/CWM/XCWMAT`) - the
      " level the model writes them below (json_ns_text), and the one
      " a relative binding `{CWM/XCWMAT}` edits. Asked first: a column
      " named `CWM` next to them is not in the model (it gave way to the
      " namespace object), so the object is never its value
      " ... and asked only of a member that IS an object: nearly every
      " cell is a scalar, and this loop runs once per changed cell of a
      " mass edit - the path is built once for both roads
      lv_cell_path = |{ iv_row_path }/{ lv_fld }|.
      IF io_delta->get_node_type( lv_cell_path ) = /z2ui5/if_ui5_ajs_types=>node_type-object.
        delta_apply_ns( EXPORTING io_delta      = io_delta
                                  iv_path       = lv_cell_path
                                  iv_fld        = lv_fld
                                  iv_table      = iv_table
                                  iv_row        = iv_row
                                  iv_row_parent = iv_row_parent
                                  ir_row        = ir_row
                                  ir_work_row   = ir_work_row
                        IMPORTING ev_taken      = lv_ns_taken
                        CHANGING  ct_col_kind   = ct_col_kind ).
        IF lv_ns_taken = abap_true.
          CONTINUE.
        ENDIF.
      ENDIF.
      " a member that names no column is passed over: no edit of a bound
      " value writes one, so it is nothing the user typed
      ASSIGN COMPONENT lv_fld OF STRUCTURE <row> TO <comp>.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      ASSIGN COMPONENT lv_fld OF STRUCTURE <work> TO <before>.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
GET REFERENCE OF <before> INTO temp5.
GET REFERENCE OF <comp> INTO temp1.
CLEAR temp2.
temp2-name = iv_table.
temp2-row = iv_row.
temp2-field = lv_fld.
temp2-row_parent = iv_row_parent.
delta_apply_field( EXPORTING io_delta    = io_delta
                                   iv_path     = lv_cell_path
                                   is_cell     = temp2
                                   ir_comp     = temp1
                                   ir_before   = temp5
                         CHANGING  ct_col_kind = ct_col_kind ).
    ENDLOOP.

  ENDMETHOD.

  METHOD check_member_name.

    " digits only: a position. The rest: the selectors and the offset a
    " dynamic component name may carry - no column has one in its name
    DATA temp2 TYPE xsdboolean.
    temp2 = boolc( iv_name IS NOT INITIAL
AND iv_name CN `0123456789`
AND iv_name NA `-+(>` ).
    result = temp2.

  ENDMETHOD.

  METHOD delta_row_target.

    FIELD-SYMBOLS <row>    TYPE any.
    FIELD-SYMBOLS <target> TYPE any.
    DATA lr_target TYPE REF TO data.
    DATA lv_kind LIKE iv_line_kind.

    result = ir_row.
    lv_kind = iv_line_kind.
    IF iv_line_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
      ASSIGN ir_row->* TO <row>.
      lr_target = <row>.
      IF lr_target IS NOT BOUND.
        CLEAR result.
        RETURN.
      ENDIF.
      result = lr_target.
      ASSIGN result->* TO <target>.
      lv_kind = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <target> ).
    ENDIF.
    IF lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
        AND lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
      CLEAR result.
    ENDIF.

  ENDMETHOD.

  METHOD delta_apply_ns.

    FIELD-SYMBOLS <row>    TYPE any.
    FIELD-SYMBOLS <work>   TYPE any.
    FIELD-SYMBOLS <comp>   TYPE any.
    FIELD-SYMBOLS <before> TYPE any.
    DATA lt_sub TYPE string_table.
    DATA lv_sub LIKE LINE OF lt_sub.
      DATA lv_name TYPE string.
      DATA temp6 TYPE REF TO data.
DATA temp2 TYPE REF TO data.
DATA temp3 TYPE /z2ui5/if_client=>ty_s_model_skip.

    ev_taken = abap_false.
    ASSIGN ir_row->* TO <row>.
    ASSIGN ir_work_row->* TO <work>.

    " the member is a namespace when at least one of its members names a
    " component `/<member>/<name>` - only then is the object taken here
    lt_sub = io_delta->members( iv_path ).
    LOOP AT lt_sub INTO lv_sub.
      IF check_member_name( lv_sub ) = abap_false.
        CONTINUE.
      ENDIF.
      lv_name = |/{ iv_fld }/{ lv_sub }|.
      ASSIGN COMPONENT lv_name OF STRUCTURE <row> TO <comp>.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      ASSIGN COMPONENT lv_name OF STRUCTURE <work> TO <before>.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      ev_taken = abap_true.
      " the cell under the component's own name - in t_model_skipped too
GET REFERENCE OF <before> INTO temp6.
GET REFERENCE OF <comp> INTO temp2.
CLEAR temp3.
temp3-name = iv_table.
temp3-row = iv_row.
temp3-field = lv_name.
temp3-row_parent = iv_row_parent.
delta_apply_field( EXPORTING io_delta    = io_delta
                                   iv_path     = |{ iv_path }/{ lv_sub }|
                                   is_cell     = temp3
                                   ir_comp     = temp2
                                   ir_before   = temp6
                         CHANGING  ct_col_kind = ct_col_kind ).
    ENDLOOP.

  ENDMETHOD.

  METHOD delta_skip_nodes.

    DATA lt_idx TYPE string_table.
    DATA lv_idx_str LIKE LINE OF lt_idx.
      DATA lv_tabix TYPE i.
    lt_idx = io_delta->members( iv_base ).
    LOOP AT lt_idx INTO lv_idx_str.
      lv_tabix = delta_row_index( lv_idx_str ).
      IF lv_tabix = 0.
        CONTINUE.
      ENDIF.
      delta_skip_row( io_delta      = io_delta
                      iv_row_path   = |{ iv_base }/{ lv_idx_str }|
                      iv_row        = lv_tabix
                      iv_table      = iv_table
                      iv_row_parent = iv_row_parent ).
    ENDLOOP.

  ENDMETHOD.

  METHOD delta_skip_row.

    DATA lt_fld TYPE string_table.
    DATA lv_fld LIKE LINE OF lt_fld.
      DATA temp7 TYPE /z2ui5/if_client=>ty_s_model_skip.
    lt_fld = io_delta->members( iv_row_path ).
    LOOP AT lt_fld INTO lv_fld.
      CLEAR temp7.
      temp7-name = iv_table.
      temp7-row = iv_row.
      temp7-field = lv_fld.
      temp7-row_parent = iv_row_parent.
      delta_trace_skipped( io_delta = io_delta
                           iv_path  = |{ iv_row_path }/{ lv_fld }|
                           is_cell  = temp7 ).
    ENDLOOP.

  ENDMETHOD.

  METHOD delta_row_index.

    " digits only, and at least one: CONV i( `1.5` ) rounds to 2, `+1`
    " and `1e3` convert too, so a key the client never wrote that way
    " would have landed the cells in a row it never named. An empty key
    " is no row either - CONV i( `` ) is 0, which would be row 1.
    " Surrounding blanks are not a spelling, ` 1 ` names row index 1 like
    " every other ABAP numeric text (delta_malformed_survives pins it)
    DATA lv_key TYPE string.
        DATA temp8 TYPE i.
    lv_key = condense( iv_key ).
    IF lv_key IS INITIAL OR lv_key CN `0123456789`.
      RETURN.
    ENDIF.
    TRY.
        temp8 = iv_key.
        result = temp8 + 1.
      CATCH cx_root.
        " more digits than an integer holds
        result = 0.
    ENDTRY.
    IF result < 1.
      result = 0.
    ENDIF.

  ENDMETHOD.

  METHOD delta_apply_scalar.

    FIELD-SYMBOLS <comp> TYPE any.
    DATA lv_value TYPE string.
          DATA lv_ts TYPE timestampl.
    ASSIGN ir_comp->* TO <comp>.

    " numbers intentionally go through get_string: the raw JSON text
    " converts losslessly into any numeric target type, while get_number
    " would round through a binary float first
    lv_value = io_delta->get_string( iv_path ).

    " Outbound, ajson writes a d as `2024-01-15`, a t as `12:30:00` and a
    " timestamp as `2024-01-15T12:30:00Z` (its own format_date/_time/
    " _timestamp), and the whole-attribute path (to_abap) parses those
    " forms back. A delta cell assigned the raw text instead: the c->d
    " conversion copies the first eight characters WITHOUT validation, so
    " `2024-01-15` silently became `2024-01-` - no exception, no
    " t_model_skipped entry, and the next serialization shipped garbage.
    " Only the ISO spelling is unpacked here; any other text (a plain
    " `20240115`) keeps the direct assignment, so a cell that never went
    " through ajson's formatting stays as it was. An EMPTY value - a cleared
    " DatePicker / TimePicker - is the initial date or time: assigned as
    " text it became eight (six) blanks, which is not IS INITIAL for the
    " app and which ajson then shipped back as `    -  -  `.
    CASE iv_type_kind.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_date
          OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_time.
        lv_value = date_time_digits( iv_value     = lv_value
                                     iv_type_kind = iv_type_kind ).
        IF lv_value IS INITIAL.
          CLEAR <comp>.
          RETURN.
        ENDIF.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_num.
        " blanks are how such a field ships when it is unfilled, in a cell
        " as in a structure (json_to_abap_text)
        IF lv_value CO ` `.
          CLEAR <comp>.
          RETURN.
        ENDIF.
        <comp> = lv_value.
        delta_check_numc( iv_value = lv_value
                          iv_comp  = <comp> ).
        RETURN.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_packed.
        " a TIMESTAMP/TIMESTAMPL is a packed number on the ABAP side and an
        " ISO instant on the wire; the `T` at offset 10 is what tells it
        " from a price. get_timestampl parses the spellings Z and +hh:mm.
        " A short TIMESTAMP carries no fraction, and the p-to-p assignment
        " ROUNDS it away - 12:30:59.6 became second 60, a value no timestamp
        " has; truncated instead, as the instant's second it is. What it
        " cannot read (a negative offset, -05:00,
        " which a western-hemisphere browser writes) it answers as an
        " initial value WITHOUT raising - assigned unchecked, that zeroed
        " the target with no trace. A non-empty instant that parses to
        " nothing is a refusal like any other conversion failure: the old
        " value stands and t_model_skipped says so
        IF strlen( lv_value ) >= 19 AND lv_value+10(1) = `T`.
          " the INITIAL timestamp, as ajson writes it - 0000-00-00T00:00:00Z.
          " It comes back with every edit of a sibling field (an edit below
          " an attribute sends the attribute whole), and read as an instant
          " it is nothing: refused, an untouched empty timestamp put a
          " refusal into t_model_skipped on every roundtrip
          IF lv_value(10) = `0000-00-00`.
            CLEAR <comp>.
            RETURN.
          ENDIF.
          check_instant( lv_value ).
          lv_ts = io_delta->get_timestampl( iv_path ).
          IF lv_ts IS INITIAL.
            RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
              EXPORTING
                val = |MODEL_VALUE_REFUSED - '{ lv_value }' is no timestamp the model can read (only Z and +hh:mm offsets)|.
          ENDIF.
          lv_ts = instant_fraction( iv_value = lv_value
                                    iv_stamp = lv_ts ).
          <comp> = lv_ts.
          " rounded up: the target has no decimals - take the whole second
          IF <comp> > lv_ts.
            <comp> = trunc( lv_ts ).
          ENDIF.
          RETURN.
        ENDIF.
        " a number with an exponent is read through a decimal float - an
        " overflow raises here and is the cell's refusal like any other
        IF packed_exponent_apply( io_json = io_delta
                                  iv_path = iv_path
                                  ir_comp = ir_comp ) = abap_true.
          RETURN.
        ENDIF.

    ENDCASE.

    <comp> = lv_value.
    IF iv_type_kind = c_type_kind_char.
      delta_check_fits( iv_value = lv_value
                        iv_comp  = <comp> ).
    ENDIF.

  ENDMETHOD.

  METHOD delta_check_fits.

    " what the field holds, read back: shorter than what arrived when the
    " assignment cut it. Trailing blanks are no characters of a
    " fixed-length text, so losing them is no loss
    DATA lv_held TYPE string.
    DATA lv_len TYPE i.
    DATA lv_rest TYPE string.
    lv_held = iv_comp.
    lv_len = strlen( lv_held ).
    IF strlen( iv_value ) <= lv_len.
      RETURN.
    ENDIF.
    lv_rest = substring( val = iv_value
                               off = lv_len ).
    IF lv_rest CO ` `.
      RETURN.
    ENDIF.
    RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
      EXPORTING
        val = |MODEL_VALUE_REFUSED - '{ iv_value }' has more characters than this field holds|.

  ENDMETHOD.

  METHOD check_instant.

    IF strlen( iv_value ) < 19 OR iv_value+10(1) <> `T` OR iv_value(10) = `0000-00-00`.
      RETURN.
    ENDIF.
    date_time_digits( iv_value     = substring( val = iv_value
                                                len = 10 )
                      iv_type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_date ).
    date_time_digits( iv_value     = substring( val = iv_value
                                                off = 11
                                                len = 8 )
                      iv_type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_time ).
    result = abap_true.

  ENDMETHOD.

  METHOD instant_fraction.
    DATA lv_rest TYPE string.
    DATA lv_fraction TYPE timestampl.

    result = iv_stamp.
    lv_rest = substring( val = iv_value
                               off = 19 ).
    IF lv_rest IS INITIAL OR lv_rest(1) <> `.`.
      RETURN.
    ENDIF.
    " the point and seven digits - what stands behind them the type has no
    " place for. A shorter fraction may still carry its Z
    lv_rest = substring_before( val = |{ lv_rest }Z|
                                sub = `Z` ).
    IF strlen( lv_rest ) > 8.
      lv_rest = lv_rest(8).
    ENDIF.
    lv_fraction = |0{ lv_rest }|.
    result = trunc( iv_stamp ) + lv_fraction.

  ENDMETHOD.

  METHOD date_time_digits.

    " Only an empty field or its blank wire representation clears a
    " value. A stray separator is an invalid edit, not a request to clear.
    IF iv_value IS INITIAL OR iv_value CO ` `
        OR ( iv_type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_date AND iv_value = `    -  -  ` )
        OR ( iv_type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_time AND iv_value = `  :  :  ` ).
      RETURN.
    ENDIF.
    result = iv_value.
    IF iv_type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_date.
      " Match ajson's end-of-value or T boundary before slicing. Otherwise
      " the slice silently accepts any suffix after a valid ISO prefix.
      IF strlen( result ) >= 10 AND result+4(1) = `-` AND result+7(1) = `-`
          AND ( strlen( result ) = 10 OR result+10(1) = `T` ).
        result = result(4) && result+5(2) && result+8(2).
      ENDIF.
      delta_check_digits( iv_value  = result
                          iv_length = 8
                          iv_kind   = `date` ).
      check_calendar_date( result ).
      RETURN.
    ENDIF.
    IF strlen( result ) >= 8 AND result+2(1) = `:` AND result+5(1) = `:`
        AND ( strlen( result ) = 8 OR result+8(1) = `T` ).
      result = result(2) && result+3(2) && result+6(2).
    ENDIF.
    delta_check_digits( iv_value  = result
                        iv_length = 6
                        iv_kind   = `time` ).
    IF result(2) > `23` OR result+2(2) > `59` OR result+4(2) > `59`.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING val = |MODEL_VALUE_REFUSED - '{ iv_value }' is no valid time|.
    ENDIF.

  ENDMETHOD.

  METHOD check_date_time_held.

    FIELD-SYMBOLS <comp> TYPE any.
    DATA lv_held TYPE string.
    DATA lv_wire TYPE string.
    DATA temp3 TYPE xsdboolean.
    ASSIGN ir_comp->* TO <comp>.
    lv_held = <comp>.
    IF lv_held CN `0123456789`.
      RETURN.
    ENDIF.
    IF iv_type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_date.
      IF strlen( lv_held ) = 8.
        lv_wire = |{ lv_held(4) }-{ lv_held+4(2) }-{ lv_held+6(2) }|.
      ENDIF.
    ELSEIF strlen( lv_held ) = 6.
      lv_wire = |{ lv_held(2) }:{ lv_held+2(2) }:{ lv_held+4(2) }|.
    ENDIF.
    temp3 = boolc( lv_wire IS NOT INITIAL AND iv_value = lv_wire ).
    result = temp3.

  ENDMETHOD.

  METHOD check_calendar_date.
    DATA temp9 TYPE i.
    DATA lv_year LIKE temp9.
    DATA temp10 TYPE i.
    DATA lv_month LIKE temp10.
    DATA temp11 TYPE i.
    DATA lv_day LIKE temp11.
    DATA lv_last TYPE i.

    " DATS initial is a valid wire value. Check the eight digits before
    " assignment: assigning to D does not validate the calendar on SAP.
    IF iv_digits = `00000000`.
      RETURN.
    ENDIF.
    temp9 = iv_digits(4).
    lv_year = temp9.
    temp10 = iv_digits+4(2).
    lv_month = temp10.
    temp11 = iv_digits+6(2).
    lv_day = temp11.
    CASE lv_month.
      WHEN 2.
        lv_last = 28.
        IF lv_year MOD 400 = 0 OR ( lv_year MOD 4 = 0 AND lv_year MOD 100 <> 0 ).
          lv_last = 29.
        ENDIF.
      WHEN 4 OR 6 OR 9 OR 11.
        lv_last = 30.
      WHEN OTHERS.
        lv_last = 31.
    ENDCASE.
    IF lv_year = 0 OR lv_month < 1 OR lv_month > 12 OR lv_day < 1 OR lv_day > lv_last.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING val = |MODEL_VALUE_REFUSED - '{ iv_digits }' is no valid calendar date|.
    ENDIF.

  ENDMETHOD.

  METHOD delta_check_numc.

    " what the field holds, read back - the leading zeros the type pads
    " with and the ones the client sent are no digits of the value
    DATA lv_held TYPE string.
    lv_held = iv_comp.
    IF iv_value CO `0123456789`
        AND shift_left( val = lv_held
                        sub = `0` ) = shift_left( val = iv_value
                                                  sub = `0` ).
      RETURN.
    ENDIF.
    RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
      EXPORTING
        val = |MODEL_VALUE_REFUSED - '{ iv_value }' is no number this numeric text can hold (digits only, as many as it has places)|.

  ENDMETHOD.

  METHOD delta_check_digits.

    IF strlen( iv_value ) = iv_length AND iv_value CO `0123456789`.
      RETURN.
    ENDIF.
    RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
      EXPORTING
        val = |MODEL_VALUE_REFUSED - '{ iv_value }' is no { iv_kind } the model can read ({ iv_length } digits or the ISO form)|.

  ENDMETHOD.

  METHOD delta_apply_field.

    FIELD-SYMBOLS <comp>   TYPE any.
    FIELD-SYMBOLS <before> TYPE any.
    DATA lr_col_kind TYPE REF TO ty_s_col_kind.
    DATA lv_node_type TYPE /z2ui5/if_ui5_ajs_types=>ty_node_type.
            DATA lv_bool TYPE abap_bool.
            DATA lv_sub_delta TYPE string.
              FIELD-SYMBOLS <sub_tab> TYPE STANDARD TABLE.
    ASSIGN ir_comp->* TO <comp>.

    " the column's kind first, asked once per COLUMN (a property of the
    " component's type, the same in every row) and BEFORE anything is
    " assigned: a reference column takes no value from the wire at all, and
    " a table or a structure column takes no scalar. Either would otherwise
    " reach the assignments below, where a string into a REF TO data or an
    " internal table is no class-based exception but a runtime error
    " (OBJECTS_MOVE_NOT_SUPPORTED, a MOVE type conflict) - the CATCH that
    " promises to skip just the cell never runs and the roundtrip dumps.
    " Reachable without a crafted request: ajson ships a REF TO string cell
    " as its plain value, so an Input bound to it sends a string back
    delta_col_kind( EXPORTING is_cell     = is_cell
                              ir_comp     = ir_comp
                    IMPORTING er_col_kind = lr_col_kind
                    CHANGING  ct_col_kind = ct_col_kind ).
    lv_node_type = io_delta->get_node_type( iv_path ).
    IF delta_check_refused( iv_type_kind = lr_col_kind->type_kind
                            iv_node_type = lv_node_type ) = abap_true.
      delta_trace_skipped( io_delta = io_delta
                           iv_path  = iv_path
                           is_cell  = is_cell ).
      RETURN.
    ENDIF.

    " the OLD value, kept aside: on a system a conversion that fails (`abc`
    " into a packed field, `seven` into an integer) clears the target before
    " it raises, and to_abap clears it before it fills - so without a copy
    " "the cell is skipped and the old value stands" holds only in the
    " transpiled suite, where the target survives a failed conversion, and
    " a real system shows the refused cells at zero. The copy below is what
    " the trace entry promises. It lands in the caller's work row (one per
    " table), not in a data object allocated per cell
    ASSIGN ir_before->* TO <before>.
    <before> = <comp>.

    " iv_path addresses the cell in the caller's delta tree directly - the
    " scalar branches below are keyed reads, so no per-row sub-tree has to
    " be sliced off first. Only the two rare whole-value branches still
    " slice, and only the one component they need
    TRY.
        CASE lv_node_type.

          WHEN /z2ui5/if_ui5_ajs_types=>node_type-boolean.
            " via a local: assigning the RETURNING value directly into a
            " numeric <comp> converts at ENDMETHOD (uncatchable CONVT_NO_NUMBER
            " dump) instead of raising CX_SY_CONVERSION_NO_NUMBER into CATCH
            lv_bool = io_delta->get_boolean( iv_path ).
            <comp> = lv_bool.

          WHEN /z2ui5/if_ui5_ajs_types=>node_type-object.
            " either a nested table delta (marked by __delta) or a
            " structure component shipped as a whole value
            lv_sub_delta = |{ iv_path }/__delta|.
            IF io_delta->exists( lv_sub_delta ) = abap_true.
              " the table kind first, the ASSIGN second - see
              " delta_apply_to_table; decided per column in delta_col_kind.
              " A REF TO data column never gets here: its kind is the
              " reference, not a table, and it was refused above
              IF lr_col_kind->standard = abap_true.
                ASSIGN ir_comp->* TO <sub_tab>.
              ENDIF.
              IF <sub_tab> IS ASSIGNED.
                " a nested row cell traces under the path to its own table,
                " parent first - MT_TREE-NODES, not MT_TREE - and carries
                " this row's index as its row_parent, so the skipped entry
                " can name the record the inner table belongs to
                delta_apply_nodes( EXPORTING io_delta      = io_delta
                                             iv_base       = lv_sub_delta
                                             iv_table      = |{ is_cell-name }-{ is_cell-field }|
                                             iv_row_parent = is_cell-row
                                   CHANGING  ct_tab        = <sub_tab> ).
              ELSE.
                " a nested SORTED/HASHED table - through a standard copy,
                " as at the top (delta_apply_keyed)
                delta_apply_keyed( io_delta      = io_delta
                                   iv_base       = lv_sub_delta
                                   iv_table      = |{ is_cell-name }-{ is_cell-field }|
                                   iv_row_parent = is_cell-row
                                   ir_tab        = ir_comp ).
              ENDIF.
            ELSE.
              " a REPLACE, not a merge: to_abap clears <comp> before it
              " fills it, so a component the object leaves out ends up
              " initial. Correct for every request the framework's client
              " writes - an edit below a structure cell is shipped as the
              " WHOLE structure, read from the client's current model
              " (Lib.buildDeltaFromPaths: the first non-numeric segment after
              " the field is the leaf), and a component that model lacks was
              " left out because it is initial (omit_initial), so clearing it
              " changes nothing. Deliberately kept a replace: a top-level
              " structure attribute is written the same way
              " (whole_value_apply), and the two have to agree. A genuinely
              " PARTIAL object - one that lacks a non-initial field - has
              " that field cleared here, exactly as on the attribute level
              json_to_abap( io_json = io_delta->slice( iv_path )
                            ir_ref  = ir_comp ).
            ENDIF.

          WHEN /z2ui5/if_ui5_ajs_types=>node_type-array.
            " a whole sub-table value replaced a nested delta on the client
            json_to_abap( io_json = io_delta->slice( iv_path )
                          ir_ref  = ir_comp ).

          WHEN OTHERS.
            delta_apply_scalar( io_delta     = io_delta
                                iv_path      = iv_path
                                ir_comp      = ir_comp
                                iv_type_kind = lr_col_kind->type_kind ).
        ENDCASE.

      CATCH cx_root.
        " Skip just this cell - see the method comment - but never silently:
        " the value arrived and did not fit, and without this entry the old
        " value stays in the model while the browser goes on showing what the
        " user typed. Recording it is deliberately ALL that happens here;
        " raising would let one bad cell kill a delta full of good ones,
        " which is the whole reason the skip exists
        <comp> = <before>.
        delta_trace_skipped( io_delta = io_delta
                             iv_path  = iv_path
                             is_cell  = is_cell ).
    ENDTRY.

  ENDMETHOD.

  METHOD delta_col_kind.

    FIELD-SYMBOLS <comp> TYPE any.
    DATA temp12 TYPE ty_s_col_kind.
    DATA ls_col_kind LIKE temp12.

    READ TABLE ct_col_kind REFERENCE INTO er_col_kind
         WITH TABLE KEY field = is_cell-field.
    IF sy-subrc = 0.
      RETURN.
    ENDIF.

    ASSIGN ir_comp->* TO <comp>.
    CLEAR temp12.
    temp12-field = is_cell-field.
    temp12-type_kind = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <comp> ).
    ls_col_kind = temp12.
    " the table kind only where there is a table: rtti_check_table_standard on
    " a REF TO data sees the reference itself and answers no - which is
    " what keeps a delta from being followed through such a column
    IF ls_col_kind-type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
      ls_col_kind-standard = /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( ir_comp ).
    ENDIF.
    INSERT ls_col_kind INTO TABLE ct_col_kind REFERENCE INTO er_col_kind.

  ENDMETHOD.

  METHOD delta_check_refused.
    DATA temp4 TYPE xsdboolean.

    " a reference column never takes a value from the wire; a table or a
    " structure takes an object or an array - a nested delta, a whole
    " value - and nothing else. Whatever the wire carries into an
    " elementary column is left to the typed conversion behind the CATCH
    IF iv_type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
       OR iv_type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.
      result = abap_true.
      RETURN.
    ENDIF.
    IF iv_type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table
       AND iv_type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
       AND iv_type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
      RETURN.
    ENDIF.
    temp4 = boolc( iv_node_type <> /z2ui5/if_ui5_ajs_types=>node_type-object
AND iv_node_type <> /z2ui5/if_ui5_ajs_types=>node_type-array ).
    result = temp4.

  ENDMETHOD.

  METHOD delta_trace_skipped.

    " quote the refused raw value in the entry - it is one keyed read
    " away, and it is the half a user message actually needs (`'1,250.00'
    " is not a valid price`). Guarded: this also RUNS INSIDE A CATCH, and a
    " node get_string cannot read (a structured value) must degrade to an
    " empty value, never replace the trace with a dump
    DATA ls_skip LIKE is_cell.
    ls_skip = is_cell.
    TRY.
        ls_skip-value = io_delta->get_string( iv_path ).
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.
    INSERT ls_skip INTO TABLE mo_model->mt_skipped.

  ENDMETHOD.

  METHOD scalar_apply.

    FIELD-SYMBOLS <val> TYPE any.
    DATA lv_type_kind TYPE string.
        DATA lv_bool TYPE abap_bool.
    ASSIGN ir_ref->* TO <val>.

    " a table, a structure or a reference takes no scalar - decided BEFORE
    " anything is assigned, because the assignment would not raise, it
    " would dump (the guard delta_apply_field carries). to_abap( ) refused
    " the shape with an exception, and the refusal stays one: the caller
    " restores the old value and traces the attribute
    lv_type_kind = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> ).
    IF delta_check_refused( iv_type_kind = lv_type_kind
                            iv_node_type = iv_node_type ) = abap_true.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = |MODEL_VALUE_REFUSED - a { iv_node_type } value cannot be written into a target of kind { lv_type_kind }|.
    ENDIF.

    CASE iv_node_type.
      WHEN /z2ui5/if_ui5_ajs_types=>node_type-null.
        " what to_abap( ) left behind for a null: the cleared target
        CLEAR <val>.
      WHEN /z2ui5/if_ui5_ajs_types=>node_type-boolean.
        " via a local: assigning the RETURNING value directly into a numeric
        " target converts at ENDMETHOD (uncatchable CONVT_NO_NUMBER dump)
        lv_bool = io_model->get_boolean( iv_path ).
        <val> = lv_bool.
      WHEN OTHERS.
        delta_apply_scalar( io_delta     = io_model
                            iv_path      = iv_path
                            ir_comp      = ir_ref
                            iv_type_kind = lv_type_kind ).
    ENDCASE.

  ENDMETHOD.

  METHOD whole_value_apply.

    DATA lo_val_front TYPE REF TO /z2ui5/if_ui5_ajs.

    " a whole value that is an OBJECT or an ARRAY takes a tree of its own
    " - to_abap( ) converts an instance. A SCALAR does not: it is one keyed
    " read (scalar_apply). A slice for every carried attribute would make
    " a request carrying a mass delta next to one edited input pay a walk
    " over the whole delta for that input
    DATA lv_node_type TYPE /z2ui5/if_ui5_ajs_types=>ty_node_type.
        DATA lr_ref TYPE REF TO data.
    FIELD-SYMBOLS <val> TYPE data.
    DATA lr_before TYPE REF TO data.
    FIELD-SYMBOLS <before> TYPE any.
    lv_node_type = io_model->get_node_type( iv_path ).
    IF lv_node_type = /z2ui5/if_ui5_ajs_types=>node_type-object
        OR lv_node_type = /z2ui5/if_ui5_ajs_types=>node_type-array.
      lo_val_front = io_model->slice( iv_path ).
      IF lo_val_front IS NOT BOUND.
        RETURN.
      ENDIF.
    ENDIF.

    " an attribute that cannot be reached is passed over quietly: a draft
    " outlives the class it was taken from
    TRY.
        lr_ref = mo_model->attri_get_val_ref( ir_attri->name ).
      CATCH cx_root.
        RETURN.
    ENDTRY.
    ASSIGN lr_ref->* TO <val>.

    " to_abap clears the target before it fills it, and on a system a
    " conversion that fails clears it before it raises - so a refused value
    " would leave the attribute initial, while the trace promises the OLD
    " value stays. Kept aside; only attributes the request carries get
    " this far
    CREATE DATA lr_before LIKE <val>.
    ASSIGN lr_before->* TO <before>.
    <before> = <val>.

    " a CATCH that answers the exception, not a CLEANUP block: the exception
    " does not travel on - it IS the answer, and the caller traces the
    " attribute - so there is no way out for a CLEANUP to run on. The restore
    " below is what scalar_refused_traced pins
    TRY.
        IF lo_val_front IS BOUND.
          json_to_abap( io_json = lo_val_front
                        ir_ref  = lr_ref ).
          " a whole ARRAY into a SORTED table: the rows are where the key
          " puts them, not where the client's array has them, and the
          " client addresses its next cell edit by position - it is told,
          " as after an edit that changed a sort key (delta_apply_keyed)
          IF lv_node_type = /z2ui5/if_ui5_ajs_types=>node_type-array
              AND check_table_sorted( lr_ref ) = abap_true.
            mo_model->mv_client_stale = abap_true.
          ENDIF.
        ELSE.
          scalar_apply( io_model     = io_model
                        iv_path      = iv_path
                        iv_node_type = lv_node_type
                        ir_ref       = lr_ref ).
        ENDIF.
      CATCH cx_root INTO result.
        <val> = <before>.
    ENDTRY.

  ENDMETHOD.

  METHOD json_to_abap.

    FIELD-SYMBOLS <val>  TYPE any.
    FIELD-SYMBOLS <comp> TYPE any.
    FIELD-SYMBOLS <kept> TYPE any.
    DATA lt_keep     TYPE ty_t_keep.
    DATA lt_col_kind TYPE ty_t_col_kind.
    DATA lv_namespaced TYPE abap_bool.
    DATA li_plain LIKE io_json.
      DATA lt_keyed TYPE string_table.
        DATA lv_keyed LIKE LINE OF lt_keyed.
    DATA temp13 LIKE LINE OF lt_keep.
    DATA lr_keep LIKE REF TO temp13.
    ASSIGN ir_ref->* TO <val>.
    json_to_abap_keep( EXPORTING ir_ref  = ir_ref
                       CHANGING  ct_keep = lt_keep ).
    json_to_abap_prepare( EXPORTING io_json     = io_json
                                    iv_path     = ``
                                    ir_ref      = ir_ref
                                    iv_keep     = abap_true
                          CHANGING  ct_col_kind = lt_col_kind ).
    lv_namespaced = /z2ui5/cl_ui5_util_context=>rtti_check_namespaced( ir_ref ).
    li_plain = io_json.
    IF lv_namespaced = abap_true.
      json_ns_keyed_paths( EXPORTING io_json = io_json
                                     iv_path = ``
                                     ir_ref  = ir_ref
                           CHANGING  ct_path = lt_keyed ).
      IF lt_keyed IS NOT INITIAL.
        li_plain = io_json->clone( ).
        LOOP AT lt_keyed INTO lv_keyed.
          li_plain->delete( lv_keyed ).
        ENDLOOP.
      ENDIF.
    ENDIF.
    li_plain->to_abap( EXPORTING iv_corresponding = abap_true
                       IMPORTING ev_container     = <val> ).
    " the references to_abap( ) cleared with the rest of the target
    LOOP AT lt_keep REFERENCE INTO lr_keep.
      ASSIGN lr_keep->comp->* TO <comp>.
      ASSIGN lr_keep->value->* TO <kept>.
      <comp> = <kept>.
    ENDLOOP.
    " to_abap matches a member to a component by name, and the model
    " writes `/ABC/FIELD` as member FIELD of an object ABC (json_ns_text):
    " to_abap skips that object and leaves the component initial. Filled
    " here - only for a type that has such a component at all
    IF lv_namespaced = abap_true.
      json_ns_to_abap( io_json = io_json
                       iv_path = ``
                       ir_ref  = ir_ref ).
    ENDIF.

  ENDMETHOD.

  METHOD json_to_abap_prepare.

    FIELD-SYMBOLS <val>  TYPE any.
    FIELD-SYMBOLS <comp> TYPE any.
    FIELD-SYMBOLS <tab>  TYPE ANY TABLE.
    DATA lr_line     TYPE REF TO data.
    DATA lt_col_kind TYPE ty_t_col_kind.
    DATA lv_name     TYPE string.
        DATA lt_item TYPE string_table.
        DATA lv_item LIKE LINE OF lt_item.
        DATA lv_kind TYPE string.
        DATA lt_member TYPE string_table.
        DATA lv_member LIKE LINE OF lt_member.
          DATA temp14 TYPE REF TO data.
DATA temp3 TYPE /z2ui5/if_client=>ty_s_model_skip.
DATA lr_col_kind TYPE REF TO /z2ui5/cl_ui5_srv_model_in=>ty_s_col_kind.
          DATA temp15 TYPE REF TO data.
    ASSIGN ir_ref->* TO <val>.

    CASE io_json->get_node_type( iv_path ).

      WHEN /z2ui5/if_ui5_ajs_types=>node_type-array.
        IF /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> )
            <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
          RETURN.
        ENDIF.
        " to_abap( ) builds the rows anew - nothing of an old row is left
        " for a reference to be put back into: iv_keep ends here
        ASSIGN ir_ref->* TO <tab>.
        CREATE DATA lr_line LIKE LINE OF <tab>.
        lt_item = io_json->members( iv_path ).
        LOOP AT lt_item INTO lv_item.
          json_to_abap_prepare( EXPORTING io_json     = io_json
                                          iv_path     = |{ iv_path }/{ lv_item }|
                                          ir_ref      = lr_line
                                          iv_keep     = abap_false
                                CHANGING  ct_col_kind = lt_col_kind ).
        ENDLOOP.

      WHEN /z2ui5/if_ui5_ajs_types=>node_type-object.
        lv_kind = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> ).
        IF lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
            AND lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
          RETURN.
        ENDIF.
        lt_member = io_json->members( iv_path ).
        LOOP AT lt_member INTO lv_member.
          " matched the way to_abap( ) matches it - by the upper-case name
          lv_name = to_upper( lv_member ).
          " ...and what to_abap( ) finds no component for it leaves alone
          IF check_member_name( lv_name ) = abap_false.
            CONTINUE.
          ENDIF.
          ASSIGN COMPONENT lv_name OF STRUCTURE <val> TO <comp>.
          IF sy-subrc <> 0.
            CONTINUE.
          ENDIF.
GET REFERENCE OF <comp> INTO temp14.
CLEAR temp3.
temp3-field = lv_name.
delta_col_kind( EXPORTING is_cell     = temp3
                                    ir_comp     = temp14
                          IMPORTING er_col_kind = lr_col_kind
                          CHANGING  ct_col_kind = ct_col_kind ).
GET REFERENCE OF <comp> INTO temp15.
json_to_abap_member( io_json      = io_json
                               iv_path      = |{ iv_path }/{ lv_member }|
                               ir_comp      = temp15
                               iv_type_kind = lr_col_kind->type_kind
                               iv_keep      = iv_keep ).
        ENDLOOP.

    ENDCASE.

  ENDMETHOD.

  METHOD json_to_abap_member.
        DATA lv_digits TYPE string.
        DATA lt_col_kind TYPE ty_t_col_kind.

    " What to_abap( ) cannot take as it comes, made into what it can:
    "  - a REFERENCE component takes no value from the wire, exactly like a
    "    cell of one (delta_check_refused): its member is dropped, and the
    "    reference it held is put back after to_abap( ) (json_to_abap_keep).
    "    to_abap( ) refuses such a member - a bound data
    "    reference with 'Missing ref initiator', any object reference with
    "    'Cannot assign to ref', even a null one - and with it the WHOLE
    "    value: ajson ships a bound REF TO string as its value, so the edit
    "    of any sibling field would be refused, every time. In the rows of a
    "    table the member stays and the value is refused - the rows are
    "    built anew, and a reference put back by row index would be the
    "    wrong one after a row is added or removed on the client
    "  - a DATE or a TIME is read the way a cell is (date_time_digits):
    "    empty - ajson writes an initial date as "" - stays initial, plain
    "    digits (a DatePicker with valueFormat yyyyMMdd) are read like the
    "    ISO form. to_abap( ) assigns the empty text as it comes, which on a
    "    system is a date of eight blanks - not initial, and shipped back as
    "    `    -  -  `, which it then refuses, and every later edit of the
    "    structure with it (the transpiled runtime gives an initial date
    "    there, which is why the suite does not show it). Refuse invalid
    "    edits here: to_abap accepts even impossible calendar dates
    "  - a text for a CHARACTER field that is longer than the field is
    "    refused (delta_check_fits), as it is in a cell
    "  - a text for a NUMERIC TEXT field that is no number it can hold is
    "    refused (delta_check_numc), as it is in a cell: an Input bound to
    "    a member of a structure sends the structure whole, so this is the
    "    road a form field takes
    "  - an INSTANT for a timestamp is read the way a cell is: to_abap( )
    "    refuses a fraction a short TIMESTAMP cannot carry, which is the
    "    form toISOString( ) writes, and the whole value with it
    "  - a STRUCTURE or a TABLE is walked into
    CASE iv_type_kind.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
          OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.
        IF iv_keep = abap_true.
          io_json->delete( iv_path ).
        ENDIF.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_date
          OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_time.
        IF io_json->get_node_type( iv_path ) <> /z2ui5/if_ui5_ajs_types=>node_type-string.
          RETURN.
        ENDIF.
        " what the field already holds is no edit and is not judged
        IF check_date_time_held( iv_value     = io_json->get_string( iv_path )
                                 ir_comp      = ir_comp
                                 iv_type_kind = iv_type_kind ) = abap_true.
          RETURN.
        ENDIF.
        lv_digits = date_time_digits( iv_value     = io_json->get_string( iv_path )
                                            iv_type_kind = iv_type_kind ).
        IF lv_digits IS INITIAL.
          " to_abap( ) cleared the target first - a member that is not
          " there leaves the component initial
          io_json->delete( iv_path ).
        ELSEIF iv_type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_date.
          io_json->set_string( iv_path = iv_path
                               iv_val  = |{ lv_digits(4) }-{ lv_digits+4(2) }-{ lv_digits+6(2) }| ).
        ELSE.
          io_json->set_string( iv_path = iv_path
                               iv_val  = |{ lv_digits(2) }:{ lv_digits+2(2) }:{ lv_digits+4(2) }| ).
        ENDIF.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_packed.
        json_to_abap_instant( io_json = io_json
                              iv_path = iv_path
                              ir_comp = ir_comp ).
        json_to_abap_exponent( io_json = io_json
                               iv_path = iv_path
                               ir_comp = ir_comp ).

      WHEN c_type_kind_char
          OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_num.
        json_to_abap_text( io_json      = io_json
                           iv_path      = iv_path
                           ir_comp      = ir_comp
                           iv_type_kind = iv_type_kind ).

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
          OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2
          OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
        json_to_abap_prepare( EXPORTING io_json     = io_json
                                        iv_path     = iv_path
                                        ir_ref      = ir_comp
                                        iv_keep     = iv_keep
                              CHANGING  ct_col_kind = lt_col_kind ).

    ENDCASE.

  ENDMETHOD.

  METHOD check_table_sorted.

    DATA lo_type TYPE REF TO cl_abap_typedescr.
    DATA temp16 TYPE REF TO cl_abap_tabledescr.
    DATA temp5 TYPE xsdboolean.
    lo_type = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( ir_ref ).
    IF lo_type->kind <> cl_abap_typedescr=>kind_table.
      RETURN.
    ENDIF.
    temp16 ?= lo_type.
    temp5 = boolc( temp16->table_kind = cl_abap_tabledescr=>tablekind_sorted ).
    result = temp5.

  ENDMETHOD.

  METHOD json_to_abap_instant.
    DATA lv_instant TYPE string.
    DATA lv_ts TYPE timestampl.
    FIELD-SYMBOLS <comp> TYPE any.

    IF io_json->get_node_type( iv_path ) <> /z2ui5/if_ui5_ajs_types=>node_type-string.
      RETURN.
    ENDIF.
    lv_instant = io_json->get_string( iv_path ).
    IF check_instant( lv_instant ) = abap_false OR lv_instant NS `.`.
      RETURN.
    ENDIF.
    lv_ts = io_json->get_timestampl( iv_path ).
    IF lv_ts IS INITIAL.
      " not readable - to_abap( )'s to refuse
      RETURN.
    ENDIF.
    " a field with decimals (TIMESTAMPL) holds the fraction, a short
    " TIMESTAMP gets the whole second. ajson reads a fraction in UTC only,
    " so what stands behind it is a Z or nothing. Assigned here first, into
    " the target to_abap( ) is about to fill anyway
    ASSIGN ir_comp->* TO <comp>.
    lv_ts = instant_fraction( iv_value = lv_instant
                              iv_stamp = lv_ts ).
    <comp> = lv_ts.
    IF <comp> <> lv_ts.
      io_json->set_string( iv_path = iv_path
                           iv_val  = |{ lv_instant(19) }Z| ).
    ELSE.
      " as the number it is: read as a text again it would lose the last
      " digit of the fraction (instant_fraction)
      io_json->set( iv_path      = iv_path
                    iv_val       = |{ lv_ts }|
                    iv_node_type = /z2ui5/if_ui5_ajs_types=>node_type-number ).
    ENDIF.

  ENDMETHOD.

  METHOD json_to_abap_exponent.

    " read the way a cell is (delta_apply_scalar), into the target
    " to_abap( ) is about to fill anyway or the scratch line of a table,
    " and handed on in the notation a packed field takes from a text. What
    " does not convert - a number the field has no room for - is
    " to_abap( )'s to refuse
    FIELD-SYMBOLS <comp> TYPE any.
    TRY.
        IF packed_exponent_apply( io_json = io_json
                                  iv_path = iv_path
                                  ir_comp = ir_comp ) = abap_false.
          RETURN.
        ENDIF.
      CATCH cx_root.
        RETURN.
    ENDTRY.
    ASSIGN ir_comp->* TO <comp>.
    io_json->set( iv_path      = iv_path
                  iv_val       = |{ <comp> }|
                  iv_node_type = /z2ui5/if_ui5_ajs_types=>node_type-number ).

  ENDMETHOD.

  METHOD packed_exponent_apply.
    DATA lv_number TYPE string.
    FIELD-SYMBOLS <comp> TYPE any.
    DATA lv_dec TYPE decfloat34.

    " A number with an exponent is what JSON.stringify( ) writes below 1e-6
    " and from 1e21 on (`5e-7`, `1e+21`), so what a small factor comes back
    " as. By the conversion rules a packed field takes mathematical and
    " commercial notation from a text and no scientific one
    " (CX_SY_CONVERSION_NO_NUMBER, the value refused - read from the rules,
    " the transpiled runtime converts it); a decimal float takes all three
    " and converts into the field with the rounding and the overflow check
    " of any number. Only a JSON number: a text somebody typed (`1e5` in an
    " Input) stays what it was, for the field to judge
    IF io_json->get_node_type( iv_path ) <> /z2ui5/if_ui5_ajs_types=>node_type-number.
      RETURN.
    ENDIF.
    lv_number = io_json->get_string( iv_path ).
    IF lv_number NA `eE`.
      RETURN.
    ENDIF.
    ASSIGN ir_comp->* TO <comp>.
    lv_dec = lv_number.
    <comp> = lv_dec.
    result = abap_true.

  ENDMETHOD.

  METHOD json_to_abap_text.

    " a text or a number is what a cell of these kinds takes
    " (delta_apply_scalar); anything else is to_abap( )'s to judge
    DATA lv_node_type TYPE /z2ui5/if_ui5_ajs_types=>ty_node_type.
    FIELD-SYMBOLS <comp> TYPE any.
    DATA lv_text TYPE string.
    DATA lv_held TYPE string.
    lv_node_type = io_json->get_node_type( iv_path ).
    IF lv_node_type <> /z2ui5/if_ui5_ajs_types=>node_type-string
        AND lv_node_type <> /z2ui5/if_ui5_ajs_types=>node_type-number.
      RETURN.
    ENDIF.
    ASSIGN ir_comp->* TO <comp>.
    lv_text = io_json->get_string( iv_path ).

    IF iv_type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_num.
      " to_abap( ) assigns the text as it comes, and the field keeps the
      " front of it. Assigned here first - into the target to_abap( ) is
      " about to fill anyway, or into the scratch line of a table - and
      " refused with the whole value when it does not fit
      <comp> = lv_text.
      delta_check_fits( iv_value = lv_text
                        iv_comp  = <comp> ).
      RETURN.
    ENDIF.

    " A numeric text: to_abap( ) assigns it unchecked too - on a system
    " `12a45` loses the letter and `123456` its first digit, without a word.
    " What the field already holds is no edit and is not judged (a field
    " that came from the database with something else than digits in it
    " would otherwise refuse every edit of its siblings), and neither is a
    " text of blanks, which is how such a field ships when it is unfilled.
    " In a structure, that is: the rows of a table are read into one scratch
    " line, not into the row they replace, so there every text is judged
    lv_held = <comp>.
    IF lv_text = lv_held OR lv_text CO ` `.
      RETURN.
    ENDIF.
    <comp> = lv_text.
    delta_check_numc( iv_value = lv_text
                      iv_comp  = <comp> ).

  ENDMETHOD.

  METHOD json_to_abap_keep.

    FIELD-SYMBOLS <val>   TYPE any.
    FIELD-SYMBOLS <comp>  TYPE any.
    FIELD-SYMBOLS <value> TYPE any.
    DATA lr_value TYPE REF TO data.
    DATA lv_kind TYPE string.
    DATA lt_comp TYPE abap_component_tab.
    DATA temp17 LIKE LINE OF lt_comp.
    DATA lr_attri LIKE REF TO temp17.
          DATA temp18 TYPE REF TO data.
DATA temp4 TYPE /z2ui5/cl_ui5_srv_model_in=>ty_s_keep.
          DATA temp19 TYPE REF TO data.
    ASSIGN ir_ref->* TO <val>.

    lv_kind = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> ).
    IF lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
        AND lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
      RETURN.
    ENDIF.
    lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( <val> ).
    LOOP AT lt_comp REFERENCE INTO lr_attri.
      ASSIGN COMPONENT lr_attri->name OF STRUCTURE <val> TO <comp>.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      CASE /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <comp> ).
        WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
            OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.
          CREATE DATA lr_value LIKE <comp>.
          ASSIGN lr_value->* TO <value>.
          <value> = <comp>.
GET REFERENCE OF <comp> INTO temp18.
CLEAR temp4.
temp4-comp = temp18.
temp4-value = lr_value.
INSERT temp4 INTO TABLE ct_keep.
        WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
            OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
GET REFERENCE OF <comp> INTO temp19.
json_to_abap_keep( EXPORTING ir_ref  = temp19
                             CHANGING  ct_keep = ct_keep ).
      ENDCASE.
    ENDLOOP.

  ENDMETHOD.

  METHOD json_ns_to_abap.

    FIELD-SYMBOLS <val> TYPE any.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA lv_kind TYPE string.
    FIELD-SYMBOLS <row> TYPE ANY.
      DATA temp20 TYPE REF TO data.
    ASSIGN ir_ref->* TO <val>.

    lv_kind = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> ).
    IF lv_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
        OR lv_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
      json_ns_to_abap_struc( io_json = io_json
                             iv_path = iv_path
                             ir_ref  = ir_ref ).
      RETURN.
    ENDIF.
    IF lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
      RETURN.
    ENDIF.
    " a sorted or hashed table is not in the order of the array - only a
    " standard table is matched row by row (and decided by RTTI before the
    " typed ASSIGN, abap-check section 5); the others are rebuilt. Left
    " alone they kept every namespaced column initial: to_abap( ) skips
    " the object `ABC` of `/ABC/FIELD`, and nothing else fills it
    IF /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( ir_ref ) = abap_false.
      json_ns_to_abap_keyed( io_json = io_json
                             iv_path = iv_path
                             ir_ref  = ir_ref ).
      RETURN.
    ENDIF.
    ASSIGN ir_ref->* TO <tab>.
    LOOP AT <tab> ASSIGNING <row>.
      " ajson numbers the items of an array from 1
GET REFERENCE OF <row> INTO temp20.
json_ns_to_abap( io_json = io_json
                       iv_path = |{ iv_path }/{ sy-tabix }|
                       ir_ref  = temp20 ).
    ENDLOOP.

  ENDMETHOD.

  METHOD json_ns_keyed_paths.

    FIELD-SYMBOLS <val>  TYPE any.
    FIELD-SYMBOLS <comp> TYPE any.
    FIELD-SYMBOLS <tab>  TYPE ANY TABLE.
    DATA lr_line TYPE REF TO data.
        DATA lt_item TYPE string_table.
        DATA lv_item LIKE LINE OF lt_item.
        DATA lv_kind TYPE string.
        DATA lt_comp TYPE abap_component_tab.
        DATA temp21 LIKE LINE OF lt_comp.
        DATA lr_comp LIKE REF TO temp21.
          DATA temp22 TYPE REF TO data.
          DATA temp23 TYPE REF TO data.
    ASSIGN ir_ref->* TO <val>.

    CASE io_json->get_node_type( iv_path ).

      WHEN /z2ui5/if_ui5_ajs_types=>node_type-array.
        IF /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> )
            <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
          RETURN.
        ENDIF.
        IF /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( ir_ref ) = abap_false.
          INSERT iv_path INTO TABLE ct_path.
          RETURN.
        ENDIF.
        ASSIGN ir_ref->* TO <tab>.
        CREATE DATA lr_line LIKE LINE OF <tab>.
        lt_item = io_json->members( iv_path ).
        LOOP AT lt_item INTO lv_item.
          json_ns_keyed_paths( EXPORTING io_json = io_json
                                         iv_path = |{ iv_path }/{ lv_item }|
                                         ir_ref  = lr_line
                               CHANGING  ct_path = ct_path ).
        ENDLOOP.

      WHEN /z2ui5/if_ui5_ajs_types=>node_type-object.
        lv_kind = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> ).
        IF lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
            AND lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
          RETURN.
        ENDIF.
        " the components json_ns_to_abap_struc goes down into - what is
        " below a namespaced one has a json_to_abap( ) of its own there
        lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( <val> ).
        LOOP AT lt_comp REFERENCE INTO lr_comp.
          IF lr_comp->name CS `/`
              OR lr_comp->type->kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_elem
              OR lr_comp->type->kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_ref.
            CONTINUE.
          ENDIF.
          ASSIGN COMPONENT lr_comp->name OF STRUCTURE <val> TO <comp>.
GET REFERENCE OF <comp> INTO temp22.
IF sy-subrc <> 0
              OR /z2ui5/cl_ui5_util_context=>rtti_check_namespaced( temp22 ) = abap_false.
            CONTINUE.
          ENDIF.
GET REFERENCE OF <comp> INTO temp23.
json_ns_keyed_paths( EXPORTING io_json = io_json
                                         iv_path = |{ iv_path }/{ lr_comp->name }|
                                         ir_ref  = temp23
                               CHANGING  ct_path = ct_path ).
        ENDLOOP.

    ENDCASE.

  ENDMETHOD.

  METHOD json_ns_to_abap_keyed.

    FIELD-SYMBOLS <tab>  TYPE ANY TABLE.
    FIELD-SYMBOLS <rows> TYPE STANDARD TABLE.
    DATA lr_line TYPE REF TO data.
    DATA lr_rows TYPE REF TO data.
    FIELD-SYMBOLS <line> TYPE data.
    DATA li_array LIKE io_json.
    FIELD-SYMBOLS <row> TYPE ANY.

    IF io_json->get_node_type( iv_path ) <> /z2ui5/if_ui5_ajs_types=>node_type-array.
      RETURN.
    ENDIF.
    ASSIGN ir_ref->* TO <tab>.
    CREATE DATA lr_line LIKE LINE OF <tab>.
    ASSIGN lr_line->* TO <line>.
    CREATE DATA lr_rows LIKE STANDARD TABLE OF <line>.
    ASSIGN lr_rows->* TO <rows>.

    " The outer json_to_abap already prepared the values. Convert the
    " array in input order once: slice per row scans the entire JSON tree.
    li_array = io_json.
    IF iv_path IS NOT INITIAL.
      li_array = io_json->slice( iv_path ).
    ENDIF.
    json_to_abap( io_json = li_array
                  ir_ref  = lr_rows ).

    CLEAR <tab>.
    LOOP AT <rows> ASSIGNING <row>.
      INSERT <row> INTO TABLE <tab>.
      IF sy-subrc <> 0.
        " refused as to_abap( ) refuses it - the old value stands, traced
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = `MODEL_VALUE_REFUSED - two rows with the same unique key`.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD json_ns_to_abap_struc.

    FIELD-SYMBOLS <val>  TYPE any.
    FIELD-SYMBOLS <comp> TYPE any.
    DATA lt_comp TYPE abap_component_tab.
    DATA temp24 LIKE LINE OF lt_comp.
    DATA lr_comp LIKE REF TO temp24.
      DATA lv_ns TYPE string.
      DATA lv_field TYPE string.
        DATA lv_sub TYPE string.
        DATA temp25 TYPE REF TO data.
          DATA temp26 TYPE REF TO data.
      DATA lv_node_type TYPE /z2ui5/if_ui5_ajs_types=>ty_node_type.
        DATA temp27 TYPE REF TO data.
        DATA temp28 TYPE REF TO data.
    ASSIGN ir_ref->* TO <val>.

    lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( <val> ).
    LOOP AT lt_comp REFERENCE INTO lr_comp.
      ASSIGN COMPONENT lr_comp->name OF STRUCTURE <val> TO <comp>.
      IF sy-subrc <> 0.
        CONTINUE.
      ENDIF.
      /z2ui5/cl_ui5_srv_model=>ns_split( EXPORTING iv_name = lr_comp->name
                IMPORTING ev_ns                           = lv_ns
                          ev_field                        = lv_field ).
      IF lv_ns IS INITIAL.
        " a plain component: only a structure or a table can hold a
        " namespaced one further down
        lv_sub = |{ iv_path }/{ lr_comp->name }|.
GET REFERENCE OF <comp> INTO temp25.
IF lr_comp->type->kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_elem
            AND lr_comp->type->kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_ref
            AND io_json->exists( lv_sub ) = abap_true
            AND /z2ui5/cl_ui5_util_context=>rtti_check_namespaced( temp25 ) = abap_true.
GET REFERENCE OF <comp> INTO temp26.
json_ns_to_abap( io_json = io_json
                           iv_path = lv_sub
                           ir_ref  = temp26 ).
        ENDIF.
        CONTINUE.
      ENDIF.

      " a namespaced reference is taken from the wire as little as a plain
      " one (json_to_abap_member): json_to_abap_keep puts it back, and
      " scalar_apply refused it - every edit of a sibling was traced
      IF lr_comp->type->kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_ref.
        CONTINUE.
      ENDIF.
      lv_sub = |{ iv_path }/{ lv_ns }/{ lv_field }|.
      lv_node_type = io_json->get_node_type( lv_sub ).
      " a member that is not there stays initial, as to_abap leaves a
      " component the object does not carry
      IF lv_node_type = /z2ui5/if_ui5_ajs_types=>node_type-object
          OR lv_node_type = /z2ui5/if_ui5_ajs_types=>node_type-array.
GET REFERENCE OF <comp> INTO temp27.
json_to_abap( io_json = io_json->slice( lv_sub )
                      ir_ref  = temp27 ).
      ELSEIF lv_node_type IS NOT INITIAL.
GET REFERENCE OF <comp> INTO temp28.
scalar_apply( io_model     = io_json
                      iv_path      = lv_sub
                      iv_node_type = lv_node_type
                      ir_ref       = temp28 ).
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD whole_value_trace.

    " A bound SCALAR (or a whole structure/table shipped as one value) the
    " client sent in a form the ABAP type refuses - `1,250.00` typed into
    " an Input bound to a packed field. Untraced, it raises
    " JSON_PARSING_ERROR and fails the whole roundtrip with the fatal
    " overlay, while the same value in a table CELL is traced in
    " t_model_skipped and the roundtrip goes on. Same treatment: the
    " attribute is recorded (name = the attribute, row 0, no field), its
    " old value stays (whole_value_apply puts it back), and the app decides
    " what to tell the user - the reason the trace exists (see
    " delta_apply_field). The refused value is quoted when the node carries
    " one - a scalar does; an object, an array and the table node of a
    " delta path do not, so the entry names the attribute alone there
    DATA temp29 TYPE /z2ui5/if_client=>ty_s_model_skip.
    DATA ls_skip LIKE temp29.
    CLEAR temp29.
    temp29-name = iv_name.
    ls_skip = temp29.
    TRY.
        ls_skip-value = io_model->get_string( iv_path ).
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.
    INSERT ls_skip INTO TABLE mo_model->mt_skipped.

  ENDMETHOD.
ENDCLASS.
