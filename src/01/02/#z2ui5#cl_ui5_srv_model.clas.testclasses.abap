"------------------------------------------------------------------------
" Helper: app with a tree-like table (rows carry a sub-table and a struct)
"------------------------------------------------------------------------
CLASS ltcl_app_tree DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_node,
        user      TYPE string,
        validated TYPE abap_bool,
      END OF ty_s_node.
    TYPES ty_t_nodes TYPE STANDARD TABLE OF ty_s_node WITH DEFAULT KEY.

    TYPES:
      BEGIN OF ty_s_adr,
        city TYPE string,
        zip  TYPE string,
      END OF ty_s_adr.

    TYPES:
      BEGIN OF ty_s_root,
        user    TYPE string,
        enabled TYPE abap_bool,
        s_adr   TYPE ty_s_adr,
        nodes   TYPE ty_t_nodes,
      END OF ty_s_root.
    TYPES ty_t_tree TYPE STANDARD TABLE OF ty_s_root WITH DEFAULT KEY.

    DATA mt_tree TYPE ty_t_tree.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_tree IMPLEMENTATION.
  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.
ENDCLASS.


CLASS ltcl_app_typed DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_pos,
        qty TYPE i,
      END OF ty_s_pos.
    TYPES ty_t_pos TYPE STANDARD TABLE OF ty_s_pos WITH DEFAULT KEY.
    " the nested shape a row delta cannot be applied to
    TYPES ty_t_pos_sorted TYPE SORTED TABLE OF ty_s_pos WITH UNIQUE KEY qty.

    " a table whose cells are NOT all strings - the only shape in which a
    " delta cell can fail to convert at all
    TYPES:
      BEGIN OF ty_s_row,
        name     TYPE string,
        price    TYPE p LENGTH 9 DECIMALS 2,
        t_pos    TYPE ty_t_pos,
        t_sorted TYPE ty_t_pos_sorted,
        " the three kinds whose wire form is ISO text, not their ABAP form
        dt       TYPE d,
        tm       TYPE t,
        ts       TYPE timestamp,
      END OF ty_s_row.
    TYPES ty_t_tab TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.
    " the one table shape a row delta cannot be applied to
    TYPES ty_t_sorted TYPE SORTED TABLE OF ty_s_row WITH UNIQUE KEY name.

    DATA mt_tab TYPE ty_t_tab.
    DATA mt_sorted TYPE ty_t_sorted.
ENDCLASS.


CLASS ltcl_app_typed IMPLEMENTATION.
  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.
ENDCLASS.


" the numeric and character kinds a delta cell converts into beyond the
" packed price above: what the wire's text has to land as, exactly
CLASS ltcl_app_conv DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_row,
        dec   TYPE decfloat34,
        numc  TYPE n LENGTH 5,
        " p, not int8: 7.02 has no int8 - 31 digits still hold 2^53 + 1
        big   TYPE p LENGTH 16 DECIMALS 0,
        price TYPE p LENGTH 9 DECIMALS 2,
        qty   TYPE i,
        flag  TYPE abap_bool,
        text  TYPE string,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.

    DATA mt_row TYPE ty_t_row.
ENDCLASS.


CLASS ltcl_app_conv IMPLEMENTATION.
  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.
ENDCLASS.


" a filter that keeps every node - the omit_initial road of mdl_out
" (json_custom_set) without dropping what a test asserts on
CLASS ltcl_keep_all DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_ui5_ajs_filter.
ENDCLASS.


CLASS ltcl_keep_all IMPLEMENTATION.
  METHOD /z2ui5/if_ui5_ajs_filter~keep_node.
    rv_keep = abap_true.
  ENDMETHOD.
ENDCLASS.


" the edges of a binding: a structure written as one value (its dates, its
" references), a table of references to rows, and numbers with more digits
" than a double keeps - on every road the model goes out by
CLASS ltcl_app_edge DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_form,
        name TYPE string,
        dt   TYPE d,
        tm   TYPE t,
      END OF ty_s_form.
    TYPES ty_t_form TYPE STANDARD TABLE OF ty_s_form WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_line,
        id     TYPE i,
        s_form TYPE ty_s_form,
      END OF ty_s_line.
    TYPES ty_t_line TYPE STANDARD TABLE OF ty_s_line WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_withref,
        name TYPE string,
        r    TYPE REF TO data,
        o    TYPE REF TO object,
      END OF ty_s_withref.
    TYPES:
      BEGIN OF ty_s_row,
        name TYPE string,
        qty  TYPE i,
      END OF ty_s_row.
    TYPES ty_t_refs TYPE STANDARD TABLE OF REF TO ty_s_row WITH DEFAULT KEY.
    " the shape of a TZNTSTMPL, DEC 21,7 - more digits than a double keeps
    TYPES ty_stamp TYPE p LENGTH 11 DECIMALS 7.
    TYPES:
      BEGIN OF ty_s_wide,
        name       TYPE string,
        changed_at TYPE ty_stamp,
        big        TYPE decfloat34,
        price      TYPE p LENGTH 8 DECIMALS 2,
        ratio      TYPE f,
      END OF ty_s_wide.
    TYPES ty_t_wide TYPE STANDARD TABLE OF ty_s_wide WITH DEFAULT KEY.
    TYPES ty_t_wide_hash TYPE HASHED TABLE OF ty_s_wide WITH UNIQUE KEY name.
    TYPES:
      BEGIN OF ty_s_deep,
        s_wide TYPE ty_s_wide,
        t_wide TYPE ty_t_wide,
      END OF ty_s_deep.

    DATA ms_form    TYPE ty_s_form.
    DATA mt_form    TYPE ty_t_form.
    DATA mt_line    TYPE ty_t_line.
    DATA ms_withref TYPE ty_s_withref.
    DATA mt_refs    TYPE ty_t_refs.
    " bound component by component - the general road's scalars
    DATA ms_wide    TYPE ty_s_wide.
    " bound whole - the fast road
    DATA ms_flat    TYPE ty_s_wide.
    DATA mt_wide    TYPE ty_t_wide.
    " a deep value - the general road, walked
    DATA ms_deep    TYPE ty_s_deep.
    DATA mv_big     TYPE decfloat34.
    " a hashed table - the general road, whose rows are not read by index
    DATA mt_hash    TYPE ty_t_wide_hash.
    " bound with a filter - the omit_initial road
    DATA ms_omit    TYPE ty_s_wide.
    " write-protected from outside the class - the framework must not write
    DATA mv_ro      TYPE string READ-ONLY.
ENDCLASS.


CLASS ltcl_app_edge IMPLEMENTATION.
  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.
ENDCLASS.


" three levels of tables - a delta that walks two nested __delta nodes
CLASS ltcl_app_deep3 DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_leaf,
        qty TYPE i,
        txt TYPE string,
      END OF ty_s_leaf.
    TYPES ty_t_leaf TYPE STANDARD TABLE OF ty_s_leaf WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_mid,
        name   TYPE string,
        t_leaf TYPE ty_t_leaf,
      END OF ty_s_mid.
    TYPES ty_t_mid TYPE STANDARD TABLE OF ty_s_mid WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_top,
        id    TYPE string,
        t_mid TYPE ty_t_mid,
      END OF ty_s_top.
    TYPES ty_t_top TYPE STANDARD TABLE OF ty_s_top WITH DEFAULT KEY.

    DATA mt_top TYPE ty_t_top.
    DATA ms_head TYPE ty_s_leaf.
ENDCLASS.


CLASS ltcl_app_deep3 IMPLEMENTATION.
  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.
ENDCLASS.


" ---------------------------------------------------------------------------
" The shape catalogue: one attribute per FORM an app attribute can take, and
" the same invariants run over every row of mt_attri after every lifecycle
" step. A new form is one more attribute here - every test below picks it
" up. The forms and the numbering follow the test plan (S01-S30).
" ---------------------------------------------------------------------------

" a class that does NOT implement if_serializable_object: the view builder,
" the client, any helper an app keeps in an attribute. It must come back
" initial from the draft - and it must not fail the draft (S15)
CLASS ltcl_shp_dead DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    DATA mv_text TYPE string.
ENDCLASS.

CLASS ltcl_shp_dead IMPLEMENTATION.
ENDCLASS.


" a serializable helper instance with data of its own, a dref that points at
" the OUTER app's anonymous table (sample 339: mo_layout->mr_data) and a
" chain to another instance of itself (S12, S14, S18)
CLASS ltcl_shp_inner DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES if_serializable_object.

    TYPES:
      BEGIN OF ty_s_row,
        col1 TYPE string,
        col2 TYPE i,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.

    DATA mv_inner  TYPE string.
    DATA mt_own    TYPE ty_t_row.
    DATA mr_shared TYPE REF TO data.
    DATA mo_deeper TYPE REF TO ltcl_shp_inner.
ENDCLASS.

CLASS ltcl_shp_inner IMPLEMENTATION.
ENDCLASS.


CLASS ltcl_app_shapes DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_row,
        col1 TYPE string,
        col2 TYPE i,
      END OF ty_s_row.
    TYPES ty_t_row    TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.
    TYPES ty_t_sorted TYPE SORTED TABLE OF ty_s_row WITH UNIQUE KEY col1.
    " the shape of the runtime-built line: a known row plus SELKZ
    TYPES:
      BEGIN OF ty_s_row_sel,
        col1  TYPE string,
        col2  TYPE i,
        selkz TYPE abap_bool,
      END OF ty_s_row_sel.

    TYPES:
      BEGIN OF ty_s_deep,
        v1 TYPE string,
        BEGIN OF l1,
          v2 TYPE string,
          BEGIN OF l2,
            v3 TYPE string,
            BEGIN OF l3,
              v4 TYPE abap_bool,
            END OF l3,
          END OF l2,
        END OF l1,
      END OF ty_s_deep.

    TYPES:
      BEGIN OF ty_s_nested,
        id      TYPE string,
        t_items TYPE ty_t_row,
      END OF ty_s_nested.
    TYPES ty_t_nested TYPE STANDARD TABLE OF ty_s_nested WITH DEFAULT KEY.

    TYPES:
      BEGIN OF ty_s_with_oref,
        text  TYPE string,
        o_obj TYPE REF TO ltcl_shp_inner,
      END OF ty_s_with_oref.

    TYPES:
      BEGIN OF ty_s_with_dref,
        text  TYPE string,
        r_tab TYPE REF TO data,
      END OF ty_s_with_dref.

    TYPES:
      BEGIN OF ty_s_row_ref,
        id     TYPE string,
        r_elem TYPE REF TO string,
        o_obj  TYPE REF TO ltcl_shp_inner,
      END OF ty_s_row_ref.
    TYPES ty_t_row_ref TYPE STANDARD TABLE OF ty_s_row_ref WITH DEFAULT KEY.

    " S01 elementary
    DATA mv_string TYPE string.
    DATA mv_int    TYPE i.
    DATA mv_packed TYPE p LENGTH 8 DECIMALS 2.
    DATA mv_date   TYPE d.
    DATA mv_time   TYPE t.
    DATA mv_bool   TYPE abap_bool.
    DATA mv_xstr   TYPE xstring.
    " S02 flat structure, S03 four levels deep
    DATA ms_flat   TYPE ty_s_row.
    DATA ms_deep   TYPE ty_s_deep.
    " S04 standard, S05 sorted, S06 elementary line, S07 nested table
    DATA mt_std     TYPE ty_t_row.
    DATA mt_sorted  TYPE ty_t_sorted.
    DATA mt_strings TYPE string_table.
    DATA mt_nested  TYPE ty_t_nested.
    " S08 statically typed drefs
    DATA mr_typed_tab   TYPE REF TO ty_t_row.
    DATA mr_typed_struc TYPE REF TO ty_s_row.
    DATA mr_typed_elem  TYPE REF TO string.
    " S09 generic drefs created TYPE HANDLE (anonymous line type)
    DATA mr_handle_tab   TYPE REF TO data.
    DATA mr_handle_struc TYPE REF TO data.
    " S10 generic dref, elementary target
    DATA mr_elem TYPE REF TO data.
    " S11 drefs INTO other attributes
    DATA mr_alias_struc TYPE REF TO data.
    DATA mr_alias_tab   TYPE REF TO data.
    " S12 three drefs on ONE anonymous table - the third sits in mo_inner
    DATA mr_shared_a TYPE REF TO data.
    DATA mr_shared_b TYPE REF TO data.
    " S13 a dref whose target is a dref
    DATA mr_ref_ref TYPE REF TO data.
    " S14 serializable instance (with a chain inside), S15 a dead one
    DATA mo_inner TYPE REF TO ltcl_shp_inner.
    DATA mo_dead  TYPE REF TO ltcl_shp_dead.
    " S19 object as component, S20 dref as component - and both as cells
    DATA ms_with_oref TYPE ty_s_with_oref.
    DATA ms_with_dref TYPE ty_s_with_dref.
    DATA mt_rows_ref  TYPE ty_t_row_ref.
    " S25 a table whose rows hold RTTI descriptors - abap_component_tab, the
    " attribute every runtime-typed sample keeps (184, 190, 194, 199, 212)
    DATA mt_comp TYPE abap_component_tab.
    " S26 an anonymous STRUCTURE whose components are tables (194 ms_fixval)
    DATA mr_handle_nested TYPE REF TO data.
    " S27 a second helper over the same data as the first, and pointing at
    " a TYPED table attribute of the app (334: two objects, one target;
    " 347: the bound table aliased from inside a helper)
    DATA mo_inner_2 TYPE REF TO ltcl_shp_inner.
    " S28 an interface-typed reference (what a host keeps its sub-app in
    " when it is not REF TO object), S29 a table of object references
    DATA mi_app  TYPE REF TO /z2ui5/if_app.
    TYPES temp1_29d92c7aed TYPE STANDARD TABLE OF REF TO ltcl_shp_inner WITH DEFAULT KEY.
DATA mt_apps TYPE temp1_29d92c7aed.
    " S30 a string with markup, quotes and a line break - what has to pass
    " the JSON writer, the asXML of the draft and the way back unchanged
    DATA mv_markup TYPE string.

    METHODS fill.
    METHODS get_protected
      RETURNING
        VALUE(result) TYPE string.
    " the address of a protected attribute - what a search for it gets
    METHODS get_protected_ref
      RETURNING
        VALUE(result) TYPE REF TO data.

  PROTECTED SECTION.
    " S23 - serialized with the rest, never dissolved, never bindable
    DATA mv_protected TYPE string.
    DATA mo_hidden    TYPE REF TO ltcl_shp_dead.
ENDCLASS.


CLASS ltcl_app_shapes IMPLEMENTATION.

  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.

  METHOD get_protected.
    result = mv_protected.
  ENDMETHOD.

  METHOD get_protected_ref.
    GET REFERENCE OF mv_protected INTO result.
  ENDMETHOD.

  METHOD fill.

    FIELD-SYMBOLS <tab>   TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>   TYPE any.
    FIELD-SYMBOLS <elem>  TYPE any.
    DATA ls_sel TYPE ty_s_row_sel.
    DATA temp1 TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp2 LIKE LINE OF temp1.
    DATA temp3 TYPE ltcl_app_shapes=>ty_t_sorted.
    DATA temp4 LIKE LINE OF temp3.
    DATA temp5 TYPE string_table.
    DATA temp7 TYPE ltcl_app_shapes=>ty_t_nested.
    DATA temp8 LIKE LINE OF temp7.
    DATA temp6 TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp18 LIKE LINE OF temp6.
    DATA temp20 TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp21 LIKE LINE OF temp20.
    DATA temp9 TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp10 LIKE LINE OF temp9.
    DATA temp11 TYPE REF TO cl_abap_structdescr.
    DATA lo_line LIKE temp11.
    DATA lt_comp TYPE abap_component_tab.
    DATA lv_flag TYPE c LENGTH 1.
    DATA temp12 TYPE abap_componentdescr.
    DATA temp22 TYPE REF TO cl_abap_datadescr.
    DATA lo_struc TYPE REF TO cl_abap_structdescr.
    DATA lo_tab TYPE REF TO cl_abap_tabledescr.
    DATA temp13 TYPE ltcl_shp_inner=>ty_t_row.
    DATA temp14 LIKE LINE OF temp13.
    DATA lt_nested_comp TYPE abap_component_tab.
    DATA temp15 TYPE abap_componentdescr.
    DATA temp23 TYPE REF TO cl_abap_datadescr.
    DATA temp16 TYPE abap_componentdescr.
    DATA temp24 TYPE REF TO cl_abap_datadescr.
    DATA lo_nested TYPE REF TO cl_abap_structdescr.
    FIELD-SYMBOLS <row_ref> TYPE ltcl_app_shapes=>ty_s_row_ref.
    DATA temp17 TYPE REF TO ltcl_shp_inner.
    FIELD-SYMBOLS <temp18> LIKE LINE OF mt_apps.
    DATA temp19 LIKE sy-tabix.

    mv_string = `text`.
    mv_int    = 42.
    mv_packed = '1234.56'.
    mv_date   = '20240115'.
    mv_time   = '123045'.
    mv_bool   = abap_true.
    mv_xstr   = 'DEADBEEF'.

    CLEAR ms_flat.
    ms_flat-col1 = `flat`.
    ms_flat-col2 = 1.
    ms_deep-v1          = `v1`.
    ms_deep-l1-v2       = `v2`.
    ms_deep-l1-l2-v3    = `v3`.
    ms_deep-l1-l2-l3-v4 = abap_true.

    CLEAR temp1.
    temp2-col1 = `a`.
    temp2-col2 = 1.
    INSERT temp2 INTO TABLE temp1.
    temp2-col1 = `b`.
    temp2-col2 = 2.
    INSERT temp2 INTO TABLE temp1.
    mt_std     = temp1.
    CLEAR temp3.
    temp4-col1 = `x`.
    temp4-col2 = 9.
    INSERT temp4 INTO TABLE temp3.
    temp4-col1 = `y`.
    temp4-col2 = 8.
    INSERT temp4 INTO TABLE temp3.
    mt_sorted  = temp3.
    CLEAR temp5.
    INSERT `one` INTO TABLE temp5.
    INSERT `two` INTO TABLE temp5.
    mt_strings = temp5.
    CLEAR temp7.
    temp8-id = `n1`.
    CLEAR temp6.
    temp18-col1 = `n1a`.
    temp18-col2 = 1.
    INSERT temp18 INTO TABLE temp6.
    temp8-t_items = temp6.
    INSERT temp8 INTO TABLE temp7.
    temp8-id = `n2`.
    CLEAR temp20.
    temp21-col1 = `n2a`.
    temp21-col2 = 2.
    INSERT temp21 INTO TABLE temp20.
    temp21-col1 = `n2b`.
    temp21-col2 = 3.
    INSERT temp21 INTO TABLE temp20.
    temp8-t_items = temp20.
    INSERT temp8 INTO TABLE temp7.
    mt_nested  = temp7.

    CREATE DATA mr_typed_tab.
    CLEAR temp9.
    temp10-col1 = `typed`.
    temp10-col2 = 7.
    INSERT temp10 INTO TABLE temp9.
    mr_typed_tab->* = temp9.
    CREATE DATA mr_typed_struc.
    CLEAR mr_typed_struc->*.
    mr_typed_struc->*-col1 = `typed-struc`.
    mr_typed_struc->*-col2 = 8.
    CREATE DATA mr_typed_elem.
    mr_typed_elem->* = `typed-elem`.

    " the anonymous line type of a runtime-built table: the components of a
    " known structure plus a field that exists in NO dictionary (SELKZ in
    " the samples)
    temp11 ?= cl_abap_typedescr=>describe_by_data( ms_flat ).
    lo_line = temp11.
    lt_comp = lo_line->get_components( ).
    " c LENGTH 1, not abap_bool: a type-pool type carries a full absolute
    " name (\TYPE-POOL=ABAP\TYPE=ABAP_BOOL) that S-RTTI resolves by name -
    " fine on a system, unknown to the NodeJS runtime, which only answers
    " for the built-in types by their anonymous names
    CLEAR temp12.
    temp12-name = `SELKZ`.
    temp22 ?= cl_abap_datadescr=>describe_by_data( lv_flag ).
    temp12-type = temp22.
    INSERT temp12 INTO TABLE lt_comp.
    lo_struc = cl_abap_structdescr=>create( lt_comp ).
    lo_tab   = cl_abap_tabledescr=>create( p_line_type  = lo_struc
                                                 p_table_kind = cl_abap_tabledescr=>tablekind_std ).

    CREATE DATA mr_handle_tab TYPE HANDLE lo_tab.
    ASSIGN mr_handle_tab->* TO <tab>.
    CLEAR ls_sel.
    ls_sel-col1 = `handle-row-1`.
    ls_sel-selkz = abap_true.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    CLEAR ls_sel.
    ls_sel-col1 = `handle-row-2`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.

    CREATE DATA mr_handle_struc TYPE HANDLE lo_struc.
    ASSIGN mr_handle_struc->* TO <row>.
    CLEAR ls_sel.
    ls_sel-col1 = `handle-struc`.
    MOVE-CORRESPONDING ls_sel TO <row>.

    CREATE DATA mr_elem TYPE string.
    ASSIGN mr_elem->* TO <elem>.
    <elem> = `elem`.

    GET REFERENCE OF ms_flat INTO mr_alias_struc.
    GET REFERENCE OF mt_std INTO mr_alias_tab.

    " one data object, three references - two here, one in the helper
    CREATE DATA mr_shared_a TYPE HANDLE lo_tab.
    ASSIGN mr_shared_a->* TO <tab>.
    CLEAR ls_sel.
    ls_sel-col1 = `shared`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    mr_shared_b = mr_shared_a.

    CREATE OBJECT mo_inner.
    mo_inner->mv_inner  = `inner`.
    CLEAR temp13.
    temp14-col1 = `own`.
    temp14-col2 = 5.
    INSERT temp14 INTO TABLE temp13.
    mo_inner->mt_own    = temp13.
    mo_inner->mr_shared = mr_shared_a.
    CREATE OBJECT mo_inner->mo_deeper.
    mo_inner->mo_deeper->mv_inner = `deeper`.

    CREATE OBJECT mo_inner_2.
    mo_inner_2->mv_inner  = `inner-2`.
    GET REFERENCE OF mt_std INTO mo_inner_2->mr_shared.

    CREATE OBJECT mo_dead.
    mo_dead->mv_text = `dead`.

    mt_comp = lt_comp.

    " a structure that exists at runtime only, with a table inside
    CLEAR temp15.
    temp15-name = `ID`.
    temp23 ?= cl_abap_datadescr=>describe_by_data( mv_string ).
    temp15-type = temp23.
    INSERT temp15 INTO TABLE lt_nested_comp.
    CLEAR temp16.
    temp16-name = `T_ITEMS`.
    temp24 ?= cl_abap_datadescr=>describe_by_data( mt_std ).
    temp16-type = temp24.
    INSERT temp16 INTO TABLE lt_nested_comp.
    " a variable as the handle: a method call in this position is a syntax
    " error on a system ("No method can be specified in the current
    " position") and a parser_error of abaplint; the transpiler runs it
    lo_nested = cl_abap_structdescr=>create( lt_nested_comp ).
    CREATE DATA mr_handle_nested TYPE HANDLE lo_nested.
    ASSIGN mr_handle_nested->* TO <row>.
    ASSIGN COMPONENT `T_ITEMS` OF STRUCTURE <row> TO <tab>.
    IF sy-subrc = 0.
      <tab> = mt_std.
    ENDIF.

    ms_with_oref-text  = `with-oref`.
    CREATE OBJECT ms_with_oref-o_obj.
    ms_with_oref-o_obj->mv_inner = `in-struc`.

    ms_with_dref-text = `with-dref`.
    CREATE DATA ms_with_dref-r_tab TYPE HANDLE lo_tab.
    ASSIGN ms_with_dref-r_tab->* TO <tab>.
    CLEAR ls_sel.
    ls_sel-col1 = `in-struc-tab`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.

    INSERT INITIAL LINE INTO TABLE mt_rows_ref ASSIGNING <row_ref>.
    <row_ref>-id = `r1`.
    CREATE DATA <row_ref>-r_elem.
    <row_ref>-r_elem->* = `cell-ref`.
    CREATE OBJECT <row_ref>-o_obj.
    <row_ref>-o_obj->mv_inner = `cell-obj`.

    mv_protected = `protected`.
    CREATE OBJECT mo_hidden.

    CREATE OBJECT temp17 TYPE ltcl_shp_inner.
    INSERT temp17 INTO TABLE mt_apps.
    temp19 = sy-tabix.
    READ TABLE mt_apps INDEX 1 ASSIGNING <temp18>.
    sy-tabix = temp19.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp18>->mv_inner = `in-table`.

    mv_markup = |<b>tag</b> & "quoted" 'single' \\ backslash{ /z2ui5/cl_ui5_util_context=>cv_char_util_newline }second line|.

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" Sample 338: a host holds its sub-app in a REF TO object and swaps it for an
" instance of ANOTHER class between two roundtrips - the rows of the old
" class stay in mt_attri with nothing to resolve to.
" ---------------------------------------------------------------------------

CLASS ltcl_shp_sub_a DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    DATA mt_table  TYPE REF TO data.
    DATA mo_layout TYPE REF TO ltcl_shp_inner.
    METHODS fill.
ENDCLASS.

CLASS ltcl_shp_sub_a IMPLEMENTATION.

  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.

  METHOD fill.
    FIELD-SYMBOLS <tab>  TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>  TYPE any.
    DATA lv_selkz TYPE c LENGTH 1.
    DATA ls_line  TYPE ltcl_shp_inner=>ty_s_row.
    " a runtime-built line type, like the samples: known components plus
    " a field no dictionary has
    DATA temp20 TYPE REF TO cl_abap_structdescr.
    DATA lo_line LIKE temp20.
    DATA lt_comp TYPE abap_component_tab.
    DATA temp21 TYPE abap_componentdescr.
    DATA temp25 TYPE REF TO cl_abap_datadescr.
    DATA lo_tab TYPE REF TO cl_abap_tabledescr.
    temp20 ?= cl_abap_typedescr=>describe_by_data( ls_line ).
    lo_line = temp20.
    lt_comp = lo_line->get_components( ).
    CLEAR temp21.
    temp21-name = `SELKZ`.
    temp25 ?= cl_abap_datadescr=>describe_by_data( lv_selkz ).
    temp21-type = temp25.
    INSERT temp21 INTO TABLE lt_comp.
    lo_tab = cl_abap_tabledescr=>create( p_line_type  = cl_abap_structdescr=>create( lt_comp )
                                               p_table_kind = cl_abap_tabledescr=>tablekind_std ).
    CREATE DATA mt_table TYPE HANDLE lo_tab.
    ASSIGN mt_table->* TO <tab>.
    ls_line-col1 = `a`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_line TO <row>.
    mo_layout->mr_shared = mt_table.
  ENDMETHOD.

ENDCLASS.


CLASS ltcl_shp_sub_b DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    DATA mt_data TYPE REF TO data.
    DATA mo_lay  TYPE REF TO ltcl_shp_inner.
    METHODS fill.
ENDCLASS.

CLASS ltcl_shp_sub_b IMPLEMENTATION.

  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.

  METHOD fill.
    FIELD-SYMBOLS <tab>  TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>  TYPE any.
    DATA lv_selkz TYPE c LENGTH 1.
    DATA ls_line  TYPE ltcl_shp_inner=>ty_s_row.
    " a runtime-built line type, like the samples: known components plus
    " a field no dictionary has
    DATA temp22 TYPE REF TO cl_abap_structdescr.
    DATA lo_line LIKE temp22.
    DATA lt_comp TYPE abap_component_tab.
    DATA temp23 TYPE abap_componentdescr.
    DATA temp26 TYPE REF TO cl_abap_datadescr.
    DATA lo_tab TYPE REF TO cl_abap_tabledescr.
    temp22 ?= cl_abap_typedescr=>describe_by_data( ls_line ).
    lo_line = temp22.
    lt_comp = lo_line->get_components( ).
    CLEAR temp23.
    temp23-name = `SELKZ`.
    temp26 ?= cl_abap_datadescr=>describe_by_data( lv_selkz ).
    temp23-type = temp26.
    INSERT temp23 INTO TABLE lt_comp.
    lo_tab = cl_abap_tabledescr=>create( p_line_type  = cl_abap_structdescr=>create( lt_comp )
                                               p_table_kind = cl_abap_tabledescr=>tablekind_std ).
    CREATE DATA mt_data TYPE HANDLE lo_tab.
    ASSIGN mt_data->* TO <tab>.
    ls_line-col1 = `b`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_line TO <row>.
    mo_lay->mr_shared = mt_data.
  ENDMETHOD.

ENDCLASS.


CLASS ltcl_app_host DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    DATA mv_selectedkey TYPE string.
    DATA mo_app         TYPE REF TO object.
ENDCLASS.

CLASS ltcl_app_host IMPLEMENTATION.
  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.
ENDCLASS.


" ---------------------------------------------------------------------------
" Sample 339 with the sort order turned around: the canonical row of a shared
" table is whichever of its rows sorts LAST in mt_attri. In 339 that is an
" outer attribute (MT_TABLE_TMP->*); here the helper's reference sorts last
" (MZ_INNER->MR_SHARED->*), so the payload lives on the NESTED object and
" the outer references are re-pointed from there.
" ---------------------------------------------------------------------------

CLASS ltcl_app_shared_last DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    DATA mr_table     TYPE REF TO data.
    DATA mr_table_tmp TYPE REF TO data.
    DATA mz_inner     TYPE REF TO ltcl_shp_inner.
ENDCLASS.

CLASS ltcl_app_shared_last IMPLEMENTATION.
  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.
ENDCLASS.


" ---------------------------------------------------------------------------
" Three of the small test samples as unit tests: 343 (binding a REF TO data
" itself is refused), 138 (a leaf six levels down a structure whose
" components all carry the same name) and 118 (date and time fields the
" model has to ship as they are, initial or not)
" ---------------------------------------------------------------------------

CLASS ltcl_app_samples DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_row,
        id    TYPE i,
        descr TYPE string,
        adate TYPE d,
        atime TYPE t,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.

    DATA mt_rows TYPE ty_t_row.
    " a reference INTO the nested structure below - what a leaf reached
    " through it has to bind as
    DATA mr_alias TYPE REF TO data.

    DATA:
      BEGIN OF ms_data,
        BEGIN OF ms_data2,
          val TYPE string,
          BEGIN OF ms_data2,
            val TYPE string,
            BEGIN OF ms_data2,
              val TYPE string,
              BEGIN OF ms_data2,
                val TYPE string,
                BEGIN OF ms_data2,
                  val TYPE string,
                  BEGIN OF ms_data2,
                    val TYPE string,
                  END OF ms_data2,
                END OF ms_data2,
              END OF ms_data2,
            END OF ms_data2,
          END OF ms_data2,
        END OF ms_data2,
        val2 TYPE string,
      END OF ms_data.
ENDCLASS.

CLASS ltcl_app_samples IMPLEMENTATION.
  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.
ENDCLASS.


" a serializable filter - what an app's own filter class has to be to
" survive the draft (z2ui5_cl_ui5_srv_bind refuses one that is not)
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


CLASS ltcl_00_base DEFINITION DEFERRED.
CLASS ltcl_01_dissolve DEFINITION DEFERRED.
CLASS ltcl_02_search DEFINITION DEFERRED.
CLASS ltcl_03_model_out DEFINITION DEFERRED.
CLASS ltcl_04_model_in DEFINITION DEFERRED.
CLASS ltcl_05_draft DEFINITION DEFERRED.
CLASS ltcl_07_intf_attr DEFINITION DEFERRED.
CLASS /z2ui5/cl_ui5_srv_model DEFINITION LOCAL FRIENDS ltcl_00_base ltcl_01_dissolve ltcl_02_search
                                                     ltcl_03_model_out ltcl_04_model_in ltcl_05_draft
                                                     ltcl_07_intf_attr.


CLASS ltcl_00_base DEFINITION ABSTRACT
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PROTECTED SECTION.
    DATA mo_app   TYPE REF TO ltcl_app_shapes.
    DATA mo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA mr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    " the names every bound row must keep across the lifecycle
    DATA mt_bound TYPE string_table.

    " a fresh model over the same fixture and attribute table
    METHODS model_renew.

    " bind one value the way _bind( ) does - through the search - and record
    " the row it landed on
    METHODS bind
      IMPORTING
        ir_val        TYPE REF TO data
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    " bind one value of every bindable form
    METHODS bind_all.

    " the draft roundtrip as the container runs it: srtti save, asXML of the
    " app AND of the attribute table, parse into fresh instances, load.
    " io_replace_app, when given, is put in as the app BEFORE the load - the
    " state of a restore against a live instance that changed meanwhile
    METHODS roundtrip
      IMPORTING
        io_replace_app TYPE REF TO ltcl_app_shapes OPTIONAL.

    " one row of mt_attri, by value - and by reference for a write
    METHODS row
      IMPORTING
        iv_name       TYPE string
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    METHODS row_ref
      IMPORTING
        iv_name       TYPE string
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    METHODS row_exists
      IMPORTING
        iv_name       TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.

    " the invariants - I1 types known, I3 reachable, I4 identity, I5 search,
    " I2/I6 model unchanged, I8 payload cleared (numbering of the test plan)
    METHODS inv_types_known.
    METHODS inv_rows_reachable.
    METHODS inv_identity_shared.
    METHODS inv_search_finds_bound.
    METHODS inv_json_unchanged
      IMPORTING
        iv_before TYPE string.
    METHODS inv_srtti_cleared.
    METHODS inv_all
      IMPORTING
        iv_before TYPE string.

  PRIVATE SECTION.
    " private, as ABAP Unit wants it - and inherited by every section
    METHODS setup.
ENDCLASS.


CLASS ltcl_00_base IMPLEMENTATION.

  METHOD setup.

    CREATE OBJECT mo_app.
    mo_app->fill( ).
    CREATE DATA mr_attri.
    model_renew( ).

  ENDMETHOD.

  METHOD model_renew.

    CREATE OBJECT mo_model EXPORTING attri = mr_attri app = mo_app.

  ENDMETHOD.

  METHOD bind.
    DATA lv_path LIKE result->name.
    DATA temp24 LIKE sy-subrc.

    result = mo_model->main_attri_search( ir_val ).
    result->bind = abap_true.
    " a path the ajson writer accepts: no `-` and no `->` inside a segment
    lv_path = result->name.
    lv_path = replace( val  = lv_path
                       sub  = `->*`
                       with = `_D`
                       occ  = 0 ).
    lv_path = replace( val  = lv_path
                       sub  = `->`
                       with = `_`
                       occ  = 0 ).
    lv_path = replace( val  = lv_path
                       sub  = `-`
                       with = `_`
                       occ  = 0 ).
    result->name_client = |/{ lv_path }|.
    READ TABLE mt_bound WITH KEY table_line = result->name TRANSPORTING NO FIELDS.
    temp24 = sy-subrc.
    IF NOT temp24 = 0.
      INSERT result->name INTO TABLE mt_bound.
    ENDIF.

  ENDMETHOD.

  METHOD bind_all.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA temp25 LIKE REF TO mo_app->mv_string.
    DATA temp26 LIKE REF TO mo_app->mv_int.
    DATA temp27 LIKE REF TO mo_app->mv_packed.
    DATA temp28 LIKE REF TO mo_app->mv_date.
    DATA temp29 LIKE REF TO mo_app->mv_time.
    DATA temp30 LIKE REF TO mo_app->mv_bool.
    DATA temp31 LIKE REF TO mo_app->mv_markup.
    DATA temp32 LIKE REF TO mo_app->ms_flat.
    DATA temp33 LIKE REF TO mo_app->ms_deep-l1-l2-l3-v4.
    DATA temp34 LIKE REF TO mo_app->mt_std.
    DATA temp35 LIKE REF TO mo_app->mt_sorted.
    DATA temp36 LIKE REF TO mo_app->mt_strings.
    DATA temp37 LIKE REF TO mo_app->mt_nested.
    DATA temp38 LIKE REF TO mo_app->mr_typed_struc->col1.
    DATA temp39 LIKE REF TO mo_app->mo_inner->mv_inner.
    DATA temp40 LIKE REF TO mo_app->mo_inner->mt_own.
    DATA temp41 LIKE REF TO mo_app->mo_inner->mo_deeper->mv_inner.
    DATA temp42 LIKE REF TO mo_app->mo_inner_2->mv_inner.
    DATA temp43 LIKE REF TO mo_app->ms_with_oref-o_obj->mv_inner.
    DATA temp44 TYPE REF TO data.

    CLEAR mt_bound.

    " S01
    GET REFERENCE OF mo_app->mv_string INTO temp25.
