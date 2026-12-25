" A filter for the adopt tests. It declares if_serializable_object for the
" same reason the framework's own filters do (see lcl_empty_filter_keep_rows
" in z2ui5_cl_ui5_client.clas.locals_imp): z2ui5_if_ui5_ajs_filter does not
" compose it, and check_serializable( ) refuses a filter that cannot be
" written into the draft.
CLASS ltcl_test_filter DEFINITION FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_ui5_ajs_filter.
    INTERFACES if_serializable_object.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_test_filter IMPLEMENTATION.

  METHOD /z2ui5/if_ui5_ajs_filter~keep_node.

    rv_keep = abap_true.

  ENDMETHOD.

ENDCLASS.


" A second filter class: rebinding an attribute with an implementation other
" than the stored one is refused, whatever the two filters do.
CLASS ltcl_test_filter_other DEFINITION FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_ui5_ajs_filter.
    INTERFACES if_serializable_object.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_test_filter_other IMPLEMENTATION.

  METHOD /z2ui5/if_ui5_ajs_filter~keep_node.

    rv_keep = abap_true.

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_bnd_helper DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES if_serializable_object.

    TYPES:
      BEGIN OF ty_s_row,
        name TYPE string,
        job  TYPE string,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.

    TYPES:
      BEGIN OF ty_s_struc,
        input TYPE string,
      END OF ty_s_struc.

    DATA mv_value TYPE string.
    DATA ms_struc TYPE ty_s_struc.
    DATA mt_tab   TYPE ty_t_row.
ENDCLASS.

CLASS ltcl_bnd_helper IMPLEMENTATION.
ENDCLASS.


CLASS ltcl_bnd_app DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    TYPES:
      BEGIN OF ty_s_deep,
        input TYPE string,
        BEGIN OF s_02,
          input TYPE string,
          BEGIN OF s_03,
            input TYPE string,
            BEGIN OF s_04,
              input TYPE string,
            END OF s_04,
          END OF s_03,
        END OF s_02,
      END OF ty_s_deep.

    " B01 a root value, B02 one named XX - a plain attribute, no reserved node
    DATA mv_value TYPE string.
    DATA xx       TYPE string.
    " B03 four structure levels
    DATA ms_deep  TYPE ty_s_deep.
    " B04 a table of structures, B05 one of strings
    DATA mt_tab     TYPE ltcl_bnd_helper=>ty_t_row.
    DATA mt_strings TYPE string_table.
    " B06 typed and generic references, B07 a runtime-built table
    DATA mr_value TYPE REF TO string.
    DATA mr_any   TYPE REF TO data.
    DATA mr_tab   TYPE REF TO data.
    " B08 a helper instance with values, a structure and a table of its own
    DATA mo_obj   TYPE REF TO ltcl_bnd_helper.
    " a value that looks like a cell and is none
    DATA mv_other TYPE string.

    METHODS fill.
ENDCLASS.


CLASS ltcl_bnd_app IMPLEMENTATION.

  METHOD fill.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA temp1 TYPE ltcl_bnd_helper=>ty_t_row.
    DATA temp2 LIKE LINE OF temp1.
    DATA temp3 TYPE string_table.
    DATA temp5 TYPE REF TO cl_abap_tabledescr.
    DATA lo_tab LIKE temp5.
    FIELD-SYMBOLS <temp6> LIKE LINE OF mt_tab.
    DATA temp7 LIKE sy-tabix.

    mv_value = `value`.
    xx       = `xx`.
    ms_deep-input                = `l1`.
    ms_deep-s_02-input           = `l2`.
    ms_deep-s_02-s_03-input      = `l3`.
    ms_deep-s_02-s_03-s_04-input = `l4`.
    CLEAR temp1.
    temp2-name = `Michael Adams`.
    temp2-job = `Scrum Master`.
    INSERT temp2 INTO TABLE temp1.
    temp2-name = `John Miller`.
    temp2-job = `Product Owner`.
    INSERT temp2 INTO TABLE temp1.
    mt_tab = temp1.
    CLEAR temp3.
    INSERT `one` INTO TABLE temp3.
    INSERT `two` INTO TABLE temp3.
    mt_strings = temp3.

    CREATE DATA mr_value.
    mr_value->* = `typed-ref`.
    CREATE DATA mr_any TYPE string.
    temp5 ?= cl_abap_typedescr=>describe_by_data( mt_tab ).
    lo_tab = temp5.
    CREATE DATA mr_tab TYPE HANDLE lo_tab.
    ASSIGN mr_tab->* TO <tab>.
    <tab> = mt_tab.

    CREATE OBJECT mo_obj.
    mo_obj->mv_value       = `helper`.
    mo_obj->ms_struc-input = `helper-struc`.
    mo_obj->mt_tab         = mt_tab.

    temp7 = sy-tabix.
    READ TABLE mt_tab INDEX 1 ASSIGNING <temp6>.
    sy-tabix = temp7.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    mv_other = <temp6>-name.

  ENDMETHOD.

ENDCLASS.


" a filter WITHOUT if_serializable_object - the one thing a bind refuses
CLASS ltcl_bnd_filter_dead DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_ui5_ajs_filter.
ENDCLASS.

CLASS ltcl_bnd_filter_dead IMPLEMENTATION.

  METHOD /z2ui5/if_ui5_ajs_filter~keep_node.
    rv_keep = abap_true.
  ENDMETHOD.

ENDCLASS.


CLASS ltcl_00_base DEFINITION DEFERRED.
CLASS ltcl_01_path DEFINITION DEFERRED.
CLASS ltcl_02_cell DEFINITION DEFERRED.
CLASS ltcl_03_options DEFINITION DEFERRED.
CLASS /z2ui5/cl_ui5_srv_bind DEFINITION LOCAL FRIENDS ltcl_00_base ltcl_01_path ltcl_02_cell ltcl_03_options.


CLASS ltcl_00_base DEFINITION ABSTRACT
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PROTECTED SECTION.
    DATA mo_app  TYPE REF TO ltcl_bnd_app.
    DATA mo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA mo_bind TYPE REF TO /z2ui5/cl_ui5_srv_bind.

    " main( ) on the same service - what one render's _bind( ) calls do
    METHODS bind
      IMPORTING
        ir_val        TYPE REF TO data
        is_config     TYPE /z2ui5/if_ui5_types=>ty_s_bind_config OPTIONAL
      RETURNING
        VALUE(result) TYPE string.

    " the cell of one row of mo_app->mt_tab, as a reference INTO the table
    " (not the way bind_tab_cell( ) builds its own, so the reference match
    " is exercised rather than satisfied by construction)
    METHODS cell_name
      IMPORTING
        iv_index      TYPE i
      RETURNING
        VALUE(result) TYPE REF TO data.

    METHODS expect_bind_error
      IMPORTING
        ir_val    TYPE REF TO data
        is_config TYPE /z2ui5/if_ui5_types=>ty_s_bind_config
        iv_text   TYPE string.

  PRIVATE SECTION.
    METHODS setup.
