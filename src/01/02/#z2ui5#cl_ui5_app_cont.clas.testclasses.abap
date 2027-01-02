" ---------------------------------------------------------------------------
" The draft roundtrip as the framework runs it - db_save( ) with the real
" transformation and the draft table, db_load( ) into a fresh container,
" db_load_by_app( ) against a live instance - over the attribute forms that
" broke in the samples: a runtime-built table behind a generic reference,
" the same table referenced three times (once from inside a helper object),
" an elementary reference, a helper that is not serializable, and a sub-app
" held in a REF TO object that changes its class between two roundtrips.
" The per-form catalogue and the invariants live with z2ui5_cl_ui5_srv_model;
" this is the container's contract on top of them.
" ---------------------------------------------------------------------------

CLASS ltcl_cont_dead DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    DATA mv_text TYPE string.
ENDCLASS.

CLASS ltcl_cont_dead IMPLEMENTATION.
ENDCLASS.


CLASS ltcl_cont_inner DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES if_serializable_object.
    DATA mv_inner  TYPE string.
    DATA mr_shared TYPE REF TO data.
ENDCLASS.

CLASS ltcl_cont_inner IMPLEMENTATION.
ENDCLASS.


" the sub-apps of a host (sample 338): different classes, different
" attribute names, each with a runtime-built table and a helper pointing at it
CLASS ltcl_cont_sub_a DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    DATA mt_table  TYPE REF TO data.
    DATA mo_layout TYPE REF TO ltcl_cont_inner.
ENDCLASS.

CLASS ltcl_cont_sub_a IMPLEMENTATION.
  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.
ENDCLASS.


CLASS ltcl_cont_sub_b DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    DATA mt_data TYPE REF TO data.
    DATA mo_lay  TYPE REF TO ltcl_cont_inner.
ENDCLASS.

CLASS ltcl_cont_sub_b IMPLEMENTATION.
  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.
ENDCLASS.


CLASS ltcl_cont_app DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_row,
        col1  TYPE string,
        col2  TYPE i,
        selkz TYPE abap_bool,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.

    DATA mv_string     TYPE string.
    DATA mt_std        TYPE ty_t_row.
    DATA mr_handle_tab TYPE REF TO data.
    DATA mr_shared     TYPE REF TO data.
    DATA mr_elem       TYPE REF TO data.
    DATA mo_inner      TYPE REF TO ltcl_cont_inner.
    DATA mo_dead       TYPE REF TO ltcl_cont_dead.
    DATA mo_any        TYPE REF TO object.

    METHODS fill.

    " a runtime-built table of ONE row - the line type carries a field no
    " dictionary knows, so only S-RTTI can serialize it
    CLASS-METHODS table_create
      IMPORTING
        iv_col1       TYPE string
      RETURNING
        VALUE(result) TYPE REF TO data.
ENDCLASS.


CLASS ltcl_cont_app IMPLEMENTATION.

  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.

  METHOD table_create.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_row  TYPE ty_s_row.
    " c LENGTH 1, not abap_bool: the NodeJS runtime cannot resolve a
    " type-pool type by its absolute name when S-RTTI rebuilds the line
    DATA lv_flag TYPE c LENGTH 1.

    DATA(lt_comp) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_data( ls_row ) )->get_components( ).
    INSERT VALUE #( name = `RUNTIME_ONLY`
                    type = CAST #( cl_abap_datadescr=>describe_by_data( lv_flag ) ) ) INTO TABLE lt_comp.
    DATA(lo_tab) = cl_abap_tabledescr=>create( p_line_type  = cl_abap_structdescr=>create( lt_comp )
                                               p_table_kind = cl_abap_tabledescr=>tablekind_std ).
    CREATE DATA result TYPE HANDLE lo_tab.
    ASSIGN result->* TO <tab>.
    ls_row-col1 = iv_col1.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_row TO <row>.

  ENDMETHOD.

  METHOD fill.

    FIELD-SYMBOLS <elem> TYPE any.

    mv_string = `text`.
    mt_std    = VALUE #( ( col1 = `a` col2 = 1 ) ).

    mr_handle_tab = table_create( `handle` ).
    mr_shared     = mr_handle_tab.

    CREATE DATA mr_elem TYPE string.
    ASSIGN mr_elem->* TO <elem>.
    <elem> = `elem`.

    mo_inner = NEW #( ).
    mo_inner->mv_inner  = `inner`.
    mo_inner->mr_shared = mr_handle_tab.

    mo_dead = NEW #( ).
    mo_dead->mv_text = `dead`.

  ENDMETHOD.

ENDCLASS.


" one link of a chain of objects, the last of which holds a reference
CLASS ltcl_cont_node DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES if_serializable_object.
    DATA mo_next TYPE REF TO ltcl_cont_node.
    DATA mr_row  TYPE REF TO data.
ENDCLASS.


CLASS ltcl_cont_node IMPLEMENTATION.
ENDCLASS.


" ONE anonymous structure and ONE anonymous elementary value, each behind
" several generic references: two attributes of the app and, for the
" structure, a third inside a helper object. A fixture of its own - the one
" above has the TABLE form of this, and its model assertions are exact
CLASS ltcl_cont_shared_app DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_data,
        name  TYPE string,
        count TYPE i,
      END OF ty_s_data.

    DATA gr_row     TYPE REF TO data.
    DATA mr_struc_a TYPE REF TO data.
    DATA mr_struc_b TYPE REF TO data.
    DATA mr_elem_a  TYPE REF TO data.
    DATA mr_elem_b  TYPE REF TO data.
    DATA mo_helper  TYPE REF TO ltcl_cont_inner.
    DATA mo_node    TYPE REF TO ltcl_cont_node.

    METHODS fill.
ENDCLASS.


