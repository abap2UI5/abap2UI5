"! The model OUT: the bound attributes of the app as the JSON the
"! frontend model is set to (main_json_stringify), and the pre-main( )
"! snapshot that tells whether anything bound changed (main_snapshot).
"! Holds the fast path for flat tables (attri_json_fast, json_fast_splice)
"! and the namespaced road (json_ns_*). Part of z2ui5_cl_ui5_srv_model,
"! which owns the attribute table it reads; the caller creates the part
"! it needs.
CLASS /z2ui5/cl_ui5_srv_mdl_out DEFINITION PUBLIC CREATE PUBLIC.

  PUBLIC SECTION.

    METHODS constructor
      IMPORTING
        model TYPE REF TO /z2ui5/cl_ui5_srv_model.


    TYPES ty_t_names TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.
    TYPES:
      BEGIN OF ty_s_changes,
        changed TYPE abap_bool,
        skip    TYPE ty_t_names,
        cells   TYPE string,
      END OF ty_s_changes.

    METHODS main_json_stringify
      IMPORTING
        it_skip       TYPE ty_t_names OPTIONAL
      RETURNING
        VALUE(result) TYPE string.

    " automatic model update: the pre-main( ) snapshot of the bound values,
    " one copy per attribute the JSON loop would serialize. A COPY, not the
    " serialized model: assigning an internal table or a string to another
    " data object shares its body until one side is written (table sharing),
    " so the snapshot costs nothing for an attribute main( ) leaves alone -
    " and comparing it afterwards is a memory compare, not an ajson tree, a
    " stringify and a digest over it. The references live on the handler
    " for one dispatch iteration and never enter the draft.
    " The one thing a copy cannot stand for is what lies BEHIND a data
    " reference the value holds (a REF TO data cell of a row, a component of
    " a structure, a table of references): the copy holds the same
    " reference, so what main( ) writes behind it changes copy and value
    " alike and the compare sees nothing. For such a value - decided by
    " type, every other attribute pays nothing - the snapshot also keeps
    " each reference it found with a copy of what it pointed to (t_ref).
    " Afterwards the value is compared first: equal, it holds the very
    " references the snapshot recorded, and each target is one more memory
    " compare against its copy. Nothing is serialized, and the value is
    " walked once - when the snapshot is taken
    TYPES:
      BEGIN OF ty_s_snapshot_ref,
        o_ref  TYPE REF TO data,
        o_data TYPE REF TO data,
      END OF ty_s_snapshot_ref.
    TYPES ty_t_snapshot_ref TYPE STANDARD TABLE OF ty_s_snapshot_ref WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_snapshot,
        name   TYPE string,
        o_data TYPE REF TO data,
        t_ref  TYPE ty_t_snapshot_ref,
      END OF ty_s_snapshot.
    TYPES ty_t_snapshot TYPE SORTED TABLE OF ty_s_snapshot WITH UNIQUE KEY name.

    METHODS main_snapshot
      RETURNING
        VALUE(result) TYPE ty_t_snapshot.

    "! true when a bound value differs from its snapshot, is bound now and
    "! was not when the snapshot was taken, or had a value then and resolves
    "! to none now (the reference it sits behind was cleared) - the
    "! attribute filter is the one of main_json_stringify, so what is
    "! compared is what would be serialized
    METHODS main_snapshot_changed
      IMPORTING
        snapshot      TYPE ty_t_snapshot
      RETURNING
        VALUE(result) TYPE abap_bool.

    " A nonempty skip set is a partial update. Empty skips with changed
    " set means that only a full replacement can express the change.
    METHODS main_changes
      IMPORTING
        snapshot      TYPE ty_t_snapshot
        iv_collect    TYPE abap_bool DEFAULT abap_false
        iv_cells      TYPE abap_bool DEFAULT abap_false
        it_submitted  TYPE string_table OPTIONAL
      RETURNING
        VALUE(result) TYPE ty_s_changes.

  PROTECTED SECTION.
    METHODS json_changed_row
      IMPORTING
        is_before TYPE any
        is_after  TYPE any
        iv_index  TYPE i
        iv_limit  TYPE i
        it_comp   TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp
      EXPORTING
        ev_ok     TYPE abap_bool
      CHANGING
        ct_set    TYPE string_table.

    METHODS json_cells
      IMPORTING
        ir_before     TYPE REF TO data
        ir_after      TYPE REF TO data
      RETURNING
        VALUE(result) TYPE string.


    DATA mo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    " the owning model's attribute table - the same reference, never reassigned there
    DATA mt_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.

    "! Whether the TYPE of the value behind ir_val is, or holds anywhere
    "! below it, a DATA reference: a table line, a component of a deep
    "! structure, at any level. By type, not by content - an empty table of
    "! references answers true - and references are not followed. A flat
    "! structure and an elementary value cannot hold one and answer at once,
    "! so a bound table of plain rows costs one line created and its
    "! components read. An object reference does not count: no bound value
    "! reaches the client through one
    METHODS check_holds_reference
      IMPORTING
        ir_val        TYPE REF TO data
        iv_depth      TYPE i DEFAULT 0
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! The components of the structure behind ir_struct that are, or hold, a
    "! data reference (check_holds_reference) - asked once per structure or
    "! table, so the rows of a table are read only where a reference can be.
    "! Empty for what is no deep structure
    METHODS snapshot_ref_components
      IMPORTING
        ir_struct     TYPE REF TO data
      RETURNING
        VALUE(result) TYPE string_table.

    "! Every bound data reference in the value behind ir_val, each with a
    "! copy of what it points to, appended to ct_ref - and the references
    "! its target holds in turn, after it. The depth guards a chain of
    "! references that leads back to itself
    METHODS snapshot_refs_collect
      IMPORTING
        ir_val   TYPE REF TO data
        iv_depth TYPE i DEFAULT 0
      CHANGING
        ct_ref   TYPE ty_t_snapshot_ref.

    "! snapshot_refs_collect for the components it_name of one structure
    METHODS snapshot_refs_struct
      IMPORTING
        ir_struct TYPE REF TO data
        it_name   TYPE string_table
        iv_depth  TYPE i
      CHANGING
        ct_ref    TYPE ty_t_snapshot_ref.

    "! abap_true when a target the snapshot recorded differs from its copy,
    "! or is gone. Only for a value that compared equal to its own copy: it
    "! then holds the references of it_ref, parents before their children
    METHODS snapshot_refs_changed
      IMPORTING
        it_ref        TYPE ty_t_snapshot_ref
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! The JSON text of the value behind ir_ref written directly - a
    "! table of flat rows (standard, sorted or hashed), or one flat
    "! structure, every cell an elementary type
    "! (z2ui5_cl_ui5_util_context=>rtti_get_flat_components
    "! says which, and lists the fields of an include in its place). Empty
    "! when the value is anything else, and the caller takes the general
    "! road through ajson.
    "! Byte for byte what ajson writes for the same value under the
    "! upper-case mapping with format_datetime (the model's instance): the
    "! keys upper-cased and in the order of ajson's node table (by name),
    "! the same escaping, the same rendering of every kind - the test class
    "! holds the two side by side for every kind.
    "! Why: ajson's set( ) builds one node per cell (a path string, a
    "! sorted-table INSERT, a mapper call, then the stringify walk) - the
    "! whole cost of a bound table of a few thousand rows
    METHODS attri_json_fast
      IMPORTING
        ir_ref        TYPE REF TO data
      RETURNING
        VALUE(result) TYPE string.

    " the fast path's state over one main_json_stringify: the tokens set
    " into the tree with the JSON each stands for and the path it was set
    " at, and the uuid of the call every token carries (taken on the first
    " one). lost: the tree will not write the token (json_fast_check)
    TYPES:
      BEGIN OF ty_s_fast,
        token TYPE string,
        json  TYPE string,
        path  TYPE string,
        lost  TYPE abap_bool,
      END OF ty_s_fast.
    TYPES:
      BEGIN OF ty_s_fast_state,
        uuid    TYPE string,
        t_token TYPE STANDARD TABLE OF ty_s_fast WITH DEFAULT KEY,
      END OF ty_s_fast_state.

    "! the omit_initial branch of main_json_stringify - an attribute with
    "! a filter (_bind( omit_initial* )), through the shared scratch
    "! instance ci_default
    METHODS json_custom_set
      IMPORTING
        ir_attri   TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
        ir_ref     TYPE REF TO data
        io_result  TYPE REF TO /z2ui5/if_ui5_ajs
      CHANGING
        ci_default TYPE REF TO /z2ui5/if_ui5_ajs
        cs_fast    TYPE ty_s_fast_state
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! may the attribute travel as a token (json_fast_set, json_ns_set): a
    "! table or a structure, under a client name without an empty segment
    METHODS check_json_token_path
      IMPORTING
        ir_attri      TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
        it_json_path  TYPE string_table OPTIONAL
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! the client names of the attributes bound with json = abap_true -
    "! what check_json_token_path needs to know of the other attributes,
    "! read once for a document and empty for nearly every app
    METHODS json_bound_paths
      RETURNING
        VALUE(result) TYPE string_table.

    "! a bound table or structure through the fast path: when the value
    "! takes it, its JSON is kept on cs_fast and a token set into the tree
    "! under the attribute's path - ev_taken then, abap_false when the
    "! caller has to set the value the general way. Only for an attribute
    "! check_json_token_path admits
    METHODS json_fast_set
      IMPORTING
        ir_ref    TYPE REF TO data
        ir_attri  TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
        io_result TYPE REF TO /z2ui5/if_ui5_ajs
      EXPORTING
        ev_taken  TYPE abap_bool
      CHANGING
        cs_fast   TYPE ty_s_fast_state
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! iv_json kept on cs_fast and a token standing for it set into the
    "! tree at iv_path - spliced in by json_fast_splice once the tree is
    "! text. The one registration of the fast path and the namespaced road
    METHODS json_fast_token
      IMPORTING
        iv_json   TYPE string
        iv_path   TYPE string
        io_result TYPE REF TO /z2ui5/if_ui5_ajs
      CHANGING
        cs_fast   TYPE ty_s_fast_state
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! A bound table or structure whose type names a component with a
    "! namespace (`/ABC/FIELD`, rtti_check_namespaced) and that the fast
    "! path did not take - a deep row: written through ajson into a tree of
    "! its own and rendered by json_ns_text, the namespace a level of its
    "! own (`"ABC":{"FIELD":...}`), then registered as a token. ev_taken
    "! abap_false for every other value: the caller sets it as before. Only
    "! for an attribute check_json_token_path admits
    METHODS json_ns_set
      IMPORTING
        ir_ref    TYPE REF TO data
        ir_attri  TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
        io_result TYPE REF TO /z2ui5/if_ui5_ajs
      EXPORTING
        ev_taken  TYPE abap_bool
      CHANGING
        cs_fast   TYPE ty_s_fast_state
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! The JSON text of an ajson tree - what its stringify( ) writes, byte
    "! for byte - with every member named `/ABC/FIELD` moved into an object
    "! `ABC` as its member `FIELD`. The members of one namespace share that
    "! object; a member named `ABC` itself next to them is left out (the
    "! namespace object takes its place - two keys of one name are no
    "! document). Why: a row template binds RELATIVE to its row, and
    "! `{/ABC/FIELD}` is an ABSOLUTE path in UI5 - `{ABC/FIELD}` is the one
    "! a row can carry, and it resolves only when the namespace is a level
    "! of the row (z2ui5_cl_ui5_view_builder=>component_path)
    CLASS-METHODS json_ns_text
      IMPORTING
        it_tree       TYPE /z2ui5/if_ui5_ajs_types=>ty_nodes_ts
      RETURNING
        VALUE(result) TYPE string.

    "! one node of json_ns_text, its text appended to ct_buffer
    CLASS-METHODS json_ns_node
      IMPORTING
        it_tree   TYPE /z2ui5/if_ui5_ajs_types=>ty_nodes_ts
        is_node   TYPE /z2ui5/if_ui5_ajs_types=>ty_node
      CHANGING
        ct_buffer TYPE string_table.

    "! the members of one object of json_ns_text, the namespaced ones
    "! grouped - see there
    CLASS-METHODS json_ns_object
      IMPORTING
        it_tree   TYPE /z2ui5/if_ui5_ajs_types=>ty_nodes_ts
        iv_path   TYPE string
      CHANGING
        ct_buffer TYPE string_table.

    " one member of an object whose names may carry a namespace - a node
    " of json_ns_text (node) or a column of a row of the fast path (name,
    " json_kind): key is the member of the object (the namespace for a
    " namespaced name, the name for every other one), sub the member of
    " the namespace object (empty for a plain name)
    TYPES:
      BEGIN OF ty_s_ns_member,
        key       TYPE string,
        sub       TYPE string,
        name      TYPE string,
        json_kind TYPE /z2ui5/cl_ui5_util_context=>ty_s_flat_comp-json_kind,
        node      TYPE /z2ui5/if_ui5_ajs_types=>ty_node,
      END OF ty_s_ns_member.
    TYPES ty_t_ns_member TYPE STANDARD TABLE OF ty_s_ns_member WITH DEFAULT KEY.

    "! the members of the object whose children sit at iv_path, in the
    "! order json_ns_object writes them
    CLASS-METHODS json_ns_object_members
      IMPORTING
        it_tree       TYPE /z2ui5/if_ui5_ajs_types=>ty_nodes_ts
        iv_path       TYPE string
      RETURNING
        VALUE(result) TYPE ty_t_ns_member.

    "! a member named iv_name: key and sub split by ns_split
    CLASS-METHODS ns_member
      IMPORTING
        iv_name       TYPE string
      RETURNING
        VALUE(result) TYPE ty_s_ns_member.

    "! members in the order ajson writes the grouped object: unchanged when
    "! no name carries a namespace; otherwise a member named like a
    "! namespace of its neighbours gives way to the namespace object (two
    "! keys of one name are no document) and the rest is sorted by key and
    "! sub, so a namespace's members follow each other
    CLASS-METHODS ns_members_order
      CHANGING
        ct_member TYPE ty_t_ns_member.

    "! every token the tree will not write marked lost - see the body
    METHODS json_fast_check
      IMPORTING
        io_result TYPE REF TO /z2ui5/if_ui5_ajs
      CHANGING
        cs_fast   TYPE ty_s_fast_state
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! every token's quoted text in the stringified tree replaced by its
    "! JSON - by offset, see json_fast_token
    CLASS-METHODS json_fast_splice
      IMPORTING
        is_fast TYPE ty_s_fast_state
      CHANGING
        cv_json TYPE string.

    "! Whether the text of a number has more significant digits than the 15
    "! a double keeps - what a browser's JSON.parse makes of it
    CLASS-METHODS json_number_lossy
      IMPORTING
        iv_text       TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! json_quote_lossy for one bound attribute written at iv_path of
    "! io_json, asked by its type first
    METHODS json_quote_lossy_attri
      IMPORTING
        io_json  TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path  TYPE string
        ir_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
        ir_ref   TYPE REF TO data
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! Every number node at and below iv_path of io_json whose digits a
    "! double would round (json_number_lossy), turned into a string node -
    "! ir_ref is the data object the node was written from, which tells a
    "! float (never quoted) from a wide number
    METHODS json_quote_lossy
      IMPORTING
        io_json TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path TYPE string
        ir_ref  TYPE REF TO data
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    "! one elementary cell as JSON text - the rendering ajson writes for
    "! the json_kind of its column (see json_row)
    CLASS-METHODS json_cell
      IMPORTING
        iv_cell       TYPE any
        iv_kind       TYPE /z2ui5/cl_ui5_util_context=>ty_s_flat_comp-json_kind
      RETURNING
        VALUE(result) TYPE string.

    "! the members of a row in the order ajson writes its object - it_comp
    "! sorted by name, with namespaced columns grouped (json_ns_text)
    CLASS-METHODS json_ns_members
      IMPORTING
        it_comp       TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp
      RETURNING
        VALUE(result) TYPE ty_t_ns_member.

    "! one row as a JSON object, the namespaced columns grouped
    "! (json_ns_members)
    CLASS-METHODS json_row
      IMPORTING
        is_row        TYPE any
        it_member     TYPE ty_t_ns_member
      RETURNING
        VALUE(result) TYPE string.

    " _bind( json = abap_true ): the string spliced in as a JSON node
    METHODS json_bind_set
      IMPORTING
        io_result TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path   TYPE string
        iv_json   TYPE any
      RAISING
        /z2ui5/cx_ui5_ajs_error.
    " The flat components of the row types last asked for, per internal
    " session. Identity distinguishes dynamic types with the same name.
    " Never retain app instances or row data - descriptors only. A handful
    " of entries, not one: a view with two bound flat tables asks for them
    " in turn (snapshot A, B, stringify A, B), and a single slot missed on
    " every one of those calls
    TYPES:
      BEGIN OF ty_s_flat_cache,
        o_type TYPE REF TO cl_abap_typedescr,
        t_comp TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp,
      END OF ty_s_flat_cache.
    CONSTANTS c_flat_cache_max TYPE i VALUE 8.
    CLASS-DATA gt_flat_cache TYPE STANDARD TABLE OF ty_s_flat_cache WITH DEFAULT KEY.
    CLASS-METHODS flat_components
      IMPORTING
        ir_ref        TYPE REF TO data
      RETURNING
        VALUE(result) TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp.

    METHODS values_differ
      IMPORTING
        ir_before     TYPE REF TO data
        ir_after      TYPE REF TO data
        iv_kind       TYPE string
        iv_name       TYPE string OPTIONAL
      RETURNING
        VALUE(result) TYPE abap_bool.
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_srv_mdl_out IMPLEMENTATION.

  METHOD constructor.

    mo_model = model.
    mt_attri = model->mt_attri.

  ENDMETHOD.

  METHOD flat_components.

    DATA lo_type TYPE REF TO cl_abap_typedescr.
      DATA lr_hit TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out=>ty_s_flat_cache.
      DATA temp142 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_flat_cache.
    lo_type = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( ir_ref ).
    IF lo_type IS BOUND.
      READ TABLE gt_flat_cache REFERENCE INTO lr_hit WITH KEY o_type = lo_type. "#EC CI_SORTSEQ
      IF sy-subrc = 0.
        result = lr_hit->t_comp.
        RETURN.
      ENDIF.
    ENDIF.
    result = /z2ui5/cl_ui5_util_context=>rtti_get_flat_components( ir_ref ).
    IF lo_type IS BOUND AND result IS NOT INITIAL.
      " the oldest goes when the handful is full
      IF lines( gt_flat_cache ) >= c_flat_cache_max.
        DELETE gt_flat_cache INDEX 1.
      ENDIF.
      CLEAR temp142.
      temp142-o_type = lo_type.
      temp142-t_comp = result.
      INSERT temp142 INTO TABLE gt_flat_cache.
    ENDIF.

  ENDMETHOD.

  METHOD values_differ.

    FIELD-SYMBOLS <old> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <new> TYPE STANDARD TABLE.
      DATA lv_count TYPE i.
      FIELD-SYMBOLS <temp143> TYPE any.
      DATA temp144 LIKE sy-tabix.
      FIELD-SYMBOLS <temp49> TYPE any.
      DATA temp50 LIKE sy-tabix.
    FIELD-SYMBOLS <before> TYPE data.
    FIELD-SYMBOLS <after> TYPE data.
    DATA temp2 TYPE xsdboolean.
    " A value behind a data reference can come back with ANOTHER type: the
    " app created the reference anew (a table built at runtime, one column
    " more). The two are then not compared as values - tables of different
    " line types do not compare at all, which is a runtime error no CATCH
    " reaches, and two elementary types are converted first and can come
    " out equal. Another type is a change. Asked only where the type can
    " move at all: a reference in the attribute's path
    IF iv_name CS `->`
        AND /z2ui5/cl_ui5_util_context=>rtti_check_same_type( a = ir_before
                                                             b = ir_after ) = abap_false.
      result = abap_true.
      RETURN.
    ENDIF.
    " A late edit otherwise compares the entire unchanged prefix twice,
    " first here and then to collect cells. Keep native equality for
    " shared, unchanged tables and for changes away from the last row.
    IF iv_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table
        AND /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( ir_after ) = abap_true.
      ASSIGN ir_before->* TO <old>.
      ASSIGN ir_after->* TO <new>.
      lv_count = lines( <new> ).
      IF NOT ( lines( <old> ) <> lv_count ) AND lv_count >= 8.
        temp144 = sy-tabix.
        READ TABLE <old> INDEX lv_count ASSIGNING <temp143>.
        sy-tabix = temp144.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
      ENDIF.
      IF NOT ( lines( <old> ) <> lv_count ) AND lv_count >= 8.
        temp50 = sy-tabix.
        READ TABLE <new> INDEX lv_count ASSIGNING <temp49>.
        sy-tabix = temp50.
        IF sy-subrc <> 0.
          ASSERT 1 = 0.
        ENDIF.
      ENDIF.
      IF lines( <old> ) <> lv_count OR ( lv_count >= 8 AND <temp143> <> <temp49> ).
        result = abap_true.
        RETURN.
      ENDIF.
    ENDIF.
    ASSIGN ir_before->* TO <before>.
    ASSIGN ir_after->* TO <after>.
    temp2 = boolc( <before> <> <after> ).
    result = temp2.

  ENDMETHOD.

  METHOD main_snapshot.

    FIELD-SYMBOLS <val>  TYPE any.
    FIELD-SYMBOLS <copy> TYPE any.
    DATA ls_snapshot TYPE ty_s_snapshot.

    DATA temp145 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp145.
          DATA lr_ref TYPE REF TO data.
    LOOP AT mt_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE bind = abap_true
               AND type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
               AND type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.

      TRY.
          lr_ref = mo_model->attri_get_val_ref( lr_attri->name ).
        CATCH cx_root.
          CONTINUE.
      ENDTRY.

      CLEAR ls_snapshot.
      ls_snapshot-name = lr_attri->name.

      ASSIGN lr_ref->* TO <val>.
      CREATE DATA ls_snapshot-o_data LIKE <val>.
      ASSIGN ls_snapshot-o_data->* TO <copy>.
      <copy> = <val>.

      " a value that holds data references: what they point to - see
      " ty_s_snapshot
      " Scalar bindings and flat structures cannot contain references.
      IF ( lr_attri->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2
          OR lr_attri->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table
          OR lr_attri->type_kind IS INITIAL ) AND check_holds_reference( lr_ref ) = abap_true.
        snapshot_refs_collect( EXPORTING ir_val = lr_ref
                               CHANGING  ct_ref = ls_snapshot-t_ref ).
      ENDIF.
      INSERT ls_snapshot INTO TABLE result.

    ENDLOOP.

  ENDMETHOD.

  METHOD main_snapshot_changed.

    result = main_changes( snapshot )-changed.

  ENDMETHOD.

  METHOD main_changes.

    DATA lv_collect LIKE iv_collect.
    DATA lt_cells TYPE string_table.
    DATA temp146 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp146.
      DATA lr_snap TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out=>ty_s_snapshot.
      DATA lv_in_snapshot TYPE abap_bool.
      DATA temp3 TYPE xsdboolean.
          DATA lr_ref TYPE REF TO data.
        DATA temp147 LIKE sy-subrc.
        DATA temp148 LIKE sy-subrc.
          DATA lv_delta TYPE string.
            DATA temp149 LIKE LINE OF lt_cells.
    DATA temp150 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_changes-cells.
    lv_collect = iv_collect.

    LOOP AT mt_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE bind = abap_true
               AND type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
               AND type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.

      " A skipped root must not share a path with another binding.
      " Filters, embedded JSON and aliases can depend on other values.
      IF lv_collect = abap_true AND ( lr_attri->name_client <> |/{ lr_attri->name }|
          OR lr_attri->name CS `/` OR lr_attri->custom_filter IS BOUND
          OR lr_attri->check_json = abap_true OR lr_attri->name_ref IS NOT INITIAL ).
        lv_collect = abap_false.
        CLEAR result-skip.
      ENDIF.
      READ TABLE snapshot REFERENCE INTO lr_snap WITH TABLE KEY name = lr_attri->name.
      temp3 = boolc( sy-subrc = 0 ).
      lv_in_snapshot = temp3.
      TRY.
          lr_ref = mo_model->attri_get_val_ref( lr_attri->name ).
        CATCH cx_root.
          " A value that disappeared cannot be expressed as a SET.
          CLEAR result-skip.
          lv_collect = abap_false.
          IF lv_in_snapshot = abap_true.
            result-changed = abap_true.
            RETURN.
          ENDIF.
          CONTINUE.
      ENDTRY.
      IF lv_in_snapshot = abap_false.
        CLEAR result-skip.
        result-changed = abap_true.
        RETURN.
      ENDIF.

      IF values_differ( ir_before = lr_snap->o_data
                        ir_after  = lr_ref
                        iv_kind   = lr_attri->type_kind
                        iv_name   = lr_attri->name ) = abap_true OR ( lr_snap->t_ref IS NOT INITIAL
          AND snapshot_refs_changed( lr_snap->t_ref ) = abap_true ).
        result-changed = abap_true.
        IF lv_collect = abap_false.
          RETURN.
        ENDIF.
        " A submitted table may contain conversions made before the snapshot.
        " Echo that root in full, even if main changed a different column.
        IF iv_cells = abap_true AND lr_attri->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
          temp148 = sy-subrc.
          READ TABLE it_submitted WITH KEY table_line = lr_attri->name TRANSPORTING NO FIELDS.
          temp147 = sy-subrc.
          sy-subrc = temp148.
        ENDIF.
        IF iv_cells = abap_true AND lr_attri->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table
            AND NOT temp147 = 0. "#EC CI_SORTSEQ
          lv_delta = json_cells( ir_before = lr_snap->o_data
                                       ir_after  = lr_ref ).
          IF lv_delta IS NOT INITIAL.
            INSERT lr_attri->name INTO TABLE result-skip.
            temp149 = |"{ lr_attri->name }":{ lv_delta }|.
            INSERT temp149 INTO TABLE lt_cells.
          ENDIF.
        ENDIF.
      ELSEIF lv_collect = abap_true.
        INSERT lr_attri->name INTO TABLE result-skip.
      ENDIF.
    ENDLOOP.
    " A later binding can still invalidate the entire partial update.
    IF lv_collect = abap_true.
      temp150 = concat_lines_of( table = lt_cells
sep = `,` ).
    ELSE.
      CLEAR temp150.
    ENDIF.
    result-cells = temp150.
  ENDMETHOD.

  METHOD json_cells.

    " Only an index-stable shape with the same renderer as a full push.
    FIELD-SYMBOLS <old> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <new> TYPE STANDARD TABLE.
    DATA lt_set TYPE string_table.
    DATA lt_comp TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp.
    DATA temp151 LIKE LINE OF lt_comp.
    DATA lr_field LIKE REF TO temp151.
    DATA lv_limit TYPE i.
    FIELD-SYMBOLS <row> TYPE ANY.
      FIELD-SYMBOLS <prior> TYPE data.
      DATA lv_index LIKE sy-tabix.
      DATA lv_ok TYPE abap_bool.
      DATA lv_set TYPE string.

    IF /z2ui5/cl_ui5_util_context=>rtti_check_table_standard( ir_after ) = abap_false.
      RETURN.
    ENDIF.
    ASSIGN ir_before->* TO <old>.
    ASSIGN ir_after->* TO <new>.
    IF lines( <new> ) <> lines( <old> ) OR lines( <new> ) < 8.
      RETURN.
    ENDIF.
    lt_comp = flat_components( ir_after ).
    IF lt_comp IS INITIAL.
      RETURN.
    ENDIF.
    LOOP AT lt_comp REFERENCE INTO lr_field.
      IF lr_field->name CS `/`.
        RETURN.
      ENDIF.
    ENDLOOP.
    lv_limit = lines( <new> ) DIV 4.
    LOOP AT <new> ASSIGNING <row>.
      " A successful indexed read leaves sy-tabix at that very index.
      READ TABLE <old> INDEX sy-tabix ASSIGNING <prior>.
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
      IF <prior> = <row>.
        CONTINUE.
      ENDIF.
      lv_index = sy-tabix.
      json_changed_row( EXPORTING is_before = <prior>
                                  is_after  = <row>
                                  iv_index  = lv_index
                                  iv_limit  = lv_limit
                                  it_comp   = lt_comp
                        IMPORTING ev_ok     = lv_ok
                        CHANGING  ct_set    = lt_set ).
      IF lv_ok = abap_false.
        RETURN.
      ENDIF.
    ENDLOOP.
    IF lt_set IS NOT INITIAL.
      lv_set = concat_lines_of( table = lt_set
                                      sep   = `,` ).
      result = |\{"LENGTH":{ lines( <new> ) },"SET":[{ lv_set }]\}|.
    ENDIF.
  ENDMETHOD.

  METHOD json_changed_row.

    FIELD-SYMBOLS <before> TYPE any.
    FIELD-SYMBOLS <after> TYPE any.
    DATA temp152 LIKE LINE OF it_comp.
    DATA lr_field LIKE REF TO temp152.
      DATA lv_value TYPE string.
      DATA temp153 LIKE LINE OF ct_set.

    ev_ok = abap_false.
    LOOP AT it_comp REFERENCE INTO lr_field.
      ASSIGN COMPONENT lr_field->name OF STRUCTURE is_before TO <before>.
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
      ASSIGN COMPONENT lr_field->name OF STRUCTURE is_after TO <after>.
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
      IF <before> = <after>.
        CONTINUE.
      ENDIF.
      " Bound the extra work on bulk updates and reorders.
      IF lines( ct_set ) >= iv_limit OR lines( ct_set ) >= 128.
        RETURN.
      ENDIF.
      lv_value = json_cell( iv_cell = <after>
                                  iv_kind = lr_field->json_kind ).
      temp153 = |[{ iv_index - 1 },"{ lr_field->name }",{ lv_value }]|.
      INSERT temp153 INTO TABLE ct_set.
    ENDLOOP.
    ev_ok = abap_true.
  ENDMETHOD.

  METHOD check_holds_reference.

    FIELD-SYMBOLS <val>  TYPE any.
    FIELD-SYMBOLS <tab>  TYPE ANY TABLE.
    FIELD-SYMBOLS <comp> TYPE any.
    DATA lr_line TYPE REF TO data.
            DATA lt_comp TYPE abap_component_tab.
        DATA temp154 LIKE LINE OF lt_comp.
        DATA lr_comp LIKE REF TO temp154.
              DATA temp155 TYPE REF TO data.

    " the depth is a guard, not a limit anyone meets: every level is a
    " nested table or structure of the TYPE, and a type has no cycles
    ASSIGN ir_val->* TO <val>.
    IF <val> IS NOT ASSIGNED OR iv_depth > 32.
      RETURN.
    ENDIF.

    CASE /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> ).

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
        result = abap_true.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
        " Reuse the flat schema for snapshot, cell and whole-table paths.
        IF flat_components( ir_val ) IS NOT INITIAL.
          RETURN.
        ENDIF.
        " the line type, through an initial line - the rows are not read
        ASSIGN ir_val->* TO <tab>.
        CREATE DATA lr_line LIKE LINE OF <tab>.
        result = check_holds_reference( ir_val   = lr_line
                                        iv_depth = iv_depth + 1 ).

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
        " a DEEP structure - a flat one (struct1) holds no reference. Only
        " the components that can hold one are looked into
        TRY.
            lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( <val> ).
          CATCH cx_root.
            RETURN.
        ENDTRY.
        LOOP AT lt_comp REFERENCE INTO lr_comp.
          CASE lr_comp->type->type_kind.
            WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
              result = abap_true.
              RETURN.
            WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table
                OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
              UNASSIGN <comp>.
              ASSIGN COMPONENT lr_comp->name OF STRUCTURE <val> TO <comp>.
              IF <comp> IS NOT ASSIGNED.
                CONTINUE.
              ENDIF.