ENDCLASS.


CLASS ltcl_00_base IMPLEMENTATION.

  METHOD setup.

    CREATE OBJECT mo_app.
    mo_app->fill( ).
    CREATE OBJECT mo_cont.
    mo_cont->mo_app = mo_app.
    CREATE OBJECT mo_bind EXPORTING APP = mo_cont.

  ENDMETHOD.

  METHOD bind.

    result = mo_bind->main( val    = ir_val
                            config = is_config ).

  ENDMETHOD.

  METHOD cell_name.

    FIELD-SYMBOLS <row> TYPE ltcl_bnd_helper=>ty_s_row.

    READ TABLE mo_app->mt_tab INDEX iv_index ASSIGNING <row>.
    GET REFERENCE OF <row>-name INTO result.

  ENDMETHOD.

  METHOD expect_bind_error.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp1 TYPE xsdboolean.

    TRY.
        bind( ir_val    = ir_val
              is_config = is_config ).
        cl_abap_unit_assert=>fail( |expected a binding error with '{ iv_text }'| ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp1 = boolc( lx->get_text( ) CS iv_text ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp1
                                          msg = |wrong error: { lx->get_text( ) }| ).
    ENDTRY.

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" 01 - the path: for every form, main( ) answers the client path of the
" attribute the value lives in, braces around it
" ---------------------------------------------------------------------------
CLASS ltcl_01_path DEFINITION FINAL INHERITING FROM ltcl_00_base
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    " B01/B02 root values - XX binds like any other name
    METHODS root_value             FOR TESTING RAISING cx_static_check.
    " B03 one path per structure level, the segments as in ABAP
    METHODS structure_levels       FOR TESTING RAISING cx_static_check.
    " B04/B05 a table as a whole, whatever its line
    METHODS whole_table            FOR TESTING RAISING cx_static_check.
    " B06/B07 a dereferenced reference: the deref segment is `*`
    METHODS reference_deref        FOR TESTING RAISING cx_static_check.
    " B08 values inside a helper instance
    METHODS helper_attribute       FOR TESTING RAISING cx_static_check.
    " the same value bound twice gets the same path, and stays bound once
    METHODS bind_idempotent        FOR TESTING RAISING cx_static_check.
    " path_only and switch_default_model decorate the same path
    METHODS path_decorations       FOR TESTING RAISING cx_static_check.
    " a value that is no attribute of the app - the model's error
    METHODS foreign_value_refused  FOR TESTING RAISING cx_static_check.
    " an attribute an interface declares keeps its `~`; a namespaced
    " interface is a level like every namespace
    METHODS interface_names        FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_01_path IMPLEMENTATION.

  METHOD interface_names.

    " no class attribute can carry a `~`, so the interface spelling cannot
    " meet one; no local interface can be named with a namespace, so the
    " names are handed to the method as the dissolve writes them
    DATA ls_attri TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    GET REFERENCE OF ls_attri INTO mo_bind->mr_attri.

    ls_attri-name = `ZIF_STATE~MV_VALUE`.
    cl_abap_unit_assert=>assert_equals( exp = `/ZIF_STATE~MV_VALUE`
                                        act = mo_bind->get_client_name( ) ).
    ls_attri-name = `ZIF_STATE~MS_DATA-FIELD`.
    cl_abap_unit_assert=>assert_equals( exp = `/ZIF_STATE~MS_DATA/FIELD`
                                        act = mo_bind->get_client_name( ) ).
    ls_attri-name = `MI_STATE->ZIF_STATE~MV_VALUE`.
    cl_abap_unit_assert=>assert_equals( exp = `/MI_STATE/ZIF_STATE~MV_VALUE`
                                        act = mo_bind->get_client_name( ) ).
    ls_attri-name = `/NS/IF_STATE~MV_VALUE`.
    cl_abap_unit_assert=>assert_equals( exp = `/NS/IF_STATE~MV_VALUE`
                                        act = mo_bind->get_client_name( ) ).
    ls_attri-name = `MO_HELPER->/NS/IF_STATE~MV_VALUE`.
    cl_abap_unit_assert=>assert_equals( exp = `/MO_HELPER/NS/IF_STATE~MV_VALUE`
                                        act = mo_bind->get_client_name( ) ).

  ENDMETHOD.

  METHOD root_value.

    DATA temp8 LIKE REF TO mo_app->mv_value.
    DATA temp9 LIKE REF TO mo_app->xx.
    GET REFERENCE OF mo_app->mv_value INTO temp8.
cl_abap_unit_assert=>assert_equals( exp = `{/MV_VALUE}`
                                        act = bind( temp8 ) ).
    GET REFERENCE OF mo_app->xx INTO temp9.
cl_abap_unit_assert=>assert_equals( exp = `{/XX}`
                                        act = bind( temp9 ) ).

  ENDMETHOD.

  METHOD structure_levels.

    DATA temp10 LIKE REF TO mo_app->ms_deep.
    DATA temp11 LIKE REF TO mo_app->ms_deep-input.
    DATA temp12 LIKE REF TO mo_app->ms_deep-s_02-input.
    DATA temp13 LIKE REF TO mo_app->ms_deep-s_02-s_03-input.
    DATA temp14 LIKE REF TO mo_app->ms_deep-s_02-s_03-s_04-input.
    GET REFERENCE OF mo_app->ms_deep INTO temp10.
cl_abap_unit_assert=>assert_equals( exp = `{/MS_DEEP}`
                                        act = bind( temp10 ) ).
    GET REFERENCE OF mo_app->ms_deep-input INTO temp11.
cl_abap_unit_assert=>assert_equals( exp = `{/MS_DEEP/INPUT}`
                                        act = bind( temp11 ) ).
    GET REFERENCE OF mo_app->ms_deep-s_02-input INTO temp12.
cl_abap_unit_assert=>assert_equals( exp = `{/MS_DEEP/S_02/INPUT}`
                                        act = bind( temp12 ) ).
    GET REFERENCE OF mo_app->ms_deep-s_02-s_03-input INTO temp13.
cl_abap_unit_assert=>assert_equals( exp = `{/MS_DEEP/S_02/S_03/INPUT}`
                                        act = bind( temp13 ) ).
    GET REFERENCE OF mo_app->ms_deep-s_02-s_03-s_04-input INTO temp14.
cl_abap_unit_assert=>assert_equals( exp = `{/MS_DEEP/S_02/S_03/S_04/INPUT}`
                                        act = bind( temp14 ) ).

  ENDMETHOD.

  METHOD whole_table.

    DATA temp15 LIKE REF TO mo_app->mt_tab.
    DATA temp16 LIKE REF TO mo_app->mt_strings.
    GET REFERENCE OF mo_app->mt_tab INTO temp15.
cl_abap_unit_assert=>assert_equals( exp = `{/MT_TAB}`
                                        act = bind( temp15 ) ).
    GET REFERENCE OF mo_app->mt_strings INTO temp16.
cl_abap_unit_assert=>assert_equals( exp = `{/MT_STRINGS}`
                                        act = bind( temp16 ) ).

  ENDMETHOD.

  METHOD reference_deref.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA temp17 TYPE REF TO data.

    " the app hands over the dereferenced data - _bind( <fs> ), not the
    " reference; the row is `MR_VALUE->*`, `>` dropped and `-` a slash
    cl_abap_unit_assert=>assert_equals( exp = `{/MR_VALUE/*}`
                                        act = bind( mo_app->mr_value ) ).
    cl_abap_unit_assert=>assert_equals( exp = `{/MR_ANY/*}`
                                        act = bind( mo_app->mr_any ) ).
    ASSIGN mo_app->mr_tab->* TO <tab>.
    GET REFERENCE OF <tab> INTO temp17.
cl_abap_unit_assert=>assert_equals( exp = `{/MR_TAB/*}`
                                        act = bind( temp17 ) ).

  ENDMETHOD.

  METHOD helper_attribute.

    DATA temp18 LIKE REF TO mo_app->mo_obj->mv_value.
    DATA temp19 LIKE REF TO mo_app->mo_obj->ms_struc-input.
    DATA temp20 LIKE REF TO mo_app->mo_obj->mt_tab.
    GET REFERENCE OF mo_app->mo_obj->mv_value INTO temp18.
cl_abap_unit_assert=>assert_equals( exp = `{/MO_OBJ/MV_VALUE}`
                                        act = bind( temp18 ) ).
    GET REFERENCE OF mo_app->mo_obj->ms_struc-input INTO temp19.
cl_abap_unit_assert=>assert_equals( exp = `{/MO_OBJ/MS_STRUC/INPUT}`
                                        act = bind( temp19 ) ).
    GET REFERENCE OF mo_app->mo_obj->mt_tab INTO temp20.
cl_abap_unit_assert=>assert_equals( exp = `{/MO_OBJ/MT_TAB}`
                                        act = bind( temp20 ) ).

  ENDMETHOD.

  METHOD bind_idempotent.

    DATA temp21 LIKE REF TO mo_app->mv_value.
DATA lv_first TYPE string.
    DATA temp22 LIKE REF TO mo_app->mv_value.
DATA lv_second TYPE string.
    DATA lv_count TYPE i.
    GET REFERENCE OF mo_app->mv_value INTO temp21.
lv_first  = bind( temp21 ).
    GET REFERENCE OF mo_app->mv_value INTO temp22.
lv_second = bind( temp22 ).

    cl_abap_unit_assert=>assert_equals( exp = lv_first
                                        act = lv_second ).
    cl_abap_unit_assert=>assert_not_initial( lv_first ).
    " one row, bound once
    lv_count = 0.
    LOOP AT mo_cont->mt_attri->* TRANSPORTING NO FIELDS WHERE name = `MV_VALUE` AND bind = abap_true. "#EC CI_SORTSEQ
      lv_count = lv_count + 1.
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lv_count ).

  ENDMETHOD.

  METHOD path_decorations.

    DATA temp23 LIKE REF TO mo_app->ms_deep-input.