CLASS ltcl_cont_shared_app IMPLEMENTATION.

  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.

  METHOD fill.

    FIELD-SYMBOLS <struc> TYPE ty_s_data.
    FIELD-SYMBOLS <elem>  TYPE string.

    CREATE DATA mr_struc_a TYPE ty_s_data.
    ASSIGN mr_struc_a->* TO <struc>.
    <struc>-name  = `shared`.
    <struc>-count = 1.
    mr_struc_b = mr_struc_a.

    mo_helper = NEW #( ).
    mo_helper->mv_inner  = `helper`.
    mo_helper->mr_shared = mr_struc_a.

    CREATE DATA mr_elem_a TYPE string.
    ASSIGN mr_elem_a->* TO <elem>.
    <elem> = `shared-elem`.
    mr_elem_b = mr_elem_a.

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_00_base DEFINITION DEFERRED.
CLASS ltcl_01_xml DEFINITION DEFERRED.
CLASS ltcl_02_db DEFINITION DEFERRED.
CLASS ltcl_03_errors DEFINITION DEFERRED.
CLASS ltcl_04_model DEFINITION DEFERRED.
CLASS /z2ui5/cl_ui5_app_cont DEFINITION LOCAL FRIENDS ltcl_00_base ltcl_01_xml ltcl_02_db ltcl_03_errors ltcl_04_model.


CLASS ltcl_00_base DEFINITION ABSTRACT
  FOR TESTING RISK LEVEL HARMLESS DURATION LONG.

  PROTECTED SECTION.
    DATA mo_user TYPE REF TO ltcl_cont_app.
    DATA mo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.

    " binds and answers the name of the row the search chose - for three
    " references to one data object that is the canonical row
    METHODS bind
      IMPORTING
        ir_val        TYPE REF TO data
        iv_path       TYPE string
        io_cont       TYPE REF TO /z2ui5/cl_ui5_app_cont OPTIONAL
      RETURNING
        VALUE(result) TYPE string.

    " every bindable form of the fixture, the model before as the result
    METHODS bind_all
      RETURNING
        VALUE(result) TYPE string.

    " a fresh container from the draft table, the buffer cleared first
    METHODS load_fresh
      IMPORTING
        iv_id         TYPE string
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_app_cont.

    METHODS app_of
      IMPORTING
        io_cont       TYPE REF TO /z2ui5/cl_ui5_app_cont
      RETURNING
        VALUE(result) TYPE REF TO ltcl_cont_app.

    " the identity of the three references and the values, on any instance
    METHODS check_restored
      IMPORTING
        io_app TYPE REF TO ltcl_cont_app.

  PRIVATE SECTION.
    METHODS setup.
ENDCLASS.