GET REFERENCE OF <comp> INTO temp155.
result = check_holds_reference( ir_val   = temp155
                                              iv_depth = iv_depth + 1 ).
              IF result = abap_true.
                RETURN.
              ENDIF.
          ENDCASE.
        ENDLOOP.

    ENDCASE.

  ENDMETHOD.

  METHOD snapshot_ref_components.

    FIELD-SYMBOLS <struct> TYPE any.
    FIELD-SYMBOLS <comp>   TYPE any.
        DATA lt_comp TYPE abap_component_tab.
    DATA temp156 LIKE LINE OF lt_comp.
    DATA lr_comp LIKE REF TO temp156.
      DATA temp157 TYPE REF TO data.

    ASSIGN ir_struct->* TO <struct>.
    IF <struct> IS NOT ASSIGNED
        OR /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <struct> )
           <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
      RETURN.
    ENDIF.

    TRY.
        lt_comp = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( <struct> ).
      CATCH cx_root.
        RETURN.
    ENDTRY.
    LOOP AT lt_comp REFERENCE INTO lr_comp.
      UNASSIGN <comp>.
      ASSIGN COMPONENT lr_comp->name OF STRUCTURE <struct> TO <comp>.
      IF <comp> IS NOT ASSIGNED.
        CONTINUE.
      ENDIF.