bind( temp25 ).
    GET REFERENCE OF mo_app->mv_int INTO temp26.
bind( temp26 ).
    GET REFERENCE OF mo_app->mv_packed INTO temp27.
bind( temp27 ).
    GET REFERENCE OF mo_app->mv_date INTO temp28.
bind( temp28 ).
    GET REFERENCE OF mo_app->mv_time INTO temp29.
bind( temp29 ).
    GET REFERENCE OF mo_app->mv_bool INTO temp30.
bind( temp30 ).
    GET REFERENCE OF mo_app->mv_markup INTO temp31.
bind( temp31 ).
    " S02/S03 - the structure and a leaf four levels down
    GET REFERENCE OF mo_app->ms_flat INTO temp32.
bind( temp32 ).
    GET REFERENCE OF mo_app->ms_deep-l1-l2-l3-v4 INTO temp33.
bind( temp33 ).
    " S04-S07
    GET REFERENCE OF mo_app->mt_std INTO temp34.
bind( temp34 ).
    GET REFERENCE OF mo_app->mt_sorted INTO temp35.
bind( temp35 ).
    GET REFERENCE OF mo_app->mt_strings INTO temp36.
bind( temp36 ).
    GET REFERENCE OF mo_app->mt_nested INTO temp37.
bind( temp37 ).
    " S08 - the dereferenced data, exactly what _bind( <fs> ) hands over
    bind( mo_app->mr_typed_tab ).
    GET REFERENCE OF mo_app->mr_typed_struc->col1 INTO temp38.
bind( temp38 ).
    bind( mo_app->mr_typed_elem ).
    " S09/S10
    bind( mo_app->mr_handle_tab ).
    bind( mo_model->attri_get_val_ref( `MR_HANDLE_STRUC->COL1` ) ).
    bind( mo_app->mr_elem ).
    " S12 - the shared table through the helper's reference
    bind( mo_app->mo_inner->mr_shared ).
    " S14 - data inside the helper and its chain
    GET REFERENCE OF mo_app->mo_inner->mv_inner INTO temp39.
bind( temp39 ).
    GET REFERENCE OF mo_app->mo_inner->mt_own INTO temp40.
bind( temp40 ).
    GET REFERENCE OF mo_app->mo_inner->mo_deeper->mv_inner INTO temp41.
bind( temp41 ).
    " S26 - the table inside the anonymous structure
    bind( mo_model->attri_get_val_ref( `MR_HANDLE_NESTED->T_ITEMS` ) ).
    " S27 - the typed table, reached through the second helper's reference
    GET REFERENCE OF mo_app->mo_inner_2->mv_inner INTO temp42.
bind( temp42 ).
    " S19/S20 - through the component
    GET REFERENCE OF mo_app->ms_with_oref-o_obj->mv_inner INTO temp43.
bind( temp43 ).
    ASSIGN mo_app->ms_with_dref-r_tab->* TO <tab>.
    GET REFERENCE OF <tab> INTO temp44.
bind( temp44 ).

  ENDMETHOD.

  METHOD roundtrip.

    DATA temp45 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp46 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    CREATE OBJECT temp45 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp45->main_attri_db_save_srtti( ).

    " the container serializes itself with the app AND mt_attri inside -
    " o_typedescr is a REF TO cl_abap_typedescr and does not survive this,
    " which is the state every restore starts from
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( mo_app ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( mr_attri->* ).

    CLEAR mo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = mo_app ).
    CREATE DATA mr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = mr_attri->* ).
    IF io_replace_app IS BOUND.
      mo_app = io_replace_app.
    ENDIF.

    model_renew( ).
    CREATE OBJECT temp46 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp46->main_attri_db_load( ).

  ENDMETHOD.

  METHOD row.

    " no chained dereference of a functional method call - 7.50 rejects
    " `row_ref( ... )->*`, the reference needs its own variable first
    DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    lr_row = row_ref( iv_name ).
    result = lr_row->*.

  ENDMETHOD.

  METHOD row_ref.

    FIELD-SYMBOLS <attri> TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    READ TABLE mr_attri->* WITH KEY name = iv_name ASSIGNING <attri>.
    IF <attri> IS NOT ASSIGNED.
      cl_abap_unit_assert=>fail( |no row { iv_name }| ).
      RETURN.
    ENDIF.
    GET REFERENCE OF <attri> INTO result.

  ENDMETHOD.

  METHOD row_exists.

    DATA temp47 LIKE sy-subrc.
    DATA temp2 TYPE xsdboolean.
    READ TABLE mr_attri->* WITH KEY name = iv_name TRANSPORTING NO FIELDS.
    temp47 = sy-subrc.
    temp2 = boolc( temp47 = 0 ).
    result = temp2.

  ENDMETHOD.

  METHOD inv_types_known.

    " I1 - every row knows its type across the draft: the absolute name
    " travels as a string on the row (the search prefilters by it), while
    " the descriptor object is rebuilt only where the restore parses a
    " payload. A row without a name is a legacy draft (no TYPE_NAME
    " component) - not a state a roundtrip may produce
    DATA temp48 LIKE LINE OF mr_attri->*.
    DATA lr_attri LIKE REF TO temp48.
    DATA lv_name LIKE LINE OF mt_bound.
      DATA ls_row TYPE /z2ui5/if_ui5_types=>ty_s_attri.
      DATA ls_parent TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    LOOP AT mr_attri->* REFERENCE INTO lr_attri.
      cl_abap_unit_assert=>assert_not_initial( act = lr_attri->type_name
                                               msg = |I1: no type name on { lr_attri->name }| ).
      cl_abap_unit_assert=>assert_not_initial( act = lr_attri->type_kind
                                               msg = |I1: no type kind on { lr_attri->name }| ).
    ENDLOOP.
    " ...and the payload rows carry their descriptor again
    LOOP AT mt_bound INTO lv_name.
      ls_row = row( lv_name ).
      IF ls_row-name_parent IS INITIAL OR ls_row-name_ref IS NOT INITIAL.
        CONTINUE.
      ENDIF.
      ls_parent = row( ls_row-name_parent ).
      IF ls_parent-type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
        CONTINUE.
      ENDIF.
      cl_abap_unit_assert=>assert_bound( act = ls_parent-o_typedescr
                                         msg = |I1: no descriptor on the restored { ls_parent-name }| ).
    ENDLOOP.

  ENDMETHOD.

  METHOD inv_rows_reachable.

    " I3 - every row names data that exists on the instance
    DATA temp49 LIKE LINE OF mr_attri->*.
    DATA lr_attri LIKE REF TO temp49.
          DATA lr_ref TYPE REF TO data.
    LOOP AT mr_attri->* REFERENCE INTO lr_attri.
      IF lr_attri->name CP `MO_DEAD->*`.
        CONTINUE.
      ENDIF.
      TRY.
          lr_ref = mo_model->attri_get_val_ref( lr_attri->name ).
          cl_abap_unit_assert=>assert_bound( act = lr_ref
                                             msg = |I3: { lr_attri->name } not reachable| ).
        CATCH cx_root.
          cl_abap_unit_assert=>fail( |I3: { lr_attri->name } not reachable| ).
      ENDTRY.
    ENDLOOP.

  ENDMETHOD.

  METHOD inv_identity_shared.
    DATA temp3 TYPE xsdboolean.
    DATA temp4 TYPE xsdboolean.
    DATA temp5 TYPE xsdboolean.
    DATA lr_flat LIKE REF TO mo_app->ms_flat.
    DATA lr_std LIKE REF TO mo_app->mt_std.
    DATA temp6 TYPE xsdboolean.
    DATA temp7 TYPE xsdboolean.
    DATA temp8 TYPE xsdboolean.

    " I4 - references that shared a data object share ONE again (identity,
    " not content: the sample toasts compare content and would miss a copy)
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_shared_a
                                       msg = `I4: mr_shared_a lost` ).
    temp3 = boolc( mo_app->mr_shared_a = mo_app->mr_shared_b ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp3
                                      msg = `I4: mr_shared_a and mr_shared_b are two objects now` ).
    temp4 = boolc( mo_app->mr_shared_a = mo_app->mo_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp4
                                      msg = `I4: the helper's mr_shared is a copy` ).
    " ...two helpers stay two objects (334)...
    temp5 = boolc( mo_app->mo_inner <> mo_app->mo_inner_2 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp5
                                      msg = `I4: the two helpers collapsed into one object` ).
    " ...and the aliases point INTO their owner again, the one inside the
    " second helper included (347)
    GET REFERENCE OF mo_app->ms_flat INTO lr_flat.
    GET REFERENCE OF mo_app->mt_std INTO lr_std.
    temp6 = boolc( mo_app->mr_alias_struc = lr_flat ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp6
                                      msg = `I4: mr_alias_struc detached from ms_flat` ).
    temp7 = boolc( mo_app->mr_alias_tab = lr_std ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp7
                                      msg = `I4: mr_alias_tab detached from mt_std` ).
    temp8 = boolc( mo_app->mo_inner_2->mr_shared = lr_std ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp8
                                      msg = `I4: the helper's alias of mt_std is a copy` ).

  ENDMETHOD.

  METHOD inv_search_finds_bound.

    " I5 - the binding search answers with the same row for every bound
    " attribute, on the instance as it is NOW
    DATA lv_name LIKE LINE OF mt_bound.
      DATA lr_ref TYPE REF TO data.
      DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    LOOP AT mt_bound INTO lv_name.
      lr_ref = mo_model->attri_get_val_ref( lv_name ).
      lr_attri = mo_model->main_attri_search( lr_ref ).
      cl_abap_unit_assert=>assert_equals( act = lr_attri->name
                                          exp = lv_name
                                          msg = |I5: { lv_name } found as { lr_attri->name }| ).
    ENDLOOP.

  ENDMETHOD.

  METHOD inv_json_unchanged.

    " I2/I6 - the model the next render ships is the model before the save
    DATA lv_after TYPE string.
    DATA temp27 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lv_name LIKE LINE OF mt_bound.
      DATA lv_key TYPE string.
      DATA temp9 TYPE xsdboolean.
    CREATE OBJECT temp27 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_after = temp27->main_json_stringify( ).
    cl_abap_unit_assert=>assert_equals( act = lv_after
                                        exp = iv_before
                                        msg = `I2: the model changed across the draft` ).
    LOOP AT mt_bound INTO lv_name.
      lv_key = substring( val = row( lv_name )-name_client
                                off = 1 ).
      temp9 = boolc( lv_after CS |"{ lv_key }"| ).
      cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp9
                                        msg = |I6: { lv_name } missing from the model| ).
    ENDLOOP.

  ENDMETHOD.

  METHOD inv_srtti_cleared.

    " I8 - a successful restore leaves no payload behind
    DATA temp50 LIKE LINE OF mr_attri->*.
    DATA lr_attri LIKE REF TO temp50.
    LOOP AT mr_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE srtti_data IS NOT INITIAL.
      cl_abap_unit_assert=>fail( |I8: { lr_attri->name } still carries srtti_data| ).
    ENDLOOP.

  ENDMETHOD.

  METHOD inv_all.

    inv_types_known( ).
    inv_rows_reachable( ).
    inv_identity_shared( ).
    inv_search_finds_bound( ).
    inv_json_unchanged( iv_before ).
    inv_srtti_cleared( ).

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" 01 DISSOLVE - the attributes of the app become the rows of mt_attri
" ---------------------------------------------------------------------------
CLASS ltcl_01_dissolve DEFINITION INHERITING FROM ltcl_00_base FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    " every form gets its rows, protected attributes get none
    METHODS rows_per_form            FOR TESTING RAISING cx_static_check.
    " a row knows what it is
    METHODS row_kinds                FOR TESTING RAISING cx_static_check.
    " a reference INTO another attribute knows its owner (name_ref), and so
    " do the children it fans out into
    METHODS aliases_know_owner       FOR TESTING RAISING cx_static_check.
    " of several references to one data object exactly one row is canonical
    METHODS shared_one_canonical     FOR TESTING RAISING cx_static_check.
    " a structure is followed to its last level, however deep
    METHODS deep_struct_every_level  FOR TESTING RAISING cx_static_check.
    " an object graph that points back at itself ends at the hop limit
    METHODS cycle_self_ends          FOR TESTING RAISING cx_static_check.
    METHODS cycle_two_objects_ends   FOR TESTING RAISING cx_static_check.
    " a table of objects is a leaf - its rows are not attributes
    METHODS table_of_objects_is_leaf FOR TESTING RAISING cx_static_check.
    " an interface-typed reference is followed like a class-typed one
    METHODS interface_ref_followed   FOR TESTING RAISING cx_static_check.
    " a refresh rebuilds the rows and keeps what a bind wrote on them
    METHODS refresh_keeps_bindings   FOR TESTING RAISING cx_static_check.
    " a refresh finds an object that was initial at the first dissolve
    METHODS refresh_finds_late_obj   FOR TESTING RAISING cx_static_check.
    " a refresh drops the rows of an object that is gone
    METHODS refresh_drops_orphans    FOR TESTING RAISING cx_static_check.
    " dissolving twice changes nothing
    METHODS dissolve_idempotent      FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_01_dissolve IMPLEMENTATION.

  METHOD rows_per_form.
    DATA temp51 TYPE string_table.
    DATA lt_expected LIKE temp51.
    DATA lv_name LIKE LINE OF lt_expected.
    DATA temp10 TYPE xsdboolean.
    DATA temp1 LIKE sy-subrc.

    mo_model->main_attri_refresh( ).

    CLEAR temp51.
    INSERT `MV_STRING` INTO TABLE temp51.
    INSERT `MV_PACKED` INTO TABLE temp51.
    INSERT `MV_XSTR` INTO TABLE temp51.
    INSERT `MV_MARKUP` INTO TABLE temp51.
    INSERT `MS_FLAT` INTO TABLE temp51.
    INSERT `MS_FLAT-COL1` INTO TABLE temp51.
    INSERT `MS_DEEP` INTO TABLE temp51.
    INSERT `MS_DEEP-L1` INTO TABLE temp51.
    INSERT `MS_DEEP-L1-L2` INTO TABLE temp51.
    INSERT `MS_DEEP-L1-L2-L3` INTO TABLE temp51.
    INSERT `MS_DEEP-L1-L2-L3-V4` INTO TABLE temp51.
    INSERT `MT_STD` INTO TABLE temp51.
    INSERT `MT_SORTED` INTO TABLE temp51.
    INSERT `MT_STRINGS` INTO TABLE temp51.
    INSERT `MT_NESTED` INTO TABLE temp51.
    INSERT `MR_TYPED_TAB` INTO TABLE temp51.
    INSERT `MR_TYPED_TAB->*` INTO TABLE temp51.
    INSERT `MR_TYPED_STRUC` INTO TABLE temp51.
    INSERT `MR_TYPED_STRUC->COL1` INTO TABLE temp51.
    INSERT `MR_TYPED_ELEM` INTO TABLE temp51.
    INSERT `MR_TYPED_ELEM->*` INTO TABLE temp51.
    INSERT `MR_HANDLE_TAB` INTO TABLE temp51.
    INSERT `MR_HANDLE_TAB->*` INTO TABLE temp51.
    INSERT `MR_HANDLE_STRUC` INTO TABLE temp51.
    INSERT `MR_HANDLE_STRUC->SELKZ` INTO TABLE temp51.
    INSERT `MR_ELEM` INTO TABLE temp51.
    INSERT `MR_ELEM->*` INTO TABLE temp51.
    INSERT `MR_ALIAS_STRUC` INTO TABLE temp51.
    INSERT `MR_ALIAS_STRUC->COL1` INTO TABLE temp51.
    INSERT `MR_ALIAS_TAB` INTO TABLE temp51.
    INSERT `MR_ALIAS_TAB->*` INTO TABLE temp51.
    INSERT `MR_SHARED_A` INTO TABLE temp51.
    INSERT `MR_SHARED_A->*` INTO TABLE temp51.
    INSERT `MR_SHARED_B->*` INTO TABLE temp51.
    INSERT `MR_REF_REF` INTO TABLE temp51.
    INSERT `MO_INNER` INTO TABLE temp51.
    INSERT `MO_INNER->MV_INNER` INTO TABLE temp51.
    INSERT `MO_INNER->MT_OWN` INTO TABLE temp51.
    INSERT `MO_INNER->MR_SHARED` INTO TABLE temp51.
    INSERT `MO_INNER->MR_SHARED->*` INTO TABLE temp51.
    INSERT `MO_INNER->MO_DEEPER` INTO TABLE temp51.
    INSERT `MO_INNER->MO_DEEPER->MV_INNER` INTO TABLE temp51.
    INSERT `MO_DEAD` INTO TABLE temp51.
    INSERT `MO_DEAD->MV_TEXT` INTO TABLE temp51.
    INSERT `MS_WITH_OREF-O_OBJ` INTO TABLE temp51.
    INSERT `MS_WITH_OREF-O_OBJ->MV_INNER` INTO TABLE temp51.
    INSERT `MS_WITH_DREF-R_TAB` INTO TABLE temp51.
    INSERT `MS_WITH_DREF-R_TAB->*` INTO TABLE temp51.
    INSERT `MT_ROWS_REF` INTO TABLE temp51.
    INSERT `MT_COMP` INTO TABLE temp51.
    INSERT `MT_APPS` INTO TABLE temp51.
    INSERT `MI_APP` INTO TABLE temp51.
    INSERT `MR_HANDLE_NESTED` INTO TABLE temp51.
    INSERT `MR_HANDLE_NESTED->ID` INTO TABLE temp51.
    INSERT `MR_HANDLE_NESTED->T_ITEMS` INTO TABLE temp51.
    INSERT `MO_INNER_2` INTO TABLE temp51.
    INSERT `MO_INNER_2->MR_SHARED` INTO TABLE temp51.
    lt_expected = temp51.

    LOOP AT lt_expected INTO lv_name.
      cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( lv_name )
                                        msg = |no row for { lv_name }| ).
    ENDLOOP.

    " protected attributes are not dissolved - nothing can bind them
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = row_exists( `MV_PROTECTED` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = row_exists( `MO_HIDDEN` ) ).

    " every row is done - nothing pending after a full refresh
    READ TABLE mr_attri->* WITH KEY check_dissolved = abap_false TRANSPORTING NO FIELDS.
    temp1 = sy-subrc.
    temp10 = boolc( temp1 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp10 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD row_kinds.

    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = cl_abap_datadescr=>typekind_string
                                        act = row( `MV_STRING` )-type_kind ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>kind_elem
                                        act = row( `MV_INT` )-kind ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_datadescr=>typekind_table
                                        act = row( `MT_STD` )-type_kind ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_datadescr=>typekind_oref
                                        act = row( `MO_INNER` )-type_kind ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_datadescr=>typekind_dref
                                        act = row( `MR_HANDLE_TAB` )-type_kind ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_datadescr=>typekind_table
                                        act = row( `MR_HANDLE_TAB->*` )-type_kind ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_HANDLE_TAB`
                                        act = row( `MR_HANDLE_TAB->*` )-name_parent ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER`
                                        act = row( `MO_INNER->MV_INNER` )-name_parent ).

  ENDMETHOD.

  METHOD aliases_know_owner.

    mo_model->main_attri_refresh( ).

    " the reference to a structure attribute, and its children
    cl_abap_unit_assert=>assert_equals( exp = `MS_FLAT`
                                        act = row( `MR_ALIAS_STRUC` )-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_FLAT-COL1`
                                        act = row( `MR_ALIAS_STRUC->COL1` )-name_ref ).
    " the reference to a table attribute
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MR_ALIAS_TAB->*` )-name_ref ).
    " the same from inside a helper object (347)
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MO_INNER_2->MR_SHARED->*` )-name_ref ).
    " a reference to its OWN data object owns it
    cl_abap_unit_assert=>assert_initial( row( `MR_HANDLE_TAB->*` )-name_ref ).

  ENDMETHOD.

  METHOD shared_one_canonical.
    DATA lv_canonical TYPE i.

    mo_model->main_attri_refresh( ).

    lv_canonical = 0.
    LOOP AT mr_attri->* TRANSPORTING NO FIELDS "#EC CI_SORTSEQ
         WHERE ( name = `MR_SHARED_A->*` OR name = `MR_SHARED_B->*` OR name = `MO_INNER->MR_SHARED->*` )
           AND name_ref IS INITIAL.
      lv_canonical = lv_canonical + 1.
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lv_canonical
                                        msg = `the shared table needs exactly one canonical row` ).
    " and it is the one that sorts last - the contract the draft relies on
    " (the payload is stored on the canonical row's parent)
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_B->*` )-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_B->*`
                                        act = row( `MR_SHARED_A->*` )-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_B->*`
                                        act = row( `MO_INNER->MR_SHARED->*` )-name_ref ).

  ENDMETHOD.

  METHOD deep_struct_every_level.

    " sample 138: a leaf seven components down, every level of the same name
    DATA lo_app TYPE REF TO ltcl_app_samples.
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp53 LIKE REF TO lt_attri.
DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp11 TYPE xsdboolean.
    DATA temp2 LIKE sy-subrc.
    DATA temp12 TYPE xsdboolean.
    DATA temp3 LIKE sy-subrc.
    CREATE OBJECT lo_app TYPE ltcl_app_samples.
    GET REFERENCE OF lt_attri INTO temp53.
CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = temp53 app = lo_app.
    lo_model->main_attri_refresh( ).

    READ TABLE lt_attri WITH KEY name = `MS_DATA-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-VAL` TRANSPORTING NO FIELDS.
    temp2 = sy-subrc.
    temp11 = boolc( temp2 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp11 ).
    READ TABLE lt_attri WITH KEY check_dissolved = abap_false TRANSPORTING NO FIELDS.
    temp3 = sy-subrc.
    temp12 = boolc( temp3 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp12 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD cycle_self_ends.
    DATA lv_deepest TYPE i.
    DATA temp54 LIKE LINE OF mr_attri->*.
    DATA lr_attri LIKE REF TO temp54.
      DATA lv_hops TYPE i.
    DATA temp13 TYPE xsdboolean.
    DATA temp14 TYPE xsdboolean.
    DATA temp4 LIKE sy-subrc.

    mo_app->mo_inner->mo_deeper = mo_app->mo_inner.
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MO_INNER->MO_DEEPER->MO_DEEPER->MV_INNER` ) ).
    lv_deepest = 0.
    LOOP AT mr_attri->* REFERENCE INTO lr_attri.
      lv_hops = count( val = lr_attri->name
                             sub = `->` ).
      IF lv_hops > lv_deepest.
        lv_deepest = lv_hops.
      ENDIF.
    ENDLOOP.
    temp13 = boolc( lv_deepest <= 5 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp13
                                      msg = |the cycle ran { lv_deepest } hops deep| ).
    READ TABLE mr_attri->* WITH KEY check_dissolved = abap_false TRANSPORTING NO FIELDS.
    temp4 = sy-subrc.
    temp14 = boolc( temp4 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp14 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD cycle_two_objects_ends.
    DATA lv_deepest TYPE i.
    DATA temp55 LIKE LINE OF mr_attri->*.
    DATA lr_attri LIKE REF TO temp55.
      DATA lv_hops TYPE i.
    DATA temp15 TYPE xsdboolean.
    DATA temp16 TYPE xsdboolean.
    DATA temp5 LIKE sy-subrc.

    " A holds B, B holds A - the hop count is the only thing that ends it
    mo_app->mo_inner->mo_deeper   = mo_app->mo_inner_2.
    mo_app->mo_inner_2->mo_deeper = mo_app->mo_inner.
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MO_INNER->MO_DEEPER->MO_DEEPER->MV_INNER` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MO_INNER_2->MO_DEEPER->MO_DEEPER->MV_INNER` ) ).
    lv_deepest = 0.
    LOOP AT mr_attri->* REFERENCE INTO lr_attri.
      lv_hops = count( val = lr_attri->name
                             sub = `->` ).
      IF lv_hops > lv_deepest.
        lv_deepest = lv_hops.
      ENDIF.
    ENDLOOP.
    temp15 = boolc( lv_deepest <= 5 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp15 ).
    READ TABLE mr_attri->* WITH KEY check_dissolved = abap_false TRANSPORTING NO FIELDS.
    temp5 = sy-subrc.
    temp16 = boolc( temp5 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp16 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD table_of_objects_is_leaf.

    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MT_APPS` ) ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_datadescr=>typekind_table
                                        act = row( `MT_APPS` )-type_kind ).
    LOOP AT mr_attri->* TRANSPORTING NO FIELDS "#EC CI_SORTSEQ
         WHERE name CP `MT_APPS-*` OR name CP `MT_APPS->*`.
      cl_abap_unit_assert=>fail( `the rows of a table of objects are not attributes` ).
    ENDLOOP.

  ENDMETHOD.

  METHOD interface_ref_followed.

    " S28 - a REF TO z2ui5_if_app holding another instance of the app class
    DATA lo_other TYPE REF TO ltcl_app_shapes.
    DATA temp56 LIKE REF TO lo_other->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    CREATE OBJECT lo_other TYPE ltcl_app_shapes.
    lo_other->mv_string = `other`.
    mo_app->mi_app = lo_other.
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MI_APP->MV_STRING` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MI_APP->MT_STD` ) ).
    GET REFERENCE OF lo_other->mv_string INTO temp56.
lr_attri = mo_model->main_attri_search( temp56 ).
    cl_abap_unit_assert=>assert_equals( exp = `MI_APP->MV_STRING`
                                        act = lr_attri->name ).

  ENDMETHOD.

  METHOD refresh_keeps_bindings.

    DATA temp57 LIKE REF TO mo_app->ms_flat.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp58 LIKE REF TO mo_app->mv_string.
DATA lr_json TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_after TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    GET REFERENCE OF mo_app->ms_flat INTO temp57.
lr_attri = bind( temp57 ).
    CREATE OBJECT lr_attri->custom_filter TYPE ltcl_shp_filter.
    lr_attri->check_json    = abap_false.
    GET REFERENCE OF mo_app->mv_string INTO temp58.
lr_json = bind( temp58 ).
    lr_json->check_json = abap_true.

    mo_model->main_attri_refresh( ).

    lr_after = row_ref( `MS_FLAT` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_after->bind ).
    cl_abap_unit_assert=>assert_equals( exp = `/MS_FLAT`
                                        act = lr_after->name_client ).
    cl_abap_unit_assert=>assert_bound( lr_after->custom_filter ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MV_STRING` )-check_json ).

  ENDMETHOD.

  METHOD refresh_finds_late_obj.
    DATA temp59 LIKE REF TO mo_app->mv_string.

    " the app creates its helper AFTER the first bind (sample 117: mo_app is
    " created in render_sub_app, the host's own view was bound before)
    CLEAR mo_app->mi_app.
    GET REFERENCE OF mo_app->mv_string INTO temp59.
bind( temp59 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = row_exists( `MI_APP->MV_STRING` ) ).

    CREATE OBJECT mo_app->mi_app TYPE ltcl_app_shapes.
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MI_APP->MV_STRING` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MV_STRING` )-bind ).

  ENDMETHOD.

  METHOD refresh_drops_orphans.

    mo_model->main_attri_refresh( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MO_DEAD->MV_TEXT` ) ).

    CLEAR mo_app->mo_dead.
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MO_DEAD` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = row_exists( `MO_DEAD->MV_TEXT` ) ).

  ENDMETHOD.

  METHOD dissolve_idempotent.
    DATA lv_rows TYPE i.

    mo_model->main_attri_refresh( ).
    lv_rows = lines( mr_attri->* ).
    mo_model->dissolve( ).
    mo_model->dissolve( ).
    cl_abap_unit_assert=>assert_equals( exp = lv_rows
                                        act = lines( mr_attri->* ) ).

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" 02 SEARCH - a value handed to _bind( ) is found as the row it belongs to
" ---------------------------------------------------------------------------
CLASS ltcl_02_search DEFINITION INHERITING FROM ltcl_00_base FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    " every bindable form is found as its own row
    METHODS every_form_found          FOR TESTING RAISING cx_static_check.
    " a value reached by name - the addresses the search compares against
    METHODS address_per_form          FOR TESTING RAISING cx_static_check.
    " an alias binds as its OWNER - the model writes the owner's path
    METHODS alias_binds_as_owner      FOR TESTING RAISING cx_static_check.
    " three references to one table bind to the one canonical row
    METHODS shared_binds_canonical    FOR TESTING RAISING cx_static_check.
    " a reference itself is refused (sample 343)
    METHODS reference_itself_refused  FOR TESTING RAISING cx_static_check.
    " a leaf deeper than one dissolve pass reaches (sample 138)
    METHODS deep_leaf_found           FOR TESTING RAISING cx_static_check.
    " a leaf two levels below a reference INTO a structure binds as the
    " owner's leaf - the rows under a struct alias know their owner at
    " every depth, not only at the first
    METHODS alias_grandchild_as_owner FOR TESTING RAISING cx_static_check.
    " a row without a descriptor is passed over, not dumped on
    METHODS unreachable_row_skipped   FOR TESTING RAISING cx_static_check.
    " a value that is not there yet: the search dissolves, then refreshes
    METHODS search_refreshes_late_obj FOR TESTING RAISING cx_static_check.
    " a value that belongs to no public attribute is a named error
    METHODS unknown_value_is_error    FOR TESTING RAISING cx_static_check.
    " a value re-created in main( ) - a new object under the same name - is
    " found as that name; the object it replaced belongs to nobody
    METHODS recreated_value_found     FOR TESTING RAISING cx_static_check.
    " an elementary row the scan resolved is in the index afterwards - the
    " next search compares references instead of re-resolving it
    METHODS elementary_rows_indexed   FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_02_search IMPLEMENTATION.

  METHOD elementary_rows_indexed.

    " dissolve indexes tables, references and structures; an elementary
    " row reaches the index through the scan of the binding search alone.
    " Every row the scan resolved on the way stays indexed, so a form of k
    " attributes bound in name order pays k dynamic ASSIGNs per roundtrip,
    " not k*k/2 - and the hit is still confirmed by a fresh ASSIGN
    DATA temp60 LIKE REF TO mo_app->mv_string.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    FIELD-SYMBOLS <idx> TYPE /z2ui5/cl_ui5_srv_model=>ty_s_ref_idx.
    DATA temp17 TYPE xsdboolean.
    DATA lr_val LIKE REF TO mo_app->mv_string.
    DATA temp18 TYPE xsdboolean.
    DATA temp61 LIKE REF TO mo_app->mv_string.
DATA lr_again TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp19 TYPE xsdboolean.
    GET REFERENCE OF mo_app->mv_string INTO temp60.
lr_row = bind( temp60 ).

    READ TABLE mo_model->mt_ref_idx WITH KEY name = `MV_STRING` ASSIGNING <idx>.
    temp17 = boolc( <idx> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp17
                                      msg = `the resolved row was not indexed` ).
    GET REFERENCE OF mo_app->mv_string INTO lr_val.
    temp18 = boolc( <idx>-ref = lr_val ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp18 ).

    " the second search lands on the same row
    GET REFERENCE OF mo_app->mv_string INTO temp61.
lr_again = mo_model->main_attri_search( temp61 ).
    temp19 = boolc( lr_again = lr_row ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp19 ).

  ENDMETHOD.

  METHOD every_form_found.
    DATA lv_name LIKE LINE OF mt_bound.

    bind_all( ).

    " every form landed on a row of its own, and each is found again
    cl_abap_unit_assert=>assert_equals( exp = 27
                                        act = lines( mt_bound ) ).
    LOOP AT mt_bound INTO lv_name.
      cl_abap_unit_assert=>assert_equals( exp = abap_true
                                          act = row( lv_name )-bind
                                          msg = |{ lv_name } is not bound| ).
    ENDLOOP.
    inv_search_finds_bound( ).

  ENDMETHOD.

  METHOD address_per_form.
    DATA temp62 LIKE REF TO mo_app->mv_string.
DATA temp20 TYPE xsdboolean.
    DATA temp21 TYPE xsdboolean.
    DATA temp63 LIKE REF TO mo_app->mo_inner->mv_inner.
DATA temp22 TYPE xsdboolean.
    DATA temp23 TYPE xsdboolean.
    DATA temp64 LIKE REF TO mo_app->ms_deep-l1-l2-l3-v4.
DATA temp24 TYPE xsdboolean.
    DATA temp65 LIKE REF TO mo_app->mr_typed_struc->col1.
DATA temp25 TYPE xsdboolean.

    mo_model->main_attri_refresh( ).

    GET REFERENCE OF mo_app->mv_string INTO temp62.
temp20 = boolc( mo_model->attri_get_val_ref( `MV_STRING` ) = temp62 ).
cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp20 ).
    temp21 = boolc( mo_model->attri_get_val_ref( `MR_ELEM->*` ) = mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp21 ).
    GET REFERENCE OF mo_app->mo_inner->mv_inner INTO temp63.
temp22 = boolc( mo_model->attri_get_val_ref( `MO_INNER->MV_INNER` ) = temp63 ).
cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp22 ).
    temp23 = boolc( mo_model->attri_get_val_ref( `MO_INNER->MR_SHARED->*` ) = mo_app->mo_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp23 ).
    GET REFERENCE OF mo_app->ms_deep-l1-l2-l3-v4 INTO temp64.
temp24 = boolc( mo_model->attri_get_val_ref( `MS_DEEP-L1-L2-L3-V4` ) = temp64 ).
cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp24 ).
    GET REFERENCE OF mo_app->mr_typed_struc->col1 INTO temp65.
temp25 = boolc( mo_model->attri_get_val_ref( `MR_TYPED_STRUC->COL1` ) = temp65 ).
cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp25 ).

    TRY.
        mo_model->attri_get_val_ref( `NOT_AN_ATTRIBUTE` ).
        cl_abap_unit_assert=>fail( `an unknown name must raise` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD alias_binds_as_owner.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    lr_attri = mo_model->main_attri_search( mo_app->mr_alias_struc ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_FLAT`
                                        act = lr_attri->name ).
    lr_attri = mo_model->main_attri_search( mo_app->mr_alias_tab ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = lr_attri->name ).
    lr_attri = mo_model->main_attri_search( mo_app->mo_inner_2->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = lr_attri->name ).

  ENDMETHOD.

  METHOD shared_binds_canonical.

    DATA lr_a TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_b TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_i TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    lr_a = mo_model->main_attri_search( mo_app->mr_shared_a ).
    lr_b = mo_model->main_attri_search( mo_app->mr_shared_b ).
    lr_i = mo_model->main_attri_search( mo_app->mo_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_B->*`
                                        act = lr_a->name ).
    cl_abap_unit_assert=>assert_equals( exp = lr_a->name
                                        act = lr_b->name ).
    cl_abap_unit_assert=>assert_equals( exp = lr_a->name
                                        act = lr_i->name ).

  ENDMETHOD.

  METHOD reference_itself_refused.
        DATA temp66 LIKE REF TO mo_app->mr_handle_tab.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp26 TYPE xsdboolean.

    " _bind( mr_handle_tab ) hands the REFERENCE over, not the table behind
    " it - refused with a message that says what to do instead
    TRY.
        GET REFERENCE OF mo_app->mr_handle_tab INTO temp66.
mo_model->main_attri_search( temp66 ).
        cl_abap_unit_assert=>fail( `a reference itself must not be bindable` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp26 = boolc( lx->get_text( ) CS `NO DATA REFERENCES` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp26 ).
    ENDTRY.

  ENDMETHOD.

  METHOD alias_grandchild_as_owner.

    DATA lo_app TYPE REF TO ltcl_app_samples.
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp67 LIKE REF TO lt_attri.
DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lr_leaf TYPE REF TO data.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    FIELD-SYMBOLS <temp68> LIKE LINE OF lt_attri.
    DATA temp69 LIKE sy-tabix.
    FIELD-SYMBOLS <temp70> LIKE LINE OF lt_attri.
    DATA temp71 LIKE sy-tabix.
    FIELD-SYMBOLS <temp72> LIKE LINE OF lt_attri.
    DATA temp73 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_samples.
    GET REFERENCE OF lo_app->ms_data INTO lo_app->mr_alias.
    lo_app->ms_data-ms_data2-val = `two`.
    GET REFERENCE OF lt_attri INTO temp67.
CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = temp67 app = lo_app.

    " the leaf reached THROUGH the reference is the owner's leaf
    lr_leaf = lo_model->attri_get_val_ref( `MR_ALIAS->MS_DATA2-VAL` ).
    lr_attri = lo_model->main_attri_search( lr_leaf ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-VAL`
                                        act = lr_attri->name ).
    " ...because every row under the alias names the owner's path
    temp69 = sy-tabix.
    READ TABLE lt_attri WITH KEY name = `MR_ALIAS->MS_DATA2` ASSIGNING <temp68>.
    sy-tabix = temp69.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2`
                                        act = <temp68>-name_ref ).
    temp71 = sy-tabix.
    READ TABLE lt_attri WITH KEY name = `MR_ALIAS->MS_DATA2-VAL` ASSIGNING <temp70>.
    sy-tabix = temp71.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-VAL`
                                        act = <temp70>-name_ref ).
    temp73 = sy-tabix.
    READ TABLE lt_attri WITH KEY name = `MR_ALIAS->MS_DATA2-MS_DATA2-VAL` ASSIGNING <temp72>.
    sy-tabix = temp73.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-MS_DATA2-VAL`
                                        act = <temp72>-name_ref ).

  ENDMETHOD.

  METHOD deep_leaf_found.

    DATA lo_app TYPE REF TO ltcl_app_samples.
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp74 LIKE REF TO lt_attri.
DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp75 LIKE REF TO lo_app->ms_data-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-val.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp76 LIKE REF TO lo_app->ms_data-ms_data2-val.
DATA lr_upper TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    CREATE OBJECT lo_app TYPE ltcl_app_samples.
    lo_app->ms_data-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-val = `deep`.
    GET REFERENCE OF lt_attri INTO temp74.
CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = temp74 app = lo_app.
    GET REFERENCE OF lo_app->ms_data-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-val INTO temp75.
lr_attri = lo_model->main_attri_search(
        temp75 ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-VAL`
                                        act = lr_attri->name ).
    GET REFERENCE OF lo_app->ms_data-ms_data2-val INTO temp76.
