" The writer of z2ui5_cl_ui5_srv_mdl_out on its own: the fast path for
" flat tables (attri_json_fast, json_fast_splice) and the namespaced road
" (json_ns_text) against what ajson writes. The model as a whole - out, in
" and the draft, every attribute form - is tested with z2ui5_cl_ui5_srv_model.
CLASS ltcl_fast_json DEFINITION DEFERRED.
CLASS /z2ui5/cl_ui5_srv_mdl_out DEFINITION LOCAL FRIENDS ltcl_fast_json.


" drop an initial string leaf - the filter of an omit_initial binding
CLASS ltcl_shp_filter DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES if_serializable_object.
    INTERFACES /z2ui5/if_ui5_ajs_filter.
ENDCLASS.

CLASS ltcl_shp_filter IMPLEMENTATION.

  METHOD /z2ui5/if_ui5_ajs_filter~keep_node.
    " drop an initial string leaf, keep everything else
    DATA temp1 TYPE xsdboolean.
    temp1 = boolc( is_node-type <> /z2ui5/if_ui5_ajs_types=>node_type-string OR is_node-value IS NOT INITIAL ).
    rv_keep = temp1.
  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" FAST JSON - a bound table of flat rows written directly, byte for byte
" what ajson writes (attri_json_fast, json_fast_set, json_fast_splice)
" ---------------------------------------------------------------------------
CLASS ltcl_app_fast DEFINITION FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    TYPES:
      BEGIN OF ty_s_row,
        id    TYPE i,
        name  TYPE string,
        price TYPE p LENGTH 9 DECIMALS 2,
        ok    TYPE abap_bool,
        day   TYPE d,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.
    " a row type as a DDIC table or a reuse structure gives it: an include
    " with a suffix, and the two time stamp kinds
    TYPES BEGIN OF ty_s_log.
    TYPES id TYPE i.
    INCLUDE TYPE ty_s_row AS s_row RENAMING WITH SUFFIX _r.
    TYPES created_at TYPE timestamp.
    TYPES changed_at TYPE timestampl.
    TYPES END OF ty_s_log.
    TYPES ty_t_log TYPE STANDARD TABLE OF ty_s_log WITH DEFAULT KEY.
    DATA mt_rows  TYPE ty_t_row.
    DATA ms_head  TYPE ty_s_row.
    DATA mv_title TYPE string.
    DATA mt_log   TYPE ty_t_log.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_app_fast IMPLEMENTATION.
  METHOD /z2ui5/if_app~main.
  ENDMETHOD.
ENDCLASS.