DATA temp1 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp24 LIKE REF TO mo_app->mv_value.
DATA temp2 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp25 LIKE REF TO mo_app->mv_value.
DATA temp3 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->ms_deep-input INTO temp23.
CLEAR temp1.
temp1-path_only = abap_true.
cl_abap_unit_assert=>assert_equals( exp = `/MS_DEEP/INPUT`
                                        act = bind( ir_val    = temp23
                                                    is_config = temp1 ) ).
    GET REFERENCE OF mo_app->mv_value INTO temp24.
CLEAR temp2.
temp2-switch_default_model = abap_true.
cl_abap_unit_assert=>assert_equals( exp = `{http>/MV_VALUE}`
                                        act = bind( ir_val    = temp24
                                                    is_config = temp2 ) ).
    GET REFERENCE OF mo_app->mv_value INTO temp25.
CLEAR temp3.
temp3-switch_default_model = abap_true.
temp3-path_only = abap_true.
cl_abap_unit_assert=>assert_equals( exp = `http>/MV_VALUE`
                                        act = bind( ir_val    = temp25
                                                    is_config = temp3 ) ).

  ENDMETHOD.

  METHOD foreign_value_refused.

    DATA lv_local TYPE string VALUE `not an attribute`.

    DATA temp26 LIKE REF TO lv_local.
DATA temp4 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF lv_local INTO temp26.
CLEAR temp4.
expect_bind_error( ir_val    = temp26
                       is_config = temp4
                       iv_text   = `BINDING_ERROR` ).

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" 02 - the cell: a value addressed as one row of a table (config-tab and
" tab_index). ABAP counts rows from 1, the client path from 0; the cell is
" identified by REFERENCE, and the two refusals of bind_tab_cell( ) are the
" only places a wrong call is caught at all
" ---------------------------------------------------------------------------
CLASS ltcl_02_cell DEFINITION FINAL INHERITING FROM ltcl_00_base
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    " row 1 and row 2 - the index resolved and shifted, not assumed
    METHODS row_index_shifted       FOR TESTING RAISING cx_static_check.
    " the second component of the same row
    METHODS other_column            FOR TESTING RAISING cx_static_check.
    " the decorations apply to a cell path too
    METHODS cell_decorations        FOR TESTING RAISING cx_static_check.
    " a cell of the helper's table and of the runtime-built table
    METHODS cell_in_helper_table    FOR TESTING RAISING cx_static_check.
    METHODS cell_in_runtime_table   FOR TESTING RAISING cx_static_check.
    " an index past the last row
    METHODS index_out_of_range      FOR TESTING RAISING cx_static_check.
    " a row index into an EMPTY table is the same error, not a plain bind
    METHODS index_into_empty_table  FOR TESTING RAISING cx_static_check.
    " no tab_index at all (0, the default) and a negative one
    METHODS index_not_positive      FOR TESTING RAISING cx_static_check.
    " a value that is not a component of that row, however equal it looks
    METHODS foreign_value_refused   FOR TESTING RAISING cx_static_check.
    " a table of strings has no component to bind a cell of
    METHODS elementary_row_refused  FOR TESTING RAISING cx_static_check.
    " a `tab` that is no table at all
    METHODS non_table_refused       FOR TESTING RAISING cx_static_check.
    " one render, one service: cells of two tables in turn, and a cell of
    " the runtime-built table after main( ) created that table again
    METHODS cells_of_two_tables     FOR TESTING RAISING cx_static_check.
    METHODS cell_after_recreate     FOR TESTING RAISING cx_static_check.
    " the standard-table verdict is memoised with the component names: the
    " memo only ever holds a table the check passed for, and a refused
    " reference never replaces it
    METHODS std_verdict_memoised    FOR TESTING RAISING cx_static_check.
    " the filter of a cell bind lands on the TABLE, and a second cell with a
    " different filter is refused like a second _bind( ) of the table would
    " be
    METHODS cell_carries_options    FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_02_cell IMPLEMENTATION.

  METHOD cell_carries_options.

    DATA lo_filter TYPE REF TO ltcl_test_filter.
    DATA temp27 LIKE REF TO mo_app->mt_tab.