lr_upper = lo_model->main_attri_search( temp76 ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-VAL`
                                        act = lr_upper->name ).

  ENDMETHOD.

  METHOD unreachable_row_skipped.

    " a row whose o_typedescr the restore could not re-resolve - the same
    " type_kind and kind as the searched value, so the prefilter visits it
    " first, and no descriptor. It is skipped, never a CX_SY_REF_IS_INITIAL dump
    DATA temp77 LIKE REF TO mo_app->mv_string.
DATA lo_descr TYPE REF TO cl_abap_typedescr.
    DATA temp78 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp79 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    GET REFERENCE OF mo_app->mv_string INTO temp77.
lo_descr = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( temp77 ).
    CLEAR temp78.
    temp78-name = `AA_GONE`.
    temp78-check_dissolved = abap_true.
    temp78-type_kind = lo_descr->type_kind.
    temp78-kind = lo_descr->kind.
    INSERT temp78 INTO TABLE mr_attri->*.

    GET REFERENCE OF mo_app->mv_string INTO temp79.
lr_attri = mo_model->main_attri_search( temp79 ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_STRING`
                                        act = lr_attri->name ).

  ENDMETHOD.

  METHOD search_refreshes_late_obj.
    DATA temp80 LIKE REF TO mo_app->mv_string.
    DATA lo_other TYPE REF TO ltcl_app_shapes.
    DATA temp81 LIKE REF TO lo_other->mv_int.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    CLEAR mo_app->mi_app.
    GET REFERENCE OF mo_app->mv_string INTO temp80.
bind( temp80 ).
    CREATE OBJECT mo_app->mi_app TYPE ltcl_app_shapes.
    lo_other ?= mo_app->mi_app.

    " not in mt_attri yet - the search dissolves, finds nothing, refreshes
    GET REFERENCE OF lo_other->mv_int INTO temp81.
lr_attri = mo_model->main_attri_search( temp81 ).
    cl_abap_unit_assert=>assert_equals( exp = `MI_APP->MV_INT`
                                        act = lr_attri->name ).
    " and the earlier bind survived the refresh
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MV_STRING` )-bind ).

  ENDMETHOD.

  METHOD unknown_value_is_error.

    DATA lv_local TYPE string.
        DATA temp82 LIKE REF TO lv_local.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp27 TYPE xsdboolean.
    TRY.
        GET REFERENCE OF lv_local INTO temp82.
mo_model->main_attri_search( temp82 ).
        cl_abap_unit_assert=>fail( `a value outside the app must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp27 = boolc( lx->get_text( ) CS `BINDING_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp27 ).
    ENDTRY.
    " a protected attribute is outside as well
    TRY.
        mo_model->main_attri_search( mo_app->get_protected_ref( ) ).
        cl_abap_unit_assert=>fail( `a protected attribute must not be bindable` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.


  METHOD recreated_value_found.

    FIELD-SYMBOLS <elem> TYPE any.
    DATA temp83 LIKE REF TO mo_app->mo_inner->mv_inner.
    DATA lr_old_elem LIKE mo_app->mr_elem.
    DATA lo_old_inner LIKE mo_app->mo_inner.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp84 LIKE REF TO mo_app->mo_inner->mv_inner.
    DATA lv_model TYPE string.
    DATA temp28 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp29 TYPE xsdboolean.
    DATA temp30 TYPE xsdboolean.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp31 TYPE xsdboolean.
        DATA temp85 LIKE REF TO lo_old_inner->mv_inner.
        DATA temp32 TYPE xsdboolean.

    " the first render binds the target of the generic reference and the
    " helper's value
    bind( mo_app->mr_elem ).
    GET REFERENCE OF mo_app->mo_inner->mv_inner INTO temp83.
bind( temp83 ).
    lr_old_elem = mo_app->mr_elem.
    lo_old_inner = mo_app->mo_inner.

    " main( ) of the next roundtrip: CREATE DATA and CREATE OBJECT again -
    " new objects under the same names, the old ones still alive in a local
    CREATE DATA mo_app->mr_elem TYPE string.
    ASSIGN mo_app->mr_elem->* TO <elem>.
    <elem> = `elem-new`.
    CREATE OBJECT mo_app->mo_inner.
    mo_app->mo_inner->mv_inner = `inner-new`.

    " the search answers with the rows, resolved against the NEW objects,
    " and the binding they carried stays
    lr_attri = mo_model->main_attri_search( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_ELEM->*`
                                        act = lr_attri->name ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_attri->bind ).
    GET REFERENCE OF mo_app->mo_inner->mv_inner INTO temp84.
lr_attri = mo_model->main_attri_search( temp84 ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MV_INNER`
                                        act = lr_attri->name ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_attri->bind ).

    " the model reads the new objects
    CREATE OBJECT temp28 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_model = temp28->main_json_stringify( ).
    temp29 = boolc( lv_model CS `"elem-new"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp29 ).
    temp30 = boolc( lv_model CS `"inner-new"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp30 ).

    " after the render, the objects it replaced are nobody's attribute: a
    " named error, never the stale row
    TRY.
        mo_model->main_attri_search( lr_old_elem ).
        cl_abap_unit_assert=>fail( `the replaced data object must not bind` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp31 = boolc( lx->get_text( ) CS `BINDING_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp31 ).
    ENDTRY.
    TRY.
        GET REFERENCE OF lo_old_inner->mv_inner INTO temp85.