GET REFERENCE OF <comp> INTO temp157.
IF check_holds_reference( temp157 ) = abap_true.
        INSERT lr_comp->name INTO TABLE result.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD snapshot_refs_collect.

    FIELD-SYMBOLS <val>    TYPE any.
    FIELD-SYMBOLS <tab>    TYPE ANY TABLE.
    FIELD-SYMBOLS <row>    TYPE any.
    FIELD-SYMBOLS <target> TYPE any.
    FIELD-SYMBOLS <copy>   TYPE any.
    DATA lr_line   TYPE REF TO data.
    DATA ls_behind TYPE ty_s_snapshot_ref.
        DATA lt_name TYPE string_table.
            DATA temp158 TYPE REF TO data.
            DATA temp159 TYPE REF TO data.

    ASSIGN ir_val->* TO <val>.
    IF <val> IS NOT ASSIGNED OR iv_depth > 32.
      RETURN.
    ENDIF.

    CASE /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> ).

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
        ls_behind-o_ref = <val>.
        ASSIGN ls_behind-o_ref->* TO <target>.
        IF <target> IS NOT ASSIGNED.
          " initial, or pointing at what is gone: nothing behind it
          RETURN.
        ENDIF.
        CREATE DATA ls_behind-o_data LIKE <target>.
        ASSIGN ls_behind-o_data->* TO <copy>.
        <copy> = <target>.
        INSERT ls_behind INTO TABLE ct_ref.
        " ... and what the target holds in turn, after it
        IF check_holds_reference( ls_behind-o_ref ) = abap_true.
          snapshot_refs_collect( EXPORTING ir_val   = ls_behind-o_ref
                                           iv_depth = iv_depth + 1
                                 CHANGING  ct_ref   = ct_ref ).
        ENDIF.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
        " which components of a row can hold a reference is asked once,
        " on an initial line - the rows are read for those only
        ASSIGN ir_val->* TO <tab>.
        CREATE DATA lr_line LIKE LINE OF <tab>.
        IF check_holds_reference( lr_line ) = abap_false.
          RETURN.
        ENDIF.
        lt_name = snapshot_ref_components( lr_line ).
        LOOP AT <tab> ASSIGNING <row>.
          IF lt_name IS INITIAL.
            " the line itself is the reference, or a table of them
