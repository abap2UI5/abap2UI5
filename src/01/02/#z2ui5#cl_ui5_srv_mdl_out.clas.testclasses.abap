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
    DATA temp11 TYPE REF TO cl_abap_datadescr.
    DATA temp12 TYPE REF TO cl_abap_datadescr.
    DATA temp13 TYPE REF TO cl_abap_datadescr.
    DATA temp14 TYPE REF TO cl_abap_datadescr.
    DATA temp15 TYPE REF TO cl_abap_datadescr.
    DATA lo_row TYPE REF TO cl_abap_structdescr.
    DATA lo_tab TYPE REF TO cl_abap_tabledescr.
    FIELD-SYMBOLS <first> TYPE data.
    DATA temp7 TYPE abap_keydescr_tab.
    DATA temp8 LIKE LINE OF temp7.
    DATA lo_sorted TYPE REF TO cl_abap_tabledescr.
    FIELD-SYMBOLS <sorted> TYPE ANY TABLE.
    DATA temp9 TYPE abap_component_tab.
    DATA temp10 LIKE LINE OF temp9.
    DATA temp16 TYPE REF TO cl_abap_datadescr.
    DATA temp17 TYPE REF TO cl_abap_datadescr.
    DATA lo_deep_row TYPE REF TO cl_abap_structdescr.
    DATA lo_deep TYPE REF TO cl_abap_tabledescr.
    FIELD-SYMBOLS <deep> TYPE STANDARD TABLE.
    CLEAR temp5.
    temp6-name = `MATNR`.
    temp11 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp6-type = temp11.
    INSERT temp6 INTO TABLE temp5.
    temp6-name = `/CWM/XCWMAT`.
    temp12 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp6-type = temp12.
    INSERT temp6 INTO TABLE temp5.
    temp6-name = `/CWM/VALUM`.
    temp13 ?= cl_abap_typedescr=>describe_by_data( lv_int ).
    temp6-type = temp13.
    INSERT temp6 INTO TABLE temp5.
    temp6-name = `/VSO/R_TILT`.
    temp14 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp6-type = temp14.
    INSERT temp6 INTO TABLE temp5.
    temp6-name = `AA_FIRST`.
    temp15 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp6-type = temp15.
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
    temp16 ?= cl_abap_typedescr=>describe_by_data( lv_int ).
    temp10-type = temp16.
    INSERT temp10 INTO TABLE temp9.
    temp10-name = `/ABC/NOTE`.
    temp17 ?= cl_abap_typedescr=>describe_by_data( lv_text ).
    temp10-type = temp17.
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
    DATA temp18 TYPE REF TO ltcl_app_fast.
    CREATE DATA lr_attri.
    CREATE OBJECT temp18 TYPE ltcl_app_fast.
    CREATE OBJECT mo_model EXPORTING attri = lr_attri app = temp18.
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
    DATA temp11 LIKE LINE OF lt_rows.
    DATA lr_row LIKE REF TO temp11.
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
    DATA temp12 LIKE REF TO lt_rows.
DATA lv_act TYPE string.
    DATA temp17 TYPE xsdboolean.
    DATA temp18 TYPE xsdboolean.
    DATA temp19 TYPE xsdboolean.
    lt_rows = rows( ).
    GET REFERENCE OF lt_rows INTO temp12.