" the edit popup of abap2UI5-addons/table-maintenance (z2ui5_cl_tm_pop), as
" it binds a row of an arbitrary DDIC table: the row and the fixed values
" per field are structures built at runtime behind REF TO data, one
" component per field - named like the field, so a table with fields of an
" industry solution or a customer namespace (MARA: /CWM/XCWMAT,
" /VSO/R_TILT_IND, ...) carries components that start with a slash - and
" every fixed-value component a table of flat rows, the fast path's form
CLASS ltcl_app_tm_pop DEFINITION FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    TYPES:
      BEGIN OF ty_s_fix_val,
        low   TYPE string,
        high  TYPE string,
        descr TYPE string,
      END OF ty_s_fix_val.
    TYPES ty_t_fix_val TYPE STANDARD TABLE OF ty_s_fix_val WITH DEFAULT KEY.
    DATA ms_data_row TYPE REF TO data.
    DATA ms_fixval   TYPE REF TO data.
    " the fields of the "DDIC table"
    DATA mt_field    TYPE string_table.
    METHODS build.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_app_tm_pop IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.
  ENDMETHOD.

  METHOD build.

    DATA lt_comp_row TYPE cl_abap_structdescr=>component_table.
    DATA lt_comp_fix TYPE cl_abap_structdescr=>component_table.
    DATA lt_fixval   TYPE ty_t_fix_val.
    DATA lv_text     TYPE string.
    FIELD-SYMBOLS <row>    TYPE any.
    FIELD-SYMBOLS <fixval> TYPE any.
    FIELD-SYMBOLS <val>    TYPE any.
    FIELD-SYMBOLS <tab>    TYPE ty_t_fix_val.

    DATA lv_field LIKE LINE OF mt_field.
      DATA temp1 TYPE abap_componentdescr.
      DATA temp5 TYPE REF TO cl_abap_datadescr.
      DATA temp2 TYPE abap_componentdescr.
      DATA temp6 TYPE REF TO cl_abap_datadescr.
    DATA lo_row TYPE REF TO cl_abap_structdescr.
    DATA lo_fix TYPE REF TO cl_abap_structdescr.
      DATA temp3 TYPE ltcl_app_tm_pop=>ty_t_fix_val.
      DATA temp4 LIKE LINE OF temp3.
    LOOP AT mt_field INTO lv_field.
      CLEAR temp1.
      temp1-name = lv_field.
      temp5 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
      temp1-type = temp5.
      INSERT temp1 INTO TABLE lt_comp_row.
      CLEAR temp2.
      temp2-name = lv_field.
      temp6 ?= cl_abap_typedescr=>describe_by_data( lt_fixval ).
      temp2-type = temp6.
      INSERT temp2 INTO TABLE lt_comp_fix.
    ENDLOOP.
    lo_row = cl_abap_structdescr=>create( lt_comp_row ).
    lo_fix = cl_abap_structdescr=>create( lt_comp_fix ).
    CREATE DATA ms_data_row TYPE HANDLE lo_row.
    CREATE DATA ms_fixval TYPE HANDLE lo_fix.

    ASSIGN ms_data_row->* TO <row>.
    ASSIGN ms_fixval->* TO <fixval>.
    LOOP AT mt_field INTO lv_field.
      ASSIGN COMPONENT lv_field OF STRUCTURE <row> TO <val>.
      cl_abap_unit_assert=>assert_subrc( ).
      <val> = |v-{ lv_field }|.
      ASSIGN COMPONENT lv_field OF STRUCTURE <fixval> TO <tab>.
      cl_abap_unit_assert=>assert_subrc( ).
      CLEAR temp3.
      temp4-low = `A`.
      temp4-descr = |a of { lv_field }|.
      INSERT temp4 INTO TABLE temp3.
      temp4-low = `B`.
      temp4-descr = `b`.
      INSERT temp4 INTO TABLE temp3.
      <tab> = temp3.
    ENDLOOP.

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_app_ns DEFINITION FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    " a table of flat rows with namespaced columns (the fast path), the
    " same row as one structure, and a table whose rows carry a table of
    " such rows as well (the general road) - built at run time, the only
    " way a component gets a name with a namespace in a unit test
    DATA mr_tab  TYPE REF TO data.
    DATA mr_row  TYPE REF TO data.
    DATA mr_deep TYPE REF TO data.
    " the flat rows again, in a SORTED table keyed by MATNR
    DATA mr_sorted TYPE REF TO data.
    " rows with a table of them keyed by a NAMESPACED column - as a
    " namespaced component and below a structure
    DATA mr_ns_key TYPE REF TO data.
    METHODS build.
    " one cell of a row, by component name
    CLASS-METHODS cell
      IMPORTING
        is_row        TYPE any
        iv_name       TYPE string
      RETURNING
        VALUE(result) TYPE string.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_app_ns IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.
  ENDMETHOD.

  METHOD build.

    DATA lt_comp TYPE cl_abap_structdescr=>component_table.
    DATA lv_text TYPE string.
    DATA lv_int  TYPE i.
    FIELD-SYMBOLS <tab>  TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>  TYPE any.
    FIELD-SYMBOLS <cell> TYPE any.

    " MATNR sorts between the namespace CWM and the plain ZZ_LAST - the
    " namespace object takes its place by its own name
    DATA temp5 TYPE abap_component_tab.
    DATA temp6 LIKE LINE OF temp5.
    DATA temp17 TYPE REF TO cl_abap_datadescr.
    DATA temp18 TYPE REF TO cl_abap_datadescr.
    DATA temp19 TYPE REF TO cl_abap_datadescr.
    DATA temp20 TYPE REF TO cl_abap_datadescr.
    DATA temp21 TYPE REF TO cl_abap_datadescr.
    DATA lo_row TYPE REF TO cl_abap_structdescr.
    DATA lo_tab TYPE REF TO cl_abap_tabledescr.
    FIELD-SYMBOLS <first> TYPE data.
    DATA temp7 TYPE abap_keydescr_tab.
    DATA temp8 LIKE LINE OF temp7.
    DATA lo_sorted TYPE REF TO cl_abap_tabledescr.
    FIELD-SYMBOLS <sorted> TYPE ANY TABLE.
    DATA temp9 TYPE abap_component_tab.
    DATA temp10 LIKE LINE OF temp9.
    DATA temp22 TYPE REF TO cl_abap_datadescr.
    DATA temp23 TYPE REF TO cl_abap_datadescr.
    DATA lo_deep_row TYPE REF TO cl_abap_structdescr.
    DATA lo_deep TYPE REF TO cl_abap_tabledescr.
    FIELD-SYMBOLS <deep> TYPE STANDARD TABLE.
    DATA temp11 TYPE abap_keydescr_tab.
    DATA temp12 LIKE LINE OF temp11.
    DATA lo_keyed TYPE REF TO cl_abap_tabledescr.
    DATA temp13 TYPE abap_component_tab.
    DATA temp14 LIKE LINE OF temp13.
    DATA temp24 TYPE REF TO cl_abap_datadescr.
    DATA lo_form TYPE REF TO cl_abap_structdescr.
    DATA temp15 TYPE abap_component_tab.
    DATA temp16 LIKE LINE OF temp15.
    DATA lo_ns_row TYPE REF TO cl_abap_structdescr.
    DATA lo_ns_key TYPE REF TO cl_abap_tabledescr.
    FIELD-SYMBOLS <form> TYPE any.
    CLEAR temp5.
    temp6-name = `MATNR`.
    temp17 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp6-type = temp17.
    INSERT temp6 INTO TABLE temp5.
    temp6-name = `/CWM/XCWMAT`.
    temp18 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp6-type = temp18.
    INSERT temp6 INTO TABLE temp5.
    temp6-name = `/CWM/VALUM`.
    temp19 ?= cl_abap_typedescr=>describe_by_data( lv_int ).
    temp6-type = temp19.
    INSERT temp6 INTO TABLE temp5.
    temp6-name = `/VSO/R_TILT`.
    temp20 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp6-type = temp20.
    INSERT temp6 INTO TABLE temp5.
    temp6-name = `AA_FIRST`.
    temp21 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp6-type = temp21.
    INSERT temp6 INTO TABLE temp5.
    lt_comp = temp5.
    lo_row = cl_abap_structdescr=>create( lt_comp ).
    lo_tab = cl_abap_tabledescr=>create( lo_row ).
    CREATE DATA mr_row TYPE HANDLE lo_row.
    CREATE DATA mr_tab TYPE HANDLE lo_tab.

    ASSIGN mr_tab->* TO <tab>.
    DO 2 TIMES.
      INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
      ASSIGN COMPONENT `MATNR` OF STRUCTURE <row> TO <cell>.
      cl_abap_unit_assert=>assert_subrc( ).
      <cell> = |M{ sy-index }|.
      ASSIGN COMPONENT `/CWM/XCWMAT` OF STRUCTURE <row> TO <cell>.
      cl_abap_unit_assert=>assert_subrc( ).
      <cell> = |X{ sy-index }|.
      ASSIGN COMPONENT `/CWM/VALUM` OF STRUCTURE <row> TO <cell>.
      cl_abap_unit_assert=>assert_subrc( ).
      <cell> = sy-index * 10.
      ASSIGN COMPONENT `/VSO/R_TILT` OF STRUCTURE <row> TO <cell>.
      cl_abap_unit_assert=>assert_subrc( ).
      <cell> = |T{ sy-index }|.
      ASSIGN COMPONENT `AA_FIRST` OF STRUCTURE <row> TO <cell>.
      cl_abap_unit_assert=>assert_subrc( ).
      <cell> = |A{ sy-index }|.
    ENDDO.
    ASSIGN mr_row->* TO <cell>.
    READ TABLE <tab> INDEX 1 ASSIGNING <first>.
    <cell> = <first>.

    CLEAR temp7.
    temp8-name = `MATNR`.
    INSERT temp8 INTO TABLE temp7.
    lo_sorted = cl_abap_tabledescr=>create( p_line_type  = lo_row
                                                  p_table_kind = cl_abap_tabledescr=>tablekind_sorted
                                                  p_unique     = abap_true
                                                  p_key        = temp7 ).
    CREATE DATA mr_sorted TYPE HANDLE lo_sorted.
    ASSIGN mr_sorted->* TO <sorted>.
    <sorted> = <tab>.

    " the deep rows: a key, a namespaced column and a namespaced table of
    " the flat rows above
    CLEAR temp9.
    temp10-name = `ID`.
    temp22 ?= cl_abap_typedescr=>describe_by_data( lv_int ).
    temp10-type = temp22.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `/ABC/NOTE`.
    temp23 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp10-type = temp23.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `/ABC/ITEMS`.
    temp10-type = lo_tab.
    INSERT temp10 INTO TABLE temp9.
    lt_comp = temp9.
    lo_deep_row = cl_abap_structdescr=>create( lt_comp ).
    lo_deep = cl_abap_tabledescr=>create( lo_deep_row ).
    CREATE DATA mr_deep TYPE HANDLE lo_deep.
    ASSIGN mr_deep->* TO <deep>.
    INSERT INITIAL LINE INTO TABLE <deep> ASSIGNING <row>.
    ASSIGN COMPONENT `ID` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    <cell> = 1.
    ASSIGN COMPONENT `/ABC/NOTE` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    <cell> = `note`.
    ASSIGN COMPONENT `/ABC/ITEMS` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    <cell> = <tab>.

    CLEAR temp11.
    temp12-name = `/CWM/XCWMAT`.
    INSERT temp12 INTO TABLE temp11.
    lo_keyed = cl_abap_tabledescr=>create( p_line_type  = lo_row
                                                 p_table_kind = cl_abap_tabledescr=>tablekind_sorted
                                                 p_unique     = abap_true
                                                 p_key        = temp11
                                                 p_key_kind   = cl_abap_tabledescr=>keydefkind_user ).
    CLEAR temp13.
    temp14-name = `NOTE`.
    temp24 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp14-type = temp24.
    INSERT temp14 INTO TABLE temp13.
    temp14-name = `ITEMS`.
    temp14-type = lo_keyed.
    INSERT temp14 INTO TABLE temp13.
    lt_comp = temp13.
    lo_form = cl_abap_structdescr=>create( lt_comp ).
    CLEAR temp15.
    temp16-name = `S_FORM`.
    temp16-type = lo_form.
    INSERT temp16 INTO TABLE temp15.
    temp16-name = `/ABC/ITEMS`.
    temp16-type = lo_keyed.
    INSERT temp16 INTO TABLE temp15.
    lt_comp = temp15.
    lo_ns_row = cl_abap_structdescr=>create( lt_comp ).
    lo_ns_key = cl_abap_tabledescr=>create( lo_ns_row ).
    CREATE DATA mr_ns_key TYPE HANDLE lo_ns_key.
    ASSIGN mr_ns_key->* TO <deep>.
    INSERT INITIAL LINE INTO TABLE <deep> ASSIGNING <row>.
    ASSIGN COMPONENT `/ABC/ITEMS` OF STRUCTURE <row> TO <sorted>.
    cl_abap_unit_assert=>assert_subrc( ).
    <sorted> = <tab>.
    ASSIGN COMPONENT `S_FORM` OF STRUCTURE <row> TO <form>.
    cl_abap_unit_assert=>assert_subrc( ).
    ASSIGN COMPONENT `ITEMS` OF STRUCTURE <form> TO <sorted>.
    cl_abap_unit_assert=>assert_subrc( ).
    <sorted> = <tab>.

  ENDMETHOD.

  METHOD cell.

    FIELD-SYMBOLS <cell> TYPE any.
    ASSIGN COMPONENT iv_name OF STRUCTURE is_row TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    result = <cell>.

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_fast_json DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    " every elementary kind the fast path takes, in one row type (no
    " decfloat16 and no int8: the transpiled runtime has no type for the
    " first, 7.02 none for the second - both render through |{ }| like
    " decfloat34 and i do)
    TYPES:
      BEGIN OF ty_s_kinds,
        v_i      TYPE i,
        v_int1   TYPE int1,
        v_int2   TYPE int2,
        v_p      TYPE p LENGTH 9 DECIMALS 2,
        v_p0     TYPE p LENGTH 5 DECIMALS 0,
        v_f      TYPE f,
        v_dec34  TYPE decfloat34,
        v_c      TYPE c LENGTH 10,
        v_n      TYPE n LENGTH 5,
        v_string TYPE string,
        v_x      TYPE x LENGTH 2,
        v_xstr   TYPE xstring,
        v_d      TYPE d,
        v_t      TYPE t,
        v_bool   TYPE abap_bool,
        v_xsd    TYPE xsdboolean, "#EC BOOL_OK
        za_last  TYPE string,
        a_first  TYPE string,
      END OF ty_s_kinds.
    TYPES ty_t_kinds TYPE STANDARD TABLE OF ty_s_kinds WITH DEFAULT KEY.
    TYPES ty_t_kinds_sorted TYPE SORTED TABLE OF ty_s_kinds WITH UNIQUE KEY v_i.
    TYPES ty_t_kinds_hashed TYPE HASHED TABLE OF ty_s_kinds WITH UNIQUE KEY v_i.

    TYPES:
      BEGIN OF ty_s_nested,
        id   TYPE i,
        s_in TYPE ltcl_app_fast=>ty_s_row,
      END OF ty_s_nested.
    TYPES ty_t_nested TYPE STANDARD TABLE OF ty_s_nested WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_stamp,
        id  TYPE i,
        ts  TYPE timestamp,
        tsl TYPE timestampl,
      END OF ty_s_stamp.
    TYPES ty_t_stamp TYPE STANDARD TABLE OF ty_s_stamp WITH DEFAULT KEY.

    " row types with includes: plain, an include of an include, the same
    " structure twice under two suffixes, and one whose include is not flat
    TYPES:
      BEGIN OF ty_s_inc_base,
        b_id   TYPE i,
        b_text TYPE string,
        b_day  TYPE d,
        b_ok   TYPE abap_bool,
      END OF ty_s_inc_base.
    TYPES BEGIN OF ty_s_inc_plain.
    TYPES z_own TYPE string.
    INCLUDE TYPE ty_s_inc_base.
    TYPES a_own TYPE i.
    TYPES END OF ty_s_inc_plain.
    TYPES ty_t_inc_plain TYPE STANDARD TABLE OF ty_s_inc_plain WITH DEFAULT KEY.
    TYPES BEGIN OF ty_s_inc_nested.
    INCLUDE TYPE ty_s_inc_plain.
    TYPES m_own TYPE t.
    TYPES END OF ty_s_inc_nested.
    TYPES ty_t_inc_nested TYPE STANDARD TABLE OF ty_s_inc_nested WITH DEFAULT KEY.
    TYPES BEGIN OF ty_s_inc_suffix.
    TYPES key TYPE i.
    INCLUDE TYPE ty_s_inc_base AS s_old RENAMING WITH SUFFIX _old.
    INCLUDE TYPE ty_s_inc_base AS s_new RENAMING WITH SUFFIX _new.
    TYPES END OF ty_s_inc_suffix.
    TYPES ty_t_inc_suffix TYPE STANDARD TABLE OF ty_s_inc_suffix WITH DEFAULT KEY.
    TYPES BEGIN OF ty_s_inc_deep.
    TYPES key TYPE i.
    INCLUDE TYPE ty_s_nested AS s_deep RENAMING WITH SUFFIX _d.
    TYPES END OF ty_s_inc_deep.
    TYPES ty_t_inc_deep TYPE STANDARD TABLE OF ty_s_inc_deep WITH DEFAULT KEY.

    DATA mo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    " the part under test, of mo_model - its fast path is a pure function of
    " the value, so it does not follow a model a test creates on its own
    DATA mo_out   TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    METHODS setup.

    " the representative rows - specials, negatives, decimals, initial
    METHODS rows
      RETURNING
        VALUE(result) TYPE ty_t_kinds.

    " the general road: ajson under the upper-case mapping, a wide number
    " quoted when its digits need it (json_quote_lossy) as on the fast road
    METHODS ajson_text
      IMPORTING
        iv_val        TYPE any
      RETURNING
        VALUE(result) TYPE string
      RAISING
        /z2ui5/cx_ui5_ajs_error.

    METHODS every_kind_identical     FOR TESTING RAISING cx_static_check.
    METHODS empty_table_identical    FOR TESTING RAISING cx_static_check.
    METHODS flat_struct_identical    FOR TESTING RAISING cx_static_check.
    METHODS keys_in_ajson_order      FOR TESTING RAISING cx_static_check.
    METHODS escape_as_ajson          FOR TESTING RAISING cx_static_check.
    METHODS keyed_tables_identical   FOR TESTING RAISING cx_static_check.
    METHODS not_taken_falls_back     FOR TESTING RAISING cx_static_check.
    METHODS include_plain_identical  FOR TESTING RAISING cx_static_check.
    METHODS include_nested_identical FOR TESTING RAISING cx_static_check.
    METHODS include_suffix_identical FOR TESTING RAISING cx_static_check.
    METHODS include_deep_falls_back  FOR TESTING RAISING cx_static_check.
    METHODS timestamp_identical      FOR TESTING RAISING cx_static_check.
    METHODS timestamp_struct_identical FOR TESTING RAISING cx_static_check.
    METHODS model_log_identical      FOR TESTING RAISING cx_static_check.
    METHODS model_identical          FOR TESTING RAISING cx_static_check.
    METHODS model_dollar_and_token   FOR TESTING RAISING cx_static_check.
    METHODS splice_any_order         FOR TESTING RAISING cx_static_check.
    METHODS splice_no_token          FOR TESTING RAISING cx_static_check.
    METHODS splice_token_lost        FOR TESTING RAISING cx_static_check.
    " a component bound with json = abap_true below a bound flat structure
    METHODS json_below_fast_struct   FOR TESTING RAISING cx_static_check.
    " a value behind a reference that came back with another type
    METHODS differ_on_retyped_ref    FOR TESTING RAISING cx_static_check.
    " the edit popup of table-maintenance over a table with namespaced
    " fields - MODEL_FAST_PATH_TOKEN_LOST on initial rendering (1.150.0)
    METHODS tm_pop_namespaced_fields FOR TESTING RAISING cx_static_check.
    " a draft written before the fix keeps its client names with `//`
    METHODS tm_pop_legacy_double_slash FOR TESTING RAISING cx_static_check.
    " a token overwritten by a later attribute at the same path
    METHODS tm_pop_token_overwritten FOR TESTING RAISING cx_static_check.
    METHODS splice_lost_token_skipped FOR TESTING RAISING cx_static_check.
    " a namespaced column of a bound table is a level of its row
    " (`"CWM":{"XCWMAT":...}`), so a row template can bind it relatively -
    " the fast path and the general road alike, and every other row as
    " before, byte for byte
    METHODS string_cells             FOR TESTING RAISING cx_static_check.
    METHODS ns_duplicate_groups      FOR TESTING RAISING cx_static_check.
    METHODS ns_fast_path_grouped     FOR TESTING RAISING cx_static_check.
    METHODS ns_struct_grouped        FOR TESTING RAISING cx_static_check.
    METHODS ns_general_road_grouped  FOR TESTING RAISING cx_static_check.
    METHODS ns_text_plain_identical  FOR TESTING RAISING cx_static_check.
    METHODS ns_omit_initial_grouped  FOR TESTING RAISING cx_static_check.
    " and an edit comes back onto the component
    METHODS ns_delta_applied         FOR TESTING RAISING cx_static_check.
    METHODS ns_whole_value_applied   FOR TESTING RAISING cx_static_check.
    METHODS ns_deep_whole_applied    FOR TESTING RAISING cx_static_check.
    " a SORTED table sent whole keeps and takes its namespaced columns
    METHODS ns_sorted_whole_applied  FOR TESTING RAISING cx_static_check.
    " ...and so does one whose unique KEY is a namespaced column
    METHODS ns_keyed_whole_applied   FOR TESTING RAISING cx_static_check.
    METHODS ns_cell_bind_path        FOR TESTING RAISING cx_static_check.

    " the app of the ns_* tests with its three values bound
    METHODS ns_setup
      EXPORTING
        eo_app  TYPE REF TO ltcl_app_ns
        eo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont
        et_path TYPE string_table.

    " the popup's render: every field bound as value and as fixed values,
    " through the real bind service - the bind paths, field by field
    METHODS tm_pop_bind
      IMPORTING
        io_app        TYPE REF TO ltcl_app_tm_pop
        io_cont       TYPE REF TO /z2ui5/cl_ui5_app_cont
      RETURNING
        VALUE(result) TYPE string_table
      RAISING
        cx_static_check.

    " the document the general road writes: every bound attribute set into
    " ajson at its client name, in the order of the attribute table
    METHODS tm_pop_ajson_text
      IMPORTING
        io_cont       TYPE REF TO /z2ui5/cl_ui5_app_cont
      RETURNING
        VALUE(result) TYPE string
      RAISING
        cx_static_check.