GET REFERENCE OF <row> INTO temp158.
snapshot_refs_collect( EXPORTING ir_val   = temp158
                                             iv_depth = iv_depth + 1
                                   CHANGING  ct_ref   = ct_ref ).
          ELSE.
GET REFERENCE OF <row> INTO temp159.
snapshot_refs_struct( EXPORTING ir_struct = temp159
                                            it_name   = lt_name
                                            iv_depth  = iv_depth + 1
                                  CHANGING  ct_ref    = ct_ref ).
          ENDIF.
        ENDLOOP.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
        snapshot_refs_struct( EXPORTING ir_struct = ir_val
                                        it_name   = snapshot_ref_components( ir_val )
                                        iv_depth  = iv_depth + 1
                              CHANGING  ct_ref    = ct_ref ).

    ENDCASE.

  ENDMETHOD.

  METHOD snapshot_refs_struct.

    FIELD-SYMBOLS <struct> TYPE any.
    FIELD-SYMBOLS <comp>   TYPE any.
    DATA lv_name LIKE LINE OF it_name.
      DATA temp160 TYPE REF TO data.

    ASSIGN ir_struct->* TO <struct>.
    IF <struct> IS NOT ASSIGNED.
      RETURN.
    ENDIF.

    LOOP AT it_name INTO lv_name.
      UNASSIGN <comp>.
      ASSIGN COMPONENT lv_name OF STRUCTURE <struct> TO <comp>.
      IF <comp> IS NOT ASSIGNED.
        CONTINUE.
      ENDIF.