mo_model->main_attri_search( temp85 ).
        cl_abap_unit_assert=>fail( `the replaced helper must not bind` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp32 = boolc( lx->get_text( ) CS `BINDING_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp32 ).
    ENDTRY.

    " ...and the refresh those misses ran left the bindings in place
    inv_search_finds_bound( ).

  ENDMETHOD.
ENDCLASS.


" ---------------------------------------------------------------------------
" 03 MODEL OUT - what the client receives
" ---------------------------------------------------------------------------
CLASS ltcl_03_model_out DEFINITION INHERITING FROM ltcl_00_base FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    " every bound row is a key of the model, and nothing else is
    METHODS every_bound_row          FOR TESTING RAISING cx_static_check.
    METHODS nothing_bound_is_empty   FOR TESTING RAISING cx_static_check.
    " the values, per form
    METHODS values_per_form          FOR TESTING RAISING cx_static_check.
    " date and time fields, filled or not (sample 118)
    METHODS dates_initial_or_broken  FOR TESTING RAISING cx_static_check.
    " markup and quotes in a value arrive as a value
    METHODS markup_escaped           FOR TESTING RAISING cx_static_check.
    " _bind( json = abap_true ): the string IS JSON and becomes a node
    METHODS json_bind_spliced        FOR TESTING RAISING cx_static_check.
    METHODS json_bind_invalid_raises FOR TESTING RAISING cx_static_check.
    " ... and one that holds no JSON yet is null, not a failed roundtrip
    METHODS json_bind_initial_null   FOR TESTING RAISING cx_static_check.
    " a filter drops what it says (omit_initial)
    METHODS filter_applied           FOR TESTING RAISING cx_static_check.
    " the snapshot before main( ): unchanged values are no change - also
    " when a bound row cannot be reached (its reference was cleared), which
    " the snapshot leaves out and must not count as bound anew - that would
    " push the whole model on every roundtrip
    METHODS snapshot_unchanged       FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_03_model_out IMPLEMENTATION.

  METHOD snapshot_unchanged.
    DATA lt_snapshot TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_snapshot.
    DATA temp29 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp86 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp87 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp88 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp89 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    bind_all( ).
    CREATE OBJECT temp29 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lt_snapshot = temp29->main_snapshot( ).
    CREATE OBJECT temp86 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp86->main_snapshot_changed( lt_snapshot ) ).

    mo_app->mv_string = `changed`.
    CREATE OBJECT temp87 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp87->main_snapshot_changed( lt_snapshot ) ).

    " a bound row whose reference is gone: in no snapshot, and no change
    CLEAR mo_app->mr_elem.
    CREATE OBJECT temp88 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lt_snapshot = temp88->main_snapshot( ).
    CREATE OBJECT temp89 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp89->main_snapshot_changed( lt_snapshot ) ).

  ENDMETHOD.

  METHOD every_bound_row.
    DATA lv_json TYPE string.
    DATA temp30 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lv_name LIKE LINE OF mt_bound.
      DATA lv_key TYPE string.
      DATA temp33 TYPE xsdboolean.
    DATA temp34 TYPE xsdboolean.
    DATA temp35 TYPE xsdboolean.

    bind_all( ).
    CREATE OBJECT temp30 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_json = temp30->main_json_stringify( ).

    LOOP AT mt_bound INTO lv_name.
      lv_key = substring( val = row( lv_name )-name_client
                                off = 1 ).
      temp33 = boolc( lv_json CS |"{ lv_key }"| ).
      cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp33
                                        msg = |{ lv_name } missing from the model| ).
    ENDLOOP.
    " a reference row itself never travels - only the data behind it
    temp34 = boolc( lv_json CS `"MR_HANDLE_TAB":` OR lv_json CS `"MO_INNER":` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp34 ).
    " and an unbound attribute does not either
    temp35 = boolc( lv_json CS `"MV_XSTR"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp35 ).

  ENDMETHOD.

  METHOD nothing_bound_is_empty.
    DATA temp90 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    mo_model->main_attri_refresh( ).
    CREATE OBJECT temp90 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = `{}`
                                        act = temp90->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD values_per_form.
    DATA temp91 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp31 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lo_json LIKE temp91.

    bind_all( ).
    CREATE OBJECT temp31 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    temp91 ?= /z2ui5/cl_ui5_ajs=>parse( temp31->main_json_stringify( ) ).
    lo_json = temp91.

    cl_abap_unit_assert=>assert_equals( exp = `text`
                                        act = lo_json->get_string( `/MV_STRING` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 42
                                        act = lo_json->get_integer( `/MV_INT` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `2024-01-15`
                                        act = lo_json->get_string( `/MV_DATE` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lo_json->get_boolean( `/MV_BOOL` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `flat`
                                        act = lo_json->get_string( `/MS_FLAT/COL1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lo_json->get_boolean( `/MS_DEEP_L1_L2_L3_V4` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = lo_json->get_string( `/MT_STD/2/COL1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `n2b`
                                        act = lo_json->get_string( `/MT_NESTED/2/T_ITEMS/2/COL1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `handle-row-1`
                                        act = lo_json->get_string( `/MR_HANDLE_TAB_D/1/COL1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `shared`
                                        act = lo_json->get_string( `/MR_SHARED_B_D/1/COL1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `elem`
                                        act = lo_json->get_string( `/MR_ELEM_D` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `deeper`
                                        act = lo_json->get_string( `/MO_INNER_MO_DEEPER_MV_INNER` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `in-struc-tab`
                                        act = lo_json->get_string( `/MS_WITH_DREF_R_TAB_D/1/COL1` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `a`
                                        act = lo_json->get_string( `/MR_HANDLE_NESTED_T_ITEMS/1/COL1` ) ).

  ENDMETHOD.

  METHOD dates_initial_or_broken.

    " the empty string of row 4 comes from a variable: written as a literal
    " the extended check reports it on every run ("" is not an admissible
    " value for type "D" / "T"), and what the row is about - an app moving
    " an empty string into a date - is a value the compiler never sees
    DATA lv_empty TYPE string.

    DATA lo_app TYPE REF TO ltcl_app_samples.
    DATA temp92 TYPE ltcl_app_samples=>ty_t_row.
    DATA temp93 LIKE LINE OF temp92.
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp94 LIKE REF TO lt_attri.
DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp95 LIKE REF TO lo_app->mt_rows.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_json TYPE string.
    DATA temp32 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp36 TYPE xsdboolean.
    DATA temp37 TYPE xsdboolean.
    CREATE OBJECT lo_app TYPE ltcl_app_samples.
    CLEAR temp92.
    CLEAR temp93.
    temp93-id = 1.
    temp93-descr = `initial`.
    INSERT temp93 INTO TABLE temp92.
    CLEAR temp93.
    temp93-id = 2.
    temp93-descr = `zeros`.
    temp93-adate = '00000000'.
    temp93-atime = '000000'.
    INSERT temp93 INTO TABLE temp92.
    CLEAR temp93.
    temp93-id = 3.
    temp93-descr = `valid`.
    temp93-adate = '20240115'.
    temp93-atime = '123045'.
    INSERT temp93 INTO TABLE temp92.
    CLEAR temp93.
    temp93-id = 4.
    temp93-descr = `empty string moved in`.
    temp93-adate = lv_empty.
    temp93-atime = lv_empty.
    INSERT temp93 INTO TABLE temp92.
    lo_app->mt_rows = temp92.

    GET REFERENCE OF lt_attri INTO temp94.
CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = temp94 app = lo_app.
    GET REFERENCE OF lo_app->mt_rows INTO temp95.
lr_attri = lo_model->main_attri_search( temp95 ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_ROWS`.

    CREATE OBJECT temp32 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_json = temp32->main_json_stringify( ).
    temp36 = boolc( lv_json CS `"empty string moved in"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp36 ).
    temp37 = boolc( lv_json CS `2024-01-15` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp37 ).

  ENDMETHOD.

  METHOD markup_escaped.

    DATA temp96 LIKE REF TO mo_app->mv_markup.
    DATA lv_json TYPE string.
    DATA temp33 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp97 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_json LIKE temp97.
    GET REFERENCE OF mo_app->mv_markup INTO temp96.
bind( temp96 ).
    CREATE OBJECT temp33 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_json = temp33->main_json_stringify( ).
    " parsed back, the value is what the attribute holds - quotes, angle
    " brackets, ampersand and the line break included
    temp97 ?= /z2ui5/cl_ui5_ajs=>parse( lv_json ).
    lo_json = temp97.
    cl_abap_unit_assert=>assert_equals( exp = mo_app->mv_markup
                                        act = lo_json->get_string( `/MV_MARKUP` ) ).

  ENDMETHOD.

  METHOD json_bind_spliced.
    DATA temp98 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp99 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp34 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lo_result LIKE temp99.

    mo_app->mv_string = `{"_version":"1.0","sap.app":{"type":"card"},"sap.card":{"type":"List"}}`.
    GET REFERENCE OF mo_app->mv_string INTO temp98.
lr_attri = bind( temp98 ).
    lr_attri->check_json = abap_true.

    CREATE OBJECT temp34 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    temp99 ?= /z2ui5/cl_ui5_ajs=>parse( temp34->main_json_stringify( ) ).
    lo_result = temp99.
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-object
                                        act = lo_result->get_node_type( `/MV_STRING` )
                                        msg = `the raw JSON must become a node, not a quoted string` ).
    cl_abap_unit_assert=>assert_equals( exp = `card`
                                        act = lo_result->get_string( `/MV_STRING/sap.app/type` ) ).

  ENDMETHOD.

  METHOD json_bind_invalid_raises.
    DATA temp100 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
        DATA temp101 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    mo_app->mv_string = `not json at all`.
    GET REFERENCE OF mo_app->mv_string INTO temp100.
lr_attri = bind( temp100 ).
    lr_attri->check_json = abap_true.
    TRY.
        CREATE OBJECT temp101 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
        temp101->main_json_stringify( ).
        cl_abap_unit_assert=>fail( `an unparseable json bind must raise` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD json_bind_initial_null.
    DATA temp102 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_json TYPE string.
    DATA temp35 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp103 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_result LIKE temp103.

    CLEAR mo_app->mv_string.
    GET REFERENCE OF mo_app->mv_string INTO temp102.
lr_attri = bind( temp102 ).
    lr_attri->check_json = abap_true.

    CREATE OBJECT temp35 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_json = temp35->main_json_stringify( ).
    temp103 ?= /z2ui5/cl_ui5_ajs=>parse( lv_json ).
    lo_result = temp103.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_result->exists( lr_attri->name_client )
                                      msg = lv_json ).
    cl_abap_unit_assert=>assert_equals( exp = `null`
                                        act = lo_result->get_node_type( lr_attri->name_client ) ).

  ENDMETHOD.

  METHOD filter_applied.
    DATA temp104 LIKE REF TO mo_app->ms_flat.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp105 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp36 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lo_result LIKE temp105.

    " the behaviour behind _bind( omit_initial ): an INITIAL field stays
    " absent, so the control keeps its own default instead of receiving ``
    CLEAR mo_app->ms_flat-col1.
    mo_app->ms_flat-col2 = 7.
    GET REFERENCE OF mo_app->ms_flat INTO temp104.
lr_attri = bind( temp104 ).
    CREATE OBJECT lr_attri->custom_filter TYPE ltcl_shp_filter.

    CREATE OBJECT temp36 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    temp105 ?= /z2ui5/cl_ui5_ajs=>parse( temp36->main_json_stringify( ) ).
    lo_result = temp105.
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = lo_result->get_integer( `/MS_FLAT/COL2` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = lo_result->exists( `/MS_FLAT/COL1` )
                                        msg = `an initial field must stay ABSENT, not serialize as an empty string` ).

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" 04 MODEL IN - what the client sends back: whole values and row deltas
" ---------------------------------------------------------------------------
CLASS ltcl_04_model_in DEFINITION INHERITING FROM ltcl_00_base FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    " a whole value, per form, written through every level
    METHODS whole_value_per_form     FOR TESTING RAISING cx_static_check.
    " what the client is not allowed to write
    METHODS unbound_not_written      FOR TESTING RAISING cx_static_check.
    METHODS json_bind_not_read_back  FOR TESTING RAISING cx_static_check.
    METHODS alias_written_once       FOR TESTING RAISING cx_static_check.
    " a scalar the type refuses keeps its value and is traced
    METHODS scalar_refused_traced    FOR TESTING RAISING cx_static_check.
    " a scalar whole value is read in place, with the row delta's typed
    " conversions: ISO and plain dates, a time, a boolean, a number, a null
    METHODS whole_scalar_typed       FOR TESTING RAISING cx_static_check.
    " a scalar sent for a structure attribute is refused and traced, never
    " assigned - the assignment would be a runtime error, not an exception
    METHODS whole_scalar_into_struc  FOR TESTING RAISING cx_static_check.
    " markup and quotes come back as they went out
    METHODS markup_round_trips       FOR TESTING RAISING cx_static_check.
    " the whole model out and in again - the count the backend holds (199)
    METHODS whole_table_round_trips  FOR TESTING RAISING cx_static_check.
    " row deltas: which row, which cell, out of range
    METHODS delta_rows               FOR TESTING RAISING cx_static_check.
    " row deltas into the tables behind references and inside the helper
    METHODS delta_into_dref_table    FOR TESTING RAISING cx_static_check.
    METHODS delta_into_helper_table  FOR TESTING RAISING cx_static_check.
    " nested rows, structure cells, a replaced sub-table
    METHODS delta_nested             FOR TESTING RAISING cx_static_check.
    " typed cells: accepted, ISO dates, plain date, refused
    METHODS delta_typed_cells        FOR TESTING RAISING cx_static_check.
    " what the trace of a refused cell says
    METHODS delta_trace              FOR TESTING RAISING cx_static_check.
    " a sorted table takes its row delta through a standard copy; a key
    " made a duplicate is refused and traced
    METHODS delta_sorted_applied     FOR TESTING RAISING cx_static_check.
    " a row index past the table's end, top level and nested
    METHODS delta_row_past_end       FOR TESTING RAISING cx_static_check.
    " a structure cell is written as a whole value - a replace, not a merge
    METHODS delta_struct_cell_whole  FOR TESTING RAISING cx_static_check.
    " a column kind that takes no value of the shape the wire carries
    METHODS delta_kind_refused       FOR TESTING RAISING cx_static_check.
    " a delta over many rows with a refused cell and a refused nested table
    " in the middle: every good cell lands, the refused ones keep their
    " values and are traced, nothing else is touched
    METHODS delta_mass_edit          FOR TESTING RAISING cx_static_check.
    " a __delta node that is not the shape the client is supposed to send
    METHODS delta_malformed_survives FOR TESTING RAISING cx_static_check.
    " a whole table out and back in with initial and filled dates, times
    " and timestamps: what went out comes back, initial stays initial
    METHODS whole_dates_round_trip   FOR TESTING RAISING cx_static_check.
    " text that needs JSON escaping - quotes, backslashes, control
    " characters, non-ASCII - out and back in, whole and as a row delta
    METHODS special_chars_round_trip FOR TESTING RAISING cx_static_check.
    " a JSON null in a delta cell clears it - what a null as a whole value
    " does (whole_scalar_typed), for every elementary kind of the row
    METHODS delta_null_clears        FOR TESTING RAISING cx_static_check.
    " decfloat, NUMC, a big integer, rounding into a packed cell, a JSON number
    " node next to a JSON string, a boolean into a number column
    METHODS delta_number_kinds       FOR TESTING RAISING cx_static_check.
    " a delta two __delta levels down: the cell lands, a refused one is
    " traced under the full table path with its immediate parent row
    METHODS delta_three_levels       FOR TESTING RAISING cx_static_check.
    " a row added or removed on the client sends the whole array: it
    " replaces the rows, nested tables included
    METHODS whole_rows_replaced      FOR TESTING RAISING cx_static_check.
    " a __delta for an attribute that is no table is traced, never applied
    METHODS delta_on_structure       FOR TESTING RAISING cx_static_check.
    " a date or time in a spelling that is neither ISO nor plain digits is
    " refused and traced, never cut to its first characters
    METHODS date_time_text_refused   FOR TESTING RAISING cx_static_check.
    " a structure, a structure cell and a table written as one value read
    " an emptied date or time as initial and plain digits like the ISO form
    METHODS whole_value_dates        FOR TESTING RAISING cx_static_check.
    " the reference components of a structure written as one value take
    " nothing from the wire and keep what they held - the edit of a sibling
    " field lands
    METHODS whole_value_refs_kept    FOR TESTING RAISING cx_static_check.
    " a row delta into a table of references goes into the rows they point
    " to; a reference that points nowhere is traced
    METHODS delta_ref_rows           FOR TESTING RAISING cx_static_check.
    " a number with more digits than a double keeps goes out as text on
    " every road, and comes back unchanged with the edit of a sibling
    METHODS wide_numbers_quoted      FOR TESTING RAISING cx_static_check.
    " the same for the rows of a hashed table (sy-tabix is 0 in its LOOP)
    " and for a value bound with omit_initial (the filtered road)
    METHODS wide_numbers_hash_omit   FOR TESTING RAISING cx_static_check.
    " a READ-ONLY attribute takes no value from the browser: traced, kept
    METHODS read_only_traced         FOR TESTING RAISING cx_static_check.
    " a numeric text takes digits only, and no more than it has places
    METHODS delta_numc_refused       FOR TESTING RAISING cx_static_check.

    METHODS edge_model
      IMPORTING
        io_app        TYPE REF TO ltcl_app_edge
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_srv_model.
    " the wide row of wide_numbers_quoted, every field set from its text
    METHODS wide_fill
      CHANGING
        cs_wide TYPE ltcl_app_edge=>ty_s_wide.
    METHODS edge_bind
      IMPORTING
        io_model TYPE REF TO /z2ui5/cl_ui5_srv_model
        ir_val   TYPE REF TO data
        iv_name  TYPE string.

    METHODS typed_app
      RETURNING
        VALUE(result) TYPE REF TO ltcl_app_typed.
    METHODS typed_model
      IMPORTING
        io_app        TYPE REF TO ltcl_app_typed
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_srv_model.
    METHODS tree_app
      RETURNING
        VALUE(result) TYPE REF TO ltcl_app_tree.
    METHODS delta
      IMPORTING
        iv_json       TYPE string
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_ui5_ajs
      RAISING
        /z2ui5/cx_ui5_ajs_error.
    " the model-in part of a model - delta_apply_to_table is its entry for
    " one table, what main_json_to_attri calls per bound table
    METHODS model_in
      IMPORTING
        io_model      TYPE REF TO /z2ui5/cl_ui5_srv_model
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
ENDCLASS.


CLASS ltcl_04_model_in IMPLEMENTATION.

  METHOD typed_app.
    DATA temp106 TYPE ltcl_app_typed=>ty_t_tab.
    DATA temp107 LIKE LINE OF temp106.
    DATA temp37 TYPE ltcl_app_typed=>ty_t_pos.
    DATA temp38 LIKE LINE OF temp37.
    DATA temp39 TYPE ltcl_app_typed=>ty_t_pos.
    DATA temp40 LIKE LINE OF temp39.

    CREATE OBJECT result.
    CLEAR temp106.
    temp107-name = `Notebook`.
    temp107-price = '1249.00'.
    CLEAR temp37.
    temp38-qty = 1.
    INSERT temp38 INTO TABLE temp37.
    temp107-t_pos = temp37.
    INSERT temp107 INTO TABLE temp106.
    temp107-name = `Monitor`.
    temp107-price = '299.00'.
    CLEAR temp39.
    temp40-qty = 2.
    INSERT temp40 INTO TABLE temp39.
    temp107-t_pos = temp39.
    INSERT temp107 INTO TABLE temp106.
    result->mt_tab = temp106.

  ENDMETHOD.

  METHOD model_in.

    CREATE OBJECT result EXPORTING MODEL = io_model.

  ENDMETHOD.

  METHOD typed_model.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    CREATE OBJECT result EXPORTING attri = lr_attri app = io_app.

  ENDMETHOD.

  METHOD tree_app.
    DATA temp108 TYPE ltcl_app_tree=>ty_t_tree.
    DATA temp109 LIKE LINE OF temp108.
    DATA temp41 TYPE ltcl_app_tree=>ty_t_nodes.
    DATA temp42 LIKE LINE OF temp41.

    CREATE OBJECT result.
    CLEAR temp108.
    temp109-user = `Manager`.
    temp109-enabled = abap_false.
    CLEAR temp109-s_adr.
    temp109-s_adr-city = `Old Town`.
    temp109-s_adr-zip = `00000`.
    CLEAR temp41.
    temp42-user = `E1`.
    temp42-validated = abap_false.
    INSERT temp42 INTO TABLE temp41.
    temp42-user = `E2`.
    temp42-validated = abap_false.
    INSERT temp42 INTO TABLE temp41.
    temp109-nodes = temp41.
    INSERT temp109 INTO TABLE temp108.
    result->mt_tree = temp108.

  ENDMETHOD.

  METHOD delta.

    result = /z2ui5/cl_ui5_ajs=>parse( iv_json ).

  ENDMETHOD.

  METHOD whole_value_per_form.
    DATA temp110 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp110.
    DATA temp111 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <elem> TYPE any.

    bind_all( ).
    temp110 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp110.
    lo_front->set( iv_path = `/MV_STRING`
                   iv_val  = `updated` ).
    lo_front->set( iv_path = `/MV_INT`
                   iv_val  = 7 ).
    " a false is an EMPTY value to set( ) - it would be ignored
    lo_front->set_boolean( iv_path = `/MV_BOOL`
                           iv_val  = abap_false ).
    lo_front->set_boolean( iv_path = `/MS_DEEP_L1_L2_L3_V4`
                           iv_val  = abap_false ).
    lo_front->set( iv_path = `/MS_FLAT/COL1`
                   iv_val  = `written` ).
    lo_front->set( iv_path = `/MO_INNER_MO_DEEPER_MV_INNER`
                   iv_val  = `deeper-written` ).
    lo_front->set( iv_path = `/MR_ELEM_D`
                   iv_val  = `elem-written` ).
    lo_front->set( iv_path = `/MR_TYPED_STRUC_COL1`
                   iv_val  = `typed-written` ).
    lo_front->set( iv_path = `/MO_INNER_2_MV_INNER`
                   iv_val  = `inner-2-written` ).

    CREATE OBJECT temp111 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp111->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `updated`
                                        act = mo_app->mv_string ).
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = mo_app->mv_int ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = mo_app->mv_bool ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = mo_app->ms_deep-l1-l2-l3-v4 ).
    cl_abap_unit_assert=>assert_equals( exp = `written`
                                        act = mo_app->ms_flat-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = `deeper-written`
                                        act = mo_app->mo_inner->mo_deeper->mv_inner ).
    ASSIGN mo_app->mr_elem->* TO <elem>.
    cl_abap_unit_assert=>assert_equals( exp = `elem-written`
                                        act = <elem> ).
    cl_abap_unit_assert=>assert_equals( exp = `typed-written`
                                        act = mo_app->mr_typed_struc->col1 ).
    cl_abap_unit_assert=>assert_equals( exp = `inner-2-written`
                                        act = mo_app->mo_inner_2->mv_inner ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

  ENDMETHOD.

  METHOD unbound_not_written.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp112 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp112.
    DATA temp113 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.

    mo_model->main_attri_refresh( ).
    lr_attri = row_ref( `MV_STRING` ).
    lr_attri->bind        = abap_false.
    lr_attri->name_client = `/MV_STRING`.
    temp112 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp112.
    lo_front->set( iv_path = `/MV_STRING`
                   iv_val  = `should_not_update` ).

    CREATE OBJECT temp113 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp113->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `text`
                                        act = mo_app->mv_string ).

  ENDMETHOD.

  METHOD json_bind_not_read_back.
    DATA temp114 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp115 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp115.
    DATA temp116 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.

    mo_app->mv_string = `{"sap.app":{"type":"card"}}`.
    GET REFERENCE OF mo_app->mv_string INTO temp114.
lr_attri = bind( temp114 ).
    lr_attri->check_json = abap_true.
    temp115 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp115.
    lo_front->set( iv_path = `/MV_STRING`
                   iv_val  = `overwritten` ).

    CREATE OBJECT temp116 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp116->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `{"sap.app":{"type":"card"}}`
                                        act = mo_app->mv_string
                                        msg = `a json bind must not be read back from the client model` ).

  ENDMETHOD.

  METHOD alias_written_once.

    " the same variable under two client paths: only the path the client
    " carries is written, the other entry is passed over
    DATA temp117 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA ls_extra TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp118 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp118.
    DATA temp119 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    GET REFERENCE OF mo_app->mv_string INTO temp117.
lr_attri = bind( temp117 ).
    ls_extra = lr_attri->*.
    ls_extra-name        = `MV_STRING_ALIAS`.
    ls_extra-name_client = `/ALIAS`.
    INSERT ls_extra INTO TABLE mr_attri->*.
    temp118 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp118.
    lo_front->set( iv_path = `/MV_STRING`
                   iv_val  = `once` ).

    CREATE OBJECT temp119 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp119->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `once`
                                        act = mo_app->mv_string ).

  ENDMETHOD.

  METHOD scalar_refused_traced.

    " `1,250.00` typed into an Input bound to a packed SCALAR: traced with
    " the attribute name, row 0 and the raw value, the old value kept
    DATA temp120 LIKE REF TO mo_app->mv_packed.
    DATA temp121 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp121.
    DATA temp122 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp123 TYPE decfloat34.
    DATA temp43 TYPE decfloat34.
    FIELD-SYMBOLS <temp124> LIKE LINE OF mo_model->mt_skipped.
    DATA temp125 LIKE sy-tabix.
    FIELD-SYMBOLS <temp126> LIKE LINE OF mo_model->mt_skipped.
    DATA temp127 LIKE sy-tabix.
    FIELD-SYMBOLS <temp128> LIKE LINE OF mo_model->mt_skipped.
    DATA temp129 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mv_packed INTO temp120.
bind( temp120 ).
    temp121 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp121.
    lo_front->set( iv_path = `/MV_PACKED`
                   iv_val  = `1,250.00` ).

    CREATE OBJECT temp122 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp122->main_json_to_attri( lo_front ).

    temp123 = '1234.56'.
    temp43 = mo_app->mv_packed.
    cl_abap_unit_assert=>assert_equals( exp = temp123
                                        act = temp43 ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).
    temp125 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp124>.
    sy-tabix = temp125.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MV_PACKED`
                                        act = <temp124>-name ).
    temp127 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp126>.
    sy-tabix = temp127.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = <temp126>-row ).
    temp129 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp128>.
    sy-tabix = temp129.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `1,250.00`
                                        act = <temp128>-value ).

  ENDMETHOD.

  METHOD whole_scalar_typed.

    DATA temp130 LIKE REF TO mo_app->mv_date.
    DATA temp131 LIKE REF TO mo_app->mv_time.
    DATA temp132 LIKE REF TO mo_app->mv_bool.
    DATA temp133 LIKE REF TO mo_app->mv_int.
    DATA temp134 LIKE REF TO mo_app->mv_string.
    DATA temp135 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp135.
    DATA temp136 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp137 TYPE string.
    DATA temp138 TYPE string.
    DATA temp139 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp140 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp141 TYPE string.
    GET REFERENCE OF mo_app->mv_date INTO temp130.
bind( temp130 ).
    GET REFERENCE OF mo_app->mv_time INTO temp131.
bind( temp131 ).
    GET REFERENCE OF mo_app->mv_bool INTO temp132.
bind( temp132 ).
    GET REFERENCE OF mo_app->mv_int INTO temp133.
bind( temp133 ).
    GET REFERENCE OF mo_app->mv_string INTO temp134.
bind( temp134 ).

    " the spellings ajson writes outbound - unpacked like a delta cell
    temp135 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp135.
    lo_front->set( iv_path = `/MV_DATE`
                   iv_val  = `2024-01-15` ).
    lo_front->set( iv_path = `/MV_TIME`
                   iv_val  = `12:30:45` ).
    lo_front->set_boolean( iv_path = `/MV_BOOL`
                           iv_val  = abap_true ).
    lo_front->set( iv_path = `/MV_INT`
                   iv_val  = 42 ).
    lo_front->set_null( `/MV_STRING` ).

    CREATE OBJECT temp136 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp136->main_json_to_attri( lo_front ).

    temp137 = mo_app->mv_date.
    cl_abap_unit_assert=>assert_equals( exp = `20240115`
                                        act = temp137 ).
    temp138 = mo_app->mv_time.
    cl_abap_unit_assert=>assert_equals( exp = `123045`
                                        act = temp138 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_app->mv_bool ).
    cl_abap_unit_assert=>assert_equals( exp = 42
                                        act = mo_app->mv_int ).
    " a null is the cleared target - what to_abap( ) left behind for it
    cl_abap_unit_assert=>assert_initial( mo_app->mv_string ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

    " a plain date keeps the direct assignment, like a delta cell does
    temp139 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp139.
    lo_front->set( iv_path = `/MV_DATE`
                   iv_val  = `20240116` ).

    CREATE OBJECT temp140 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp140->main_json_to_attri( lo_front ).

    temp141 = mo_app->mv_date.
    cl_abap_unit_assert=>assert_equals( exp = `20240116`
                                        act = temp141 ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

  ENDMETHOD.

  METHOD whole_scalar_into_struc.

    DATA temp142 LIKE REF TO mo_app->ms_flat.
    DATA ls_before LIKE mo_app->ms_flat.
    DATA temp143 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp143.
    DATA temp144 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp145> LIKE LINE OF mo_model->mt_skipped.
    DATA temp146 LIKE sy-tabix.
    FIELD-SYMBOLS <temp147> LIKE LINE OF mo_model->mt_skipped.
    DATA temp148 LIKE sy-tabix.
    GET REFERENCE OF mo_app->ms_flat INTO temp142.
bind( temp142 ).
    ls_before = mo_app->ms_flat.
    temp143 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp143.
    lo_front->set( iv_path = `/MS_FLAT`
                   iv_val  = `not a structure` ).

    CREATE OBJECT temp144 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp144->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = ls_before
                                        act = mo_app->ms_flat ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).
    temp146 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp145>.
    sy-tabix = temp146.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MS_FLAT`
                                        act = <temp145>-name ).
    temp148 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp147>.
    sy-tabix = temp148.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `not a structure`
                                        act = <temp147>-value ).

  ENDMETHOD.

  METHOD markup_round_trips.

    DATA temp149 LIKE REF TO mo_app->mv_markup.
    DATA lv_out TYPE string.
    DATA temp44 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lv_before LIKE mo_app->mv_markup.
    DATA temp150 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp45 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    GET REFERENCE OF mo_app->mv_markup INTO temp149.
bind( temp149 ).
    CREATE OBJECT temp44 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_out = temp44->main_json_stringify( ).
    lv_before = mo_app->mv_markup.
    CLEAR mo_app->mv_markup.

    temp150 ?= /z2ui5/cl_ui5_ajs=>parse( lv_out ).
    CREATE OBJECT temp45 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp45->main_json_to_attri( temp150 ).

    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = mo_app->mv_markup ).

  ENDMETHOD.

  METHOD whole_table_round_trips.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA temp151 TYPE ltcl_app_shapes=>ty_s_row.
    DATA temp152 TYPE ltcl_app_shapes=>ty_s_row.
    DATA lv_json TYPE string.
    DATA temp46 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp38 TYPE xsdboolean.
    DATA temp153 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp47 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp154> LIKE LINE OF mo_app->mr_typed_tab->*.
    DATA temp155 LIKE sy-tabix.

    bind( mo_app->mr_typed_tab ).
    " the backend appends two rows and ships the table...
    CLEAR temp151.
    temp151-col1 = `second`.
    INSERT temp151 INTO TABLE mo_app->mr_typed_tab->*.
    CLEAR temp152.
    temp152-col1 = `third`.
    INSERT temp152 INTO TABLE mo_app->mr_typed_tab->*.
    CREATE OBJECT temp46 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_json = temp46->main_json_stringify( ).
    temp38 = boolc( lv_json CS `"third"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp38 ).

    " ...the client sends the whole table back with its next event, and the
    " backend holds exactly what it shipped
    CLEAR mo_app->mr_typed_tab->*.
    temp153 ?= /z2ui5/cl_ui5_ajs=>parse( lv_json ).
    CREATE OBJECT temp47 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp47->main_json_to_attri( temp153 ).
    ASSIGN mo_app->mr_typed_tab->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( <tab> ) ).
    temp155 = sy-tabix.
    READ TABLE mo_app->mr_typed_tab->* INDEX 3 ASSIGNING <temp154>.
    sy-tabix = temp155.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `third`
                                        act = <temp154>-col1 ).

  ENDMETHOD.

  METHOD delta_rows.

    DATA temp156 LIKE REF TO mo_app->mt_std.
    DATA temp157 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp158> LIKE LINE OF mo_app->mt_std.
    DATA temp159 LIKE sy-tabix.
    FIELD-SYMBOLS <temp160> LIKE LINE OF mo_app->mt_std.
    DATA temp161 LIKE sy-tabix.
    FIELD-SYMBOLS <temp162> LIKE LINE OF mo_app->mt_std.
    DATA temp163 LIKE sy-tabix.
    DATA temp164 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp165> LIKE LINE OF mo_app->mt_std.
    DATA temp166 LIKE sy-tabix.
    FIELD-SYMBOLS <temp167> LIKE LINE OF mo_app->mt_std.
    DATA temp168 LIKE sy-tabix.
    DATA temp169 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp170> LIKE LINE OF mo_app->mt_std.
    DATA temp171 LIKE sy-tabix.
    DATA temp172 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp173> LIKE LINE OF mo_app->mt_std.
    DATA temp174 LIKE sy-tabix.
    FIELD-SYMBOLS <temp175> LIKE LINE OF mo_app->mt_std.
    DATA temp176 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mt_std INTO temp156.
bind( temp156 ).

    CREATE OBJECT temp157 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp157->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"0":{"COL1":"X"}}}}` ) ).
    temp159 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp158>.
    sy-tabix = temp159.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp                                  = `X`
                                                                         act = <temp158>-col1 ).
    temp161 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp160>.
    sy-tabix = temp161.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = <temp160>-col2 ).
    temp163 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp162>.
    sy-tabix = temp163.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = <temp162>-col1 ).

    CREATE OBJECT temp164 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp164->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"1":{"COL2":9}}}}` ) ).
    temp166 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp165>.
    sy-tabix = temp166.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp                                  = 9
                                                                         act = <temp165>-col2 ).
    temp168 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp167>.
    sy-tabix = temp168.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = <temp167>-col1 ).

    " out of range, garbled and negative indexes: no crash, table unchanged
    CREATE OBJECT temp169 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp169->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"5":{"COL1":"Z"},"x":{"COL1":"Z"},"-1":{"COL1":"Z"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 2
                                                                         act = lines( mo_app->mt_std ) ).
    temp171 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp170>.
    sy-tabix = temp171.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `X`
                                        act = <temp170>-col1 ).

    " a key that CONVERTS but is no row index: `1.5` rounds to 2, `+1`
    " converts to 1 - each would land the cell in a row the client
    " never named. Digits only, so neither writes (a blank-padded and the
    " empty key are in delta_malformed_survives)
    CREATE OBJECT temp172 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp172->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"1.5":{"COL1":"Z"},"+1":{"COL1":"Z"}}}}` ) ).
    temp174 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp173>.
    sy-tabix = temp174.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp                                  = `X`
                                                                         act = <temp173>-col1 ).
    temp176 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp175>.
    sy-tabix = temp176.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = <temp175>-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_app->mt_std ) ).

  ENDMETHOD.

  METHOD delta_malformed_survives.

    " The request body is whatever reached the handler. A __delta that is
    " not an object of row-index -> cell-object is not something the
    " framework's own client writes, but it is still a request that has to
    " be ANSWERED: the single top-level catch in
    " z2ui5_cl_ui5_http_handler=>_main turns an exception into an error
    " page, while a RUNTIME ERROR ends the roundtrip with no body, no
    " status code and no security headers. So every shape below has to come
    " back with the bound table untouched.
    "
    " The empty-keyed member `{"":{...}}` is in the list below like any
    " other shape. It relies on open-abap's cl_sxml_string_reader telling it
    " from an element of an array (open-abap/open-abap-core#1248, carried
    " by the pin): without a `name` attribute the JSON parser's own ASSERT
    " fires before the model ever sees the body.
    DATA temp177 LIKE REF TO mo_app->mt_std.
    DATA temp178 TYPE string_table.
    DATA lt_hostile LIKE temp178.
    DATA lv_json LIKE LINE OF lt_hostile.
          DATA temp180 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
      FIELD-SYMBOLS <temp181> LIKE LINE OF mo_app->mt_std.
      DATA temp182 LIKE sy-tabix.
      FIELD-SYMBOLS <temp183> LIKE LINE OF mo_app->mt_std.
      DATA temp184 LIKE sy-tabix.
    DATA temp185 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp186> LIKE LINE OF mo_app->mt_std.
    DATA temp187 LIKE sy-tabix.
    FIELD-SYMBOLS <temp188> LIKE LINE OF mo_app->mt_std.
    DATA temp189 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mt_std INTO temp177.
bind( temp177 ).

    CLEAR temp178.
    INSERT `{"MT_STD":{"__delta":"boom"}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":42}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":null}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":["a","b"]}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"0":"boom"}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"0":[1,2]}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"0":null}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"999999999999":{"COL1":"Z"}}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"1e3":{"COL1":"Z"}}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"":"boom"}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"":{"COL1":"Z"}}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"0":{"":"Z"}}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"0":{"NOPE":"Z"}}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"0":{"__DELTA":"Z"}}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"0":{"COL1":{"__delta":{"0":{"X":1}}}}}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":{"__delta":{"0":{"COL2":{"__delta":{"0":{"X":1}}}}}}}` INTO TABLE temp178.
    INSERT `{"MT_STD":"boom"}` INTO TABLE temp178.
    INSERT `{"MT_STD":42}` INTO TABLE temp178.
    lt_hostile = temp178.

    LOOP AT lt_hostile INTO lv_json.
      TRY.
          CREATE OBJECT temp180 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
          temp180->main_json_to_attri( delta( lv_json ) ).
        CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
          " an exception IS a legitimate answer - the handler renders it
        CATCH /z2ui5/cx_ui5_ajs_error ##NO_HANDLER.
          " so is the parser's own: an empty-keyed member never reaches the
          " model, and the single top-level CATCH cx_root renders this one
          " the same way. What must NOT happen is a runtime error, and that
          " is what the assertions below hold
      ENDTRY.
      cl_abap_unit_assert=>assert_equals( exp = 2
                                          act = lines( mo_app->mt_std )
                                          msg = |rows changed by { lv_json }| ).
      temp182 = sy-tabix.
      READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp181>.
      sy-tabix = temp182.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = `a`
                                          act = <temp181>-col1
                                          msg = |row 1 changed by { lv_json }| ).
      temp184 = sy-tabix.
      READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp183>.
      sy-tabix = temp184.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = `b`
                                          act = <temp183>-col1
                                          msg = |row 2 changed by { lv_json }| ).
    ENDLOOP.

    " A PADDED index is not one of those: `" 1 "` converts like any other
    " ABAP numeric text and addresses the row it names. Stated because it
    " looks like the shapes above and is not one - it stays inside the
    " table, which is all this test is about
    CREATE OBJECT temp185 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp185->main_json_to_attri( delta( `{"MT_STD":{"__delta":{" 1 ":{"COL1":"Z"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 2
                                                                         act = lines( mo_app->mt_std ) ).
    temp187 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp186>.
    sy-tabix = temp187.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `a`
                                        act = <temp186>-col1 ).
    temp189 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp188>.
    sy-tabix = temp189.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Z`
                                        act = <temp188>-col1 ).

  ENDMETHOD.

  METHOD delta_into_dref_table.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    FIELD-SYMBOLS <col> TYPE any.

    " the runtime-built table behind a generic reference (samples 339, 344)
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_key TYPE string.
    DATA temp190 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp39 TYPE xsdboolean.
    lr_attri = bind( mo_app->mr_handle_tab ).
    lv_key = substring( val = lr_attri->name_client
                              off = 1 ).
    CREATE OBJECT temp190 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp190->main_json_to_attri( delta( |\{"{ lv_key }":\{"__delta":\{"1":\{"COL1":"edited"\}\}\}\}| ) ).

    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    READ TABLE <tab> INDEX 2 ASSIGNING <row>.
    temp39 = boolc( <row> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp39 ).
    ASSIGN COMPONENT `COL1` OF STRUCTURE <row> TO <col>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = <col> ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_into_helper_table.

    " the table inside the helper object (the layout rows of sample 332)
    DATA temp191 LIKE REF TO mo_app->mo_inner->mt_own.
    DATA temp192 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp193> LIKE LINE OF mo_app->mo_inner->mt_own.
    DATA temp194 LIKE sy-tabix.
    FIELD-SYMBOLS <temp195> LIKE LINE OF mo_app->mo_inner->mt_own.
    DATA temp196 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mo_inner->mt_own INTO temp191.
bind( temp191 ).
    CREATE OBJECT temp192 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp192->main_json_to_attri( delta( `{"MO_INNER_MT_OWN":{"__delta":{"0":{"COL1":"own-edited","COL2":6}}}}` ) ).

    temp194 = sy-tabix.
    READ TABLE mo_app->mo_inner->mt_own INDEX 1 ASSIGNING <temp193>.
    sy-tabix = temp194.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp                                  = `own-edited`
                                                                         act = <temp193>-col1 ).
    temp196 = sy-tabix.
    READ TABLE mo_app->mo_inner->mt_own INDEX 1 ASSIGNING <temp195>.
    sy-tabix = temp196.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 6
                                        act = <temp195>-col2 ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_nested.

    DATA lo_app TYPE REF TO ltcl_app_tree.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp197> LIKE LINE OF lo_app->mt_tree.
    DATA temp198 LIKE sy-tabix.
    FIELD-SYMBOLS <temp199> LIKE LINE OF lo_app->mt_tree.
    DATA temp200 LIKE sy-tabix.
    FIELD-SYMBOLS <temp48> LIKE LINE OF <temp199>-nodes.
    DATA temp49 LIKE sy-tabix.
    FIELD-SYMBOLS <temp201> LIKE LINE OF lo_app->mt_tree.
    DATA temp202 LIKE sy-tabix.
    FIELD-SYMBOLS <temp50> LIKE LINE OF <temp201>-nodes.
    DATA temp51 LIKE sy-tabix.
    FIELD-SYMBOLS <temp203> LIKE LINE OF lo_app->mt_tree.
    DATA temp204 LIKE sy-tabix.
    FIELD-SYMBOLS <temp205> LIKE LINE OF lo_app->mt_tree.
    DATA temp206 LIKE sy-tabix.
    FIELD-SYMBOLS <temp207> LIKE LINE OF lo_app->mt_tree.
    DATA temp208 LIKE sy-tabix.
    FIELD-SYMBOLS <temp209> LIKE LINE OF lo_app->mt_tree.
    DATA temp210 LIKE sy-tabix.
    FIELD-SYMBOLS <temp52> LIKE LINE OF <temp209>-nodes.
    DATA temp53 LIKE sy-tabix.
    lo_app = tree_app( ).
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " a cell inside the nested table, a root cell next to it
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"ENABLED":true,"NODES":{"__delta":{"1":{"VALIDATED":true}}}}}}` )
                                                iv_name      = `MT_TREE` ).
    temp198 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp197>.
    sy-tabix = temp198.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = <temp197>-enabled ).
    temp200 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp199>.
    sy-tabix = temp200.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp49 = sy-tabix.
    READ TABLE <temp199>-nodes INDEX 2 ASSIGNING <temp48>.
    sy-tabix = temp49.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = <temp48>-validated ).
    temp202 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp201>.
    sy-tabix = temp202.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp51 = sy-tabix.
    READ TABLE <temp201>-nodes INDEX 1 ASSIGNING <temp50>.
    sy-tabix = temp51.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = <temp50>-validated ).
    temp204 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp203>.
    sy-tabix = temp204.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Manager`
                                        act = <temp203>-user ).

    " a structure cell ships whole
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"S_ADR":{"CITY":"Berlin","ZIP":"10115"}}}}` )
                                                iv_name      = `MT_TREE` ).
    temp206 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp205>.
    sy-tabix = temp206.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Berlin`
                                        act = <temp205>-s_adr-city ).

    " a whole sub-table value replaces the nested table
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NODES":[{"USER":"NEW","VALIDATED":true}]}}}` )
                                                iv_name      = `MT_TREE` ).
    temp208 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp207>.
    sy-tabix = temp208.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <temp207>-nodes ) ).
    temp210 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp209>.
    sy-tabix = temp210.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp53 = sy-tabix.
    READ TABLE <temp209>-nodes INDEX 1 ASSIGNING <temp52>.
    sy-tabix = temp53.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `NEW`
                                        act = <temp52>-user ).

  ENDMETHOD.

  METHOD delta_typed_cells.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp211 TYPE decfloat34.
    DATA temp54 TYPE decfloat34.
    FIELD-SYMBOLS <temp1> LIKE LINE OF lo_app->mt_tab.
    DATA temp2 LIKE sy-tabix.
    DATA lv_date TYPE d VALUE '20240115'.
    DATA lv_time TYPE t VALUE '123045'.
    DATA lv_ts TYPE timestamp VALUE '20240115123045'.
    FIELD-SYMBOLS <temp212> LIKE LINE OF lo_app->mt_tab.
    DATA temp213 LIKE sy-tabix.
    FIELD-SYMBOLS <temp214> LIKE LINE OF lo_app->mt_tab.
    DATA temp215 LIKE sy-tabix.
    FIELD-SYMBOLS <temp216> LIKE LINE OF lo_app->mt_tab.
    DATA temp217 LIKE sy-tabix.
    FIELD-SYMBOLS <temp218> LIKE LINE OF lo_app->mt_tab.
    DATA temp219 LIKE sy-tabix.
    FIELD-SYMBOLS <temp220> LIKE LINE OF lo_app->mt_tab.
    DATA temp221 LIKE sy-tabix.
    DATA lv_date_init TYPE d.
    DATA lv_time_init TYPE t.
    FIELD-SYMBOLS <temp222> LIKE LINE OF lo_app->mt_tab.
    DATA temp223 LIKE sy-tabix.
    FIELD-SYMBOLS <temp224> LIKE LINE OF lo_app->mt_tab.
    DATA temp225 LIKE sy-tabix.
    FIELD-SYMBOLS <temp226> LIKE LINE OF lo_app->mt_tab.
    DATA temp227 LIKE sy-tabix.
    DATA temp40 TYPE xsdboolean.
    FIELD-SYMBOLS <temp228> LIKE LINE OF lo_app->mt_tab.
    DATA temp229 LIKE sy-tabix.
    FIELD-SYMBOLS <temp230> LIKE LINE OF lo_app->mt_tab.
    DATA temp231 LIKE sy-tabix.
    DATA lv_ts_cut TYPE timestamp VALUE '20240115123059'.
    FIELD-SYMBOLS <temp232> LIKE LINE OF lo_app->mt_tab.
    DATA temp233 LIKE sy-tabix.
    DATA temp234 TYPE decfloat34.
    DATA temp55 TYPE decfloat34.
    FIELD-SYMBOLS <temp3> LIKE LINE OF lo_app->mt_tab.
    DATA temp4 LIKE sy-tabix.
    FIELD-SYMBOLS <temp235> LIKE LINE OF lo_app->mt_tab.
    DATA temp236 LIKE sy-tabix.
    DATA temp237 TYPE decfloat34.
    DATA temp56 TYPE decfloat34.
    FIELD-SYMBOLS <temp5> LIKE LINE OF lo_app->mt_tab.
    DATA temp6 LIKE sy-tabix.
    lo_app = typed_app( ).
    lo_model = typed_model( lo_app ).

    " accepted
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"PRICE":"1250.00"}}}` )
                                                iv_name      = `MT_TAB` ).
    temp211 = '1250.00'.
    temp2 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp1>.
    sy-tabix = temp2.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp54 = <temp1>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp211
                                        act = temp54 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the ISO spelling ajson wrote, and a plain date
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"DT":"2024-01-15","TM":"12:30:45","TS":"2024-01-15T12:30:45Z"},"1":{"DT":"20240115","TM":""}}}` )
                                                iv_name      = `MT_TAB` ).
    temp213 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp212>.
    sy-tabix = temp213.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp212>-dt ).
    temp215 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp214>.
    sy-tabix = temp215.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = <temp214>-tm ).
    temp217 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp216>.
    sy-tabix = temp217.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = <temp216>-ts ).
    temp219 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp218>.
    sy-tabix = temp219.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp218>-dt ).
    temp221 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp220>.
    sy-tabix = temp221.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp220>-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a cleared picker sends "" - the initial date/time, not eight blanks
    " (which is not IS INITIAL and which ajson shipped back as `    -  -  `)
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"DT":"","TM":""}}}` )
                                                iv_name      = `MT_TAB` ).
    temp223 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp222>.
    sy-tabix = temp223.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date_init
                                        act = <temp222>-dt ).
    temp225 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp224>.
    sy-tabix = temp225.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_time_init
                                        act = <temp224>-tm ).
    temp227 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp226>.
    sy-tabix = temp227.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp40 = boolc( <temp226>-dt IS INITIAL ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp40 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " an instant with a NEGATIVE offset is one ajson cannot read - it is a
    " refusal, not an initial timestamp assigned without a word: the old
    " value stands and the cell is traced
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"2024-01-15T12:30:45Z"}}}` )
                                                iv_name      = `MT_TAB` ).
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"2024-01-15T12:30:45-05:00"}}}` )
                                                iv_name      = `MT_TAB` ).
    temp229 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp228>.
    sy-tabix = temp229.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = <temp228>-ts ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    CLEAR lo_model->mt_skipped.

    " the initial timestamp as ajson writes it is the initial value, not a
    " refusal - it comes back untouched with every sibling edit
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"0000-00-00T00:00:00Z"}}}` )
                                                iv_name      = `MT_TAB` ).
    temp231 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp230>.
    sy-tabix = temp231.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp230>-ts ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a fraction a short TIMESTAMP cannot carry is cut off, not rounded:
    " rounded, .6 made second 60 - 20240115123060 is no timestamp at all
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"2024-01-15T12:30:59.6Z"}}}` )
                                                iv_name      = `MT_TAB` ).
    temp233 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp232>.
    sy-tabix = temp233.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts_cut
                                        act = <temp232>-ts ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " refused: the grouped thousands separator, text into a number - the
    " old value stands (on a system the failed conversion clears the target
    " first; the copy in delta_apply_field puts it back), the good cell in
    " the same delta lands, a field that is not in the delta is no finding
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"PRICE":"abc","NAME":"Laptop","NOT_A_COMPONENT":"x"},"1":{"PRICE":"1,250.00"}}}` )
                                                iv_name      = `MT_TAB` ).
    temp234 = '1250.00'.
    temp4 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp3>.
    sy-tabix = temp4.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp55 = <temp3>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp234
                                        act = temp55 ).
    temp236 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp235>.
    sy-tabix = temp236.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Laptop`
                                        act = <temp235>-name ).
    temp237 = '299.00'.
    temp6 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp5>.
    sy-tabix = temp6.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp56 = <temp5>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp237
                                        act = temp56 ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_model->mt_skipped ) ).

  ENDMETHOD.

  METHOD delta_trace.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA ls_skip TYPE /z2ui5/if_client=>ty_s_model_skip.
    FIELD-SYMBOLS <temp57> LIKE LINE OF lo_model->mt_skipped.
    DATA temp58 LIKE sy-tabix.
    FIELD-SYMBOLS <temp238> LIKE LINE OF lo_app->mt_tab.
    DATA temp239 LIKE sy-tabix.
    FIELD-SYMBOLS <temp59> LIKE LINE OF <temp238>-t_pos.
    DATA temp60 LIKE sy-tabix.
    FIELD-SYMBOLS <temp240> LIKE LINE OF lo_model->mt_skipped.
    DATA temp241 LIKE sy-tabix.
    lo_app = typed_app( ).
    lo_model = typed_model( lo_app ).

    " a top-level cell: name, row, field, the raw value, no parent
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"1":{"PRICE":"1,250.00"}}}` )
                                                iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp58 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp57>.
    sy-tabix = temp58.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_skip = <temp57>.
    cl_abap_unit_assert=>assert_equals( exp = `MT_TAB`
                                        act = ls_skip-name ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = ls_skip-row ).
    cl_abap_unit_assert=>assert_equals( exp = `PRICE`
                                        act = ls_skip-field ).
    cl_abap_unit_assert=>assert_equals( exp = `1,250.00`
                                        act = ls_skip-value ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = ls_skip-row_parent ).

    " a nested cell under the SECOND outer row: the path parent first, the
    " row inside the inner table, the outer record as row_parent
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"1":{"T_POS":{"__delta":{"0":{"QTY":"many"}}}}}}` )
                                                iv_name      = `MT_TAB` ).
    temp239 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp238>.
    sy-tabix = temp239.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp60 = sy-tabix.
    READ TABLE <temp238>-t_pos INDEX 1 ASSIGNING <temp59>.
    sy-tabix = temp60.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = <temp59>-qty ).
    temp241 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp240>.
    sy-tabix = temp241.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_skip = <temp240>.
    cl_abap_unit_assert=>assert_equals( exp = `MT_TAB-T_POS`
                                        act = ls_skip-name ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = ls_skip-row ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = ls_skip-row_parent ).
    cl_abap_unit_assert=>assert_equals( exp = `many`
                                        act = ls_skip-value ).

  ENDMETHOD.

  METHOD delta_sorted_applied.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA temp242 TYPE ltcl_app_typed=>ty_s_row.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp243 TYPE decfloat34.
    DATA temp61 TYPE decfloat34.
    FIELD-SYMBOLS <temp7> LIKE LINE OF lo_app->mt_sorted.
    DATA temp8 LIKE sy-tabix.
    FIELD-SYMBOLS <temp244> LIKE LINE OF lo_app->mt_sorted.
    DATA temp245 LIKE sy-tabix.
    DATA temp246 LIKE REF TO mo_app->mt_sorted.
    DATA temp247 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp248> LIKE LINE OF mo_app->mt_sorted.
    DATA temp249 LIKE sy-tabix.
    DATA temp250 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp251> LIKE LINE OF mo_app->mt_sorted.
    DATA temp252 LIKE sy-tabix.
    DATA temp253 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp254> LIKE LINE OF mo_app->mt_sorted.
    DATA temp255 LIKE sy-tabix.
    DATA lv_col2 TYPE i.
    lo_app = typed_app( ).
    CLEAR temp242.
    temp242-name = `Monitor`.
    temp242-price = '299.00'.
    INSERT temp242 INTO TABLE lo_app->mt_sorted.
    lo_model = typed_model( lo_app ).

    " a key and a non-key cell of the one row: written, the table re-sorted
    " by the new key (decided by RTTI: the ASSIGN to a standard-table field
    " symbol is a runtime error on a system)
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"PRICE":"1250.00","NAME":"Screen"}}}` )
                                                iv_name      = `MT_SORTED` ).
    temp243 = '1250.00'.
    temp8 = sy-tabix.
    READ TABLE lo_app->mt_sorted INDEX 1 ASSIGNING <temp7>.
    sy-tabix = temp8.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp61 = <temp7>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp243
                                        act = temp61 ).
    temp245 = sy-tabix.
    READ TABLE lo_app->mt_sorted INDEX 1 ASSIGNING <temp244>.
    sy-tabix = temp245.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Screen`
                                        act = <temp244>-name ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the fixture's sorted table, through the model path: a cell of the
    " first row in the order the model wrote it
    GET REFERENCE OF mo_app->mt_sorted INTO temp246.
bind( temp246 ).
    CREATE OBJECT temp247 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp247->main_json_to_attri( delta( `{"MT_SORTED":{"__delta":{"0":{"COL2":1}}}}` ) ).
    temp249 = sy-tabix.
    READ TABLE mo_app->mt_sorted INDEX 1 ASSIGNING <temp248>.
    sy-tabix = temp249.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = <temp248>-col2 ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

    " the key of the first row made the second row's: refused, traced, the
    " table as it was
    CREATE OBJECT temp250 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp250->main_json_to_attri( delta( `{"MT_SORTED":{"__delta":{"0":{"COL1":"y"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_app->mt_sorted ) ).
    temp252 = sy-tabix.
    READ TABLE mo_app->mt_sorted INDEX 1 ASSIGNING <temp251>.
    sy-tabix = temp252.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = <temp251>-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).

    " a refused cell next to the duplicate key is traced once, not once by
    " the cell and once more by the refused row
    CLEAR mo_model->mt_skipped.
    CREATE OBJECT temp253 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp253->main_json_to_attri(
        delta( `{"MT_SORTED":{"__delta":{"0":{"COL1":"y","COL2":"abc"}}}}` ) ).
    temp255 = sy-tabix.
    READ TABLE mo_app->mt_sorted INDEX 1 ASSIGNING <temp254>.
    sy-tabix = temp255.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = <temp254>-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_model->mt_skipped ) ).
    LOOP AT mo_model->mt_skipped TRANSPORTING NO FIELDS WHERE field = `COL2`. "#EC CI_SORTSEQ
      lv_col2 = lv_col2 + 1.
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lv_col2 ).

  ENDMETHOD.

  METHOD delta_row_past_end.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA ls_skip TYPE /z2ui5/if_client=>ty_s_model_skip.
    FIELD-SYMBOLS <temp62> LIKE LINE OF lo_model->mt_skipped.
    DATA temp63 LIKE sy-tabix.
    FIELD-SYMBOLS <temp256> LIKE LINE OF lo_app->mt_tab.
    DATA temp257 LIKE sy-tabix.
    FIELD-SYMBOLS <temp258> LIKE LINE OF lo_app->mt_tab.
    DATA temp259 LIKE sy-tabix.
    FIELD-SYMBOLS <temp64> LIKE LINE OF <temp258>-t_pos.
    DATA temp65 LIKE sy-tabix.
    FIELD-SYMBOLS <temp260> LIKE LINE OF lo_model->mt_skipped.
    DATA temp261 LIKE sy-tabix.
    lo_app = typed_app( ).
    lo_model = typed_model( lo_app ).

    " row index 5 of a two-row table: no row is appended, and every cell of
    " the row is traced like a sorted-table row - it must not vanish without
    " an entry while the browser keeps showing the edit
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"4":{"PRICE":"1.00","NAME":"Ghost"}}}` )
                                                iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_app->mt_tab ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_model->mt_skipped ) ).
    temp63 = sy-tabix.
    READ TABLE lo_model->mt_skipped WITH KEY field = `NAME` ASSIGNING <temp62>.
    sy-tabix = temp63.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_skip = <temp62>. "#EC CI_SORTSEQ
    cl_abap_unit_assert=>assert_equals( exp = `MT_TAB`
                                        act = ls_skip-name ).
    cl_abap_unit_assert=>assert_equals( exp = 5
                                        act = ls_skip-row ).
    cl_abap_unit_assert=>assert_equals( exp = `Ghost`
                                        act = ls_skip-value ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = ls_skip-row_parent ).

    " the same for a nested table: the inner index, the outer record as
    " row_parent, and the existing inner row untouched
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"1":{"T_POS":{"__delta":{"3":{"QTY":"7"}}}}}}` )
                                                iv_name      = `MT_TAB` ).
    temp257 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp256>.
    sy-tabix = temp257.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <temp256>-t_pos ) ).
    temp259 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp258>.
    sy-tabix = temp259.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp65 = sy-tabix.
    READ TABLE <temp258>-t_pos INDEX 1 ASSIGNING <temp64>.
    sy-tabix = temp65.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = <temp64>-qty ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp261 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp260>.
    sy-tabix = temp261.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_skip = <temp260>.
    cl_abap_unit_assert=>assert_equals( exp = `MT_TAB-T_POS`
                                        act = ls_skip-name ).
    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = ls_skip-row ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = ls_skip-row_parent ).
    cl_abap_unit_assert=>assert_equals( exp = `7`
                                        act = ls_skip-value ).

  ENDMETHOD.

  METHOD delta_struct_cell_whole.

    DATA lo_app TYPE REF TO ltcl_app_tree.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp262> LIKE LINE OF lo_app->mt_tree.
    DATA temp263 LIKE sy-tabix.
    FIELD-SYMBOLS <temp264> LIKE LINE OF lo_app->mt_tree.
    DATA temp265 LIKE sy-tabix.
    FIELD-SYMBOLS <temp266> LIKE LINE OF lo_app->mt_tree.
    DATA temp267 LIKE sy-tabix.
    FIELD-SYMBOLS <temp268> LIKE LINE OF lo_app->mt_tree.
    DATA temp269 LIKE sy-tabix.
    FIELD-SYMBOLS <temp270> LIKE LINE OF lo_app->mt_tree.
    DATA temp271 LIKE sy-tabix.
    FIELD-SYMBOLS <temp272> LIKE LINE OF lo_app->mt_tree.
    DATA temp273 LIKE sy-tabix.
    lo_app = tree_app( ).
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " what the client sends for an edit of /MT_TREE/0/S_ADR/CITY: the whole
    " structure, read from its current model - every component lands
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"S_ADR":{"CITY":"New Town","ZIP":"00000"}}}}` )
                                                iv_name      = `MT_TREE` ).
    temp263 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp262>.
    sy-tabix = temp263.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `New Town`
                                        act = <temp262>-s_adr-city ).
    temp265 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp264>.
    sy-tabix = temp265.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `00000`
                                        act = <temp264>-s_adr-zip ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a component the object leaves out is cleared, not kept: the cell is a
    " replace (see delta_apply_field). The client leaves out only what it
    " never received - an initial value under omit_initial - so for its own
    " requests the two readings agree; this pins which one the model takes
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"S_ADR":{"CITY":"Other Town"}}}}` )
                                                iv_name      = `MT_TREE` ).
    temp267 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp266>.
    sy-tabix = temp267.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Other Town`
                                        act = <temp266>-s_adr-city ).
    temp269 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp268>.
    sy-tabix = temp269.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp268>-s_adr-zip ).
    " the sibling cells of the row are no part of the structure
    temp271 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp270>.
    sy-tabix = temp271.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Manager`
                                        act = <temp270>-user ).
    temp273 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp272>.
    sy-tabix = temp273.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <temp272>-nodes ) ).

  ENDMETHOD.

  METHOD delta_kind_refused.

    " a cell whose column takes no value of the shape the wire carries is
    " traced and left alone, never assigned: a string into a REF TO data or
    " a scalar into a nested table is no class-based exception on a system
    " but a runtime error, so the skip has to be decided up front. The
    " reference cell needs no crafted request - ajson ships it as its plain
    " value, and an Input bound to it sends a string back
    DATA temp274 LIKE REF TO mo_app->mt_rows_ref.
    DATA lr_before TYPE REF TO string.
    FIELD-SYMBOLS <temp66> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp67 LIKE sy-tabix.
    DATA temp275 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp276> LIKE LINE OF mo_model->mt_skipped.
    DATA temp277 LIKE sy-tabix.
    FIELD-SYMBOLS <temp278> LIKE LINE OF mo_model->mt_skipped.
    DATA temp279 LIKE sy-tabix.
    FIELD-SYMBOLS <temp280> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp281 LIKE sy-tabix.
    DATA temp41 TYPE xsdboolean.
    FIELD-SYMBOLS <temp282> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp283 LIKE sy-tabix.
    DATA temp284 LIKE REF TO mo_app->mt_nested.
    DATA temp285 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp286> LIKE LINE OF mo_model->mt_skipped.
    DATA temp287 LIKE sy-tabix.
    FIELD-SYMBOLS <temp288> LIKE LINE OF mo_app->mt_nested.
    DATA temp289 LIKE sy-tabix.
    FIELD-SYMBOLS <temp290> LIKE LINE OF mo_app->mt_nested.
    DATA temp291 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mt_rows_ref INTO temp274.