ENDCLASS.


CLASS ltcl_fast_json IMPLEMENTATION.

  METHOD setup.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp25 TYPE REF TO ltcl_app_fast.
    CREATE DATA lr_attri.
    CREATE OBJECT temp25 TYPE ltcl_app_fast.
    CREATE OBJECT mo_model EXPORTING attri = lr_attri app = temp25.
    CREATE OBJECT mo_out EXPORTING MODEL = mo_model.

  ENDMETHOD.

  METHOD rows.

    DATA ls_row TYPE ty_s_kinds.
    " row 1: filled, with the characters the escaper handles and a few
    " more a bound value may carry
    ls_row-v_i      = 42.
    ls_row-v_int1   = 255.
    ls_row-v_int2   = -32768.
    ls_row-v_p      = '1234567.89'.
    ls_row-v_p0     = 12.
    ls_row-v_f      = '12.5'.
    ls_row-v_dec34  = '-1234.5678'.
    ls_row-v_c      = 'ab c'.
    ls_row-v_n      = '42'.
    ls_row-v_string = |say "hi" \\ tab{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }| &&
                      |nl{ /z2ui5/cl_ui5_util_context=>cv_char_util_newline }cr{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }| &&
                      | \{ \} [ ] / $& $1 <b>&amp;</b> \\u00e9|.
    ls_row-v_x      = 'A0FF'.
    ls_row-v_xstr   = '0102'.
    ls_row-v_d      = '20240229'.
    ls_row-v_t      = '235959'.
    ls_row-v_bool   = abap_true.
    ls_row-v_xsd    = abap_true.
    ls_row-za_last  = `z`.
    ls_row-a_first  = `a`.
    INSERT ls_row INTO TABLE result.
    " row 2: negatives and decimals
    CLEAR ls_row.
    ls_row-v_i     = -7.
    ls_row-v_p     = '-0.01'.
    ls_row-v_p0    = -99999.
    ls_row-v_f     = '-0.000001'.
    ls_row-v_dec34 = '123456789012345678901234567890'.
    ls_row-v_c     = `"`.
    ls_row-v_n     = '00007'.
    ls_row-v_string = `\`.
    INSERT ls_row INTO TABLE result.
    " row 3: everything initial
    CLEAR ls_row.
    INSERT ls_row INTO TABLE result.

  ENDMETHOD.

  METHOD ajson_text.

    DATA lr_val TYPE REF TO data.
    DATA li_json TYPE REF TO /z2ui5/if_ui5_ajs.
    li_json = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( )
                      )->set( iv_ignore_empty = abap_false
                              iv_path         = `/`
                              iv_val          = iv_val ).
    GET REFERENCE OF iv_val INTO lr_val.
    mo_out->json_quote_lossy( io_json   = li_json
                                iv_path = ``
                                ir_ref  = lr_val ).
    result = li_json->stringify( ).

  ENDMETHOD.

  METHOD every_kind_identical.

    DATA lt_rows TYPE ltcl_fast_json=>ty_t_kinds.
    DATA lr_rows LIKE REF TO lt_rows.
    DATA lv_act TYPE string.
    DATA temp2 TYPE xsdboolean.
    DATA temp3 TYPE xsdboolean.
    DATA temp4 TYPE xsdboolean.
    DATA temp5 TYPE xsdboolean.
    DATA temp6 TYPE xsdboolean.
    DATA temp7 TYPE xsdboolean.
    DATA temp8 TYPE xsdboolean.
    DATA temp9 TYPE xsdboolean.
    DATA temp10 TYPE xsdboolean.
    DATA temp11 TYPE xsdboolean.
    DATA temp12 TYPE xsdboolean.
    DATA temp13 TYPE xsdboolean.
    DATA temp14 TYPE xsdboolean.
    DATA temp15 TYPE xsdboolean.
    DATA temp16 TYPE xsdboolean.
    lt_rows = rows( ).
    GET REFERENCE OF lt_rows INTO lr_rows.

    lv_act = mo_out->attri_json_fast( lr_rows ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    " and a few of the renderings, pinned - the compare above would also
    " pass if both sides changed together
    temp2 = boolc( lv_act CS `"V_P":1234567.89` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp2 ).
    temp3 = boolc( lv_act CS `"V_P":-0.01` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp3 ).
    temp4 = boolc( lv_act CS `"V_P":0.00` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp4 ).
    temp5 = boolc( lv_act CS `"V_BOOL":true` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp5 ).
    temp6 = boolc( lv_act CS `"V_BOOL":false` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp6 ).
    temp7 = boolc( lv_act CS `"V_D":"2024-02-29"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp7 ).
    temp8 = boolc( lv_act CS `"V_T":"23:59:59"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp8 ).
    temp9 = boolc( lv_act CS `"V_D":""` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp9 ).
    temp10 = boolc( lv_act CS `"V_T":""` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp10 ).
    temp11 = boolc( lv_act CS `"V_N":"00007"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp11 ).
    temp12 = boolc( lv_act CS `"V_X":"A0FF"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp12 ).
    temp13 = boolc( lv_act CS `"V_C":"ab c"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp13 ).
    temp14 = boolc( lv_act CS `"V_INT2":-32768` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp14 ).
    " more digits than a double keeps - quoted; fewer stay a number
    temp15 = boolc( lv_act CS `"V_DEC34":"123456789012345678901234567890"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp15 ).
    temp16 = boolc( lv_act CS `"V_DEC34":-1234.5678` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp16 ).

  ENDMETHOD.

  METHOD empty_table_identical.

    DATA lt_rows TYPE ty_t_kinds.
    DATA lr_rows LIKE REF TO lt_rows.
    GET REFERENCE OF lt_rows INTO lr_rows.

    cl_abap_unit_assert=>assert_equals( exp = `[]`
                                        act = mo_out->attri_json_fast( lr_rows ) ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = mo_out->attri_json_fast( lr_rows ) ).

  ENDMETHOD.

  METHOD flat_struct_identical.

    DATA lt_rows TYPE ltcl_fast_json=>ty_t_kinds.
    DATA temp17 LIKE LINE OF lt_rows.
    DATA lr_row LIKE REF TO temp17.
    lt_rows = rows( ).
    LOOP AT lt_rows REFERENCE INTO lr_row.
      cl_abap_unit_assert=>assert_equals( exp = ajson_text( lr_row->* )
                                          act = mo_out->attri_json_fast( lr_row ) ).
    ENDLOOP.

  ENDMETHOD.

  METHOD keys_in_ajson_order.

    " ajson writes the members of an object by name, not in component
    " order - A_FIRST is the last component and the first key
    DATA lt_rows TYPE ltcl_fast_json=>ty_t_kinds.
    DATA temp18 LIKE REF TO lt_rows.
DATA lv_act TYPE string.
    DATA temp17 TYPE xsdboolean.
    DATA temp19 TYPE xsdboolean.
    DATA temp20 TYPE xsdboolean.
    lt_rows = rows( ).
    GET REFERENCE OF lt_rows INTO temp18.
lv_act = mo_out->attri_json_fast( temp18 ).

    temp17 = boolc( lv_act CP `[{"A_FIRST":"a",*` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp17 ).
    temp19 = boolc( lv_act CS `"ZA_LAST":"z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp19 ).
    temp20 = boolc( find( val = lv_act
sub = `"V_I":` ) < find( val = lv_act
sub = `"V_INT1":` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp20 ).

  ENDMETHOD.

  METHOD escape_as_ajson.

    " the string escaper against ajson's, character by character, for the
    " characters it handles and the ones it leaves alone
    DATA lv_raw TYPE string.
    DATA lv_exp TYPE string.
    lv_raw = |a"b\\c{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }{ /z2ui5/cl_ui5_util_context=>cv_char_util_newline }| &&
                   |{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }/ $& \\u0041 \{\}|.
    lv_exp = /z2ui5/cl_ui5_ajs=>create_empty( )->set( iv_path = `/V`
                                                        iv_val     = lv_raw )->stringify( ).
    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = |\{"V":"{ /z2ui5/cl_ui5_util_context=>c_escape_json( lv_raw ) }"\}| ).
    " nothing to escape: the text itself
    cl_abap_unit_assert=>assert_equals( exp = `plain`
                                        act = /z2ui5/cl_ui5_util_context=>c_escape_json( `plain` ) ).

  ENDMETHOD.

  METHOD keyed_tables_identical.

    " a sorted and a hashed table of flat rows are written directly too -
    " byte for byte what ajson writes for them, in the order the table has
    " (its sort order, the order a hashed table was filled in), which is
    " not the order the rows were inserted in
    DATA lt_sorted TYPE ty_t_kinds_sorted.
    DATA lt_hashed TYPE ty_t_kinds_hashed.
    DATA lt_rows TYPE ltcl_fast_json=>ty_t_kinds.
    DATA lv_i TYPE i.
    DATA temp19 LIKE LINE OF lt_rows.
    DATA lr_row LIKE REF TO temp19.
    DATA temp20 LIKE REF TO lt_sorted.
DATA lv_sorted TYPE string.
    DATA temp21 LIKE REF TO lt_hashed.
DATA lv_hashed TYPE string.
    DATA temp22 LIKE REF TO lt_sorted.
    DATA temp23 LIKE REF TO lt_hashed.
    lt_rows = rows( ).
    lv_i = lines( lt_rows ).
    LOOP AT lt_rows REFERENCE INTO lr_row.
      " a key of its own per row, descending - the sorted table turns the
      " rows around
      lr_row->v_i = lv_i.
      lv_i = lv_i - 1.
      INSERT lr_row->* INTO TABLE lt_sorted.
      INSERT lr_row->* INTO TABLE lt_hashed.
    ENDLOOP.

    GET REFERENCE OF lt_sorted INTO temp20.
lv_sorted = mo_out->attri_json_fast( temp20 ).
    cl_abap_unit_assert=>assert_not_initial( lv_sorted ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_sorted )
                                        act = lv_sorted ).
    GET REFERENCE OF lt_hashed INTO temp21.
lv_hashed = mo_out->attri_json_fast( temp21 ).
    cl_abap_unit_assert=>assert_not_initial( lv_hashed ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_hashed )
                                        act = lv_hashed ).
    cl_abap_unit_assert=>assert_differs( exp = lv_hashed
                                         act = lv_sorted ).

    " ...and empty
    CLEAR: lt_sorted, lt_hashed.
    GET REFERENCE OF lt_sorted INTO temp22.
cl_abap_unit_assert=>assert_equals( exp = `[]`
                                        act = mo_out->attri_json_fast( temp22 ) ).
    GET REFERENCE OF lt_hashed INTO temp23.
cl_abap_unit_assert=>assert_equals( exp = `[]`
                                        act = mo_out->attri_json_fast( temp23 ) ).

  ENDMETHOD.

  METHOD not_taken_falls_back.

    " a nested structure in the row, a keyed table of scalars, a table of
    " scalars, a scalar: none of them is written here - the general road
    " through ajson stays the reference for them
    DATA lt_nested TYPE ty_t_nested.
    TYPES temp1 TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
DATA lt_sorted TYPE temp1.
    DATA lt_scalar TYPE string_table.
    DATA lv_scalar TYPE string.
    DATA temp24 TYPE ltcl_fast_json=>ty_s_nested.
    DATA temp25 LIKE REF TO lt_nested.
    DATA temp26 LIKE REF TO lt_sorted.
    DATA temp27 LIKE REF TO lt_scalar.
    DATA temp28 LIKE REF TO lv_scalar.
    CLEAR temp24.
    temp24-id = 1.
    INSERT temp24 INTO TABLE lt_nested.
    INSERT `x` INTO TABLE lt_sorted.
    INSERT `x` INTO TABLE lt_scalar.

    GET REFERENCE OF lt_nested INTO temp25.
cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( temp25 ) ).
    GET REFERENCE OF lt_sorted INTO temp26.
cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( temp26 ) ).
    GET REFERENCE OF lt_scalar INTO temp27.
cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( temp27 ) ).
    GET REFERENCE OF lv_scalar INTO temp28.
cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( temp28 ) ).

  ENDMETHOD.

  METHOD include_plain_identical.

    " the fields of an include are members of the row like its own - in
    " ajson's order (by name), whatever the order of the components
    DATA lt_rows TYPE ty_t_inc_plain.
    DATA temp29 TYPE ltcl_fast_json=>ty_s_inc_plain.
    DATA temp30 LIKE REF TO lt_rows.
DATA lv_act TYPE string.
    DATA temp21 TYPE xsdboolean.
    FIELD-SYMBOLS <temp26> TYPE ltcl_fast_json=>ty_s_inc_plain.
DATA temp31 LIKE REF TO <temp26>.
FIELD-SYMBOLS <temp27> LIKE LINE OF lt_rows.
DATA temp28 LIKE sy-tabix.
    CLEAR temp29.
    temp29-z_own = `z`.
    temp29-b_id = 1.
    temp29-b_text = `in "clu" de`.
    temp29-b_day = '20240229'.
    temp29-b_ok = abap_true.
    temp29-a_own = 7.
    INSERT temp29 INTO TABLE lt_rows.
    INSERT INITIAL LINE INTO TABLE lt_rows.

    GET REFERENCE OF lt_rows INTO temp30.