DATA temp5 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp28 LIKE REF TO mo_app->mt_tab.
DATA lr_tab TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp29 LIKE REF TO mo_app->mt_tab.
DATA temp6 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp30 LIKE REF TO mo_app->mt_tab.
DATA temp7 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    CREATE OBJECT lo_filter TYPE ltcl_test_filter.

    GET REFERENCE OF mo_app->mt_tab INTO temp27.
CLEAR temp5.
temp5-tab = temp27.
temp5-tab_index = 1.
temp5-custom_filter = lo_filter.
bind( ir_val    = cell_name( 1 )
          is_config = temp5 ).

    " stored on the table's row - the one the serializer applies it to
    GET REFERENCE OF mo_app->mt_tab INTO temp28.
lr_tab = mo_bind->get_model( )->main_attri_search( temp28 ).
    cl_abap_unit_assert=>assert_equals( exp = lo_filter
                                        act = lr_tab->custom_filter ).

    " the same option again, for another cell: no conflict
    GET REFERENCE OF mo_app->mt_tab INTO temp29.
CLEAR temp6.
temp6-tab = temp29.
temp6-tab_index = 2.
temp6-custom_filter = lo_filter.
bind( ir_val    = cell_name( 2 )
          is_config = temp6 ).

    " a different filter for a cell of the same table: refused, as the
    " table's own second bind would be - never dropped silently
    GET REFERENCE OF mo_app->mt_tab INTO temp30.
CLEAR temp7.
temp7-tab = temp30.
temp7-tab_index = 1.
CREATE OBJECT temp7-custom_filter TYPE ltcl_test_filter_other.
expect_bind_error( ir_val    = cell_name( 1 )
                       is_config = temp7
                       iv_text   = `Two different filters` ).

  ENDMETHOD.

  METHOD row_index_shifted.

    DATA temp31 LIKE REF TO mo_app->mt_tab.
DATA temp8 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp32 LIKE REF TO mo_app->mt_tab.
DATA temp9 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->mt_tab INTO temp31.
CLEAR temp8.
temp8-tab = temp31.
temp8-tab_index = 1.
cl_abap_unit_assert=>assert_equals( exp = `{/MT_TAB/0/NAME}`
                                        act = bind( ir_val    = cell_name( 1 )
                                                    is_config = temp8 ) ).
    GET REFERENCE OF mo_app->mt_tab INTO temp32.
CLEAR temp9.
temp9-tab = temp32.
temp9-tab_index = 2.
cl_abap_unit_assert=>assert_equals( exp = `{/MT_TAB/1/NAME}`
                                        act = bind( ir_val    = cell_name( 2 )
                                                    is_config = temp9 ) ).

  ENDMETHOD.

  METHOD other_column.

    FIELD-SYMBOLS <row> TYPE ltcl_bnd_helper=>ty_s_row.
      DATA temp33 LIKE REF TO mo_app->mt_tab.
DATA temp10 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp34 LIKE REF TO mo_app->mt_tab.
DATA temp11 LIKE REF TO <row>-job.
DATA temp1 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.

    READ TABLE mo_app->mt_tab INDEX 2 ASSIGNING <row>.

    " A repeated column misses the prediction, then the next one hits.
    DO 2 TIMES.
      GET REFERENCE OF mo_app->mt_tab INTO temp33.
CLEAR temp10.
temp10-tab = temp33.
temp10-tab_index = 2.
cl_abap_unit_assert=>assert_equals( exp = `{/MT_TAB/1/NAME}`
                                          act = bind( ir_val    = cell_name( 2 )
                                                      is_config = temp10 ) ).
    ENDDO.
    GET REFERENCE OF mo_app->mt_tab INTO temp34.
GET REFERENCE OF <row>-job INTO temp11.
CLEAR temp1.
temp1-tab = temp34.
temp1-tab_index = 2.
cl_abap_unit_assert=>assert_equals( exp = `{/MT_TAB/1/JOB}`
                                        act = bind( ir_val    = temp11
                                                    is_config = temp1 ) ).

  ENDMETHOD.

  METHOD cell_decorations.

    DATA temp35 LIKE REF TO mo_app->mt_tab.
DATA temp12 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp36 LIKE REF TO mo_app->mt_tab.
DATA temp13 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->mt_tab INTO temp35.
CLEAR temp12.
temp12-tab = temp35.
temp12-tab_index = 1.
temp12-path_only = abap_true.
cl_abap_unit_assert=>assert_equals( exp = `/MT_TAB/0/NAME`
                                        act = bind( ir_val    = cell_name( 1 )
                                                    is_config = temp12 ) ).
    GET REFERENCE OF mo_app->mt_tab INTO temp36.
CLEAR temp13.
temp13-tab = temp36.
temp13-tab_index = 1.
temp13-switch_default_model = abap_true.
cl_abap_unit_assert=>assert_equals( exp = `{http>/MT_TAB/0/NAME}`
                                        act = bind( ir_val    = cell_name( 1 )
                                                    is_config = temp13 ) ).

  ENDMETHOD.

  METHOD cell_in_helper_table.

    FIELD-SYMBOLS <row> TYPE ltcl_bnd_helper=>ty_s_row.
    DATA temp37 LIKE REF TO mo_app->mo_obj->mt_tab.
DATA temp14 LIKE REF TO <row>-name.
DATA temp2 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.

    READ TABLE mo_app->mo_obj->mt_tab INDEX 1 ASSIGNING <row>.

    GET REFERENCE OF mo_app->mo_obj->mt_tab INTO temp37.
GET REFERENCE OF <row>-name INTO temp14.
CLEAR temp2.
temp2-tab = temp37.
temp2-tab_index = 1.
cl_abap_unit_assert=>assert_equals( exp = `{/MO_OBJ/MT_TAB/0/NAME}`
                                        act = bind( ir_val    = temp14
                                                    is_config = temp2 ) ).

  ENDMETHOD.

  METHOD cell_in_runtime_table.

    FIELD-SYMBOLS <tab>  TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>  TYPE any.
    FIELD-SYMBOLS <name> TYPE any.
    DATA temp38 TYPE REF TO data.
DATA temp15 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.

    ASSIGN mo_app->mr_tab->* TO <tab>.
    READ TABLE <tab> INDEX 2 ASSIGNING <row>.
    ASSIGN COMPONENT `NAME` OF STRUCTURE <row> TO <name>.
    cl_abap_unit_assert=>assert_subrc( ).

    " the table behind a generic reference: the cell path carries the
    " deref segment of the table's own path