bind( temp274 ).
    temp67 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp66>.
    sy-tabix = temp67.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    lr_before = <temp66>-r_elem.
    CREATE OBJECT temp275 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp275->main_json_to_attri( delta( `{"MT_ROWS_REF":{"__delta":{"0":{"R_ELEM":"x"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 1
                                                                         act = lines( mo_model->mt_skipped ) ).
    temp277 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp276>.
    sy-tabix = temp277.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `R_ELEM`
                                        act = <temp276>-field ).
    temp279 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp278>.
    sy-tabix = temp279.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = <temp278>-value ).
    temp281 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp280>.
    sy-tabix = temp281.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp41 = boolc( <temp280>-r_elem = lr_before ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp41 ).
    temp283 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp282>.
    sy-tabix = temp283.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `cell-ref`
                                        act = <temp282>-r_elem->* ).

    " a scalar into a nested table column, next to a digit-only key that
    " would address a component by position: the first is traced, the
    " second skipped, the row is untouched
    CLEAR mo_model->mt_skipped.
    GET REFERENCE OF mo_app->mt_nested INTO temp284.
bind( temp284 ).
    CREATE OBJECT temp285 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp285->main_json_to_attri( delta( `{"MT_NESTED":{"__delta":{"0":{"T_ITEMS":"x","0":"y"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 1
                                                                         act = lines( mo_model->mt_skipped ) ).
    temp287 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp286>.
    sy-tabix = temp287.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `T_ITEMS`
                                        act = <temp286>-field ).
    temp289 = sy-tabix.
    READ TABLE mo_app->mt_nested INDEX 1 ASSIGNING <temp288>.
    sy-tabix = temp289.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <temp288>-t_items ) ).
    temp291 = sy-tabix.
    READ TABLE mo_app->mt_nested INDEX 1 ASSIGNING <temp290>.
    sy-tabix = temp291.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `n1`
                                        act = <temp290>-id ).

  ENDMETHOD.

  METHOD delta_mass_edit.

    DATA lo_app TYPE REF TO ltcl_app_typed.
      DATA temp292 TYPE ltcl_app_typed=>ty_s_row.
      DATA temp68 TYPE ltcl_app_typed=>ty_t_pos.
      DATA temp69 LIKE LINE OF temp68.
      DATA temp70 TYPE ltcl_app_typed=>ty_t_pos_sorted.
      DATA temp71 LIKE LINE OF temp70.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_json TYPE string.
      FIELD-SYMBOLS <temp293> LIKE LINE OF lo_app->mt_tab.
      DATA temp294 LIKE sy-tabix.
    DATA temp295 TYPE decfloat34.
    DATA temp72 TYPE decfloat34.
    FIELD-SYMBOLS <temp9> LIKE LINE OF lo_app->mt_tab.
    DATA temp10 LIKE sy-tabix.
    DATA temp296 TYPE decfloat34.
    DATA temp73 TYPE decfloat34.
    FIELD-SYMBOLS <temp11> LIKE LINE OF lo_app->mt_tab.
    DATA temp12 LIKE sy-tabix.
    DATA temp297 TYPE decfloat34.
    DATA temp74 TYPE decfloat34.
    FIELD-SYMBOLS <temp13> LIKE LINE OF lo_app->mt_tab.
    DATA temp14 LIKE sy-tabix.
    FIELD-SYMBOLS <temp298> LIKE LINE OF lo_app->mt_tab.
    DATA temp299 LIKE sy-tabix.
    FIELD-SYMBOLS <temp75> LIKE LINE OF <temp298>-t_pos.
    DATA temp76 LIKE sy-tabix.
    FIELD-SYMBOLS <temp300> LIKE LINE OF lo_app->mt_tab.
    DATA temp301 LIKE sy-tabix.
    FIELD-SYMBOLS <temp77> LIKE LINE OF <temp300>-t_sorted.
    DATA temp78 LIKE sy-tabix.
    FIELD-SYMBOLS <temp302> LIKE LINE OF lo_app->mt_tab.
    DATA temp303 LIKE sy-tabix.
    FIELD-SYMBOLS <temp79> LIKE LINE OF <temp302>-t_pos.
    DATA temp80 LIKE sy-tabix.
    DATA temp42 TYPE xsdboolean.
    DATA temp6 LIKE sy-subrc.
    CREATE OBJECT lo_app TYPE ltcl_app_typed.
    DO 6 TIMES.
      CLEAR temp292.
      temp292-name = |row-{ sy-index }|.
      temp292-price = sy-index * 100.
      CLEAR temp68.
      temp69-qty = sy-index.
      INSERT temp69 INTO TABLE temp68.
      temp292-t_pos = temp68.
      CLEAR temp70.
      temp71-qty = 1.
      INSERT temp71 INTO TABLE temp70.
      temp292-t_sorted = temp70.
      INSERT temp292 INTO TABLE lo_app->mt_tab.
    ENDDO.
    lo_model = typed_model( lo_app ).

    " the select-all shape: one cell in every row - plus a price that does
    " not convert in the third, a nested standard-table cell under the
    " fourth and a nested SORTED table under the fifth
    lv_json = `{"__delta":{`.
    DO 6 TIMES.
      IF sy-index > 1.
        lv_json = |{ lv_json },|.
      ENDIF.
      lv_json = lv_json && |"{ sy-index - 1 }":\{"NAME":"edited-{ sy-index }"|.
      CASE sy-index.
        WHEN 3.
          lv_json = |{ lv_json },"PRICE":"1,250.00"|.
        WHEN 4.
          lv_json = |{ lv_json },"T_POS":\{"__delta":\{"0":\{"QTY":"9"\}\}\}|.
        WHEN 5.
          lv_json = |{ lv_json },"T_SORTED":\{"__delta":\{"0":\{"QTY":"5"\}\}\}|.
        WHEN OTHERS.
          lv_json = lv_json && |,"PRICE":"{ sy-index * 10 }.50"|.
      ENDCASE.
      lv_json = |{ lv_json }\}|.
    ENDDO.
    lv_json = |{ lv_json }\}\}|.

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( lv_json )
                                                iv_name      = `MT_TAB` ).

    " every name landed, the good prices too
    DO 6 TIMES.
      temp294 = sy-tabix.
      READ TABLE lo_app->mt_tab INDEX sy-index ASSIGNING <temp293>.
      sy-tabix = temp294.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = |edited-{ sy-index }|
                                          act = <temp293>-name ).
    ENDDO.
    temp295 = '10.50'.
    temp10 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp9>.
    sy-tabix = temp10.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp72 = <temp9>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp295
                                        act = temp72 ).
    temp296 = '60.50'.
    temp12 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 6 ASSIGNING <temp11>.
    sy-tabix = temp12.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp73 = <temp11>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp296
                                        act = temp73 ).
    " the refused price keeps its value - the good name in the SAME row was
    " written
    temp297 = '300'.
    temp14 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 3 ASSIGNING <temp13>.
    sy-tabix = temp14.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp74 = <temp13>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp297
                                        act = temp74 ).
    " the nested standard table took its cell, the nested sorted one too
    temp299 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 4 ASSIGNING <temp298>.
    sy-tabix = temp299.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp76 = sy-tabix.
    READ TABLE <temp298>-t_pos INDEX 1 ASSIGNING <temp75>.
    sy-tabix = temp76.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 9
                                        act = <temp75>-qty ).
    temp301 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 5 ASSIGNING <temp300>.
    sy-tabix = temp301.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp78 = sy-tabix.
    READ TABLE <temp300>-t_sorted INDEX 1 ASSIGNING <temp77>.
    sy-tabix = temp78.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 5
                                        act = <temp77>-qty ).
    " a cell the delta did not name is untouched, and no row came or went
    temp303 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp302>.
    sy-tabix = temp303.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp80 = sy-tabix.
    READ TABLE <temp302>-t_pos INDEX 1 ASSIGNING <temp79>.
    sy-tabix = temp80.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = <temp79>-qty ).
    cl_abap_unit_assert=>assert_equals( exp = 6
                                        act = lines( lo_app->mt_tab ) ).

    " exactly the one refusal is traced, naming its cell
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    READ TABLE lo_model->mt_skipped WITH KEY name = `MT_TAB` row = 3 field = `PRICE` value = `1,250.00` TRANSPORTING NO FIELDS.
    temp6 = sy-subrc.
    temp42 = boolc( temp6 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp42 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD whole_dates_round_trip.

    DATA lv_date TYPE d VALUE '20240229'.
    DATA lv_time TYPE t VALUE '235959'.
    " a whole hour on purpose: the transpiled runtime before 2.14.41 copies
    " one packed field into another through a JS double, so ajson's
    " TIMESTAMPL for 23:59:59 came back as 23:59:58.9986304 and its
    " to_timestamp refused the fraction - a gap of the JS runtime (a system
    " copies exactly), not of this class; abap-check section 4,
    " abaplint/transpiler#1962
    DATA lv_ts   TYPE timestamp VALUE '20240229120000'.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    FIELD-SYMBOLS <temp304> LIKE LINE OF lo_app->mt_tab.
    DATA temp305 LIKE sy-tabix.
    FIELD-SYMBOLS <temp306> LIKE LINE OF lo_app->mt_tab.
    DATA temp307 LIKE sy-tabix.
    FIELD-SYMBOLS <temp308> LIKE LINE OF lo_app->mt_tab.
    DATA temp309 LIKE sy-tabix.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp310 LIKE REF TO lo_app->mt_tab.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_out TYPE string.
    DATA temp81 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp311 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp82 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp312> LIKE LINE OF lo_app->mt_tab.
    DATA temp313 LIKE sy-tabix.
    FIELD-SYMBOLS <temp83> LIKE LINE OF lo_app->mt_tab.
    DATA temp84 LIKE sy-tabix.
    DATA temp43 TYPE xsdboolean.
    FIELD-SYMBOLS <temp314> LIKE LINE OF lo_app->mt_tab.
    DATA temp315 LIKE sy-tabix.
    FIELD-SYMBOLS <temp85> LIKE LINE OF lo_app->mt_tab.
    DATA temp86 LIKE sy-tabix.
    DATA temp44 TYPE xsdboolean.
    FIELD-SYMBOLS <temp316> LIKE LINE OF lo_app->mt_tab.
    DATA temp317 LIKE sy-tabix.
    FIELD-SYMBOLS <temp318> LIKE LINE OF lo_app->mt_tab.
    DATA temp319 LIKE sy-tabix.
    FIELD-SYMBOLS <temp320> LIKE LINE OF lo_app->mt_tab.
    DATA temp321 LIKE sy-tabix.
    FIELD-SYMBOLS <temp322> LIKE LINE OF lo_app->mt_tab.
    DATA temp323 LIKE sy-tabix.
    DATA temp324 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    lo_app = typed_app( ).
    " row 1 leaves all three initial, row 2 fills them
    temp305 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp304>.
    sy-tabix = temp305.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp304>-dt = lv_date.
    temp307 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp306>.
    sy-tabix = temp307.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp306>-tm = lv_time.
    temp309 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp308>.
    sy-tabix = temp309.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp308>-ts = lv_ts.
    lo_model = typed_model( lo_app ).
    GET REFERENCE OF lo_app->mt_tab INTO temp310.
lr_attri = lo_model->main_attri_search( temp310 ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_TAB`.
    CREATE OBJECT temp81 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_out = temp81->main_json_stringify( ).

    " the client sends the table back whole (a row added or removed on the
    " client replaces the delta with the array)
    CLEAR lo_app->mt_tab.
    temp311 ?= /z2ui5/cl_ui5_ajs=>parse( lv_out ).
    CREATE OBJECT temp82 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp82->main_json_to_attri( temp311 ).

    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_app->mt_tab ) ).
    temp313 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp312>.
    sy-tabix = temp313.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp84 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp83>.
    sy-tabix = temp84.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp43 = boolc( <temp312>-dt IS INITIAL ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp43
                                      msg = |an initial date came back as '{ <temp83>-dt }'| ).
    temp315 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp314>.
    sy-tabix = temp315.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp86 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp85>.
    sy-tabix = temp86.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp44 = boolc( <temp314>-tm IS INITIAL ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp44
                                      msg = |an initial time came back as '{ <temp85>-tm }'| ).
    temp317 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp316>.
    sy-tabix = temp317.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp316>-ts ).
    temp319 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp318>.
    sy-tabix = temp319.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp318>-dt ).
    temp321 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp320>.
    sy-tabix = temp321.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = <temp320>-tm ).
    temp323 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp322>.
    sy-tabix = temp323.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = <temp322>-ts ).
    " and the next render ships exactly what the first one did
    CREATE OBJECT temp324 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_out
                                        act = temp324->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD delta_null_clears.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    FIELD-SYMBOLS <temp325> LIKE LINE OF lo_app->mt_tab.
    DATA temp326 LIKE sy-tabix.
    FIELD-SYMBOLS <temp327> LIKE LINE OF lo_app->mt_tab.
    DATA temp328 LIKE sy-tabix.
    FIELD-SYMBOLS <temp329> LIKE LINE OF lo_app->mt_tab.
    DATA temp330 LIKE sy-tabix.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp331> LIKE LINE OF lo_app->mt_tab.
    DATA temp332 LIKE sy-tabix.
    FIELD-SYMBOLS <temp333> LIKE LINE OF lo_app->mt_tab.
    DATA temp334 LIKE sy-tabix.
    FIELD-SYMBOLS <temp335> LIKE LINE OF lo_app->mt_tab.
    DATA temp336 LIKE sy-tabix.
    FIELD-SYMBOLS <temp87> LIKE LINE OF lo_app->mt_tab.
    DATA temp88 LIKE sy-tabix.
    DATA temp45 TYPE xsdboolean.
    FIELD-SYMBOLS <temp337> LIKE LINE OF lo_app->mt_tab.
    DATA temp338 LIKE sy-tabix.
    FIELD-SYMBOLS <temp89> LIKE LINE OF lo_app->mt_tab.
    DATA temp90 LIKE sy-tabix.
    DATA temp46 TYPE xsdboolean.
    FIELD-SYMBOLS <temp339> LIKE LINE OF lo_app->mt_tab.
    DATA temp340 LIKE sy-tabix.
    FIELD-SYMBOLS <temp341> LIKE LINE OF lo_app->mt_tab.
    DATA temp342 LIKE sy-tabix.
    FIELD-SYMBOLS <temp343> LIKE LINE OF lo_app->mt_tab.
    DATA temp344 LIKE sy-tabix.
    lo_app = typed_app( ).
    temp326 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp325>.
    sy-tabix = temp326.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp325>-dt = '20240115'.
    temp328 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp327>.
    sy-tabix = temp328.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp327>-tm = '123045'.
    temp330 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp329>.
    sy-tabix = temp330.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp329>-ts = '20240115123045'.
    lo_model = typed_model( lo_app ).

    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"NAME":null,"PRICE":null,"DT":null,"TM":null,"TS":null}}}` )
        iv_name      = `MT_TAB` ).

    temp332 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp331>.
    sy-tabix = temp332.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp331>-name ).
    temp334 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp333>.
    sy-tabix = temp334.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp333>-price ).
    temp336 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp335>.
    sy-tabix = temp336.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp88 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp87>.
    sy-tabix = temp88.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp45 = boolc( <temp335>-dt IS INITIAL ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp45
                                      msg = |a null date became '{ <temp87>-dt }'| ).
    temp338 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp337>.
    sy-tabix = temp338.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp90 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp89>.
    sy-tabix = temp90.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp46 = boolc( <temp337>-tm IS INITIAL ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp46
                                      msg = |a null time became '{ <temp89>-tm }'| ).
    temp340 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp339>.
    sy-tabix = temp340.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp339>-ts ).
    " the other row and the nested table are not part of the delta
    temp342 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp341>.
    sy-tabix = temp342.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Monitor`
                                        act = <temp341>-name ).
    temp344 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp343>.
    sy-tabix = temp344.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <temp343>-t_pos ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_number_kinds.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_app TYPE REF TO ltcl_app_conv.
    DATA temp345 TYPE ltcl_app_conv=>ty_t_row.
    DATA temp346 LIKE LINE OF temp345.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp347 TYPE decfloat34.
    FIELD-SYMBOLS <temp91> LIKE LINE OF lo_app->mt_row.
    DATA temp92 LIKE sy-tabix.
    DATA temp348 TYPE string.
    FIELD-SYMBOLS <temp93> LIKE LINE OF lo_app->mt_row.
    DATA temp94 LIKE sy-tabix.
    DATA lv_big TYPE p LENGTH 16 DECIMALS 0.
    FIELD-SYMBOLS <temp349> LIKE LINE OF lo_app->mt_row.
    DATA temp350 LIKE sy-tabix.
    DATA temp351 TYPE decfloat34.
    DATA temp95 TYPE decfloat34.
    FIELD-SYMBOLS <temp15> LIKE LINE OF lo_app->mt_row.
    DATA temp16 LIKE sy-tabix.
    DATA temp352 TYPE decfloat34.
    DATA temp96 TYPE decfloat34.
    FIELD-SYMBOLS <temp17> LIKE LINE OF lo_app->mt_row.
    DATA temp18 LIKE sy-tabix.
    DATA temp353 TYPE decfloat34.
    DATA temp97 TYPE decfloat34.
    FIELD-SYMBOLS <temp19> LIKE LINE OF lo_app->mt_row.
    DATA temp20 LIKE sy-tabix.
    FIELD-SYMBOLS <temp354> LIKE LINE OF lo_app->mt_row.
    DATA temp355 LIKE sy-tabix.
    FIELD-SYMBOLS <temp356> LIKE LINE OF lo_app->mt_row.
    DATA temp357 LIKE sy-tabix.
    DATA temp358 TYPE string.
    FIELD-SYMBOLS <temp98> LIKE LINE OF lo_app->mt_row.
    DATA temp99 LIKE sy-tabix.
    FIELD-SYMBOLS <temp359> LIKE LINE OF lo_model->mt_skipped.
    DATA temp360 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_conv.
    CLEAR temp345.
    temp346-qty = 7.
    temp346-text = `seven`.
    INSERT temp346 INTO TABLE temp345.
    lo_app->mt_row = temp345.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " a JSON number and a JSON string carry the same text to the cell: the
    " raw text converts, no binary float sits in between (0.1 stays 0.1)
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DEC":0.1,"NUMC":"42","BIG":"9007199254740993","PRICE":-12.5}}}` )
        iv_name      = `MT_ROW` ).
    temp347 = '0.1'.
    temp92 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp91>.
    sy-tabix = temp92.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = temp347
                                        act = <temp91>-dec ).
    temp94 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp93>.
    sy-tabix = temp94.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp348 = <temp93>-numc.
    cl_abap_unit_assert=>assert_equals( exp = `00042`
                                        act = temp348 ).
    lv_big = 9007199254740992.
    lv_big = lv_big + 1.
    temp350 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp349>.
    sy-tabix = temp350.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_big
                                        act = <temp349>-big ).
    temp351 = '-12.5'.
    temp16 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp15>.
    sy-tabix = temp16.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp95 = <temp15>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp351
                                        act = temp95 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " more decimals than the packed cell has: rounded half away from zero,
    " as the text-to-packed conversion does it - not cut off, not refused
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"PRICE":"1.235"}}}` )
        iv_name      = `MT_ROW` ).
    temp352 = '1.24'.
    temp18 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp17>.
    sy-tabix = temp18.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp96 = <temp17>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp352
                                        act = temp96 ).
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"PRICE":"-1.235"}}}` )
        iv_name      = `MT_ROW` ).
    temp353 = '-1.24'.
    temp20 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp19>.
    sy-tabix = temp20.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp97 = <temp19>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp353
                                        act = temp97 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a boolean into a number column is a refusal, traced, the old value
    " kept; into a boolean column it is the flag; into a text column the
    " text of the flag
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"QTY":true,"FLAG":true,"TEXT":true}}}` )
        iv_name      = `MT_ROW` ).
    temp355 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp354>.
    sy-tabix = temp355.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = <temp354>-qty ).
    temp357 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp356>.
    sy-tabix = temp357.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = <temp356>-flag ).
    temp358 = abap_true.
    temp99 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp98>.
    sy-tabix = temp99.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = temp358
                                        act = <temp98>-text ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp360 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp359>.
    sy-tabix = temp360.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `QTY`
                                        act = <temp359>-field ).

  ENDMETHOD.

  METHOD delta_three_levels.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_app TYPE REF TO ltcl_app_deep3.
    DATA temp361 TYPE ltcl_app_deep3=>ty_t_top.
    DATA temp362 LIKE LINE OF temp361.
    DATA temp100 TYPE ltcl_app_deep3=>ty_t_mid.
    DATA temp101 LIKE LINE OF temp100.
    DATA temp21 TYPE ltcl_app_deep3=>ty_t_leaf.
    DATA temp22 LIKE LINE OF temp21.
    DATA temp23 TYPE ltcl_app_deep3=>ty_t_leaf.
    DATA temp24 LIKE LINE OF temp23.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp363> LIKE LINE OF lo_app->mt_top.
    DATA temp364 LIKE sy-tabix.
    FIELD-SYMBOLS <temp102> LIKE LINE OF <temp363>-t_mid.
    DATA temp103 LIKE sy-tabix.
    FIELD-SYMBOLS <temp25> LIKE LINE OF <temp102>-t_leaf.
    DATA temp26 LIKE sy-tabix.
    FIELD-SYMBOLS <temp365> LIKE LINE OF lo_app->mt_top.
    DATA temp366 LIKE sy-tabix.
    FIELD-SYMBOLS <temp104> LIKE LINE OF <temp365>-t_mid.
    DATA temp105 LIKE sy-tabix.
    FIELD-SYMBOLS <temp27> LIKE LINE OF <temp104>-t_leaf.
    DATA temp28 LIKE sy-tabix.
    FIELD-SYMBOLS <temp367> LIKE LINE OF lo_app->mt_top.
    DATA temp368 LIKE sy-tabix.
    FIELD-SYMBOLS <temp106> LIKE LINE OF <temp367>-t_mid.
    DATA temp107 LIKE sy-tabix.
    FIELD-SYMBOLS <temp29> LIKE LINE OF <temp106>-t_leaf.
    DATA temp30 LIKE sy-tabix.
    FIELD-SYMBOLS <temp369> LIKE LINE OF lo_app->mt_top.
    DATA temp370 LIKE sy-tabix.
    FIELD-SYMBOLS <temp108> LIKE LINE OF <temp369>-t_mid.
    DATA temp109 LIKE sy-tabix.
    FIELD-SYMBOLS <temp31> LIKE LINE OF <temp108>-t_leaf.
    DATA temp32 LIKE sy-tabix.
    FIELD-SYMBOLS <temp371> LIKE LINE OF lo_app->mt_top.
    DATA temp372 LIKE sy-tabix.
    FIELD-SYMBOLS <temp110> LIKE LINE OF <temp371>-t_mid.
    DATA temp111 LIKE sy-tabix.
    DATA ls_skip TYPE /z2ui5/if_client=>ty_s_model_skip.
    FIELD-SYMBOLS <temp112> LIKE LINE OF lo_model->mt_skipped.
    DATA temp113 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_deep3.
    CLEAR temp361.
    temp362-id = `T1`.
    CLEAR temp100.
    temp101-name = `M1`.
    CLEAR temp21.
    temp22-qty = 1.
    temp22-txt = `L1`.
    INSERT temp22 INTO TABLE temp21.
    temp101-t_leaf = temp21.
    INSERT temp101 INTO TABLE temp100.
    temp101-name = `M2`.
    CLEAR temp23.
    temp24-qty = 2.
    temp24-txt = `L2`.
    INSERT temp24 INTO TABLE temp23.
    temp24-qty = 3.
    temp24-txt = `L3`.
    INSERT temp24 INTO TABLE temp23.
    temp101-t_leaf = temp23.
    INSERT temp101 INTO TABLE temp100.
    temp362-t_mid = temp100.
    INSERT temp362 INTO TABLE temp361.
    lo_app->mt_top = temp361.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " row 1 / mid row 2 / leaf row 2: one cell lands, one is refused
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"T_MID":{"__delta":{"1":{"T_LEAF":{"__delta":{"1":{"TXT":"edited","QTY":"lots"}}}}}}}}}` )
        iv_name      = `MT_TOP` ).

    temp364 = sy-tabix.
    READ TABLE lo_app->mt_top INDEX 1 ASSIGNING <temp363>.
    sy-tabix = temp364.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp103 = sy-tabix.
    READ TABLE <temp363>-t_mid INDEX 2 ASSIGNING <temp102>.
    sy-tabix = temp103.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp26 = sy-tabix.
    READ TABLE <temp102>-t_leaf INDEX 2 ASSIGNING <temp25>.
    sy-tabix = temp26.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = <temp25>-txt ).
    temp366 = sy-tabix.
    READ TABLE lo_app->mt_top INDEX 1 ASSIGNING <temp365>.
    sy-tabix = temp366.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp105 = sy-tabix.
    READ TABLE <temp365>-t_mid INDEX 2 ASSIGNING <temp104>.
    sy-tabix = temp105.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp28 = sy-tabix.
    READ TABLE <temp104>-t_leaf INDEX 2 ASSIGNING <temp27>.
    sy-tabix = temp28.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = <temp27>-qty ).
    " nothing else moved
    temp368 = sy-tabix.
    READ TABLE lo_app->mt_top INDEX 1 ASSIGNING <temp367>.
    sy-tabix = temp368.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp107 = sy-tabix.
    READ TABLE <temp367>-t_mid INDEX 2 ASSIGNING <temp106>.
    sy-tabix = temp107.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp30 = sy-tabix.
    READ TABLE <temp106>-t_leaf INDEX 1 ASSIGNING <temp29>.
    sy-tabix = temp30.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `L2`
                                        act = <temp29>-txt ).
    temp370 = sy-tabix.
    READ TABLE lo_app->mt_top INDEX 1 ASSIGNING <temp369>.
    sy-tabix = temp370.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp109 = sy-tabix.
    READ TABLE <temp369>-t_mid INDEX 1 ASSIGNING <temp108>.
    sy-tabix = temp109.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp32 = sy-tabix.
    READ TABLE <temp108>-t_leaf INDEX 1 ASSIGNING <temp31>.
    sy-tabix = temp32.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `L1`
                                        act = <temp31>-txt ).
    temp372 = sy-tabix.
    READ TABLE lo_app->mt_top INDEX 1 ASSIGNING <temp371>.
    sy-tabix = temp372.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp111 = sy-tabix.
    READ TABLE <temp371>-t_mid INDEX 2 ASSIGNING <temp110>.
    sy-tabix = temp111.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <temp110>-t_leaf ) ).

    " the trace names the innermost table by its full path, its row, and
    " the row of the table it sits in (the immediate parent, not the top)
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp113 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp112>.
    sy-tabix = temp113.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_skip = <temp112>.
    cl_abap_unit_assert=>assert_equals( exp = `MT_TOP-T_MID-T_LEAF`
                                        act = ls_skip-name ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = ls_skip-row ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = ls_skip-row_parent ).
    cl_abap_unit_assert=>assert_equals( exp = `QTY`
                                        act = ls_skip-field ).
    cl_abap_unit_assert=>assert_equals( exp = `lots`
                                        act = ls_skip-value ).

  ENDMETHOD.

  METHOD whole_rows_replaced.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp373 LIKE REF TO lo_app->mt_tab.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp374 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp375> LIKE LINE OF lo_app->mt_tab.
    DATA temp376 LIKE sy-tabix.
    FIELD-SYMBOLS <temp377> LIKE LINE OF lo_app->mt_tab.
    DATA temp378 LIKE sy-tabix.
    FIELD-SYMBOLS <temp114> LIKE LINE OF <temp377>-t_pos.
    DATA temp115 LIKE sy-tabix.
    DATA temp379 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp380> LIKE LINE OF lo_app->mt_tab.
    DATA temp381 LIKE sy-tabix.
    FIELD-SYMBOLS <temp382> LIKE LINE OF lo_app->mt_tab.
    DATA temp383 LIKE sy-tabix.
    FIELD-SYMBOLS <temp384> LIKE LINE OF lo_app->mt_tab.
    DATA temp385 LIKE sy-tabix.
    FIELD-SYMBOLS <temp386> LIKE LINE OF lo_app->mt_tab.
    DATA temp387 LIKE sy-tabix.
    DATA temp388 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    lo_app = typed_app( ).
    lo_model = typed_model( lo_app ).
    GET REFERENCE OF lo_app->mt_tab INTO temp373.
lr_attri = lo_model->main_attri_search( temp373 ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_TAB`.

    " the client removed the first row: the array is the table now
    CREATE OBJECT temp374 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp374->main_json_to_attri( delta( `{"MT_TAB":[{"NAME":"Monitor","PRICE":"299.00","T_POS":[{"QTY":2}]}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 1
                                                                         act = lines( lo_app->mt_tab ) ).
    temp376 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp375>.
    sy-tabix = temp376.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Monitor`
                                        act = <temp375>-name ).
    temp378 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp377>.
    sy-tabix = temp378.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp115 = sy-tabix.
    READ TABLE <temp377>-t_pos INDEX 1 ASSIGNING <temp114>.
    sy-tabix = temp115.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = <temp114>-qty ).

    " the client added two rows, one with a nested table of its own
    CREATE OBJECT temp379 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp379->main_json_to_attri( delta( `{"MT_TAB":[{"NAME":"Monitor"},{"NAME":"Mouse","T_POS":[{"QTY":4},{"QTY":5}]},{"NAME":"Pad"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 3
                                                                         act = lines( lo_app->mt_tab ) ).
    temp381 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp380>.
    sy-tabix = temp381.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <temp380>-t_pos ) ).
    temp383 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 3 ASSIGNING <temp382>.
    sy-tabix = temp383.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Pad`
                                        act = <temp382>-name ).
    " a whole value is the whole row: what the array leaves out is initial
    temp385 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp384>.
    sy-tabix = temp385.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp384>-price ).
    temp387 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp386>.
    sy-tabix = temp387.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp386>-t_pos ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " and the empty array empties it
    CREATE OBJECT temp388 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp388->main_json_to_attri( delta( `{"MT_TAB":[]}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD date_time_text_refused.

    DATA lv_date TYPE d VALUE '20240115'.
    DATA lv_time TYPE t VALUE '123045'.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    FIELD-SYMBOLS <temp389> LIKE LINE OF lo_app->mt_tab.
    DATA temp390 LIKE sy-tabix.
    FIELD-SYMBOLS <temp391> LIKE LINE OF lo_app->mt_tab.
    DATA temp392 LIKE sy-tabix.
    FIELD-SYMBOLS <temp393> LIKE LINE OF lo_app->mt_tab.
    DATA temp394 LIKE sy-tabix.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp395> LIKE LINE OF lo_app->mt_tab.
    DATA temp396 LIKE sy-tabix.
    FIELD-SYMBOLS <temp397> LIKE LINE OF lo_app->mt_tab.
    DATA temp398 LIKE sy-tabix.
    FIELD-SYMBOLS <temp399> LIKE LINE OF lo_app->mt_tab.
    DATA temp400 LIKE sy-tabix.
    FIELD-SYMBOLS <temp401> LIKE LINE OF lo_app->mt_tab.
    DATA temp402 LIKE sy-tabix.
    DATA temp47 TYPE xsdboolean.
    DATA temp7 LIKE sy-subrc.
    DATA temp8 LIKE sy-subrc.
    DATA temp9 LIKE sy-tabix.
    DATA temp48 TYPE xsdboolean.
    DATA temp10 LIKE sy-subrc.
    DATA temp11 LIKE sy-subrc.
    DATA temp12 LIKE sy-tabix.
    DATA temp403 TYPE string.
    FIELD-SYMBOLS <temp116> LIKE LINE OF lo_app->mt_tab.
    DATA temp117 LIKE sy-tabix.
    DATA temp404 TYPE string.
    FIELD-SYMBOLS <temp118> LIKE LINE OF lo_app->mt_tab.
    DATA temp119 LIKE sy-tabix.
    DATA temp405 LIKE REF TO mo_app->mv_date.
    DATA temp406 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp407> LIKE LINE OF mo_model->mt_skipped.
    DATA temp408 LIKE sy-tabix.
    lo_app = typed_app( ).
    temp390 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp389>.
    sy-tabix = temp390.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp389>-dt = lv_date.
    temp392 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp391>.
    sy-tabix = temp392.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp391>-tm = lv_time.
    temp394 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp393>.
    sy-tabix = temp394.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp393>-dt = lv_date.
    lo_model = typed_model( lo_app ).

    " what a DatePicker / TimePicker without valueFormat writes: its display
    " format. Assigned as text, `15.01.2024` would become the date `15.01.20`
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"15.01.2024","TM":"12.30"},"1":{"DT":"Jan 15, 2024","NAME":"kept"}}}` )
        iv_name      = `MT_TAB` ).

    temp396 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp395>.
    sy-tabix = temp396.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp395>-dt ).
    temp398 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp397>.
    sy-tabix = temp398.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = <temp397>-tm ).
    temp400 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp399>.
    sy-tabix = temp400.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp399>-dt ).
    " the good cell of the same row still lands
    temp402 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp401>.
    sy-tabix = temp402.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `kept`
                                        act = <temp401>-name ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lo_model->mt_skipped ) ).
    temp8 = sy-subrc.
    temp9 = sy-tabix.
    READ TABLE lo_model->mt_skipped WITH KEY row = 1 field = `DT` value = `15.01.2024` TRANSPORTING NO FIELDS.
    temp7 = sy-subrc.
    sy-subrc = temp8.
    sy-tabix = temp9.
    temp47 = boolc( temp7 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp47 ). "#EC CI_SORTSEQ
    temp11 = sy-subrc.
    temp12 = sy-tabix.
    READ TABLE lo_model->mt_skipped WITH KEY row = 1 field = `TM` value = `12.30` TRANSPORTING NO FIELDS.
    temp10 = sy-subrc.
    sy-subrc = temp11.
    sy-tabix = temp12.
    temp48 = boolc( temp10 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp48 ). "#EC CI_SORTSEQ

    " the two spellings that ARE read keep working: ISO and plain digits
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"2024-02-29","TM":"235959"}}}` )
        iv_name      = `MT_TAB` ).
    temp117 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp116>.
    sy-tabix = temp117.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp403 = <temp116>-dt.
    cl_abap_unit_assert=>assert_equals( exp = `20240229`
                                        act = temp403 ).
    temp119 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp118>.
    sy-tabix = temp119.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp404 = <temp118>-tm.
    cl_abap_unit_assert=>assert_equals( exp = `235959`
                                        act = temp404 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the same rule for a bound scalar - the whole-value path shares it
    mo_app->mv_date = lv_date.
    GET REFERENCE OF mo_app->mv_date INTO temp405.
bind( temp405 ).
    CREATE OBJECT temp406 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp406->main_json_to_attri( delta( `{"MV_DATE":"15.01.2024"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = lv_date
                                                                         act = mo_app->mv_date ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).
    temp408 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp407>.
    sy-tabix = temp408.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MV_DATE`
                                        act = <temp407>-name ).

  ENDMETHOD.

  METHOD delta_on_structure.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_app TYPE REF TO ltcl_app_deep3.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp409> LIKE LINE OF lo_model->mt_skipped.
    DATA temp410 LIKE sy-tabix.
    FIELD-SYMBOLS <temp411> LIKE LINE OF lo_model->mt_skipped.
    DATA temp412 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_deep3.
    CLEAR lo_app->ms_head.
    lo_app->ms_head-qty = 1.
    lo_app->ms_head-txt = `head`.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TXT":"edited"}}}` )
                                                iv_name      = `MS_HEAD` ).

    cl_abap_unit_assert=>assert_equals( exp = `head`
                                        act = lo_app->ms_head-txt ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp410 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp409>.
    sy-tabix = temp410.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MS_HEAD`
                                        act = <temp409>-name ).
    temp412 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp411>.
    sy-tabix = temp412.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = <temp411>-value ).

  ENDMETHOD.

  METHOD special_chars_round_trip.

    " non-ASCII built at run time - the source stays 7-bit: a-umlaut, the
    " euro sign and an emoji outside the BMP (a surrogate pair in JSON)
    DATA lv_unicode TYPE string.
    DATA lv_text TYPE string.
    DATA lo_app TYPE REF TO ltcl_app_typed.
    FIELD-SYMBOLS <temp413> LIKE LINE OF lo_app->mt_tab.
    DATA temp414 LIKE sy-tabix.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp415 LIKE REF TO lo_app->mt_tab.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_out TYPE string.
    DATA temp120 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp416 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp121 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp417> LIKE LINE OF lo_app->mt_tab.
    DATA temp418 LIKE sy-tabix.
    DATA temp419 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA lv_exp TYPE string.
    FIELD-SYMBOLS <temp420> LIKE LINE OF lo_app->mt_tab.
    DATA temp421 LIKE sy-tabix.
    lv_unicode = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( `C3A4E282ACF09F9880` ).
    lv_text = |"double" 'single' \\\\ back\\slash / slash \{ brace \} </script>| &&
                 /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab &&
                 |{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }{ lv_unicode } trailing backslash \\|.

    lo_app = typed_app( ).
    temp414 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp413>.
    sy-tabix = temp414.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp413>-name = lv_text.
    lo_model = typed_model( lo_app ).
    GET REFERENCE OF lo_app->mt_tab INTO temp415.
lr_attri = lo_model->main_attri_search( temp415 ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_TAB`.
    CREATE OBJECT temp120 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_out = temp120->main_json_stringify( ).

    " whole: out and in again, unchanged
    CLEAR lo_app->mt_tab.
    temp416 ?= /z2ui5/cl_ui5_ajs=>parse( lv_out ).
    CREATE OBJECT temp121 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp121->main_json_to_attri( temp416 ).
    temp418 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp417>.
    sy-tabix = temp418.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_text
                                        act = <temp417>-name ).

    " a row delta carries the same characters in the JSON escapes a browser
    " writes - \" \\ \/ \t \r\n, and \u00e4 for the a-umlaut
    CREATE OBJECT temp419 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp419->main_json_to_attri( delta( `{"MT_TAB":{"__delta":{"1":{"NAME":"q\"b\\s\/t\tn\r\nu\u00e4"}}}}` ) ).
    lv_exp = |q"b\\s/t{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }| &&
                |n{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }| &&
                |u{ /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( `C3A4` ) }|.
    temp421 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp420>.
    sy-tabix = temp421.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = <temp420>-name ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD edge_model.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    CREATE OBJECT result EXPORTING attri = lr_attri app = io_app.

  ENDMETHOD.

  METHOD edge_bind.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    lr_attri = io_model->main_attri_search( ir_val ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = iv_name.

  ENDMETHOD.

  METHOD wide_fill.

    cs_wide-name       = `a`.
    cs_wide-changed_at = '20240115123045.1234567'.
    cs_wide-big        = '1234567890.123456789'.
    cs_wide-price      = '12.50'.
    " a float with every digit a double has: it IS one, and stays a number
    cs_wide-ratio      = 1 / 3.

  ENDMETHOD.

  METHOD whole_value_dates.

    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA temp422 TYPE ltcl_app_edge=>ty_t_line.
    DATA temp423 LIKE LINE OF temp422.
    DATA temp424 TYPE ltcl_app_edge=>ty_t_form.
    DATA temp425 LIKE LINE OF temp424.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp426 LIKE REF TO lo_app->ms_form.
    DATA temp427 LIKE REF TO lo_app->mt_line.
    DATA temp428 LIKE REF TO lo_app->mt_form.
    DATA temp429 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp430 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp431 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp432 TYPE string.
    DATA temp433 TYPE string.
    DATA temp434 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp435 TYPE string.
    DATA temp436 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp437> LIKE LINE OF lo_app->mt_line.
    DATA temp438 LIKE sy-tabix.
    DATA temp439 TYPE string.
    FIELD-SYMBOLS <temp122> LIKE LINE OF lo_app->mt_line.
    DATA temp123 LIKE sy-tabix.
    FIELD-SYMBOLS <temp440> LIKE LINE OF lo_app->mt_line.
    DATA temp441 LIKE sy-tabix.
    DATA temp442 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp443> LIKE LINE OF lo_app->mt_form.
    DATA temp444 LIKE sy-tabix.
    DATA temp445 TYPE string.
    FIELD-SYMBOLS <temp124> LIKE LINE OF lo_app->mt_form.
    DATA temp125 LIKE sy-tabix.
    FIELD-SYMBOLS <temp446> LIKE LINE OF lo_app->mt_form.
    DATA temp447 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    CLEAR lo_app->ms_form.
    lo_app->ms_form-name = `a`.
    lo_app->ms_form-dt = '20240115'.
    lo_app->ms_form-tm = '123000'.
    CLEAR temp422.
    temp423-id = 1.
    CLEAR temp423-s_form.
    temp423-s_form-name = `l1`.
    temp423-s_form-dt = '20240115'.
    temp423-s_form-tm = '123000'.
    INSERT temp423 INTO TABLE temp422.
    lo_app->mt_line = temp422.
    CLEAR temp424.
    temp425-name = `r1`.
    temp425-dt = '20240115'.
    INSERT temp425 INTO TABLE temp424.
    lo_app->mt_form = temp424.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->ms_form INTO temp426.
edge_bind( io_model = lo_model
               ir_val   = temp426
               iv_name  = `/MS_FORM` ).
    GET REFERENCE OF lo_app->mt_line INTO temp427.
edge_bind( io_model = lo_model
               ir_val   = temp427
               iv_name  = `/MT_LINE` ).
    GET REFERENCE OF lo_app->mt_form INTO temp428.
edge_bind( io_model = lo_model
               ir_val   = temp428
               iv_name  = `/MT_FORM` ).

    " an emptied date and time are initial: ajson ships an initial one as
    " "", and assigned as it comes that would be a date of blanks on a system
    CREATE OBJECT temp429 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp429->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"b","DT":"","TM":""}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `b`
                                                                         act = lo_app->ms_form-name ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-dt ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the blanks such a date goes out as come back initial - refusing them
    " would refuse the structure, and every later edit of it with them
    CREATE OBJECT temp430 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp430->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"c","DT":"    -  -  ","TM":"  :  :  "}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `c`
                                                                         act = lo_app->ms_form-name ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-dt ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " plain digits (valueFormat yyyyMMdd / HHmmss) read like the ISO form,
    " as a cell reads them
    CREATE OBJECT temp431 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp431->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"d","DT":"20240301","TM":"123000"}}` ) ).
    temp432 = lo_app->ms_form-dt.
    cl_abap_unit_assert=>assert_equals( exp                                  = `20240301`
                                                                         act = temp432 ).
    temp433 = lo_app->ms_form-tm.
    cl_abap_unit_assert=>assert_equals( exp = `123000`
                                        act = temp433 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a date that is none still refuses the value - traced, the old one kept
    CREATE OBJECT temp434 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp434->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"e","DT":"Jan 15, 2024"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `d`
                                                                         act = lo_app->ms_form-name ).
    temp435 = lo_app->ms_form-dt.
    cl_abap_unit_assert=>assert_equals( exp = `20240301`
                                        act = temp435 ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    CLEAR lo_model->mt_skipped.

    " the same for a structure cell of a row ...
    CREATE OBJECT temp436 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp436->main_json_to_attri(
        delta( `{"MT_LINE":{"__delta":{"0":{"S_FORM":{"NAME":"l2","DT":"20240302","TM":""}}}}}` ) ).
    temp438 = sy-tabix.
    READ TABLE lo_app->mt_line INDEX 1 ASSIGNING <temp437>.
    sy-tabix = temp438.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp                                  = `l2`
                                                                         act = <temp437>-s_form-name ).
    temp123 = sy-tabix.
    READ TABLE lo_app->mt_line INDEX 1 ASSIGNING <temp122>.
    sy-tabix = temp123.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp439 = <temp122>-s_form-dt.
    cl_abap_unit_assert=>assert_equals( exp = `20240302`
                                        act = temp439 ).
    temp441 = sy-tabix.
    READ TABLE lo_app->mt_line INDEX 1 ASSIGNING <temp440>.
    sy-tabix = temp441.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp440>-s_form-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " ... and for a whole table
    CREATE OBJECT temp442 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp442->main_json_to_attri(
        delta( `{"MT_FORM":[{"NAME":"r1","DT":""},{"NAME":"r2","DT":"20240102","TM":"  :  :  "}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 2
                                                                         act = lines( lo_app->mt_form ) ).
    temp444 = sy-tabix.
    READ TABLE lo_app->mt_form INDEX 1 ASSIGNING <temp443>.
    sy-tabix = temp444.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp443>-dt ).
    temp125 = sy-tabix.
    READ TABLE lo_app->mt_form INDEX 2 ASSIGNING <temp124>.
    sy-tabix = temp125.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp445 = <temp124>-dt.
    cl_abap_unit_assert=>assert_equals( exp = `20240102`
                                        act = temp445 ).
    temp447 = sy-tabix.
    READ TABLE lo_app->mt_form INDEX 2 ASSIGNING <temp446>.
    sy-tabix = temp447.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp446>-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD whole_value_refs_kept.

    FIELD-SYMBOLS <inner> TYPE any.
    DATA lr_inner TYPE REF TO string.
    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp448 LIKE REF TO lo_app->ms_withref.
    DATA temp449 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp450 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp49 TYPE xsdboolean.

    CREATE DATA lr_inner.
    lr_inner->* = `inner`.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    lo_app->ms_withref-name = `x`.
    lo_app->ms_withref-r = lr_inner.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->ms_withref INTO temp448.