lv_act = mo_out->attri_json_fast( temp30 ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    temp21 = boolc( lv_act CS `{"A_OWN":7,"B_DAY":"2024-02-29","B_ID":1,"B_OK":true,"B_TEXT":"in \"clu\" de","Z_OWN":"z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp21 ).
    " and the structure itself
    READ TABLE lt_rows INDEX 1 ASSIGNING <temp26>.
IF sy-subrc <> 0.
  ASSERT 1 = 0.
ENDIF.
GET REFERENCE OF <temp26> INTO temp31.
temp28 = sy-tabix.
READ TABLE lt_rows INDEX 1 ASSIGNING <temp27>.
sy-tabix = temp28.
IF sy-subrc <> 0.
  ASSERT 1 = 0.
ENDIF.
cl_abap_unit_assert=>assert_equals( exp = ajson_text( <temp27> )
                                        act = mo_out->attri_json_fast( temp31 ) ).

  ENDMETHOD.

  METHOD include_nested_identical.

    " an include whose structure has an include of its own
    DATA lt_rows TYPE ty_t_inc_nested.
    DATA temp32 TYPE ltcl_fast_json=>ty_s_inc_nested.
    DATA temp33 LIKE REF TO lt_rows.
DATA lv_act TYPE string.
    DATA temp22 TYPE xsdboolean.
    CLEAR temp32.
    temp32-z_own = `z`.
    temp32-b_id = 1.
    temp32-b_text = `deep`.
    temp32-b_ok = abap_true.
    temp32-a_own = 7.
    temp32-m_own = '120000'.
    INSERT temp32 INTO TABLE lt_rows.
    INSERT INITIAL LINE INTO TABLE lt_rows.

    GET REFERENCE OF lt_rows INTO temp33.
lv_act = mo_out->attri_json_fast( temp33 ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    temp22 = boolc( lv_act CS `"B_TEXT":"deep","M_OWN":"12:00:00","Z_OWN":"z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp22 ).

  ENDMETHOD.

  METHOD include_suffix_identical.

    " the same structure twice, told apart by RENAMING WITH SUFFIX: the
    " members carry the suffixed names, and the name of the include itself
    " (AS s_old) is no member
    DATA lt_rows TYPE ty_t_inc_suffix.
    DATA temp34 TYPE ltcl_fast_json=>ty_s_inc_suffix.
    DATA temp35 LIKE REF TO lt_rows.
DATA lv_act TYPE string.
    DATA temp23 TYPE xsdboolean.
    DATA temp24 TYPE xsdboolean.
    DATA temp25 TYPE xsdboolean.
    CLEAR temp34.
    temp34-key = 1.
    temp34-b_id_old = 10.
    temp34-b_text_old = `before`.
    temp34-b_id_new = 11.
    temp34-b_text_new = `after`.
    temp34-b_ok_new = abap_true.
    INSERT temp34
           INTO TABLE lt_rows.
    INSERT INITIAL LINE INTO TABLE lt_rows.

    GET REFERENCE OF lt_rows INTO temp35.
lv_act = mo_out->attri_json_fast( temp35 ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    temp23 = boolc( lv_act CS `"B_ID_NEW":11,"B_ID_OLD":10,` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp23 ).
    temp24 = boolc( lv_act CS `"B_TEXT_NEW":"after","B_TEXT_OLD":"before","KEY":1}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp24 ).
    temp25 = boolc( lv_act CS `S_OLD` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp25 ).

  ENDMETHOD.

  METHOD include_deep_falls_back.

    " an include that brings a nested structure along: not flat, so the
    " general road - which writes the same document as before
    DATA lt_rows TYPE ty_t_inc_deep.
    DATA temp36 TYPE ltcl_fast_json=>ty_s_inc_deep.
    DATA temp37 LIKE REF TO lt_rows.
    CLEAR temp36.
    temp36-key = 1.
    temp36-id_d = 2.
    INSERT temp36 INTO TABLE lt_rows.

    GET REFERENCE OF lt_rows INTO temp37.
cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( temp37 ) ).

  ENDMETHOD.

  METHOD timestamp_identical.

    " the two time stamp kinds as ajson writes them - an ISO instant in
    " UTC, never empty. Row 1 initial, row 2 a typical one, row 3 a long
    " one with a fraction. The fraction is a half and the time a whole
    " hour on purpose: the transpiled runtime before 2.14.41 copies a packed
    " field through a double (abaplint/transpiler#1962),
    " which holds exactly these and shifts most others by some hundred
    " nanoseconds - a system holds them all. Row 4 carries such a
    " fraction and is only compared, not pinned
    DATA lt_rows TYPE ty_t_stamp.
    DATA temp38 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp39 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp40 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp41 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp42 LIKE REF TO lt_rows.
DATA lv_act TYPE string.
    DATA temp26 TYPE xsdboolean.
    DATA temp27 TYPE xsdboolean.
    DATA temp28 TYPE xsdboolean.
    CLEAR temp38.
    temp38-id = 1.
    INSERT temp38 INTO TABLE lt_rows.
    CLEAR temp39.
    temp39-id = 2.
    temp39-ts = '20240229230000'.
    temp39-tsl = '20240229230000'.
    INSERT temp39 INTO TABLE lt_rows.
    CLEAR temp40.
    temp40-id = 3.
    temp40-ts = '19991231120000'.
    temp40-tsl = '20240229230000.5'.
    INSERT temp40 INTO TABLE lt_rows.
    CLEAR temp41.
    temp41-id = 4.
    temp41-ts = '20240229235959'.
    temp41-tsl = '20240229235959.1234567'.
    INSERT temp41 INTO TABLE lt_rows.

    GET REFERENCE OF lt_rows INTO temp42.
lv_act = mo_out->attri_json_fast( temp42 ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    temp26 = boolc( lv_act CS `{"ID":1,"TS":"0000-00-00T00:00:00Z","TSL":"0000-00-00T00:00:00.0Z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp26 ).
    temp27 = boolc( lv_act CS `{"ID":2,"TS":"2024-02-29T23:00:00Z","TSL":"2024-02-29T23:00:00.0Z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp27 ).
    temp28 = boolc( lv_act CS `{"ID":3,"TS":"1999-12-31T12:00:00Z","TSL":"2024-02-29T23:00:00.5Z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp28 ).

  ENDMETHOD.

  METHOD timestamp_struct_identical.

    " a flat structure with time stamps, row by row
    DATA lt_rows TYPE ty_t_stamp.
    DATA temp43 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp44 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp45 LIKE LINE OF lt_rows.
    DATA lr_row LIKE REF TO temp45.
    CLEAR temp43.
    temp43-id = 1.
    INSERT temp43 INTO TABLE lt_rows.
    CLEAR temp44.
    temp44-id = 2.
    temp44-ts = '20240229230000'.
    temp44-tsl = '20240229230000.5'.
    INSERT temp44 INTO TABLE lt_rows.

    LOOP AT lt_rows REFERENCE INTO lr_row.
      cl_abap_unit_assert=>assert_not_initial( mo_out->attri_json_fast( lr_row ) ).
      cl_abap_unit_assert=>assert_equals( exp = ajson_text( lr_row->* )
                                          act = mo_out->attri_json_fast( lr_row ) ).
    ENDLOOP.

  ENDMETHOD.

  METHOD model_log_identical.

    " the whole model with a table whose row type has an include and both
    " time stamp kinds: the document the tree alone writes
    DATA temp46 TYPE REF TO ltcl_app_fast.
    DATA lo_app LIKE temp46.
    DATA temp47 TYPE ltcl_app_fast=>ty_t_log.
    DATA temp48 LIKE LINE OF temp47.
    DATA temp49 LIKE LINE OF mo_model->mt_attri->*.
    DATA lr_attri LIKE REF TO temp49.
    DATA li_exp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lv_act TYPE string.
    DATA temp29 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp30 TYPE xsdboolean.
    DATA temp50 LIKE REF TO lo_app->mt_log.
    temp46 ?= mo_model->mo_app.
    lo_app = temp46.
    CLEAR temp47.
    CLEAR temp48.
    temp48-id = 1.
    temp48-id_r = 10.
    temp48-name_r = `one`.
    temp48-price_r = '1.50'.
    temp48-ok_r = abap_true.
    temp48-day_r = '20240101'.
    temp48-created_at = '20240229230000'.
    temp48-changed_at = '20240229230000.5'.
    INSERT temp48 INTO TABLE temp47.
    CLEAR temp48.
    INSERT temp48 INTO TABLE temp47.
    lo_app->mt_log = temp47.
    mo_model->main_attri_refresh( ).
    LOOP AT mo_model->mt_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE name = `MT_LOG`.
      lr_attri->bind        = abap_true.
      lr_attri->name_client = |/{ lr_attri->name }|.
    ENDLOOP.

    li_exp = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MT_LOG`
                 iv_val          = lo_app->mt_log ).

    CREATE OBJECT temp29 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_act = temp29->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = lv_act ).
    temp30 = boolc( lv_act CS `{"MT_LOG":[{"CHANGED_AT":"2024-02-29T23:00:00.5Z","CREATED_AT":"2024-02-29T23:00:00Z","DAY_R":"2024-01-01",` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp30 ).
    " through the fast path, not the tree: the row type is taken
    GET REFERENCE OF lo_app->mt_log INTO temp50.
cl_abap_unit_assert=>assert_not_initial( mo_out->attri_json_fast( temp50 ) ).

  ENDMETHOD.

  METHOD model_identical.

    " the whole model: a bound table and a bound structure through the fast
    " path, a bound scalar through the tree - the document is what the
    " tree alone wrote before (a string node per bound attribute)
    DATA temp51 TYPE REF TO ltcl_app_fast.
    DATA lo_app LIKE temp51.
    DATA temp52 TYPE ltcl_app_fast=>ty_t_row.
    DATA temp53 LIKE LINE OF temp52.
    DATA temp54 LIKE LINE OF mo_model->mt_attri->*.
    DATA lr_attri LIKE REF TO temp54.
    DATA li_exp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lv_act TYPE string.
    DATA temp30 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp31 TYPE xsdboolean.
    DATA temp32 TYPE xsdboolean.
    temp51 ?= mo_model->mo_app.
    lo_app = temp51.
    CLEAR temp52.
    CLEAR temp53.
    temp53-id = 1.
    temp53-name = `one`.
    temp53-price = '1.50'.
    temp53-ok = abap_true.
    temp53-day = '20240101'.
    INSERT temp53 INTO TABLE temp52.
    CLEAR temp53.
    temp53-id = 2.
    temp53-name = `t"wo`.
    INSERT temp53 INTO TABLE temp52.
    CLEAR temp53.
    INSERT temp53 INTO TABLE temp52.
    lo_app->mt_rows = temp52.
    CLEAR lo_app->ms_head.
    lo_app->ms_head-id = 9.
    lo_app->ms_head-name = `head`.
    lo_app->mv_title = `title`.
    mo_model->main_attri_refresh( ).
    LOOP AT mo_model->mt_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE name = `MT_ROWS` OR name = `MS_HEAD` OR name = `MV_TITLE`.
      lr_attri->bind        = abap_true.
      lr_attri->name_client = |/{ lr_attri->name }|.
    ENDLOOP.

    li_exp = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MT_ROWS`
                 iv_val          = lo_app->mt_rows ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MS_HEAD`
                 iv_val          = lo_app->ms_head ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MV_TITLE`
                 iv_val          = lo_app->mv_title ).

    CREATE OBJECT temp30 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_act = temp30->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = lv_act ).
    temp31 = boolc( lv_act CS `"MT_ROWS":[{"DAY":"2024-01-01","ID":1,"NAME":"one","OK":true,"PRICE":1.50},` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp31 ).
    temp32 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp32 ).

  ENDMETHOD.

  METHOD json_below_fast_struct.

    " ms_head is bound as a whole and travels as a token - and its component
    " NAME is bound once more with json = abap_true, to arrive as the object
    " its text holds. Set below the token, a string node, the object never
    " reached the document: NAME arrived as the quoted string
    DATA temp55 TYPE REF TO ltcl_app_fast.
    DATA lo_app LIKE temp55.
    DATA temp56 LIKE REF TO lo_app->ms_head.
DATA lr_head TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp57 LIKE REF TO lo_app->ms_head-name.
DATA lr_name TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA li_exp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lv_act TYPE string.
    DATA temp33 TYPE xsdboolean.
    DATA temp34 TYPE xsdboolean.
    DATA temp58 TYPE string_table.
    DATA temp60 TYPE string_table.
    temp55 ?= mo_model->mo_app.
    lo_app = temp55.
    CLEAR lo_app->ms_head.
    lo_app->ms_head-id = 9.
    lo_app->ms_head-name = `{"a":1}`.
    mo_model->main_attri_refresh( ).
    GET REFERENCE OF lo_app->ms_head INTO temp56.
lr_head = mo_model->main_attri_search( temp56 ).
    lr_head->bind        = abap_true.
    lr_head->name_client = `/MS_HEAD`.
    GET REFERENCE OF lo_app->ms_head-name INTO temp57.
lr_name = mo_model->main_attri_search( temp57 ).
    lr_name->bind        = abap_true.
    lr_name->check_json  = abap_true.
    lr_name->name_client = `/MS_HEAD/NAME`.

    " what the tree alone writes: the structure, then the member replaced
    li_exp = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MS_HEAD`
                 iv_val          = lo_app->ms_head ).
    li_exp->set( iv_path = `/MS_HEAD/NAME`
                 iv_val  = /z2ui5/cl_ui5_ajs=>parse( lo_app->ms_head-name ) ).

    lv_act = mo_out->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = lv_act ).
    temp33 = boolc( lv_act CS `"NAME":{"a":1}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp33 ).
    temp34 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp34 ).

    " a structure with no such component below it keeps the token road
    CLEAR temp58.
    INSERT `/MS_HEADER/NAME` INTO TABLE temp58.
    INSERT `/MT_ROWS` INTO TABLE temp58.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = mo_out->check_json_token_path(
                                          ir_attri     = lr_head
                                          it_json_path = temp58 ) ).
    CLEAR temp60.
    INSERT `/MS_HEAD/NAME` INTO TABLE temp60.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = mo_out->check_json_token_path(
                                           ir_attri     = lr_head
                                           it_json_path = temp60 ) ).

  ENDMETHOD.

  METHOD differ_on_retyped_ref.

    " the app created the reference anew with another type: 1 as a number
    " before, `1` as a text after. Compared as values the two are converted
    " and come out equal (and tables of two line types are not comparable
    " at all) - another type is a change
    DATA lr_before TYPE REF TO data.
    DATA lr_after  TYPE REF TO data.
    FIELD-SYMBOLS <before> TYPE any.
    FIELD-SYMBOLS <after>  TYPE any.

    CREATE DATA lr_before TYPE i.
    ASSIGN lr_before->* TO <before>.
    <before> = 1.
    CREATE DATA lr_after TYPE string.
    ASSIGN lr_after->* TO <after>.
    <after> = `1`.

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = mo_out->values_differ( ir_before = lr_before
                                                             ir_after  = lr_after
                                                             iv_kind   = `g`
                                                             iv_name   = `MR_VALUE->*` ) ).

    " the same type and the same value: no change, behind a reference too
    CREATE DATA lr_after TYPE i.
    ASSIGN lr_after->* TO <after>.
    <after> = 1.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = mo_out->values_differ( ir_before = lr_before
                                                              ir_after  = lr_after
                                                              iv_kind   = `I`
                                                              iv_name   = `MR_VALUE->*` ) ).

  ENDMETHOD.

  METHOD model_dollar_and_token.

    " values a splice must not read as anything: a `$&` and `$1` (what the
    " transpiled runtime's replace( ) reads as a pattern), a value that
    " looks like a token of this very path, in a cell and in the scalar
    " the tree writes before the table
    DATA temp62 TYPE REF TO ltcl_app_fast.
    DATA lo_app LIKE temp62.
    DATA temp63 TYPE ltcl_app_fast=>ty_t_row.
    DATA temp64 LIKE LINE OF temp63.
    DATA temp65 LIKE LINE OF mo_model->mt_attri->*.
    DATA lr_attri LIKE REF TO temp65.
    DATA li_exp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp66 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    temp62 ?= mo_model->mo_app.
    lo_app = temp62.
    CLEAR temp63.
    temp64-id = 1.
    temp64-name = `$& $1 $$ z2ui5-fast-x-1`.
    INSERT temp64 INTO TABLE temp63.
    lo_app->mt_rows  = temp63.
    lo_app->mv_title = |"z2ui5-fast-00000000000000000000000000000000-1"|.
    mo_model->main_attri_refresh( ).
    LOOP AT mo_model->mt_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE name = `MT_ROWS` OR name = `MV_TITLE`.
      lr_attri->bind        = abap_true.
      lr_attri->name_client = |/{ lr_attri->name }|.
    ENDLOOP.

    li_exp = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MT_ROWS`
                 iv_val          = lo_app->mt_rows ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MV_TITLE`
                 iv_val          = lo_app->mv_title ).

    CREATE OBJECT temp66 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = temp66->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD splice_any_order.

    " one pass, whatever order the document holds the tokens in: the third
    " token first, a scalar between two tokens, the JSON of one carrying
    " what a replace( ) would read as a pattern and what looks like the
    " token that follows it - spliced text is not searched again
    DATA ls_fast TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast_state.
    DATA temp67 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA temp68 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA temp69 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA lv_json TYPE string.
    ls_fast-uuid = `U1`.
    CLEAR temp67.
    temp67-token = `z2ui5-fast-U1-1`.
    temp67-json = `[{"A":"$& $1 \"z2ui5-fast-U1-2\""}]`.
    INSERT temp67 INTO TABLE ls_fast-t_token.
    CLEAR temp68.
    temp68-token = `z2ui5-fast-U1-2`.
    temp68-json = `[]`.
    INSERT temp68 INTO TABLE ls_fast-t_token.
    CLEAR temp69.
    temp69-token = `z2ui5-fast-U1-3`.
    temp69-json = `{"B":1}`.
    INSERT temp69 INTO TABLE ls_fast-t_token.
    lv_json = `{"C":"z2ui5-fast-U1-3","D":"z2ui5-fast-U1-1","E":"x","F":"z2ui5-fast-U1-2"}`.

    /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                              CHANGING  cv_json   = lv_json ).

    cl_abap_unit_assert=>assert_equals(
        exp = `{"C":{"B":1},"D":[{"A":"$& $1 \"z2ui5-fast-U1-2\""}],"E":"x","F":[]}`
        act = lv_json ).

  ENDMETHOD.

  METHOD splice_no_token.

    " nothing took the fast path: the document is not touched
    DATA ls_fast TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast_state.
    DATA lv_json TYPE string.
    lv_json = `{"A":"z2ui5-fast--1"}`.

    /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                              CHANGING  cv_json   = lv_json ).

    cl_abap_unit_assert=>assert_equals( exp = `{"A":"z2ui5-fast--1"}`
                                        act = lv_json ).

  ENDMETHOD.

  METHOD splice_token_lost.

    " a token the document does not hold, and one it holds twice: both are
    " a table missing from the model, and both are refused
    DATA ls_fast TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast_state.
    DATA temp70 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA temp71 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA lv_json TYPE string.
        DATA lx_lost TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp35 TYPE xsdboolean.
        DATA lx_twice TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp36 TYPE xsdboolean.
    ls_fast-uuid = `U1`.
    CLEAR temp70.
    temp70-token = `z2ui5-fast-U1-1`.
    temp70-json = `[]`.
    INSERT temp70 INTO TABLE ls_fast-t_token.
    CLEAR temp71.
    temp71-token = `z2ui5-fast-U1-2`.
    temp71-json = `[]`.
    INSERT temp71 INTO TABLE ls_fast-t_token.

    lv_json = `{"A":"z2ui5-fast-U1-2"}`.
    TRY.
        /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                                  CHANGING  cv_json   = lv_json ).
        cl_abap_unit_assert=>fail( `a lost token must be refused` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_lost.
        temp35 = boolc( lx_lost->get_text( ) CS `MODEL_FAST_PATH_TOKEN_LOST` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp35 ).
    ENDTRY.

    lv_json = `{"A":"z2ui5-fast-U1-1","B":"z2ui5-fast-U1-1"}`.
    TRY.
        /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                                  CHANGING  cv_json   = lv_json ).
        cl_abap_unit_assert=>fail( `a token written twice must be refused` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_twice.
        temp36 = boolc( lx_twice->get_text( ) CS `MODEL_FAST_PATH_TOKEN_LOST` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp36 ).
    ENDTRY.

  ENDMETHOD.

  METHOD splice_lost_token_skipped.

    " a token the tree cannot write (main_json_stringify marked it lost)
    " is not expected in the document - every other one still is
    DATA ls_fast TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast_state.
    DATA temp72 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA temp73 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA lv_json TYPE string.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp37 TYPE xsdboolean.
    ls_fast-uuid = `U1`.
    CLEAR temp72.
    temp72-token = `z2ui5-fast-U1-1`.
    temp72-json = `[1]`.
    temp72-lost = abap_true.
    INSERT temp72 INTO TABLE ls_fast-t_token.
    CLEAR temp73.
    temp73-token = `z2ui5-fast-U1-2`.
    temp73-json = `[2]`.
    INSERT temp73 INTO TABLE ls_fast-t_token.
    lv_json = `{"A":"z2ui5-fast-U1-2"}`.

    /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                              CHANGING  cv_json   = lv_json ).

    cl_abap_unit_assert=>assert_equals( exp = `{"A":[2]}`
                                        act = lv_json ).

    " but a token marked lost that the document holds after all is the
    " inconsistency the error is for
    lv_json = `{"A":"z2ui5-fast-U1-1","B":"z2ui5-fast-U1-2"}`.
    TRY.
        /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                                  CHANGING  cv_json   = lv_json ).
        cl_abap_unit_assert=>fail( `a lost token in the document must be refused` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp37 = boolc( lx->get_text( ) CS `MODEL_FAST_PATH_TOKEN_LOST` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp37 ).
    ENDTRY.

  ENDMETHOD.

  METHOD tm_pop_bind.

    DATA lr_val TYPE REF TO data.
    FIELD-SYMBOLS <row>    TYPE any.
    FIELD-SYMBOLS <fixval> TYPE any.
    FIELD-SYMBOLS <val>    TYPE any.
    FIELD-SYMBOLS <struc>  TYPE any.

    DATA lo_bind TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA lv_field LIKE LINE OF io_app->mt_field.
      DATA temp74 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
      DATA temp75 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    CREATE OBJECT lo_bind TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = io_cont.
    ASSIGN io_app->ms_data_row->* TO <row>.
    ASSIGN io_app->ms_fixval->* TO <fixval>.
    LOOP AT io_app->mt_field INTO lv_field.
      ASSIGN COMPONENT lv_field OF STRUCTURE <row> TO <val>.
      cl_abap_unit_assert=>assert_subrc( ).
      GET REFERENCE OF <val> INTO lr_val.
      CLEAR temp74.
      temp74-path_only = abap_true.
      INSERT lo_bind->main( val    = lr_val
                            config = temp74 ) INTO TABLE result.
      ASSIGN COMPONENT lv_field OF STRUCTURE <fixval> TO <struc>.
      cl_abap_unit_assert=>assert_subrc( ).
      GET REFERENCE OF <struc> INTO lr_val.
      CLEAR temp75.
      temp75-path_only = abap_true.
      INSERT lo_bind->main( val    = lr_val
                            config = temp75 ) INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD tm_pop_ajson_text.

    DATA li_exp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp76 LIKE LINE OF io_cont->mt_attri->*.
    DATA lr_attri LIKE REF TO temp76.
      DATA lr_ref TYPE REF TO data.
      FIELD-SYMBOLS <val> TYPE data.
    li_exp = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = io_cont->mt_attri app = io_cont->mo_app.
    LOOP AT io_cont->mt_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE bind = abap_true.
      lr_ref = lo_model->attri_get_val_ref( lr_attri->name ).
      ASSIGN lr_ref->* TO <val>.
      li_exp->set( iv_ignore_empty = abap_false
                   iv_path         = lr_attri->name_client
                   iv_val          = <val> ).
    ENDLOOP.
    result = li_exp->stringify( ).

  ENDMETHOD.

  METHOD tm_pop_namespaced_fields.

    " a "large" DDIC table: its own fields, a long one, and the fields an
    " industry solution or a customer namespace appended - the shape that
    " raised MODEL_FAST_PATH_TOKEN_LOST on the first rendering of the popup
    DATA lo_app TYPE REF TO ltcl_app_tm_pop.
    DATA temp77 TYPE string_table.
      DATA temp79 LIKE LINE OF lo_app->mt_field.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lt_path TYPE string_table.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_act TYPE string.
    DATA temp31 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp38 TYPE xsdboolean.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lv_field LIKE LINE OF lo_app->mt_field.
      DATA lv_val_path LIKE LINE OF lt_path.
      FIELD-SYMBOLS <temp32> LIKE LINE OF lt_path.
      DATA temp33 LIKE sy-tabix.
      DATA lv_fix_path LIKE LINE OF lt_path.
      FIELD-SYMBOLS <temp34> LIKE LINE OF lt_path.
      DATA temp35 LIKE sy-tabix.
      DATA temp39 TYPE xsdboolean.
    FIELD-SYMBOLS <temp80> LIKE LINE OF lt_path.
    DATA temp81 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_tm_pop.
    CLEAR temp77.
    INSERT `MANDT` INTO TABLE temp77.
    INSERT `MATNR` INTO TABLE temp77.
    INSERT `ERSDA` INTO TABLE temp77.
    INSERT `ZZ_A_RATHER_LONG_FIELD_NAME_XX` INTO TABLE temp77.
    INSERT `/CWM/XCWMAT` INTO TABLE temp77.
    INSERT `/CWM/VALUM` INTO TABLE temp77.
    INSERT `/VSO/R_TILT_IND` INTO TABLE temp77.
    INSERT `/SAPMP/KADU` INTO TABLE temp77.
    lo_app->mt_field = temp77.
    DO 30 TIMES.
      temp79 = |F{ sy-index }|.
      INSERT temp79 INTO TABLE lo_app->mt_field.
    ENDDO.
    lo_app->build( ).
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.

    lt_path = tm_pop_bind( io_app  = lo_app
                                 io_cont = lo_cont ).

    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp31 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_act = temp31->main_json_stringify( ).

    " the document the general road writes, and no token left in it
    cl_abap_unit_assert=>assert_equals( exp = tm_pop_ajson_text( lo_cont )
                                        act = lv_act ).
    temp38 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp38 ).

    " every binding path is one UI5 resolves - no empty segment, at which
    " sap.ui.model.json.JSONModel stops walking - and finds the field's
    " value and its fixed values in the document
    li_doc = /z2ui5/cl_ui5_ajs=>parse( lv_act ).
    LOOP AT lo_app->mt_field INTO lv_field.
      temp33 = sy-tabix.
      READ TABLE lt_path INDEX 2 * sy-tabix - 1 ASSIGNING <temp32>.
      sy-tabix = temp33.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      lv_val_path = <temp32>.
      temp35 = sy-tabix.
      READ TABLE lt_path INDEX 2 * sy-tabix ASSIGNING <temp34>.
      sy-tabix = temp35.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      lv_fix_path = <temp34>.
      temp39 = boolc( lv_val_path CS `//` OR lv_fix_path CS `//` ).
      cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp39
                                         msg = |empty path segment for { lv_field }| ).
      cl_abap_unit_assert=>assert_equals( exp = |v-{ lv_field }|
                                          act = li_doc->get_string( lv_val_path )
                                          msg = |value of { lv_field }| ).
      cl_abap_unit_assert=>assert_equals( exp = |a of { lv_field }|
                                          act = li_doc->get_string( |{ lv_fix_path }/1/DESCR| )
                                          msg = |fixed values of { lv_field }| ).
    ENDLOOP.
    temp81 = sy-tabix.
    READ TABLE lt_path INDEX 10 ASSIGNING <temp80>.
    sy-tabix = temp81.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `/MS_FIXVAL/CWM/XCWMAT`
                                        act = <temp80> ).

  ENDMETHOD.

  METHOD tm_pop_legacy_double_slash.

    " a session started before the fix: its draft keeps the client names
    " the bind wrote then (main_attri_db_load takes name_client over), with
    " the empty segment ajson files under a path no parent walks. Not a
    " fast path case - the general road, which writes what it always wrote
    DATA lo_app TYPE REF TO ltcl_app_tm_pop.
    DATA temp82 TYPE string_table.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA temp84 LIKE LINE OF lo_cont->mt_attri->*.
    DATA lr_attri LIKE REF TO temp84.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_act TYPE string.
    DATA temp36 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp40 TYPE xsdboolean.
    DATA temp41 TYPE xsdboolean.
    CREATE OBJECT lo_app TYPE ltcl_app_tm_pop.
    CLEAR temp82.
    INSERT `MATNR` INTO TABLE temp82.
    INSERT `/CWM/XCWMAT` INTO TABLE temp82.
    lo_app->mt_field = temp82.
    lo_app->build( ).
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.
    tm_pop_bind( io_app  = lo_app
                 io_cont = lo_cont ).
    LOOP AT lo_cont->mt_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE bind = abap_true.
      lr_attri->name_client = replace( val  = lr_attri->name_client
                                       sub  = `/CWM/`
                                       with = `//CWM/` ).
    ENDLOOP.

    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp36 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_act = temp36->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = tm_pop_ajson_text( lo_cont )
                                        act = lv_act ).
    temp40 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp40 ).
    temp41 = boolc( lv_act CS `"MATNR":[{"DESCR":"a of MATNR"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp41 ).

  ENDMETHOD.

  METHOD tm_pop_token_overwritten.

    " a field named like the namespace of another: /CWM/XCWMAT sorts before
    " CWM and sits below it in the document, so the later set of CWM
    " replaces the node holding the first token. The general road loses
    " that value the same way - the document is the same, not an error
    DATA lo_app TYPE REF TO ltcl_app_tm_pop.
    DATA temp85 TYPE string_table.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_act TYPE string.
    DATA temp37 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp42 TYPE xsdboolean.
    DATA temp43 TYPE xsdboolean.
    CREATE OBJECT lo_app TYPE ltcl_app_tm_pop.
    CLEAR temp85.
    INSERT `/CWM/XCWMAT` INTO TABLE temp85.
    INSERT `CWM` INTO TABLE temp85.
    INSERT `MATNR` INTO TABLE temp85.
    lo_app->mt_field = temp85.
    lo_app->build( ).
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.
    tm_pop_bind( io_app  = lo_app
                 io_cont = lo_cont ).

    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp37 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_act = temp37->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = tm_pop_ajson_text( lo_cont )
                                        act = lv_act ).
    temp42 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp42 ).
    temp43 = boolc( lv_act CS `"CWM":[{"DESCR":"a of CWM"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp43 ).

  ENDMETHOD.

  METHOD ns_setup.
    DATA lo_bind TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA temp87 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp88 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.

    CREATE OBJECT eo_app.
    eo_app->build( ).
    CREATE OBJECT eo_cont.
    eo_cont->mo_app = eo_app.
    CREATE OBJECT lo_bind TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = eo_cont.
    CLEAR temp87.
    temp87-path_only = abap_true.
    INSERT lo_bind->main( val    = eo_app->mr_tab
                          config = temp87 ) INTO TABLE et_path.
    CLEAR temp88.
    temp88-path_only = abap_true.
    INSERT lo_bind->main( val    = eo_app->mr_deep
                          config = temp88 ) INTO TABLE et_path.

  ENDMETHOD.

  METHOD string_cells.

    DATA temp89 TYPE string_table.
    DATA temp38 LIKE LINE OF temp89.
    DATA temp39 LIKE LINE OF temp89.
    DATA temp40 LIKE LINE OF temp89.
    DATA lt_text LIKE temp89.
    DATA lv_text LIKE LINE OF lt_text.
    CLEAR temp89.
    INSERT `` INTO TABLE temp89.
    INSERT ` ` INTO TABLE temp89.
    INSERT `text` INTO TABLE temp89.
    INSERT `a"b` INTO TABLE temp89.
    INSERT `a\b` INTO TABLE temp89.
    temp38 = |a\tb|.
    INSERT temp38 INTO TABLE temp89.
    temp39 = |a\nb|.
    INSERT temp39 INTO TABLE temp89.
    temp40 = |a\rb|.
    INSERT temp40 INTO TABLE temp89.
    lt_text = temp89.
    LOOP AT lt_text INTO lv_text.
      cl_abap_unit_assert=>assert_equals(
          exp = |"{ /z2ui5/cl_ui5_util_context=>c_escape_json( lv_text ) }"|
          act = /z2ui5/cl_ui5_srv_mdl_out=>json_cell( iv_cell = lv_text
                                                     iv_kind = `S` ) ).
    ENDLOOP.

  ENDMETHOD.

  METHOD ns_duplicate_groups.

    DATA lt_member TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_ns_member.
    DATA temp91 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_ns_member.
    DATA temp92 LIKE LINE OF temp91.
    FIELD-SYMBOLS <temp93> LIKE LINE OF lt_member.
    DATA temp94 LIKE sy-tabix.
    FIELD-SYMBOLS <temp95> LIKE LINE OF lt_member.
    DATA temp96 LIKE sy-tabix.
    FIELD-SYMBOLS <temp97> LIKE LINE OF lt_member.
    DATA temp98 LIKE sy-tabix.
    CLEAR temp91.
    CLEAR temp92.
    temp92-key = `ABC`.
    temp92-sub = `Z`.
    INSERT temp92 INTO TABLE temp91.
    CLEAR temp92.
    temp92-key = `DEF`.
    INSERT temp92 INTO TABLE temp91.
    CLEAR temp92.
    temp92-key = `ABC`.
    INSERT temp92 INTO TABLE temp91.
    CLEAR temp92.
    temp92-key = `DEF`.
    temp92-sub = `X`.
    INSERT temp92 INTO TABLE temp91.
    CLEAR temp92.
    temp92-key = `ABC`.
    temp92-sub = `A`.
    INSERT temp92 INTO TABLE temp91.
    lt_member = temp91.
    /z2ui5/cl_ui5_srv_mdl_out=>ns_members_order( CHANGING ct_member = lt_member ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lt_member ) ).
    temp94 = sy-tabix.
    READ TABLE lt_member INDEX 1 ASSIGNING <temp93>.
    sy-tabix = temp94.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `A`
                                        act = <temp93>-sub ).
    temp96 = sy-tabix.
    READ TABLE lt_member INDEX 2 ASSIGNING <temp95>.
    sy-tabix = temp96.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Z`
                                        act = <temp95>-sub ).
    temp98 = sy-tabix.
    READ TABLE lt_member INDEX 3 ASSIGNING <temp97>.
    sy-tabix = temp98.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `X`
                                        act = <temp97>-sub ).

  ENDMETHOD.

  METHOD ns_fast_path_grouped.

    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lt_path TYPE string_table.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_exp TYPE string.
    DATA temp99 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA li_tree TYPE REF TO /z2ui5/cl_ui5_ajs.
    FIELD-SYMBOLS <tab> TYPE any.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp41 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    FIELD-SYMBOLS <temp100> LIKE LINE OF lt_path.
    DATA temp101 LIKE sy-tabix.
    ns_setup( IMPORTING eo_app  = lo_app
                        eo_cont = lo_cont
                        et_path = lt_path ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.

    lv_exp = |[\{"AA_FIRST":"A1","CWM":\{"VALUM":10,"XCWMAT":"X1"\},"MATNR":"M1","VSO":\{"R_TILT":"T1"\}\},| &&
                   |\{"AA_FIRST":"A2","CWM":\{"VALUM":20,"XCWMAT":"X2"\},"MATNR":"M2","VSO":\{"R_TILT":"T2"\}\}]|.
    CREATE OBJECT temp99 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = temp99->attri_json_fast( lo_app->mr_tab ) ).

    " the general road writes the same text for the same table
    li_tree = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    ASSIGN lo_app->mr_tab->* TO <tab>.
    li_tree->set( iv_ignore_empty = abap_false
                  iv_path         = `/`
                  iv_val          = <tab> ).
    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = /z2ui5/cl_ui5_srv_mdl_out=>json_ns_text( li_tree->mt_json_tree ) ).

    " and the model carries it, a relative row path resolves in it
    CREATE OBJECT temp41 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_doc = /z2ui5/cl_ui5_ajs=>parse( temp41->main_json_stringify( ) ).
    temp101 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp100>.
    sy-tabix = temp101.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `X2`
                                        act = li_doc->get_string( |{ <temp100> }/2/CWM/XCWMAT| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CWM/XCWMAT`
                                        act = /z2ui5/cl_ui5_view_builder=>component_path( `/CWM/XCWMAT` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MATNR`
                                        act = /z2ui5/cl_ui5_view_builder=>component_path( `MATNR` ) ).

  ENDMETHOD.

  METHOD ns_struct_grouped.

    DATA lo_app TYPE REF TO ltcl_app_ns.
    CREATE OBJECT lo_app TYPE ltcl_app_ns.
    lo_app->build( ).
    cl_abap_unit_assert=>assert_equals(
        exp = `{"AA_FIRST":"A1","CWM":{"VALUM":10,"XCWMAT":"X1"},"MATNR":"M1","VSO":{"R_TILT":"T1"}}`
        act = mo_out->attri_json_fast( lo_app->mr_row ) ).

  ENDMETHOD.

  METHOD ns_general_road_grouped.

    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lt_path TYPE string_table.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp102 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lv_act TYPE string.
    DATA temp42 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp44 TYPE xsdboolean.
    DATA temp45 TYPE xsdboolean.
    DATA temp46 TYPE xsdboolean.
    DATA temp47 TYPE xsdboolean.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    FIELD-SYMBOLS <temp103> LIKE LINE OF lt_path.
    DATA temp104 LIKE sy-tabix.
    ns_setup( IMPORTING eo_app  = lo_app
                        eo_cont = lo_cont
                        et_path = lt_path ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    " a deep row is no fast path case
    CREATE OBJECT temp102 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    cl_abap_unit_assert=>assert_initial( temp102->attri_json_fast( lo_app->mr_deep ) ).

    CREATE OBJECT temp42 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_act = temp42->main_json_stringify( ).
    temp44 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp44 ).
    temp45 = boolc( lv_act CS `"/` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp45 ).
    temp46 = boolc( lv_act CS
`[{"ABC":{"ITEMS":[{"AA_FIRST":"A1","CWM":{"VALUM":10,"XCWMAT":"X1"},"MATNR":"M1","VSO":{"R_TILT":"T1"}},` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp46 ).
    temp47 = boolc( lv_act CS `],"NOTE":"note"},"ID":1}]` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp47 ).
    li_doc = /z2ui5/cl_ui5_ajs=>parse( lv_act ).
    temp104 = sy-tabix.
    READ TABLE lt_path INDEX 2 ASSIGNING <temp103>.
    sy-tabix = temp104.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `X2`
                                        act = li_doc->get_string( |{ <temp103> }/1/ABC/ITEMS/2/CWM/XCWMAT| ) ).

  ENDMETHOD.

  METHOD ns_text_plain_identical.

    " the renderer of the general road writes what ajson writes for a value
    " without a namespace - the shapes the identity tests above hold
    DATA lt_rows TYPE ltcl_fast_json=>ty_t_kinds.
    DATA li_tree TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lt_nested TYPE ty_t_nested.
    DATA temp105 TYPE ltcl_fast_json=>ty_t_nested.
    DATA temp106 LIKE LINE OF temp105.
    DATA temp107 LIKE REF TO lt_rows.
    lt_rows = rows( ).
    li_tree = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_tree->set( iv_ignore_empty = abap_false
                  iv_path         = `/`
                  iv_val          = lt_rows ).
    cl_abap_unit_assert=>assert_equals( exp = li_tree->stringify( )
                                        act = /z2ui5/cl_ui5_srv_mdl_out=>json_ns_text( li_tree->mt_json_tree ) ).

    CLEAR temp105.
    temp106-id = 1.
    INSERT temp106 INTO TABLE temp105.
    temp106-id = 2.
    INSERT temp106 INTO TABLE temp105.
    lt_nested = temp105.
    li_tree = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_tree->set( iv_ignore_empty = abap_false
                  iv_path         = `/`
                  iv_val          = lt_nested ).
    cl_abap_unit_assert=>assert_equals( exp = li_tree->stringify( )
                                        act = /z2ui5/cl_ui5_srv_mdl_out=>json_ns_text( li_tree->mt_json_tree ) ).

    " and the plain table on the fast path is the text ajson writes
    GET REFERENCE OF lt_rows INTO temp107.
cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = mo_out->attri_json_fast( temp107 ) ).

  ENDMETHOD.

  METHOD ns_omit_initial_grouped.

    " omit_initial is a filter on the compatibility branch - the namespace
    " is grouped there too, the initial cells left out (the test filter
    " drops an initial string; a namespace left without a member is gone)
    DATA lo_app TYPE REF TO ltcl_app_ns.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE data.
    DATA temp48 TYPE xsdboolean.
    FIELD-SYMBOLS <cell> TYPE any.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lo_client TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA temp108 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_act TYPE string.
    DATA temp43 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp49 TYPE xsdboolean.
    CREATE OBJECT lo_app TYPE ltcl_app_ns.
    lo_app->build( ).
    ASSIGN lo_app->mr_tab->* TO <tab>.
    DELETE <tab> FROM 2.
    " the row first: the transpiled runtime assigns the ROW for a component
    " of a table expression (ASSIGN COMPONENT ... OF STRUCTURE <tab>[ 1 ])
    READ TABLE <tab> INDEX 1 ASSIGNING <row>.
    temp48 = boolc( <row> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp48 ).
    ASSIGN COMPONENT `/CWM/XCWMAT` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    CLEAR <cell>.
    ASSIGN COMPONENT `/VSO/R_TILT` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    CLEAR <cell>.
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.
    CREATE OBJECT lo_client TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = lo_cont.
    CLEAR temp108.
    temp108-path_only = abap_true.
    CREATE OBJECT temp108-custom_filter TYPE ltcl_shp_filter.
    lo_client->main( val    = lo_app->mr_tab
                     config = temp108 ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp43 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_act = temp43->main_json_stringify( ).
    temp49 = boolc( lv_act CS `[{"AA_FIRST":"A1","CWM":{"VALUM":10},"MATNR":"M1"}]` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
        act = temp49
        msg = lv_act ).

  ENDMETHOD.

  METHOD ns_delta_applied.

    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lt_path TYPE string_table.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp109 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA li_front LIKE temp109.
    FIELD-SYMBOLS <temp110> LIKE LINE OF lt_path.
    DATA temp111 LIKE sy-tabix.
    FIELD-SYMBOLS <temp112> LIKE LINE OF lt_path.
    DATA temp113 LIKE sy-tabix.
    FIELD-SYMBOLS <temp114> LIKE LINE OF lt_path.
    DATA temp115 LIKE sy-tabix.
    DATA temp116 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row_1> TYPE data.
    FIELD-SYMBOLS <row_2> TYPE data.
    FIELD-SYMBOLS <temp117> LIKE LINE OF lo_model->mt_skipped.
    DATA temp118 LIKE sy-tabix.
    FIELD-SYMBOLS <temp119> LIKE LINE OF lo_model->mt_skipped.
    DATA temp120 LIKE sy-tabix.
    ns_setup( IMPORTING eo_app  = lo_app
                        eo_cont = lo_cont
                        et_path = lt_path ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    " what Lib.buildDeltaFromPaths sends for an edit at /<table>/1/CWM/XCWMAT:
    " the row's member CWM whole, read from the client's model
    temp109 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    li_front = temp109.
    temp111 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp110>.
    sy-tabix = temp111.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp110> }/__delta/1/CWM/XCWMAT|
                   iv_val  = `edited` ).
    temp113 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp112>.
    sy-tabix = temp113.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp112> }/__delta/1/CWM/VALUM|
                   iv_val  = `abc` ).
    temp115 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp114>.
    sy-tabix = temp115.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp114> }/__delta/1/MATNR|
                   iv_val  = `M-edited` ).
    CREATE OBJECT temp116 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp116->main_json_to_attri( li_front ).

    ASSIGN lo_app->mr_tab->* TO <tab>.
    READ TABLE <tab> INDEX 1 ASSIGNING <row_1>.
    READ TABLE <tab> INDEX 2 ASSIGNING <row_2>.
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = ltcl_app_ns=>cell( is_row  = <row_2>
                                                                 iv_name = `/CWM/XCWMAT` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `M-edited`
                                        act = ltcl_app_ns=>cell( is_row  = <row_2>
                                                                 iv_name = `MATNR` ) ).
    " row 1 untouched
    cl_abap_unit_assert=>assert_equals( exp = `X1`
                                        act = ltcl_app_ns=>cell( is_row  = <row_1>
                                                                 iv_name = `/CWM/XCWMAT` ) ).
    " a refused cell is traced under the component's own name, its old
    " value kept
    cl_abap_unit_assert=>assert_equals( exp = `20`
                                        act = condense( ltcl_app_ns=>cell( is_row  = <row_2>
                                                                           iv_name = `/CWM/VALUM` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp118 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp117>.
    sy-tabix = temp118.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `/CWM/VALUM`
                                        act = <temp117>-field ).
    temp120 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp119>.
    sy-tabix = temp120.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = <temp119>-row ).

  ENDMETHOD.

  METHOD ns_whole_value_applied.

    " the table sent whole - what the client ships for an edit it cannot
    " express as a row delta (Lib.buildDeltaFromPaths): the array as the
    " model holds it, the namespaces as levels of the rows
    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lt_path TYPE string_table.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA li_out TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp44 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp121 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA li_front LIKE temp121.
    FIELD-SYMBOLS <temp122> LIKE LINE OF lt_path.
    DATA temp123 LIKE sy-tabix.
    FIELD-SYMBOLS <temp45> LIKE LINE OF lt_path.
    DATA temp46 LIKE sy-tabix.
    FIELD-SYMBOLS <temp124> LIKE LINE OF lt_path.
    DATA temp125 LIKE sy-tabix.
    FIELD-SYMBOLS <temp126> LIKE LINE OF lt_path.
    DATA temp127 LIKE sy-tabix.
    DATA temp128 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row_1> TYPE data.
    FIELD-SYMBOLS <row_2> TYPE data.
    ns_setup( IMPORTING eo_app  = lo_app
                        eo_cont = lo_cont
                        et_path = lt_path ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp44 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_out = /z2ui5/cl_ui5_ajs=>parse( temp44->main_json_stringify( ) ).
    temp121 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    li_front = temp121.
    temp123 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp122>.
    sy-tabix = temp123.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp46 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp45>.
    sy-tabix = temp46.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = <temp122>
                   iv_val  = li_out->slice( <temp45> ) ).
    temp125 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp124>.
    sy-tabix = temp125.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp124> }/1/CWM/XCWMAT|
                   iv_val  = `whole` ).
    temp127 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp126>.
    sy-tabix = temp127.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp126> }/2/VSO/R_TILT|
                   iv_val  = `tilt` ).
    CREATE OBJECT temp128 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp128->main_json_to_attri( li_front ).

    ASSIGN lo_app->mr_tab->* TO <tab>.
    READ TABLE <tab> INDEX 1 ASSIGNING <row_1>.
    READ TABLE <tab> INDEX 2 ASSIGNING <row_2>.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).
    cl_abap_unit_assert=>assert_equals( exp = `whole`
                                        act = ltcl_app_ns=>cell( is_row  = <row_1>
                                                                 iv_name = `/CWM/XCWMAT` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `tilt`
                                        act = ltcl_app_ns=>cell( is_row  = <row_2>
                                                                 iv_name = `/VSO/R_TILT` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `T1`
                                        act = ltcl_app_ns=>cell( is_row  = <row_1>
                                                                 iv_name = `/VSO/R_TILT` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `20`
                                        act = condense( ltcl_app_ns=>cell( is_row  = <row_2>
                                                                           iv_name = `/CWM/VALUM` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `M2`
                                        act = ltcl_app_ns=>cell( is_row  = <row_2>
                                                                 iv_name = `MATNR` ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD ns_sorted_whole_applied.

    DATA lt_path TYPE string_table.
    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA temp129 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp47 TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA li_out TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp48 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp130 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA li_front LIKE temp130.
    FIELD-SYMBOLS <temp131> LIKE LINE OF lt_path.
    DATA temp132 LIKE sy-tabix.
    FIELD-SYMBOLS <temp49> LIKE LINE OF lt_path.
    DATA temp50 LIKE sy-tabix.
    FIELD-SYMBOLS <temp133> LIKE LINE OF lt_path.
    DATA temp134 LIKE sy-tabix.
    FIELD-SYMBOLS <temp135> LIKE LINE OF lt_path.
    DATA temp136 LIKE sy-tabix.
    DATA temp137 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <tab> TYPE SORTED TABLE.
    FIELD-SYMBOLS <row> TYPE ANY.
    CREATE OBJECT lo_app TYPE ltcl_app_ns.
    lo_app->build( ).
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.
    CLEAR temp129.
    temp129-path_only = abap_true.
    CREATE OBJECT temp47 TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = lo_cont.
    INSERT temp47->main( val     = lo_app->mr_sorted
                                                        config = temp129 ) INTO TABLE lt_path.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp48 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_out = /z2ui5/cl_ui5_ajs=>parse( temp48->main_json_stringify( ) ).
    temp130 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    li_front = temp130.
    temp132 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp131>.
    sy-tabix = temp132.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp50 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp49>.
    sy-tabix = temp50.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = <temp131>
                   iv_val  = li_out->slice( <temp49> ) ).
    temp134 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp133>.
    sy-tabix = temp134.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp133> }/1/CWM/XCWMAT|
                   iv_val  = `whole` ).
    " Move the first row behind the second. Its namespace must follow it.
    temp136 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp135>.
    sy-tabix = temp136.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp135> }/1/MATNR|
                   iv_val  = `M3` ).
    CREATE OBJECT temp137 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp137->main_json_to_attri( li_front ).

    ASSIGN lo_app->mr_sorted->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).
    LOOP AT <tab> ASSIGNING <row>.
      IF sy-tabix = 2.
        cl_abap_unit_assert=>assert_equals( exp = `whole`
                                            act = ltcl_app_ns=>cell( is_row  = <row>
                                                                     iv_name = `/CWM/XCWMAT` ) ).
      ELSE.
        " a column nobody edited is kept, not wiped
        cl_abap_unit_assert=>assert_equals( exp = `X2`
                                            act = ltcl_app_ns=>cell( is_row  = <row>
                                                                     iv_name = `/CWM/XCWMAT` ) ).
        cl_abap_unit_assert=>assert_equals( exp = `T2`
                                            act = ltcl_app_ns=>cell( is_row  = <row>
                                                                     iv_name = `/VSO/R_TILT` ) ).
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD ns_deep_whole_applied.

    " a nested table edited (the cell sits below a namespaced table of the
    " row - the client ships the row's member ABC whole) comes back down
    " to the namespaced cell of the inner row
    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lt_path TYPE string_table.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA li_out TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp51 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp138 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA li_front LIKE temp138.
    FIELD-SYMBOLS <temp139> LIKE LINE OF lt_path.
    DATA temp140 LIKE sy-tabix.
    FIELD-SYMBOLS <temp52> LIKE LINE OF lt_path.
    DATA temp53 LIKE sy-tabix.
    FIELD-SYMBOLS <temp141> LIKE LINE OF lt_path.
    DATA temp142 LIKE sy-tabix.
    FIELD-SYMBOLS <temp143> LIKE LINE OF lt_path.
    DATA temp144 LIKE sy-tabix.
    DATA temp145 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <deep> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <items> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <deep_row> TYPE data.
    DATA temp50 TYPE xsdboolean.
    FIELD-SYMBOLS <item_1> TYPE data.
    FIELD-SYMBOLS <item_2> TYPE data.
    ns_setup( IMPORTING eo_app  = lo_app
                        eo_cont = lo_cont
                        et_path = lt_path ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp51 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_out = /z2ui5/cl_ui5_ajs=>parse( temp51->main_json_stringify( ) ).
    temp138 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    li_front = temp138.
    temp140 = sy-tabix.
    READ TABLE lt_path INDEX 2 ASSIGNING <temp139>.
    sy-tabix = temp140.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp53 = sy-tabix.
    READ TABLE lt_path INDEX 2 ASSIGNING <temp52>.
    sy-tabix = temp53.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp139> }/__delta/0/ABC|
                   iv_val  = li_out->slice( |{ <temp52> }/1/ABC| ) ).
    temp142 = sy-tabix.
    READ TABLE lt_path INDEX 2 ASSIGNING <temp141>.
    sy-tabix = temp142.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp141> }/__delta/0/ABC/ITEMS/2/CWM/XCWMAT|
                   iv_val  = `deep` ).
    temp144 = sy-tabix.
    READ TABLE lt_path INDEX 2 ASSIGNING <temp143>.
    sy-tabix = temp144.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp143> }/__delta/0/ABC/NOTE|
                   iv_val  = `note2` ).
    CREATE OBJECT temp145 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp145->main_json_to_attri( li_front ).

    ASSIGN lo_app->mr_deep->* TO <deep>.
    READ TABLE <deep> INDEX 1 ASSIGNING <deep_row>.
    temp50 = boolc( <deep_row> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp50 ).
    cl_abap_unit_assert=>assert_equals( exp = `note2`
                                        act = ltcl_app_ns=>cell( is_row  = <deep_row>
                                                                 iv_name = `/ABC/NOTE` ) ).
    ASSIGN COMPONENT `/ABC/ITEMS` OF STRUCTURE <deep_row> TO <items>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <items> ) ).
    READ TABLE <items> INDEX 1 ASSIGNING <item_1>.
    READ TABLE <items> INDEX 2 ASSIGNING <item_2>.
    cl_abap_unit_assert=>assert_equals( exp = `deep`
                                        act = ltcl_app_ns=>cell( is_row  = <item_2>
                                                                 iv_name = `/CWM/XCWMAT` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `X1`
                                        act = ltcl_app_ns=>cell( is_row  = <item_1>
                                                                 iv_name = `/CWM/XCWMAT` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `T1`
                                        act = ltcl_app_ns=>cell( is_row  = <item_1>
                                                                 iv_name = `/VSO/R_TILT` ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD ns_keyed_whole_applied.

    " an edit below a namespaced table, and one in a structure a table is
    " part of: both come back whole, and no row of the table has its key yet
    " when to_abap( ) is through
    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA temp146 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA lv_path TYPE string.
    DATA temp1 TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA li_out TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp54 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp147 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA li_front LIKE temp147.
    DATA lv_delta TYPE string.
    DATA temp148 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <items> TYPE SORTED TABLE.
    FIELD-SYMBOLS <row> TYPE data.
    FIELD-SYMBOLS <item> TYPE ANY.
      DATA temp149 TYPE string.
    FIELD-SYMBOLS <form> TYPE any.
    DATA temp150 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    CREATE OBJECT lo_app TYPE ltcl_app_ns.
    lo_app->build( ).
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.
    CLEAR temp146.
    temp146-path_only = abap_true.
    CREATE OBJECT temp1 TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = lo_cont.
    lv_path = temp1->main( val    = lo_app->mr_ns_key
                                                                config = temp146 ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp54 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_out = /z2ui5/cl_ui5_ajs=>parse( temp54->main_json_stringify( ) ).
    temp147 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    li_front = temp147.
    lv_delta = |{ lv_path }/__delta/0|.
    li_front->set( iv_path = |{ lv_delta }/ABC|
                   iv_val  = li_out->slice( |{ lv_path }/1/ABC| ) ).
    li_front->set( iv_path = |{ lv_delta }/ABC/ITEMS/2/VSO/R_TILT|
                   iv_val  = `edited` ).
    li_front->set( iv_path = |{ lv_delta }/S_FORM|
                   iv_val  = li_out->slice( |{ lv_path }/1/S_FORM| ) ).
    li_front->set( iv_path = |{ lv_delta }/S_FORM/NOTE|
                   iv_val  = `edited` ).
    CREATE OBJECT temp148 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp148->main_json_to_attri( li_front ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    ASSIGN lo_app->mr_ns_key->* TO <tab>.
    READ TABLE <tab> INDEX 1 ASSIGNING <row>.
    ASSIGN COMPONENT `/ABC/ITEMS` OF STRUCTURE <row> TO <items>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <items> ) ).
    LOOP AT <items> ASSIGNING <item>.
      cl_abap_unit_assert=>assert_equals( exp = |X{ sy-tabix }|
                                          act = ltcl_app_ns=>cell( is_row  = <item>
                                                                   iv_name = `/CWM/XCWMAT` ) ).
      IF sy-tabix = 2.
        temp149 = `edited`.
      ELSE.
        temp149 = `T1`.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = temp149
                                          act = ltcl_app_ns=>cell( is_row  = <item>
                                                                   iv_name = `/VSO/R_TILT` ) ).
    ENDLOOP.
    ASSIGN COMPONENT `S_FORM` OF STRUCTURE <row> TO <form>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = ltcl_app_ns=>cell( is_row  = <form>
                                                                 iv_name = `NOTE` ) ).
    ASSIGN COMPONENT `ITEMS` OF STRUCTURE <form> TO <items>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <items> ) ).

    " two rows of one key are still refused, and the table stays
    li_front->set( iv_path = |{ lv_delta }/S_FORM/ITEMS/1/CWM/XCWMAT|
                   iv_val  = `X2` ).
    CREATE OBJECT temp150 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp150->main_json_to_attri( li_front ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <items> ) ).

  ENDMETHOD.

  METHOD ns_cell_bind_path.

    " _bind( val = <row>-/cwm/xcwmat tab = ... tab_index = 2 ): the cell
    " path carries the namespace as a level, as the model does
    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE data.
    DATA temp51 TYPE xsdboolean.
    FIELD-SYMBOLS <cell> TYPE any.
    DATA lo_bind TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA temp151 TYPE REF TO data.