GET REFERENCE OF <name> INTO temp38.
CLEAR temp15.
temp15-tab = mo_app->mr_tab.
temp15-tab_index = 2.
cl_abap_unit_assert=>assert_equals( exp = `{/MR_TAB/*/1/NAME}`
                                        act = bind( ir_val    = temp38
                                                    is_config = temp15 ) ).

  ENDMETHOD.

  METHOD non_table_refused.

    " main( ) only checks that config-tab is BOUND and not initial, which a
    " reference to a structure - or to a sorted/hashed table - passes. The
    " ASSIGN to <tab> TYPE STANDARD TABLE then fails, and the row read on the
    " next line would reach an UNASSIGNED field symbol: GETWA_NOT_ASSIGNED,
    " a short dump no TRY can take, for a config mistake the three lines
    " after it are written to answer with a binding error
    DATA temp39 LIKE REF TO mo_app->ms_deep.
DATA temp16 LIKE REF TO mo_app->ms_deep-input.
DATA temp3 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->ms_deep INTO temp39.
GET REFERENCE OF mo_app->ms_deep-input INTO temp16.
CLEAR temp3.
temp3-tab = temp39.
temp3-tab_index = 1.
expect_bind_error( ir_val    = temp16
                       is_config = temp3
                       iv_text   = `BINDING_ERROR_TAB_CELL_LEVEL` ).

  ENDMETHOD.

  METHOD index_out_of_range.

    DATA temp40 LIKE REF TO mo_app->mt_tab.
DATA temp17 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->mt_tab INTO temp40.
CLEAR temp17.
temp17-tab = temp40.
temp17-tab_index = 3.
expect_bind_error( ir_val    = cell_name( 1 )
                       is_config = temp17
                       iv_text   = `BINDING_ERROR_TAB_CELL_LEVEL - Row index out of range` ).

  ENDMETHOD.

  METHOD index_into_empty_table.
    DATA temp41 LIKE REF TO mo_app->mt_tab.
DATA temp18 LIKE REF TO mo_app->mv_other.
DATA temp4 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.

    " an empty table is initial, like the dummy an unsupplied tab arrives
    " as - the call was taken for a plain bind of val and answered with a
    " path of its own, with no word about the row that is not there
    CLEAR mo_app->mt_tab.
    GET REFERENCE OF mo_app->mt_tab INTO temp41.
GET REFERENCE OF mo_app->mv_other INTO temp18.
CLEAR temp4.
temp4-tab = temp41.
temp4-tab_index = 1.
expect_bind_error( ir_val    = temp18
                       is_config = temp4
                       iv_text   = `BINDING_ERROR_TAB_CELL_LEVEL - Row index out of range` ).

  ENDMETHOD.

  METHOD index_not_positive.

    " a cell bind that names the table and forgets tab_index sends 0 - the
    " rows count from 1, so it is the documented binding error (_bind( ),
    " tab_index: a row that does not exist raises it instead of dumping),
    " and so is a negative index. The text is pinned, not just the prefix:
    " bind_tab_cell( ) decides both by an explicit range check now instead of
    " relying on the kernel answering ASSIGN <tab>[ 0 ] / [ -1 ] with
    " sy-subrc 4 - the transpiled runtime answers that the same way, so this
    " test pins the outcome and cannot show the difference on its own
    DATA temp42 LIKE REF TO mo_app->mt_tab.
DATA temp19 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp43 LIKE REF TO mo_app->mt_tab.
DATA temp20 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->mt_tab INTO temp42.
CLEAR temp19.
temp19-tab = temp42.
expect_bind_error( ir_val    = cell_name( 1 )
                       is_config = temp19
                       iv_text   = `BINDING_ERROR_TAB_CELL_LEVEL - Row index out of range` ).
    GET REFERENCE OF mo_app->mt_tab INTO temp43.
CLEAR temp20.
temp20-tab = temp43.
temp20-tab_index = -1.
expect_bind_error( ir_val    = cell_name( 1 )
                       is_config = temp20
                       iv_text   = `BINDING_ERROR_TAB_CELL_LEVEL - Row index out of range` ).

  ENDMETHOD.

  METHOD foreign_value_refused.

    " mv_other holds the same text as the cell - a value, not the cell.
    " The error names the table and the row the cell was looked for in
    DATA temp44 LIKE REF TO mo_app->mt_tab.
DATA temp21 LIKE REF TO mo_app->mv_other.
DATA temp5 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->mt_tab INTO temp44.
GET REFERENCE OF mo_app->mv_other INTO temp21.
CLEAR temp5.
temp5-tab = temp44.
temp5-tab_index = 1.
expect_bind_error( ir_val    = temp21
                       is_config = temp5
                       iv_text   = `BINDING_ERROR_TAB_CELL_LEVEL - No class attribute for binding found in row 1 of '/MT_TAB'` ).

  ENDMETHOD.

  METHOD elementary_row_refused.

    DATA temp45 LIKE REF TO mo_app->mt_strings.
FIELD-SYMBOLS <temp6> TYPE string.
DATA temp22 LIKE REF TO <temp6>.
DATA temp7 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->mt_strings INTO temp45.
READ TABLE mo_app->mt_strings INDEX 1 ASSIGNING <temp6>.
IF sy-subrc <> 0.
  ASSERT 1 = 0.
ENDIF.
GET REFERENCE OF <temp6> INTO temp22.
CLEAR temp7.
temp7-tab = temp45.
temp7-tab_index = 1.
expect_bind_error( ir_val    = temp22
                       is_config = temp7
                       iv_text   = `not a structure` ).

  ENDMETHOD.


  METHOD cells_of_two_tables.

    FIELD-SYMBOLS <row> TYPE ltcl_bnd_helper=>ty_s_row.
    DATA temp46 LIKE REF TO mo_app->mt_tab.
DATA temp23 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp47 LIKE REF TO mo_app->mo_obj->mt_tab.
DATA temp24 LIKE REF TO <row>-name.
DATA temp8 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp48 LIKE REF TO mo_app->mt_tab.
DATA temp25 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp49 LIKE REF TO mo_app->mt_tab.
DATA temp26 LIKE REF TO <row>-name.
DATA temp9 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.

    READ TABLE mo_app->mo_obj->mt_tab INDEX 1 ASSIGNING <row>.

    " app table, helper table, app table again - each answer names ITS table
    GET REFERENCE OF mo_app->mt_tab INTO temp46.
CLEAR temp23.
temp23-tab = temp46.
temp23-tab_index = 1.
cl_abap_unit_assert=>assert_equals( exp = `{/MT_TAB/0/NAME}`
                                        act = bind( ir_val    = cell_name( 1 )
                                                    is_config = temp23 ) ).
    GET REFERENCE OF mo_app->mo_obj->mt_tab INTO temp47.
GET REFERENCE OF <row>-name INTO temp24.
CLEAR temp8.
temp8-tab = temp47.
temp8-tab_index = 1.
cl_abap_unit_assert=>assert_equals( exp = `{/MO_OBJ/MT_TAB/0/NAME}`
                                        act = bind( ir_val    = temp24
                                                    is_config = temp8 ) ).
    GET REFERENCE OF mo_app->mt_tab INTO temp48.