edge_bind( io_model = lo_model
               ir_val   = temp448
               iv_name  = `/MS_WITHREF` ).

    " what the client sends back when NAME is edited: the whole structure,
    " the data reference as ajson wrote it - its target's value, under a
    " lower-case name - and the object reference as null
    CREATE OBJECT temp449 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp449->main_json_to_attri( delta( `{"MS_WITHREF":{"NAME":"edited","r":"typed","O":null}}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = lo_app->ms_withref-name ).
    cl_abap_unit_assert=>assert_bound( lo_app->ms_withref-r ).
    ASSIGN lo_app->ms_withref-r->* TO <inner>.
    cl_abap_unit_assert=>assert_equals( exp = `inner`
                                        act = <inner> ).
    cl_abap_unit_assert=>assert_not_bound( lo_app->ms_withref-o ).

    " a bound object reference stays what it was as well
    lo_app->ms_withref-o = lo_app.
    CREATE OBJECT temp450 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp450->main_json_to_attri( delta( `{"MS_WITHREF":{"NAME":"again","O":null}}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = `again`
                                        act = lo_app->ms_withref-name ).
    temp49 = boolc( lo_app->ms_withref-o = lo_app ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp49 ).
    cl_abap_unit_assert=>assert_bound( lo_app->ms_withref-r ).

  ENDMETHOD.

  METHOD delta_ref_rows.

    DATA lr_row  TYPE REF TO ltcl_app_edge=>ty_s_row.
    DATA lr_none TYPE REF TO ltcl_app_edge=>ty_s_row.
    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp451 LIKE REF TO lo_app->mt_refs.
    DATA temp452 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp453 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp50 TYPE xsdboolean.
    DATA temp13 LIKE sy-subrc.
    DATA temp51 TYPE xsdboolean.
    DATA temp14 LIKE sy-subrc.

    CREATE DATA lr_row.
    lr_row->name = `r1`.
    lr_row->qty  = 1.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    INSERT lr_row INTO TABLE lo_app->mt_refs.
    INSERT lr_none INTO TABLE lo_app->mt_refs.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->mt_refs INTO temp451.
edge_bind( io_model = lo_model
               ir_val   = temp451
               iv_name  = `/MT_REFS` ).

    " ajson writes the row a reference points to - that is what the client
    " edits, and where the cells go
    CREATE OBJECT temp452 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp452->main_json_to_attri( delta( `{"MT_REFS":{"__delta":{"0":{"NAME":"edited","QTY":7}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `edited`
                                                                         act = lr_row->name ).
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = lr_row->qty ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a refused cell keeps its old value and is traced, and so is every
    " cell of a row whose reference points nowhere
    CREATE OBJECT temp453 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp453->main_json_to_attri( delta( `{"MT_REFS":{"__delta":{"0":{"QTY":"seven"},"1":{"NAME":"lost"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 7
                                                                         act = lr_row->qty ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_model->mt_skipped ) ).
    READ TABLE lo_model->mt_skipped WITH KEY row = 1 field = `QTY` TRANSPORTING NO FIELDS.
    temp13 = sy-subrc.
    temp50 = boolc( temp13 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp50 ). "#EC CI_SORTSEQ
    READ TABLE lo_model->mt_skipped WITH KEY row = 2 field = `NAME` TRANSPORTING NO FIELDS.
    temp14 = sy-subrc.
    temp51 = boolc( temp14 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp51 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD wide_numbers_quoted.

    DATA lv_path TYPE string.

    " every wide value set from its text, never copied from another
    " field: the transpiled runtime copies a packed through a double
    " (abap-check, section 4), a system does not
    DATA lo_app TYPE REF TO ltcl_app_edge.
    FIELD-SYMBOLS <row> TYPE ltcl_app_edge=>ty_s_wide.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp454 LIKE REF TO lo_app->ms_wide-name.
    DATA temp455 LIKE REF TO lo_app->ms_wide-changed_at.
    DATA temp456 LIKE REF TO lo_app->ms_flat.
    DATA temp457 LIKE REF TO lo_app->mt_wide.
    DATA temp458 LIKE REF TO lo_app->ms_deep.
    DATA temp459 LIKE REF TO lo_app->mv_big.
    DATA lo_out TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp126 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp460 TYPE string_table.
    DATA lt_quoted LIKE temp460.
    DATA temp462 TYPE string_table.
    DATA lt_number LIKE temp462.
    DATA temp464 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    wide_fill( CHANGING cs_wide = lo_app->ms_wide ).
    wide_fill( CHANGING cs_wide = lo_app->ms_flat ).
    wide_fill( CHANGING cs_wide = lo_app->ms_deep-s_wide ).
    INSERT INITIAL LINE INTO TABLE lo_app->mt_wide ASSIGNING <row>.
    wide_fill( CHANGING cs_wide = <row> ).
    INSERT INITIAL LINE INTO TABLE lo_app->ms_deep-t_wide ASSIGNING <row>.
    wide_fill( CHANGING cs_wide = <row> ).
    lo_app->mv_big = '12.5'.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->ms_wide-name INTO temp454.
edge_bind( io_model = lo_model
               ir_val   = temp454
               iv_name  = `/MS_WIDE/NAME` ).
    GET REFERENCE OF lo_app->ms_wide-changed_at INTO temp455.
edge_bind( io_model = lo_model
               ir_val   = temp455
               iv_name  = `/MS_WIDE/CHANGED_AT` ).
    GET REFERENCE OF lo_app->ms_flat INTO temp456.
edge_bind( io_model = lo_model
               ir_val   = temp456
               iv_name  = `/MS_FLAT` ).
    GET REFERENCE OF lo_app->mt_wide INTO temp457.
edge_bind( io_model = lo_model
               ir_val   = temp457
               iv_name  = `/MT_WIDE` ).
    GET REFERENCE OF lo_app->ms_deep INTO temp458.
edge_bind( io_model = lo_model
               ir_val   = temp458
               iv_name  = `/MS_DEEP` ).
    GET REFERENCE OF lo_app->mv_big INTO temp459.
edge_bind( io_model = lo_model
               ir_val   = temp459
               iv_name  = `/MV_BIG` ).

    CREATE OBJECT temp126 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lo_out = delta( temp126->main_json_stringify( ) ).

    " a number a double rounds goes out as text - a component bound on its
    " own, a flat structure and the rows of a table (the fast road), a deep
    " value (the general road)
    CLEAR temp460.
    INSERT `/MS_WIDE/CHANGED_AT` INTO TABLE temp460.
    INSERT `/MS_FLAT/CHANGED_AT` INTO TABLE temp460.
    INSERT `/MT_WIDE/1/CHANGED_AT` INTO TABLE temp460.
    INSERT `/MS_DEEP/S_WIDE/CHANGED_AT` INTO TABLE temp460.
    INSERT `/MS_DEEP/T_WIDE/1/CHANGED_AT` INTO TABLE temp460.
    lt_quoted = temp460.
    LOOP AT lt_quoted INTO lv_path.
      cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-string
                                          act = lo_out->get_node_type( lv_path )
                                          msg = lv_path ).
      cl_abap_unit_assert=>assert_equals( exp = `20240115123045.1234567`
                                          act = lo_out->get_string( lv_path )
                                          msg = lv_path ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-string
                                        act = lo_out->get_node_type( `/MS_FLAT/BIG` ) ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-string
                                        act = lo_out->get_node_type( `/MS_DEEP/S_WIDE/BIG` ) ).

    " what a double holds stays a number: a price of 8 bytes, a short
    " decfloat, a float
    CLEAR temp462.
    INSERT `/MS_FLAT/PRICE` INTO TABLE temp462.
    INSERT `/MS_FLAT/RATIO` INTO TABLE temp462.
    INSERT `/MT_WIDE/1/PRICE` INTO TABLE temp462.
    INSERT `/MS_DEEP/S_WIDE/PRICE` INTO TABLE temp462.
    INSERT `/MS_DEEP/S_WIDE/RATIO` INTO TABLE temp462.
    INSERT `/MV_BIG` INTO TABLE temp462.
    lt_number = temp462.
    LOOP AT lt_number INTO lv_path.
      cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-number
                                          act = lo_out->get_node_type( lv_path )
                                          msg = lv_path ).
    ENDLOOP.

    " the edit of a sibling sends the text back as it came: nothing moves
    CREATE OBJECT temp464 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp464->main_json_to_attri( delta( `{"MS_WIDE":{"NAME":"b","CHANGED_AT":"20240115123045.1234567"},` &&
                                                                          `"MS_FLAT":{"NAME":"b","CHANGED_AT":"20240115123045.1234567",` &&
                                                                          `"PRICE":12.5,"RATIO":0.5}}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = lo_app->ms_wide-name ).
    cl_abap_unit_assert=>assert_equals( exp = `20240115123045.1234567`
                                        act = |{ lo_app->ms_wide-changed_at }| ).
    cl_abap_unit_assert=>assert_equals( exp = `20240115123045.1234567`
                                        act = |{ lo_app->ms_flat-changed_at }| ).

  ENDMETHOD.

  METHOD read_only_traced.

    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp465 LIKE REF TO lo_app->mv_ro.
    DATA temp466 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp52 TYPE xsdboolean.
    DATA temp15 LIKE sy-subrc.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->mv_ro INTO temp465.
edge_bind( io_model = lo_model
               ir_val   = temp465
               iv_name  = `/MV_RO` ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_model->check_attri_read_only( `MV_BIG` ) ).
    " the transpiled runtime's RTTI leaves is_read_only empty (and does not
    " protect the attribute either) - the rest is what a system checks
    IF lo_model->check_attri_read_only( `MV_RO` ) = abap_false.
      RETURN.
    ENDIF.

    CREATE OBJECT temp466 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp466->main_json_to_attri( delta( `{"MV_RO":"typed"}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_app->mv_ro ).
    READ TABLE lo_model->mt_skipped WITH KEY name = `MV_RO` TRANSPORTING NO FIELDS.
    temp15 = sy-subrc.
    temp52 = boolc( temp15 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp52 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD wide_numbers_hash_omit.

    DATA ls_wide TYPE ltcl_app_edge=>ty_s_wide.

    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp467 LIKE REF TO lo_app->mt_hash.
    DATA temp468 LIKE REF TO lo_app->ms_omit.
    DATA temp469 LIKE REF TO lo_app->ms_omit.
DATA lr_omit TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lo_out TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp127 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp470 TYPE string_table.
    DATA lt_quoted LIKE temp470.
    DATA lv_path LIKE LINE OF lt_quoted.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    wide_fill( CHANGING cs_wide = ls_wide ).
    INSERT ls_wide INTO TABLE lo_app->mt_hash.
    ls_wide-name = `b`.
    INSERT ls_wide INTO TABLE lo_app->mt_hash.
    wide_fill( CHANGING cs_wide = lo_app->ms_omit ).
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->mt_hash INTO temp467.
edge_bind( io_model = lo_model
               ir_val   = temp467
               iv_name  = `/MT_HASH` ).
    GET REFERENCE OF lo_app->ms_omit INTO temp468.
edge_bind( io_model = lo_model
               ir_val   = temp468
               iv_name  = `/MS_OMIT` ).
    GET REFERENCE OF lo_app->ms_omit INTO temp469.
lr_omit = lo_model->main_attri_search( temp469 ).
    CREATE OBJECT lr_omit->custom_filter TYPE ltcl_keep_all.

    CREATE OBJECT temp127 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lo_out = delta( temp127->main_json_stringify( ) ).

    CLEAR temp470.
    INSERT `/MT_HASH/1/CHANGED_AT` INTO TABLE temp470.
    INSERT `/MT_HASH/2/CHANGED_AT` INTO TABLE temp470.
    INSERT `/MS_OMIT/CHANGED_AT` INTO TABLE temp470.
    lt_quoted = temp470.
    LOOP AT lt_quoted INTO lv_path.
      cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-string
                                          act = lo_out->get_node_type( lv_path )
                                          msg = lv_path ).
      cl_abap_unit_assert=>assert_equals( exp = `20240115123045.1234567`
                                          act = lo_out->get_string( lv_path )
                                          msg = lv_path ).
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-number
                                        act = lo_out->get_node_type( `/MS_OMIT/PRICE` ) ).

  ENDMETHOD.

  METHOD delta_numc_refused.

    DATA lo_app TYPE REF TO ltcl_app_conv.
    DATA temp472 TYPE ltcl_app_conv=>ty_t_row.
    DATA temp473 LIKE LINE OF temp472.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp474 TYPE string_table.
    DATA lt_refused LIKE temp474.
    DATA lv_value LIKE LINE OF lt_refused.
      DATA temp476 TYPE string.
      FIELD-SYMBOLS <temp128> LIKE LINE OF lo_app->mt_row.
      DATA temp129 LIKE sy-tabix.
      FIELD-SYMBOLS <temp477> LIKE LINE OF lo_model->mt_skipped.
      DATA temp478 LIKE sy-tabix.
    DATA temp479 TYPE string.
    FIELD-SYMBOLS <temp130> LIKE LINE OF lo_app->mt_row.
    DATA temp131 LIKE sy-tabix.
    DATA temp480 TYPE string.
    FIELD-SYMBOLS <temp132> LIKE LINE OF lo_app->mt_row.
    DATA temp133 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_conv.
    CLEAR temp472.
    temp473-numc = '00042'.
    INSERT temp473 INTO TABLE temp472.
    lo_app->mt_row = temp472.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " a letter, a sign, a digit more than the field has places: assigned,
    " the first would lose the letter, the second keep the sign on the
    " transpiled runtime, the third lose its first digit - so each is
    " refused, the old value kept
    CLEAR temp474.
    INSERT `12a3` INTO TABLE temp474.
    INSERT `-5` INTO TABLE temp474.
    INSERT `123456` INTO TABLE temp474.
    lt_refused = temp474.
    LOOP AT lt_refused INTO lv_value.
      CLEAR lo_model->mt_skipped.
      model_in( lo_model )->delta_apply_to_table(
          io_val_front = delta( |\{"__delta":\{"0":\{"NUMC":"{ lv_value }"\}\}\}| )
          iv_name      = `MT_ROW` ).
      temp129 = sy-tabix.
      READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp128>.
      sy-tabix = temp129.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp476 = <temp128>-numc.
      cl_abap_unit_assert=>assert_equals( exp = `00042`
                                          act = temp476
                                          msg = lv_value ).
      temp478 = sy-tabix.
      READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp477>.
      sy-tabix = temp478.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = lv_value
                                          act = <temp477>-value ).
    ENDLOOP.

    " leading zeros are no digits of the value, and the emptied field is 0
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NUMC":"0000007"}}}` )
                                                iv_name      = `MT_ROW` ).
    temp131 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp130>.
    sy-tabix = temp131.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp479 = <temp130>-numc.
    cl_abap_unit_assert=>assert_equals( exp = `00007`
                                        act = temp479 ).
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NUMC":""}}}` )
                                                iv_name      = `MT_ROW` ).
    temp133 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp132>.
    sy-tabix = temp133.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp480 = <temp132>-numc.
    cl_abap_unit_assert=>assert_equals( exp = `00000`
                                        act = temp480 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.
ENDCLASS.


" ---------------------------------------------------------------------------
" 05 DRAFT - the state across the draft: save, restore, the next render
" ---------------------------------------------------------------------------
CLASS ltcl_05_draft DEFINITION INHERITING FROM ltcl_00_base FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    " the save detaches the generic references, the restore in place brings
    " them back - the roundtrip that is in flight goes on rendering
    METHODS save_restore_in_place    FOR TESTING RAISING cx_static_check.
    " the draft read into a NEW instance, and the render after that
    METHODS roundtrip_new_instance   FOR TESTING RAISING cx_static_check.
    METHODS second_roundtrip_clean   FOR TESTING RAISING cx_static_check.
    " the payload lives on the canonical row - also when that row is in the
    " nested object (sample 339 with the sort order turned around)
    METHODS payload_on_canonical_row FOR TESTING RAISING cx_static_check.
    " the payload travels as two documents, type and data - and a row in
    " the legacy shape (one combined document) is still restored
    METHODS payload_two_documents    FOR TESTING RAISING cx_static_check.
    METHODS payload_one_document_old FOR TESTING RAISING cx_static_check.
    " what does NOT survive, quietly
    METHODS dead_objects_stay_quiet  FOR TESTING RAISING cx_static_check.
    " what has to survive, loudly if it cannot
    METHODS broken_payload_bound_loud  FOR TESTING RAISING cx_static_check.
    METHODS broken_payload_unbound_ok  FOR TESTING RAISING cx_static_check.
    " the draft outlives the class
    METHODS attribute_gone_skipped   FOR TESTING RAISING cx_static_check.
    METHODS attribute_new_found      FOR TESTING RAISING cx_static_check.
    " the host swapped its sub-app's class (sample 338), before and after
    METHODS class_swap_before_load   FOR TESTING RAISING cx_static_check.
    METHODS class_swap_after_load    FOR TESTING RAISING cx_static_check.
    " what a bind carries survives: filter, json flag
    METHODS bind_options_survive     FOR TESTING RAISING cx_static_check.
    " values with markup survive both serializations
    METHODS markup_survives          FOR TESTING RAISING cx_static_check.
    " a cell binding on the restored instance (sample 332)
    METHODS cell_bind_after_restore  FOR TESTING RAISING cx_static_check.
    " the forms the samples never had: interface ref, table of objects
    METHODS interface_and_obj_table  FOR TESTING RAISING cx_static_check.
    " S13 - skipped in Node (CREATE DATA ... TYPE REF TO data)
    METHODS dref_chain_survives      FOR TESTING RAISING cx_static_check.
    " a legacy draft whose rows carry no type name loads, binds and saves
    " like a current one
    " the LIVE instance across two roundtrips, no draft read in between (a
    " sticky session): main( ) creates its references again - the same type,
    " and another one - and the next render, model and draft follow
    METHODS live_recreated_same_type   FOR TESTING RAISING cx_static_check.
    METHODS live_recreated_other_type  FOR TESTING RAISING cx_static_check.
    " a save that no main( ) preceded changes neither the rows nor the data
    METHODS save_without_main_is_noop  FOR TESTING RAISING cx_static_check.
    " a helper created late, holding a reference INTO the app: bound after
    " the fact it binds as the owner, and the save keeps it that way
    METHODS late_alias_survives_save   FOR TESTING RAISING cx_static_check.
    " a reference pointed at ANOTHER attribute between two roundtrips, and
    " one of three shared references pointed at a table of its own: the
    " draft follows the new targets, not the owners of the first pass
    METHODS alias_repointed_survives   FOR TESTING RAISING cx_static_check.
    " a reference the app CLEARed stays cleared across the draft - the
    " restore must not point it back at the owner its `->*` row still names
    METHODS alias_cleared_stays_cleared FOR TESTING RAISING cx_static_check.
    " a generic reference still INITIAL when the rows were dissolved, given
    " a table of its own later and never bound: its row has no `->*` child,
    " and the save still stores a payload for it - without one the detach
    " would leave the draft without the table
    METHODS late_table_survives_draft FOR TESTING RAISING cx_static_check.

    " the legacy payload shape: the S-RTTI descriptor graph and the data
    " in ONE asXML document. The framework only reads it
    " (z2ui5_cl_ui5_util_context=>xml_srtti_parse); the writer lives here,
    " with the one test that restores such a draft
    METHODS legacy_document
      IMPORTING
        data          TYPE any
      RETURNING
        VALUE(result) TYPE string.
ENDCLASS.


CLASS ltcl_05_draft IMPLEMENTATION.

  METHOD save_restore_in_place.
    DATA lv_before TYPE string.
    DATA temp134 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp481 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp482 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    bind_all( ).
    CREATE OBJECT temp134 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp134->main_json_stringify( ).

    CREATE OBJECT temp481 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp481->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_not_bound( act = mo_app->mr_handle_tab
                                           msg = `the save must detach the generic reference` ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mo_inner->mr_shared ).
    " EVERY data reference is detached, the typed ones too - S-RTTI carries
    " them all; typed attributes are not touched, asXML carries them
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_typed_tab ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_alias_tab ).
    cl_abap_unit_assert=>assert_equals( exp = `text`
                                        act = mo_app->mv_string ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_app->mt_std ) ).

    CREATE OBJECT temp482 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp482->main_attri_db_load( ).
    inv_all( lv_before ).

  ENDMETHOD.

  METHOD roundtrip_new_instance.

    FIELD-SYMBOLS <tab>    TYPE STANDARD TABLE.
    FIELD-SYMBOLS <nested> TYPE any.
    DATA lv_before TYPE string.
    DATA temp135 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    FIELD-SYMBOLS <temp483> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp484 LIKE sy-tabix.
    FIELD-SYMBOLS <temp485> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp486 LIKE sy-tabix.
    FIELD-SYMBOLS <temp487> LIKE LINE OF mo_app->mt_comp.
    DATA temp488 LIKE sy-tabix.

    bind_all( ).
    CREATE OBJECT temp135 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp135->main_json_stringify( ).

    roundtrip( ).
    inv_all( lv_before ).

    " the data behind the rows, not only the rows
    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).
    ASSIGN mo_app->ms_with_dref-r_tab->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <tab> ) ).
    cl_abap_unit_assert=>assert_equals( exp = `typed-elem`
                                        act = mo_app->mr_typed_elem->* ).
    cl_abap_unit_assert=>assert_equals( exp = `deeper`
                                        act = mo_app->mo_inner->mo_deeper->mv_inner ).
    cl_abap_unit_assert=>assert_equals( exp = `in-struc`
                                        act = mo_app->ms_with_oref-o_obj->mv_inner ).
    temp484 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp483>.
    sy-tabix = temp484.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `cell-ref`
                                        act = <temp483>-r_elem->* ).
    temp486 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp485>.
    sy-tabix = temp486.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `cell-obj`
                                        act = <temp485>-o_obj->mv_inner ).
    cl_abap_unit_assert=>assert_equals( exp = `protected`
                                        act = mo_app->get_protected( ) ).
    " the rows of the descriptor table survive, the descriptors they held do
    " not (an RTTI descriptor is not serializable), and neither is an error
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( mo_app->mt_comp ) ).
    temp488 = sy-tabix.
    READ TABLE mo_app->mt_comp INDEX 1 ASSIGNING <temp487>.
    sy-tabix = temp488.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_not_bound( <temp487>-type ).
    ASSIGN mo_app->mr_handle_nested->* TO <nested>.
    ASSIGN COMPONENT `T_ITEMS` OF STRUCTURE <nested> TO <tab>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).

  ENDMETHOD.

  METHOD second_roundtrip_clean.
    DATA lv_second TYPE string.
    DATA temp136 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_sel TYPE ltcl_app_shapes=>ty_s_row_sel.
    DATA lv_changed TYPE string.
    DATA temp137 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp53 TYPE xsdboolean.

    bind_all( ).
    roundtrip( ).
    CREATE OBJECT temp136 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_second = temp136->main_json_stringify( ).

    " the restored instance changes its data through the helper's reference
    " (sample 335) before the next draft; the change reaches the model of
    " the roundtrip after that, and the references stay one
    ASSIGN mo_app->mo_inner->mr_shared->* TO <tab>.
    ls_sel-col1 = `appended after the restore`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    CREATE OBJECT temp137 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_changed = temp137->main_json_stringify( ).
    cl_abap_unit_assert=>assert_differs( exp = lv_second
                                         act = lv_changed ).
    temp53 = boolc( lv_changed CS `"appended after the restore"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp53 ).

    roundtrip( ).
    inv_all( lv_changed ).
    ASSIGN mo_app->mr_shared_a->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).

  ENDMETHOD.

  METHOD payload_two_documents.
    DATA temp489 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp490 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    bind( mo_app->mr_shared_a ).
    CREATE OBJECT temp489 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp489->main_attri_db_save_srtti( ).

    " type and data on the canonical row, each a document of its own
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_type ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_A` )-srtti_type ).

    CREATE OBJECT temp490 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp490->main_attri_db_load( ).
    inv_identity_shared( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_B` )-srtti_type ).

  ENDMETHOD.

  METHOD payload_one_document_old.

    FIELD-SYMBOLS <val> TYPE any.
    DATA temp491 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_val TYPE REF TO data.
    DATA temp492 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    bind( mo_app->mr_shared_a ).
    CREATE OBJECT temp491 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp491->main_attri_db_save_srtti( ).

    " rewrite the row in the legacy shape: one combined document and no
    " type of its own
    lr_row = row_ref( `MR_SHARED_B` ).
    lr_val = /z2ui5/cl_ui5_util_context=>xml_srtti_parse_pair( iv_type = lr_row->srtti_type
                                                                    iv_data = lr_row->srtti_data ).
    ASSIGN lr_val->* TO <val>.
    lr_row->srtti_data = legacy_document( <val> ).
    CLEAR lr_row->srtti_type.

    CREATE OBJECT temp492 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp492->main_attri_db_load( ).
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_shared_a
                                       msg = `the one-document payload was not restored` ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_B` )-srtti_data ).
    inv_identity_shared( ).

  ENDMETHOD.

  METHOD legacy_document.

    DATA lo_srtti TYPE REF TO object.
    lo_srtti = /z2ui5/cl_ui5_util_context=>xml_srtti_descr( data ).
    CALL TRANSFORMATION id SOURCE srtti = lo_srtti dobj = data RESULT XML result.

  ENDMETHOD.

  METHOD payload_on_canonical_row.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA ls_row TYPE ltcl_shp_inner=>ty_s_row.
    DATA temp493 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp494 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lo_app TYPE REF TO ltcl_app_shared_last.
    DATA temp495 TYPE REF TO cl_abap_tabledescr.
    DATA lo_tab LIKE temp495.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA ls_bind TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_before TYPE string.
    DATA temp138 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp496 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    FIELD-SYMBOLS <temp497> LIKE LINE OF lr_attri->*.
    DATA temp498 LIKE sy-tabix.
    FIELD-SYMBOLS <temp499> LIKE LINE OF lr_attri->*.
    DATA temp500 LIKE sy-tabix.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp501 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp54 TYPE xsdboolean.
    DATA temp55 TYPE xsdboolean.
    DATA temp502 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    " the fixture's own shared table: the canonical row is MR_SHARED_B->*
    bind( mo_app->mr_shared_a ).
    CREATE OBJECT temp493 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp493->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MO_INNER->MR_SHARED` )-srtti_data ).
    CREATE OBJECT temp494 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp494->main_attri_db_load( ).
    inv_identity_shared( ).

    " and the app where the nested reference sorts LAST: the payload lives
    " on the nested object's row and the outer references are re-pointed
    " from there
    CREATE OBJECT lo_app TYPE ltcl_app_shared_last.
    CREATE OBJECT lo_app->mz_inner.
    temp495 ?= cl_abap_typedescr=>describe_by_data( lo_app->mz_inner->mt_own ).
    lo_tab = temp495.
    CREATE DATA lo_app->mr_table TYPE HANDLE lo_tab.
    ASSIGN lo_app->mr_table->* TO <tab>.
    ls_row-col1 = `shared`.
    INSERT ls_row INTO TABLE <tab>.
    lo_app->mr_table_tmp = lo_app->mr_table.
    lo_app->mz_inner->mr_shared = lo_app->mr_table.

    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.
    ls_bind = lo_model->main_attri_search( lo_app->mr_table ).
    ls_bind->bind = abap_true.
    ls_bind->name_client = `/MR_TABLE`.
    cl_abap_unit_assert=>assert_equals( exp = `MZ_INNER->MR_SHARED->*`
                                        act = ls_bind->name ).
    CREATE OBJECT temp138 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_before = temp138->main_json_stringify( ).

    CREATE OBJECT temp496 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp496->main_attri_db_save_srtti( ).
    temp498 = sy-tabix.
    READ TABLE lr_attri->* WITH KEY name = `MZ_INNER->MR_SHARED` ASSIGNING <temp497>.
    sy-tabix = temp498.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_not_initial( <temp497>-srtti_data ).
    temp500 = sy-tabix.
    READ TABLE lr_attri->* WITH KEY name = `MR_TABLE` ASSIGNING <temp499>.
    sy-tabix = temp500.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp499>-srtti_data ).

    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_app.
    CREATE OBJECT temp501 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp501->main_attri_db_load( ).

    temp54 = boolc( lo_app->mr_table = lo_app->mr_table_tmp ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp54 ).
    temp55 = boolc( lo_app->mr_table = lo_app->mz_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp55 ).
    CREATE OBJECT temp502 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp502->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD dead_objects_stay_quiet.
    DATA temp503 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    bind_all( ).
    roundtrip( ).

    " S15 - not serializable, so gone; and nothing raised on the way
    cl_abap_unit_assert=>assert_not_bound( mo_app->mo_dead ).
    " the row it left behind carries no descriptor and is skipped by the
    " search instead of dumping it
    cl_abap_unit_assert=>assert_not_bound( row( `MO_DEAD->MV_TEXT` )-o_typedescr ).
    GET REFERENCE OF mo_app->mv_string INTO temp503.
lr_attri = mo_model->main_attri_search( temp503 ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_STRING`
                                        act = lr_attri->name ).
    " a refresh drops the orphan rows for good
    mo_model->main_attri_refresh( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = row_exists( `MO_DEAD->MV_TEXT` ) ).

  ENDMETHOD.

  METHOD broken_payload_bound_loud.
    DATA temp504 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_payload TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
        DATA temp505 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp56 TYPE xsdboolean.
        DATA temp57 TYPE xsdboolean.

    " the payload of a BOUND table is not what S-RTTI wrote (a system
    " upgrade, a type change): the load says so - the alternative is an
    " app running on a cleared reference and a view that comes back empty
    bind( mo_app->mr_handle_tab ).
    CREATE OBJECT temp504 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp504->main_attri_db_save_srtti( ).
    lr_payload = row_ref( `MR_HANDLE_TAB` ).
    lr_payload->srtti_data = `this is not the serialized type`.

    TRY.
        CREATE OBJECT temp505 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
        temp505->main_attri_db_load( ).
        cl_abap_unit_assert=>fail( `a failed restore of BOUND data must not pass silently` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp56 = boolc( lx->get_text( ) CS `APP_STATE_RESTORE_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp56 ).
        temp57 = boolc( lx->get_text( ) CS `MR_HANDLE_TAB` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp57 ).
    ENDTRY.

  ENDMETHOD.

  METHOD broken_payload_unbound_ok.

    " nothing reads it, so it keeps the lenient treatment - the payload
    " stays on the row (only a SUCCESSFUL restore clears it), the reference
    " the save cleared stays unbound, everything else is restored
    DATA temp506 LIKE REF TO mo_app->mv_string.
    DATA temp507 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_broken TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp508 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    GET REFERENCE OF mo_app->mv_string INTO temp506.
bind( temp506 ).
    CREATE OBJECT temp507 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp507->main_attri_db_save_srtti( ).
    lr_broken = row_ref( `MR_ELEM` ).
    lr_broken->srtti_data = `this is not the serialized type`.

    CREATE OBJECT temp508 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp508->main_attri_db_load( ).

    cl_abap_unit_assert=>assert_not_initial( row( `MR_ELEM` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_handle_tab ).

  ENDMETHOD.

  METHOD attribute_gone_skipped.
    DATA lv_before TYPE string.
    DATA temp139 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp509 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp510 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp511 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp512 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp513 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp514 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    " the class lost an attribute since the draft was written: its rows are
    " skipped by every restore step, the rest comes back, and a bind on
    " what is left works
    bind_all( ).
    CREATE OBJECT temp139 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp139->main_json_stringify( ).
    CREATE OBJECT temp509 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp509->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( mo_app ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( mr_attri->* ).
    CLEAR mo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = mo_app ).
    CREATE DATA mr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = mr_attri->* ).
    " the rows of the attribute that is gone: a plain one, and a dref with
    " a payload nobody can put anywhere
    CLEAR temp510.
    temp510-name = `MV_GONE`.
    temp510-check_dissolved = abap_true.
    temp510-type_kind = row( `MV_STRING` )-type_kind.
    temp510-kind = row( `MV_STRING` )-kind.
    temp510-bind = abap_true.
    temp510-name_client = `/MV_GONE`.
    INSERT temp510 INTO TABLE mr_attri->*.
    CLEAR temp511.
    temp511-name = `MR_GONE`.
    temp511-check_dissolved = abap_true.
    temp511-type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
    temp511-srtti_data = `payload of a reference nobody has`.
    INSERT temp511 INTO TABLE mr_attri->*.
    CLEAR temp512.
    temp512-name = `MR_GONE->*`.
    temp512-name_parent = `MR_GONE`.
    temp512-check_dissolved = abap_true.
    temp512-type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
    temp512-name_ref = `MR_SHARED_B->*`.
    INSERT temp512 INTO TABLE mr_attri->*.

    model_renew( ).
    CREATE OBJECT temp513 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp513->main_attri_db_load( ).

    inv_identity_shared( ).
    inv_search_finds_bound( ).
    " the model is the old one - MV_GONE has no value to ship
    CREATE OBJECT temp514 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp514->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD attribute_new_found.
    DATA temp515 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp516 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp517 LIKE REF TO mo_app->mv_xstr.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    " the class gained an attribute since the draft was written: it has no
    " row yet, and the first bind on it finds it through a refresh - with
    " every earlier bind kept
    bind_all( ).
    CREATE OBJECT temp515 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp515->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( mo_app ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( mr_attri->* ).
    CLEAR mo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = mo_app ).
    CREATE DATA mr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = mr_attri->* ).
    DELETE mr_attri->* WHERE name = `MV_XSTR`.
    model_renew( ).
    CREATE OBJECT temp516 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp516->main_attri_db_load( ).

    GET REFERENCE OF mo_app->mv_xstr INTO temp517.
lr_attri = mo_model->main_attri_search( temp517 ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_XSTR`
                                        act = lr_attri->name ).
    inv_search_finds_bound( ).

  ENDMETHOD.

  METHOD class_swap_before_load.

    " roundtrip 1: the host renders sub-app A and binds A's table
    DATA lo_host TYPE REF TO ltcl_app_host.
    DATA lo_a TYPE REF TO ltcl_shp_sub_a.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp518 LIKE REF TO lo_host->mv_selectedkey.
DATA ls_bind TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp519 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA lo_b TYPE REF TO ltcl_shp_sub_b.
    DATA temp520 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    FIELD-SYMBOLS <temp521> LIKE LINE OF lr_attri->*.
    DATA temp522 LIKE sy-tabix.
    DATA temp523 LIKE REF TO lo_host->mv_selectedkey.
    DATA temp58 TYPE xsdboolean.
    DATA temp16 LIKE sy-subrc.
    CREATE OBJECT lo_host TYPE ltcl_app_host.
    CREATE OBJECT lo_a TYPE ltcl_shp_sub_a.
    CREATE OBJECT lo_a->mo_layout.
    lo_a->fill( ).
    lo_host->mo_app = lo_a.
    lo_host->mv_selectedkey = `1`.

    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_host.
    GET REFERENCE OF lo_host->mv_selectedkey INTO temp518.
ls_bind = lo_model->main_attri_search( temp518 ).
    ls_bind->bind = abap_true.
    ls_bind->name_client = `/MV_SELECTEDKEY`.
    ls_bind = lo_model->main_attri_search( lo_a->mt_table ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_APP->MT_TABLE->*`
                                        act = ls_bind->name ).
    ls_bind->bind = abap_true.
    ls_bind->name_client = `/MO_APP_MT_TABLE`.

    " roundtrip 2: the host holds sub-app B, whose attributes have OTHER
    " names, when the draft is restored. The rows of A resolve to nothing
    " and keep no descriptor - the restore must not raise over them
    CREATE OBJECT temp519 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp519->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_host ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_host ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_b TYPE ltcl_shp_sub_b.
    CREATE OBJECT lo_b->mo_lay.
    lo_b->fill( ).
    lo_host->mo_app = lo_b.
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_host.
    CREATE OBJECT temp520 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp520->main_attri_db_load( ).
    temp522 = sy-tabix.
    READ TABLE lr_attri->* WITH KEY name = `MO_APP->MO_LAYOUT->MV_INNER` ASSIGNING <temp521>.
    sy-tabix = temp522.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_not_bound( <temp521>-o_typedescr ).

    " the host's own bind first - it walks the A rows of its own kind and
    " must not dump on the first one without a descriptor
    GET REFERENCE OF lo_host->mv_selectedkey INTO temp523.
ls_bind = lo_model->main_attri_search( temp523 ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_SELECTEDKEY`
                                        act = ls_bind->name ).
    " then B's table: not in mt_attri, so the search refreshes and finds it
    ls_bind = lo_model->main_attri_search( lo_b->mt_data ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_APP->MT_DATA->*`
                                        act = ls_bind->name ).
    " the refresh dropped A's rows - nothing of the old class lingers
    READ TABLE lr_attri->* WITH KEY name = `MO_APP->MT_TABLE->*` TRANSPORTING NO FIELDS.
    temp16 = sy-subrc.
    temp58 = boolc( temp16 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp58 ).

  ENDMETHOD.

  METHOD class_swap_after_load.

    " the same switch AFTER the restore (the sample's own order: restore,
    " then the tab event creates B), and the draft roundtrip that follows
    DATA lo_host TYPE REF TO ltcl_app_host.
    DATA lo_a TYPE REF TO ltcl_shp_sub_a.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA ls_bind TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp524 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp525 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lo_b TYPE REF TO ltcl_shp_sub_b.
    DATA lv_before TYPE string.
    DATA temp140 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp59 TYPE xsdboolean.
    DATA temp526 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp527 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp528 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lo_b_restored TYPE REF TO ltcl_shp_sub_b.
    DATA temp60 TYPE xsdboolean.
    CREATE OBJECT lo_host TYPE ltcl_app_host.
    CREATE OBJECT lo_a TYPE ltcl_shp_sub_a.
    CREATE OBJECT lo_a->mo_layout.
    lo_a->fill( ).
    lo_host->mo_app = lo_a.

    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_host.
    ls_bind = lo_model->main_attri_search( lo_a->mt_table ).
    ls_bind->bind = abap_true.
    ls_bind->name_client = `/MO_APP_MT_TABLE`.

    CREATE OBJECT temp524 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp524->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_host ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_host ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_host.
    CREATE OBJECT temp525 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp525->main_attri_db_load( ).

    CREATE OBJECT lo_b TYPE ltcl_shp_sub_b.
    CREATE OBJECT lo_b->mo_lay.
    lo_b->fill( ).
    lo_host->mo_app = lo_b.
    ls_bind = lo_model->main_attri_search( lo_b->mt_data ).
    ls_bind->bind = abap_true.
    ls_bind->name_client = `/MO_APP_MT_DATA`.
    CREATE OBJECT temp140 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_before = temp140->main_json_stringify( ).
    temp59 = boolc( lv_before CS `"MO_APP_MT_DATA"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp59 ).

    CREATE OBJECT temp526 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp526->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_host ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_host ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_host.
    CREATE OBJECT temp527 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp527->main_attri_db_load( ).

    CREATE OBJECT temp528 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp528->main_json_stringify( ) ).
    lo_b_restored ?= lo_host->mo_app.
    cl_abap_unit_assert=>assert_bound( lo_b_restored->mt_data ).
    temp60 = boolc( lo_b_restored->mt_data = lo_b_restored->mo_lay->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp60 ).
    ls_bind = lo_model->main_attri_search( lo_b_restored->mt_data ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_APP->MT_DATA->*`
                                        act = ls_bind->name ).

  ENDMETHOD.

  METHOD bind_options_survive.
    DATA temp529 LIKE REF TO mo_app->ms_flat.
DATA lr_flat TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp530 LIKE REF TO mo_app->mv_string.
DATA lr_json TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_before TYPE string.
    DATA temp141 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp61 TYPE xsdboolean.
    DATA temp62 TYPE xsdboolean.
    DATA temp531 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    " the filter and the json flag travel in mt_attri - a filter class that
    " is not serializable is refused at bind time (srv_bind)
    CLEAR mo_app->ms_flat-col1.
    GET REFERENCE OF mo_app->ms_flat INTO temp529.
lr_flat = bind( temp529 ).
    CREATE OBJECT lr_flat->custom_filter TYPE ltcl_shp_filter.
    mo_app->mv_string = `{"sap.app":{"type":"card"}}`.
    GET REFERENCE OF mo_app->mv_string INTO temp530.
lr_json = bind( temp530 ).
    lr_json->check_json = abap_true.
    CREATE OBJECT temp141 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp141->main_json_stringify( ).
    temp61 = boolc( lv_before CS `"COL2"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp61 ).
    temp62 = boolc( lv_before CS `"COL1"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp62 ).

    roundtrip( ).

    cl_abap_unit_assert=>assert_bound( row( `MS_FLAT` )-custom_filter ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MV_STRING` )-check_json ).
    CREATE OBJECT temp531 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp531->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD markup_survives.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_sel TYPE ltcl_app_shapes=>ty_s_row_sel.
    DATA temp532 LIKE REF TO mo_app->mv_markup.
    DATA lv_before TYPE string.
    DATA temp142 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lv_markup LIKE mo_app->mv_markup.

    " markup in a typed attribute (asXML) and in a cell of the runtime-built
    " table (S-RTTI inside asXML) - both serializations escape and unescape
    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    ls_sel-col1 = mo_app->mv_markup.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    GET REFERENCE OF mo_app->mv_markup INTO temp532.