CLASS ltcl_00_base IMPLEMENTATION.

  METHOD setup.

    mo_user = NEW #( ).
    mo_user->fill( ).
    mo_cont = NEW #( ).
    mo_cont->mo_app      = mo_user.
    mo_cont->ms_draft-id = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).

  ENDMETHOD.

  METHOD bind.

    DATA(lo_cont) = COND #( WHEN io_cont IS BOUND THEN io_cont ELSE mo_cont ).
    DATA(lr_attri) = lo_cont->create_model( )->main_attri_search( ir_val ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = iv_path.
    result = lr_attri->name.

  ENDMETHOD.

  METHOD bind_all.

    bind( ir_val  = REF #( mo_user->mv_string )
          iv_path = `/MV_STRING` ).
    bind( ir_val  = REF #( mo_user->mt_std )
          iv_path = `/MT_STD` ).
    bind( ir_val  = mo_user->mr_handle_tab
          iv_path = `/MR_HANDLE_TAB` ).
    bind( ir_val  = mo_user->mr_elem
          iv_path = `/MR_ELEM` ).
    bind( ir_val  = REF #( mo_user->mo_inner->mv_inner )
          iv_path = `/MO_INNER_MV_INNER` ).
    result = mo_cont->model_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( result CS `"handle"` ) ).

  ENDMETHOD.

  METHOD load_fresh.

    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).
    result = /z2ui5/cl_ui5_app_cont=>db_load( iv_id ).

  ENDMETHOD.

  METHOD app_of.

    result ?= io_cont->mo_app.

  ENDMETHOD.

  METHOD check_restored.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.

    cl_abap_unit_assert=>assert_equals( exp = `text`
                                        act = io_app->mv_string ).
    cl_abap_unit_assert=>assert_bound( act = io_app->mr_handle_tab
                                       msg = `the runtime-built table was lost` ).
    ASSIGN io_app->mr_handle_tab->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <tab> ) ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( io_app->mr_handle_tab = io_app->mr_shared )
                                      msg = `mr_shared is a copy` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( io_app->mr_handle_tab = io_app->mo_inner->mr_shared )
                                      msg = `the helper's reference is a copy` ).
    cl_abap_unit_assert=>assert_bound( act = io_app->mr_elem
                                       msg = `the elementary reference was lost` ).
    cl_abap_unit_assert=>assert_equals( exp = `inner`
                                        act = io_app->mo_inner->mv_inner ).

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" 01 - the app as a document: all_xml_stringify( ) hands out the container,
" its app and its attribute table as one asXML, and leaves the live
" instance as it was; all_xml_parse( ) gives a new container whose
" attribute table still carries the S-RTTI payloads until they are loaded
" ---------------------------------------------------------------------------
CLASS ltcl_01_xml DEFINITION FINAL INHERITING FROM ltcl_00_base
  FOR TESTING RISK LEVEL HARMLESS DURATION LONG.

  PRIVATE SECTION.
    METHODS heap_ids_without_refs       FOR TESTING RAISING cx_static_check.
    " the live instance goes on rendering after the stringify
    METHODS stringify_leaves_live_alone FOR TESTING RAISING cx_static_check.
    " the document parses into a new container: app, draft, attribute rows
    METHODS parse_gives_new_container   FOR TESTING RAISING cx_static_check.
    " the payloads sit on the parsed rows until the load clears them
    METHODS payload_until_loaded        FOR TESTING RAISING cx_static_check.
    " a helper that is not serializable is dropped, quietly
    METHODS dead_object_dropped         FOR TESTING RAISING cx_static_check.
    " the document is one string of markup, nothing else
    METHODS document_is_asxml           FOR TESTING RAISING cx_static_check.
    " a line break in a bound value survives the roundtrip
    METHODS line_feed_survives          FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_01_xml IMPLEMENTATION.

  METHOD heap_ids_without_refs.

    DATA(lv_xml) = `<root><item id="o29"/></root>`.
    cl_abap_unit_assert=>assert_equals( exp = lv_xml
                                        act = /z2ui5/cl_ui5_app_cont=>xml_norm_heap_ids( lv_xml ) ).
    cl_abap_unit_assert=>assert_equals(
        exp = `<root><ref href="#o1"/><item id="o1"/></root>`
        act = /z2ui5/cl_ui5_app_cont=>xml_norm_heap_ids( `<root><ref href="#o29"/><item id="o29"/></root>` ) ).

  ENDMETHOD.

  METHOD stringify_leaves_live_alone.

    DATA(lv_before) = bind_all( ).

    mo_cont->all_xml_stringify( ).

    check_restored( mo_user ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = mo_cont->model_json_stringify( ) ).
    " ...and a second time, the same
    mo_cont->all_xml_stringify( ).
    check_restored( mo_user ).

  ENDMETHOD.

  METHOD line_feed_survives.

    " a literal line feed survives the draft, so a text area keeps its
    " breaks without writing them as `&#10;`: the open-abap-core parser keeps
    " them (open-abap/open-abap-core#1225 and #1227), and this catches a
    " parser that strips them
    DATA(lv_nl) = /z2ui5/cl_ui5_util_context=>cv_char_util_newline.
    DATA(lv_exp) = |line one{ lv_nl }line two{ lv_nl }{ lv_nl }after a blank one|.

    mo_user->mv_string = lv_exp.
    bind_all( ).

    DATA(lo_parsed) = /z2ui5/cl_ui5_app_cont=>all_xml_parse( mo_cont->all_xml_stringify( ) ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_parsed->create_model( ) )->main_attri_db_load( ).

    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = app_of( lo_parsed )->mv_string ).

  ENDMETHOD.

  METHOD parse_gives_new_container.

    DATA(lv_before) = bind_all( ).
    mo_cont->ms_draft-id_prev     = `PREV`.
    mo_cont->ms_draft-id_prev_app = `PREV_APP`.

    DATA(lo_parsed) = /z2ui5/cl_ui5_app_cont=>all_xml_parse( mo_cont->all_xml_stringify( ) ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_parsed->create_model( ) )->main_attri_db_load( ).

    cl_abap_unit_assert=>assert_false( xsdbool( lo_parsed = mo_cont ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lo_parsed->mo_app = mo_user ) ).
    cl_abap_unit_assert=>assert_equals( exp = mo_cont->ms_draft
                                        act = lo_parsed->ms_draft ).
    check_restored( app_of( lo_parsed ) ).
    " the bound rows came along, with their client names
    cl_abap_unit_assert=>assert_equals( exp = `/MV_STRING`
                                        act = lo_parsed->mt_attri->*[ name = `MV_STRING` ]-name_client ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = lo_parsed->model_json_stringify( ) ).

  ENDMETHOD.

  METHOD payload_until_loaded.

    bind_all( ).

    DATA(lo_parsed) = /z2ui5/cl_ui5_app_cont=>all_xml_parse( mo_cont->all_xml_stringify( ) ).

    " before the load: the generic references are initial, their payload
    " on the row
    DATA(lo_app) = app_of( lo_parsed ).
    cl_abap_unit_assert=>assert_not_bound( lo_app->mr_handle_tab ).
    cl_abap_unit_assert=>assert_not_bound( lo_app->mr_elem ).
    DATA(lv_payloads) = 0.
    LOOP AT lo_parsed->mt_attri->* TRANSPORTING NO FIELDS WHERE srtti_data IS NOT INITIAL. "#EC CI_SORTSEQ
      lv_payloads = lv_payloads + 1.
    ENDLOOP.
    " one for the shared table, one for the elementary reference
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lv_payloads ).

    NEW /z2ui5/cl_ui5_srv_model_db( lo_parsed->create_model( ) )->main_attri_db_load( ).

    check_restored( lo_app ).
    LOOP AT lo_parsed->mt_attri->* TRANSPORTING NO FIELDS WHERE srtti_data IS NOT INITIAL. "#EC CI_SORTSEQ
      cl_abap_unit_assert=>fail( `a payload survived the load` ).
    ENDLOOP.

  ENDMETHOD.

  METHOD dead_object_dropped.

    bind_all( ).
    cl_abap_unit_assert=>assert_bound( mo_user->mo_dead ).

    DATA(lo_parsed) = /z2ui5/cl_ui5_app_cont=>all_xml_parse( mo_cont->all_xml_stringify( ) ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_parsed->create_model( ) )->main_attri_db_load( ).

    cl_abap_unit_assert=>assert_not_bound( app_of( lo_parsed )->mo_dead ).
    " the live one still has it
    cl_abap_unit_assert=>assert_bound( mo_user->mo_dead ).

  ENDMETHOD.

  METHOD document_is_asxml.

    bind_all( ).

    DATA(lv_xml) = mo_cont->all_xml_stringify( ).

    cl_abap_unit_assert=>assert_true( xsdbool( lv_xml CS `<asx:abap` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_xml CS `MT_ATTRI` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_xml CS `text` ) ).

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" 02 - the draft table: db_save( ) writes the document under the draft id
" and marks the app, db_load( ) reads it into a new container (once per
" request - the buffer), db_load_by_app( ) restores against a live instance
" ---------------------------------------------------------------------------
CLASS ltcl_02_db DEFINITION FINAL INHERITING FROM ltcl_00_base
  FOR TESTING RISK LEVEL HARMLESS DURATION LONG.

  PRIVATE SECTION.
    " save, load into a new container: values, references, identity, model
    METHODS save_then_load             FOR TESTING RAISING cx_static_check.
    " the save marks the app initialized and stamps the draft id on it
    METHODS save_marks_app             FOR TESTING RAISING cx_static_check.
    " the draft's own fields (id_prev, id_prev_app) come back
    METHODS draft_fields_survive       FOR TESTING RAISING cx_static_check.
    " one container per draft and request - the buffer
    METHODS load_buffered_per_request  FOR TESTING RAISING cx_static_check.
    " the loaded container binds the same rows again and saves as cleanly
    METHODS second_roundtrip_clean     FOR TESTING RAISING cx_static_check.
    " sample 335: a change through the helper's reference between drafts
    METHODS change_between_drafts      FOR TESTING RAISING cx_static_check.
    " db_load_by_app restores against the LIVE instance handed in
    METHODS load_by_app_live_instance  FOR TESTING RAISING cx_static_check.
    " sample 338: the live host swapped its sub-app's class meanwhile
    METHODS load_by_app_after_swap     FOR TESTING RAISING cx_static_check.
    " a container loaded by app is what a later db_load of the id answers
    METHODS load_by_app_fills_buffer   FOR TESTING RAISING cx_static_check.
    " two saves of one live instance, nothing ran in between: two drafts
    " that load to the same state, and the instance keeps its references
    METHODS two_drafts_one_instance   FOR TESTING RAISING cx_static_check.
    " what a callee wrote through the caller's reference after the caller's
    " save is what the way back keeps - the live object, not the payload
    METHODS load_by_app_keeps_live_data FOR TESTING RAISING cx_static_check.
    " the container this request built for the draft is what a load by
    " ITS app answers - no second parse; another instance of the same id
    " is still restored on its own
    METHODS load_by_app_same_instance  FOR TESTING RAISING cx_static_check.
    " a load by another instance of a buffered id takes the buffer over: the
    " next load of the id - by app or by id - answers that container
    METHODS load_by_app_replaces_buffer FOR TESTING RAISING cx_static_check.
    " the callee gave one of them an object of its own on the live instance:
    " the load by app keeps both where they point
    METHODS shared_object_parted_live FOR TESTING RAISING cx_static_check.
    " one anonymous structure and one anonymous value behind several
    " references: the draft stores each once and every reference is pointed
    " at it again - what is written through one of them after the restore is
    " read through the others, and is what the next model and draft carry
    METHODS shared_object_across_drafts FOR TESTING RAISING cx_static_check.
    " the last in name order sits behind five objects, where the dissolve
    " ends: a binding through the other reference must still find a row
    METHODS shared_object_deep_helper FOR TESTING RAISING cx_static_check.

    " one object behind every reference of that fixture, on any instance
    METHODS check_shared
      IMPORTING
        io_app TYPE REF TO ltcl_cont_shared_app.