CLEAR temp25.
temp25-tab = temp48.
temp25-tab_index = 2.
cl_abap_unit_assert=>assert_equals( exp = `{/MT_TAB/1/NAME}`
                                        act = bind( ir_val    = cell_name( 2 )
                                                    is_config = temp25 ) ).
    " the two tables hold equal rows (fill copies the one into the other):
    " the helper's cell handed in with the APP's table is a foreign value,
    " not a match by content
    GET REFERENCE OF mo_app->mt_tab INTO temp49.
GET REFERENCE OF <row>-name INTO temp26.
CLEAR temp9.
temp9-tab = temp49.
temp9-tab_index = 1.
expect_bind_error( ir_val    = temp26
                       is_config = temp9
                       iv_text   = `BINDING_ERROR_TAB_CELL_LEVEL` ).

  ENDMETHOD.

  METHOD cell_after_recreate.

    FIELD-SYMBOLS <tab>  TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>  TYPE any.
    FIELD-SYMBOLS <name> TYPE any.
    DATA temp50 TYPE REF TO data.
DATA temp27 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA lr_old_cell TYPE REF TO data.
    DATA lr_old LIKE mo_app->mr_tab.
    DATA temp51 TYPE REF TO cl_abap_tabledescr.
    DATA lo_tab LIKE temp51.
    DATA temp52 TYPE REF TO data.
DATA temp28 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp53 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.

    " a cell of the runtime-built table, as it is
    ASSIGN mo_app->mr_tab->* TO <tab>.
    READ TABLE <tab> INDEX 2 ASSIGNING <row>.
    ASSIGN COMPONENT `NAME` OF STRUCTURE <row> TO <name>.
    cl_abap_unit_assert=>assert_subrc( ).
GET REFERENCE OF <name> INTO temp50.
CLEAR temp27.
temp27-tab = mo_app->mr_tab.
temp27-tab_index = 2.
cl_abap_unit_assert=>assert_equals( exp = `{/MR_TAB/*/1/NAME}`
                                        act = bind( ir_val    = temp50
                                                    is_config = temp27 ) ).
    lr_old = mo_app->mr_tab.
    " a typed target for the REF of a generic field symbol - REF #( ) into
    " an inline declaration has no type to infer (see abap-check)
    GET REFERENCE OF <name> INTO lr_old_cell.

    " main( ) creates the table again - a new object under the same name,
    " one row - and binds a cell of it on the SAME service
    temp51 ?= cl_abap_typedescr=>describe_by_data( mo_app->mt_tab ).
    lo_tab = temp51.
    CREATE DATA mo_app->mr_tab TYPE HANDLE lo_tab.
    ASSIGN mo_app->mr_tab->* TO <tab>.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    ASSIGN COMPONENT `NAME` OF STRUCTURE <row> TO <name>.
    cl_abap_unit_assert=>assert_subrc( ).
    <name> = `re-created`.

GET REFERENCE OF <name> INTO temp52.
CLEAR temp28.
temp28-tab = mo_app->mr_tab.
temp28-tab_index = 1.
cl_abap_unit_assert=>assert_equals( exp = `{/MR_TAB/*/0/NAME}`
                                        act = bind( ir_val    = temp52
                                                    is_config = temp28 ) ).
    " ...and a cell of the old table object is nobody's attribute
    CLEAR temp53.
    temp53-tab = lr_old.
    temp53-tab_index = 2.
    expect_bind_error( ir_val    = lr_old_cell
                       is_config = temp53
                       iv_text   = `BINDING_ERROR` ).

  ENDMETHOD.

  METHOD std_verdict_memoised.

    DATA lr_tab TYPE REF TO data.
    DATA temp54 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp2 TYPE xsdboolean.
    DATA temp55 LIKE REF TO mo_app->ms_deep.
DATA temp29 LIKE REF TO mo_app->ms_deep-input.
DATA temp10 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp3 TYPE xsdboolean.
    DATA temp56 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp4 TYPE xsdboolean.
    GET REFERENCE OF mo_app->mt_tab INTO lr_tab.

    " nothing is memoised before the first cell bind
    cl_abap_unit_assert=>assert_not_bound( mo_bind->mr_cell_tab ).

    " the first cell of a table pays the describe and sets the memo to THAT
    " reference - the one the verdict was answered for
    CLEAR temp54.
    temp54-tab = lr_tab.
    temp54-tab_index = 1.
    cl_abap_unit_assert=>assert_equals( exp = `{/MT_TAB/0/NAME}`
                                        act = bind( ir_val    = cell_name( 1 )
                                                    is_config = temp54 ) ).
    temp2 = boolc( mo_bind->mr_cell_tab = lr_tab ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp2 ).

    " a reference that is no standard table is refused BEFORE anything is
    " memoised for it, so the memo keeps naming the table it was set for -
    " which is what lets the next cell of that table skip the describe
    GET REFERENCE OF mo_app->ms_deep INTO temp55.
GET REFERENCE OF mo_app->ms_deep-input INTO temp29.
CLEAR temp10.
temp10-tab = temp55.
temp10-tab_index = 1.
expect_bind_error( ir_val    = temp29
                       is_config = temp10
                       iv_text   = `no standard table` ).
    temp3 = boolc( mo_bind->mr_cell_tab = lr_tab ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp3 ).

    " the second cell of the memoised table answers through the memo
    CLEAR temp56.
    temp56-tab = lr_tab.
    temp56-tab_index = 2.
    cl_abap_unit_assert=>assert_equals( exp = `{/MT_TAB/1/NAME}`
                                        act = bind( ir_val    = cell_name( 2 )
                                                    is_config = temp56 ) ).
    temp4 = boolc( mo_bind->mr_cell_tab = lr_tab ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp4 ).

  ENDMETHOD.
ENDCLASS.


" ---------------------------------------------------------------------------
" 03 - the options: the filter and the json flag are stored on the
" attribute row and travel with the draft. A later bind adopts what the row
" does not carry yet, keeps what it has, and refuses a different
" implementation or one that cannot be serialized
" ---------------------------------------------------------------------------
CLASS ltcl_03_options DEFINITION FINAL INHERITING FROM ltcl_00_base
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    " the first bind stores both
    METHODS options_stored          FOR TESTING RAISING cx_static_check.
    " a plain first bind invents nothing
    METHODS plain_bind_stores_none  FOR TESTING RAISING cx_static_check.
    " a later bind with a filter or json adopts it
    METHODS later_bind_adopts       FOR TESTING RAISING cx_static_check.
    " a later plain bind keeps them - json only ever turns on
    METHODS later_plain_bind_keeps  FOR TESTING RAISING cx_static_check.
    " the same implementation again is no conflict
    METHODS same_impl_accepted      FOR TESTING RAISING cx_static_check.
    " the same INSTANCE again is no conflict either, and asks no class name
    METHODS same_instance_accepted  FOR TESTING RAISING cx_static_check.
    " the class name of a stored implementation is asked once per service -
    " a re-bind with a fresh instance reads it from the memo
    METHODS impl_name_memoised      FOR TESTING RAISING cx_static_check.
    " a different filter for the same attribute is refused
    METHODS different_filter_refused FOR TESTING RAISING cx_static_check.
    " a filter that cannot be serialized is refused at bind time - on the
    " first bind and when a later bind would adopt it
    METHODS dead_filter_refused     FOR TESTING RAISING cx_static_check.
    " options are per attribute - a second attribute starts clean
    METHODS options_per_attribute   FOR TESTING RAISING cx_static_check.
    " json = abap_true needs an attribute that can HOLD json text - a
    " structure or a table is refused at bind time, not one layer down in
    " the serializer
    METHODS json_on_struc_refused   FOR TESTING RAISING cx_static_check.
    METHODS json_on_table_refused   FOR TESTING RAISING cx_static_check.
    " ... and the refusal reaches a LATER bind too, which is the other way
    " check_json turns on
    METHODS json_later_bind_refused FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_03_options IMPLEMENTATION.

  METHOD options_stored.

    DATA lo_filter TYPE REF TO ltcl_test_filter.
    DATA temp57 LIKE REF TO mo_app->mv_value.