lv_act = mo_out->attri_json_fast( temp12 ).

    temp17 = boolc( lv_act CP `[{"A_FIRST":"a",*` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp17 ).
    temp18 = boolc( lv_act CS `"ZA_LAST":"z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp18 ).
    temp19 = boolc( find( val = lv_act
sub = `"V_I":` ) < find( val = lv_act
sub = `"V_INT1":` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp19 ).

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
    DATA temp13 LIKE LINE OF lt_rows.
    DATA lr_row LIKE REF TO temp13.
    DATA temp14 LIKE REF TO lt_sorted.
DATA lv_sorted TYPE string.
    DATA temp15 LIKE REF TO lt_hashed.
DATA lv_hashed TYPE string.
    DATA temp16 LIKE REF TO lt_sorted.
    DATA temp17 LIKE REF TO lt_hashed.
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

    GET REFERENCE OF lt_sorted INTO temp14.
lv_sorted = mo_out->attri_json_fast( temp14 ).
    cl_abap_unit_assert=>assert_not_initial( lv_sorted ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_sorted )
                                        act = lv_sorted ).
    GET REFERENCE OF lt_hashed INTO temp15.
lv_hashed = mo_out->attri_json_fast( temp15 ).
    cl_abap_unit_assert=>assert_not_initial( lv_hashed ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_hashed )
                                        act = lv_hashed ).
    cl_abap_unit_assert=>assert_differs( exp = lv_hashed
                                         act = lv_sorted ).

    " ...and empty
    CLEAR: lt_sorted, lt_hashed.
    GET REFERENCE OF lt_sorted INTO temp16.
cl_abap_unit_assert=>assert_equals( exp = `[]`
                                        act = mo_out->attri_json_fast( temp16 ) ).
    GET REFERENCE OF lt_hashed INTO temp17.
cl_abap_unit_assert=>assert_equals( exp = `[]`
                                        act = mo_out->attri_json_fast( temp17 ) ).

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
    DATA temp18 TYPE ltcl_fast_json=>ty_s_nested.
    DATA temp19 LIKE REF TO lt_nested.
    DATA temp20 LIKE REF TO lt_sorted.
    DATA temp21 LIKE REF TO lt_scalar.
    DATA temp22 LIKE REF TO lv_scalar.
    CLEAR temp18.
    temp18-id = 1.
    INSERT temp18 INTO TABLE lt_nested.
    INSERT `x` INTO TABLE lt_sorted.
    INSERT `x` INTO TABLE lt_scalar.

    GET REFERENCE OF lt_nested INTO temp19.
cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( temp19 ) ).
    GET REFERENCE OF lt_sorted INTO temp20.
cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( temp20 ) ).
    GET REFERENCE OF lt_scalar INTO temp21.
cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( temp21 ) ).
    GET REFERENCE OF lv_scalar INTO temp22.
cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( temp22 ) ).

  ENDMETHOD.

  METHOD include_plain_identical.

    " the fields of an include are members of the row like its own - in
    " ajson's order (by name), whatever the order of the components
    DATA lt_rows TYPE ty_t_inc_plain.
    DATA temp23 TYPE ltcl_fast_json=>ty_s_inc_plain.
    DATA temp24 LIKE REF TO lt_rows.
DATA lv_act TYPE string.
    DATA temp20 TYPE xsdboolean.
    FIELD-SYMBOLS <temp19> TYPE ltcl_fast_json=>ty_s_inc_plain.
DATA temp25 LIKE REF TO <temp19>.
FIELD-SYMBOLS <temp20> LIKE LINE OF lt_rows.
DATA temp21 LIKE sy-tabix.
    CLEAR temp23.
    temp23-z_own = `z`.
    temp23-b_id = 1.
    temp23-b_text = `in "clu" de`.
    temp23-b_day = '20240229'.
    temp23-b_ok = abap_true.
    temp23-a_own = 7.
    INSERT temp23 INTO TABLE lt_rows.
    INSERT INITIAL LINE INTO TABLE lt_rows.

    GET REFERENCE OF lt_rows INTO temp24.
lv_act = mo_out->attri_json_fast( temp24 ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    temp20 = boolc( lv_act CS `{"A_OWN":7,"B_DAY":"2024-02-29","B_ID":1,"B_OK":true,"B_TEXT":"in \"clu\" de","Z_OWN":"z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp20 ).
    " and the structure itself
    READ TABLE lt_rows INDEX 1 ASSIGNING <temp19>.
IF sy-subrc <> 0.
  ASSERT 1 = 0.
ENDIF.
GET REFERENCE OF <temp19> INTO temp25.
temp21 = sy-tabix.
READ TABLE lt_rows INDEX 1 ASSIGNING <temp20>.
sy-tabix = temp21.
IF sy-subrc <> 0.
  ASSERT 1 = 0.
ENDIF.
cl_abap_unit_assert=>assert_equals( exp = ajson_text( <temp20> )
                                        act = mo_out->attri_json_fast( temp25 ) ).

  ENDMETHOD.

  METHOD include_nested_identical.

    " an include whose structure has an include of its own
    DATA lt_rows TYPE ty_t_inc_nested.
    DATA temp26 TYPE ltcl_fast_json=>ty_s_inc_nested.
    DATA temp27 LIKE REF TO lt_rows.
DATA lv_act TYPE string.
    DATA temp21 TYPE xsdboolean.
    CLEAR temp26.
    temp26-z_own = `z`.
    temp26-b_id = 1.
    temp26-b_text = `deep`.
    temp26-b_ok = abap_true.
    temp26-a_own = 7.
    temp26-m_own = '120000'.
    INSERT temp26 INTO TABLE lt_rows.
    INSERT INITIAL LINE INTO TABLE lt_rows.

    GET REFERENCE OF lt_rows INTO temp27.
lv_act = mo_out->attri_json_fast( temp27 ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    temp21 = boolc( lv_act CS `"B_TEXT":"deep","M_OWN":"12:00:00","Z_OWN":"z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp21 ).

  ENDMETHOD.

  METHOD include_suffix_identical.

    " the same structure twice, told apart by RENAMING WITH SUFFIX: the
    " members carry the suffixed names, and the name of the include itself
    " (AS s_old) is no member
    DATA lt_rows TYPE ty_t_inc_suffix.
    DATA temp28 TYPE ltcl_fast_json=>ty_s_inc_suffix.
    DATA temp29 LIKE REF TO lt_rows.
DATA lv_act TYPE string.
    DATA temp22 TYPE xsdboolean.
    DATA temp23 TYPE xsdboolean.
    DATA temp24 TYPE xsdboolean.
    CLEAR temp28.
    temp28-key = 1.
    temp28-b_id_old = 10.
    temp28-b_text_old = `before`.
    temp28-b_id_new = 11.
    temp28-b_text_new = `after`.
    temp28-b_ok_new = abap_true.
    INSERT temp28
           INTO TABLE lt_rows.
    INSERT INITIAL LINE INTO TABLE lt_rows.

    GET REFERENCE OF lt_rows INTO temp29.
lv_act = mo_out->attri_json_fast( temp29 ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    temp22 = boolc( lv_act CS `"B_ID_NEW":11,"B_ID_OLD":10,` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp22 ).
    temp23 = boolc( lv_act CS `"B_TEXT_NEW":"after","B_TEXT_OLD":"before","KEY":1}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp23 ).
    temp24 = boolc( lv_act CS `S_OLD` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp24 ).

  ENDMETHOD.

  METHOD include_deep_falls_back.

    " an include that brings a nested structure along: not flat, so the
    " general road - which writes the same document as before
    DATA lt_rows TYPE ty_t_inc_deep.
    DATA temp30 TYPE ltcl_fast_json=>ty_s_inc_deep.
    DATA temp31 LIKE REF TO lt_rows.
    CLEAR temp30.
    temp30-key = 1.
    temp30-id_d = 2.
    INSERT temp30 INTO TABLE lt_rows.

    GET REFERENCE OF lt_rows INTO temp31.
cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( temp31 ) ).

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
    DATA temp32 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp33 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp34 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp35 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp36 LIKE REF TO lt_rows.
DATA lv_act TYPE string.
    DATA temp25 TYPE xsdboolean.
    DATA temp26 TYPE xsdboolean.
    DATA temp27 TYPE xsdboolean.
    CLEAR temp32.
    temp32-id = 1.
    INSERT temp32 INTO TABLE lt_rows.
    CLEAR temp33.
    temp33-id = 2.
    temp33-ts = '20240229230000'.
    temp33-tsl = '20240229230000'.
    INSERT temp33 INTO TABLE lt_rows.
    CLEAR temp34.
    temp34-id = 3.
    temp34-ts = '19991231120000'.
    temp34-tsl = '20240229230000.5'.
    INSERT temp34 INTO TABLE lt_rows.
    CLEAR temp35.
    temp35-id = 4.
    temp35-ts = '20240229235959'.
    temp35-tsl = '20240229235959.1234567'.
    INSERT temp35 INTO TABLE lt_rows.

    GET REFERENCE OF lt_rows INTO temp36.
lv_act = mo_out->attri_json_fast( temp36 ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    temp25 = boolc( lv_act CS `{"ID":1,"TS":"0000-00-00T00:00:00Z","TSL":"0000-00-00T00:00:00.0Z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp25 ).
    temp26 = boolc( lv_act CS `{"ID":2,"TS":"2024-02-29T23:00:00Z","TSL":"2024-02-29T23:00:00.0Z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp26 ).
    temp27 = boolc( lv_act CS `{"ID":3,"TS":"1999-12-31T12:00:00Z","TSL":"2024-02-29T23:00:00.5Z"}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp27 ).

  ENDMETHOD.

  METHOD timestamp_struct_identical.

    " a flat structure with time stamps, row by row
    DATA lt_rows TYPE ty_t_stamp.
    DATA temp37 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp38 TYPE ltcl_fast_json=>ty_s_stamp.
    DATA temp39 LIKE LINE OF lt_rows.
    DATA lr_row LIKE REF TO temp39.
    CLEAR temp37.
    temp37-id = 1.
    INSERT temp37 INTO TABLE lt_rows.
    CLEAR temp38.
    temp38-id = 2.
    temp38-ts = '20240229230000'.
    temp38-tsl = '20240229230000.5'.
    INSERT temp38 INTO TABLE lt_rows.

    LOOP AT lt_rows REFERENCE INTO lr_row.
      cl_abap_unit_assert=>assert_not_initial( mo_out->attri_json_fast( lr_row ) ).
      cl_abap_unit_assert=>assert_equals( exp = ajson_text( lr_row->* )
                                          act = mo_out->attri_json_fast( lr_row ) ).
    ENDLOOP.

  ENDMETHOD.

  METHOD model_log_identical.

    " the whole model with a table whose row type has an include and both
    " time stamp kinds: the document the tree alone writes
    DATA temp40 TYPE REF TO ltcl_app_fast.
    DATA lo_app LIKE temp40.
    DATA temp41 TYPE ltcl_app_fast=>ty_t_log.
    DATA temp42 LIKE LINE OF temp41.
    DATA temp43 LIKE LINE OF mo_model->mt_attri->*.
    DATA lr_attri LIKE REF TO temp43.
    DATA li_exp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lv_act TYPE string.
    DATA temp22 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp28 TYPE xsdboolean.
    DATA temp44 LIKE REF TO lo_app->mt_log.
    temp40 ?= mo_model->mo_app.
    lo_app = temp40.
    CLEAR temp41.
    CLEAR temp42.
    temp42-id = 1.
    temp42-id_r = 10.
    temp42-name_r = `one`.
    temp42-price_r = '1.50'.
    temp42-ok_r = abap_true.
    temp42-day_r = '20240101'.
    temp42-created_at = '20240229230000'.
    temp42-changed_at = '20240229230000.5'.
    INSERT temp42 INTO TABLE temp41.
    CLEAR temp42.
    INSERT temp42 INTO TABLE temp41.
    lo_app->mt_log = temp41.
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

    CREATE OBJECT temp22 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_act = temp22->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = lv_act ).
    temp28 = boolc( lv_act CS `{"MT_LOG":[{"CHANGED_AT":"2024-02-29T23:00:00.5Z","CREATED_AT":"2024-02-29T23:00:00Z","DAY_R":"2024-01-01",` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp28 ).
    " through the fast path, not the tree: the row type is taken
    GET REFERENCE OF lo_app->mt_log INTO temp44.
cl_abap_unit_assert=>assert_not_initial( mo_out->attri_json_fast( temp44 ) ).

  ENDMETHOD.

  METHOD model_identical.

    " the whole model: a bound table and a bound structure through the fast
    " path, a bound scalar through the tree - the document is what the
    " tree alone wrote before (a string node per bound attribute)
    DATA temp45 TYPE REF TO ltcl_app_fast.
    DATA lo_app LIKE temp45.
    DATA temp46 TYPE ltcl_app_fast=>ty_t_row.
    DATA temp47 LIKE LINE OF temp46.
    DATA temp48 LIKE LINE OF mo_model->mt_attri->*.
    DATA lr_attri LIKE REF TO temp48.
    DATA li_exp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lv_act TYPE string.
    DATA temp23 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp29 TYPE xsdboolean.
    DATA temp30 TYPE xsdboolean.
    temp45 ?= mo_model->mo_app.
    lo_app = temp45.
    CLEAR temp46.
    CLEAR temp47.
    temp47-id = 1.
    temp47-name = `one`.
    temp47-price = '1.50'.
    temp47-ok = abap_true.
    temp47-day = '20240101'.
    INSERT temp47 INTO TABLE temp46.
    CLEAR temp47.
    temp47-id = 2.
    temp47-name = `t"wo`.
    INSERT temp47 INTO TABLE temp46.
    CLEAR temp47.
    INSERT temp47 INTO TABLE temp46.
    lo_app->mt_rows = temp46.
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

    CREATE OBJECT temp23 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_act = temp23->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = lv_act ).
    temp29 = boolc( lv_act CS `"MT_ROWS":[{"DAY":"2024-01-01","ID":1,"NAME":"one","OK":true,"PRICE":1.50},` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp29 ).
    temp30 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp30 ).

  ENDMETHOD.

  METHOD json_below_fast_struct.

    " ms_head is bound as a whole and travels as a token - and its component
    " NAME is bound once more with json = abap_true, to arrive as the object
    " its text holds. Set below the token, a string node, the object never
    " reached the document: NAME arrived as the quoted string
    DATA temp49 TYPE REF TO ltcl_app_fast.
    DATA lo_app LIKE temp49.
    DATA temp50 LIKE REF TO lo_app->ms_head.
DATA lr_head TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp51 LIKE REF TO lo_app->ms_head-name.
DATA lr_name TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA li_exp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lv_act TYPE string.
    DATA temp31 TYPE xsdboolean.
    DATA temp32 TYPE xsdboolean.
    DATA temp52 TYPE string_table.
    DATA temp54 TYPE string_table.
    temp49 ?= mo_model->mo_app.
    lo_app = temp49.
    CLEAR lo_app->ms_head.
    lo_app->ms_head-id = 9.
    lo_app->ms_head-name = `{"a":1}`.
    mo_model->main_attri_refresh( ).
    GET REFERENCE OF lo_app->ms_head INTO temp50.
lr_head = mo_model->main_attri_search( temp50 ).
    lr_head->bind        = abap_true.
    lr_head->name_client = `/MS_HEAD`.
    GET REFERENCE OF lo_app->ms_head-name INTO temp51.
lr_name = mo_model->main_attri_search( temp51 ).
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
    temp31 = boolc( lv_act CS `"NAME":{"a":1}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp31 ).
    temp32 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp32 ).

    " a structure with no such component below it keeps the token road
    CLEAR temp52.
    INSERT `/MS_HEADER/NAME` INTO TABLE temp52.
    INSERT `/MT_ROWS` INTO TABLE temp52.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = mo_out->check_json_token_path(
                                          ir_attri     = lr_head
                                          it_json_path = temp52 ) ).
    CLEAR temp54.
    INSERT `/MS_HEAD/NAME` INTO TABLE temp54.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = mo_out->check_json_token_path(
                                           ir_attri     = lr_head
                                           it_json_path = temp54 ) ).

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
    DATA temp56 TYPE REF TO ltcl_app_fast.
    DATA lo_app LIKE temp56.
    DATA temp57 TYPE ltcl_app_fast=>ty_t_row.
    DATA temp58 LIKE LINE OF temp57.
    DATA temp59 LIKE LINE OF mo_model->mt_attri->*.
    DATA lr_attri LIKE REF TO temp59.
    DATA li_exp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp60 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    temp56 ?= mo_model->mo_app.
    lo_app = temp56.
    CLEAR temp57.
    temp58-id = 1.
    temp58-name = `$& $1 $$ z2ui5-fast-x-1`.
    INSERT temp58 INTO TABLE temp57.
    lo_app->mt_rows  = temp57.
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

    CREATE OBJECT temp60 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = temp60->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD splice_any_order.

    " one pass, whatever order the document holds the tokens in: the third
    " token first, a scalar between two tokens, the JSON of one carrying
    " what a replace( ) would read as a pattern and what looks like the
    " token that follows it - spliced text is not searched again
    DATA ls_fast TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast_state.
    DATA temp61 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA temp62 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA temp63 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA lv_json TYPE string.
    ls_fast-uuid = `U1`.
    CLEAR temp61.
    temp61-token = `z2ui5-fast-U1-1`.
    temp61-json = `[{"A":"$& $1 \"z2ui5-fast-U1-2\""}]`.
    INSERT temp61 INTO TABLE ls_fast-t_token.
    CLEAR temp62.
    temp62-token = `z2ui5-fast-U1-2`.
    temp62-json = `[]`.
    INSERT temp62 INTO TABLE ls_fast-t_token.
    CLEAR temp63.
    temp63-token = `z2ui5-fast-U1-3`.
    temp63-json = `{"B":1}`.
    INSERT temp63 INTO TABLE ls_fast-t_token.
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
    DATA temp64 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA temp65 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA lv_json TYPE string.
        DATA lx_lost TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp33 TYPE xsdboolean.
        DATA lx_twice TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp34 TYPE xsdboolean.
    ls_fast-uuid = `U1`.
    CLEAR temp64.
    temp64-token = `z2ui5-fast-U1-1`.
    temp64-json = `[]`.
    INSERT temp64 INTO TABLE ls_fast-t_token.
    CLEAR temp65.
    temp65-token = `z2ui5-fast-U1-2`.
    temp65-json = `[]`.
    INSERT temp65 INTO TABLE ls_fast-t_token.

    lv_json = `{"A":"z2ui5-fast-U1-2"}`.
    TRY.
        /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                                  CHANGING  cv_json   = lv_json ).
        cl_abap_unit_assert=>fail( `a lost token must be refused` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_lost.
        temp33 = boolc( lx_lost->get_text( ) CS `MODEL_FAST_PATH_TOKEN_LOST` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp33 ).
    ENDTRY.

    lv_json = `{"A":"z2ui5-fast-U1-1","B":"z2ui5-fast-U1-1"}`.
    TRY.
        /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                                  CHANGING  cv_json   = lv_json ).
        cl_abap_unit_assert=>fail( `a token written twice must be refused` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_twice.
        temp34 = boolc( lx_twice->get_text( ) CS `MODEL_FAST_PATH_TOKEN_LOST` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp34 ).
    ENDTRY.

  ENDMETHOD.

  METHOD splice_lost_token_skipped.

    " a token the tree cannot write (main_json_stringify marked it lost)
    " is not expected in the document - every other one still is
    DATA ls_fast TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast_state.
    DATA temp66 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA temp67 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast.
    DATA lv_json TYPE string.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp35 TYPE xsdboolean.
    ls_fast-uuid = `U1`.
    CLEAR temp66.
    temp66-token = `z2ui5-fast-U1-1`.
    temp66-json = `[1]`.
    temp66-lost = abap_true.
    INSERT temp66 INTO TABLE ls_fast-t_token.
    CLEAR temp67.
    temp67-token = `z2ui5-fast-U1-2`.
    temp67-json = `[2]`.
    INSERT temp67 INTO TABLE ls_fast-t_token.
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
        temp35 = boolc( lx->get_text( ) CS `MODEL_FAST_PATH_TOKEN_LOST` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp35 ).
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
      DATA temp68 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
      DATA temp69 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    CREATE OBJECT lo_bind TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = io_cont.
    ASSIGN io_app->ms_data_row->* TO <row>.
    ASSIGN io_app->ms_fixval->* TO <fixval>.
    LOOP AT io_app->mt_field INTO lv_field.
      ASSIGN COMPONENT lv_field OF STRUCTURE <row> TO <val>.
      cl_abap_unit_assert=>assert_subrc( ).
      GET REFERENCE OF <val> INTO lr_val.
      CLEAR temp68.
      temp68-path_only = abap_true.
      INSERT lo_bind->main( val    = lr_val
                            config = temp68 ) INTO TABLE result.
      ASSIGN COMPONENT lv_field OF STRUCTURE <fixval> TO <struc>.
      cl_abap_unit_assert=>assert_subrc( ).
      GET REFERENCE OF <struc> INTO lr_val.
      CLEAR temp69.
      temp69-path_only = abap_true.
      INSERT lo_bind->main( val    = lr_val
                            config = temp69 ) INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD tm_pop_ajson_text.

    DATA li_exp TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp70 LIKE LINE OF io_cont->mt_attri->*.
    DATA lr_attri LIKE REF TO temp70.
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
    DATA temp71 TYPE string_table.
      DATA temp73 LIKE LINE OF lo_app->mt_field.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lt_path TYPE string_table.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_act TYPE string.
    DATA temp24 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp36 TYPE xsdboolean.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lv_field LIKE LINE OF lo_app->mt_field.
      DATA lv_val_path LIKE LINE OF lt_path.
      FIELD-SYMBOLS <temp25> LIKE LINE OF lt_path.
      DATA temp26 LIKE sy-tabix.
      DATA lv_fix_path LIKE LINE OF lt_path.
      FIELD-SYMBOLS <temp27> LIKE LINE OF lt_path.
      DATA temp28 LIKE sy-tabix.
      DATA temp37 TYPE xsdboolean.
    FIELD-SYMBOLS <temp74> LIKE LINE OF lt_path.
    DATA temp75 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_tm_pop.
    CLEAR temp71.
    INSERT `MANDT` INTO TABLE temp71.
    INSERT `MATNR` INTO TABLE temp71.
    INSERT `ERSDA` INTO TABLE temp71.
    INSERT `ZZ_A_RATHER_LONG_FIELD_NAME_XX` INTO TABLE temp71.
    INSERT `/CWM/XCWMAT` INTO TABLE temp71.
    INSERT `/CWM/VALUM` INTO TABLE temp71.
    INSERT `/VSO/R_TILT_IND` INTO TABLE temp71.
    INSERT `/SAPMP/KADU` INTO TABLE temp71.
    lo_app->mt_field = temp71.
    DO 30 TIMES.
      temp73 = |F{ sy-index }|.
      INSERT temp73 INTO TABLE lo_app->mt_field.
    ENDDO.
    lo_app->build( ).
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.

    lt_path = tm_pop_bind( io_app  = lo_app
                                 io_cont = lo_cont ).

    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp24 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_act = temp24->main_json_stringify( ).

    " the document the general road writes, and no token left in it
    cl_abap_unit_assert=>assert_equals( exp = tm_pop_ajson_text( lo_cont )
                                        act = lv_act ).
    temp36 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp36 ).

    " every binding path is one UI5 resolves - no empty segment, at which
    " sap.ui.model.json.JSONModel stops walking - and finds the field's
    " value and its fixed values in the document
    li_doc = /z2ui5/cl_ui5_ajs=>parse( lv_act ).
    LOOP AT lo_app->mt_field INTO lv_field.
      temp26 = sy-tabix.
      READ TABLE lt_path INDEX 2 * sy-tabix - 1 ASSIGNING <temp25>.
      sy-tabix = temp26.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      lv_val_path = <temp25>.
      temp28 = sy-tabix.
      READ TABLE lt_path INDEX 2 * sy-tabix ASSIGNING <temp27>.
      sy-tabix = temp28.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      lv_fix_path = <temp27>.
      temp37 = boolc( lv_val_path CS `//` OR lv_fix_path CS `//` ).
      cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp37
                                         msg = |empty path segment for { lv_field }| ).
      cl_abap_unit_assert=>assert_equals( exp = |v-{ lv_field }|
                                          act = li_doc->get_string( lv_val_path )
                                          msg = |value of { lv_field }| ).
      cl_abap_unit_assert=>assert_equals( exp = |a of { lv_field }|
                                          act = li_doc->get_string( |{ lv_fix_path }/1/DESCR| )
                                          msg = |fixed values of { lv_field }| ).
    ENDLOOP.
    temp75 = sy-tabix.
    READ TABLE lt_path INDEX 10 ASSIGNING <temp74>.
    sy-tabix = temp75.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `/MS_FIXVAL/CWM/XCWMAT`
                                        act = <temp74> ).

  ENDMETHOD.

  METHOD tm_pop_legacy_double_slash.

    " a session started before the fix: its draft keeps the client names
    " the bind wrote then (main_attri_db_load takes name_client over), with
    " the empty segment ajson files under a path no parent walks. Not a
    " fast path case - the general road, which writes what it always wrote
    DATA lo_app TYPE REF TO ltcl_app_tm_pop.
    DATA temp76 TYPE string_table.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA temp78 LIKE LINE OF lo_cont->mt_attri->*.
    DATA lr_attri LIKE REF TO temp78.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_act TYPE string.
    DATA temp29 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp38 TYPE xsdboolean.
    DATA temp39 TYPE xsdboolean.
    CREATE OBJECT lo_app TYPE ltcl_app_tm_pop.
    CLEAR temp76.
    INSERT `MATNR` INTO TABLE temp76.
    INSERT `/CWM/XCWMAT` INTO TABLE temp76.
    lo_app->mt_field = temp76.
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
    CREATE OBJECT temp29 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_act = temp29->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = tm_pop_ajson_text( lo_cont )
                                        act = lv_act ).
    temp38 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp38 ).
    temp39 = boolc( lv_act CS `"MATNR":[{"DESCR":"a of MATNR"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp39 ).

  ENDMETHOD.

  METHOD tm_pop_token_overwritten.

    " a field named like the namespace of another: /CWM/XCWMAT sorts before
    " CWM and sits below it in the document, so the later set of CWM
    " replaces the node holding the first token. The general road loses
    " that value the same way - the document is the same, not an error
    DATA lo_app TYPE REF TO ltcl_app_tm_pop.
    DATA temp79 TYPE string_table.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_act TYPE string.
    DATA temp30 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp40 TYPE xsdboolean.
    DATA temp41 TYPE xsdboolean.
    CREATE OBJECT lo_app TYPE ltcl_app_tm_pop.
    CLEAR temp79.
    INSERT `/CWM/XCWMAT` INTO TABLE temp79.
    INSERT `CWM` INTO TABLE temp79.
    INSERT `MATNR` INTO TABLE temp79.
    lo_app->mt_field = temp79.
    lo_app->build( ).
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.
    tm_pop_bind( io_app  = lo_app
                 io_cont = lo_cont ).

    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp30 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_act = temp30->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = tm_pop_ajson_text( lo_cont )
                                        act = lv_act ).
    temp40 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp40 ).
    temp41 = boolc( lv_act CS `"CWM":[{"DESCR":"a of CWM"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp41 ).

  ENDMETHOD.

  METHOD ns_setup.
    DATA lo_bind TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA temp81 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp82 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.

    CREATE OBJECT eo_app.
    eo_app->build( ).
    CREATE OBJECT eo_cont.
    eo_cont->mo_app = eo_app.
    CREATE OBJECT lo_bind TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = eo_cont.
    CLEAR temp81.
    temp81-path_only = abap_true.
    INSERT lo_bind->main( val    = eo_app->mr_tab
                          config = temp81 ) INTO TABLE et_path.
    CLEAR temp82.
    temp82-path_only = abap_true.
    INSERT lo_bind->main( val    = eo_app->mr_deep
                          config = temp82 ) INTO TABLE et_path.

  ENDMETHOD.

  METHOD string_cells.

    DATA temp83 TYPE string_table.
    DATA temp31 LIKE LINE OF temp83.
    DATA temp32 LIKE LINE OF temp83.
    DATA temp33 LIKE LINE OF temp83.
    DATA lt_text LIKE temp83.
    DATA lv_text LIKE LINE OF lt_text.
    CLEAR temp83.
    INSERT `` INTO TABLE temp83.
    INSERT ` ` INTO TABLE temp83.
    INSERT `text` INTO TABLE temp83.
    INSERT `a"b` INTO TABLE temp83.
    INSERT `a\b` INTO TABLE temp83.
    temp31 = |a\tb|.
    INSERT temp31 INTO TABLE temp83.
    temp32 = |a\nb|.
    INSERT temp32 INTO TABLE temp83.
    temp33 = |a\rb|.
    INSERT temp33 INTO TABLE temp83.
    lt_text = temp83.
    LOOP AT lt_text INTO lv_text.
      cl_abap_unit_assert=>assert_equals(
          exp = |"{ /z2ui5/cl_ui5_util_context=>c_escape_json( lv_text ) }"|
          act = /z2ui5/cl_ui5_srv_mdl_out=>json_cell( iv_cell = lv_text
                                                     iv_kind = `S` ) ).
    ENDLOOP.

  ENDMETHOD.

  METHOD ns_duplicate_groups.

    DATA lt_member TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_ns_member.
    DATA temp85 TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_ns_member.
    DATA temp86 LIKE LINE OF temp85.
    FIELD-SYMBOLS <temp87> LIKE LINE OF lt_member.
    DATA temp88 LIKE sy-tabix.
    FIELD-SYMBOLS <temp89> LIKE LINE OF lt_member.
    DATA temp90 LIKE sy-tabix.
    FIELD-SYMBOLS <temp91> LIKE LINE OF lt_member.
    DATA temp92 LIKE sy-tabix.
    CLEAR temp85.
    CLEAR temp86.
    temp86-key = `ABC`.
    temp86-sub = `Z`.
    INSERT temp86 INTO TABLE temp85.
    CLEAR temp86.
    temp86-key = `DEF`.
    INSERT temp86 INTO TABLE temp85.
    CLEAR temp86.
    temp86-key = `ABC`.
    INSERT temp86 INTO TABLE temp85.
    CLEAR temp86.
    temp86-key = `DEF`.
    temp86-sub = `X`.
    INSERT temp86 INTO TABLE temp85.
    CLEAR temp86.
    temp86-key = `ABC`.
    temp86-sub = `A`.
    INSERT temp86 INTO TABLE temp85.
    lt_member = temp85.
    /z2ui5/cl_ui5_srv_mdl_out=>ns_members_order( CHANGING ct_member = lt_member ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lt_member ) ).
    temp88 = sy-tabix.
    READ TABLE lt_member INDEX 1 ASSIGNING <temp87>.
    sy-tabix = temp88.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `A`
                                        act = <temp87>-sub ).
    temp90 = sy-tabix.
    READ TABLE lt_member INDEX 2 ASSIGNING <temp89>.
    sy-tabix = temp90.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Z`
                                        act = <temp89>-sub ).
    temp92 = sy-tabix.
    READ TABLE lt_member INDEX 3 ASSIGNING <temp91>.
    sy-tabix = temp92.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `X`
                                        act = <temp91>-sub ).

  ENDMETHOD.

  METHOD ns_fast_path_grouped.

    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lt_path TYPE string_table.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_exp TYPE string.
    DATA temp93 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA li_tree TYPE REF TO /z2ui5/cl_ui5_ajs.
    FIELD-SYMBOLS <tab> TYPE any.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp34 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    FIELD-SYMBOLS <temp94> LIKE LINE OF lt_path.
    DATA temp95 LIKE sy-tabix.
    ns_setup( IMPORTING eo_app  = lo_app
                        eo_cont = lo_cont
                        et_path = lt_path ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.

    lv_exp = |[\{"AA_FIRST":"A1","CWM":\{"VALUM":10,"XCWMAT":"X1"\},"MATNR":"M1","VSO":\{"R_TILT":"T1"\}\},| &&
                   |\{"AA_FIRST":"A2","CWM":\{"VALUM":20,"XCWMAT":"X2"\},"MATNR":"M2","VSO":\{"R_TILT":"T2"\}\}]|.
    CREATE OBJECT temp93 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = temp93->attri_json_fast( lo_app->mr_tab ) ).

    " the general road writes the same text for the same table
    li_tree = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    ASSIGN lo_app->mr_tab->* TO <tab>.
    li_tree->set( iv_ignore_empty = abap_false
                  iv_path         = `/`
                  iv_val          = <tab> ).
    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = /z2ui5/cl_ui5_srv_mdl_out=>json_ns_text( li_tree->mt_json_tree ) ).

    " and the model carries it, a relative row path resolves in it
    CREATE OBJECT temp34 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_doc = /z2ui5/cl_ui5_ajs=>parse( temp34->main_json_stringify( ) ).
    temp95 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp94>.
    sy-tabix = temp95.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `X2`
                                        act = li_doc->get_string( |{ <temp94> }/2/CWM/XCWMAT| ) ).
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
    DATA temp96 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lv_act TYPE string.
    DATA temp35 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp42 TYPE xsdboolean.
    DATA temp43 TYPE xsdboolean.
    DATA temp44 TYPE xsdboolean.
    DATA temp45 TYPE xsdboolean.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    FIELD-SYMBOLS <temp97> LIKE LINE OF lt_path.
    DATA temp98 LIKE sy-tabix.
    ns_setup( IMPORTING eo_app  = lo_app
                        eo_cont = lo_cont
                        et_path = lt_path ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    " a deep row is no fast path case
    CREATE OBJECT temp96 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    cl_abap_unit_assert=>assert_initial( temp96->attri_json_fast( lo_app->mr_deep ) ).

    CREATE OBJECT temp35 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_act = temp35->main_json_stringify( ).
    temp42 = boolc( lv_act CS `z2ui5-fast-` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp42 ).
    temp43 = boolc( lv_act CS `"/` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp43 ).
    temp44 = boolc( lv_act CS
`[{"ABC":{"ITEMS":[{"AA_FIRST":"A1","CWM":{"VALUM":10,"XCWMAT":"X1"},"MATNR":"M1","VSO":{"R_TILT":"T1"}},` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp44 ).
    temp45 = boolc( lv_act CS `],"NOTE":"note"},"ID":1}]` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp45 ).
    li_doc = /z2ui5/cl_ui5_ajs=>parse( lv_act ).
    temp98 = sy-tabix.
    READ TABLE lt_path INDEX 2 ASSIGNING <temp97>.
    sy-tabix = temp98.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `X2`
                                        act = li_doc->get_string( |{ <temp97> }/1/ABC/ITEMS/2/CWM/XCWMAT| ) ).

  ENDMETHOD.

  METHOD ns_text_plain_identical.

    " the renderer of the general road writes what ajson writes for a value
    " without a namespace - the shapes the identity tests above hold
    DATA lt_rows TYPE ltcl_fast_json=>ty_t_kinds.
    DATA li_tree TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA lt_nested TYPE ty_t_nested.
    DATA temp99 TYPE ltcl_fast_json=>ty_t_nested.
    DATA temp100 LIKE LINE OF temp99.
    DATA temp101 LIKE REF TO lt_rows.
    lt_rows = rows( ).
    li_tree = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_tree->set( iv_ignore_empty = abap_false
                  iv_path         = `/`
                  iv_val          = lt_rows ).
    cl_abap_unit_assert=>assert_equals( exp = li_tree->stringify( )
                                        act = /z2ui5/cl_ui5_srv_mdl_out=>json_ns_text( li_tree->mt_json_tree ) ).

    CLEAR temp99.
    temp100-id = 1.
    INSERT temp100 INTO TABLE temp99.
    temp100-id = 2.
    INSERT temp100 INTO TABLE temp99.
    lt_nested = temp99.
    li_tree = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_tree->set( iv_ignore_empty = abap_false
                  iv_path         = `/`
                  iv_val          = lt_nested ).
    cl_abap_unit_assert=>assert_equals( exp = li_tree->stringify( )
                                        act = /z2ui5/cl_ui5_srv_mdl_out=>json_ns_text( li_tree->mt_json_tree ) ).

    " and the plain table on the fast path is the text ajson writes
    GET REFERENCE OF lt_rows INTO temp101.
cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = mo_out->attri_json_fast( temp101 ) ).

  ENDMETHOD.

  METHOD ns_omit_initial_grouped.

    " omit_initial is a filter on the compatibility branch - the namespace
    " is grouped there too, the initial cells left out (the test filter
    " drops an initial string; a namespace left without a member is gone)
    DATA lo_app TYPE REF TO ltcl_app_ns.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE data.
    DATA temp46 TYPE xsdboolean.
    FIELD-SYMBOLS <cell> TYPE any.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lo_client TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA temp102 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_act TYPE string.
    DATA temp36 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp47 TYPE xsdboolean.
    CREATE OBJECT lo_app TYPE ltcl_app_ns.
    lo_app->build( ).
    ASSIGN lo_app->mr_tab->* TO <tab>.
    DELETE <tab> FROM 2.
    " the row first: the transpiled runtime assigns the ROW for a component
    " of a table expression (ASSIGN COMPONENT ... OF STRUCTURE <tab>[ 1 ])
    READ TABLE <tab> INDEX 1 ASSIGNING <row>.
    temp46 = boolc( <row> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp46 ).
    ASSIGN COMPONENT `/CWM/XCWMAT` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    CLEAR <cell>.
    ASSIGN COMPONENT `/VSO/R_TILT` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    CLEAR <cell>.
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.
    CREATE OBJECT lo_client TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = lo_cont.
    CLEAR temp102.
    temp102-path_only = abap_true.
    CREATE OBJECT temp102-custom_filter TYPE ltcl_shp_filter.
    lo_client->main( val    = lo_app->mr_tab
                     config = temp102 ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp36 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_act = temp36->main_json_stringify( ).
    temp47 = boolc( lv_act CS `[{"AA_FIRST":"A1","CWM":{"VALUM":10},"MATNR":"M1"}]` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
        act = temp47
        msg = lv_act ).

  ENDMETHOD.

  METHOD ns_delta_applied.

    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lt_path TYPE string_table.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp103 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA li_front LIKE temp103.
    FIELD-SYMBOLS <temp104> LIKE LINE OF lt_path.
    DATA temp105 LIKE sy-tabix.
    FIELD-SYMBOLS <temp106> LIKE LINE OF lt_path.
    DATA temp107 LIKE sy-tabix.
    FIELD-SYMBOLS <temp108> LIKE LINE OF lt_path.
    DATA temp109 LIKE sy-tabix.
    DATA temp110 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row_1> TYPE data.
    FIELD-SYMBOLS <row_2> TYPE data.
    FIELD-SYMBOLS <temp111> LIKE LINE OF lo_model->mt_skipped.
    DATA temp112 LIKE sy-tabix.
    FIELD-SYMBOLS <temp113> LIKE LINE OF lo_model->mt_skipped.
    DATA temp114 LIKE sy-tabix.
    ns_setup( IMPORTING eo_app  = lo_app
                        eo_cont = lo_cont
                        et_path = lt_path ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    " what Lib.buildDeltaFromPaths sends for an edit at /<table>/1/CWM/XCWMAT:
    " the row's member CWM whole, read from the client's model
    temp103 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    li_front = temp103.
    temp105 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp104>.
    sy-tabix = temp105.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp104> }/__delta/1/CWM/XCWMAT|
                   iv_val  = `edited` ).
    temp107 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp106>.
    sy-tabix = temp107.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp106> }/__delta/1/CWM/VALUM|
                   iv_val  = `abc` ).
    temp109 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp108>.
    sy-tabix = temp109.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp108> }/__delta/1/MATNR|
                   iv_val  = `M-edited` ).
    CREATE OBJECT temp110 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp110->main_json_to_attri( li_front ).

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
    temp112 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp111>.
    sy-tabix = temp112.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `/CWM/VALUM`
                                        act = <temp111>-field ).
    temp114 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp113>.
    sy-tabix = temp114.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = <temp113>-row ).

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
    DATA temp37 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp115 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA li_front LIKE temp115.
    FIELD-SYMBOLS <temp116> LIKE LINE OF lt_path.
    DATA temp117 LIKE sy-tabix.
    FIELD-SYMBOLS <temp38> LIKE LINE OF lt_path.
    DATA temp39 LIKE sy-tabix.
    FIELD-SYMBOLS <temp118> LIKE LINE OF lt_path.
    DATA temp119 LIKE sy-tabix.
    FIELD-SYMBOLS <temp120> LIKE LINE OF lt_path.
    DATA temp121 LIKE sy-tabix.
    DATA temp122 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row_1> TYPE data.
    FIELD-SYMBOLS <row_2> TYPE data.
    ns_setup( IMPORTING eo_app  = lo_app
                        eo_cont = lo_cont
                        et_path = lt_path ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp37 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_out = /z2ui5/cl_ui5_ajs=>parse( temp37->main_json_stringify( ) ).
    temp115 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    li_front = temp115.
    temp117 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp116>.
    sy-tabix = temp117.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp39 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp38>.
    sy-tabix = temp39.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = <temp116>
                   iv_val  = li_out->slice( <temp38> ) ).
    temp119 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp118>.
    sy-tabix = temp119.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp118> }/1/CWM/XCWMAT|
                   iv_val  = `whole` ).
    temp121 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp120>.
    sy-tabix = temp121.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp120> }/2/VSO/R_TILT|
                   iv_val  = `tilt` ).
    CREATE OBJECT temp122 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp122->main_json_to_attri( li_front ).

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
    DATA temp123 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp40 TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA li_out TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp41 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp124 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA li_front LIKE temp124.
    FIELD-SYMBOLS <temp125> LIKE LINE OF lt_path.
    DATA temp126 LIKE sy-tabix.
    FIELD-SYMBOLS <temp42> LIKE LINE OF lt_path.
    DATA temp43 LIKE sy-tabix.
    FIELD-SYMBOLS <temp127> LIKE LINE OF lt_path.
    DATA temp128 LIKE sy-tabix.
    FIELD-SYMBOLS <temp129> LIKE LINE OF lt_path.
    DATA temp130 LIKE sy-tabix.
    DATA temp131 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <tab> TYPE SORTED TABLE.
    FIELD-SYMBOLS <row> TYPE ANY.
    CREATE OBJECT lo_app TYPE ltcl_app_ns.
    lo_app->build( ).
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.
    CLEAR temp123.
    temp123-path_only = abap_true.
    CREATE OBJECT temp40 TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = lo_cont.
    INSERT temp40->main( val     = lo_app->mr_sorted
                                                        config = temp123 ) INTO TABLE lt_path.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp41 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_out = /z2ui5/cl_ui5_ajs=>parse( temp41->main_json_stringify( ) ).
    temp124 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    li_front = temp124.
    temp126 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp125>.
    sy-tabix = temp126.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp43 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp42>.
    sy-tabix = temp43.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = <temp125>
                   iv_val  = li_out->slice( <temp42> ) ).
    temp128 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp127>.
    sy-tabix = temp128.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp127> }/1/CWM/XCWMAT|
                   iv_val  = `whole` ).
    " Move the first row behind the second. Its namespace must follow it.
    temp130 = sy-tabix.
    READ TABLE lt_path INDEX 1 ASSIGNING <temp129>.
    sy-tabix = temp130.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp129> }/1/MATNR|
                   iv_val  = `M3` ).
    CREATE OBJECT temp131 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp131->main_json_to_attri( li_front ).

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
    DATA temp44 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp132 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA li_front LIKE temp132.
    FIELD-SYMBOLS <temp133> LIKE LINE OF lt_path.
    DATA temp134 LIKE sy-tabix.
    FIELD-SYMBOLS <temp45> LIKE LINE OF lt_path.
    DATA temp46 LIKE sy-tabix.
    FIELD-SYMBOLS <temp135> LIKE LINE OF lt_path.
    DATA temp136 LIKE sy-tabix.
    FIELD-SYMBOLS <temp137> LIKE LINE OF lt_path.
    DATA temp138 LIKE sy-tabix.
    DATA temp139 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <deep> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <items> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <deep_row> TYPE data.
    DATA temp48 TYPE xsdboolean.
    FIELD-SYMBOLS <item_1> TYPE data.
    FIELD-SYMBOLS <item_2> TYPE data.
    ns_setup( IMPORTING eo_app  = lo_app
                        eo_cont = lo_cont
                        et_path = lt_path ).
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp44 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_out = /z2ui5/cl_ui5_ajs=>parse( temp44->main_json_stringify( ) ).
    temp132 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    li_front = temp132.
    temp134 = sy-tabix.
    READ TABLE lt_path INDEX 2 ASSIGNING <temp133>.
    sy-tabix = temp134.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp46 = sy-tabix.
    READ TABLE lt_path INDEX 2 ASSIGNING <temp45>.
    sy-tabix = temp46.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp133> }/__delta/0/ABC|
                   iv_val  = li_out->slice( |{ <temp45> }/1/ABC| ) ).
    temp136 = sy-tabix.
    READ TABLE lt_path INDEX 2 ASSIGNING <temp135>.
    sy-tabix = temp136.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp135> }/__delta/0/ABC/ITEMS/2/CWM/XCWMAT|
                   iv_val  = `deep` ).
    temp138 = sy-tabix.
    READ TABLE lt_path INDEX 2 ASSIGNING <temp137>.
    sy-tabix = temp138.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    li_front->set( iv_path = |{ <temp137> }/__delta/0/ABC/NOTE|
                   iv_val  = `note2` ).
    CREATE OBJECT temp139 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp139->main_json_to_attri( li_front ).

    ASSIGN lo_app->mr_deep->* TO <deep>.
    READ TABLE <deep> INDEX 1 ASSIGNING <deep_row>.
    temp48 = boolc( <deep_row> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp48 ).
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

  METHOD ns_cell_bind_path.

    " _bind( val = <row>-/cwm/xcwmat tab = ... tab_index = 2 ): the cell
    " path carries the namespace as a level, as the model does
    DATA lo_app TYPE REF TO ltcl_app_ns.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE data.
    DATA temp49 TYPE xsdboolean.
    FIELD-SYMBOLS <cell> TYPE any.
    DATA lo_bind TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    DATA temp140 TYPE REF TO data.