GET REFERENCE OF <comp> INTO temp160.
snapshot_refs_collect( EXPORTING ir_val   = temp160
                                       iv_depth = iv_depth
                             CHANGING  ct_ref   = ct_ref ).
    ENDLOOP.

  ENDMETHOD.

  METHOD snapshot_refs_changed.

    FIELD-SYMBOLS <target> TYPE any.
    FIELD-SYMBOLS <copy>   TYPE any.

    DATA temp161 LIKE LINE OF it_ref.
    DATA lr_behind LIKE REF TO temp161.
    LOOP AT it_ref REFERENCE INTO lr_behind.
      UNASSIGN <target>.
      ASSIGN lr_behind->o_ref->* TO <target>.
      IF <target> IS NOT ASSIGNED.
        " what the reference pointed to is gone (a deleted table line)
        result = abap_true.
        RETURN.
      ENDIF.
      ASSIGN lr_behind->o_data->* TO <copy>.
      IF <target> <> <copy>.
        result = abap_true.
        RETURN.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD main_json_stringify.
        DATA temp162 TYPE REF TO /z2ui5/if_ui5_ajs.
        DATA li_ajson_result LIKE temp162.
        DATA li_ajson_default TYPE REF TO /z2ui5/if_ui5_ajs.
        DATA ls_fast TYPE ty_s_fast_state.
        DATA lt_json_path TYPE string_table.
        DATA temp163 LIKE LINE OF mt_attri->*.
        DATA lr_attri LIKE REF TO temp163.
          DATA temp164 LIKE sy-subrc.
              DATA lr_ref TYPE REF TO data.
          FIELD-SYMBOLS <val> TYPE data.
            DATA lv_taken TYPE abap_bool.
        DATA x TYPE REF TO cx_root.
    TRY.

        " the result instance itself carries the upper-case mapping, so the
        " common path below can convert an attribute straight into it - one
        " ABAP->node conversion instead of a conversion into a scratch
        " instance plus a node-by-node copy with per-node path rebasing
        " (lcl_abap_to_json=>convert_ajson). Component names come out the
        " same either way; the path leaf (name_client) is upper case by
        " construction (attribute names come from RTTI), so the mapping is
        " a no-op on it
        temp162 ?= /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
        li_ajson_result = temp162.
        " the scratch instance for a filtered attribute - created when the
        " first such attribute asks for it

        " the fast path (json_fast_set): a bound table of flat rows is
        " written as text directly and spliced into the stringified tree
        " afterwards - its tokens and their JSON live here
        lt_json_path = json_bound_paths( ).

        LOOP AT mt_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
             WHERE bind = abap_true
                   AND type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
                   AND type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.

          IF it_skip IS NOT INITIAL.
            READ TABLE it_skip WITH KEY table_line = lr_attri->name TRANSPORTING NO FIELDS.
            temp164 = sy-subrc.
          ENDIF.
          IF it_skip IS NOT INITIAL AND temp164 = 0. "#EC CI_SORTSEQ
            CONTINUE.
          ENDIF.
          TRY.
              lr_ref = mo_model->attri_get_val_ref( lr_attri->name ).
            CATCH cx_root.
              CONTINUE.
          ENDTRY.

          ASSIGN lr_ref->* TO <val>.

          " _bind( json = abap_true ): the ABAP string already CONTAINS JSON, so
          " it is parsed and spliced in as a node. Serialized as a value it
          " would arrive quoted, which is a different thing for a control
          " property that must receive an OBJECT - and no typed ABAP value can
          " be that object (a sap.ui.integration Card manifest has keys like
          " `sap.app`, which are not valid ABAP field names). The parse also
          " decides the failure mode: an unparseable string raises here instead
          " of emitting broken JSON the frontend would choke on. No mapper runs
          " over it - the keys are the payload's own and must survive verbatim
          " (an ajson value is copied node for node, the result's mapping does
          " not touch it)
          IF lr_attri->check_json = abap_true.
            json_bind_set( io_result = li_ajson_result
                           iv_path   = lr_attri->name_client
                           iv_json   = <val> ).
            CONTINUE.
          ENDIF.

          " a filter is attached to an ajson INSTANCE, so an attribute bound
          " with omit_initial keeps the scratch-instance detour the direct set
          " cannot express: convert into the scratch, filter, copy into the
          " result. The filter is always the framework's own - _bind( )
          " takes no app-supplied mapper or filter
          IF lr_attri->custom_filter IS BOUND.
            json_custom_set( EXPORTING ir_attri   = lr_attri
                                       ir_ref     = lr_ref
                                       io_result  = li_ajson_result
                             CHANGING  ci_default = li_ajson_default
                                       cs_fast    = ls_fast ).
            CONTINUE.
          ENDIF.

          " the two token roads - the fast path, then the namespaced one
          IF check_json_token_path( ir_attri     = lr_attri
                                    it_json_path = lt_json_path ) = abap_true.
            json_fast_set( EXPORTING ir_ref    = lr_ref
                                     ir_attri  = lr_attri
                                     io_result = li_ajson_result
                           IMPORTING ev_taken  = lv_taken
                           CHANGING  cs_fast   = ls_fast ).
            IF lv_taken = abap_true.
              CONTINUE.
            ENDIF.

            json_ns_set( EXPORTING ir_ref    = lr_ref
                                   ir_attri  = lr_attri
                                   io_result = li_ajson_result
                         IMPORTING ev_taken  = lv_taken
                         CHANGING  cs_fast   = ls_fast ).
            IF lv_taken = abap_true.
              CONTINUE.
            ENDIF.
          ENDIF.

          li_ajson_result->set( iv_ignore_empty = abap_false
                             iv_path            = lr_attri->name_client
                             iv_val             = <val> ).
          json_quote_lossy_attri( io_json  = li_ajson_result
                                  iv_path  = lr_attri->name_client
                                  ir_attri = lr_attri
                                  ir_ref   = lr_ref ).
        ENDLOOP.

        json_fast_check( EXPORTING io_result = li_ajson_result
                         CHANGING  cs_fast   = ls_fast ).

        result = li_ajson_result->stringify( ).
        IF result IS INITIAL.
          result = `{}`.
        ENDIF.

        json_fast_splice( EXPORTING is_fast = ls_fast
                          CHANGING  cv_json = result ).

      CATCH cx_root INTO x.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = x.
    ENDTRY.
  ENDMETHOD.

  METHOD json_custom_set.
    DATA ajson LIKE ci_default.
    FIELD-SYMBOLS <val> TYPE any.

    IF ci_default IS NOT BOUND.
      ci_default = /z2ui5/cl_ui5_ajs=>create_empty(
                       ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    ENDIF.
    ajson = ci_default.

    ASSIGN ir_ref->* TO <val>.
    ajson->set( iv_ignore_empty = abap_false
                iv_path         = `/`
                iv_val          = <val> ).

    ajson = ajson->filter( ir_attri->custom_filter ).
    " a wide number is quoted on this road as on every other one - a node
    " the filter dropped answers an empty node type and is skipped
    json_quote_lossy_attri( io_json  = ajson
                            iv_path  = ``
                            ir_attri = ir_attri
                            ir_ref   = ir_ref ).

    " the filter keeps the upper-case names, so a namespaced component is
    " grouped like on every other road (json_ns_text)
    IF find( val = ir_attri->name_client
             sub = `//` ) < 0
        AND /z2ui5/cl_ui5_util_context=>rtti_check_namespaced( ir_ref ) = abap_true.
      json_fast_token( EXPORTING iv_json   = json_ns_text( ajson->mt_json_tree )
                                 iv_path   = ir_attri->name_client
                                 io_result = io_result
                       CHANGING  cs_fast   = cs_fast ).
      RETURN.
    ENDIF.

    io_result->set( iv_path = ir_attri->name_client
                    iv_val  = ajson ).

  ENDMETHOD.

  METHOD check_json_token_path.
      DATA lv_below TYPE string.
      DATA lv_json_path LIKE LINE OF it_json_path.

    " the kind first: asked for every bound attribute of every document,
    " and most of them are elementary - no text has to be searched and no
    " path built to say no to those
    IF ir_attri->type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table
        AND ir_attri->type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
        AND ir_attri->type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
      RETURN.
    ENDIF.
    " a path with an empty segment (`/MS_ROW//ABC/FIELD`, the client name
    " a namespaced component had before z2ui5_cl_ui5_srv_bind=>get_client_name
    " collapsed it - a draft of a session started then still carries it):
    " ajson creates the parents segment by segment but files the node under
    " the path as written, which no parent walks, so a token there never
    " reaches the document. The general road writes what it always wrote
    IF find( val = ir_attri->name_client
             sub = `//` ) >= 0.
      RETURN.
    ENDIF.
    " an attribute bound with json = abap_true BELOW this one - a component
    " of the structure, bound on its own - is set into the tree after it,
    " as a parsed node under this one's path. A token there is a string
    " node, which has no place for a member: the stringify writes the token
    " alone, the splice the structure's own JSON, and the component arrives
    " as the quoted string that binding exists to avoid. On the general
    " road the structure is an object and the later set replaces its member
    IF it_json_path IS NOT INITIAL.
      lv_below = |{ ir_attri->name_client }/|.
      LOOP AT it_json_path INTO lv_json_path.
        IF find( val = lv_json_path
                 sub = lv_below ) = 0.
          RETURN.
        ENDIF.
      ENDLOOP.
    ENDIF.
    result = abap_true.

  ENDMETHOD.

  METHOD json_bound_paths.

    DATA temp165 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp165.
    LOOP AT mt_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE bind = abap_true AND check_json = abap_true.
      INSERT lr_attri->name_client INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD json_fast_set.
    DATA lv_json TYPE string.

    ev_taken = abap_false.
    lv_json = attri_json_fast( ir_ref ).
    IF lv_json IS INITIAL.
      RETURN.
    ENDIF.

    json_fast_token( EXPORTING iv_json   = lv_json
                               iv_path   = ir_attri->name_client
                               io_result = io_result
                     CHANGING  cs_fast   = cs_fast ).
    ev_taken = abap_true.

  ENDMETHOD.

  METHOD json_fast_token.
    DATA temp166 TYPE ty_s_fast.
    DATA ls_token LIKE temp166.

    " The tree keeps deciding the shape of the document - the order of the
    " keys, a dissolved structure's nesting (/MS/T is an object MS around
    " T) - so the attribute goes into it as a string node holding a token
    " nobody else can hold (a uuid of this call plus a counter), and the
    " token's quoted text is replaced by the JSON once the tree is text
    " (json_fast_splice)
    IF cs_fast-uuid IS INITIAL.
      cs_fast-uuid = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    ENDIF.
    CLEAR temp166.
    temp166-token = |z2ui5-fast-{ cs_fast-uuid }-{ lines( cs_fast-t_token ) + 1 }|.
    temp166-json = iv_json.
    temp166-path = iv_path.
    ls_token = temp166.
    INSERT ls_token INTO TABLE cs_fast-t_token.
    io_result->set( iv_path = iv_path
                    iv_val  = ls_token-token ).

  ENDMETHOD.

  METHOD json_ns_set.
    FIELD-SYMBOLS <val> TYPE any.
    DATA temp167 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA li_scratch LIKE temp167.

    ev_taken = abap_false.
    " the common value has no namespaced component anywhere and is set
    " into the result directly - the scratch tree below
    " is only paid for the value that needs it
    IF /z2ui5/cl_ui5_util_context=>rtti_check_namespaced( ir_ref ) = abap_false.
      RETURN.
    ENDIF.

    ASSIGN ir_ref->* TO <val>.
    " the scratch is the result's twin - the same mapping, the same
    " options - so every node is the one the result would have held
    temp167 ?= /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_scratch = temp167.
    li_scratch->set( iv_ignore_empty = abap_false
                     iv_path         = `/`
                     iv_val          = <val> ).
    json_quote_lossy_attri( io_json  = li_scratch
                            iv_path  = ``
                            ir_attri = ir_attri
                            ir_ref   = ir_ref ).
    json_fast_token( EXPORTING iv_json   = json_ns_text( li_scratch->mt_json_tree )
                               iv_path   = ir_attri->name_client
                               io_result = io_result
                     CHANGING  cs_fast   = cs_fast ).
    ev_taken = abap_true.

  ENDMETHOD.

  METHOD json_ns_text.

    DATA lt_buffer TYPE string_table.
    DATA ls_root TYPE /z2ui5/if_ui5_ajs_types=>ty_node.
    READ TABLE it_tree INTO ls_root WITH TABLE KEY path = `` name = ``.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    json_ns_node( EXPORTING it_tree   = it_tree
                            is_node   = ls_root
                  CHANGING  ct_buffer = lt_buffer ).
    result = concat_lines_of( lt_buffer ).

  ENDMETHOD.

  METHOD json_ns_node.
        DATA lv_path TYPE string.
        DATA lv_first LIKE abap_true.
        DATA ls_item LIKE LINE OF it_tree.
        DATA temp168 LIKE LINE OF ct_buffer.

    " ajson's own serializer, compact (lcl_json_serializer): an array by
    " index, an object by name, a string escaped as the fast path escapes
    " it (json_row - the same bytes as ajson's escape_string)
    CASE is_node-type.
      WHEN /z2ui5/if_ui5_ajs_types=>node_type-array.
        INSERT `[` INTO TABLE ct_buffer.
        lv_path = |{ is_node-path }{ is_node-name }/|.
        lv_first = abap_true.
        LOOP AT it_tree INTO ls_item USING KEY array_index WHERE path = lv_path.
          IF lv_first = abap_false.
            INSERT `,` INTO TABLE ct_buffer.
          ENDIF.
          lv_first = abap_false.
          json_ns_node( EXPORTING it_tree   = it_tree
                                  is_node   = ls_item
                        CHANGING  ct_buffer = ct_buffer ).
        ENDLOOP.
        INSERT `]` INTO TABLE ct_buffer.
      WHEN /z2ui5/if_ui5_ajs_types=>node_type-object.
        INSERT `{` INTO TABLE ct_buffer.
        json_ns_object( EXPORTING it_tree   = it_tree
                                  iv_path   = |{ is_node-path }{ is_node-name }/|
                        CHANGING  ct_buffer = ct_buffer ).
        INSERT `}` INTO TABLE ct_buffer.
      WHEN /z2ui5/if_ui5_ajs_types=>node_type-string.
        temp168 = |"{ /z2ui5/cl_ui5_util_context=>c_escape_json( is_node-value ) }"|.
        INSERT temp168 INTO TABLE ct_buffer.
      WHEN /z2ui5/if_ui5_ajs_types=>node_type-null.
        INSERT `null` INTO TABLE ct_buffer.
      WHEN OTHERS.
        " number and boolean: the text as ajson holds it
        INSERT is_node-value INTO TABLE ct_buffer.
    ENDCASE.

  ENDMETHOD.

  METHOD json_ns_object.

    DATA lv_group TYPE string.
    DATA lv_first TYPE abap_bool VALUE abap_true.

    DATA lt_member TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_ns_member.
    DATA temp169 LIKE LINE OF lt_member.
    DATA lr_member LIKE REF TO temp169.
        DATA temp170 LIKE LINE OF ct_buffer.
        DATA temp171 LIKE LINE OF ct_buffer.
        DATA temp172 LIKE LINE OF ct_buffer.
    lt_member = json_ns_object_members( it_tree = it_tree
                                              iv_path = iv_path ).
    LOOP AT lt_member REFERENCE INTO lr_member.
      " the members are sorted by key and sub, so a namespace's members
      " follow each other and its object closes at the first other key
      IF lv_group IS NOT INITIAL AND lr_member->key <> lv_group.
        INSERT `}` INTO TABLE ct_buffer.
        CLEAR lv_group.
      ENDIF.
      IF lv_first = abap_false.
        INSERT `,` INTO TABLE ct_buffer.
      ENDIF.
      lv_first = abap_false.
      IF lr_member->sub IS INITIAL.
        temp170 = |"{ lr_member->key }":|.
        INSERT temp170 INTO TABLE ct_buffer.
      ELSEIF lr_member->key = lv_group.
        temp171 = |"{ lr_member->sub }":|.
        INSERT temp171 INTO TABLE ct_buffer.
      ELSE.
        lv_group = lr_member->key.
        temp172 = |"{ lr_member->key }":\{"{ lr_member->sub }":|.
        INSERT temp172 INTO TABLE ct_buffer.
      ENDIF.
      json_ns_node( EXPORTING it_tree   = it_tree
                              is_node   = lr_member->node
                    CHANGING  ct_buffer = ct_buffer ).
    ENDLOOP.
    IF lv_group IS NOT INITIAL.
      INSERT `}` INTO TABLE ct_buffer.
    ENDIF.

  ENDMETHOD.

  METHOD json_ns_object_members.

    " the members as ajson orders them - by name, the primary key - with a
    " namespaced one filed under its namespace
    DATA ls_node LIKE LINE OF it_tree.
      DATA ls_member TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_ns_member.
    LOOP AT it_tree INTO ls_node WHERE path = iv_path. "#EC CI_SORTSEQ
      ls_member = ns_member( ls_node-name ).
      ls_member-node = ls_node.
      INSERT ls_member INTO TABLE result.
    ENDLOOP.
    ns_members_order( CHANGING ct_member = result ).

  ENDMETHOD.

  METHOD ns_member.

    DATA lv_ns TYPE string.
    DATA lv_field TYPE string.
    /z2ui5/cl_ui5_srv_model=>ns_split( EXPORTING iv_name = iv_name
              IMPORTING ev_ns                           = lv_ns
                        ev_field                        = lv_field ).
    result-name = iv_name.
    IF lv_ns IS INITIAL.
      result-key = iv_name.
    ELSE.
      result-key = lv_ns.
      result-sub = lv_field.
    ENDIF.

  ENDMETHOD.

  METHOD ns_members_order.

    " Each namespace can shadow just one plain member. Delete it once
    " even when many columns belong to the same namespace.
    TYPES temp1 TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.
DATA lt_ns TYPE temp1.

    DATA temp173 LIKE LINE OF ct_member.
    DATA lr_member LIKE REF TO temp173.
    DATA lv_ns LIKE LINE OF lt_ns.
    LOOP AT ct_member REFERENCE INTO lr_member WHERE sub IS NOT INITIAL. "#EC CI_SORTSEQ
      INSERT lr_member->key INTO TABLE lt_ns.
    ENDLOOP.
    IF lt_ns IS INITIAL.
      RETURN.
    ENDIF.
    LOOP AT lt_ns INTO lv_ns.
      DELETE ct_member WHERE key = lv_ns AND sub IS INITIAL. "#EC CI_SORTSEQ
    ENDLOOP.
    SORT ct_member BY key sub.

  ENDMETHOD.

  METHOD json_fast_check.

    " A token is in the document when its node is still there and every
    " node above it is an object or an array the stringify walks into. It
    " is not when a LATER attribute of the loop was set at the same path or
    " above it - two attributes whose client names meet (a field `ABC` next
    " to a namespaced `/ABC/FIELD` of the same row, both below
    " `/MS_ROW/ABC`): the later set replaced the subtree, token and all.
    " The general road loses that value exactly the same way, so the token
    " is marked lost and the document is what the tree alone writes - not
    " the internal error, which stays for a token the tree should have
    " written and did not (json_fast_splice)
    DATA lt_segment TYPE string_table.
    DATA lv_path    TYPE string.

    DATA temp174 LIKE LINE OF cs_fast-t_token.
    DATA lr_fast LIKE REF TO temp174.
      DATA lv_last TYPE i.
      DATA lv_segment LIKE LINE OF lt_segment.
        DATA lv_type TYPE /z2ui5/if_ui5_ajs_types=>ty_node_type.
    LOOP AT cs_fast-t_token REFERENCE INTO lr_fast.
      IF io_result->get_string( lr_fast->path ) <> lr_fast->token.
        lr_fast->lost = abap_true.
        CONTINUE.
      ENDIF.
      SPLIT lr_fast->path AT `/` INTO TABLE lt_segment.
      DELETE lt_segment WHERE table_line IS INITIAL.
      " the parents only - the last segment is the token's own node
      lv_last = lines( lt_segment ).
      DELETE lt_segment INDEX lv_last.
      CLEAR lv_path.
      LOOP AT lt_segment INTO lv_segment.
        lv_path = |{ lv_path }/{ lv_segment }|.
        lv_type = io_result->get_node_type( lv_path ).
        IF lv_type <> /z2ui5/if_ui5_ajs_types=>node_type-object
            AND lv_type <> /z2ui5/if_ui5_ajs_types=>node_type-array.
          lr_fast->lost = abap_true.
          EXIT.
        ENDIF.
      ENDLOOP.
    ENDLOOP.

  ENDMETHOD.

  METHOD json_fast_splice.
    DATA lt_piece TYPE string_table.
    FIELD-SYMBOLS <fast> TYPE ty_s_fast.
    TYPES temp2 TYPE SORTED TABLE OF i WITH UNIQUE KEY table_line.
DATA lt_used TYPE temp2.
    DATA lv_index TYPE i.
    DATA lv_start TYPE string.
    DATA lv_start_len TYPE i.
    DATA lv_pos TYPE i.
    DATA lv_found TYPE i.
      DATA lv_off TYPE i.
      DATA lv_num_off TYPE i.
      DATA lv_end TYPE i.
      DATA temp1 TYPE string.
    DATA lv_expected TYPE i.
    DATA temp50 TYPE string.

    " ONE pass over the document: every token is located from where the
    " previous one ended, the text between them and the JSON each stands for
    " are collected, and the document is built by one concatenation. It used
    " to be one find( ) from offset 0 and one rebuilt copy of the WHOLE
    " model per token - a view of ten bound tables copied its model ten
    " times, each search running over the rows spliced in before it.
    " The scan looks for what every token of this call starts with (the
    " quote and the uuid) and reads the token's number behind it, so it
    " does not depend on the tree writing the tokens in the order they were
    " set: the tree sorts by path, the tokens are numbered in the order of
    " the attribute table. The text already spliced in is never searched
    " again, so a bound value that happens to look like a token stays a
    " value.
    " By offset, not with replace( ): the transpiled runtime reads a `$` in
    " a replacement text as a pattern (abap-check, section 4), and a bound
    " value may well carry one
    IF is_fast-t_token IS INITIAL.
      RETURN.
    ENDIF.

    lv_start = |"z2ui5-fast-{ is_fast-uuid }-|.
    lv_start_len = strlen( lv_start ).
    lv_pos = 0.
    lv_found = 0.

    DO.
      lv_off = find( val = cv_json
                           sub = lv_start
                           off = lv_pos ).
      IF lv_off < 0.
        EXIT.
      ENDIF.
      lv_num_off = lv_off + lv_start_len.
      lv_end = find( val = cv_json
                           sub = `"`
                           off = lv_num_off ).
      IF lv_end < 0.
        EXIT.
      ENDIF.
      " the number is the token's line in t_token (json_fast_token) - the
      " characters are this call's own, so the conversion cannot fail on
      " anything an app bound
      lv_index = substring( val = cv_json
                            off = lv_num_off
                            len = lv_end - lv_num_off ).
      UNASSIGN <fast>.
      READ TABLE is_fast-t_token INDEX lv_index ASSIGNING <fast>.
      IF <fast> IS NOT ASSIGNED.
        EXIT.
      ENDIF.
      " a token json_fast_check found unreachable, in the document after
      " all - the check and the tree disagree, counted as lost below
      IF <fast>-lost = abap_true.
        lv_found = -1.
        EXIT.
      ENDIF.
      INSERT lv_index INTO TABLE lt_used.
      IF sy-subrc <> 0.
        " the same token a second time - counted as lost below
        lv_found = -1.
        EXIT.
      ENDIF.
      " never empty: a token is a member's value, so the document has at
      " least `{"NAME":` before the first one and `,"NAME":` between two
      temp1 = substring( val = cv_json off = lv_pos len = lv_off - lv_pos ).
      INSERT temp1 INTO TABLE lt_piece.
      INSERT <fast>-json INTO TABLE lt_piece.
      lv_pos = lv_end + 1.
      lv_found = lv_found + 1.
    ENDDO.

    " every token exactly once - a token the tree did not write, or wrote
    " twice, is a document with a table missing, and that must be loud.
    " Not counted: the tokens json_fast_check marked lost - a later
    " attribute replaced them, as it replaces the general road's value
    lv_expected = 0.
    LOOP AT is_fast-t_token TRANSPORTING NO FIELDS WHERE lost = abap_false. "#EC CI_SORTSEQ
      lv_expected = lv_expected + 1.
    ENDLOOP.
    IF lv_expected <> lv_found.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = |MODEL_FAST_PATH_TOKEN_LOST - internal error while serializing a bound table: a cell placeholder is | &&
                |missing from the document. This is a framework defect, not an app error - please report it|.
    ENDIF.

    " what follows the last token - at least the closing brace
    temp50 = substring( val = cv_json off = lv_pos ).
    INSERT temp50 INTO TABLE lt_piece.
    cv_json = concat_lines_of( lt_piece ).

  ENDMETHOD.

  METHOD attri_json_fast.

    FIELD-SYMBOLS <val> TYPE any.
    FIELD-SYMBOLS <tab> TYPE ANY TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA lt_comp TYPE /z2ui5/cl_ui5_util_context=>ty_t_flat_comp.
    DATA lt_member TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_ns_member.
    DATA lt_row TYPE string_table.

    " A table of ANY kind: the rows of a sorted or a hashed table are
    " written in the order LOOP reads them, which is the order ajson writes
    " them in - and the utility answers the row type of a table whatever
    " its kind, so the reference is asked as it is
    ASSIGN ir_ref->* TO <val>.
    IF <val> IS NOT ASSIGNED.
      RETURN.
    ENDIF.

    lt_comp = flat_components( ir_ref ).
    IF lines( lt_comp ) = 0.
      RETURN.
    ENDIF.
    " ajson writes an object's members in the order of its node table,
    " whose key is the name - the component order of the structure does
    " not show in the text
    SORT lt_comp BY name.
    " a column with a namespace (`/ABC/FIELD`) is written below an object
    " of its namespace, as json_ns_text writes it on the general road - so
    " a row template can bind it relatively. Every other row keeps the
    " text it always had
    lt_member = json_ns_members( lt_comp ).

    IF /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> )
       <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
      " the flat structure itself
      result = json_row( is_row    = <val>
                         it_member = lt_member ).
      RETURN.
    ENDIF.

    ASSIGN ir_ref->* TO <tab>.
    LOOP AT <tab> ASSIGNING <row>.
      INSERT json_row( is_row    = <row>
                       it_member = lt_member ) INTO TABLE lt_row.
    ENDLOOP.
    result = |[{ concat_lines_of( table = lt_row
                                  sep   = `,` ) }]|.

  ENDMETHOD.

  METHOD json_cell.
        DATA temp175 TYPE string.
        DATA temp176 TYPE string.
        DATA temp177 TYPE string.

    " the one rendering ajson uses for every elementary value: the string
    " template, which decides the sign, the decimals and the exponent by
    " the type of the cell - and the raw digits of a date or a time,
    " which ajson's format_date / format_time (the model's instance is
    " created with format_datetime) write as ISO text, empty when initial
    result = |{ iv_cell }|.
    CASE iv_kind.
      WHEN `S`.
        " Keep the empty string and ordinary text on the same path.
        " The character set matches c_escape_json (see string_cells).
        IF result NA |"\\\t\n\r|.
          result = |"{ result }"|.
        ELSE.
          result = |"{ /z2ui5/cl_ui5_util_context=>c_escape_json( result ) }"|.
        ENDIF.
      WHEN `D`.
        IF iv_cell IS INITIAL.
          temp175 = `""`.
        ELSE.
          temp175 = |"{ result(4) }-{ result+4(2) }-{ result+6(2) }"|.
        ENDIF.
        result = temp175.
      WHEN `T`.
        IF iv_cell IS INITIAL.
          temp176 = `""`.
        ELSE.
          temp176 = |"{ result(2) }:{ result+2(2) }:{ result+4(2) }"|.
        ENDIF.
        result = temp176.
      WHEN `B`.
        IF iv_cell IS NOT INITIAL.
          temp177 = `true`.
        ELSE.
          temp177 = `false`.
        ENDIF.
        result = temp177.
      WHEN `U`.
        " a packed field typed timestamp or timestampl: ajson's
        " format_timestamp / format_timestampl, an ISO instant in UTC -
        " never empty, an initial one is 0000-00-00T00:00:00Z. Nothing
        " to escape: digits and the punctuation of the format
        result = |"{ /z2ui5/cl_ui5_util_context=>time_get_iso_by_stamp( iv_cell ) }"|.
      WHEN `L`.
        result = |"{ /z2ui5/cl_ui5_util_context=>time_get_iso_by_stampl( iv_cell ) }"|.
      WHEN `P`.
        " a wide number with more digits than a double keeps - see
        " json_number_lossy. Digits, a sign and a point: nothing to escape
        IF json_number_lossy( result ) = abap_true.
          result = |"{ result }"|.
        ENDIF.
    ENDCASE.

  ENDMETHOD.

  METHOD json_number_lossy.
    DATA lv_digits TYPE string.
    DATA lv_exp TYPE i.
    DATA temp4 TYPE xsdboolean.

    " A browser parses a JSON number into a double, which keeps 15
    " significant digits for sure - any decimal text of at most 15 comes
    " back from JSON.stringify unchanged, a longer one is rounded: a
    " TZNTSTMPL 20240115123045.1234567 comes back as 20240115123045.125, an
    " int8 9007199254740993 as ...992. Undetected, such a number is rewritten
    " with the next edit of any sibling field (an edit below an attribute
    " sends it whole), with no trace. Counted on the digits alone: the sign, the
    " point, an exponent and the zeros in front of the first and behind the
    " last significant one carry no precision
    IF strlen( iv_text ) <= 15.
      RETURN.
    ENDIF.
    lv_digits = to_upper( iv_text ).
    lv_exp = find( val = lv_digits
                         sub = `E` ).
    IF lv_exp >= 0.
      lv_digits = substring( val = lv_digits
                             len = lv_exp ).
    ENDIF.
    lv_digits = replace( val  = lv_digits
                         sub  = `-`
                         with = ``
                         occ  = 0 ).
    lv_digits = replace( val  = lv_digits
                         sub  = `.`
                         with = ``
                         occ  = 0 ).
    lv_digits = shift_left( val = lv_digits
                            sub = `0` ).
    lv_digits = shift_right( val = lv_digits
                             sub = `0` ).
    temp4 = boolc( strlen( lv_digits ) > 15 ).
    result = temp4.

  ENDMETHOD.

  METHOD json_quote_lossy_attri.

    " the general road and the namespaced one write a number as ajson
    " does, unquoted - a wide one (rtti_check_wide_number) is quoted here
    " when its digits need it (json_number_lossy), as json_cell quotes it on
    " the fast road. The inbound reads the string losslessly (the cells by
    " get_string, a whole value by to_abap( ), which assigns the text).
    " Asked by the attribute's type kind first: a scalar is one keyed
    " read, a structure or a table is walked only when its type holds a
    " wide number at all - the common price is a packed of 8 bytes and
    " never is one
    CASE ir_attri->type_kind.
      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
          OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2
          OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
        IF /z2ui5/cl_ui5_util_context=>rtti_check_wide_numbers( ir_ref ) = abap_false.
          RETURN.
        ENDIF.
      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
          OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.
        RETURN.
    ENDCASE.
    json_quote_lossy( io_json = io_json
                      iv_path = iv_path
                      ir_ref  = ir_ref ).

  ENDMETHOD.

  METHOD json_quote_lossy.

    FIELD-SYMBOLS <val>  TYPE any.
    FIELD-SYMBOLS <comp> TYPE any.
    FIELD-SYMBOLS <tab>  TYPE ANY TABLE.
    DATA lv_name TYPE string.
    DATA lv_index TYPE i.
        DATA lv_number TYPE string.
        DATA lv_kind TYPE string.
        DATA lt_member TYPE string_table.
        DATA lv_member LIKE LINE OF lt_member.
          DATA temp178 TYPE REF TO data.
        FIELD-SYMBOLS <row> TYPE ANY.
          DATA temp179 TYPE REF TO data.
    ASSIGN ir_ref->* TO <val>.

    CASE io_json->get_node_type( iv_path ).

      WHEN /z2ui5/if_ui5_ajs_types=>node_type-number.
        " the only number with that many digits that is no wide one is a
        " float - a double already, it survives the browser as it is
        IF /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> )
            = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_float.
          RETURN.
        ENDIF.
        lv_number = io_json->get( iv_path ).
        IF json_number_lossy( lv_number ) = abap_true.
          io_json->set_string( iv_path = iv_path
                               iv_val  = lv_number ).
        ENDIF.

      WHEN /z2ui5/if_ui5_ajs_types=>node_type-object.
        " a structure - and not the target of a reference, which ajson
        " writes in its place: references are not followed, like
        " rtti_check_wide_numbers does not follow them
        lv_kind = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> ).
        IF lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
            AND lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
          RETURN.
        ENDIF.
        lt_member = io_json->members( iv_path ).
        LOOP AT lt_member INTO lv_member.
          " a member named with a namespace (`/ABC/FIELD`) is no path ajson
          " can address - left as it is
          lv_name = to_upper( lv_member ).
          ASSIGN COMPONENT lv_name OF STRUCTURE <val> TO <comp>.
          IF sy-subrc <> 0 OR find( val = lv_member
                                    sub = `/` ) >= 0.
            CONTINUE.
          ENDIF.