ENDCLASS.


CLASS ltcl_02_db IMPLEMENTATION.

  METHOD save_then_load.

    DATA(lv_before) = bind_all( ).

    mo_cont->db_save( ).
    " the save restores in place: the same instance goes on rendering
    check_restored( mo_user ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = mo_cont->model_json_stringify( ) ).

    DATA(lo_loaded) = load_fresh( mo_cont->ms_draft-id ).

    cl_abap_unit_assert=>assert_false( xsdbool( lo_loaded->mo_app = mo_user ) ).
    check_restored( app_of( lo_loaded ) ).
    cl_abap_unit_assert=>assert_not_bound( app_of( lo_loaded )->mo_dead ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = lo_loaded->model_json_stringify( ) ).

  ENDMETHOD.

  METHOD save_marks_app.

    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = mo_cont->mv_check_initialized ).

    mo_cont->db_save( ).

    " the lifecycle latch lives on the container, not on z2ui5_if_app
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_cont->mv_check_initialized ).
    " and the draft id is on the app - what db_load_by_app( ) resolves by
    cl_abap_unit_assert=>assert_equals( exp = mo_cont->ms_draft-id
                                        act = mo_user->/z2ui5/if_app~id_draft ).
    DATA(lo_loaded) = load_fresh( mo_cont->ms_draft-id ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lo_loaded->mv_check_initialized ).
    DATA(lo_app) = app_of( lo_loaded ).
    cl_abap_unit_assert=>assert_equals( exp = mo_cont->ms_draft-id
                                        act = lo_app->/z2ui5/if_app~id_draft ).

  ENDMETHOD.

  METHOD draft_fields_survive.

    mo_cont->ms_draft-id_prev     = `PREV_ID`.
    mo_cont->ms_draft-id_prev_app = `PREV_APP`.
    mo_cont->db_save( ).

    DATA(lo_loaded) = load_fresh( mo_cont->ms_draft-id ).

    cl_abap_unit_assert=>assert_equals( exp = `PREV_ID`
                                        act = lo_loaded->ms_draft-id_prev ).
    cl_abap_unit_assert=>assert_equals( exp = `PREV_APP`
                                        act = lo_loaded->ms_draft-id_prev_app ).

  ENDMETHOD.

  METHOD load_buffered_per_request.

    mo_cont->db_save( ).

    DATA(lo_first)  = load_fresh( mo_cont->ms_draft-id ).
    DATA(lo_second) = /z2ui5/cl_ui5_app_cont=>db_load( mo_cont->ms_draft-id ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lo_first = lo_second )
                                      msg = `two containers for one draft in one request` ).

    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).
    cl_abap_unit_assert=>assert_initial( /z2ui5/cl_ui5_app_cont=>mt_buffer ).
    DATA(lo_third) = /z2ui5/cl_ui5_app_cont=>db_load( mo_cont->ms_draft-id ).
    cl_abap_unit_assert=>assert_false( xsdbool( lo_first = lo_third ) ).

  ENDMETHOD.

  METHOD second_roundtrip_clean.

    bind_all( ).
    DATA(lv_table_row) = bind( ir_val  = mo_user->mr_handle_tab
                               iv_path = `/MR_HANDLE_TAB` ).
    mo_cont->db_save( ).
    DATA(lo_loaded) = load_fresh( mo_cont->ms_draft-id ).
    DATA(lo_app) = app_of( lo_loaded ).

    " the next render binds the same rows
    cl_abap_unit_assert=>assert_equals( exp = lv_table_row
                                        act = bind( io_cont = lo_loaded
                                                    ir_val  = lo_app->mr_handle_tab
                                                    iv_path = `/MR_HANDLE_TAB` ) ).
    DATA(lv_model) = lo_loaded->model_json_stringify( ).

    lo_loaded->ms_draft-id = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    lo_loaded->db_save( ).
    check_restored( lo_app ).
    DATA(lo_third) = load_fresh( lo_loaded->ms_draft-id ).
    check_restored( app_of( lo_third ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_model
                                        act = lo_third->model_json_stringify( ) ).

  ENDMETHOD.

  METHOD change_between_drafts.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_row TYPE ltcl_cont_app=>ty_s_row.

    bind_all( ).
    mo_cont->db_save( ).
    DATA(lo_loaded) = load_fresh( mo_cont->ms_draft-id ).
    DATA(lo_app) = app_of( lo_loaded ).

    " the restored instance changes its data - through the HELPER's
    " reference; the change has to reach the model of the next roundtrip
    ASSIGN lo_app->mo_inner->mr_shared->* TO <tab>.
    ls_row-col1 = `appended after the restore`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_row TO <row>.
    DATA(lv_changed) = lo_loaded->model_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_changed CS `"appended after the restore"` ) ).

    lo_loaded->ms_draft-id = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    lo_loaded->db_save( ).
    DATA(lo_second) = load_fresh( lo_loaded->ms_draft-id ).
    cl_abap_unit_assert=>assert_equals( exp = lv_changed
                                        act = lo_second->model_json_stringify( ) ).
    DATA(lo_app_2) = app_of( lo_second ).
    ASSIGN lo_app_2->mr_handle_tab->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_app_2->mr_handle_tab = lo_app_2->mo_inner->mr_shared ) ).

  ENDMETHOD.

  METHOD load_by_app_same_instance.

    bind_all( ).
    mo_cont->db_save( ).
    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).

    " what nav_app_leave( ) does without a target: get_app( ) parses the
    " draft into a container, and the stack hop then loads BY that app
    DATA(lo_loaded) = /z2ui5/cl_ui5_app_cont=>db_load( mo_cont->ms_draft-id ).
    DATA(lo_by_app) = /z2ui5/cl_ui5_app_cont=>db_load_by_app( app_of( lo_loaded ) ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lo_by_app = lo_loaded )
                                      msg = `the hop parsed the draft a second time` ).

    " the live instance carries the same id but is not the buffered app
    DATA(lo_other) = /z2ui5/cl_ui5_app_cont=>db_load_by_app( mo_user ).
    cl_abap_unit_assert=>assert_false( xsdbool( lo_other = lo_loaded ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_other->mo_app = mo_user ) ).
    check_restored( mo_user ).

  ENDMETHOD.

  METHOD shared_object_parted_live.

    FIELD-SYMBOLS <struc> TYPE ltcl_cont_shared_app=>ty_s_data.

    DATA(lo_user) = NEW ltcl_cont_shared_app( ).
    lo_user->fill( ).
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app      = lo_user.
    lo_cont->ms_draft-id = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    lo_cont->db_save( ).

    DATA ls_data TYPE ltcl_cont_shared_app=>ty_s_data.
    CREATE DATA lo_user->mr_struc_a LIKE ls_data.
    ASSIGN lo_user->mr_struc_a->* TO <struc>.
    <struc>-name = `by the callee`.

    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).
    /z2ui5/cl_ui5_app_cont=>db_load_by_app( lo_user ).

    ASSIGN lo_user->mr_struc_a->* TO <struc>.
    cl_abap_unit_assert=>assert_equals( exp = `by the callee`
                                        act = <struc>-name ).
    ASSIGN lo_user->mr_struc_b->* TO <struc>.
    cl_abap_unit_assert=>assert_equals( exp = `shared`
                                        act = <struc>-name ).

  ENDMETHOD.

  METHOD load_by_app_replaces_buffer.

    bind_all( ).
    mo_cont->db_save( ).
    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).

    " get_app( ) buffered the deserialized instance, then the stack hops to
    " the LIVE instance of the same draft id
    DATA(lo_loaded) = /z2ui5/cl_ui5_app_cont=>db_load( mo_cont->ms_draft-id ).
    DATA(lo_live) = /z2ui5/cl_ui5_app_cont=>db_load_by_app( mo_user ).
    cl_abap_unit_assert=>assert_false( xsdbool( lo_live = lo_loaded ) ).

    " the buffer follows the latest instance: a second hop to it is not
    " parsed again, and a load by id hands out the container around the
    " instance the stack is running - not the stale deserialized copy
    cl_abap_unit_assert=>assert_true(
        act = xsdbool( /z2ui5/cl_ui5_app_cont=>db_load_by_app( mo_user ) = lo_live )
        msg = `the second hop parsed the draft again` ).
    cl_abap_unit_assert=>assert_true(
        act = xsdbool( /z2ui5/cl_ui5_app_cont=>db_load( mo_cont->ms_draft-id ) = lo_live )
        msg = `db_load answered the stale container` ).

  ENDMETHOD.

  METHOD load_by_app_live_instance.

    DATA(lv_before) = bind_all( ).
    mo_cont->db_save( ).

    " the live instance changed a plain value after the save - what the
    " stack navigates back to is THIS instance, not the draft's copy
    mo_user->mv_string = `changed live`.
    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).
    DATA(lo_loaded) = /z2ui5/cl_ui5_app_cont=>db_load_by_app( mo_user ).

    cl_abap_unit_assert=>assert_true( xsdbool( lo_loaded->mo_app = mo_user ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lo_loaded = mo_cont ) ).
    cl_abap_unit_assert=>assert_equals( exp = `changed live`
                                        act = mo_user->mv_string ).
    " the references were restored against the live instance
    cl_abap_unit_assert=>assert_bound( mo_user->mr_handle_tab ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_user->mr_handle_tab = mo_user->mo_inner->mr_shared ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_loaded->model_json_stringify( ) CS `"changed live"` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lo_loaded->model_json_stringify( ) = lv_before ) ).

  ENDMETHOD.

  METHOD load_by_app_after_swap.

    " roundtrip 1: the host renders sub-app A and saves
    DATA(lo_a) = NEW ltcl_cont_sub_a( ).
    lo_a->mt_table  = ltcl_cont_app=>table_create( `a` ).
    lo_a->mo_layout = NEW #( ).
    lo_a->mo_layout->mr_shared = lo_a->mt_table.
    mo_user->mo_any    = lo_a.
    mo_user->mv_string = `1`.
    bind( ir_val  = REF #( mo_user->mv_string )
          iv_path = `/MV_STRING` ).
    bind( ir_val  = lo_a->mt_table
          iv_path = `/MO_ANY_MT_TABLE` ).
    mo_cont->db_save( ).

    " between the roundtrips the host switched its tab: the LIVE instance
    " the stack navigates back to holds an instance of class B now
    DATA(lo_b) = NEW ltcl_cont_sub_b( ).
    lo_b->mt_data = ltcl_cont_app=>table_create( `b` ).
    lo_b->mo_lay  = NEW #( ).
    lo_b->mo_lay->mr_shared = lo_b->mt_data.
    mo_user->mo_any = lo_b.

    " the restore against it must not raise - A's rows resolve to nothing
    " and keep no descriptor
    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).
    DATA(lo_loaded) = /z2ui5/cl_ui5_app_cont=>db_load_by_app( mo_user ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_loaded->mo_app = mo_user ) ).
    cl_abap_unit_assert=>assert_not_bound( lo_loaded->mt_attri->*[ name = `MO_ANY->MT_TABLE->*` ]-o_typedescr ).

    " the next render binds the host's own attribute (walks A's rows) and
    " B's table (not in mt_attri yet) - neither dumps, both are found
    cl_abap_unit_assert=>assert_equals( exp = `MV_STRING`
                                        act = bind( io_cont = lo_loaded
                                                    ir_val  = REF #( mo_user->mv_string )
                                                    iv_path = `/MV_STRING` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_ANY->MT_DATA->*`
                                        act = bind( io_cont = lo_loaded
                                                    ir_val  = lo_b->mt_data
                                                    iv_path = `/MO_ANY_MT_DATA` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lo_loaded->mt_attri->*[ name = `MO_ANY->MT_TABLE->*` ] ) ) ).

    " ...and the draft of THIS roundtrip carries B, restored with identity
    DATA(lv_before) = lo_loaded->model_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_before CS `"b"` ) ).
    lo_loaded->ms_draft-id = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    lo_loaded->db_save( ).
    DATA(lo_second) = load_fresh( lo_loaded->ms_draft-id ).
    DATA lo_b_2 TYPE REF TO ltcl_cont_sub_b.
    lo_b_2 ?= app_of( lo_second )->mo_any.
    cl_abap_unit_assert=>assert_bound( lo_b_2->mt_data ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_b_2->mt_data = lo_b_2->mo_lay->mr_shared ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = lo_second->model_json_stringify( ) ).

  ENDMETHOD.

  METHOD load_by_app_fills_buffer.

    bind_all( ).
    mo_cont->db_save( ).

    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).
    DATA(lo_by_app) = /z2ui5/cl_ui5_app_cont=>db_load_by_app( mo_user ).
    DATA(lo_by_id)  = /z2ui5/cl_ui5_app_cont=>db_load( mo_cont->ms_draft-id ).

    " the same object - whoever reaches the draft in this request mutates
    " the state everybody else sees
    cl_abap_unit_assert=>assert_true( xsdbool( lo_by_app = lo_by_id ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_by_id->mo_app = mo_user ) ).

  ENDMETHOD.


  METHOD two_drafts_one_instance.

    DATA(lv_before) = bind_all( ).
    DATA(lr_tab_before) = mo_user->mr_handle_tab.

    mo_cont->db_save( ).
    DATA(lv_id_1) = mo_cont->ms_draft-id.
    " the next draft id, no main( ) in between - the shape of a navigation
    " hop, which saves the caller and lets the callee read it right after
    mo_cont->ms_draft-id = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    mo_cont->db_save( ).
    DATA(lv_id_2) = mo_cont->ms_draft-id.

    " the live instance: its references back - the SAME objects, not a
    " parsed copy - no payload left on the rows, the model as before
    check_restored( mo_user ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_user->mr_handle_tab = lr_tab_before )
                                      msg = `the save replaced the live table by a copy` ).
    LOOP AT mo_cont->mt_attri->* TRANSPORTING NO FIELDS WHERE srtti_data IS NOT INITIAL. "#EC CI_SORTSEQ
      cl_abap_unit_assert=>fail( `a payload stayed on the live rows` ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = mo_cont->model_json_stringify( ) ).

    " both drafts load to that state
    DATA(lo_first)  = load_fresh( lv_id_1 ).
    DATA(lo_second) = load_fresh( lv_id_2 ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = lo_first->model_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = lo_second->model_json_stringify( ) ).
    check_restored( app_of( lo_first ) ).
    check_restored( app_of( lo_second ) ).

  ENDMETHOD.

  METHOD load_by_app_keeps_live_data.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_row TYPE ltcl_cont_app=>ty_s_row.

    bind_all( ).
    mo_cont->db_save( ).

    " after the save - the caller is on the stack - the callee appends a
    " row through the helper's reference to the shared table
    DATA(lr_live) = mo_user->mr_handle_tab.
    ASSIGN mo_user->mo_inner->mr_shared->* TO <tab>.
    ls_row-col1 = `appended by the callee`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_row TO <row>.

    " the way back restores the draft against the live instance: the
    " table is the live object with two rows, not the payload's copy with
    " one, and the rows carry no payload
    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).
    DATA(lo_loaded) = /z2ui5/cl_ui5_app_cont=>db_load_by_app( mo_user ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_user->mr_handle_tab = lr_live )
                                      msg = `the payload replaced the live table` ).
    ASSIGN mo_user->mr_handle_tab->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_user->mr_handle_tab = mo_user->mr_shared ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_user->mr_handle_tab = mo_user->mo_inner->mr_shared ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_loaded->model_json_stringify( ) CS `"appended by the callee"` ) ).
    LOOP AT lo_loaded->mt_attri->* TRANSPORTING NO FIELDS WHERE srtti_data IS NOT INITIAL. "#EC CI_SORTSEQ
      cl_abap_unit_assert=>fail( `a payload stayed on the rows` ).
    ENDLOOP.

  ENDMETHOD.

  METHOD check_shared.

    cl_abap_unit_assert=>assert_bound( act = io_app->mr_struc_a
                                       msg = `the shared structure was lost` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( io_app->mr_struc_a = io_app->mr_struc_b )
                                      msg = `mr_struc_b is a copy` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( io_app->mr_struc_a = io_app->mo_helper->mr_shared )
                                      msg = `the helper's reference is a copy` ).
    cl_abap_unit_assert=>assert_bound( act = io_app->mr_elem_a
                                       msg = `the shared value was lost` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( io_app->mr_elem_a = io_app->mr_elem_b )
                                      msg = `mr_elem_b is a copy` ).

  ENDMETHOD.

  METHOD shared_object_deep_helper.

    FIELD-SYMBOLS <struc> TYPE ltcl_cont_shared_app=>ty_s_data.

    DATA(lo_user) = NEW ltcl_cont_shared_app( ).
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app = lo_user.

    lo_user->mo_node = NEW #( ).
    DATA(lo_node) = lo_user->mo_node.
    DO 4 TIMES.
      lo_node->mo_next = NEW #( ).
      lo_node = lo_node->mo_next.
    ENDDO.
    DATA ls_data TYPE ltcl_cont_shared_app=>ty_s_data.
    CREATE DATA lo_node->mr_row LIKE ls_data.
    lo_user->gr_row = lo_node->mr_row.

    ASSIGN lo_user->gr_row->* TO <struc>.
    cl_abap_unit_assert=>assert_equals( exp = `GR_ROW->NAME`
                                        act = bind( io_cont = lo_cont
                                                    ir_val  = REF #( <struc>-name )
                                                    iv_path = `/NAME` ) ).

  ENDMETHOD.

  METHOD shared_object_across_drafts.

    FIELD-SYMBOLS <struc> TYPE ltcl_cont_shared_app=>ty_s_data.
    FIELD-SYMBOLS <elem>  TYPE string.
    DATA lo_app TYPE REF TO ltcl_cont_shared_app.

    DATA(lo_user) = NEW ltcl_cont_shared_app( ).
    lo_user->fill( ).
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app      = lo_user.
    lo_cont->ms_draft-id = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).

    " the view reads a field of the structure and the value
    ASSIGN lo_user->mr_struc_a->* TO <struc>.
    bind( io_cont = lo_cont
          ir_val  = REF #( <struc>-name )
          iv_path = `/NAME` ).
    bind( io_cont = lo_cont
          ir_val  = lo_user->mr_elem_a
          iv_path = `/ELEM` ).
    DATA(lv_before) = lo_cont->model_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_before CS `"shared"` AND lv_before CS `"shared-elem"` ) ).

    lo_cont->db_save( ).
    DATA(lo_loaded) = load_fresh( lo_cont->ms_draft-id ).
    lo_app ?= lo_loaded->mo_app.
    check_shared( lo_app ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = lo_loaded->model_json_stringify( ) ).

    " the restored instance writes through ONE reference of each object -
    " the helper's for the structure - and reads the change through another
    ASSIGN lo_app->mo_helper->mr_shared->* TO <struc>.
    <struc>-name = `changed after the restore`.
    ASSIGN lo_app->mr_elem_b->* TO <elem>.
    <elem> = `changed too`.
    ASSIGN lo_app->mr_struc_b->* TO <struc>.
    cl_abap_unit_assert=>assert_equals( exp = `changed after the restore`
                                        act = <struc>-name ).
    ASSIGN lo_app->mr_elem_a->* TO <elem>.
    cl_abap_unit_assert=>assert_equals( exp = `changed too`
                                        act = <elem> ).
    DATA(lv_changed) = lo_loaded->model_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_changed CS `"changed after the restore"`
                                               AND lv_changed CS `"changed too"` ) ).

    lo_loaded->ms_draft-id = /z2ui5/cl_ui5_util_context=>uuid_get_c32( ).
    lo_loaded->db_save( ).
    DATA(lo_second) = load_fresh( lo_loaded->ms_draft-id ).
    cl_abap_unit_assert=>assert_equals( exp = lv_changed
                                        act = lo_second->model_json_stringify( ) ).
    lo_app ?= lo_second->mo_app.
    check_shared( lo_app ).

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" 03 - the errors: a draft whose payload cannot be read back is a named
" error when the data is bound, and a quiet initial reference when it is
" not; a draft that does not exist is an error of the draft service
" ---------------------------------------------------------------------------
CLASS ltcl_03_errors DEFINITION FINAL INHERITING FROM ltcl_00_base
  FOR TESTING RISK LEVEL HARMLESS DURATION LONG.

  PRIVATE SECTION.
    METHODS broken_payload_bound_loud  FOR TESTING RAISING cx_static_check.
    METHODS broken_payload_unbound_ok  FOR TESTING RAISING cx_static_check.
    METHODS unknown_draft_raises       FOR TESTING RAISING cx_static_check.

    " a draft as db_save writes it, except that the payload of every
    " generic reference is not what S-RTTI wrote - answers the row names
    METHODS save_with_broken_payloads
      RETURNING
        VALUE(result) TYPE string_table.