DATA temp55 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
DATA lv_path TYPE string.
    DATA temp152 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA lv_tab TYPE string.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp56 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    CREATE OBJECT lo_app TYPE ltcl_app_ns.
    lo_app->build( ).
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.
    ASSIGN lo_app->mr_tab->* TO <tab>.
    READ TABLE <tab> INDEX 2 ASSIGNING <row>.
    temp51 = boolc( <row> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp51 ).
    ASSIGN COMPONENT `/CWM/XCWMAT` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    CREATE OBJECT lo_bind TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = lo_cont.
GET REFERENCE OF <cell> INTO temp151.
CLEAR temp55.
temp55-tab = lo_app->mr_tab.
temp55-tab_index = 2.
temp55-path_only = abap_true.
lv_path = lo_bind->main( val    = temp151
                                   config = temp55 ).
    CLEAR temp152.
    temp152-path_only = abap_true.
    lv_tab = lo_bind->main( val    = lo_app->mr_tab
                                  config = temp152 ).
    " UI5 counts the rows from 0
    cl_abap_unit_assert=>assert_equals( exp = |{ lv_tab }/1/CWM/XCWMAT|
                                        act = lv_path ).

    " and the model holds the cell there - ajson counts from 1
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp56 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_doc = /z2ui5/cl_ui5_ajs=>parse( temp56->main_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `X2`
                                        act = li_doc->get_string( |{ lv_tab }/2/CWM/XCWMAT| ) ).

  ENDMETHOD.


ENDCLASS.