DATA temp30 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA lr_attri LIKE mo_bind->mr_attri.
    CREATE OBJECT lo_filter TYPE ltcl_test_filter.

    GET REFERENCE OF mo_app->mv_value INTO temp57.
CLEAR temp30.
temp30-custom_filter = lo_filter.
temp30-check_json = abap_true.
bind( ir_val    = temp57
          is_config = temp30 ).

    lr_attri = mo_bind->mr_attri.
    cl_abap_unit_assert=>assert_equals( exp = lo_filter
                                        act = lr_attri->custom_filter ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_attri->check_json ).

  ENDMETHOD.

  METHOD plain_bind_stores_none.

    DATA temp58 LIKE REF TO mo_app->mv_value.
    DATA lr_attri LIKE mo_bind->mr_attri.
    GET REFERENCE OF mo_app->mv_value INTO temp58.
bind( temp58 ).

    lr_attri = mo_bind->mr_attri.
    cl_abap_unit_assert=>assert_not_bound( lr_attri->custom_filter ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = lr_attri->check_json ).

  ENDMETHOD.

  METHOD later_bind_adopts.

    " a filter handed to a LATER _bind( ) of an already-bound attribute used
    " to be dropped without a word - and because mt_attri is serialized into
    " the draft, the order of the two calls in the first render decided the
    " behaviour for the rest of the session
    DATA temp59 LIKE REF TO mo_app->mv_value.
    DATA lo_filter TYPE REF TO ltcl_test_filter.
    DATA temp60 LIKE REF TO mo_app->mv_value.
DATA temp31 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp61 LIKE REF TO mo_app->mv_value.
DATA temp32 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA lr_attri LIKE mo_bind->mr_attri.
    GET REFERENCE OF mo_app->mv_value INTO temp59.
bind( temp59 ).

    CREATE OBJECT lo_filter TYPE ltcl_test_filter.
    GET REFERENCE OF mo_app->mv_value INTO temp60.
CLEAR temp31.
temp31-custom_filter = lo_filter.
bind( ir_val    = temp60
          is_config = temp31 ).
    GET REFERENCE OF mo_app->mv_value INTO temp61.
CLEAR temp32.
temp32-check_json = abap_true.
bind( ir_val    = temp61
          is_config = temp32 ).

    lr_attri = mo_bind->mr_attri.
    cl_abap_unit_assert=>assert_equals( exp = lo_filter
                                        act = lr_attri->custom_filter ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_attri->check_json ).

  ENDMETHOD.

  METHOD later_plain_bind_keeps.

    DATA lo_filter TYPE REF TO ltcl_test_filter.
    DATA temp62 LIKE REF TO mo_app->mv_value.
DATA temp33 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp63 LIKE REF TO mo_app->mv_value.
    DATA lr_attri LIKE mo_bind->mr_attri.
    CREATE OBJECT lo_filter TYPE ltcl_test_filter.
    GET REFERENCE OF mo_app->mv_value INTO temp62.
CLEAR temp33.
temp33-custom_filter = lo_filter.
temp33-check_json = abap_true.
bind( ir_val    = temp62
          is_config = temp33 ).

    GET REFERENCE OF mo_app->mv_value INTO temp63.
bind( temp63 ).

    lr_attri = mo_bind->mr_attri.
    cl_abap_unit_assert=>assert_equals( exp = lo_filter
                                        act = lr_attri->custom_filter ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_attri->check_json ).

  ENDMETHOD.

  METHOD same_impl_accepted.

    " a second INSTANCE of the same class - what every render creates anew
    DATA temp64 LIKE REF TO mo_app->mv_value.
DATA temp34 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp65 LIKE REF TO mo_app->mv_value.
DATA temp35 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
DATA lv_path TYPE string.
    GET REFERENCE OF mo_app->mv_value INTO temp64.
CLEAR temp34.
CREATE OBJECT temp34-custom_filter TYPE ltcl_test_filter.
bind( ir_val    = temp64
          is_config = temp34 ).
    GET REFERENCE OF mo_app->mv_value INTO temp65.
CLEAR temp35.
CREATE OBJECT temp35-custom_filter TYPE ltcl_test_filter.
lv_path = bind( ir_val    = temp65
                          is_config = temp35 ).

    cl_abap_unit_assert=>assert_equals( exp = `{/MV_VALUE}`
                                        act = lv_path ).

  ENDMETHOD.

  METHOD same_instance_accepted.

    " an app that keeps its filter in an attribute hands the SAME object to
    " every _bind( ) - the identity decides, no class name is looked up
    DATA lo_filter TYPE REF TO ltcl_test_filter.
    DATA temp66 LIKE REF TO mo_app->mv_value.
DATA temp36 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp67 LIKE REF TO mo_app->mv_value.
DATA temp37 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
DATA lv_path TYPE string.
    CREATE OBJECT lo_filter TYPE ltcl_test_filter.

    GET REFERENCE OF mo_app->mv_value INTO temp66.
CLEAR temp36.
temp36-custom_filter = lo_filter.
bind( ir_val    = temp66
          is_config = temp36 ).
    GET REFERENCE OF mo_app->mv_value INTO temp67.
CLEAR temp37.
temp37-custom_filter = lo_filter.
lv_path = bind( ir_val    = temp67
                          is_config = temp37 ).

    cl_abap_unit_assert=>assert_equals( exp = `{/MV_VALUE}`
                                        act = lv_path ).
    cl_abap_unit_assert=>assert_initial( mo_bind->mt_impl_names ).

  ENDMETHOD.

  METHOD impl_name_memoised.

    DATA lo_stored TYPE REF TO ltcl_test_filter.
    DATA lo_second TYPE REF TO ltcl_test_filter.
    DATA lo_third TYPE REF TO ltcl_test_filter.
    DATA temp68 LIKE REF TO mo_app->mv_value.