bind( temp532 ).
    bind( mo_app->mr_handle_tab ).
    CREATE OBJECT temp142 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp142->main_json_stringify( ).
    lv_markup = mo_app->mv_markup.

    roundtrip( ).

    cl_abap_unit_assert=>assert_equals( exp = lv_markup
                                        act = mo_app->mv_markup ).
    inv_json_unchanged( lv_before ).

  ENDMETHOD.

  METHOD cell_bind_after_restore.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lo_bind TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    FIELD-SYMBOLS <temp533> TYPE ltcl_shp_inner=>ty_s_row.
DATA lr_row LIKE REF TO <temp533>.
    DATA temp534 LIKE REF TO mo_app->mo_inner->mt_own.
DATA temp143 LIKE REF TO lr_row->col1.
DATA temp33 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
DATA lv_path TYPE string.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA temp63 TYPE xsdboolean.
    FIELD-SYMBOLS <cell> TYPE any.
    DATA temp535 TYPE REF TO data.
DATA temp144 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp64 TYPE xsdboolean.

    bind_all( ).
    roundtrip( ).

    " the binder works on the container: the restored app and the restored
    " attribute table, exactly what the next render's _bind( ) sees
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app   = mo_app.
    lo_cont->mt_attri = mr_attri.
    CREATE OBJECT lo_bind TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = lo_cont.

    " row 1 of the helper's own table, the layout row of sample 332
    READ TABLE mo_app->mo_inner->mt_own INDEX 1 ASSIGNING <temp533>.
IF sy-subrc <> 0.
  ASSERT 1 = 0.
ENDIF.
GET REFERENCE OF <temp533> INTO lr_row.
    GET REFERENCE OF mo_app->mo_inner->mt_own INTO temp534.
GET REFERENCE OF lr_row->col1 INTO temp143.
CLEAR temp33.
temp33-tab = temp534.
temp33-tab_index = 1.
lv_path = lo_bind->main( val    = temp143
                                   config = temp33 ).
    cl_abap_unit_assert=>assert_equals( exp = `{/MO_INNER_MT_OWN/0/COL1}`
                                        act = lv_path ).

    " ...and a cell of the runtime-built table behind the generic reference
    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    READ TABLE <tab> INDEX 2 ASSIGNING <row>.
    temp63 = boolc( <row> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp63 ).
    ASSIGN COMPONENT `COL1` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
GET REFERENCE OF <cell> INTO temp535.
CLEAR temp144.
temp144-tab = mo_app->mr_handle_tab.
temp144-tab_index = 2.
lv_path = lo_bind->main( val    = temp535
                             config = temp144 ).
    temp64 = boolc( lv_path CP `{/*/1/COL1}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp64
                                      msg = |cell path after restore: { lv_path }| ).

  ENDMETHOD.

  METHOD interface_and_obj_table.

    DATA lo_other TYPE REF TO ltcl_app_shapes.
    DATA temp536 LIKE REF TO lo_other->mv_string.
    DATA temp537 LIKE REF TO mo_app->mv_string.
    DATA lv_before TYPE string.
    DATA temp145 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lo_restored TYPE REF TO ltcl_app_shapes.
    FIELD-SYMBOLS <temp538> LIKE LINE OF mo_app->mt_apps.
    DATA temp539 LIKE sy-tabix.
    CREATE OBJECT lo_other TYPE ltcl_app_shapes.
    lo_other->mv_string = `other`.
    mo_app->mi_app = lo_other.
    GET REFERENCE OF lo_other->mv_string INTO temp536.
bind( temp536 ).
    GET REFERENCE OF mo_app->mv_string INTO temp537.
bind( temp537 ).
    CREATE OBJECT temp145 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp145->main_json_stringify( ).

    roundtrip( ).

    " S28 - the interface-typed reference and the instance behind it
    lo_restored ?= mo_app->mi_app.
    cl_abap_unit_assert=>assert_equals( exp = `other`
                                        act = lo_restored->mv_string ).
    " S29 - the table of objects, row by row
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_app->mt_apps ) ).
    temp539 = sy-tabix.
    READ TABLE mo_app->mt_apps INDEX 1 ASSIGNING <temp538>.
    sy-tabix = temp539.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `in-table`
                                        act = <temp538>->mv_inner ).
    inv_json_unchanged( lv_before ).
    inv_search_finds_bound( ).

  ENDMETHOD.

  METHOD dref_chain_survives.

    FIELD-SYMBOLS <inner> TYPE REF TO data.
    FIELD-SYMBOLS <elem>  TYPE any.

    " S13 - the value behind mr_ref_ref->*->* is data like any other; the
    " dref save cleared the outer reference and never restored it
    CREATE DATA mo_app->mr_ref_ref TYPE REF TO data.
    ASSIGN mo_app->mr_ref_ref->* TO <inner>.
    CREATE DATA <inner> TYPE string.
    ASSIGN <inner>->* TO <elem>.
    <elem> = `ref-ref`.

    bind( <inner> ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MR_REF_REF->*->*` ) ).
    roundtrip( ).

    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_ref_ref
                                       msg = `S13: the outer reference was lost` ).
    ASSIGN mo_app->mr_ref_ref->* TO <inner>.
    cl_abap_unit_assert=>assert_bound( act = <inner>
                                       msg = `S13: the inner reference was lost` ).
    ASSIGN <inner>->* TO <elem>.
    cl_abap_unit_assert=>assert_equals( exp = `ref-ref`
                                        act = <elem> ).
    inv_search_finds_bound( ).

  ENDMETHOD.


  METHOD alias_cleared_stays_cleared.
    DATA temp540 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp541 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp542 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp543 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    " roundtrip 1: the alias into mt_std, as the fixture has it
    bind_all( ).
    CREATE OBJECT temp540 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp540->main_attri_db_save_srtti( ).
    CREATE OBJECT temp541 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp541->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MR_ALIAS_TAB->*` )-name_ref ).

    " main( ) of roundtrip 2: the app lets go of the alias
    CLEAR mo_app->mr_alias_tab.

    " the save drops the alias the child row carried - nothing to re-point
    CREATE OBJECT temp542 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp542->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_ALIAS_TAB->*` )-name_ref ).
    CREATE OBJECT temp543 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp543->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_alias_tab ).

    " ...and the draft read into a new instance keeps it cleared
    roundtrip( ).
    cl_abap_unit_assert=>assert_not_bound( act = mo_app->mr_alias_tab
                                           msg = `the restore pointed the cleared alias at its old owner again` ).

  ENDMETHOD.

  METHOD late_table_survives_draft.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA ls_row TYPE ltcl_app_shapes=>ty_s_row.
    DATA lt_exp TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp544 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp545 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp546 TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp547 LIKE LINE OF temp546.

    " roundtrip 1: the reference is INITIAL when the rows are dissolved
    CLEAR mo_app->mr_alias_tab.
    bind_all( ).
    CREATE OBJECT temp544 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp544->main_attri_db_save_srtti( ).
    CREATE OBJECT temp545 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp545->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = row_exists( `MR_ALIAS_TAB->*` ) ).

    " main( ) of roundtrip 2: a table of its own, which nothing binds - so
    " nothing dissolves the reference again
    CREATE DATA mo_app->mr_alias_tab LIKE mo_app->mt_std.
    ASSIGN mo_app->mr_alias_tab->* TO <tab>.
    ls_row-col1 = `late`.
    ls_row-col2 = 7.
    INSERT ls_row INTO TABLE <tab>.

    " the draft read into a new instance carries the table
    roundtrip( ).
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_alias_tab
                                       msg = `the table was lost from the draft` ).
    ASSIGN mo_app->mr_alias_tab->* TO <tab>.
    CLEAR temp546.
    temp547-col1 = `late`.
    temp547-col2 = 7.
    INSERT temp547 INTO TABLE temp546.
    lt_exp = temp546.
    cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = <tab> ).

  ENDMETHOD.

  METHOD alias_repointed_survives.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_sel TYPE ltcl_app_shapes=>ty_s_row_sel.
    DATA lr_own TYPE REF TO data.
    DATA temp548 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp549 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp550 TYPE REF TO cl_abap_tabledescr.
    DATA lo_tab LIKE temp550.
    DATA lr_alias TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_own_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_changed TYPE string.
    DATA temp146 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp65 TYPE xsdboolean.
    DATA temp551 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp552 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_own_tab LIKE REF TO mo_app->mo_inner->mt_own.
    DATA temp66 TYPE xsdboolean.
    DATA temp67 TYPE xsdboolean.
    DATA temp68 TYPE xsdboolean.

    " roundtrip 1: the alias into mt_std, the shared trio, as the fixture
    " has them
    bind_all( ).
    CREATE OBJECT temp548 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp548->main_attri_db_save_srtti( ).
    CREATE OBJECT temp549 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp549->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MR_ALIAS_TAB->*` )-name_ref ).

    " main( ) of roundtrip 2: the alias points INTO the helper's table now,
    " the first of the shared references at a table of its own
    GET REFERENCE OF mo_app->mo_inner->mt_own INTO mo_app->mr_alias_tab.
    temp550 ?= /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( mo_app->mr_shared_b ).
    lo_tab = temp550.
    CREATE DATA lr_own TYPE HANDLE lo_tab.
    ASSIGN lr_own->* TO <tab>.
    ls_sel-col1 = `own`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    mo_app->mr_shared_a = lr_own.

    " the render: the alias binds as its NEW owner, the parted reference
    " as a row of its own
    lr_alias = bind( mo_app->mr_alias_tab ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MT_OWN`
                                        act = lr_alias->name ).
    lr_own_row = bind( mo_app->mr_shared_a ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_A->*`
                                        act = lr_own_row->name ).
    CREATE OBJECT temp146 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_changed = temp146->main_json_stringify( ).
    temp65 = boolc( lv_changed CS `"own"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp65 ).

    " the save: the rows say what the references say now - the typed table
    " stays the owner, the reference the alias; the parted one carries a
    " payload of its own
    CREATE OBJECT temp551 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp551->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MT_OWN`
                                        act = row( `MR_ALIAS_TAB->*` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MO_INNER->MT_OWN` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_A->*` )-name_ref ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_data ).
    CREATE OBJECT temp552 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp552->main_attri_reattach( ).

    " ...and the draft read into a new instance follows the new targets
    roundtrip( ).
    GET REFERENCE OF mo_app->mo_inner->mt_own INTO lr_own_tab.
    temp66 = boolc( mo_app->mr_alias_tab = lr_own_tab ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp66
                                      msg = `the restore pointed the alias at its old owner` ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_shared_a ).
    ASSIGN mo_app->mr_shared_a->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <tab> ) ).
    temp67 = boolc( mo_app->mr_shared_a = mo_app->mr_shared_b ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp67 ).
    temp68 = boolc( mo_app->mr_shared_b = mo_app->mo_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp68 ).
    inv_search_finds_bound( ).
    inv_json_unchanged( lv_changed ).
    inv_srtti_cleared( ).

  ENDMETHOD.

  METHOD live_recreated_same_type.

    FIELD-SYMBOLS <tab>  TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>  TYPE any.
    FIELD-SYMBOLS <elem> TYPE any.
    DATA ls_sel TYPE ltcl_app_shapes=>ty_s_row_sel.
    DATA lr_new TYPE REF TO data.
    DATA temp553 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp554 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp555 TYPE REF TO cl_abap_tabledescr.
    DATA lo_tab LIKE temp555.
    DATA lr_shared TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_elem TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_changed TYPE string.
    DATA temp147 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp69 TYPE xsdboolean.
    DATA temp70 TYPE xsdboolean.
    DATA temp71 TYPE xsdboolean.
    DATA lr_elem_2 LIKE mo_app->mr_elem.
    DATA temp556 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp557 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp72 TYPE xsdboolean.
    DATA temp73 TYPE xsdboolean.

    " roundtrip 1 on the live instance
    bind_all( ).
    CREATE OBJECT temp553 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp553->main_attri_db_save_srtti( ).
    CREATE OBJECT temp554 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp554->main_attri_db_load( ).

    " main( ) of roundtrip 2: the three references to the shared table are
    " pointed at a NEW table of the same line type, the elementary
    " reference is created again - no draft was read, the rows stay
    temp555 ?= /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( mo_app->mr_shared_a ).
    lo_tab = temp555.
    CREATE DATA lr_new TYPE HANDLE lo_tab.
    ASSIGN lr_new->* TO <tab>.
    ls_sel-col1 = `re-created`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    mo_app->mr_shared_a = lr_new.
    mo_app->mr_shared_b = lr_new.
    mo_app->mo_inner->mr_shared = lr_new.
    CREATE DATA mo_app->mr_elem TYPE string.
    ASSIGN mo_app->mr_elem->* TO <elem>.
    <elem> = `elem-2`.

    " the render binds them again: the canonical row and the deref row as
    " before, resolved against the new objects
    lr_shared = bind( mo_app->mo_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_B->*`
                                        act = lr_shared->name ).
    lr_elem = bind( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_ELEM->*`
                                        act = lr_elem->name ).
    CREATE OBJECT temp147 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_changed = temp147->main_json_stringify( ).
    temp69 = boolc( lv_changed CS `"re-created"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp69 ).
    temp70 = boolc( lv_changed CS `"elem-2"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp70 ).
    temp71 = boolc( lv_changed CS `"shared"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp71 ).

    " the draft of roundtrip 2, restored in place: the new data, the three
    " references one object again - and, with the save handing the same
    " objects back, the very object main( ) created
    lr_elem_2 = mo_app->mr_elem.
    CREATE OBJECT temp556 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp556->main_attri_db_save_srtti( ).
    CREATE OBJECT temp557 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp557->main_attri_reattach( ).
    inv_all( lv_changed ).
    temp72 = boolc( mo_app->mr_shared_a = lr_new ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp72 ).
    temp73 = boolc( mo_app->mr_elem = lr_elem_2 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp73 ).
    ASSIGN mo_app->mr_shared_a->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <tab> ) ).
    ASSIGN mo_app->mr_elem->* TO <elem>.
    cl_abap_unit_assert=>assert_equals( exp = `elem-2`
                                        act = <elem> ).

    " ...and read into a new instance
    roundtrip( ).
    inv_all( lv_changed ).
    ASSIGN mo_app->mr_shared_a->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <tab> ) ).

  ENDMETHOD.

  METHOD live_recreated_other_type.

    FIELD-SYMBOLS <elem> TYPE any.
    DATA temp558 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp559 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_changed TYPE string.
    DATA temp148 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp74 TYPE xsdboolean.
    DATA temp560 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp561 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    bind_all( ).
    CREATE OBJECT temp558 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp558->main_attri_db_save_srtti( ).
    CREATE OBJECT temp559 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp559->main_attri_db_load( ).

    " main( ) of roundtrip 2: the elementary reference is created again
    " with ANOTHER type - the row MR_ELEM->* still describes a string
    CREATE DATA mo_app->mr_elem TYPE i.
    ASSIGN mo_app->mr_elem->* TO <elem>.
    <elem> = 7.

    " the render binds it: the row, not a dump on the stale description,
    " described as what it is now, the binding it carried kept
    lr_attri = bind( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_ELEM->*`
                                        act = lr_attri->name ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_int
                                        act = lr_attri->type_kind ).
    CREATE OBJECT temp148 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_changed = temp148->main_json_stringify( ).
    temp74 = boolc( lv_changed CS `"MR_ELEM_D":7` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp74 ).

    " the draft of that roundtrip brings the integer back, as an integer
    CREATE OBJECT temp560 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp560->main_attri_db_save_srtti( ).
    CREATE OBJECT temp561 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp561->main_attri_db_load( ).
    inv_all( lv_changed ).
    ASSIGN mo_app->mr_elem->* TO <elem>.
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = <elem> ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_int
                                        act = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <elem> ) ).

    roundtrip( ).
    inv_all( lv_changed ).
    ASSIGN mo_app->mr_elem->* TO <elem>.
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = <elem> ).

  ENDMETHOD.

  METHOD save_without_main_is_noop.
    DATA lv_before TYPE string.
    DATA temp149 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp562 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_payloads_1 TYPE i.
    DATA temp563 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lt_rows TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp564 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_payloads_2 TYPE i.
    DATA temp565 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp75 TYPE xsdboolean.
    DATA temp566 LIKE LINE OF lt_rows.
    DATA lr_old LIKE REF TO temp566.
      DATA lr_now TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    bind_all( ).
    CREATE OBJECT temp149 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp149->main_json_stringify( ).

    CREATE OBJECT temp562 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp562->main_attri_db_save_srtti( ).
    lv_payloads_1 = 0.
    LOOP AT mr_attri->* TRANSPORTING NO FIELDS WHERE srtti_data IS NOT INITIAL. "#EC CI_SORTSEQ
      lv_payloads_1 = lv_payloads_1 + 1.
    ENDLOOP.
    CREATE OBJECT temp563 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp563->main_attri_db_load( ).
    lt_rows = mr_attri->*.

    " a second save right away - nothing ran on the app in between
    CREATE OBJECT temp564 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp564->main_attri_db_save_srtti( ).
    lv_payloads_2 = 0.
    LOOP AT mr_attri->* TRANSPORTING NO FIELDS WHERE srtti_data IS NOT INITIAL. "#EC CI_SORTSEQ
      lv_payloads_2 = lv_payloads_2 + 1.
    ENDLOOP.
    CREATE OBJECT temp565 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp565->main_attri_db_load( ).

    " the same payloads, the same rows: names, owners, bindings, client
    " names, kinds - and the same model and data behind them
    temp75 = boolc( lv_payloads_1 > 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp75 ).
    cl_abap_unit_assert=>assert_equals( exp = lv_payloads_1
                                        act = lv_payloads_2 ).
    cl_abap_unit_assert=>assert_equals( exp = lines( lt_rows )
                                        act = lines( mr_attri->* ) ).
    LOOP AT lt_rows REFERENCE INTO lr_old.
      lr_now = row_ref( lr_old->name ).
      cl_abap_unit_assert=>assert_equals( exp = lr_old->name_ref
                                          act = lr_now->name_ref
                                          msg = |name_ref of { lr_old->name } changed| ).
      cl_abap_unit_assert=>assert_equals( exp = lr_old->name_parent
                                          act = lr_now->name_parent ).
      cl_abap_unit_assert=>assert_equals( exp = lr_old->bind
                                          act = lr_now->bind ).
      cl_abap_unit_assert=>assert_equals( exp = lr_old->name_client
                                          act = lr_now->name_client ).
      cl_abap_unit_assert=>assert_equals( exp = lr_old->type_kind
                                          act = lr_now->type_kind ).
    ENDLOOP.
    inv_all( lv_before ).

  ENDMETHOD.

  METHOD late_alias_survives_save.
    DATA temp567 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp568 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lo_late TYPE REF TO ltcl_shp_inner.
    DATA temp569 LIKE REF TO lo_late->mv_inner.
DATA lr_value TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_table TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_changed TYPE string.
    DATA temp150 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp76 TYPE xsdboolean.
    DATA temp570 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp571 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_std LIKE REF TO mo_app->mt_std.
    DATA temp77 TYPE xsdboolean.
    DATA temp78 TYPE xsdboolean.

    bind_all( ).
    CREATE OBJECT temp567 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp567->main_attri_db_save_srtti( ).
    CREATE OBJECT temp568 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp568->main_attri_db_load( ).

    " main( ): the chain grows by one helper that points INTO the app -
    " created after the rows were dissolved, so no row knows it yet
    CREATE OBJECT lo_late TYPE ltcl_shp_inner.
    lo_late->mv_inner  = `late`.
    GET REFERENCE OF mo_app->mt_std INTO lo_late->mr_shared.
    mo_app->mo_inner->mo_deeper->mo_deeper = lo_late.

    " the render binds the helper's value and the table through its
    " reference: the value as its own row, the table as the OWNER's
    GET REFERENCE OF lo_late->mv_inner INTO temp569.
lr_value = bind( temp569 ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MO_DEEPER->MO_DEEPER->MV_INNER`
                                        act = lr_value->name ).
    lr_table = mo_model->main_attri_search( lo_late->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = lr_table->name ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MO_INNER->MO_DEEPER->MO_DEEPER->MR_SHARED->*` )-name_ref ).
    CREATE OBJECT temp150 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_changed = temp150->main_json_stringify( ).
    temp76 = boolc( lv_changed CS `"late"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp76 ).

    " the save keeps the alias an alias: restored in place and from a new
    " instance it points INTO mt_std again, not at a copy
    CREATE OBJECT temp570 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp570->main_attri_db_save_srtti( ).
    CREATE OBJECT temp571 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp571->main_attri_db_load( ).
    inv_all( lv_changed ).
    GET REFERENCE OF mo_app->mt_std INTO lr_std.
    temp77 = boolc( mo_app->mo_inner->mo_deeper->mo_deeper->mr_shared = lr_std ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp77 ).

    roundtrip( ).
    inv_all( lv_changed ).
    GET REFERENCE OF mo_app->mt_std INTO lr_std.
    temp78 = boolc( mo_app->mo_inner->mo_deeper->mo_deeper->mr_shared = lr_std ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp78 ).
    cl_abap_unit_assert=>assert_equals( exp = `late`
                                        act = mo_app->mo_inner->mo_deeper->mo_deeper->mv_inner ).

  ENDMETHOD.
ENDCLASS.


" ---------------------------------------------------------------------------
" 06 - a generic reference at a structure that carries a table component. On
" its own fixture: the shared one above has struct aliases of flat structures
" only, and this shape is about what the restore does with the rows BELOW the
" alias - `<alias>->t_items` carries `<owner>-t_items` as name_ref for the
" binding search, and the restore must not follow it and re-point the alias
" at the table component of its own target
" ---------------------------------------------------------------------------
CLASS ltcl_app_struct_alias DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_row,
        col1 TYPE string,
        col2 TYPE i,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_nested,
        id      TYPE string,
        t_items TYPE ty_t_row,
      END OF ty_s_nested.

    DATA ms_nested TYPE ty_s_nested.
    DATA mr_alias  TYPE REF TO data.

    METHODS fill.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_struct_alias IMPLEMENTATION.

  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.

  METHOD fill.
    DATA temp572 TYPE ltcl_app_struct_alias=>ty_t_row.
    DATA temp573 LIKE LINE OF temp572.
    ms_nested-id      = `n1`.
    CLEAR temp572.
    temp573-col1 = `a`.
    temp573-col2 = 1.
    INSERT temp573 INTO TABLE temp572.
    ms_nested-t_items = temp572.
    GET REFERENCE OF ms_nested INTO mr_alias.
  ENDMETHOD.

ENDCLASS.


CLASS ltcl_06_struct_alias DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    METHODS alias_stays_on_struct FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_06_struct_alias IMPLEMENTATION.

  METHOD alias_stays_on_struct.

    FIELD-SYMBOLS <struc> TYPE any.
    FIELD-SYMBOLS <tab>   TYPE any.
    DATA lo_app   TYPE REF TO ltcl_app_struct_alias.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp574 TYPE REF TO data.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp575 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp576 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lo_descr TYPE REF TO cl_abap_typedescr.
    DATA lr_struc LIKE REF TO lo_app->ms_nested.
    DATA temp79 TYPE xsdboolean.

    CREATE OBJECT lo_app.
    lo_app->fill( ).
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " the table bound through the alias, as _bind( mr_alias->t_items ) does
    ASSIGN lo_app->mr_alias->* TO <struc>.
    ASSIGN COMPONENT `T_ITEMS` OF STRUCTURE <struc> TO <tab>.
    cl_abap_unit_assert=>assert_subrc( ).
GET REFERENCE OF <tab> INTO temp574.
lr_row = lo_model->main_attri_search( temp574 ).
    lr_row->bind        = abap_true.
    lr_row->name_client = `/T_ITEMS`.

    " the draft roundtrip as the container runs it
    CREATE OBJECT temp575 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp575->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_app.
    CREATE OBJECT temp576 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp576->main_attri_db_load( ).

    " the alias points at the STRUCTURE again, not at its table component
    cl_abap_unit_assert=>assert_bound( act = lo_app->mr_alias
                                       msg = `alias lost across the draft` ).
    lo_descr = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( lo_app->mr_alias ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>kind_struct
                                        act = lo_descr->kind
                                        msg = |alias re-pointed - it derefs to kind { lo_descr->kind } ({ lo_descr->absolute_name })| ).
    GET REFERENCE OF lo_app->ms_nested INTO lr_struc.
    temp79 = boolc( lo_app->mr_alias = lr_struc ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp79
                                      msg = `alias no longer points at ms_nested` ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_app->ms_nested-t_items ) ).

  ENDMETHOD.

ENDCLASS.


" a REFERENCE component below a struct alias: mr_alias points at ms_nested,
" which holds r_val. The row `MR_ALIAS->R_VAL` inherits `MS_NESTED-R_VAL` as
" name_ref for the binding search, and the restore must not follow it like an
" alias of its own - once mr_alias is re-pointed at ms_nested, both paths
" would name the same variable and r_val would come back pointing at itself
" ---------------------------------------------------------------------------
CLASS ltcl_app_alias_dref DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_nested,
        id    TYPE string,
        r_val TYPE REF TO data,
      END OF ty_s_nested.

    DATA ms_nested TYPE ty_s_nested.
    DATA mr_alias  TYPE REF TO data.

    METHODS fill.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_alias_dref IMPLEMENTATION.

  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.

  METHOD fill.
    FIELD-SYMBOLS <lv_val> TYPE string.
    ms_nested-id = `n1`.
    CREATE DATA ms_nested-r_val TYPE string.
    ASSIGN ms_nested-r_val->* TO <lv_val>.
    <lv_val> = `payload`.
    GET REFERENCE OF ms_nested INTO mr_alias.
  ENDMETHOD.

ENDCLASS.


