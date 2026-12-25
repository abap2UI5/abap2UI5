*"* use this source file for the definition and implementation of
*"* local helper classes, interface definitions and type
*"* declarations

" One answer to "is this ajson VALUE node initial?", shared by the two
" filters below so the line and its explanation live in one place.
CLASS lcl_node_value DEFINITION FINAL.

  PUBLIC SECTION.
    " a number is initial in every spelling of zero - the one predicate
    " for that is z2ui5_cl_ui5_util_json_fl=>check_number_initial. A
    " boolean is initial
    " when it is `false`: ajson writes abap_false as that literal, never as
    " an empty value, so an emptiness test kept every abap_false - the very
    " value omit_initial is documented to drop (_bind( ) in z2ui5_if_client)
    " and omit_initial_paths exists to drop per column. A string and null
    " are initial when empty
    CLASS-METHODS check_initial
      IMPORTING
        is_node       TYPE /z2ui5/if_ui5_ajs_types=>ty_node
      RETURNING
        VALUE(result) TYPE abap_bool.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS lcl_node_value IMPLEMENTATION.

  METHOD check_initial.

    CASE is_node-type.
      WHEN /z2ui5/if_ui5_ajs_types=>node_type-number.
        result = /z2ui5/cl_ui5_util_json_fl=>check_number_initial( is_node-value ).
      WHEN /z2ui5/if_ui5_ajs_types=>node_type-boolean.
        result = xsdbool( is_node-value = `false` ).
      WHEN OTHERS.
        " an initial timestamp / timestampl is no empty text but ajson's
        " zero instant (format_timestamp) - kept, it reached a
        " DateTimePicker as 0000-00-00 in place of the control's own default.
        " The one spelling no other value has, the fraction of timestampl
        " included.
        " The pattern is asked only of a value that starts like the zero
        " instant: this runs once per string cell of a bound table, and a
        " POSIX pattern is compiled anew on every call
        IF is_node-value IS INITIAL.
          result = abap_true.
        ELSEIF strlen( is_node-value ) >= 20 AND is_node-value(11) = `0000-00-00T`.
          result = xsdbool( find( val   = is_node-value
                                  regex = `^0000-00-00T00:00:00(\.0+)?Z$` ) = 0 ) ##REGEX_POSIX.
        ENDIF.
    ENDCASE.

  ENDMETHOD.

ENDCLASS.


" The row-preserving replacement for ajson's empty filter, behind
" z2ui5_if_client~_bind( omit_initial = abap_true ).
"
" ajson's own empty filter (create_empty_filter of its filter library, which
" the vendored copy does not carry) drops ANY node
" that ends up empty - including an object that IS a table row whose fields
" are all initial. The serialized array then has fewer entries than the
" backend table, and every row behind the gap is shifted: a whole-table
" write-back deletes the omitted row from backend state, and a `__delta` row
" index (0-based client position, applied against the FULL backend table in
" z2ui5_cl_ui5_srv_model_in=>delta_apply_nodes) lands the edit in the wrong
" row. src/00/01 is mirrored and must not change, so the correction lives
" here: identical to the empty filter EXCEPT that a direct element of an
" array always survives - initial FIELDS still vanish, but the row itself
" stays as {} and the client array keeps the backend's indexing.
CLASS lcl_empty_filter_keep_rows DEFINITION FINAL.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_ui5_ajs_filter.
    " a bound filter is stored on mt_attri and serialized into the draft
    " with the rest of the app state (z2ui5_cl_ui5_srv_bind->check_raise_new
    " is the gate) - z2ui5_if_ui5_ajs_filter, unlike z2ui5_if_ui5_ajs_map,
    " does not compose if_serializable_object, so every filter class the
    " framework itself hands into a binding declares it here
    INTERFACES if_serializable_object.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS lcl_empty_filter_keep_rows IMPLEMENTATION.

  METHOD /z2ui5/if_ui5_ajs_filter~keep_node.

    " ajson numbers array children 1-based in is_node-index and leaves 0 on
    " every object member (lcl_abap_to_json / lcl_filter_runner=>walk), so
    " index > 0 is the reliable "this node is a table row / array element"
    " marker - more robust than parsing the numeric name out of the path
    IF is_node-index > 0.
      rv_keep = abap_true.
      RETURN.
    ENDIF.

    " everything below mirrors ajson's own lcl_empty_filter
    IF iv_visit = /z2ui5/if_ui5_ajs_filter=>visit_type-value.
      rv_keep = xsdbool( lcl_node_value=>check_initial( is_node ) = abap_false ).
    ELSE.
      " children = 0 on open for initially empty nodes and on close for
      " fully filtered ones
      rv_keep = xsdbool( is_node-children > 0 ).
    ENDIF.

  ENDMETHOD.

ENDCLASS.


" The path-scoped counterpart of ajson's empty filter, behind
" z2ui5_if_client~_bind( omit_initial_paths ).
"
" `omit_initial = abap_true` drops EVERY initial field of the bound value, and
" that is too coarse for one shape: a BOOLEAN that has to send abap_false. False
" is itself the initial value, so the blanket filter removes it and the control
" falls back to its own default - true. A bound template whose rows mix
" "leave numeric/enum properties at their default" with "this row is disabled"
" therefore needs the omission scoped to the fields that want it.
"
" Nodes are matched by NAME (the last path segment), which is how a bound row
" is addressed in the view (`{MIN}`, `{MAX}`) - the same field name in a nested
" structure is covered by design, so a caller lists the columns, not paths.
CLASS lcl_initial_paths_filter DEFINITION FINAL.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_ui5_ajs_filter.
    " serialized into the draft when bound - see lcl_empty_filter_keep_rows
    INTERFACES if_serializable_object.

    METHODS constructor
      IMPORTING
        it_paths TYPE string_table.

  PROTECTED SECTION.
  PRIVATE SECTION.
    DATA mt_names TYPE HASHED TABLE OF string WITH UNIQUE KEY table_line.

ENDCLASS.


CLASS lcl_initial_paths_filter IMPLEMENTATION.

  METHOD constructor.

    LOOP AT it_paths INTO DATA(lv_path).
      DATA(lv_name) = to_upper( lv_path ).
      " a caller may write the field with or without a leading slash - and
      " with a trailing one (`/ROWS/MAX/`), which would make the last
      " segment empty and drop the path without a word: the empty segments
      " go, the last one left is the name
      IF lv_name CS `/`.
        SPLIT lv_name AT `/` INTO TABLE DATA(lt_parts).
        DELETE lt_parts WHERE table_line IS INITIAL.
        lv_name = VALUE #( lt_parts[ lines( lt_parts ) ] OPTIONAL ).
      ENDIF.
      IF lv_name IS NOT INITIAL.
        INSERT lv_name INTO TABLE mt_names.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.


  METHOD /z2ui5/if_ui5_ajs_filter~keep_node.

    rv_keep = abap_true.

    " only a VALUE node can be initial - opening and closing an array or an
    " object always passes, or the structure around a dropped field would go
    IF iv_visit <> /z2ui5/if_ui5_ajs_filter=>visit_type-value.
      RETURN.
    ENDIF.

    IF NOT line_exists( mt_names[ table_line = to_upper( is_node-name ) ] ). "#EC CI_SORTSEQ
      RETURN.
    ENDIF.

    rv_keep = xsdbool( lcl_node_value=>check_initial( is_node ) = abap_false ).

  ENDMETHOD.

ENDCLASS.