DATA temp47 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
DATA lv_path TYPE string.
    DATA temp141 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA lv_tab TYPE string.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp48 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    CREATE OBJECT lo_app TYPE ltcl_app_ns.
    lo_app->build( ).
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app = lo_app.
    ASSIGN lo_app->mr_tab->* TO <tab>.
    READ TABLE <tab> INDEX 2 ASSIGNING <row>.
    temp49 = boolc( <row> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp49 ).
    ASSIGN COMPONENT `/CWM/XCWMAT` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    CREATE OBJECT lo_bind TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = lo_cont.
GET REFERENCE OF <cell> INTO temp140.
CLEAR temp47.
temp47-tab = lo_app->mr_tab.
temp47-tab_index = 2.
temp47-path_only = abap_true.
lv_path = lo_bind->main( val    = temp140
                                   config = temp47 ).
    CLEAR temp141.
    temp141-path_only = abap_true.
    lv_tab = lo_bind->main( val    = lo_app->mr_tab
                                  config = temp141 ).
    " UI5 counts the rows from 0
    cl_abap_unit_assert=>assert_equals( exp = |{ lv_tab }/1/CWM/XCWMAT|
                                        act = lv_path ).

    " and the model holds the cell there - ajson counts from 1
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lo_cont->mt_attri app = lo_app.
    CREATE OBJECT temp48 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    li_doc = /z2ui5/cl_ui5_ajs=>parse( temp48->main_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `X2`
                                        act = li_doc->get_string( |{ lv_tab }/2/CWM/XCWMAT| ) ).

  ENDMETHOD.


ENDCLASS.