CLASS ltcl_07_alias_dref DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    METHODS dref_below_alias_kept FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_07_alias_dref IMPLEMENTATION.

  METHOD dref_below_alias_kept.

    FIELD-SYMBOLS <lv_val> TYPE string.
    DATA lo_app   TYPE REF TO ltcl_app_alias_dref.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp577 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp578 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_self LIKE REF TO lo_app->ms_nested-r_val.
    DATA temp80 TYPE xsdboolean.
    DATA lr_struc LIKE REF TO lo_app->ms_nested.
    DATA temp81 TYPE xsdboolean.

    CREATE OBJECT lo_app.
    lo_app->fill( ).
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " the first save of an app that bound nothing yet - the save's own
    " dissolve creates the rows, so the inherited name_ref is still there
    CREATE OBJECT temp577 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp577->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_app.
    CREATE OBJECT temp578 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp578->main_attri_db_load( ).

    GET REFERENCE OF lo_app->ms_nested-r_val INTO lr_self.
    cl_abap_unit_assert=>assert_bound( act = lo_app->ms_nested-r_val
                                       msg = `r_val lost across the draft` ).
    temp80 = boolc( lo_app->ms_nested-r_val = lr_self ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp80
                                       msg = `r_val points at itself` ).
    ASSIGN lo_app->ms_nested-r_val->* TO <lv_val>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `payload`
                                        act = <lv_val> ).
    GET REFERENCE OF lo_app->ms_nested INTO lr_struc.
    temp81 = boolc( lo_app->mr_alias = lr_struc ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp81
                                      msg = `alias no longer points at ms_nested` ).

  ENDMETHOD.

ENDCLASS.


" the two-hop alias chain: two generic references at ONE typed table whose
" name sorts BEFORE them (ma_tab < mr_a < mr_b). The pairing must name the
" table, not the last candidate - otherwise MR_A->* aliases MR_B->*, and the
" fresh-instance load resolves MR_A while MR_B is still initial
" ---------------------------------------------------------------------------
CLASS ltcl_app_two_refs DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_row,
        col1 TYPE string,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.

    DATA ma_tab TYPE ty_t_row.
    DATA mr_a   TYPE REF TO data.
    DATA mr_b   TYPE REF TO data.

    METHODS fill.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_two_refs IMPLEMENTATION.

  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.

  METHOD fill.
    DATA temp579 TYPE ltcl_app_two_refs=>ty_t_row.
    DATA temp580 LIKE LINE OF temp579.
    CLEAR temp579.
    temp580-col1 = `a`.
    INSERT temp580 INTO TABLE temp579.
    ma_tab = temp579.
    GET REFERENCE OF ma_tab INTO mr_a.
    GET REFERENCE OF ma_tab INTO mr_b.
  ENDMETHOD.

ENDCLASS.


CLASS ltcl_06_two_refs DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    METHODS both_refs_back_on_table FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_06_two_refs IMPLEMENTATION.

  METHOD both_refs_back_on_table.

    FIELD-SYMBOLS <tab> TYPE any.
    DATA lo_app   TYPE REF TO ltcl_app_two_refs.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp581 TYPE REF TO data.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp582 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp583 LIKE LINE OF lr_attri->*.
    DATA lr_alias LIKE REF TO temp583.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp584 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_tab LIKE REF TO lo_app->ma_tab.
    DATA temp82 TYPE xsdboolean.
    DATA temp83 TYPE xsdboolean.

    CREATE OBJECT lo_app.
    lo_app->fill( ).
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " the table bound through the FIRST reference, as _bind( mr_a->* ) does
    ASSIGN lo_app->mr_a->* TO <tab>.
GET REFERENCE OF <tab> INTO temp581.
lr_row = lo_model->main_attri_search( temp581 ).
    lr_row->bind        = abap_true.
    lr_row->name_client = `/MA_TAB`.

    " every alias names the typed owner, none names the other reference
    CREATE OBJECT temp582 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp582->main_attri_db_save_srtti( ).
    LOOP AT lr_attri->* REFERENCE INTO lr_alias "#EC CI_SORTSEQ
         WHERE name_ref IS NOT INITIAL.
      cl_abap_unit_assert=>assert_equals( exp = `MA_TAB`
                                          act = lr_alias->name_ref
                                          msg = |{ lr_alias->name } names { lr_alias->name_ref }| ).
    ENDLOOP.

    " the draft roundtrip as the container runs it
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_app.
    CREATE OBJECT temp584 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp584->main_attri_db_load( ).

    GET REFERENCE OF lo_app->ma_tab INTO lr_tab.
    cl_abap_unit_assert=>assert_bound( act = lo_app->mr_a
                                       msg = `mr_a lost across the draft` ).
    temp82 = boolc( lo_app->mr_a = lr_tab ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp82
                                      msg = `mr_a no longer points at ma_tab` ).
    cl_abap_unit_assert=>assert_bound( act = lo_app->mr_b
                                       msg = `mr_b lost across the draft` ).
    temp83 = boolc( lo_app->mr_b = lr_tab ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp83
                                      msg = `mr_b no longer points at ma_tab` ).

  ENDMETHOD.

ENDCLASS.


" ---------------------------------------------------------------------------
" Sample 500a: the host app that renders ANOTHER app INTO ITS OWN VIEW. It
" builds a page, keeps the builder node in an attribute, creates the sub-app
" by NAME (CREATE OBJECT mo_app TYPE (class)) into a REF TO object, writes the
" page into the sub-app's MO_PARENT_PAGE by dynamic ASSIGN and calls the
" sub-app's main( ) with ITS OWN client. So the sub-app binds through the
" host's model, the host's draft is what gets saved, and two things the host
" holds are framework objects rather than data.
"
" It is the only "main app calling subapps" scaffold in src/01; what a
" browser check would assert by hand is asserted here.
"
" The shape nothing else in this file has: a LIVE z2ui5_cl_ui5_view_builder in
" a PUBLIC attribute of an app. diss_oref skips exactly one class by name -
" z2ui5_cl_ui5_client, after the start page put 300 rows of the roundtrip
" graph into its own draft - and the builder is not that class. What keeps it
" harmless is that the builder's own state is PROTECTED, so the public-only
" walk finds nothing behind it. That is a property of the builder, not of the
" walk, which is why it is pinned here: a public attribute added to the
" builder would put the whole view tree into every host app's model, and no
" test of the builder would notice.
" ---------------------------------------------------------------------------

CLASS ltcl_app_sub_view DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_row,
        carrid TYPE string,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.

    " the page the host hands over - a live framework object in a PUBLIC
    " attribute of an app, which is the shape under test
    DATA mo_parent_page TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA mt_table       TYPE ty_t_row.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_sub_view IMPLEMENTATION.

  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.

ENDCLASS.


CLASS ltcl_app_view_host DEFINITION FINAL
  FOR TESTING.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    DATA mv_selectedkey TYPE string.
    " the node of the host's own view tree, kept between the two halves of
    " the roundtrip - the attribute 500a calls MO_MAIN_PAGE
    DATA mo_main_page   TYPE REF TO /z2ui5/cl_ui5_view_builder.
    " the sub-app, created by name: REF TO object, not REF TO its class
    DATA mo_app         TYPE REF TO object.

    METHODS render.
    METHODS create_sub_app.

  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.


CLASS ltcl_app_view_host IMPLEMENTATION.

  METHOD /z2ui5/if_app~main ##NEEDED.
  ENDMETHOD.

  METHOD render.

    mo_main_page = /z2ui5/cl_ui5_view_builder=>factory(
        )->ele( n  = `View`
                ns = `mvc`
            )->a( n = `xmlns`
                  v = `sap.m`
            )->a( n = `xmlns:mvc`
                  v = `sap.ui.core.mvc`

            )->ele( `Page`
                )->a( n = `title`
                      v = `Main App calling Subapps` ).

  ENDMETHOD.

  METHOD create_sub_app.

    " what render_sub_app( ) does on every tab switch, and it does it AFTER
    " the host has already bound its own attribute
    DATA lo_sub TYPE REF TO ltcl_app_sub_view.
    DATA temp585 TYPE ltcl_app_sub_view=>ty_t_row.
    DATA temp586 LIKE LINE OF temp585.
    CREATE OBJECT lo_sub TYPE ltcl_app_sub_view.
    CLEAR temp585.
    temp586-carrid = `LH`.
    INSERT temp586 INTO TABLE temp585.
    temp586-carrid = `UA`.
    INSERT temp586 INTO TABLE temp585.
    lo_sub->mt_table       = temp585.
    lo_sub->mo_parent_page = mo_main_page.
    mo_app                 = lo_sub.

  ENDMETHOD.

ENDCLASS.


CLASS ltcl_07_view_host DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION MEDIUM.

  PRIVATE SECTION.
    DATA mo_host  TYPE REF TO ltcl_app_view_host.
    DATA mr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA mo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.

    METHODS setup.

    "! the sub-app behind a REF TO object - a second app class - binds its own
    "! table through the HOST's model, under the host's attribute
    METHODS subapp_binds_under_host   FOR TESTING RAISING cx_static_check.
    "! the sub-app is created during the render, after the host bound its own
    "! attribute: a refresh has to find it (500a's render_sub_app order)
    METHODS subapp_created_late_found FOR TESTING RAISING cx_static_check.
    "! the live view builder the host holds PUBLIC contributes no bindable row
    METHODS builder_carries_no_rows   FOR TESTING RAISING cx_static_check.
    "! ...and does not reach the model either, however deep its tree is
    METHODS builder_tree_not_walked   FOR TESTING RAISING cx_static_check.
    "! the draft: the builder is gone, the sub-app and its data are back
    METHODS host_survives_roundtrip   FOR TESTING RAISING cx_static_check.

    "! the rows the walk produced, by name
    METHODS row_exists
      IMPORTING iv_name       TYPE string
      RETURNING VALUE(result) TYPE abap_bool.
    "! how many rows start with the given prefix
    METHODS rows_under
      IMPORTING iv_prefix     TYPE string
      RETURNING VALUE(result) TYPE i.
ENDCLASS.


CLASS ltcl_07_view_host IMPLEMENTATION.

  METHOD setup.

    CREATE OBJECT mo_host.
    mo_host->mv_selectedkey = `1`.
    mo_host->render( ).
    CREATE DATA mr_attri.
    CREATE OBJECT mo_model EXPORTING attri = mr_attri app = mo_host.

  ENDMETHOD.

  METHOD row_exists.

    DATA temp587 LIKE sy-subrc.
    DATA temp84 TYPE xsdboolean.
    READ TABLE mr_attri->* WITH KEY name = iv_name TRANSPORTING NO FIELDS.
    temp587 = sy-subrc.
    temp84 = boolc( temp587 = 0 ).
    result = temp84.

  ENDMETHOD.

  METHOD rows_under.

    LOOP AT mr_attri->* TRANSPORTING NO FIELDS "#EC CI_SORTSEQ
         WHERE name CP |{ iv_prefix }*|.
      result = result + 1.
    ENDLOOP.

  ENDMETHOD.

  METHOD subapp_binds_under_host.
    DATA temp588 TYPE REF TO ltcl_app_sub_view.
    DATA lo_sub LIKE temp588.
    DATA temp589 LIKE REF TO lo_sub->mt_table.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_json TYPE string.
    DATA temp151 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp85 TYPE xsdboolean.
    DATA temp590 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp590.
    DATA temp591 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp592> LIKE LINE OF lo_sub->mt_table.
    DATA temp593 LIKE sy-tabix.

    mo_host->create_sub_app( ).
    mo_model->main_attri_refresh( ).

    " the row is the HOST's - the sub-app is reached through MO_APP, so that
    " is the name the draft saves and the model writes back into
    temp588 ?= mo_host->mo_app.
    lo_sub = temp588.
    GET REFERENCE OF lo_sub->mt_table INTO temp589.
lr_row = mo_model->main_attri_search( temp589 ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_APP->MT_TABLE`
                                        act = lr_row->name ).

    lr_row->bind        = abap_true.
    lr_row->name_client = `/MT_TABLE`.
    CREATE OBJECT temp151 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_json = temp151->main_json_stringify( ).
    temp85 = boolc( lv_json CS `"LH"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp85
                                      msg = `the sub-app's rows never reached the host's model` ).

    " ...and the way back lands in the sub-app instance, not in a copy
    temp590 ?= /z2ui5/cl_ui5_ajs=>parse( lv_json ).
    lo_front = temp590.
    lo_front->set( iv_path = `/MT_TABLE/1/CARRID`
                   iv_val  = `AA` ).
    CREATE OBJECT temp591 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp591->main_json_to_attri( lo_front ).
    temp593 = sy-tabix.
    READ TABLE lo_sub->mt_table INDEX 1 ASSIGNING <temp592>.
    sy-tabix = temp593.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `AA`
                                        act = <temp592>-carrid ).

  ENDMETHOD.

  METHOD subapp_created_late_found.

    " roundtrip 1: the host renders and binds its own attribute; no sub-app
    " exists yet, so nothing of it can be in the rows
    DATA temp594 LIKE REF TO mo_host->mv_selectedkey.
DATA lr_key TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    FIELD-SYMBOLS <temp595> LIKE LINE OF mr_attri->*.
    DATA temp596 LIKE sy-tabix.
    GET REFERENCE OF mo_host->mv_selectedkey INTO temp594.
lr_key = mo_model->main_attri_search( temp594 ).
    lr_key->bind        = abap_true.
    lr_key->name_client = `/MV_SELECTEDKEY`.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = row_exists( `MO_APP->MT_TABLE` ) ).

    " the tab switch creates it, inside the same request
    mo_host->create_sub_app( ).
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MO_APP->MT_TABLE` ) ).
    " the host's own binding is untouched by the refresh
    temp596 = sy-tabix.
    READ TABLE mr_attri->* WITH KEY name = `MV_SELECTEDKEY` ASSIGNING <temp595>.
    sy-tabix = temp596.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = <temp595>-bind ).

  ENDMETHOD.

  METHOD builder_carries_no_rows.

    mo_model->main_attri_refresh( ).

    " the reference itself is a row - it is a public attribute of the app
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MO_MAIN_PAGE` )
                                      msg = `the attribute itself is not in the rows` ).
    " and it is the ONLY one: everything the builder holds is protected, so
    " the public-only walk of diss_oref finds nothing to descend into
    cl_abap_unit_assert=>assert_equals(
        exp = 0
        act = rows_under( `MO_MAIN_PAGE->` )
        msg = `the view builder exposed state to the dissolve walk - every host app's draft now carries its view tree` ).

  ENDMETHOD.

  METHOD builder_tree_not_walked.

    " a DEEP tree, so a walk that descended would be unmistakable in the count
    DATA lo_node LIKE mo_host->mo_main_page.
    lo_node = mo_host->mo_main_page.
    DO 20 TIMES.
      lo_node = lo_node->ele( `VBox`
          )->a( n = `class`
                v = `sapUiSmallMargin` ).
    ENDDO.
    mo_host->create_sub_app( ).
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = rows_under( `MO_MAIN_PAGE->` ) ).
    " the sub-app's OWN page reference is the same object and stays as quiet
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = rows_under( `MO_APP->MO_PARENT_PAGE->` ) ).
    " what is behind the sub-app is still found - the builder is skipped, the
    " sub-app is not
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MO_APP->MT_TABLE` ) ).

  ENDMETHOD.

  METHOD host_survives_roundtrip.
    DATA temp597 TYPE REF TO ltcl_app_sub_view.
    DATA lo_live LIKE temp597.
    DATA temp598 LIKE REF TO lo_live->mt_table.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_before TYPE string.
    DATA temp152 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp599 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp600 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp601 TYPE REF TO ltcl_app_sub_view.
    DATA lo_back LIKE temp601.
    DATA temp602 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    mo_host->create_sub_app( ).
    temp597 ?= mo_host->mo_app.
    lo_live = temp597.
    GET REFERENCE OF lo_live->mt_table INTO temp598.
lr_row = mo_model->main_attri_search( temp598 ).
    lr_row->bind        = abap_true.
    lr_row->name_client = `/MT_TABLE`.
    CREATE OBJECT temp152 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp152->main_json_stringify( ).

    " the draft as the container writes and reads it
    CREATE OBJECT temp599 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp599->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( mo_host ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( mr_attri->* ).
    CLEAR mo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = mo_host ).
    CREATE DATA mr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = mr_attri->* ).
    CREATE OBJECT mo_model EXPORTING attri = mr_attri app = mo_host.
    CREATE OBJECT temp600 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp600->main_attri_db_load( ).

    " the builder is not serializable and does not come back - and its
    " absence took nothing with it
    cl_abap_unit_assert=>assert_not_bound( act = mo_host->mo_main_page
                                           msg = `a view builder came back from a draft` ).
    " the sub-app did come back, as its own class, with its data
    cl_abap_unit_assert=>assert_bound( act = mo_host->mo_app
                                       msg = `the sub-app was lost across the draft` ).
    temp601 ?= mo_host->mo_app.
    lo_back = temp601.
    cl_abap_unit_assert=>assert_not_bound( act = lo_back->mo_parent_page
                                           msg = `the sub-app's page reference came back` ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_back->mt_table ) ).
    CREATE OBJECT temp602 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp602->main_json_stringify( ) ).

  ENDMETHOD.

ENDCLASS.


INTERFACE lif_intf_attr.
  TYPES:
    BEGIN OF ty_s_row,
      name TYPE string,
      qty  TYPE i,
    END OF ty_s_row.
  TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.
  CONSTANTS c_const TYPE string VALUE `C` ##NEEDED.
  DATA mv_intf TYPE string.
  DATA ms_intf TYPE ty_s_row.
  DATA mt_intf TYPE ty_t_row.
  DATA mr_intf TYPE REF TO data.
ENDINTERFACE.

INTERFACE lif_intf_alias.
  DATA mv_shared TYPE string.
ENDINTERFACE.

CLASS ltcl_intf_impl DEFINITION FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES lif_intf_attr.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_intf_impl IMPLEMENTATION.
ENDCLASS.

CLASS ltcl_app_intf DEFINITION FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.
    INTERFACES lif_intf_attr.
    INTERFACES lif_intf_alias.
    ALIASES mv_shared FOR lif_intf_alias~mv_shared.
    DATA mv_own   TYPE string.
    DATA mi_state TYPE REF TO lif_intf_attr.
    DATA mo_state TYPE REF TO ltcl_intf_impl.
  PROTECTED SECTION.
  PRIVATE SECTION.
ENDCLASS.

CLASS ltcl_app_intf IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.
  ENDMETHOD.

ENDCLASS.


" An attribute an INTERFACE declares binds (rather than raising
" BINDING_ERROR): the app's own `LIF~ATTR`, one reached through an
" interface reference without ALIASES (`mi_state->attr`) or through an
" object (`mo_state->lif~attr`). The client path keeps the `~` - no class
" attribute can carry it, so the name cannot meet one; a namespaced
" interface becomes a level like every namespace (`/NS/IF~ATTR`). The
" interface rows are dissolved only once a binding misses every class
" row (main_attri_search): an app that never binds one keeps the draft and
" the model it had
CLASS ltcl_07_intf_attr DEFINITION FINAL
  FOR TESTING RISK LEVEL HARMLESS DURATION SHORT.

  PRIVATE SECTION.
    DATA mo_app  TYPE REF TO ltcl_app_intf.
    DATA mo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA mo_bind TYPE REF TO /z2ui5/cl_ui5_srv_bind.

    METHODS setup.
    METHODS bind
      IMPORTING
        ir_val        TYPE REF TO data
      RETURNING
        VALUE(result) TYPE string.
    METHODS model
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_srv_model.
    METHODS intf_rows
      RETURNING
        VALUE(result) TYPE i.

    METHODS intf_attribute_bound FOR TESTING RAISING cx_static_check.
    METHODS class_attribute_stays_lean FOR TESTING RAISING cx_static_check.
    METHODS intf_reference_bound FOR TESTING RAISING cx_static_check.
    METHODS intf_struct_and_table FOR TESTING RAISING cx_static_check.
    METHODS intf_model_out_and_back FOR TESTING RAISING cx_static_check.
    METHODS intf_namespaced_level FOR TESTING RAISING cx_static_check.
    METHODS alias_and_intf_one_row FOR TESTING RAISING cx_static_check.
    " the alias spelling of MV_SHARED, in a method of its own: a method that
    " names one component both ways draws the extended check's "accessed in
    " the current context under a different name"
    METHODS alias_ref
      RETURNING
        VALUE(result) TYPE REF TO string.
    METHODS alias_dedupe_by_reference FOR TESTING RAISING cx_static_check.
    METHODS intf_survives_refresh FOR TESTING RAISING cx_static_check.
    METHODS intf_dref_save_load FOR TESTING RAISING cx_static_check.
    METHODS no_attribute_still_refused FOR TESTING RAISING cx_static_check.
ENDCLASS.

CLASS ltcl_07_intf_attr IMPLEMENTATION.

  METHOD setup.

    CREATE OBJECT mo_app.
    CREATE OBJECT mo_app->mo_state.
    CREATE OBJECT mo_app->mi_state TYPE ltcl_intf_impl.
    CREATE OBJECT mo_cont.
    mo_cont->mo_app = mo_app.
    CREATE OBJECT mo_bind EXPORTING APP = mo_cont.

  ENDMETHOD.

  METHOD bind.

    DATA temp603 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    CLEAR temp603.
    temp603-path_only = abap_true.
    result = mo_bind->main( val    = ir_val
                            config = temp603 ).

  ENDMETHOD.

  METHOD model.

    CREATE OBJECT result TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = mo_cont->mt_attri app = mo_app.

  ENDMETHOD.

  METHOD intf_rows.

    LOOP AT mo_cont->mt_attri->* TRANSPORTING NO FIELDS WHERE name CA `~`. "#EC CI_SORTSEQ
      result = result + 1.
    ENDLOOP.

  ENDMETHOD.

  METHOD intf_attribute_bound.

    DATA temp604 LIKE REF TO mo_app->mv_own.
    DATA temp605 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    DATA temp606 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    DATA temp607 LIKE REF TO mo_app->mv_own.
    GET REFERENCE OF mo_app->mv_own INTO temp604.
cl_abap_unit_assert=>assert_equals( exp = `/MV_OWN`
                                        act = bind( temp604 ) ).
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp605.
cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( temp605 ) ).
    " a second bind finds the row the first one created
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp606.
cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( temp606 ) ).
    " and the class attribute keeps its path
    GET REFERENCE OF mo_app->mv_own INTO temp607.
cl_abap_unit_assert=>assert_equals( exp = `/MV_OWN`
                                        act = bind( temp607 ) ).

  ENDMETHOD.

  METHOD class_attribute_stays_lean.

    " the app implements three interfaces - none of their attributes is
    " dissolved while nothing binds one
    DATA temp608 LIKE REF TO mo_app->mv_own.
    GET REFERENCE OF mo_app->mv_own INTO temp608.
bind( temp608 ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = intf_rows( ) ).

  ENDMETHOD.

  METHOD intf_reference_bound.

    " a reference typed with the interface, no alias: the class of the
    " object behind it declares nothing of its own
    DATA temp609 LIKE REF TO mo_app->mi_state->mv_intf.
    DATA temp610 LIKE REF TO mo_app->mo_state->lif_intf_attr~mv_intf.
    GET REFERENCE OF mo_app->mi_state->mv_intf INTO temp609.
cl_abap_unit_assert=>assert_equals( exp = `/MI_STATE/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( temp609 ) ).
    " an object reference, its interface attribute spelled out
    GET REFERENCE OF mo_app->mo_state->lif_intf_attr~mv_intf INTO temp610.
cl_abap_unit_assert=>assert_equals( exp = `/MO_STATE/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( temp610 ) ).

  ENDMETHOD.

  METHOD intf_struct_and_table.

    DATA temp611 LIKE REF TO mo_app->lif_intf_attr~ms_intf-name.
    DATA temp612 LIKE REF TO mo_app->lif_intf_attr~mt_intf.
    DATA temp86 TYPE xsdboolean.
    DATA temp17 LIKE sy-subrc.
    GET REFERENCE OF mo_app->lif_intf_attr~ms_intf-name INTO temp611.
cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MS_INTF/NAME`
                                        act = bind( temp611 ) ).
    GET REFERENCE OF mo_app->lif_intf_attr~mt_intf INTO temp612.
cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MT_INTF`
                                        act = bind( temp612 ) ).
    " a constant of the interface is no row
    READ TABLE mo_cont->mt_attri->* WITH KEY name = `LIF_INTF_ATTR~C_CONST` TRANSPORTING NO FIELDS.
    temp17 = sy-subrc.
    temp86 = boolc( temp17 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp86 ).

  ENDMETHOD.

  METHOD intf_model_out_and_back.
    DATA temp613 TYPE lif_intf_attr=>ty_t_row.
    DATA temp614 LIKE LINE OF temp613.
    DATA temp615 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    DATA temp616 LIKE REF TO mo_app->lif_intf_attr~mt_intf.
    DATA temp617 LIKE REF TO mo_app->mi_state->mv_intf.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp153 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp618 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp619> LIKE LINE OF mo_app->lif_intf_attr~mt_intf.
    DATA temp620 LIKE sy-tabix.
    FIELD-SYMBOLS <temp621> LIKE LINE OF mo_app->lif_intf_attr~mt_intf.
    DATA temp622 LIKE sy-tabix.

    mo_app->lif_intf_attr~mv_intf = `out`.
    CLEAR temp613.
    temp614-name = `A`.
    temp614-qty = 1.
    INSERT temp614 INTO TABLE temp613.
    temp614-name = `B`.
    temp614-qty = 2.
    INSERT temp614 INTO TABLE temp613.
    mo_app->lif_intf_attr~mt_intf = temp613.
    mo_app->mi_state->mv_intf = `ref-out`.
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp615.
bind( temp615 ).
    GET REFERENCE OF mo_app->lif_intf_attr~mt_intf INTO temp616.
bind( temp616 ).
    GET REFERENCE OF mo_app->mi_state->mv_intf INTO temp617.
bind( temp617 ).

    CREATE OBJECT temp153 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = model( ).
    li_doc = /z2ui5/cl_ui5_ajs=>parse( temp153->main_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `out`
                                        act = li_doc->get_string( `/LIF_INTF_ATTR~MV_INTF` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = li_doc->get_string( `/LIF_INTF_ATTR~MT_INTF/2/NAME` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `ref-out`
                                        act = li_doc->get_string( `/MI_STATE/LIF_INTF_ATTR~MV_INTF` ) ).

    " back in: a whole value, a row delta and a value behind the reference
    CREATE OBJECT temp618 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = model( ).
    temp618->main_json_to_attri( /z2ui5/cl_ui5_ajs=>parse(
        `{"LIF_INTF_ATTR~MV_INTF":"in","LIF_INTF_ATTR~MT_INTF":{"__delta":{"1":{"QTY":7}}},` &&
        `"MI_STATE":{"LIF_INTF_ATTR~MV_INTF":"ref-in"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `in`
                                                                         act = mo_app->lif_intf_attr~mv_intf ).
    temp620 = sy-tabix.
    READ TABLE mo_app->lif_intf_attr~mt_intf INDEX 2 ASSIGNING <temp619>.
    sy-tabix = temp620.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = <temp619>-qty ).
    temp622 = sy-tabix.
    READ TABLE mo_app->lif_intf_attr~mt_intf INDEX 1 ASSIGNING <temp621>.
    sy-tabix = temp622.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = <temp621>-qty ).
    cl_abap_unit_assert=>assert_equals( exp = `ref-in`
                                        act = mo_app->mi_state->mv_intf ).

  ENDMETHOD.

  METHOD intf_namespaced_level.
    DATA temp623 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    FIELD-SYMBOLS <temp624> LIKE LINE OF mo_cont->mt_attri->*.
    DATA temp625 LIKE sy-tabix.
    DATA temp626 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp627 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.

    " a namespaced interface - `/NS/IF~ATTR`, no local interface can be
    " named so - becomes a level of the model like every namespace
    " (z2ui5_cl_ui5_srv_bind=>get_client_name, ltcl_01_path): the row is
    " given that client name, and the value travels out and back under it
    mo_app->lif_intf_attr~mv_intf = `out`.
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp623.
bind( temp623 ).
    temp625 = sy-tabix.
    READ TABLE mo_cont->mt_attri->* WITH KEY name = `LIF_INTF_ATTR~MV_INTF` ASSIGNING <temp624>.
    sy-tabix = temp625.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp624>-name_client = `/NS/LIF_INTF_ATTR~MV_INTF`.

    CREATE OBJECT temp626 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = model( ).
    cl_abap_unit_assert=>assert_equals( exp = `{"NS":{"LIF_INTF_ATTR~MV_INTF":"out"}}`
                                        act = temp626->main_json_stringify( ) ).

    CREATE OBJECT temp627 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = model( ).
    temp627->main_json_to_attri( /z2ui5/cl_ui5_ajs=>parse( `{"NS":{"LIF_INTF_ATTR~MV_INTF":"in"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `in`
                                                                         act = mo_app->lif_intf_attr~mv_intf ).

  ENDMETHOD.

  METHOD alias_and_intf_one_row.

    " the alias and the interface spelling are one data object: either
    " name answers the same path, and one row carries it. Which row is a
    " question of the runtime: a system lists the alias among the class's
    " attributes (`MV_SHARED`) and the interface spelling is left out
    " (diss_oref_intf, alias_dedupe_by_reference below); the transpiled
    " runtime lists no ALIASES at all, so there it is the interface row
    DATA temp628 LIKE REF TO mo_app->lif_intf_alias~mv_shared.
DATA lv_path TYPE string.
    DATA temp629 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    DATA temp630 LIKE REF TO mo_app->lif_intf_alias~mv_shared.
    DATA lv_alias_row TYPE abap_bool.
    DATA temp154 LIKE sy-subrc.
    DATA temp87 TYPE xsdboolean.
    DATA lv_intf_row TYPE abap_bool.
    DATA temp155 LIKE sy-subrc.
    DATA temp88 TYPE xsdboolean.
    DATA lr_alias TYPE REF TO string.
    DATA lv_member TYPE string.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp156 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp631 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    GET REFERENCE OF mo_app->lif_intf_alias~mv_shared INTO temp628.
lv_path = bind( temp628 ).
    cl_abap_unit_assert=>assert_equals( exp = lv_path
                                        act = bind( alias_ref( ) ) ).
    " with the interface rows on (another interface attribute was looked
    " for), still the same row
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp629.
bind( temp629 ).
    GET REFERENCE OF mo_app->lif_intf_alias~mv_shared INTO temp630.
cl_abap_unit_assert=>assert_equals( exp = lv_path
                                        act = bind( temp630 ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_path
                                        act = bind( alias_ref( ) ) ).
    READ TABLE mo_cont->mt_attri->* WITH KEY name = `MV_SHARED` TRANSPORTING NO FIELDS.
    temp154 = sy-subrc.
    temp87 = boolc( temp154 = 0 ).
    lv_alias_row = temp87.
    READ TABLE mo_cont->mt_attri->* WITH KEY name = `LIF_INTF_ALIAS~MV_SHARED` TRANSPORTING NO FIELDS.
    temp155 = sy-subrc.
    temp88 = boolc( temp155 = 0 ).
    lv_intf_row = temp88.
    cl_abap_unit_assert=>assert_differs( exp = lv_alias_row
                                         act = lv_intf_row ).

    " written once, out and back
    lr_alias = alias_ref( ).
    lr_alias->* = `out`.
    lv_member = substring( val = lv_path
                                 off = 1 ).
    CREATE OBJECT temp156 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = model( ).
    li_doc = /z2ui5/cl_ui5_ajs=>parse( temp156->main_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( li_doc->members( `/` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `out`
                                        act = li_doc->get_string( lv_path ) ).
    CREATE OBJECT temp631 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = model( ).
    temp631->main_json_to_attri( /z2ui5/cl_ui5_ajs=>parse( |\{"{ lv_member }":"in"\}| ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `in`
                                                                         act = mo_app->lif_intf_alias~mv_shared ).

  ENDMETHOD.

  METHOD alias_ref.
    GET REFERENCE OF mo_app->mv_shared INTO result.
  ENDMETHOD.

  METHOD alias_dedupe_by_reference.

    " the class pass wrote the alias's row - the interface spelling of the
    " same data object is not added next to it, another one is
    DATA lt_result TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp632 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp633 TYPE abap_attrdescr_tab.
    DATA temp634 LIKE LINE OF temp633.
    DATA lt_descr LIKE temp633.
    DATA temp1 TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp89 TYPE xsdboolean.
    DATA temp18 LIKE sy-subrc.
    DATA temp90 TYPE xsdboolean.
    DATA temp19 LIKE sy-subrc.
    CLEAR temp632.
    temp632-name = `MV_SHARED`.
    INSERT temp632 INTO TABLE lt_result.
    CLEAR temp633.
    temp634-name = `LIF_INTF_ALIAS~MV_SHARED`.
    temp634-visibility = /z2ui5/cl_ui5_util_context=>cv_objectdescr_public.
    temp634-is_interface = abap_true.
    INSERT temp634 INTO TABLE temp633.
    temp634-name = `LIF_INTF_ATTR~MV_INTF`.
    temp634-visibility = /z2ui5/cl_ui5_util_context=>cv_objectdescr_public.
    temp634-is_interface = abap_true.
    INSERT temp634 INTO TABLE temp633.
    lt_descr = temp633.

    temp1 = model( ).
    temp1->diss_oref_intf( EXPORTING it_attri  = lt_descr
                                        iv_prefix = ``
                                        iv_parent = ``
                              CHANGING  ct_result = lt_result ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_result ) ).
    READ TABLE lt_result WITH KEY name = `LIF_INTF_ALIAS~MV_SHARED` TRANSPORTING NO FIELDS.
    temp18 = sy-subrc.
    temp89 = boolc( temp18 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp89 ).
    READ TABLE lt_result WITH KEY name = `LIF_INTF_ATTR~MV_INTF` TRANSPORTING NO FIELDS.
    temp19 = sy-subrc.
    temp90 = boolc( temp19 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp90 ).

  ENDMETHOD.

  METHOD intf_survives_refresh.

    DATA temp635 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp636> LIKE LINE OF mo_cont->mt_attri->*.
    DATA temp637 LIKE sy-tabix.
    DATA temp638 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp635.
bind( temp635 ).

    " the next roundtrip: a fresh model instance over the draft's rows,
    " rebuilt - the bound interface row is found again, bound
    lo_model = model( ).
    lo_model->main_attri_refresh( ).
    temp637 = sy-tabix.
    READ TABLE mo_cont->mt_attri->* WITH KEY name = `LIF_INTF_ATTR~MV_INTF` ASSIGNING <temp636>.
    sy-tabix = temp637.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = <temp636>-bind ).
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp638.
lr_row = lo_model->main_attri_search( temp638 ).
    cl_abap_unit_assert=>assert_equals( exp = `LIF_INTF_ATTR~MV_INTF`
                                        act = lr_row->name ).

  ENDMETHOD.

  METHOD intf_dref_save_load.

    FIELD-SYMBOLS <tab> TYPE lif_intf_attr=>ty_t_row.
    DATA temp639 TYPE lif_intf_attr=>ty_s_row.
    DATA temp640 LIKE REF TO <tab>.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_before TYPE string.
    DATA temp157 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp641 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp642 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp643 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    " CREATE DATA ... LIKE, not NEW: the downport writes the NEW of a type
    " of a local interface as CREATE OBJECT ... TYPE lif_intf_attr, and the
    " transpiled runtime refuses CREATE DATA ... TYPE lif_intf_attr=>ty_t_row
    CREATE DATA mo_app->lif_intf_attr~mr_intf LIKE mo_app->lif_intf_attr~mt_intf.
    ASSIGN mo_app->lif_intf_attr~mr_intf->* TO <tab>.
    CLEAR temp639.
    temp639-name = `R`.
    temp639-qty = 3.
    INSERT temp639 INTO TABLE <tab>.
    GET REFERENCE OF <tab> INTO temp640.
cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MR_INTF/*`
                                        act = bind( temp640 ) ).

    " the draft: the data reference is detached and its payload written,
    " the load puts it back - by the row's name, `~` and all
    lo_model = model( ).
    CREATE OBJECT temp157 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_before = temp157->main_json_stringify( ).
    CREATE OBJECT temp641 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp641->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->lif_intf_attr~mr_intf ).
    CREATE OBJECT temp642 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp642->main_attri_db_load( ).
    cl_abap_unit_assert=>assert_bound( mo_app->lif_intf_attr~mr_intf ).
    CREATE OBJECT temp643 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = model( ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp643->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD no_attribute_still_refused.

    DATA lv_local TYPE string.
        DATA temp644 LIKE REF TO lv_local.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp91 TYPE xsdboolean.

    TRY.
        GET REFERENCE OF lv_local INTO temp644.
bind( temp644 ).
        cl_abap_unit_assert=>fail( `a local variable is no attribute` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp91 = boolc( lx->get_text( ) CS `BINDING_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp91
                                          msg = lx->get_text( ) ).
    ENDTRY.

  ENDMETHOD.

ENDCLASS.