GET REFERENCE OF <comp> INTO temp178.
json_quote_lossy( io_json = io_json
                            iv_path = |{ iv_path }/{ lv_member }|
                            ir_ref  = temp178 ).
        ENDLOOP.

      WHEN /z2ui5/if_ui5_ajs_types=>node_type-array.
        IF /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <val> )
            <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
          RETURN.
        ENDIF.
        " ajson numbers the items in the order the table is read, from 1 -
        " counted here: sy-tabix is 0 in a LOOP over a hashed table, and
        " every row of one was looked up at /0, which does not exist
        ASSIGN ir_ref->* TO <tab>.
        lv_index = 0.
        LOOP AT <tab> ASSIGNING <row>.
          lv_index = lv_index + 1.
GET REFERENCE OF <row> INTO temp179.
json_quote_lossy( io_json = io_json
                            iv_path = |{ iv_path }/{ lv_index }|
                            ir_ref  = temp179 ).
        ENDLOOP.

    ENDCASE.

  ENDMETHOD.

  METHOD json_ns_members.

    DATA temp180 LIKE LINE OF it_comp.
    DATA lr_comp LIKE REF TO temp180.
      DATA ls_member TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_ns_member.
    LOOP AT it_comp REFERENCE INTO lr_comp.
      ls_member = ns_member( lr_comp->name ).
      ls_member-json_kind = lr_comp->json_kind.
      INSERT ls_member INTO TABLE result.
    ENDLOOP.
    " the rule of json_ns_object: a column named like a namespace of its
    " neighbours gives way to the namespace object
    ns_members_order( CHANGING ct_member = result ).

  ENDMETHOD.

  METHOD json_row.

    FIELD-SYMBOLS <cell> TYPE any.
    DATA lt_member TYPE string_table.
    DATA lt_inner  TYPE string_table.
    DATA lv_group  TYPE string.

    DATA temp181 LIKE LINE OF it_member.
    DATA lr_member LIKE REF TO temp181.
      DATA lv_text TYPE string.
        DATA temp182 LIKE LINE OF lt_member.
        DATA temp183 LIKE LINE OF lt_member.
        DATA temp184 LIKE LINE OF lt_inner.
      DATA temp185 LIKE LINE OF lt_member.
    LOOP AT it_member REFERENCE INTO lr_member.
      ASSIGN COMPONENT lr_member->name OF STRUCTURE is_row TO <cell>.
      IF sy-subrc <> 0.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = |MODEL_FAST_PATH_COMPONENT_LOST - internal error while serializing a bound table: column | &&
                  |'{ lr_member->name }' is missing from its own row. This is a framework defect, not an app error - please report it|.
      ENDIF.
      lv_text = json_cell( iv_cell = <cell>
                                 iv_kind = lr_member->json_kind ).
      " the members are sorted by key and sub, so a namespace's columns
      " follow each other and its object closes at the first other key
      IF lv_group IS NOT INITIAL AND lr_member->key <> lv_group.
        temp182 = |"{ lv_group }":\{{ concat_lines_of( table = lt_inner
sep = `,` ) }\}|.
        INSERT temp182 INTO TABLE lt_member.
        CLEAR: lv_group, lt_inner.
      ENDIF.
      IF lr_member->sub IS INITIAL.
        temp183 = |"{ lr_member->key }":{ lv_text }|.
        INSERT temp183 INTO TABLE lt_member.
      ELSE.
        lv_group = lr_member->key.
        temp184 = |"{ lr_member->sub }":{ lv_text }|.
        INSERT temp184 INTO TABLE lt_inner.
      ENDIF.
    ENDLOOP.
    IF lv_group IS NOT INITIAL.
      temp185 = |"{ lv_group }":\{{ concat_lines_of( table = lt_inner
sep = `,` ) }\}|.
      INSERT temp185 INTO TABLE lt_member.
    ENDIF.
    result = |\{{ concat_lines_of( table = lt_member
                                   sep   = `,` ) }\}|.

  ENDMETHOD.

  METHOD json_bind_set.

    " a string with no JSON in it YET - initial, or cleared - is no JSON at
    " all and travels as null: refused like a broken one, it failed every
    " roundtrip of the app (the snapshot before main( ) included) until the
    " app filled it, a card manifest loaded later
    " assigned first, not tested inline: a built-in in an IS INITIAL
    " operand does not compile after the 7.02 downport (#2664)
    DATA temp186 TYPE string.
    DATA lv_json TYPE string.
    temp186 = iv_json.
    lv_json = condense( temp186 ).
    IF lv_json IS INITIAL.
      io_result->set_null( iv_path ).
      RETURN.
    ENDIF.
    io_result->set( iv_path = iv_path
                    iv_val  = /z2ui5/cl_ui5_ajs=>parse( iv_json ) ).

  ENDMETHOD.
ENDCLASS.