ENDCLASS.


CLASS ltcl_03_errors IMPLEMENTATION.

  METHOD save_with_broken_payloads.

    DATA(lo_model) = mo_cont->create_model( ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_save_srtti( ).
    LOOP AT mo_cont->mt_attri->* REFERENCE INTO DATA(lr_attri) "#EC CI_SORTSEQ
         WHERE srtti_data IS NOT INITIAL.
      " plain text, not malformed markup: a system answers either with a
      " catchable exception, the NodeJS parser ASSERTs on broken markup
      lr_attri->srtti_data = `this is not the serialized type`.
      INSERT lr_attri->name INTO TABLE result.
    ENDLOOP.
    cl_abap_unit_assert=>assert_not_initial( result ).
    DATA(lv_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( mo_cont ).
    /z2ui5/cl_ui5_srv_draft=>get_instance( )->create( draft = mo_cont->ms_draft
                                           model_xml       = lv_xml ).

  ENDMETHOD.

  METHOD broken_payload_bound_loud.

    " the shape of a draft a system upgrade or a type change left behind:
    " the load says so - the alternative is an app running on a cleared
    " reference and a view that comes back empty
    bind( ir_val  = mo_user->mr_handle_tab
          iv_path = `/MR_HANDLE_TAB` ).
    DATA(lt_broken) = save_with_broken_payloads( ).

    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).
    TRY.
        /z2ui5/cl_ui5_app_cont=>db_load( mo_cont->ms_draft-id ).
        cl_abap_unit_assert=>fail( `a draft whose bound data cannot be restored must not load silently` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        DATA(lv_text) = lx->get_text( ).
        cl_abap_unit_assert=>assert_true( xsdbool( lv_text CS `APP_STATE_RESTORE_ERROR` ) ).
        " the error names a broken row - the canonical one of the shared
        " table, whichever of its references sorts last
        DATA(lv_named) = abap_false.
        LOOP AT lt_broken INTO DATA(lv_name).
          IF lv_text CS lv_name.
            lv_named = abap_true.
          ENDIF.
        ENDLOOP.
        cl_abap_unit_assert=>assert_true( act = lv_named
                                          msg = |the error names no row: { lv_text }| ).
    ENDTRY.

  ENDMETHOD.

  METHOD broken_payload_unbound_ok.

    " nothing bound reads the references: the load passes, the references
    " stay initial, everything else is restored
    bind( ir_val  = REF #( mo_user->mv_string )
          iv_path = `/MV_STRING` ).
    save_with_broken_payloads( ).

    DATA(lo_loaded) = load_fresh( mo_cont->ms_draft-id ).

    DATA(lo_app) = app_of( lo_loaded ).
    cl_abap_unit_assert=>assert_equals( exp = `text`
                                        act = lo_app->mv_string ).
    cl_abap_unit_assert=>assert_not_bound( lo_app->mr_handle_tab ).
    cl_abap_unit_assert=>assert_not_bound( lo_app->mr_elem ).
    cl_abap_unit_assert=>assert_equals( exp = `inner`
                                        act = lo_app->mo_inner->mv_inner ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_loaded->model_json_stringify( ) CS `"text"` ) ).

  ENDMETHOD.

  METHOD unknown_draft_raises.

    /z2ui5/cl_ui5_app_cont=>db_load_buffer_clear( ).
    TRY.
        /z2ui5/cl_ui5_app_cont=>db_load( |NO_SUCH_DRAFT_{ /z2ui5/cl_ui5_util_context=>uuid_get_c32( ) }| ).
        cl_abap_unit_assert=>fail( `a draft that does not exist must not load` ).
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" 04 - the model through the container: what model_json_stringify( ) ships
" and what model_json_parse( ) writes back, with the refused cells as its
" answer. The rules per form are with z2ui5_cl_ui5_srv_model; this is the
" container's contract on top of them
" ---------------------------------------------------------------------------
CLASS ltcl_04_model DEFINITION FINAL INHERITING FROM ltcl_00_base
  FOR TESTING RISK LEVEL HARMLESS DURATION LONG.

  PRIVATE SECTION.
    METHODS stringify_bound_rows_only FOR TESTING RAISING cx_static_check.
    METHODS parse_writes_back         FOR TESTING RAISING cx_static_check.
    METHODS parse_answers_refused     FOR TESTING RAISING cx_static_check.
    METHODS nothing_bound_is_empty    FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_04_model IMPLEMENTATION.

  METHOD stringify_bound_rows_only.

    bind( ir_val  = REF #( mo_user->mv_string )
          iv_path = `/MV_STRING` ).
    bind( ir_val  = mo_user->mr_handle_tab
          iv_path = `/MR_HANDLE_TAB` ).

    DATA(lo_json) = /z2ui5/cl_ui5_ajs=>parse( mo_cont->model_json_stringify( ) ).

    cl_abap_unit_assert=>assert_equals( exp = `text`
                                        act = lo_json->get_string( `/MV_STRING` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `handle`
                                        act = lo_json->get_string( `/MR_HANDLE_TAB/1/COL1` ) ).
    cl_abap_unit_assert=>assert_false( lo_json->exists( `/MT_STD` ) ).
    cl_abap_unit_assert=>assert_false( lo_json->exists( `/MO_INNER_MV_INNER` ) ).

  ENDMETHOD.

  METHOD parse_writes_back.

    bind_all( ).
    " a whole value for the scalars, a cell edit (the __delta form) for
    " the runtime-built table
    DATA(lo_front) = /z2ui5/cl_ui5_ajs=>parse(
        `{"MV_STRING":"written","MO_INNER_MV_INNER":"inner-written",` &&
        `"MR_HANDLE_TAB":{"__delta":{"0":{"COL1":"handle-written"}}}}` ).

    DATA(lt_skipped) = mo_cont->model_json_parse( lo_front ).

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    FIELD-SYMBOLS <col> TYPE any.
    cl_abap_unit_assert=>assert_initial( lt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = `written`
                                        act = mo_user->mv_string ).
    cl_abap_unit_assert=>assert_equals( exp = `inner-written`
                                        act = mo_user->mo_inner->mv_inner ).
    ASSIGN mo_user->mr_handle_tab->* TO <tab>.
    ASSIGN <tab>[ 1 ] TO <row>.
    ASSIGN COMPONENT `COL1` OF STRUCTURE <row> TO <col>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `handle-written`
                                        act = <col> ).

  ENDMETHOD.

  METHOD parse_answers_refused.

    bind( ir_val  = REF #( mo_user->mt_std )
          iv_path = `/MT_STD` ).
    " a cell edit whose number is no number: refused, kept, and reported -
    " the other cell of the same edit is written
    DATA(lo_front) = /z2ui5/cl_ui5_ajs=>parse(
        `{"MT_STD":{"__delta":{"0":{"COL1":"still fine","COL2":"not a number"}}}}` ).

    DATA(lt_skipped) = mo_cont->model_json_parse( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = lt_skipped[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `COL2`
                                        act = lt_skipped[ 1 ]-field ).
    cl_abap_unit_assert=>assert_equals( exp = `not a number`
                                        act = lt_skipped[ 1 ]-value ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = mo_user->mt_std[ 1 ]-col2 ).
    cl_abap_unit_assert=>assert_equals( exp = `still fine`
                                        act = mo_user->mt_std[ 1 ]-col1 ).

  ENDMETHOD.

  METHOD nothing_bound_is_empty.

    cl_abap_unit_assert=>assert_equals( exp = `{}`
                                        act = mo_cont->model_json_stringify( ) ).

  ENDMETHOD.

ENDCLASS.