DATA temp38 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp69 LIKE REF TO mo_app->mv_value.
DATA temp39 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp70 LIKE REF TO mo_app->mv_value.
DATA temp40 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    FIELD-SYMBOLS <memo> TYPE /z2ui5/cl_ui5_srv_bind=>ty_s_impl_name.
    DATA temp5 TYPE xsdboolean.
    DATA temp71 LIKE REF TO mo_app->mv_value.
DATA temp41 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    CREATE OBJECT lo_stored TYPE ltcl_test_filter.
    CREATE OBJECT lo_second TYPE ltcl_test_filter.
    CREATE OBJECT lo_third TYPE ltcl_test_filter.

    GET REFERENCE OF mo_app->mv_value INTO temp68.
CLEAR temp38.
temp38-custom_filter = lo_stored.
bind( ir_val    = temp68
          is_config = temp38 ).
    cl_abap_unit_assert=>assert_initial( mo_bind->mt_impl_names ).

    " the first re-bind with a fresh instance asks for both names ...
    GET REFERENCE OF mo_app->mv_value INTO temp69.
CLEAR temp39.
temp39-custom_filter = lo_second.
bind( ir_val    = temp69
          is_config = temp39 ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_bind->mt_impl_names ) ).

    " ... the next one only for the new instance: the stored one is read
    " from the memo, under the reference that is stored on the attribute
    GET REFERENCE OF mo_app->mv_value INTO temp70.
CLEAR temp40.
temp40-custom_filter = lo_third.
bind( ir_val    = temp70
          is_config = temp40 ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( mo_bind->mt_impl_names ) ).
    READ TABLE mo_bind->mt_impl_names WITH KEY ref = lo_stored ASSIGNING <memo>.
    temp5 = boolc( <memo> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp5 ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( lo_stored )
                                        act = <memo>-name ).
    cl_abap_unit_assert=>assert_equals( exp = lo_stored
                                        act = mo_bind->mr_attri->custom_filter ).

    " a different implementation is still told apart through the memo
    GET REFERENCE OF mo_app->mv_value INTO temp71.
CLEAR temp41.
CREATE OBJECT temp41-custom_filter TYPE ltcl_test_filter_other.
expect_bind_error( ir_val    = temp71
                       is_config = temp41
                       iv_text   = `Two different filters` ).

  ENDMETHOD.

  METHOD different_filter_refused.

    DATA temp72 LIKE REF TO mo_app->mv_value.
DATA temp42 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp73 LIKE REF TO mo_app->mv_value.
DATA temp43 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->mv_value INTO temp72.
CLEAR temp42.
CREATE OBJECT temp42-custom_filter TYPE ltcl_test_filter.
bind( ir_val    = temp72
          is_config = temp42 ).

    " another implementation of the same interface
    GET REFERENCE OF mo_app->mv_value INTO temp73.
CLEAR temp43.
CREATE OBJECT temp43-custom_filter TYPE ltcl_test_filter_other.
expect_bind_error( ir_val    = temp73
                       is_config = temp43
                       iv_text   = `Two different filters` ).

  ENDMETHOD.

  METHOD dead_filter_refused.

    DATA temp74 LIKE REF TO mo_app->mv_value.
DATA temp44 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp75 LIKE REF TO mo_app->mv_value.
    DATA temp76 LIKE REF TO mo_app->mv_value.
DATA temp45 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->mv_value INTO temp74.
CLEAR temp44.
CREATE OBJECT temp44-custom_filter TYPE ltcl_bnd_filter_dead.
expect_bind_error( ir_val    = temp74
                       is_config = temp44
                       iv_text   = `not serializable` ).

    " ...and the row stays unbound after the refusal, so the next bind is
    " a first one again
    GET REFERENCE OF mo_app->mv_value INTO temp75.
bind( temp75 ).
    GET REFERENCE OF mo_app->mv_value INTO temp76.
CLEAR temp45.
CREATE OBJECT temp45-custom_filter TYPE ltcl_bnd_filter_dead.
expect_bind_error( ir_val    = temp76
                       is_config = temp45
                       iv_text   = `not serializable` ).

  ENDMETHOD.

  METHOD options_per_attribute.

    DATA temp77 LIKE REF TO mo_app->mv_value.
DATA temp46 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp78 LIKE REF TO mo_app->xx.
    DATA lr_attri LIKE mo_bind->mr_attri.
    GET REFERENCE OF mo_app->mv_value INTO temp77.
CLEAR temp46.
CREATE OBJECT temp46-custom_filter TYPE ltcl_test_filter.
temp46-check_json = abap_true.
bind( ir_val    = temp77
          is_config = temp46 ).
    GET REFERENCE OF mo_app->xx INTO temp78.
bind( temp78 ).

    lr_attri = mo_bind->mr_attri.
    cl_abap_unit_assert=>assert_equals( exp = `XX`
                                        act = lr_attri->name ).
    cl_abap_unit_assert=>assert_not_bound( lr_attri->custom_filter ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = lr_attri->check_json ).

  ENDMETHOD.


  METHOD json_on_struc_refused.
        DATA temp79 LIKE REF TO mo_app->ms_deep.
DATA temp47 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
        DATA lx_struc TYPE REF TO /z2ui5/cx_ui5_util_error.

    TRY.
        GET REFERENCE OF mo_app->ms_deep INTO temp79.
CLEAR temp47.
temp47-check_json = abap_true.
bind( ir_val    = temp79
              is_config = temp47 ).
        cl_abap_unit_assert=>fail( `json = abap_true on a STRUCTURE must be refused at bind time` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx_struc.
        cl_abap_unit_assert=>assert_char_cp(
            exp = `*MS_DEEP*`
            act = lx_struc->get_text( )
            msg = `the refusal has to name the attribute the app bound` ).
    ENDTRY.

  ENDMETHOD.

  METHOD json_on_table_refused.
        DATA temp80 LIKE REF TO mo_app->mt_tab.
DATA temp48 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.

    TRY.
        GET REFERENCE OF mo_app->mt_tab INTO temp80.
CLEAR temp48.
temp48-check_json = abap_true.
bind( ir_val    = temp80
              is_config = temp48 ).
        cl_abap_unit_assert=>fail( `json = abap_true on a TABLE must be refused at bind time` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD json_later_bind_refused.

    " the first bind is plain and legal; the second one turns json on, which
    " is the adopt_new_options path rather than update_model_attri
    DATA temp81 LIKE REF TO mo_app->ms_deep.
        DATA temp82 LIKE REF TO mo_app->ms_deep.
DATA temp49 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    GET REFERENCE OF mo_app->ms_deep INTO temp81.
bind( temp81 ).

    TRY.
        GET REFERENCE OF mo_app->ms_deep INTO temp82.
CLEAR temp49.
temp49-check_json = abap_true.
bind( ir_val    = temp82
              is_config = temp49 ).
        cl_abap_unit_assert=>fail( `a LATER bind must not be able to turn json on for a structure` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

    cl_abap_unit_assert=>assert_equals(
        exp = abap_false
        act = mo_bind->mr_attri->check_json
        msg = `the refused bind must not have left check_json on` ).

  ENDMETHOD.
ENDCLASS.
