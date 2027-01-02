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
    rv_keep = xsdbool( is_node-type <> /z2ui5/if_ui5_ajs_types=>node_type-string OR is_node-value IS NOT INITIAL ).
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
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.
    " a row type as a DDIC table or a reuse structure gives it: an include
    " with a suffix, and the two time stamp kinds
    TYPES BEGIN OF ty_s_log.
    TYPES id TYPE i.
    INCLUDE TYPE ty_s_row AS s_row RENAMING WITH SUFFIX _r.
    TYPES created_at TYPE timestamp.
    TYPES changed_at TYPE timestampl.
    TYPES END OF ty_s_log.
    TYPES ty_t_log TYPE STANDARD TABLE OF ty_s_log WITH EMPTY KEY.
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
    TYPES ty_t_fix_val TYPE STANDARD TABLE OF ty_s_fix_val WITH EMPTY KEY.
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

    LOOP AT mt_field INTO DATA(lv_field).
      INSERT VALUE #( name = lv_field
                      type = CAST #( cl_abap_typedescr=>describe_by_data( lv_text ) ) ) INTO TABLE lt_comp_row.
      INSERT VALUE #( name = lv_field
                      type = CAST #( cl_abap_typedescr=>describe_by_data( lt_fixval ) ) ) INTO TABLE lt_comp_fix.
    ENDLOOP.
    DATA(lo_row) = cl_abap_structdescr=>create( lt_comp_row ).
    DATA(lo_fix) = cl_abap_structdescr=>create( lt_comp_fix ).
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
      <tab> = VALUE #( ( low = `A` descr = |a of { lv_field }| )
                       ( low = `B` descr = `b` ) ).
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
    lt_comp = VALUE #( ( name = `MATNR`       type = CAST #( cl_abap_typedescr=>describe_by_data( lv_text ) ) )
                       ( name = `/CWM/XCWMAT` type = CAST #( cl_abap_typedescr=>describe_by_data( lv_text ) ) )
                       ( name = `/CWM/VALUM`  type = CAST #( cl_abap_typedescr=>describe_by_data( lv_int ) ) )
                       ( name = `/VSO/R_TILT` type = CAST #( cl_abap_typedescr=>describe_by_data( lv_text ) ) )
                       ( name = `AA_FIRST`    type = CAST #( cl_abap_typedescr=>describe_by_data( lv_text ) ) ) ).
    DATA(lo_row) = cl_abap_structdescr=>create( lt_comp ).
    DATA(lo_tab) = cl_abap_tabledescr=>create( lo_row ).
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
    ASSIGN <tab>[ 1 ] TO FIELD-SYMBOL(<first>).
    <cell> = <first>.

    DATA(lo_sorted) = cl_abap_tabledescr=>create( p_line_type  = lo_row
                                                  p_table_kind = cl_abap_tabledescr=>tablekind_sorted
                                                  p_unique     = abap_true
                                                  p_key        = VALUE #( ( name = `MATNR` ) ) ).
    CREATE DATA mr_sorted TYPE HANDLE lo_sorted.
    FIELD-SYMBOLS <sorted> TYPE ANY TABLE.
    ASSIGN mr_sorted->* TO <sorted>.
    <sorted> = <tab>.

    " the deep rows: a key, a namespaced column and a namespaced table of
    " the flat rows above
    lt_comp = VALUE #( ( name = `ID`         type = CAST #( cl_abap_typedescr=>describe_by_data( lv_int ) ) )
                       ( name = `/ABC/NOTE`  type = CAST #( cl_abap_typedescr=>describe_by_data( lv_text ) ) )
                       ( name = `/ABC/ITEMS` type = lo_tab ) ).
    DATA(lo_deep_row) = cl_abap_structdescr=>create( lt_comp ).
    DATA(lo_deep) = cl_abap_tabledescr=>create( lo_deep_row ).
    CREATE DATA mr_deep TYPE HANDLE lo_deep.
    FIELD-SYMBOLS <deep> TYPE STANDARD TABLE.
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

    DATA(lo_keyed) = cl_abap_tabledescr=>create( p_line_type  = lo_row
                                                 p_table_kind = cl_abap_tabledescr=>tablekind_sorted
                                                 p_unique     = abap_true
                                                 p_key        = VALUE #( ( name = `/CWM/XCWMAT` ) )
                                                 p_key_kind   = cl_abap_tabledescr=>keydefkind_user ).
    lt_comp = VALUE #( ( name = `NOTE`  type = CAST #( cl_abap_typedescr=>describe_by_data( lv_text ) ) )
                       ( name = `ITEMS` type = lo_keyed ) ).
    DATA(lo_form) = cl_abap_structdescr=>create( lt_comp ).
    lt_comp = VALUE #( ( name = `S_FORM`     type = lo_form )
                       ( name = `/ABC/ITEMS` type = lo_keyed ) ).
    DATA(lo_ns_row) = cl_abap_structdescr=>create( lt_comp ).
    DATA(lo_ns_key) = cl_abap_tabledescr=>create( lo_ns_row ).
    CREATE DATA mr_ns_key TYPE HANDLE lo_ns_key.
    ASSIGN mr_ns_key->* TO <deep>.
    INSERT INITIAL LINE INTO TABLE <deep> ASSIGNING <row>.
    ASSIGN COMPONENT `/ABC/ITEMS` OF STRUCTURE <row> TO <sorted>.
    cl_abap_unit_assert=>assert_subrc( ).
    <sorted> = <tab>.
    ASSIGN COMPONENT `S_FORM` OF STRUCTURE <row> TO FIELD-SYMBOL(<form>).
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
    TYPES ty_t_kinds TYPE STANDARD TABLE OF ty_s_kinds WITH EMPTY KEY.
    TYPES ty_t_kinds_sorted TYPE SORTED TABLE OF ty_s_kinds WITH UNIQUE KEY v_i.
    TYPES ty_t_kinds_hashed TYPE HASHED TABLE OF ty_s_kinds WITH UNIQUE KEY v_i.

    TYPES:
      BEGIN OF ty_s_nested,
        id   TYPE i,
        s_in TYPE ltcl_app_fast=>ty_s_row,
      END OF ty_s_nested.
    TYPES ty_t_nested TYPE STANDARD TABLE OF ty_s_nested WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_s_stamp,
        id  TYPE i,
        ts  TYPE timestamp,
        tsl TYPE timestampl,
      END OF ty_s_stamp.
    TYPES ty_t_stamp TYPE STANDARD TABLE OF ty_s_stamp WITH EMPTY KEY.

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
    TYPES ty_t_inc_plain TYPE STANDARD TABLE OF ty_s_inc_plain WITH EMPTY KEY.
    TYPES BEGIN OF ty_s_inc_nested.
    INCLUDE TYPE ty_s_inc_plain.
    TYPES m_own TYPE t.
    TYPES END OF ty_s_inc_nested.
    TYPES ty_t_inc_nested TYPE STANDARD TABLE OF ty_s_inc_nested WITH EMPTY KEY.
    TYPES BEGIN OF ty_s_inc_suffix.
    TYPES key TYPE i.
    INCLUDE TYPE ty_s_inc_base AS s_old RENAMING WITH SUFFIX _old.
    INCLUDE TYPE ty_s_inc_base AS s_new RENAMING WITH SUFFIX _new.
    TYPES END OF ty_s_inc_suffix.
    TYPES ty_t_inc_suffix TYPE STANDARD TABLE OF ty_s_inc_suffix WITH EMPTY KEY.
    TYPES BEGIN OF ty_s_inc_deep.
    TYPES key TYPE i.
    INCLUDE TYPE ty_s_nested AS s_deep RENAMING WITH SUFFIX _d.
    TYPES END OF ty_s_inc_deep.
    TYPES ty_t_inc_deep TYPE STANDARD TABLE OF ty_s_inc_deep WITH EMPTY KEY.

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
    CREATE DATA lr_attri.
    mo_model = NEW #( attri = lr_attri
                      app   = NEW ltcl_app_fast( ) ).
    mo_out   = NEW #( mo_model ).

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
    DATA(li_json) = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( )
                      )->set( iv_ignore_empty = abap_false
                              iv_path         = `/`
                              iv_val          = iv_val ).
    lr_val = REF #( iv_val ).
    mo_out->json_quote_lossy( io_json   = li_json
                                iv_path = ``
                                ir_ref  = lr_val ).
    result = li_json->stringify( ).

  ENDMETHOD.

  METHOD every_kind_identical.

    DATA(lt_rows) = rows( ).
    DATA(lr_rows) = REF #( lt_rows ).

    DATA(lv_act) = mo_out->attri_json_fast( lr_rows ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    " and a few of the renderings, pinned - the compare above would also
    " pass if both sides changed together
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_P":1234567.89` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_P":-0.01` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_P":0.00` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_BOOL":true` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_BOOL":false` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_D":"2024-02-29"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_T":"23:59:59"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_D":""` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_T":""` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_N":"00007"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_X":"A0FF"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_C":"ab c"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_INT2":-32768` ) ).
    " more digits than a double keeps - quoted; fewer stay a number
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_DEC34":"123456789012345678901234567890"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"V_DEC34":-1234.5678` ) ).

  ENDMETHOD.

  METHOD empty_table_identical.

    DATA lt_rows TYPE ty_t_kinds.
    DATA(lr_rows) = REF #( lt_rows ).

    cl_abap_unit_assert=>assert_equals( exp = `[]`
                                        act = mo_out->attri_json_fast( lr_rows ) ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = mo_out->attri_json_fast( lr_rows ) ).

  ENDMETHOD.

  METHOD flat_struct_identical.

    DATA(lt_rows) = rows( ).
    LOOP AT lt_rows REFERENCE INTO DATA(lr_row).
      cl_abap_unit_assert=>assert_equals( exp = ajson_text( lr_row->* )
                                          act = mo_out->attri_json_fast( lr_row ) ).
    ENDLOOP.

  ENDMETHOD.

  METHOD keys_in_ajson_order.

    " ajson writes the members of an object by name, not in component
    " order - A_FIRST is the last component and the first key
    DATA(lt_rows) = rows( ).
    DATA(lv_act) = mo_out->attri_json_fast( REF #( lt_rows ) ).

    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CP `[{"A_FIRST":"a",*` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"ZA_LAST":"z"}` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( find( val = lv_act
                                                     sub = `"V_I":` ) < find( val = lv_act
                                                                             sub  = `"V_INT1":` ) ) ).

  ENDMETHOD.

  METHOD escape_as_ajson.

    " the string escaper against ajson's, character by character, for the
    " characters it handles and the ones it leaves alone
    DATA(lv_raw) = |a"b\\c{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }{ /z2ui5/cl_ui5_util_context=>cv_char_util_newline }| &&
                   |{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }/ $& \\u0041 \{\}|.
    DATA(lv_exp) = /z2ui5/cl_ui5_ajs=>create_empty( )->set( iv_path = `/V`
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
    DATA(lt_rows) = rows( ).
    DATA(lv_i) = lines( lt_rows ).
    LOOP AT lt_rows REFERENCE INTO DATA(lr_row).
      " a key of its own per row, descending - the sorted table turns the
      " rows around
      lr_row->v_i = lv_i.
      lv_i = lv_i - 1.
      INSERT lr_row->* INTO TABLE lt_sorted.
      INSERT lr_row->* INTO TABLE lt_hashed.
    ENDLOOP.

    DATA(lv_sorted) = mo_out->attri_json_fast( REF #( lt_sorted ) ).
    cl_abap_unit_assert=>assert_not_initial( lv_sorted ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_sorted )
                                        act = lv_sorted ).
    DATA(lv_hashed) = mo_out->attri_json_fast( REF #( lt_hashed ) ).
    cl_abap_unit_assert=>assert_not_initial( lv_hashed ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_hashed )
                                        act = lv_hashed ).
    cl_abap_unit_assert=>assert_differs( exp = lv_hashed
                                         act = lv_sorted ).

    " ...and empty
    CLEAR: lt_sorted, lt_hashed.
    cl_abap_unit_assert=>assert_equals( exp = `[]`
                                        act = mo_out->attri_json_fast( REF #( lt_sorted ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `[]`
                                        act = mo_out->attri_json_fast( REF #( lt_hashed ) ) ).

  ENDMETHOD.

  METHOD not_taken_falls_back.

    " a nested structure in the row, a keyed table of scalars, a table of
    " scalars, a scalar: none of them is written here - the general road
    " through ajson stays the reference for them
    DATA lt_nested TYPE ty_t_nested.
    DATA lt_sorted TYPE SORTED TABLE OF string WITH UNIQUE KEY table_line.
    DATA lt_scalar TYPE string_table.
    DATA lv_scalar TYPE string.
    INSERT VALUE #( id = 1 ) INTO TABLE lt_nested.
    INSERT `x` INTO TABLE lt_sorted.
    INSERT `x` INTO TABLE lt_scalar.

    cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( REF #( lt_nested ) ) ).
    cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( REF #( lt_sorted ) ) ).
    cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( REF #( lt_scalar ) ) ).
    cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( REF #( lv_scalar ) ) ).

  ENDMETHOD.

  METHOD include_plain_identical.

    " the fields of an include are members of the row like its own - in
    " ajson's order (by name), whatever the order of the components
    DATA lt_rows TYPE ty_t_inc_plain.
    INSERT VALUE #( z_own = `z` b_id = 1 b_text = `in "clu" de` b_day = '20240229' b_ok = abap_true a_own = 7 ) INTO TABLE lt_rows.
    INSERT INITIAL LINE INTO TABLE lt_rows.

    DATA(lv_act) = mo_out->attri_json_fast( REF #( lt_rows ) ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    cl_abap_unit_assert=>assert_true( xsdbool(
        lv_act CS `{"A_OWN":7,"B_DAY":"2024-02-29","B_ID":1,"B_OK":true,"B_TEXT":"in \"clu\" de","Z_OWN":"z"}` ) ).
    " and the structure itself
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows[ 1 ] )
                                        act = mo_out->attri_json_fast( REF #( lt_rows[ 1 ] ) ) ).

  ENDMETHOD.

  METHOD include_nested_identical.

    " an include whose structure has an include of its own
    DATA lt_rows TYPE ty_t_inc_nested.
    INSERT VALUE #( z_own = `z` b_id = 1 b_text = `deep` b_ok = abap_true a_own = 7 m_own = '120000' ) INTO TABLE lt_rows.
    INSERT INITIAL LINE INTO TABLE lt_rows.

    DATA(lv_act) = mo_out->attri_json_fast( REF #( lt_rows ) ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"B_TEXT":"deep","M_OWN":"12:00:00","Z_OWN":"z"}` ) ).

  ENDMETHOD.

  METHOD include_suffix_identical.

    " the same structure twice, told apart by RENAMING WITH SUFFIX: the
    " members carry the suffixed names, and the name of the include itself
    " (AS s_old) is no member
    DATA lt_rows TYPE ty_t_inc_suffix.
    INSERT VALUE #( key = 1 b_id_old = 10 b_text_old = `before` b_id_new = 11 b_text_new = `after` b_ok_new = abap_true )
           INTO TABLE lt_rows.
    INSERT INITIAL LINE INTO TABLE lt_rows.

    DATA(lv_act) = mo_out->attri_json_fast( REF #( lt_rows ) ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"B_ID_NEW":11,"B_ID_OLD":10,` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"B_TEXT_NEW":"after","B_TEXT_OLD":"before","KEY":1}` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_act CS `S_OLD` ) ).

  ENDMETHOD.

  METHOD include_deep_falls_back.

    " an include that brings a nested structure along: not flat, so the
    " general road - which writes the same document as before
    DATA lt_rows TYPE ty_t_inc_deep.
    INSERT VALUE #( key = 1 id_d = 2 ) INTO TABLE lt_rows.

    cl_abap_unit_assert=>assert_initial( mo_out->attri_json_fast( REF #( lt_rows ) ) ).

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
    INSERT VALUE #( id = 1 ) INTO TABLE lt_rows.
    INSERT VALUE #( id = 2 ts = '20240229230000' tsl = '20240229230000' ) INTO TABLE lt_rows.
    INSERT VALUE #( id = 3 ts = '19991231120000' tsl = '20240229230000.5' ) INTO TABLE lt_rows.
    INSERT VALUE #( id = 4 ts = '20240229235959' tsl = '20240229235959.1234567' ) INTO TABLE lt_rows.

    DATA(lv_act) = mo_out->attri_json_fast( REF #( lt_rows ) ).

    cl_abap_unit_assert=>assert_not_initial( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = lv_act ).
    cl_abap_unit_assert=>assert_true( xsdbool(
        lv_act CS `{"ID":1,"TS":"0000-00-00T00:00:00Z","TSL":"0000-00-00T00:00:00.0Z"}` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool(
        lv_act CS `{"ID":2,"TS":"2024-02-29T23:00:00Z","TSL":"2024-02-29T23:00:00.0Z"}` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool(
        lv_act CS `{"ID":3,"TS":"1999-12-31T12:00:00Z","TSL":"2024-02-29T23:00:00.5Z"}` ) ).

  ENDMETHOD.

  METHOD timestamp_struct_identical.

    " a flat structure with time stamps, row by row
    DATA lt_rows TYPE ty_t_stamp.
    INSERT VALUE #( id = 1 ) INTO TABLE lt_rows.
    INSERT VALUE #( id = 2 ts = '20240229230000' tsl = '20240229230000.5' ) INTO TABLE lt_rows.

    LOOP AT lt_rows REFERENCE INTO DATA(lr_row).
      cl_abap_unit_assert=>assert_not_initial( mo_out->attri_json_fast( lr_row ) ).
      cl_abap_unit_assert=>assert_equals( exp = ajson_text( lr_row->* )
                                          act = mo_out->attri_json_fast( lr_row ) ).
    ENDLOOP.

  ENDMETHOD.

  METHOD model_log_identical.

    " the whole model with a table whose row type has an include and both
    " time stamp kinds: the document the tree alone writes
    DATA(lo_app) = CAST ltcl_app_fast( mo_model->mo_app ).
    lo_app->mt_log = VALUE #( ( id = 1 id_r = 10 name_r = `one` price_r = '1.50' ok_r = abap_true day_r = '20240101'
                                created_at = '20240229230000' changed_at = '20240229230000.5' )
                              ( ) ).
    mo_model->main_attri_refresh( ).
    LOOP AT mo_model->mt_attri->* REFERENCE INTO DATA(lr_attri) "#EC CI_SORTSEQ
         WHERE name = `MT_LOG`.
      lr_attri->bind        = abap_true.
      lr_attri->name_client = |/{ lr_attri->name }|.
    ENDLOOP.

    DATA(li_exp) = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MT_LOG`
                 iv_val          = lo_app->mt_log ).

    DATA(lv_act) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = lv_act ).
    cl_abap_unit_assert=>assert_true( xsdbool(
        lv_act CS `{"MT_LOG":[{"CHANGED_AT":"2024-02-29T23:00:00.5Z","CREATED_AT":"2024-02-29T23:00:00Z","DAY_R":"2024-01-01",` ) ).
    " through the fast path, not the tree: the row type is taken
    cl_abap_unit_assert=>assert_not_initial( mo_out->attri_json_fast( REF #( lo_app->mt_log ) ) ).

  ENDMETHOD.

  METHOD model_identical.

    " the whole model: a bound table and a bound structure through the fast
    " path, a bound scalar through the tree - the document is what the
    " tree alone wrote before (a string node per bound attribute)
    DATA(lo_app) = CAST ltcl_app_fast( mo_model->mo_app ).
    lo_app->mt_rows = VALUE #( ( id = 1 name = `one` price = '1.50' ok = abap_true day = '20240101' )
                               ( id = 2 name = `t"wo` )
                               ( ) ).
    lo_app->ms_head  = VALUE #( id = 9 name = `head` ).
    lo_app->mv_title = `title`.
    mo_model->main_attri_refresh( ).
    LOOP AT mo_model->mt_attri->* REFERENCE INTO DATA(lr_attri) "#EC CI_SORTSEQ
         WHERE name = `MT_ROWS` OR name = `MS_HEAD` OR name = `MV_TITLE`.
      lr_attri->bind        = abap_true.
      lr_attri->name_client = |/{ lr_attri->name }|.
    ENDLOOP.

    DATA(li_exp) = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MT_ROWS`
                 iv_val          = lo_app->mt_rows ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MS_HEAD`
                 iv_val          = lo_app->ms_head ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MV_TITLE`
                 iv_val          = lo_app->mv_title ).

    DATA(lv_act) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = lv_act ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"MT_ROWS":[{"DAY":"2024-01-01","ID":1,"NAME":"one","OK":true,"PRICE":1.50},` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_act CS `z2ui5-fast-` ) ).

  ENDMETHOD.

  METHOD json_below_fast_struct.

    " ms_head is bound as a whole and travels as a token - and its component
    " NAME is bound once more with json = abap_true, to arrive as the object
    " its text holds. Set below the token, a string node, the object never
    " reached the document: NAME arrived as the quoted string
    DATA(lo_app) = CAST ltcl_app_fast( mo_model->mo_app ).
    lo_app->ms_head = VALUE #( id   = 9
                               name = `{"a":1}` ).
    mo_model->main_attri_refresh( ).
    DATA(lr_head) = mo_model->main_attri_search( REF #( lo_app->ms_head ) ).
    lr_head->bind        = abap_true.
    lr_head->name_client = `/MS_HEAD`.
    DATA(lr_name) = mo_model->main_attri_search( REF #( lo_app->ms_head-name ) ).
    lr_name->bind        = abap_true.
    lr_name->check_json  = abap_true.
    lr_name->name_client = `/MS_HEAD/NAME`.

    " what the tree alone writes: the structure, then the member replaced
    DATA(li_exp) = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MS_HEAD`
                 iv_val          = lo_app->ms_head ).
    li_exp->set( iv_path = `/MS_HEAD/NAME`
                 iv_val  = /z2ui5/cl_ui5_ajs=>parse( lo_app->ms_head-name ) ).

    DATA(lv_act) = mo_out->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = lv_act ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"NAME":{"a":1}` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_act CS `z2ui5-fast-` ) ).

    " a structure with no such component below it keeps the token road
    cl_abap_unit_assert=>assert_true( mo_out->check_json_token_path(
                                          ir_attri     = lr_head
                                          it_json_path = VALUE #( ( `/MS_HEADER/NAME` ) ( `/MT_ROWS` ) ) ) ).
    cl_abap_unit_assert=>assert_false( mo_out->check_json_token_path(
                                           ir_attri     = lr_head
                                           it_json_path = VALUE #( ( `/MS_HEAD/NAME` ) ) ) ).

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

    cl_abap_unit_assert=>assert_true( mo_out->values_differ( ir_before = lr_before
                                                             ir_after  = lr_after
                                                             iv_kind   = `g`
                                                             iv_name   = `MR_VALUE->*` ) ).

    " the same type and the same value: no change, behind a reference too
    CREATE DATA lr_after TYPE i.
    ASSIGN lr_after->* TO <after>.
    <after> = 1.
    cl_abap_unit_assert=>assert_false( mo_out->values_differ( ir_before = lr_before
                                                              ir_after  = lr_after
                                                              iv_kind   = `I`
                                                              iv_name   = `MR_VALUE->*` ) ).

  ENDMETHOD.

  METHOD model_dollar_and_token.

    " values a splice must not read as anything: a `$&` and `$1` (what the
    " transpiled runtime's replace( ) reads as a pattern), a value that
    " looks like a token of this very path, in a cell and in the scalar
    " the tree writes before the table
    DATA(lo_app) = CAST ltcl_app_fast( mo_model->mo_app ).
    lo_app->mt_rows  = VALUE #( ( id = 1 name = `$& $1 $$ z2ui5-fast-x-1` ) ).
    lo_app->mv_title = |"z2ui5-fast-00000000000000000000000000000000-1"|.
    mo_model->main_attri_refresh( ).
    LOOP AT mo_model->mt_attri->* REFERENCE INTO DATA(lr_attri) "#EC CI_SORTSEQ
         WHERE name = `MT_ROWS` OR name = `MV_TITLE`.
      lr_attri->bind        = abap_true.
      lr_attri->name_client = |/{ lr_attri->name }|.
    ENDLOOP.

    DATA(li_exp) = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MT_ROWS`
                 iv_val          = lo_app->mt_rows ).
    li_exp->set( iv_ignore_empty = abap_false
                 iv_path         = `/MV_TITLE`
                 iv_val          = lo_app->mv_title ).

    cl_abap_unit_assert=>assert_equals( exp = li_exp->stringify( )
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD splice_any_order.

    " one pass, whatever order the document holds the tokens in: the third
    " token first, a scalar between two tokens, the JSON of one carrying
    " what a replace( ) would read as a pattern and what looks like the
    " token that follows it - spliced text is not searched again
    DATA ls_fast TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast_state.
    ls_fast-uuid = `U1`.
    INSERT VALUE #( token = `z2ui5-fast-U1-1`
                    json  = `[{"A":"$& $1 \"z2ui5-fast-U1-2\""}]` ) INTO TABLE ls_fast-t_token.
    INSERT VALUE #( token = `z2ui5-fast-U1-2`
                    json  = `[]` ) INTO TABLE ls_fast-t_token.
    INSERT VALUE #( token = `z2ui5-fast-U1-3`
                    json  = `{"B":1}` ) INTO TABLE ls_fast-t_token.
    DATA(lv_json) = `{"C":"z2ui5-fast-U1-3","D":"z2ui5-fast-U1-1","E":"x","F":"z2ui5-fast-U1-2"}`.

    /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                              CHANGING  cv_json   = lv_json ).

    cl_abap_unit_assert=>assert_equals(
        exp = `{"C":{"B":1},"D":[{"A":"$& $1 \"z2ui5-fast-U1-2\""}],"E":"x","F":[]}`
        act = lv_json ).

  ENDMETHOD.

  METHOD splice_no_token.

    " nothing took the fast path: the document is not touched
    DATA ls_fast TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast_state.
    DATA(lv_json) = `{"A":"z2ui5-fast--1"}`.

    /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                              CHANGING  cv_json   = lv_json ).

    cl_abap_unit_assert=>assert_equals( exp = `{"A":"z2ui5-fast--1"}`
                                        act = lv_json ).

  ENDMETHOD.

  METHOD splice_token_lost.

    " a token the document does not hold, and one it holds twice: both are
    " a table missing from the model, and both are refused
    DATA ls_fast TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast_state.
    ls_fast-uuid = `U1`.
    INSERT VALUE #( token = `z2ui5-fast-U1-1`
                    json  = `[]` ) INTO TABLE ls_fast-t_token.
    INSERT VALUE #( token = `z2ui5-fast-U1-2`
                    json  = `[]` ) INTO TABLE ls_fast-t_token.

    DATA(lv_json) = `{"A":"z2ui5-fast-U1-2"}`.
    TRY.
        /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                                  CHANGING  cv_json   = lv_json ).
        cl_abap_unit_assert=>fail( `a lost token must be refused` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx_lost).
        cl_abap_unit_assert=>assert_true( xsdbool( lx_lost->get_text( ) CS `MODEL_FAST_PATH_TOKEN_LOST` ) ).
    ENDTRY.

    lv_json = `{"A":"z2ui5-fast-U1-1","B":"z2ui5-fast-U1-1"}`.
    TRY.
        /z2ui5/cl_ui5_srv_mdl_out=>json_fast_splice( EXPORTING is_fast = ls_fast
                                                  CHANGING  cv_json   = lv_json ).
        cl_abap_unit_assert=>fail( `a token written twice must be refused` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx_twice).
        cl_abap_unit_assert=>assert_true( xsdbool( lx_twice->get_text( ) CS `MODEL_FAST_PATH_TOKEN_LOST` ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD splice_lost_token_skipped.

    " a token the tree cannot write (main_json_stringify marked it lost)
    " is not expected in the document - every other one still is
    DATA ls_fast TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_fast_state.
    ls_fast-uuid = `U1`.
    INSERT VALUE #( token = `z2ui5-fast-U1-1`
                    json  = `[1]`
                    lost  = abap_true ) INTO TABLE ls_fast-t_token.
    INSERT VALUE #( token = `z2ui5-fast-U1-2`
                    json  = `[2]` ) INTO TABLE ls_fast-t_token.
    DATA(lv_json) = `{"A":"z2ui5-fast-U1-2"}`.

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
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        cl_abap_unit_assert=>assert_true( xsdbool( lx->get_text( ) CS `MODEL_FAST_PATH_TOKEN_LOST` ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD tm_pop_bind.

    DATA lr_val TYPE REF TO data.
    FIELD-SYMBOLS <row>    TYPE any.
    FIELD-SYMBOLS <fixval> TYPE any.
    FIELD-SYMBOLS <val>    TYPE any.
    FIELD-SYMBOLS <struc>  TYPE any.

    DATA(lo_bind) = NEW /z2ui5/cl_ui5_srv_bind( io_cont ).
    ASSIGN io_app->ms_data_row->* TO <row>.
    ASSIGN io_app->ms_fixval->* TO <fixval>.
    LOOP AT io_app->mt_field INTO DATA(lv_field).
      ASSIGN COMPONENT lv_field OF STRUCTURE <row> TO <val>.
      cl_abap_unit_assert=>assert_subrc( ).
      lr_val = REF #( <val> ).
      INSERT lo_bind->main( val    = lr_val
                            config = VALUE #( path_only = abap_true ) ) INTO TABLE result.
      ASSIGN COMPONENT lv_field OF STRUCTURE <fixval> TO <struc>.
      cl_abap_unit_assert=>assert_subrc( ).
      lr_val = REF #( <struc> ).
      INSERT lo_bind->main( val    = lr_val
                            config = VALUE #( path_only = abap_true ) ) INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD tm_pop_ajson_text.

    DATA(li_exp) = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = io_cont->mt_attri
                                                 app   = io_cont->mo_app ).
    LOOP AT io_cont->mt_attri->* REFERENCE INTO DATA(lr_attri) "#EC CI_SORTSEQ
         WHERE bind = abap_true.
      DATA(lr_ref) = lo_model->attri_get_val_ref( lr_attri->name ).
      ASSIGN lr_ref->* TO FIELD-SYMBOL(<val>).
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
    DATA(lo_app) = NEW ltcl_app_tm_pop( ).
    lo_app->mt_field = VALUE #( ( `MANDT` ) ( `MATNR` ) ( `ERSDA` ) ( `ZZ_A_RATHER_LONG_FIELD_NAME_XX` )
                                ( `/CWM/XCWMAT` ) ( `/CWM/VALUM` ) ( `/VSO/R_TILT_IND` ) ( `/SAPMP/KADU` ) ).
    DO 30 TIMES.
      INSERT |F{ sy-index }| INTO TABLE lo_app->mt_field.
    ENDDO.
    lo_app->build( ).
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app = lo_app.

    DATA(lt_path) = tm_pop_bind( io_app  = lo_app
                                 io_cont = lo_cont ).

    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    DATA(lv_act) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).

    " the document the general road writes, and no token left in it
    cl_abap_unit_assert=>assert_equals( exp = tm_pop_ajson_text( lo_cont )
                                        act = lv_act ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_act CS `z2ui5-fast-` ) ).

    " every binding path is one UI5 resolves - no empty segment, at which
    " sap.ui.model.json.JSONModel stops walking - and finds the field's
    " value and its fixed values in the document
    DATA(li_doc) = /z2ui5/cl_ui5_ajs=>parse( lv_act ).
    LOOP AT lo_app->mt_field INTO DATA(lv_field).
      DATA(lv_val_path) = lt_path[ 2 * sy-tabix - 1 ].
      DATA(lv_fix_path) = lt_path[ 2 * sy-tabix ].
      cl_abap_unit_assert=>assert_false( act = xsdbool( lv_val_path CS `//` OR lv_fix_path CS `//` )
                                         msg = |empty path segment for { lv_field }| ).
      cl_abap_unit_assert=>assert_equals( exp = |v-{ lv_field }|
                                          act = li_doc->get_string( lv_val_path )
                                          msg = |value of { lv_field }| ).
      cl_abap_unit_assert=>assert_equals( exp = |a of { lv_field }|
                                          act = li_doc->get_string( |{ lv_fix_path }/1/DESCR| )
                                          msg = |fixed values of { lv_field }| ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = `/MS_FIXVAL/CWM/XCWMAT`
                                        act = lt_path[ 10 ] ).

  ENDMETHOD.

  METHOD tm_pop_legacy_double_slash.

    " a session started before the fix: its draft keeps the client names
    " the bind wrote then (main_attri_db_load takes name_client over), with
    " the empty segment ajson files under a path no parent walks. Not a
    " fast path case - the general road, which writes what it always wrote
    DATA(lo_app) = NEW ltcl_app_tm_pop( ).
    lo_app->mt_field = VALUE #( ( `MATNR` ) ( `/CWM/XCWMAT` ) ).
    lo_app->build( ).
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app = lo_app.
    tm_pop_bind( io_app  = lo_app
                 io_cont = lo_cont ).
    LOOP AT lo_cont->mt_attri->* REFERENCE INTO DATA(lr_attri) "#EC CI_SORTSEQ
         WHERE bind = abap_true.
      lr_attri->name_client = replace( val  = lr_attri->name_client
                                       sub  = `/CWM/`
                                       with = `//CWM/` ).
    ENDLOOP.

    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    DATA(lv_act) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = tm_pop_ajson_text( lo_cont )
                                        act = lv_act ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_act CS `z2ui5-fast-` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"MATNR":[{"DESCR":"a of MATNR"` ) ).

  ENDMETHOD.

  METHOD tm_pop_token_overwritten.

    " a field named like the namespace of another: /CWM/XCWMAT sorts before
    " CWM and sits below it in the document, so the later set of CWM
    " replaces the node holding the first token. The general road loses
    " that value the same way - the document is the same, not an error
    DATA(lo_app) = NEW ltcl_app_tm_pop( ).
    lo_app->mt_field = VALUE #( ( `/CWM/XCWMAT` ) ( `CWM` ) ( `MATNR` ) ).
    lo_app->build( ).
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app = lo_app.
    tm_pop_bind( io_app  = lo_app
                 io_cont = lo_cont ).

    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    DATA(lv_act) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).

    cl_abap_unit_assert=>assert_equals( exp = tm_pop_ajson_text( lo_cont )
                                        act = lv_act ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_act CS `z2ui5-fast-` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `"CWM":[{"DESCR":"a of CWM"` ) ).

  ENDMETHOD.

  METHOD ns_setup.

    eo_app = NEW #( ).
    eo_app->build( ).
    eo_cont = NEW #( ).
    eo_cont->mo_app = eo_app.
    DATA(lo_bind) = NEW /z2ui5/cl_ui5_srv_bind( eo_cont ).
    INSERT lo_bind->main( val    = eo_app->mr_tab
                          config = VALUE #( path_only = abap_true ) ) INTO TABLE et_path.
    INSERT lo_bind->main( val    = eo_app->mr_deep
                          config = VALUE #( path_only = abap_true ) ) INTO TABLE et_path.

  ENDMETHOD.

  METHOD string_cells.

    DATA(lt_text) = VALUE string_table( ( `` ) ( ` ` ) ( `text` ) ( `a"b` ) ( `a\b` )
                                        ( |a\tb| ) ( |a\nb| ) ( |a\rb| ) ).
    LOOP AT lt_text INTO DATA(lv_text).
      cl_abap_unit_assert=>assert_equals(
          exp = |"{ /z2ui5/cl_ui5_util_context=>c_escape_json( lv_text ) }"|
          act = /z2ui5/cl_ui5_srv_mdl_out=>json_cell( iv_cell = lv_text
                                                     iv_kind = `S` ) ).
    ENDLOOP.

  ENDMETHOD.

  METHOD ns_duplicate_groups.

    DATA lt_member TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_ns_member.
    lt_member = VALUE #( ( key = `ABC` sub = `Z` )
                         ( key = `DEF` )
                         ( key = `ABC` )
                         ( key = `DEF` sub = `X` )
                         ( key = `ABC` sub = `A` ) ).
    /z2ui5/cl_ui5_srv_mdl_out=>ns_members_order( CHANGING ct_member = lt_member ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lt_member ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A`
                                        act = lt_member[ 1 ]-sub ).
    cl_abap_unit_assert=>assert_equals( exp = `Z`
                                        act = lt_member[ 2 ]-sub ).
    cl_abap_unit_assert=>assert_equals( exp = `X`
                                        act = lt_member[ 3 ]-sub ).

  ENDMETHOD.

  METHOD ns_fast_path_grouped.

    ns_setup( IMPORTING eo_app  = DATA(lo_app)
                        eo_cont = DATA(lo_cont)
                        et_path = DATA(lt_path) ).
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).

    DATA(lv_exp) = |[\{"AA_FIRST":"A1","CWM":\{"VALUM":10,"XCWMAT":"X1"\},"MATNR":"M1","VSO":\{"R_TILT":"T1"\}\},| &&
                   |\{"AA_FIRST":"A2","CWM":\{"VALUM":20,"XCWMAT":"X2"\},"MATNR":"M2","VSO":\{"R_TILT":"T2"\}\}]|.
    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->attri_json_fast( lo_app->mr_tab ) ).

    " the general road writes the same text for the same table
    DATA(li_tree) = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    FIELD-SYMBOLS <tab> TYPE any.
    ASSIGN lo_app->mr_tab->* TO <tab>.
    li_tree->set( iv_ignore_empty = abap_false
                  iv_path         = `/`
                  iv_val          = <tab> ).
    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = /z2ui5/cl_ui5_srv_mdl_out=>json_ns_text( li_tree->mt_json_tree ) ).

    " and the model carries it, a relative row path resolves in it
    DATA(li_doc) = /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `X2`
                                        act = li_doc->get_string( |{ lt_path[ 1 ] }/2/CWM/XCWMAT| ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CWM/XCWMAT`
                                        act = /z2ui5/cl_ui5_view_builder=>component_path( `/CWM/XCWMAT` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MATNR`
                                        act = /z2ui5/cl_ui5_view_builder=>component_path( `MATNR` ) ).

  ENDMETHOD.

  METHOD ns_struct_grouped.

    DATA(lo_app) = NEW ltcl_app_ns( ).
    lo_app->build( ).
    cl_abap_unit_assert=>assert_equals(
        exp = `{"AA_FIRST":"A1","CWM":{"VALUM":10,"XCWMAT":"X1"},"MATNR":"M1","VSO":{"R_TILT":"T1"}}`
        act = mo_out->attri_json_fast( lo_app->mr_row ) ).

  ENDMETHOD.

  METHOD ns_general_road_grouped.

    ns_setup( IMPORTING eo_app  = DATA(lo_app)
                        eo_cont = DATA(lo_cont)
                        et_path = DATA(lt_path) ).
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    " a deep row is no fast path case
    cl_abap_unit_assert=>assert_initial( NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->attri_json_fast( lo_app->mr_deep ) ).

    DATA(lv_act) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_act CS `z2ui5-fast-` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_act CS `"/` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS
        `[{"ABC":{"ITEMS":[{"AA_FIRST":"A1","CWM":{"VALUM":10,"XCWMAT":"X1"},"MATNR":"M1","VSO":{"R_TILT":"T1"}},` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_act CS `],"NOTE":"note"},"ID":1}]` ) ).
    DATA(li_doc) = /z2ui5/cl_ui5_ajs=>parse( lv_act ).
    cl_abap_unit_assert=>assert_equals( exp = `X2`
                                        act = li_doc->get_string( |{ lt_path[ 2 ] }/1/ABC/ITEMS/2/CWM/XCWMAT| ) ).

  ENDMETHOD.

  METHOD ns_text_plain_identical.

    " the renderer of the general road writes what ajson writes for a value
    " without a namespace - the shapes the identity tests above hold
    DATA(lt_rows) = rows( ).
    DATA(li_tree) = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_tree->set( iv_ignore_empty = abap_false
                  iv_path         = `/`
                  iv_val          = lt_rows ).
    cl_abap_unit_assert=>assert_equals( exp = li_tree->stringify( )
                                        act = /z2ui5/cl_ui5_srv_mdl_out=>json_ns_text( li_tree->mt_json_tree ) ).

    DATA lt_nested TYPE ty_t_nested.
    lt_nested = VALUE #( ( id = 1 ) ( id = 2 ) ).
    li_tree = /z2ui5/cl_ui5_ajs=>create_empty( ii_custom_mapping = /z2ui5/cl_ui5_util_json_fl=>mapper_upper( ) ).
    li_tree->set( iv_ignore_empty = abap_false
                  iv_path         = `/`
                  iv_val          = lt_nested ).
    cl_abap_unit_assert=>assert_equals( exp = li_tree->stringify( )
                                        act = /z2ui5/cl_ui5_srv_mdl_out=>json_ns_text( li_tree->mt_json_tree ) ).

    " and the plain table on the fast path is the text ajson writes
    cl_abap_unit_assert=>assert_equals( exp = ajson_text( lt_rows )
                                        act = mo_out->attri_json_fast( REF #( lt_rows ) ) ).

  ENDMETHOD.

  METHOD ns_omit_initial_grouped.

    " omit_initial is a filter on the compatibility branch - the namespace
    " is grouped there too, the initial cells left out (the test filter
    " drops an initial string; a namespace left without a member is gone)
    DATA(lo_app) = NEW ltcl_app_ns( ).
    lo_app->build( ).
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    ASSIGN lo_app->mr_tab->* TO <tab>.
    DELETE <tab> FROM 2.
    " the row first: the transpiled runtime assigns the ROW for a component
    " of a table expression (ASSIGN COMPONENT ... OF STRUCTURE <tab>[ 1 ])
    ASSIGN <tab>[ 1 ] TO FIELD-SYMBOL(<row>).
    cl_abap_unit_assert=>assert_true( xsdbool( <row> IS ASSIGNED ) ).
    ASSIGN COMPONENT `/CWM/XCWMAT` OF STRUCTURE <row> TO FIELD-SYMBOL(<cell>).
    cl_abap_unit_assert=>assert_subrc( ).
    CLEAR <cell>.
    ASSIGN COMPONENT `/VSO/R_TILT` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
    CLEAR <cell>.
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app = lo_app.
    DATA(lo_client) = NEW /z2ui5/cl_ui5_srv_bind( lo_cont ).
    lo_client->main( val    = lo_app->mr_tab
                     config = VALUE #( path_only     = abap_true
                                       custom_filter = NEW ltcl_shp_filter( ) ) ).
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    DATA(lv_act) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true(
        act = xsdbool( lv_act CS `[{"AA_FIRST":"A1","CWM":{"VALUM":10},"MATNR":"M1"}]` )
        msg = lv_act ).

  ENDMETHOD.

  METHOD ns_delta_applied.

    ns_setup( IMPORTING eo_app  = DATA(lo_app)
                        eo_cont = DATA(lo_cont)
                        et_path = DATA(lt_path) ).
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    " what Lib.buildDeltaFromPaths sends for an edit at /<table>/1/CWM/XCWMAT:
    " the row's member CWM whole, read from the client's model
    DATA(li_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    li_front->set( iv_path = |{ lt_path[ 1 ] }/__delta/1/CWM/XCWMAT|
                   iv_val  = `edited` ).
    li_front->set( iv_path = |{ lt_path[ 1 ] }/__delta/1/CWM/VALUM|
                   iv_val  = `abc` ).
    li_front->set( iv_path = |{ lt_path[ 1 ] }/__delta/1/MATNR|
                   iv_val  = `M-edited` ).
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( li_front ).

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    ASSIGN lo_app->mr_tab->* TO <tab>.
    ASSIGN <tab>[ 1 ] TO FIELD-SYMBOL(<row_1>).
    ASSIGN <tab>[ 2 ] TO FIELD-SYMBOL(<row_2>).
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
    cl_abap_unit_assert=>assert_equals( exp = `/CWM/VALUM`
                                        act = lo_model->mt_skipped[ 1 ]-field ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lo_model->mt_skipped[ 1 ]-row ).

  ENDMETHOD.

  METHOD ns_whole_value_applied.

    " the table sent whole - what the client ships for an edit it cannot
    " express as a row delta (Lib.buildDeltaFromPaths): the array as the
    " model holds it, the namespaces as levels of the rows
    ns_setup( IMPORTING eo_app  = DATA(lo_app)
                        eo_cont = DATA(lo_cont)
                        et_path = DATA(lt_path) ).
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    DATA(li_out) = /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).
    DATA(li_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    li_front->set( iv_path = lt_path[ 1 ]
                   iv_val  = li_out->slice( lt_path[ 1 ] ) ).
    li_front->set( iv_path = |{ lt_path[ 1 ] }/1/CWM/XCWMAT|
                   iv_val  = `whole` ).
    li_front->set( iv_path = |{ lt_path[ 1 ] }/2/VSO/R_TILT|
                   iv_val  = `tilt` ).
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( li_front ).

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    ASSIGN lo_app->mr_tab->* TO <tab>.
    ASSIGN <tab>[ 1 ] TO FIELD-SYMBOL(<row_1>).
    ASSIGN <tab>[ 2 ] TO FIELD-SYMBOL(<row_2>).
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
    DATA(lo_app) = NEW ltcl_app_ns( ).
    lo_app->build( ).
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app = lo_app.
    INSERT NEW /z2ui5/cl_ui5_srv_bind( lo_cont )->main( val     = lo_app->mr_sorted
                                                        config = VALUE #( path_only = abap_true ) ) INTO TABLE lt_path.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    DATA(li_out) = /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).
    DATA(li_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    li_front->set( iv_path = lt_path[ 1 ]
                   iv_val  = li_out->slice( lt_path[ 1 ] ) ).
    li_front->set( iv_path = |{ lt_path[ 1 ] }/1/CWM/XCWMAT|
                   iv_val  = `whole` ).
    " Move the first row behind the second. Its namespace must follow it.
    li_front->set( iv_path = |{ lt_path[ 1 ] }/1/MATNR|
                   iv_val  = `M3` ).
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( li_front ).

    FIELD-SYMBOLS <tab> TYPE SORTED TABLE.
    ASSIGN lo_app->mr_sorted->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).
    LOOP AT <tab> ASSIGNING FIELD-SYMBOL(<row>).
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
    ns_setup( IMPORTING eo_app  = DATA(lo_app)
                        eo_cont = DATA(lo_cont)
                        et_path = DATA(lt_path) ).
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    DATA(li_out) = /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).
    DATA(li_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    li_front->set( iv_path = |{ lt_path[ 2 ] }/__delta/0/ABC|
                   iv_val  = li_out->slice( |{ lt_path[ 2 ] }/1/ABC| ) ).
    li_front->set( iv_path = |{ lt_path[ 2 ] }/__delta/0/ABC/ITEMS/2/CWM/XCWMAT|
                   iv_val  = `deep` ).
    li_front->set( iv_path = |{ lt_path[ 2 ] }/__delta/0/ABC/NOTE|
                   iv_val  = `note2` ).
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( li_front ).

    FIELD-SYMBOLS <deep>  TYPE STANDARD TABLE.
    FIELD-SYMBOLS <items> TYPE STANDARD TABLE.
    ASSIGN lo_app->mr_deep->* TO <deep>.
    ASSIGN <deep>[ 1 ] TO FIELD-SYMBOL(<deep_row>).
    cl_abap_unit_assert=>assert_true( xsdbool( <deep_row> IS ASSIGNED ) ).
    cl_abap_unit_assert=>assert_equals( exp = `note2`
                                        act = ltcl_app_ns=>cell( is_row  = <deep_row>
                                                                 iv_name = `/ABC/NOTE` ) ).
    ASSIGN COMPONENT `/ABC/ITEMS` OF STRUCTURE <deep_row> TO <items>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <items> ) ).
    ASSIGN <items>[ 1 ] TO FIELD-SYMBOL(<item_1>).
    ASSIGN <items>[ 2 ] TO FIELD-SYMBOL(<item_2>).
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
    DATA(lo_app) = NEW ltcl_app_ns( ).
    lo_app->build( ).
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app = lo_app.
    DATA(lv_path) = NEW /z2ui5/cl_ui5_srv_bind( lo_cont )->main( val    = lo_app->mr_ns_key
                                                                config = VALUE #( path_only = abap_true ) ).
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    DATA(li_out) = /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).
    DATA(li_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    DATA(lv_delta) = |{ lv_path }/__delta/0|.
    li_front->set( iv_path = |{ lv_delta }/ABC|
                   iv_val  = li_out->slice( |{ lv_path }/1/ABC| ) ).
    li_front->set( iv_path = |{ lv_delta }/ABC/ITEMS/2/VSO/R_TILT|
                   iv_val  = `edited` ).
    li_front->set( iv_path = |{ lv_delta }/S_FORM|
                   iv_val  = li_out->slice( |{ lv_path }/1/S_FORM| ) ).
    li_front->set( iv_path = |{ lv_delta }/S_FORM/NOTE|
                   iv_val  = `edited` ).
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( li_front ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    FIELD-SYMBOLS <tab>   TYPE STANDARD TABLE.
    FIELD-SYMBOLS <items> TYPE SORTED TABLE.
    ASSIGN lo_app->mr_ns_key->* TO <tab>.
    ASSIGN <tab>[ 1 ] TO FIELD-SYMBOL(<row>).
    ASSIGN COMPONENT `/ABC/ITEMS` OF STRUCTURE <row> TO <items>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <items> ) ).
    LOOP AT <items> ASSIGNING FIELD-SYMBOL(<item>).
      cl_abap_unit_assert=>assert_equals( exp = |X{ sy-tabix }|
                                          act = ltcl_app_ns=>cell( is_row  = <item>
                                                                   iv_name = `/CWM/XCWMAT` ) ).
      cl_abap_unit_assert=>assert_equals( exp = COND string( WHEN sy-tabix = 2 THEN `edited` ELSE `T1` )
                                          act = ltcl_app_ns=>cell( is_row  = <item>
                                                                   iv_name = `/VSO/R_TILT` ) ).
    ENDLOOP.
    ASSIGN COMPONENT `S_FORM` OF STRUCTURE <row> TO FIELD-SYMBOL(<form>).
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
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( li_front ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <items> ) ).

  ENDMETHOD.

  METHOD ns_cell_bind_path.

    " _bind( val = <row>-/cwm/xcwmat tab = ... tab_index = 2 ): the cell
    " path carries the namespace as a level, as the model does
    DATA(lo_app) = NEW ltcl_app_ns( ).
    lo_app->build( ).
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app = lo_app.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    ASSIGN lo_app->mr_tab->* TO <tab>.
    ASSIGN <tab>[ 2 ] TO FIELD-SYMBOL(<row>).
    cl_abap_unit_assert=>assert_true( xsdbool( <row> IS ASSIGNED ) ).
    ASSIGN COMPONENT `/CWM/XCWMAT` OF STRUCTURE <row> TO FIELD-SYMBOL(<cell>).
    cl_abap_unit_assert=>assert_subrc( ).
    DATA(lo_bind) = NEW /z2ui5/cl_ui5_srv_bind( lo_cont ).
    DATA(lv_path) = lo_bind->main( val    = REF #( <cell> )
                                   config = VALUE #( tab       = lo_app->mr_tab
                                                     tab_index = 2
                                                     path_only = abap_true ) ).
    DATA(lv_tab) = lo_bind->main( val    = lo_app->mr_tab
                                  config = VALUE #( path_only = abap_true ) ).
    " UI5 counts the rows from 0
    cl_abap_unit_assert=>assert_equals( exp = |{ lv_tab }/1/CWM/XCWMAT|
                                        act = lv_path ).

    " and the model holds the cell there - ajson counts from 1
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lo_cont->mt_attri
                                                 app   = lo_app ).
    DATA(li_doc) = /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `X2`
                                        act = li_doc->get_string( |{ lv_tab }/2/CWM/XCWMAT| ) ).

  ENDMETHOD.


ENDCLASS.
