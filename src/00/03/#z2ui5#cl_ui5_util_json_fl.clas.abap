" The framework's own STATELESS ajson helpers - the upper-case field
" mapping this class implements, and two static helpers on JSON text.
" The mapping carries no state, so ONE instance serves the whole roll area
" instead of an object per serialization: response_abap_to_json built one
" on every single response, main_json_stringify one per model.
"
" The class holds no no-empty-values filter: the response is written
" field by field (z2ui5_cl_ui5_handler=>response_abap_to_json), and what
" _bind( omit_initial ) filters by are the row-preserving filters local to
" z2ui5_cl_ui5_client, which share check_number_initial below.
"
" The mapping is not ajson's own create_upper_case( ): its to_json
" delegates to a field mapping (to_upper plus a READ on a field table that
" is always empty here) and upper-cases the name a second time - three
" calls and a table read per node name, on every cell of every bound
" table. The implementation below is the one line the model needs; what
" it answers is byte for byte what ajson's answers (the test class holds
" both side by side).
"
" Filled lazily on first use, never in a class_constructor: a
" class_constructor has to sit in the PUBLIC SECTION or activation fails on
" a real system while the transpiler stays green - the trap AGENTS.md rule
" 20 names, and the road z2ui5_cl_ui5_view_builder=>gv_name_chars and
" z2ui5_cl_ui5_user_exit=>gv_csp_default take for the same reason.
"
" Plain comments, not ABAP Doc: SE24 regenerates the CLASS statement from
" the class metadata and would detach a leading "! block from it (see
" z2ui5_cl_ui5_frontend).
CLASS /z2ui5/cl_ui5_util_json_fl DEFINITION
  PUBLIC
  CREATE PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_ui5_ajs_map.

    "! The upper-case field mapping every model and response serialization
    "! attaches - the shared, unconfigurable instance. It is attached to an
    "! ajson instance, never stored on mt_attri (the attribute row carries
    "! no mapper), so no draft carries a reference every
    "! session shares.
    CLASS-METHODS mapper_upper
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_ui5_ajs_map.

    "! Whether the VALUE of a NUMBER node is a numeric zero in any of its
    "! spellings: ajson writes a packed field with decimals as `0.00` and a
    "! float as `0.0E+00` (both are |{ value }|), and a plain compare
    "! against `0` kept exactly the "price" column omit_initial is
    "! documented for. CO: every character is one of the set, i.e. there
    "! is no non-zero digit. The one predicate of the row-preserving
    "! filters local to z2ui5_cl_ui5_client, so they share one copy of the
    "! line
    CLASS-METHODS check_number_initial
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! A JSON text with every raw control character below U+0020 other
    "! than tab, LF and CR written as a \u00XX escape. ajson escapes
    "! every one of them itself; the model's own serializers do not - the
    "! fast path of a flat table and the namespaced road
    "! (z2ui5_cl_ui5_srv_mdl_out) escape through
    "! z2ui5_cl_ui5_util_context=>c_escape_json, which handles only those
    "! three plus the quote and the backslash. So a string value carrying
    "! U+0001 or a form feed (a legacy long text, a value out of a file)
    "! left the backend raw, and a JSON.parse refuses the WHOLE text over
    "! one such byte: the response's (z2ui5_cl_ui5_handler) and the model a
    "! draft is read with (z2ui5_cl_ui5_headless=>draft_read) go through here.
    "! Correct on any compact JSON output: outside a string JSON allows no
    "! character of this set at all, so every one found is inside a string
    "! literal, and the escape stands for exactly that character there
    CLASS-METHODS escape_controls
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE string.

  PROTECTED SECTION.
    " the bytes of the set, in the order gv_controls holds the characters
    CONSTANTS c_controls_hex TYPE string VALUE `0001020304050607080B0C0E0F101112131415161718191A1B1C1D1E1F`.

    CLASS-DATA gi_mapper_upper    TYPE REF TO /z2ui5/if_ui5_ajs_map.
    CLASS-DATA gv_controls        TYPE string.
    CLASS-DATA gv_controls_built  TYPE abap_bool.
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_util_json_fl IMPLEMENTATION.

  METHOD mapper_upper.

    IF gi_mapper_upper IS NOT BOUND.
      CREATE OBJECT gi_mapper_upper TYPE /z2ui5/cl_ui5_util_json_fl.
    ENDIF.
    result = gi_mapper_upper.

  ENDMETHOD.

  METHOD /z2ui5/if_ui5_ajs_map~to_json.

    " ajson hands the lower-cased component name in and writes what comes
    " back as the node name - the one call the upper-case mapping is
    rv_result = to_upper( iv_name ).

  ENDMETHOD.

  METHOD /z2ui5/if_ui5_ajs_map~to_abap.

    " the reader upper-cases the answer and falls back to the node name
    " when it is empty, so the name itself is the same answer ajson's
    " empty field table gave
    rv_result = iv_name.

  ENDMETHOD.

  METHOD /z2ui5/if_ui5_ajs_map~rename_node.

    " as ajson's own upper-case mapping renames: the node name upper-cased
    cv_name = to_upper( cv_name ).

  ENDMETHOD.

  METHOD check_number_initial.

    DATA temp1 TYPE xsdboolean.
    temp1 = boolc( val CO `0.-+Ee` ).
    result = temp1.

  ENDMETHOD.

  METHOD escape_controls.
          DATA temp8 TYPE xstring.
    DATA lv_off TYPE i.
    DATA lv_len TYPE i.
        DATA lv_hex TYPE i.

    IF gv_controls_built = abap_false.
      gv_controls_built = abap_true.
      TRY.
          temp8 = c_controls_hex.
          gv_controls = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( temp8 ).
        CATCH /z2ui5/cx_ui5_util_error.
          " no codepage API (UNSUPPORTED_CODEPAGE_API): degrade like
          " z2ui5_cl_ui5_util_context=>c_escape_xml - the set stays empty and the
          " text leaves unfiltered, rather than every response failing here
          CLEAR gv_controls.
      ENDTRY.
    ENDIF.

    result = val.
    " one CA scan: the common response carries none of these
    IF gv_controls IS INITIAL OR result NA gv_controls.
      RETURN.
    ENDIF.

    " one replace per character, no regex - see c_escape_xml of the context class for why
    lv_off = 0.
    lv_len = strlen( gv_controls ).
    WHILE lv_off < lv_len.
      IF result CA gv_controls+lv_off(1).
        lv_hex = lv_off * 2.
        result = replace( val  = result
                          sub  = gv_controls+lv_off(1)
                          with = `\u00` && c_controls_hex+lv_hex(2)
                          occ  = 0 ).
      ENDIF.
      lv_off = lv_off + 1.
    ENDWHILE.

  ENDMETHOD.

ENDCLASS.
