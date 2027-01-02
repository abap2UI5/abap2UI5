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

    " rows that share a sort key, and a keyed table with no sort order
    TYPES:
      BEGIN OF ty_s_grp,
        grp  TYPE i,
        name TYPE string,
      END OF ty_s_grp.
    TYPES ty_t_grp_sorted TYPE SORTED TABLE OF ty_s_grp WITH NON-UNIQUE KEY grp.
    TYPES ty_t_grp_hashed TYPE HASHED TABLE OF ty_s_grp WITH UNIQUE KEY name.
    DATA mt_grp_sorted TYPE ty_t_grp_sorted.
    DATA mt_grp_hashed TYPE ty_t_grp_hashed.

    "! the names of mt_grp_sorted in table order, blank separated
    METHODS grp_sorted_names
      RETURNING
        VALUE(result) TYPE string.
    "! ... and of mt_grp_hashed
    METHODS grp_hashed_names
      RETURNING
        VALUE(result) TYPE string.
ENDCLASS.


CLASS ltcl_app_typed IMPLEMENTATION.

  METHOD grp_sorted_names.
    DATA temp1 LIKE LINE OF mt_grp_sorted.
    DATA lr_row LIKE REF TO temp1.
    LOOP AT mt_grp_sorted REFERENCE INTO lr_row.
      result = |{ result } { lr_row->name }|.
    ENDLOOP.
    result = condense( result ).
  ENDMETHOD.

  METHOD grp_hashed_names.
    DATA temp2 LIKE LINE OF mt_grp_hashed.
    DATA lr_row LIKE REF TO temp2.
    LOOP AT mt_grp_hashed REFERENCE INTO lr_row.
      result = |{ result } { lr_row->name }|.
    ENDLOOP.
    result = condense( result ).
  ENDMETHOD.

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
        ts    TYPE timestamp,
        tsl   TYPE timestampl,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.

    DATA mt_row TYPE ty_t_row.
    DATA ms_row TYPE ty_s_row.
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

    " a fixed-length text: the field holds three characters and no more
    TYPES ty_code TYPE c LENGTH 3.
    TYPES:
      BEGIN OF ty_s_code,
        code   TYPE ty_code,
        name   TYPE string,
        s_form TYPE ty_s_form,
      END OF ty_s_code.
    TYPES ty_t_code TYPE STANDARD TABLE OF ty_s_code WITH DEFAULT KEY.
    DATA mv_code    TYPE ty_code.
    DATA ms_code    TYPE ty_s_code.
    DATA mt_code    TYPE ty_t_code.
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
" up. The forms and the numbering follow the test plan (S01-S32).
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
    " S31 three drefs on ONE anonymous STRUCTURE - the third sits in the
    " helper's helper (mo_inner->mo_deeper) - and S32 two drefs on ONE
    " anonymous elementary value: S12 without a table to pair on
    DATA mr_shared_struc_a TYPE REF TO data.
    DATA mr_shared_struc_b TYPE REF TO data.
    DATA mr_shared_elem_a  TYPE REF TO data.
    DATA mr_shared_elem_b  TYPE REF TO data.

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
    DATA temp3 TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp4 LIKE LINE OF temp3.
    DATA temp5 TYPE ltcl_app_shapes=>ty_t_sorted.
    DATA temp6 LIKE LINE OF temp5.
    DATA temp7 TYPE string_table.
    DATA temp9 TYPE ltcl_app_shapes=>ty_t_nested.
    DATA temp10 LIKE LINE OF temp9.
    DATA temp1 TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp2 LIKE LINE OF temp1.
    DATA temp8 TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp20 LIKE LINE OF temp8.
    DATA temp11 TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp12 LIKE LINE OF temp11.
    DATA temp13 TYPE REF TO cl_abap_structdescr.
    DATA lo_line LIKE temp13.
    DATA lt_comp TYPE abap_component_tab.
    DATA lv_flag TYPE c LENGTH 1.
    DATA temp14 TYPE abap_componentdescr.
    DATA temp22 TYPE REF TO cl_abap_datadescr.
    DATA lo_struc TYPE REF TO cl_abap_structdescr.
    DATA lo_tab TYPE REF TO cl_abap_tabledescr.
    DATA temp15 TYPE ltcl_shp_inner=>ty_t_row.
    DATA temp16 LIKE LINE OF temp15.
    DATA lt_nested_comp TYPE abap_component_tab.
    DATA temp17 TYPE abap_componentdescr.
    DATA temp23 TYPE REF TO cl_abap_datadescr.
    DATA temp18 TYPE abap_componentdescr.
    DATA temp24 TYPE REF TO cl_abap_datadescr.
    DATA lo_nested TYPE REF TO cl_abap_structdescr.
    FIELD-SYMBOLS <row_ref> TYPE ltcl_app_shapes=>ty_s_row_ref.
    DATA temp19 TYPE REF TO ltcl_shp_inner.
    FIELD-SYMBOLS <temp20> LIKE LINE OF mt_apps.
    DATA temp21 LIKE sy-tabix.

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

    CLEAR temp3.
    temp4-col1 = `a`.
    temp4-col2 = 1.
    INSERT temp4 INTO TABLE temp3.
    temp4-col1 = `b`.
    temp4-col2 = 2.
    INSERT temp4 INTO TABLE temp3.
    mt_std     = temp3.
    CLEAR temp5.
    temp6-col1 = `x`.
    temp6-col2 = 9.
    INSERT temp6 INTO TABLE temp5.
    temp6-col1 = `y`.
    temp6-col2 = 8.
    INSERT temp6 INTO TABLE temp5.
    mt_sorted  = temp5.
    CLEAR temp7.
    INSERT `one` INTO TABLE temp7.
    INSERT `two` INTO TABLE temp7.
    mt_strings = temp7.
    CLEAR temp9.
    temp10-id = `n1`.
    CLEAR temp1.
    temp2-col1 = `n1a`.
    temp2-col2 = 1.
    INSERT temp2 INTO TABLE temp1.
    temp10-t_items = temp1.
    INSERT temp10 INTO TABLE temp9.
    temp10-id = `n2`.
    CLEAR temp8.
    temp20-col1 = `n2a`.
    temp20-col2 = 2.
    INSERT temp20 INTO TABLE temp8.
    temp20-col1 = `n2b`.
    temp20-col2 = 3.
    INSERT temp20 INTO TABLE temp8.
    temp10-t_items = temp8.
    INSERT temp10 INTO TABLE temp9.
    mt_nested  = temp9.

    CREATE DATA mr_typed_tab.
    CLEAR temp11.
    temp12-col1 = `typed`.
    temp12-col2 = 7.
    INSERT temp12 INTO TABLE temp11.
    mr_typed_tab->* = temp11.
    CREATE DATA mr_typed_struc.
    CLEAR mr_typed_struc->*.
    mr_typed_struc->*-col1 = `typed-struc`.
    mr_typed_struc->*-col2 = 8.
    CREATE DATA mr_typed_elem.
    mr_typed_elem->* = `typed-elem`.

    " the anonymous line type of a runtime-built table: the components of a
    " known structure plus a field that exists in NO dictionary (SELKZ in
    " the samples)
    temp13 ?= cl_abap_typedescr=>describe_by_data( ms_flat ).
    lo_line = temp13.
    lt_comp = lo_line->get_components( ).
    " c LENGTH 1, not abap_bool: a type-pool type carries a full absolute
    " name (\TYPE-POOL=ABAP\TYPE=ABAP_BOOL) that S-RTTI resolves by name -
    " fine on a system, unknown to the NodeJS runtime, which only answers
    " for the built-in types by their anonymous names
    CLEAR temp14.
    temp14-name = `SELKZ`.
    temp22 ?= cl_abap_datadescr=>describe_by_data( lv_flag ).
    temp14-type = temp22.
    INSERT temp14 INTO TABLE lt_comp.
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
    CLEAR temp15.
    temp16-col1 = `own`.
    temp16-col2 = 5.
    INSERT temp16 INTO TABLE temp15.
    mo_inner->mt_own    = temp15.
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
    CLEAR temp17.
    temp17-name = `ID`.
    temp23 ?= cl_abap_datadescr=>describe_by_data( mv_string ).
    temp17-type = temp23.
    INSERT temp17 INTO TABLE lt_nested_comp.
    CLEAR temp18.
    temp18-name = `T_ITEMS`.
    temp24 ?= cl_abap_datadescr=>describe_by_data( mt_std ).
    temp18-type = temp24.
    INSERT temp18 INTO TABLE lt_nested_comp.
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

    " one anonymous structure, three references - two here, one in the
    " helper's helper - and one anonymous value, two references
    CREATE DATA mr_shared_struc_a TYPE HANDLE lo_nested.
    ASSIGN mr_shared_struc_a->* TO <row>.
    ASSIGN COMPONENT `ID` OF STRUCTURE <row> TO <elem>.
    IF sy-subrc = 0.
      <elem> = `shared-struc`.
    ENDIF.
    ASSIGN COMPONENT `T_ITEMS` OF STRUCTURE <row> TO <tab>.
    IF sy-subrc = 0.
      <tab> = mt_std.
    ENDIF.
    mr_shared_struc_b = mr_shared_struc_a.
    mo_inner->mo_deeper->mr_shared = mr_shared_struc_a.

    CREATE DATA mr_shared_elem_a TYPE string.
    ASSIGN mr_shared_elem_a->* TO <elem>.
    <elem> = `shared-elem`.
    mr_shared_elem_b = mr_shared_elem_a.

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

    CREATE OBJECT temp19 TYPE ltcl_shp_inner.
    INSERT temp19 INTO TABLE mt_apps.
    temp21 = sy-tabix.
    READ TABLE mt_apps INDEX 1 ASSIGNING <temp20>.
    sy-tabix = temp21.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp20>->mv_inner = `in-table`.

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
    DATA temp22 TYPE REF TO cl_abap_structdescr.
    DATA lo_line LIKE temp22.
    DATA lt_comp TYPE abap_component_tab.
    DATA temp23 TYPE abap_componentdescr.
    DATA temp25 TYPE REF TO cl_abap_datadescr.
    DATA lo_tab TYPE REF TO cl_abap_tabledescr.
    temp22 ?= cl_abap_typedescr=>describe_by_data( ls_line ).
    lo_line = temp22.
    lt_comp = lo_line->get_components( ).
    CLEAR temp23.
    temp23-name = `SELKZ`.
    temp25 ?= cl_abap_datadescr=>describe_by_data( lv_selkz ).
    temp23-type = temp25.
    INSERT temp23 INTO TABLE lt_comp.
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
    DATA temp24 TYPE REF TO cl_abap_structdescr.
    DATA lo_line LIKE temp24.
    DATA lt_comp TYPE abap_component_tab.
    DATA temp25 TYPE abap_componentdescr.
    DATA temp26 TYPE REF TO cl_abap_datadescr.
    DATA lo_tab TYPE REF TO cl_abap_tabledescr.
    temp24 ?= cl_abap_typedescr=>describe_by_data( ls_line ).
    lo_line = temp24.
    lt_comp = lo_line->get_components( ).
    CLEAR temp25.
    temp25-name = `SELKZ`.
    temp26 ?= cl_abap_datadescr=>describe_by_data( lv_selkz ).
    temp25-type = temp26.
    INSERT temp25 INTO TABLE lt_comp.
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
    DATA temp26 LIKE sy-subrc.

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
    temp26 = sy-subrc.
    IF NOT temp26 = 0.
      INSERT result->name INTO TABLE mt_bound.
    ENDIF.

  ENDMETHOD.

  METHOD bind_all.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA temp27 LIKE REF TO mo_app->mv_string.
    DATA temp28 LIKE REF TO mo_app->mv_int.
    DATA temp29 LIKE REF TO mo_app->mv_packed.
    DATA temp30 LIKE REF TO mo_app->mv_date.
    DATA temp31 LIKE REF TO mo_app->mv_time.
    DATA temp32 LIKE REF TO mo_app->mv_bool.
    DATA temp33 LIKE REF TO mo_app->mv_markup.
    DATA temp34 LIKE REF TO mo_app->ms_flat.
    DATA temp35 LIKE REF TO mo_app->ms_deep-l1-l2-l3-v4.
    DATA temp36 LIKE REF TO mo_app->mt_std.
    DATA temp37 LIKE REF TO mo_app->mt_sorted.
    DATA temp38 LIKE REF TO mo_app->mt_strings.
    DATA temp39 LIKE REF TO mo_app->mt_nested.
    DATA temp40 LIKE REF TO mo_app->mr_typed_struc->col1.
    DATA temp41 LIKE REF TO mo_app->mo_inner->mv_inner.
    DATA temp42 LIKE REF TO mo_app->mo_inner->mt_own.
    DATA temp43 LIKE REF TO mo_app->mo_inner->mo_deeper->mv_inner.
    DATA temp44 LIKE REF TO mo_app->mo_inner_2->mv_inner.
    DATA temp45 LIKE REF TO mo_app->ms_with_oref-o_obj->mv_inner.
    DATA temp46 TYPE REF TO data.

    CLEAR mt_bound.

    " S01
    GET REFERENCE OF mo_app->mv_string INTO temp27.
bind( temp27 ).
    GET REFERENCE OF mo_app->mv_int INTO temp28.
bind( temp28 ).
    GET REFERENCE OF mo_app->mv_packed INTO temp29.
bind( temp29 ).
    GET REFERENCE OF mo_app->mv_date INTO temp30.
bind( temp30 ).
    GET REFERENCE OF mo_app->mv_time INTO temp31.
bind( temp31 ).
    GET REFERENCE OF mo_app->mv_bool INTO temp32.
bind( temp32 ).
    GET REFERENCE OF mo_app->mv_markup INTO temp33.
bind( temp33 ).
    " S02/S03 - the structure and a leaf four levels down
    GET REFERENCE OF mo_app->ms_flat INTO temp34.
bind( temp34 ).
    GET REFERENCE OF mo_app->ms_deep-l1-l2-l3-v4 INTO temp35.
bind( temp35 ).
    " S04-S07
    GET REFERENCE OF mo_app->mt_std INTO temp36.
bind( temp36 ).
    GET REFERENCE OF mo_app->mt_sorted INTO temp37.
bind( temp37 ).
    GET REFERENCE OF mo_app->mt_strings INTO temp38.
bind( temp38 ).
    GET REFERENCE OF mo_app->mt_nested INTO temp39.
bind( temp39 ).
    " S08 - the dereferenced data, exactly what _bind( <fs> ) hands over
    bind( mo_app->mr_typed_tab ).
    GET REFERENCE OF mo_app->mr_typed_struc->col1 INTO temp40.
bind( temp40 ).
    bind( mo_app->mr_typed_elem ).
    " S09/S10
    bind( mo_app->mr_handle_tab ).
    bind( mo_model->attri_get_val_ref( `MR_HANDLE_STRUC->COL1` ) ).
    bind( mo_app->mr_elem ).
    " S12 - the shared table through the helper's reference
    bind( mo_app->mo_inner->mr_shared ).
    " S14 - data inside the helper and its chain
    GET REFERENCE OF mo_app->mo_inner->mv_inner INTO temp41.
bind( temp41 ).
    GET REFERENCE OF mo_app->mo_inner->mt_own INTO temp42.
bind( temp42 ).
    GET REFERENCE OF mo_app->mo_inner->mo_deeper->mv_inner INTO temp43.
bind( temp43 ).
    " S26 - the table inside the anonymous structure
    bind( mo_model->attri_get_val_ref( `MR_HANDLE_NESTED->T_ITEMS` ) ).
    " S27 - the typed table, reached through the second helper's reference
    GET REFERENCE OF mo_app->mo_inner_2->mv_inner INTO temp44.
bind( temp44 ).
    " S19/S20 - through the component
    GET REFERENCE OF mo_app->ms_with_oref-o_obj->mv_inner INTO temp45.
bind( temp45 ).
    ASSIGN mo_app->ms_with_dref-r_tab->* TO <tab>.
    GET REFERENCE OF <tab> INTO temp46.
bind( temp46 ).
    " S31/S32 - the shared structure and the shared value, each through a
    " reference that does not own it
    bind( mo_model->attri_get_val_ref( `MR_SHARED_STRUC_A->ID` ) ).
    bind( mo_app->mr_shared_elem_a ).

  ENDMETHOD.

  METHOD roundtrip.

    DATA temp47 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp48 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    CREATE OBJECT temp47 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp47->main_attri_db_save_srtti( ).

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
    CREATE OBJECT temp48 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp48->main_attri_db_load( ).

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

    DATA temp49 LIKE sy-subrc.
    DATA temp2 TYPE xsdboolean.
    READ TABLE mr_attri->* WITH KEY name = iv_name TRANSPORTING NO FIELDS.
    temp49 = sy-subrc.
    temp2 = boolc( temp49 = 0 ).
    result = temp2.

  ENDMETHOD.

  METHOD inv_types_known.

    " I1 - every row knows its type across the draft: the absolute name
    " travels as a string on the row (the search prefilters by it), while
    " the descriptor object is rebuilt only where the restore parses a
    " payload. A row without a name is a legacy draft (no TYPE_NAME
    " component) - not a state a roundtrip may produce
    DATA temp50 LIKE LINE OF mr_attri->*.
    DATA lr_attri LIKE REF TO temp50.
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
    DATA temp51 LIKE LINE OF mr_attri->*.
    DATA lr_attri LIKE REF TO temp51.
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
    DATA temp9 TYPE xsdboolean.
    DATA temp10 TYPE xsdboolean.
    DATA temp11 TYPE xsdboolean.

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
    " ...and an anonymous STRUCTURE and an anonymous elementary value are
    " shared like the anonymous table (S31, S32)
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_shared_struc_a
                                       msg = `I4: mr_shared_struc_a lost` ).
    temp9 = boolc( mo_app->mr_shared_struc_a = mo_app->mr_shared_struc_b ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp9
                                      msg = `I4: mr_shared_struc_a and mr_shared_struc_b are two objects now` ).
    temp10 = boolc( mo_app->mr_shared_struc_a = mo_app->mo_inner->mo_deeper->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp10
                                      msg = `I4: the helper's reference at the shared structure is a copy` ).
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_shared_elem_a
                                       msg = `I4: mr_shared_elem_a lost` ).
    temp11 = boolc( mo_app->mr_shared_elem_a = mo_app->mr_shared_elem_b ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp11
                                      msg = `I4: mr_shared_elem_a and mr_shared_elem_b are two objects now` ).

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
      DATA temp12 TYPE xsdboolean.
    CREATE OBJECT temp27 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_after = temp27->main_json_stringify( ).
    cl_abap_unit_assert=>assert_equals( act = lv_after
                                        exp = iv_before
                                        msg = `I2: the model changed across the draft` ).
    LOOP AT mt_bound INTO lv_name.
      lv_key = substring( val = row( lv_name )-name_client
                                off = 1 ).
      temp12 = boolc( lv_after CS |"{ lv_key }"| ).
      cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp12
                                        msg = |I6: { lv_name } missing from the model| ).
    ENDLOOP.

  ENDMETHOD.

  METHOD inv_srtti_cleared.

    " I8 - a successful restore leaves no payload behind
    DATA temp52 LIKE LINE OF mr_attri->*.
    DATA lr_attri LIKE REF TO temp52.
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
    " the same for an anonymous structure and an anonymous elementary value:
    " one reference owns the object, the others name it
    METHODS shared_object_one_owner  FOR TESTING RAISING cx_static_check.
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
    DATA temp53 TYPE string_table.
    DATA lt_expected LIKE temp53.
    DATA lv_name LIKE LINE OF lt_expected.
    DATA temp13 TYPE xsdboolean.
    DATA temp1 LIKE sy-subrc.

    mo_model->main_attri_refresh( ).

    CLEAR temp53.
    INSERT `MV_STRING` INTO TABLE temp53.
    INSERT `MV_PACKED` INTO TABLE temp53.
    INSERT `MV_XSTR` INTO TABLE temp53.
    INSERT `MV_MARKUP` INTO TABLE temp53.
    INSERT `MS_FLAT` INTO TABLE temp53.
    INSERT `MS_FLAT-COL1` INTO TABLE temp53.
    INSERT `MS_DEEP` INTO TABLE temp53.
    INSERT `MS_DEEP-L1` INTO TABLE temp53.
    INSERT `MS_DEEP-L1-L2` INTO TABLE temp53.
    INSERT `MS_DEEP-L1-L2-L3` INTO TABLE temp53.
    INSERT `MS_DEEP-L1-L2-L3-V4` INTO TABLE temp53.
    INSERT `MT_STD` INTO TABLE temp53.
    INSERT `MT_SORTED` INTO TABLE temp53.
    INSERT `MT_STRINGS` INTO TABLE temp53.
    INSERT `MT_NESTED` INTO TABLE temp53.
    INSERT `MR_TYPED_TAB` INTO TABLE temp53.
    INSERT `MR_TYPED_TAB->*` INTO TABLE temp53.
    INSERT `MR_TYPED_STRUC` INTO TABLE temp53.
    INSERT `MR_TYPED_STRUC->COL1` INTO TABLE temp53.
    INSERT `MR_TYPED_ELEM` INTO TABLE temp53.
    INSERT `MR_TYPED_ELEM->*` INTO TABLE temp53.
    INSERT `MR_HANDLE_TAB` INTO TABLE temp53.
    INSERT `MR_HANDLE_TAB->*` INTO TABLE temp53.
    INSERT `MR_HANDLE_STRUC` INTO TABLE temp53.
    INSERT `MR_HANDLE_STRUC->SELKZ` INTO TABLE temp53.
    INSERT `MR_ELEM` INTO TABLE temp53.
    INSERT `MR_ELEM->*` INTO TABLE temp53.
    INSERT `MR_ALIAS_STRUC` INTO TABLE temp53.
    INSERT `MR_ALIAS_STRUC->COL1` INTO TABLE temp53.
    INSERT `MR_ALIAS_TAB` INTO TABLE temp53.
    INSERT `MR_ALIAS_TAB->*` INTO TABLE temp53.
    INSERT `MR_SHARED_A` INTO TABLE temp53.
    INSERT `MR_SHARED_A->*` INTO TABLE temp53.
    INSERT `MR_SHARED_B->*` INTO TABLE temp53.
    INSERT `MR_REF_REF` INTO TABLE temp53.
    INSERT `MO_INNER` INTO TABLE temp53.
    INSERT `MO_INNER->MV_INNER` INTO TABLE temp53.
    INSERT `MO_INNER->MT_OWN` INTO TABLE temp53.
    INSERT `MO_INNER->MR_SHARED` INTO TABLE temp53.
    INSERT `MO_INNER->MR_SHARED->*` INTO TABLE temp53.
    INSERT `MO_INNER->MO_DEEPER` INTO TABLE temp53.
    INSERT `MO_INNER->MO_DEEPER->MV_INNER` INTO TABLE temp53.
    INSERT `MO_DEAD` INTO TABLE temp53.
    INSERT `MO_DEAD->MV_TEXT` INTO TABLE temp53.
    INSERT `MS_WITH_OREF-O_OBJ` INTO TABLE temp53.
    INSERT `MS_WITH_OREF-O_OBJ->MV_INNER` INTO TABLE temp53.
    INSERT `MS_WITH_DREF-R_TAB` INTO TABLE temp53.
    INSERT `MS_WITH_DREF-R_TAB->*` INTO TABLE temp53.
    INSERT `MT_ROWS_REF` INTO TABLE temp53.
    INSERT `MT_COMP` INTO TABLE temp53.
    INSERT `MT_APPS` INTO TABLE temp53.
    INSERT `MI_APP` INTO TABLE temp53.
    INSERT `MR_HANDLE_NESTED` INTO TABLE temp53.
    INSERT `MR_HANDLE_NESTED->ID` INTO TABLE temp53.
    INSERT `MR_HANDLE_NESTED->T_ITEMS` INTO TABLE temp53.
    INSERT `MO_INNER_2` INTO TABLE temp53.
    INSERT `MO_INNER_2->MR_SHARED` INTO TABLE temp53.
    lt_expected = temp53.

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
    temp13 = boolc( temp1 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp13 ). "#EC CI_SORTSEQ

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

  METHOD shared_object_one_owner.

    mo_model->main_attri_refresh( ).

    " the reference that sorts last owns the structure; the others name the
    " object behind it, and their rows the owner's rows
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_B` )-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->*`
                                        act = row( `MR_SHARED_STRUC_A` )-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->*`
                                        act = row( `MO_INNER->MO_DEEPER->MR_SHARED` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_B->ID` )-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->ID`
                                        act = row( `MR_SHARED_STRUC_A->ID` )-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->T_ITEMS`
                                        act = row( `MO_INNER->MO_DEEPER->MR_SHARED->T_ITEMS` )-name_ref ).
    " the elementary value
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_ELEM_B` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_ELEM_B->*` )-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_ELEM_B->*`
                                        act = row( `MR_SHARED_ELEM_A` )-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_ELEM_B->*`
                                        act = row( `MR_SHARED_ELEM_A->*` )-name_ref ).
    " a reference at an object of its own owns it...
    cl_abap_unit_assert=>assert_initial( row( `MR_HANDLE_STRUC` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_ELEM` )-name_ref ).
    " ...and the references at a shared TABLE stay with the table pairing:
    " the alias is their `->*` row, not the reference
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_A` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_ALIAS_TAB` )-name_ref ).

  ENDMETHOD.

  METHOD deep_struct_every_level.

    " sample 138: a leaf seven components down, every level of the same name
    DATA lo_app TYPE REF TO ltcl_app_samples.
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp55 LIKE REF TO lt_attri.
DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp14 TYPE xsdboolean.
    DATA temp2 LIKE sy-subrc.
    DATA temp15 TYPE xsdboolean.
    DATA temp3 LIKE sy-subrc.
    CREATE OBJECT lo_app TYPE ltcl_app_samples.
    GET REFERENCE OF lt_attri INTO temp55.
CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = temp55 app = lo_app.
    lo_model->main_attri_refresh( ).

    READ TABLE lt_attri WITH KEY name = `MS_DATA-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-VAL` TRANSPORTING NO FIELDS.
    temp2 = sy-subrc.
    temp14 = boolc( temp2 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp14 ).
    READ TABLE lt_attri WITH KEY check_dissolved = abap_false TRANSPORTING NO FIELDS.
    temp3 = sy-subrc.
    temp15 = boolc( temp3 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp15 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD cycle_self_ends.
    DATA lv_deepest TYPE i.
    DATA temp56 LIKE LINE OF mr_attri->*.
    DATA lr_attri LIKE REF TO temp56.
      DATA lv_hops TYPE i.
    DATA temp16 TYPE xsdboolean.
    DATA temp17 TYPE xsdboolean.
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
    temp16 = boolc( lv_deepest <= 5 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp16
                                      msg = |the cycle ran { lv_deepest } hops deep| ).
    READ TABLE mr_attri->* WITH KEY check_dissolved = abap_false TRANSPORTING NO FIELDS.
    temp4 = sy-subrc.
    temp17 = boolc( temp4 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp17 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD cycle_two_objects_ends.
    DATA lv_deepest TYPE i.
    DATA temp57 LIKE LINE OF mr_attri->*.
    DATA lr_attri LIKE REF TO temp57.
      DATA lv_hops TYPE i.
    DATA temp18 TYPE xsdboolean.
    DATA temp19 TYPE xsdboolean.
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
    temp18 = boolc( lv_deepest <= 5 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp18 ).
    READ TABLE mr_attri->* WITH KEY check_dissolved = abap_false TRANSPORTING NO FIELDS.
    temp5 = sy-subrc.
    temp19 = boolc( temp5 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp19 ). "#EC CI_SORTSEQ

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
    DATA temp58 LIKE REF TO lo_other->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    CREATE OBJECT lo_other TYPE ltcl_app_shapes.
    lo_other->mv_string = `other`.
    mo_app->mi_app = lo_other.
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MI_APP->MV_STRING` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MI_APP->MT_STD` ) ).
    GET REFERENCE OF lo_other->mv_string INTO temp58.
lr_attri = mo_model->main_attri_search( temp58 ).
    cl_abap_unit_assert=>assert_equals( exp = `MI_APP->MV_STRING`
                                        act = lr_attri->name ).

  ENDMETHOD.

  METHOD refresh_keeps_bindings.

    DATA temp59 LIKE REF TO mo_app->ms_flat.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp60 LIKE REF TO mo_app->mv_string.
DATA lr_json TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_after TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    GET REFERENCE OF mo_app->ms_flat INTO temp59.
lr_attri = bind( temp59 ).
    CREATE OBJECT lr_attri->custom_filter TYPE ltcl_shp_filter.
    lr_attri->check_json    = abap_false.
    GET REFERENCE OF mo_app->mv_string INTO temp60.
lr_json = bind( temp60 ).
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
    DATA temp61 LIKE REF TO mo_app->mv_string.

    " the app creates its helper AFTER the first bind (sample 117: mo_app is
    " created in render_sub_app, the host's own view was bound before)
    CLEAR mo_app->mi_app.
    GET REFERENCE OF mo_app->mv_string INTO temp61.
bind( temp61 ).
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
    METHODS shared_object_binds_owner FOR TESTING RAISING cx_static_check.
    " a reference itself is refused (sample 343)
    METHODS reference_itself_refused  FOR TESTING RAISING cx_static_check.
    " a leaf deeper than one dissolve pass reaches (sample 138)
    METHODS deep_leaf_found           FOR TESTING RAISING cx_static_check.
    " a leaf two levels below a reference INTO a structure binds as the
    " owner's leaf - the rows under a struct alias know their owner at
    " every depth, not only at the first
    METHODS alias_grandchild_as_owner FOR TESTING RAISING cx_static_check.
    " a path that repeats the alias' prefix loses it once, not every time
    METHODS alias_prefix_cut_once FOR TESTING RAISING cx_static_check.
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
    DATA temp62 LIKE REF TO mo_app->mv_string.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    FIELD-SYMBOLS <idx> TYPE /z2ui5/cl_ui5_srv_model=>ty_s_ref_idx.
    DATA temp20 TYPE xsdboolean.
    DATA lr_val LIKE REF TO mo_app->mv_string.
    DATA temp21 TYPE xsdboolean.
    DATA temp63 LIKE REF TO mo_app->mv_string.
DATA lr_again TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp22 TYPE xsdboolean.
    GET REFERENCE OF mo_app->mv_string INTO temp62.
lr_row = bind( temp62 ).

    READ TABLE mo_model->mt_ref_idx WITH KEY name = `MV_STRING` ASSIGNING <idx>.
    temp20 = boolc( <idx> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp20
                                      msg = `the resolved row was not indexed` ).
    GET REFERENCE OF mo_app->mv_string INTO lr_val.
    temp21 = boolc( <idx>-ref = lr_val ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp21 ).

    " the second search lands on the same row
    GET REFERENCE OF mo_app->mv_string INTO temp63.
lr_again = mo_model->main_attri_search( temp63 ).
    temp22 = boolc( lr_again = lr_row ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp22 ).

  ENDMETHOD.

  METHOD every_form_found.
    DATA lv_name LIKE LINE OF mt_bound.

    bind_all( ).

    " every form landed on a row of its own, and each is found again
    cl_abap_unit_assert=>assert_equals( exp = 29
                                        act = lines( mt_bound ) ).
    LOOP AT mt_bound INTO lv_name.
      cl_abap_unit_assert=>assert_equals( exp = abap_true
                                          act = row( lv_name )-bind
                                          msg = |{ lv_name } is not bound| ).
    ENDLOOP.
    inv_search_finds_bound( ).

  ENDMETHOD.

  METHOD address_per_form.
    DATA temp64 LIKE REF TO mo_app->mv_string.
DATA temp23 TYPE xsdboolean.
    DATA temp24 TYPE xsdboolean.
    DATA temp65 LIKE REF TO mo_app->mo_inner->mv_inner.
DATA temp25 TYPE xsdboolean.
    DATA temp26 TYPE xsdboolean.
    DATA temp66 LIKE REF TO mo_app->ms_deep-l1-l2-l3-v4.
DATA temp27 TYPE xsdboolean.
    DATA temp67 LIKE REF TO mo_app->mr_typed_struc->col1.
DATA temp28 TYPE xsdboolean.

    mo_model->main_attri_refresh( ).

    GET REFERENCE OF mo_app->mv_string INTO temp64.
temp23 = boolc( mo_model->attri_get_val_ref( `MV_STRING` ) = temp64 ).
cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp23 ).
    temp24 = boolc( mo_model->attri_get_val_ref( `MR_ELEM->*` ) = mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp24 ).
    GET REFERENCE OF mo_app->mo_inner->mv_inner INTO temp65.
temp25 = boolc( mo_model->attri_get_val_ref( `MO_INNER->MV_INNER` ) = temp65 ).
cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp25 ).
    temp26 = boolc( mo_model->attri_get_val_ref( `MO_INNER->MR_SHARED->*` ) = mo_app->mo_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp26 ).
    GET REFERENCE OF mo_app->ms_deep-l1-l2-l3-v4 INTO temp66.
temp27 = boolc( mo_model->attri_get_val_ref( `MS_DEEP-L1-L2-L3-V4` ) = temp66 ).
cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp27 ).
    GET REFERENCE OF mo_app->mr_typed_struc->col1 INTO temp67.
temp28 = boolc( mo_model->attri_get_val_ref( `MR_TYPED_STRUC->COL1` ) = temp67 ).
cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp28 ).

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

  METHOD shared_object_binds_owner.

    " whichever reference the view dereferences, the row is the owner's
    DATA lr_a TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_i TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_e TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    lr_a = mo_model->main_attri_search( mo_model->attri_get_val_ref( `MR_SHARED_STRUC_A->ID` ) ).
    lr_i = mo_model->main_attri_search( mo_model->attri_get_val_ref( `MO_INNER->MO_DEEPER->MR_SHARED->ID` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->ID`
                                        act = lr_a->name ).
    cl_abap_unit_assert=>assert_equals( exp = lr_a->name
                                        act = lr_i->name ).
    lr_e = mo_model->main_attri_search( mo_app->mr_shared_elem_a ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_ELEM_B->*`
                                        act = lr_e->name ).

  ENDMETHOD.

  METHOD reference_itself_refused.
        DATA temp68 LIKE REF TO mo_app->mr_handle_tab.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp29 TYPE xsdboolean.

    " _bind( mr_handle_tab ) hands the REFERENCE over, not the table behind
    " it - refused with a message that says what to do instead
    TRY.
        GET REFERENCE OF mo_app->mr_handle_tab INTO temp68.
mo_model->main_attri_search( temp68 ).
        cl_abap_unit_assert=>fail( `a reference itself must not be bindable` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp29 = boolc( lx->get_text( ) CS `NO DATA REFERENCES` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp29 ).
    ENDTRY.

  ENDMETHOD.

  METHOD alias_grandchild_as_owner.

    DATA lo_app TYPE REF TO ltcl_app_samples.
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp69 LIKE REF TO lt_attri.
DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lr_leaf TYPE REF TO data.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    FIELD-SYMBOLS <temp70> LIKE LINE OF lt_attri.
    DATA temp71 LIKE sy-tabix.
    FIELD-SYMBOLS <temp72> LIKE LINE OF lt_attri.
    DATA temp73 LIKE sy-tabix.
    FIELD-SYMBOLS <temp74> LIKE LINE OF lt_attri.
    DATA temp75 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_samples.
    GET REFERENCE OF lo_app->ms_data INTO lo_app->mr_alias.
    lo_app->ms_data-ms_data2-val = `two`.
    GET REFERENCE OF lt_attri INTO temp69.
CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = temp69 app = lo_app.

    " the leaf reached THROUGH the reference is the owner's leaf
    lr_leaf = lo_model->attri_get_val_ref( `MR_ALIAS->MS_DATA2-VAL` ).
    lr_attri = lo_model->main_attri_search( lr_leaf ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-VAL`
                                        act = lr_attri->name ).
    " ...because every row under the alias names the owner's path
    temp71 = sy-tabix.
    READ TABLE lt_attri WITH KEY name = `MR_ALIAS->MS_DATA2` ASSIGNING <temp70>.
    sy-tabix = temp71.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2`
                                        act = <temp70>-name_ref ).
    temp73 = sy-tabix.
    READ TABLE lt_attri WITH KEY name = `MR_ALIAS->MS_DATA2-VAL` ASSIGNING <temp72>.
    sy-tabix = temp73.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-VAL`
                                        act = <temp72>-name_ref ).
    temp75 = sy-tabix.
    READ TABLE lt_attri WITH KEY name = `MR_ALIAS->MS_DATA2-MS_DATA2-VAL` ASSIGNING <temp74>.
    sy-tabix = temp75.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-MS_DATA2-VAL`
                                        act = <temp74>-name_ref ).

  ENDMETHOD.

  METHOD alias_prefix_cut_once.

    " an object whose reference attribute is named like the attribute that
    " holds it - a linked node, MO_NEXT->MO_NEXT->MV_X. The rows below the
    " alias take the owner's path in place of the alias' prefix; cut with
    " shift_left( sub ), which takes EVERY repetition off, the second level
    " went with the first and the leaf was bound one level too high
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp76 LIKE REF TO lt_attri.
DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
DATA temp1 TYPE REF TO ltcl_app_samples.
    DATA temp77 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp78 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    FIELD-SYMBOLS <temp79> LIKE LINE OF lt_attri.
    DATA temp80 LIKE sy-tabix.
    FIELD-SYMBOLS <temp81> LIKE LINE OF lt_attri.
    DATA temp82 LIKE sy-tabix.
    GET REFERENCE OF lt_attri INTO temp76.
CREATE OBJECT temp1 TYPE ltcl_app_samples.
CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = temp76 app = temp1.
    CLEAR lt_attri.
    CLEAR temp77.
    temp77-name = `MO_NEXT->MO_NEXT->MV_X`.
    temp77-name_parent = `MO_NEXT`.
    INSERT temp77 INTO TABLE lt_attri.
    CLEAR temp78.
    temp78-name = `MO_NEXT->MV_X`.
    temp78-name_parent = `MO_NEXT`.
    INSERT temp78 INTO TABLE lt_attri.

    lo_model->refs_below_set( iv_parent = `MO_NEXT`
                              iv_from   = `MO_NEXT->`
                              iv_to     = `MO_OWNER->` ).

    temp80 = sy-tabix.
    READ TABLE lt_attri WITH KEY name = `MO_NEXT->MO_NEXT->MV_X` ASSIGNING <temp79>.
    sy-tabix = temp80.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MO_OWNER->MO_NEXT->MV_X`
                                        act = <temp79>-name_ref ).
    temp82 = sy-tabix.
    READ TABLE lt_attri WITH KEY name = `MO_NEXT->MV_X` ASSIGNING <temp81>.
    sy-tabix = temp82.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MO_OWNER->MV_X`
                                        act = <temp81>-name_ref ).

  ENDMETHOD.

  METHOD deep_leaf_found.

    DATA lo_app TYPE REF TO ltcl_app_samples.
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp83 LIKE REF TO lt_attri.
DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp84 LIKE REF TO lo_app->ms_data-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-val.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp85 LIKE REF TO lo_app->ms_data-ms_data2-val.
DATA lr_upper TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    CREATE OBJECT lo_app TYPE ltcl_app_samples.
    lo_app->ms_data-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-val = `deep`.
    GET REFERENCE OF lt_attri INTO temp83.
CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = temp83 app = lo_app.
    GET REFERENCE OF lo_app->ms_data-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-val INTO temp84.
lr_attri = lo_model->main_attri_search(
        temp84 ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-VAL`
                                        act = lr_attri->name ).
    GET REFERENCE OF lo_app->ms_data-ms_data2-val INTO temp85.
lr_upper = lo_model->main_attri_search( temp85 ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-VAL`
                                        act = lr_upper->name ).

  ENDMETHOD.

  METHOD unreachable_row_skipped.

    " a row whose o_typedescr the restore could not re-resolve - the same
    " type_kind and kind as the searched value, so the prefilter visits it
    " first, and no descriptor. It is skipped, never a CX_SY_REF_IS_INITIAL dump
    DATA temp86 LIKE REF TO mo_app->mv_string.
DATA lo_descr TYPE REF TO cl_abap_typedescr.
    DATA temp87 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp88 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    GET REFERENCE OF mo_app->mv_string INTO temp86.
lo_descr = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( temp86 ).
    CLEAR temp87.
    temp87-name = `AA_GONE`.
    temp87-check_dissolved = abap_true.
    temp87-type_kind = lo_descr->type_kind.
    temp87-kind = lo_descr->kind.
    INSERT temp87 INTO TABLE mr_attri->*.

    GET REFERENCE OF mo_app->mv_string INTO temp88.
lr_attri = mo_model->main_attri_search( temp88 ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_STRING`
                                        act = lr_attri->name ).

  ENDMETHOD.

  METHOD search_refreshes_late_obj.
    DATA temp89 LIKE REF TO mo_app->mv_string.
    DATA lo_other TYPE REF TO ltcl_app_shapes.
    DATA temp90 LIKE REF TO lo_other->mv_int.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    CLEAR mo_app->mi_app.
    GET REFERENCE OF mo_app->mv_string INTO temp89.
bind( temp89 ).
    CREATE OBJECT mo_app->mi_app TYPE ltcl_app_shapes.
    lo_other ?= mo_app->mi_app.

    " not in mt_attri yet - the search dissolves, finds nothing, refreshes
    GET REFERENCE OF lo_other->mv_int INTO temp90.
lr_attri = mo_model->main_attri_search( temp90 ).
    cl_abap_unit_assert=>assert_equals( exp = `MI_APP->MV_INT`
                                        act = lr_attri->name ).
    " and the earlier bind survived the refresh
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MV_STRING` )-bind ).

  ENDMETHOD.

  METHOD unknown_value_is_error.

    DATA lv_local TYPE string.
        DATA temp91 LIKE REF TO lv_local.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp30 TYPE xsdboolean.
    TRY.
        GET REFERENCE OF lv_local INTO temp91.
mo_model->main_attri_search( temp91 ).
        cl_abap_unit_assert=>fail( `a value outside the app must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp30 = boolc( lx->get_text( ) CS `BINDING_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp30 ).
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
    DATA temp92 LIKE REF TO mo_app->mo_inner->mv_inner.
    DATA lr_old_elem LIKE mo_app->mr_elem.
    DATA lo_old_inner LIKE mo_app->mo_inner.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp93 LIKE REF TO mo_app->mo_inner->mv_inner.
    DATA lv_model TYPE string.
    DATA temp28 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp31 TYPE xsdboolean.
    DATA temp32 TYPE xsdboolean.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp33 TYPE xsdboolean.
        DATA temp94 LIKE REF TO lo_old_inner->mv_inner.
        DATA temp34 TYPE xsdboolean.

    " the first render binds the target of the generic reference and the
    " helper's value
    bind( mo_app->mr_elem ).
    GET REFERENCE OF mo_app->mo_inner->mv_inner INTO temp92.
bind( temp92 ).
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
    GET REFERENCE OF mo_app->mo_inner->mv_inner INTO temp93.
lr_attri = mo_model->main_attri_search( temp93 ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MV_INNER`
                                        act = lr_attri->name ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_attri->bind ).

    " the model reads the new objects
    CREATE OBJECT temp28 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_model = temp28->main_json_stringify( ).
    temp31 = boolc( lv_model CS `"elem-new"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp31 ).
    temp32 = boolc( lv_model CS `"inner-new"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp32 ).

    " after the render, the objects it replaced are nobody's attribute: a
    " named error, never the stale row
    TRY.
        mo_model->main_attri_search( lr_old_elem ).
        cl_abap_unit_assert=>fail( `the replaced data object must not bind` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp33 = boolc( lx->get_text( ) CS `BINDING_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp33 ).
    ENDTRY.
    TRY.
        GET REFERENCE OF lo_old_inner->mv_inner INTO temp94.
mo_model->main_attri_search( temp94 ).
        cl_abap_unit_assert=>fail( `the replaced helper must not bind` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp34 = boolc( lx->get_text( ) CS `BINDING_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp34 ).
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
    " a reference cleared by main( ): the value the client holds is gone
    METHODS snapshot_ref_cleared     FOR TESTING RAISING cx_static_check.
    " a write BEHIND a reference a bound value holds - the copy of the
    " value holds the same reference and cannot see it
    METHODS snapshot_behind_ref      FOR TESTING RAISING cx_static_check.
    " which values the snapshot follows: the ones whose type holds a data
    " reference, one entry per bound reference
    METHODS snapshot_refs_by_type    FOR TESTING RAISING cx_static_check.
ENDCLASS.


CLASS ltcl_03_model_out IMPLEMENTATION.

  METHOD snapshot_unchanged.
    DATA lt_snapshot TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_snapshot.
    DATA temp29 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp95 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp96 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp97 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp98 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    bind_all( ).
    CREATE OBJECT temp29 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lt_snapshot = temp29->main_snapshot( ).
    CREATE OBJECT temp95 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp95->main_snapshot_changed( lt_snapshot ) ).

    mo_app->mv_string = `changed`.
    CREATE OBJECT temp96 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp96->main_snapshot_changed( lt_snapshot ) ).

    " a bound row whose reference is gone: in no snapshot, and no change
    CLEAR mo_app->mr_elem.
    CREATE OBJECT temp97 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lt_snapshot = temp97->main_snapshot( ).
    CREATE OBJECT temp98 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp98->main_snapshot_changed( lt_snapshot ) ).

  ENDMETHOD.

  METHOD snapshot_ref_cleared.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA temp99 LIKE REF TO mo_app->mv_string.
    DATA lo_out TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lt_snapshot TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_snapshot.

    " the rows behind a generic reference are bound and on the client ...
    bind( mo_app->mr_handle_tab ).
    GET REFERENCE OF mo_app->mv_string INTO temp99.
bind( temp99 ).
    CREATE OBJECT lo_out TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lt_snapshot = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_out->main_snapshot_changed( lt_snapshot ) ).

    " ... and main( ) clears the reference: nothing resolves any more. Read
    " as "no value, no change" the client went on showing the rows
    CLEAR mo_app->mr_handle_tab.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_out->main_snapshot_changed( lt_snapshot ) ).

    " once: the next roundtrip's snapshot leaves the row out, and a row in
    " no snapshot that resolves to nothing is no change
    lt_snapshot = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_out->main_snapshot_changed( lt_snapshot ) ).

    " a reference pointed at new data is compared by value, as before
    mo_app->fill( ).
    bind( mo_app->mr_handle_tab ).
    lt_snapshot = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_out->main_snapshot_changed( lt_snapshot ) ).
    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    INSERT INITIAL LINE INTO TABLE <tab>.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_out->main_snapshot_changed( lt_snapshot ) ).

  ENDMETHOD.

  METHOD snapshot_behind_ref.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.

    " a table whose rows hold a reference: the cell value sits behind it
    DATA temp100 LIKE REF TO mo_app->mt_rows_ref.
    FIELD-SYMBOLS <row> TYPE ltcl_app_shapes=>ty_s_row_ref.
    DATA lo_out TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lt_snapshot TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_snapshot.
    DATA lv_value TYPE string.
    DATA temp101 LIKE REF TO mo_app->ms_with_dref.
    GET REFERENCE OF mo_app->mt_rows_ref INTO temp100.
bind( temp100 ).
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <row>.
    CREATE OBJECT lo_out TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lt_snapshot = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_out->main_snapshot_changed( lt_snapshot ) ).

    " the same reference, another value behind it
    <row>-r_elem->* = `changed behind the reference`.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_out->main_snapshot_changed( lt_snapshot ) ).

    " settled with the next snapshot, and a plain cell of such a row still
    " counts
    lt_snapshot = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_out->main_snapshot_changed( lt_snapshot ) ).
    <row>-id = `r1-changed`.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_out->main_snapshot_changed( lt_snapshot ) ).

    " another reference in the cell is a change of the row itself, as it
    " always was - whatever it points to
    lt_snapshot = lo_out->main_snapshot( ).
    lv_value = <row>-r_elem->*.
    CREATE DATA <row>-r_elem.
    <row>-r_elem->* = lv_value.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_out->main_snapshot_changed( lt_snapshot ) ).

    " a structure with a reference to a TABLE: a row added behind it
    GET REFERENCE OF mo_app->ms_with_dref INTO temp101.
bind( temp101 ).
    lt_snapshot = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_out->main_snapshot_changed( lt_snapshot ) ).
    ASSIGN mo_app->ms_with_dref-r_tab->* TO <tab>.
    INSERT INITIAL LINE INTO TABLE <tab>.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_out->main_snapshot_changed( lt_snapshot ) ).

  ENDMETHOD.

  METHOD snapshot_refs_by_type.

    DATA temp102 LIKE REF TO mo_app->mt_rows_ref.
    DATA temp103 LIKE REF TO mo_app->mt_std.
    DATA temp104 LIKE REF TO mo_app->mt_nested.
    DATA temp105 LIKE REF TO mo_app->ms_flat.
    DATA temp106 LIKE REF TO mo_app->mv_string.
    DATA lt_snapshot TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_snapshot.
    DATA temp30 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA ls_rows LIKE LINE OF lt_snapshot.
    FIELD-SYMBOLS <temp31> LIKE LINE OF lt_snapshot.
    DATA temp32 LIKE sy-tabix.
    FIELD-SYMBOLS <temp107> LIKE LINE OF ls_rows-t_ref.
    DATA temp108 LIKE sy-tabix.
    FIELD-SYMBOLS <temp33> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp34 LIKE sy-tabix.
    DATA temp35 TYPE xsdboolean.
    FIELD-SYMBOLS <temp109> LIKE LINE OF ls_rows-t_ref.
    DATA temp110 LIKE sy-tabix.
    FIELD-SYMBOLS <temp35> LIKE LINE OF ls_rows-t_ref.
    DATA temp36 LIKE sy-tabix.
    DATA temp37 TYPE xsdboolean.
    FIELD-SYMBOLS <temp111> LIKE LINE OF lt_snapshot.
    DATA temp112 LIKE sy-tabix.
    FIELD-SYMBOLS <temp113> LIKE LINE OF lt_snapshot.
    DATA temp114 LIKE sy-tabix.
    FIELD-SYMBOLS <temp115> LIKE LINE OF lt_snapshot.
    DATA temp116 LIKE sy-tabix.
    FIELD-SYMBOLS <temp117> LIKE LINE OF lt_snapshot.
    DATA temp118 LIKE sy-tabix.
    FIELD-SYMBOLS <temp119> LIKE LINE OF lt_snapshot.
    DATA temp120 LIKE sy-tabix.
    DATA lr_inner TYPE REF TO string.
    DATA temp121 TYPE ltcl_app_shapes=>ty_s_row_ref.
    DATA temp122 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    FIELD-SYMBOLS <temp123> LIKE LINE OF lt_snapshot.
    DATA temp124 LIKE sy-tabix.
    DATA temp125 TYPE ltcl_app_shapes=>ty_s_row_ref.
    DATA temp126 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    FIELD-SYMBOLS <temp127> LIKE LINE OF lt_snapshot.
    DATA temp128 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mt_rows_ref INTO temp102.
bind( temp102 ).
    GET REFERENCE OF mo_app->mt_std INTO temp103.
bind( temp103 ).
    GET REFERENCE OF mo_app->mt_nested INTO temp104.
bind( temp104 ).
    GET REFERENCE OF mo_app->ms_flat INTO temp105.
bind( temp105 ).
    GET REFERENCE OF mo_app->mv_string INTO temp106.
bind( temp106 ).
    CREATE OBJECT temp30 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lt_snapshot = temp30->main_snapshot( ).

    " rows with a data reference: the copy, and one entry per bound
    " reference with a copy of its target. The live object in the same row
    " is no data reference and is not followed
    temp32 = sy-tabix.
    READ TABLE lt_snapshot WITH KEY name = `MT_ROWS_REF` ASSIGNING <temp31>.
    sy-tabix = temp32.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_rows = <temp31>.
    cl_abap_unit_assert=>assert_bound( ls_rows-o_data ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( ls_rows-t_ref ) ).
    temp108 = sy-tabix.
    READ TABLE ls_rows-t_ref INDEX 1 ASSIGNING <temp107>.
    sy-tabix = temp108.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp34 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp33>.
    sy-tabix = temp34.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp35 = boolc( <temp107>-o_ref = <temp33>-r_elem ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp35 ).
    temp110 = sy-tabix.
    READ TABLE ls_rows-t_ref INDEX 1 ASSIGNING <temp109>.
    sy-tabix = temp110.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp36 = sy-tabix.
    READ TABLE ls_rows-t_ref INDEX 1 ASSIGNING <temp35>.
    sy-tabix = temp36.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp37 = boolc( <temp109>-o_data = <temp35>-o_ref ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp37 ).

    " everything else is the copy alone - a table of plain rows, one with a
    " nested table, a structure, a scalar
    temp112 = sy-tabix.
    READ TABLE lt_snapshot WITH KEY name = `MT_STD` ASSIGNING <temp111>.
    sy-tabix = temp112.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp111>-t_ref ).
    temp114 = sy-tabix.
    READ TABLE lt_snapshot WITH KEY name = `MT_STD` ASSIGNING <temp113>.
    sy-tabix = temp114.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_bound( <temp113>-o_data ).
    temp116 = sy-tabix.
    READ TABLE lt_snapshot WITH KEY name = `MT_NESTED` ASSIGNING <temp115>.
    sy-tabix = temp116.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp115>-t_ref ).
    temp118 = sy-tabix.
    READ TABLE lt_snapshot WITH KEY name = `MS_FLAT` ASSIGNING <temp117>.
    sy-tabix = temp118.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp117>-t_ref ).
    temp120 = sy-tabix.
    READ TABLE lt_snapshot WITH KEY name = `MV_STRING` ASSIGNING <temp119>.
    sy-tabix = temp120.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp119>-t_ref ).

    " a second row with a bound reference: one more entry
    CREATE DATA lr_inner.
    lr_inner->* = `inner`.
    CLEAR temp121.
    temp121-id = `r2`.
    temp121-r_elem = lr_inner.
    INSERT temp121 INTO TABLE mo_app->mt_rows_ref.
    CREATE OBJECT temp122 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lt_snapshot = temp122->main_snapshot( ).
    temp124 = sy-tabix.
    READ TABLE lt_snapshot WITH KEY name = `MT_ROWS_REF` ASSIGNING <temp123>.
    sy-tabix = temp124.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <temp123>-t_ref ) ).
    " an initial reference has nothing behind it
    CLEAR temp125.
    temp125-id = `r3`.
    INSERT temp125 INTO TABLE mo_app->mt_rows_ref.
    CREATE OBJECT temp126 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lt_snapshot = temp126->main_snapshot( ).
    temp128 = sy-tabix.
    READ TABLE lt_snapshot WITH KEY name = `MT_ROWS_REF` ASSIGNING <temp127>.
    sy-tabix = temp128.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <temp127>-t_ref ) ).

  ENDMETHOD.

  METHOD every_bound_row.
    DATA lv_json TYPE string.
    DATA temp37 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lv_name LIKE LINE OF mt_bound.
      DATA lv_key TYPE string.
      DATA temp38 TYPE xsdboolean.
    DATA temp39 TYPE xsdboolean.
    DATA temp40 TYPE xsdboolean.

    bind_all( ).
    CREATE OBJECT temp37 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_json = temp37->main_json_stringify( ).

    LOOP AT mt_bound INTO lv_name.
      lv_key = substring( val = row( lv_name )-name_client
                                off = 1 ).
      temp38 = boolc( lv_json CS |"{ lv_key }"| ).
      cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp38
                                        msg = |{ lv_name } missing from the model| ).
    ENDLOOP.
    " a reference row itself never travels - only the data behind it
    temp39 = boolc( lv_json CS `"MR_HANDLE_TAB":` OR lv_json CS `"MO_INNER":` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp39 ).
    " and an unbound attribute does not either
    temp40 = boolc( lv_json CS `"MV_XSTR"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp40 ).

  ENDMETHOD.

  METHOD nothing_bound_is_empty.
    DATA temp129 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    mo_model->main_attri_refresh( ).
    CREATE OBJECT temp129 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = `{}`
                                        act = temp129->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD values_per_form.
    DATA temp130 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp38 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lo_json LIKE temp130.

    bind_all( ).
    CREATE OBJECT temp38 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    temp130 ?= /z2ui5/cl_ui5_ajs=>parse( temp38->main_json_stringify( ) ).
    lo_json = temp130.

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
    DATA temp131 TYPE ltcl_app_samples=>ty_t_row.
    DATA temp132 LIKE LINE OF temp131.
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp133 LIKE REF TO lt_attri.
DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp134 LIKE REF TO lo_app->mt_rows.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_json TYPE string.
    DATA temp39 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp41 TYPE xsdboolean.
    DATA temp42 TYPE xsdboolean.
    CREATE OBJECT lo_app TYPE ltcl_app_samples.
    CLEAR temp131.
    CLEAR temp132.
    temp132-id = 1.
    temp132-descr = `initial`.
    INSERT temp132 INTO TABLE temp131.
    CLEAR temp132.
    temp132-id = 2.
    temp132-descr = `zeros`.
    temp132-adate = '00000000'.
    temp132-atime = '000000'.
    INSERT temp132 INTO TABLE temp131.
    CLEAR temp132.
    temp132-id = 3.
    temp132-descr = `valid`.
    temp132-adate = '20240115'.
    temp132-atime = '123045'.
    INSERT temp132 INTO TABLE temp131.
    CLEAR temp132.
    temp132-id = 4.
    temp132-descr = `empty string moved in`.
    temp132-adate = lv_empty.
    temp132-atime = lv_empty.
    INSERT temp132 INTO TABLE temp131.
    lo_app->mt_rows = temp131.

    GET REFERENCE OF lt_attri INTO temp133.
CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = temp133 app = lo_app.
    GET REFERENCE OF lo_app->mt_rows INTO temp134.
lr_attri = lo_model->main_attri_search( temp134 ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_ROWS`.

    CREATE OBJECT temp39 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_json = temp39->main_json_stringify( ).
    temp41 = boolc( lv_json CS `"empty string moved in"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp41 ).
    temp42 = boolc( lv_json CS `2024-01-15` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp42 ).

  ENDMETHOD.

  METHOD markup_escaped.

    DATA temp135 LIKE REF TO mo_app->mv_markup.
    DATA lv_json TYPE string.
    DATA temp40 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp136 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_json LIKE temp136.
    GET REFERENCE OF mo_app->mv_markup INTO temp135.
bind( temp135 ).
    CREATE OBJECT temp40 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_json = temp40->main_json_stringify( ).
    " parsed back, the value is what the attribute holds - quotes, angle
    " brackets, ampersand and the line break included
    temp136 ?= /z2ui5/cl_ui5_ajs=>parse( lv_json ).
    lo_json = temp136.
    cl_abap_unit_assert=>assert_equals( exp = mo_app->mv_markup
                                        act = lo_json->get_string( `/MV_MARKUP` ) ).

  ENDMETHOD.

  METHOD json_bind_spliced.
    DATA temp137 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp138 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp41 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lo_result LIKE temp138.

    mo_app->mv_string = `{"_version":"1.0","sap.app":{"type":"card"},"sap.card":{"type":"List"}}`.
    GET REFERENCE OF mo_app->mv_string INTO temp137.
lr_attri = bind( temp137 ).
    lr_attri->check_json = abap_true.

    CREATE OBJECT temp41 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    temp138 ?= /z2ui5/cl_ui5_ajs=>parse( temp41->main_json_stringify( ) ).
    lo_result = temp138.
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-object
                                        act = lo_result->get_node_type( `/MV_STRING` )
                                        msg = `the raw JSON must become a node, not a quoted string` ).
    cl_abap_unit_assert=>assert_equals( exp = `card`
                                        act = lo_result->get_string( `/MV_STRING/sap.app/type` ) ).

  ENDMETHOD.

  METHOD json_bind_invalid_raises.
    DATA temp139 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
        DATA temp140 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    mo_app->mv_string = `not json at all`.
    GET REFERENCE OF mo_app->mv_string INTO temp139.
lr_attri = bind( temp139 ).
    lr_attri->check_json = abap_true.
    TRY.
        CREATE OBJECT temp140 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
        temp140->main_json_stringify( ).
        cl_abap_unit_assert=>fail( `an unparseable json bind must raise` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD json_bind_initial_null.
    DATA temp141 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_json TYPE string.
    DATA temp42 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp142 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_result LIKE temp142.

    CLEAR mo_app->mv_string.
    GET REFERENCE OF mo_app->mv_string INTO temp141.
lr_attri = bind( temp141 ).
    lr_attri->check_json = abap_true.

    CREATE OBJECT temp42 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_json = temp42->main_json_stringify( ).
    temp142 ?= /z2ui5/cl_ui5_ajs=>parse( lv_json ).
    lo_result = temp142.
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_result->exists( lr_attri->name_client )
                                      msg = lv_json ).
    cl_abap_unit_assert=>assert_equals( exp = `null`
                                        act = lo_result->get_node_type( lr_attri->name_client ) ).

  ENDMETHOD.

  METHOD filter_applied.
    DATA temp143 LIKE REF TO mo_app->ms_flat.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp144 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp43 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lo_result LIKE temp144.

    " the behaviour behind _bind( omit_initial ): an INITIAL field stays
    " absent, so the control keeps its own default instead of receiving ``
    CLEAR mo_app->ms_flat-col1.
    mo_app->ms_flat-col2 = 7.
    GET REFERENCE OF mo_app->ms_flat INTO temp143.
lr_attri = bind( temp143 ).
    CREATE OBJECT lr_attri->custom_filter TYPE ltcl_shp_filter.

    CREATE OBJECT temp43 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    temp144 ?= /z2ui5/cl_ui5_ajs=>parse( temp43->main_json_stringify( ) ).
    lo_result = temp144.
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
    " rows that share a non-unique sort key keep their order across a delta
    METHODS delta_sorted_dup_order   FOR TESTING RAISING cx_static_check.
    " an edited sort key moves the row: the client's order is stale
    METHODS delta_sorted_key_moves   FOR TESTING RAISING cx_static_check.
    METHODS whole_sorted_array_stale FOR TESTING RAISING cx_static_check.
    " a hashed table keeps its order whatever the delta edits
    METHODS delta_hashed_order       FOR TESTING RAISING cx_static_check.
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
    METHODS calendar_limits          FOR TESTING RAISING cx_static_check.
    " a date or a time the field already holds refuses no sibling's edit
    METHODS date_time_held_kept      FOR TESTING RAISING cx_static_check.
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
    " a text longer than its character field is refused, not cut
    METHODS char_overflow_refused    FOR TESTING RAISING cx_static_check.
    METHODS numc_whole_refused       FOR TESTING RAISING cx_static_check.
    " a number JSON.stringify( ) wrote with an exponent, into a packed field
    METHODS packed_exponent_number   FOR TESTING RAISING cx_static_check.
    " an instant with a fraction, and one that does not exist
    METHODS instant_whole_value      FOR TESTING RAISING cx_static_check.
    METHODS instant_refused          FOR TESTING RAISING cx_static_check.
    " every digit of a TIMESTAMPL comes back
    METHODS instant_seven_digits     FOR TESTING RAISING cx_static_check.
    " a member name is a column name - no selector, no offset, no position
    METHODS member_name_selectors    FOR TESTING RAISING cx_static_check.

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
    DATA temp145 TYPE ltcl_app_typed=>ty_t_tab.
    DATA temp146 LIKE LINE OF temp145.
    DATA temp44 TYPE ltcl_app_typed=>ty_t_pos.
    DATA temp45 LIKE LINE OF temp44.
    DATA temp46 TYPE ltcl_app_typed=>ty_t_pos.
    DATA temp47 LIKE LINE OF temp46.

    CREATE OBJECT result.
    CLEAR temp145.
    temp146-name = `Notebook`.
    temp146-price = '1249.00'.
    CLEAR temp44.
    temp45-qty = 1.
    INSERT temp45 INTO TABLE temp44.
    temp146-t_pos = temp44.
    INSERT temp146 INTO TABLE temp145.
    temp146-name = `Monitor`.
    temp146-price = '299.00'.
    CLEAR temp46.
    temp47-qty = 2.
    INSERT temp47 INTO TABLE temp46.
    temp146-t_pos = temp46.
    INSERT temp146 INTO TABLE temp145.
    result->mt_tab = temp145.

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
    DATA temp147 TYPE ltcl_app_tree=>ty_t_tree.
    DATA temp148 LIKE LINE OF temp147.
    DATA temp48 TYPE ltcl_app_tree=>ty_t_nodes.
    DATA temp49 LIKE LINE OF temp48.

    CREATE OBJECT result.
    CLEAR temp147.
    temp148-user = `Manager`.
    temp148-enabled = abap_false.
    CLEAR temp148-s_adr.
    temp148-s_adr-city = `Old Town`.
    temp148-s_adr-zip = `00000`.
    CLEAR temp48.
    temp49-user = `E1`.
    temp49-validated = abap_false.
    INSERT temp49 INTO TABLE temp48.
    temp49-user = `E2`.
    temp49-validated = abap_false.
    INSERT temp49 INTO TABLE temp48.
    temp148-nodes = temp48.
    INSERT temp148 INTO TABLE temp147.
    result->mt_tree = temp147.

  ENDMETHOD.

  METHOD delta.

    result = /z2ui5/cl_ui5_ajs=>parse( iv_json ).

  ENDMETHOD.

  METHOD whole_value_per_form.
    DATA temp149 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp149.
    DATA temp150 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <elem> TYPE any.

    bind_all( ).
    temp149 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp149.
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

    CREATE OBJECT temp150 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp150->main_json_to_attri( lo_front ).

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
    DATA temp151 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp151.
    DATA temp152 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.

    mo_model->main_attri_refresh( ).
    lr_attri = row_ref( `MV_STRING` ).
    lr_attri->bind        = abap_false.
    lr_attri->name_client = `/MV_STRING`.
    temp151 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp151.
    lo_front->set( iv_path = `/MV_STRING`
                   iv_val  = `should_not_update` ).

    CREATE OBJECT temp152 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp152->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `text`
                                        act = mo_app->mv_string ).

  ENDMETHOD.

  METHOD json_bind_not_read_back.
    DATA temp153 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp154 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp154.
    DATA temp155 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.

    mo_app->mv_string = `{"sap.app":{"type":"card"}}`.
    GET REFERENCE OF mo_app->mv_string INTO temp153.
lr_attri = bind( temp153 ).
    lr_attri->check_json = abap_true.
    temp154 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp154.
    lo_front->set( iv_path = `/MV_STRING`
                   iv_val  = `overwritten` ).

    CREATE OBJECT temp155 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp155->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `{"sap.app":{"type":"card"}}`
                                        act = mo_app->mv_string
                                        msg = `a json bind must not be read back from the client model` ).

  ENDMETHOD.

  METHOD alias_written_once.

    " the same variable under two client paths: only the path the client
    " carries is written, the other entry is passed over
    DATA temp156 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA ls_extra TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp157 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp157.
    DATA temp158 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    GET REFERENCE OF mo_app->mv_string INTO temp156.
lr_attri = bind( temp156 ).
    ls_extra = lr_attri->*.
    ls_extra-name        = `MV_STRING_ALIAS`.
    ls_extra-name_client = `/ALIAS`.
    INSERT ls_extra INTO TABLE mr_attri->*.
    temp157 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp157.
    lo_front->set( iv_path = `/MV_STRING`
                   iv_val  = `once` ).

    CREATE OBJECT temp158 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp158->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `once`
                                        act = mo_app->mv_string ).

  ENDMETHOD.

  METHOD scalar_refused_traced.

    " `1,250.00` typed into an Input bound to a packed SCALAR: traced with
    " the attribute name, row 0 and the raw value, the old value kept
    DATA temp159 LIKE REF TO mo_app->mv_packed.
    DATA temp160 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp160.
    DATA temp161 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp162 TYPE decfloat34.
    DATA temp50 TYPE decfloat34.
    FIELD-SYMBOLS <temp163> LIKE LINE OF mo_model->mt_skipped.
    DATA temp164 LIKE sy-tabix.
    FIELD-SYMBOLS <temp165> LIKE LINE OF mo_model->mt_skipped.
    DATA temp166 LIKE sy-tabix.
    FIELD-SYMBOLS <temp167> LIKE LINE OF mo_model->mt_skipped.
    DATA temp168 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mv_packed INTO temp159.
bind( temp159 ).
    temp160 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp160.
    lo_front->set( iv_path = `/MV_PACKED`
                   iv_val  = `1,250.00` ).

    CREATE OBJECT temp161 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp161->main_json_to_attri( lo_front ).

    temp162 = '1234.56'.
    temp50 = mo_app->mv_packed.
    cl_abap_unit_assert=>assert_equals( exp = temp162
                                        act = temp50 ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).
    temp164 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp163>.
    sy-tabix = temp164.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MV_PACKED`
                                        act = <temp163>-name ).
    temp166 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp165>.
    sy-tabix = temp166.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = <temp165>-row ).
    temp168 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp167>.
    sy-tabix = temp168.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `1,250.00`
                                        act = <temp167>-value ).

  ENDMETHOD.

  METHOD whole_scalar_typed.

    DATA temp169 LIKE REF TO mo_app->mv_date.
    DATA temp170 LIKE REF TO mo_app->mv_time.
    DATA temp171 LIKE REF TO mo_app->mv_bool.
    DATA temp172 LIKE REF TO mo_app->mv_int.
    DATA temp173 LIKE REF TO mo_app->mv_string.
    DATA temp174 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp174.
    DATA temp175 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp176 TYPE string.
    DATA temp177 TYPE string.
    DATA temp178 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp179 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp180 TYPE string.
    GET REFERENCE OF mo_app->mv_date INTO temp169.
bind( temp169 ).
    GET REFERENCE OF mo_app->mv_time INTO temp170.
bind( temp170 ).
    GET REFERENCE OF mo_app->mv_bool INTO temp171.
bind( temp171 ).
    GET REFERENCE OF mo_app->mv_int INTO temp172.
bind( temp172 ).
    GET REFERENCE OF mo_app->mv_string INTO temp173.
bind( temp173 ).

    " the spellings ajson writes outbound - unpacked like a delta cell
    temp174 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp174.
    lo_front->set( iv_path = `/MV_DATE`
                   iv_val  = `2024-01-15` ).
    lo_front->set( iv_path = `/MV_TIME`
                   iv_val  = `12:30:45` ).
    lo_front->set_boolean( iv_path = `/MV_BOOL`
                           iv_val  = abap_true ).
    lo_front->set( iv_path = `/MV_INT`
                   iv_val  = 42 ).
    lo_front->set_null( `/MV_STRING` ).

    CREATE OBJECT temp175 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp175->main_json_to_attri( lo_front ).

    temp176 = mo_app->mv_date.
    cl_abap_unit_assert=>assert_equals( exp = `20240115`
                                        act = temp176 ).
    temp177 = mo_app->mv_time.
    cl_abap_unit_assert=>assert_equals( exp = `123045`
                                        act = temp177 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_app->mv_bool ).
    cl_abap_unit_assert=>assert_equals( exp = 42
                                        act = mo_app->mv_int ).
    " a null is the cleared target - what to_abap( ) left behind for it
    cl_abap_unit_assert=>assert_initial( mo_app->mv_string ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

    " a plain date keeps the direct assignment, like a delta cell does
    temp178 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp178.
    lo_front->set( iv_path = `/MV_DATE`
                   iv_val  = `20240116` ).

    CREATE OBJECT temp179 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp179->main_json_to_attri( lo_front ).

    temp180 = mo_app->mv_date.
    cl_abap_unit_assert=>assert_equals( exp = `20240116`
                                        act = temp180 ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

  ENDMETHOD.

  METHOD whole_scalar_into_struc.

    DATA temp181 LIKE REF TO mo_app->ms_flat.
    DATA ls_before LIKE mo_app->ms_flat.
    DATA temp182 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp182.
    DATA temp183 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp184> LIKE LINE OF mo_model->mt_skipped.
    DATA temp185 LIKE sy-tabix.
    FIELD-SYMBOLS <temp186> LIKE LINE OF mo_model->mt_skipped.
    DATA temp187 LIKE sy-tabix.
    GET REFERENCE OF mo_app->ms_flat INTO temp181.
bind( temp181 ).
    ls_before = mo_app->ms_flat.
    temp182 ?= /z2ui5/cl_ui5_ajs=>create_empty( ).
    lo_front = temp182.
    lo_front->set( iv_path = `/MS_FLAT`
                   iv_val  = `not a structure` ).

    CREATE OBJECT temp183 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp183->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = ls_before
                                        act = mo_app->ms_flat ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).
    temp185 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp184>.
    sy-tabix = temp185.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MS_FLAT`
                                        act = <temp184>-name ).
    temp187 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp186>.
    sy-tabix = temp187.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `not a structure`
                                        act = <temp186>-value ).

  ENDMETHOD.

  METHOD markup_round_trips.

    DATA temp188 LIKE REF TO mo_app->mv_markup.
    DATA lv_out TYPE string.
    DATA temp51 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lv_before LIKE mo_app->mv_markup.
    DATA temp189 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp52 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    GET REFERENCE OF mo_app->mv_markup INTO temp188.
bind( temp188 ).
    CREATE OBJECT temp51 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_out = temp51->main_json_stringify( ).
    lv_before = mo_app->mv_markup.
    CLEAR mo_app->mv_markup.

    temp189 ?= /z2ui5/cl_ui5_ajs=>parse( lv_out ).
    CREATE OBJECT temp52 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp52->main_json_to_attri( temp189 ).

    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = mo_app->mv_markup ).

  ENDMETHOD.

  METHOD whole_table_round_trips.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA temp190 TYPE ltcl_app_shapes=>ty_s_row.
    DATA temp191 TYPE ltcl_app_shapes=>ty_s_row.
    DATA lv_json TYPE string.
    DATA temp53 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp43 TYPE xsdboolean.
    DATA temp192 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp54 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp193> LIKE LINE OF mo_app->mr_typed_tab->*.
    DATA temp194 LIKE sy-tabix.

    bind( mo_app->mr_typed_tab ).
    " the backend appends two rows and ships the table...
    CLEAR temp190.
    temp190-col1 = `second`.
    INSERT temp190 INTO TABLE mo_app->mr_typed_tab->*.
    CLEAR temp191.
    temp191-col1 = `third`.
    INSERT temp191 INTO TABLE mo_app->mr_typed_tab->*.
    CREATE OBJECT temp53 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_json = temp53->main_json_stringify( ).
    temp43 = boolc( lv_json CS `"third"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp43 ).

    " ...the client sends the whole table back with its next event, and the
    " backend holds exactly what it shipped
    CLEAR mo_app->mr_typed_tab->*.
    temp192 ?= /z2ui5/cl_ui5_ajs=>parse( lv_json ).
    CREATE OBJECT temp54 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp54->main_json_to_attri( temp192 ).
    ASSIGN mo_app->mr_typed_tab->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( <tab> ) ).
    temp194 = sy-tabix.
    READ TABLE mo_app->mr_typed_tab->* INDEX 3 ASSIGNING <temp193>.
    sy-tabix = temp194.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `third`
                                        act = <temp193>-col1 ).

  ENDMETHOD.

  METHOD delta_rows.

    DATA temp195 LIKE REF TO mo_app->mt_std.
    DATA temp196 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp197> LIKE LINE OF mo_app->mt_std.
    DATA temp198 LIKE sy-tabix.
    FIELD-SYMBOLS <temp199> LIKE LINE OF mo_app->mt_std.
    DATA temp200 LIKE sy-tabix.
    FIELD-SYMBOLS <temp201> LIKE LINE OF mo_app->mt_std.
    DATA temp202 LIKE sy-tabix.
    DATA temp203 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp204> LIKE LINE OF mo_app->mt_std.
    DATA temp205 LIKE sy-tabix.
    FIELD-SYMBOLS <temp206> LIKE LINE OF mo_app->mt_std.
    DATA temp207 LIKE sy-tabix.
    DATA temp208 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp209> LIKE LINE OF mo_app->mt_std.
    DATA temp210 LIKE sy-tabix.
    DATA temp211 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp212> LIKE LINE OF mo_app->mt_std.
    DATA temp213 LIKE sy-tabix.
    FIELD-SYMBOLS <temp214> LIKE LINE OF mo_app->mt_std.
    DATA temp215 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mt_std INTO temp195.
bind( temp195 ).

    CREATE OBJECT temp196 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp196->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"0":{"COL1":"X"}}}}` ) ).
    temp198 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp197>.
    sy-tabix = temp198.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp                                  = `X`
                                                                         act = <temp197>-col1 ).
    temp200 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp199>.
    sy-tabix = temp200.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = <temp199>-col2 ).
    temp202 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp201>.
    sy-tabix = temp202.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = <temp201>-col1 ).

    CREATE OBJECT temp203 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp203->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"1":{"COL2":9}}}}` ) ).
    temp205 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp204>.
    sy-tabix = temp205.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp                                  = 9
                                                                         act = <temp204>-col2 ).
    temp207 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp206>.
    sy-tabix = temp207.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = <temp206>-col1 ).

    " out of range, garbled and negative indexes: no crash, table unchanged
    CREATE OBJECT temp208 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp208->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"5":{"COL1":"Z"},"x":{"COL1":"Z"},"-1":{"COL1":"Z"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 2
                                                                         act = lines( mo_app->mt_std ) ).
    temp210 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp209>.
    sy-tabix = temp210.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `X`
                                        act = <temp209>-col1 ).

    " a key that CONVERTS but is no row index: `1.5` rounds to 2, `+1`
    " converts to 1 - each would land the cell in a row the client
    " never named. Digits only, so neither writes (a blank-padded and the
    " empty key are in delta_malformed_survives)
    CREATE OBJECT temp211 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp211->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"1.5":{"COL1":"Z"},"+1":{"COL1":"Z"}}}}` ) ).
    temp213 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp212>.
    sy-tabix = temp213.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp                                  = `X`
                                                                         act = <temp212>-col1 ).
    temp215 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp214>.
    sy-tabix = temp215.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = <temp214>-col1 ).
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
    DATA temp216 LIKE REF TO mo_app->mt_std.
    DATA temp217 TYPE string_table.
    DATA lt_hostile LIKE temp217.
    DATA lv_json LIKE LINE OF lt_hostile.
          DATA temp219 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
      FIELD-SYMBOLS <temp220> LIKE LINE OF mo_app->mt_std.
      DATA temp221 LIKE sy-tabix.
      FIELD-SYMBOLS <temp222> LIKE LINE OF mo_app->mt_std.
      DATA temp223 LIKE sy-tabix.
    DATA temp224 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp225> LIKE LINE OF mo_app->mt_std.
    DATA temp226 LIKE sy-tabix.
    FIELD-SYMBOLS <temp227> LIKE LINE OF mo_app->mt_std.
    DATA temp228 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mt_std INTO temp216.
bind( temp216 ).

    CLEAR temp217.
    INSERT `{"MT_STD":{"__delta":"boom"}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":42}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":null}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":["a","b"]}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"0":"boom"}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"0":[1,2]}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"0":null}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"999999999999":{"COL1":"Z"}}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"1e3":{"COL1":"Z"}}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"":"boom"}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"":{"COL1":"Z"}}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"0":{"":"Z"}}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"0":{"NOPE":"Z"}}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"0":{"__DELTA":"Z"}}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"0":{"COL1":{"__delta":{"0":{"X":1}}}}}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":{"__delta":{"0":{"COL2":{"__delta":{"0":{"X":1}}}}}}}` INTO TABLE temp217.
    INSERT `{"MT_STD":"boom"}` INTO TABLE temp217.
    INSERT `{"MT_STD":42}` INTO TABLE temp217.
    lt_hostile = temp217.

    LOOP AT lt_hostile INTO lv_json.
      TRY.
          CREATE OBJECT temp219 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
          temp219->main_json_to_attri( delta( lv_json ) ).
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
      temp221 = sy-tabix.
      READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp220>.
      sy-tabix = temp221.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = `a`
                                          act = <temp220>-col1
                                          msg = |row 1 changed by { lv_json }| ).
      temp223 = sy-tabix.
      READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp222>.
      sy-tabix = temp223.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = `b`
                                          act = <temp222>-col1
                                          msg = |row 2 changed by { lv_json }| ).
    ENDLOOP.

    " A PADDED index is not one of those: `" 1 "` converts like any other
    " ABAP numeric text and addresses the row it names. Stated because it
    " looks like the shapes above and is not one - it stays inside the
    " table, which is all this test is about
    CREATE OBJECT temp224 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp224->main_json_to_attri( delta( `{"MT_STD":{"__delta":{" 1 ":{"COL1":"Z"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 2
                                                                         act = lines( mo_app->mt_std ) ).
    temp226 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 1 ASSIGNING <temp225>.
    sy-tabix = temp226.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `a`
                                        act = <temp225>-col1 ).
    temp228 = sy-tabix.
    READ TABLE mo_app->mt_std INDEX 2 ASSIGNING <temp227>.
    sy-tabix = temp228.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Z`
                                        act = <temp227>-col1 ).

  ENDMETHOD.

  METHOD delta_into_dref_table.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    FIELD-SYMBOLS <col> TYPE any.

    " the runtime-built table behind a generic reference (samples 339, 344)
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_key TYPE string.
    DATA temp229 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp44 TYPE xsdboolean.
    lr_attri = bind( mo_app->mr_handle_tab ).
    lv_key = substring( val = lr_attri->name_client
                              off = 1 ).
    CREATE OBJECT temp229 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp229->main_json_to_attri( delta( |\{"{ lv_key }":\{"__delta":\{"1":\{"COL1":"edited"\}\}\}\}| ) ).

    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    READ TABLE <tab> INDEX 2 ASSIGNING <row>.
    temp44 = boolc( <row> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp44 ).
    ASSIGN COMPONENT `COL1` OF STRUCTURE <row> TO <col>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = <col> ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_into_helper_table.

    " the table inside the helper object (the layout rows of sample 332)
    DATA temp230 LIKE REF TO mo_app->mo_inner->mt_own.
    DATA temp231 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp232> LIKE LINE OF mo_app->mo_inner->mt_own.
    DATA temp233 LIKE sy-tabix.
    FIELD-SYMBOLS <temp234> LIKE LINE OF mo_app->mo_inner->mt_own.
    DATA temp235 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mo_inner->mt_own INTO temp230.
bind( temp230 ).
    CREATE OBJECT temp231 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp231->main_json_to_attri( delta( `{"MO_INNER_MT_OWN":{"__delta":{"0":{"COL1":"own-edited","COL2":6}}}}` ) ).

    temp233 = sy-tabix.
    READ TABLE mo_app->mo_inner->mt_own INDEX 1 ASSIGNING <temp232>.
    sy-tabix = temp233.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp                                  = `own-edited`
                                                                         act = <temp232>-col1 ).
    temp235 = sy-tabix.
    READ TABLE mo_app->mo_inner->mt_own INDEX 1 ASSIGNING <temp234>.
    sy-tabix = temp235.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 6
                                        act = <temp234>-col2 ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_nested.

    DATA lo_app TYPE REF TO ltcl_app_tree.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp236> LIKE LINE OF lo_app->mt_tree.
    DATA temp237 LIKE sy-tabix.
    FIELD-SYMBOLS <temp238> LIKE LINE OF lo_app->mt_tree.
    DATA temp239 LIKE sy-tabix.
    FIELD-SYMBOLS <temp55> LIKE LINE OF <temp238>-nodes.
    DATA temp56 LIKE sy-tabix.
    FIELD-SYMBOLS <temp240> LIKE LINE OF lo_app->mt_tree.
    DATA temp241 LIKE sy-tabix.
    FIELD-SYMBOLS <temp57> LIKE LINE OF <temp240>-nodes.
    DATA temp58 LIKE sy-tabix.
    FIELD-SYMBOLS <temp242> LIKE LINE OF lo_app->mt_tree.
    DATA temp243 LIKE sy-tabix.
    FIELD-SYMBOLS <temp244> LIKE LINE OF lo_app->mt_tree.
    DATA temp245 LIKE sy-tabix.
    FIELD-SYMBOLS <temp246> LIKE LINE OF lo_app->mt_tree.
    DATA temp247 LIKE sy-tabix.
    FIELD-SYMBOLS <temp248> LIKE LINE OF lo_app->mt_tree.
    DATA temp249 LIKE sy-tabix.
    FIELD-SYMBOLS <temp59> LIKE LINE OF <temp248>-nodes.
    DATA temp60 LIKE sy-tabix.
    lo_app = tree_app( ).
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " a cell inside the nested table, a root cell next to it
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"ENABLED":true,"NODES":{"__delta":{"1":{"VALIDATED":true}}}}}}` )
                                                iv_name      = `MT_TREE` ).
    temp237 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp236>.
    sy-tabix = temp237.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = <temp236>-enabled ).
    temp239 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp238>.
    sy-tabix = temp239.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp56 = sy-tabix.
    READ TABLE <temp238>-nodes INDEX 2 ASSIGNING <temp55>.
    sy-tabix = temp56.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = <temp55>-validated ).
    temp241 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp240>.
    sy-tabix = temp241.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp58 = sy-tabix.
    READ TABLE <temp240>-nodes INDEX 1 ASSIGNING <temp57>.
    sy-tabix = temp58.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = <temp57>-validated ).
    temp243 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp242>.
    sy-tabix = temp243.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Manager`
                                        act = <temp242>-user ).

    " a structure cell ships whole
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"S_ADR":{"CITY":"Berlin","ZIP":"10115"}}}}` )
                                                iv_name      = `MT_TREE` ).
    temp245 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp244>.
    sy-tabix = temp245.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Berlin`
                                        act = <temp244>-s_adr-city ).

    " a whole sub-table value replaces the nested table
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NODES":[{"USER":"NEW","VALIDATED":true}]}}}` )
                                                iv_name      = `MT_TREE` ).
    temp247 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp246>.
    sy-tabix = temp247.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <temp246>-nodes ) ).
    temp249 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp248>.
    sy-tabix = temp249.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp60 = sy-tabix.
    READ TABLE <temp248>-nodes INDEX 1 ASSIGNING <temp59>.
    sy-tabix = temp60.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `NEW`
                                        act = <temp59>-user ).

  ENDMETHOD.

  METHOD delta_typed_cells.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp250 TYPE decfloat34.
    DATA temp61 TYPE decfloat34.
    FIELD-SYMBOLS <temp1> LIKE LINE OF lo_app->mt_tab.
    DATA temp2 LIKE sy-tabix.
    DATA lv_date TYPE d VALUE '20240115'.
    DATA lv_time TYPE t VALUE '123045'.
    DATA lv_ts TYPE timestamp VALUE '20240115123045'.
    FIELD-SYMBOLS <temp251> LIKE LINE OF lo_app->mt_tab.
    DATA temp252 LIKE sy-tabix.
    FIELD-SYMBOLS <temp253> LIKE LINE OF lo_app->mt_tab.
    DATA temp254 LIKE sy-tabix.
    FIELD-SYMBOLS <temp255> LIKE LINE OF lo_app->mt_tab.
    DATA temp256 LIKE sy-tabix.
    FIELD-SYMBOLS <temp257> LIKE LINE OF lo_app->mt_tab.
    DATA temp258 LIKE sy-tabix.
    FIELD-SYMBOLS <temp259> LIKE LINE OF lo_app->mt_tab.
    DATA temp260 LIKE sy-tabix.
    DATA lv_date_init TYPE d.
    DATA lv_time_init TYPE t.
    FIELD-SYMBOLS <temp261> LIKE LINE OF lo_app->mt_tab.
    DATA temp262 LIKE sy-tabix.
    FIELD-SYMBOLS <temp263> LIKE LINE OF lo_app->mt_tab.
    DATA temp264 LIKE sy-tabix.
    FIELD-SYMBOLS <temp265> LIKE LINE OF lo_app->mt_tab.
    DATA temp266 LIKE sy-tabix.
    DATA temp45 TYPE xsdboolean.
    FIELD-SYMBOLS <temp267> LIKE LINE OF lo_app->mt_tab.
    DATA temp268 LIKE sy-tabix.
    FIELD-SYMBOLS <temp269> LIKE LINE OF lo_app->mt_tab.
    DATA temp270 LIKE sy-tabix.
    DATA lv_ts_cut TYPE timestamp VALUE '20240115123059'.
    FIELD-SYMBOLS <temp271> LIKE LINE OF lo_app->mt_tab.
    DATA temp272 LIKE sy-tabix.
    DATA temp273 TYPE decfloat34.
    DATA temp62 TYPE decfloat34.
    FIELD-SYMBOLS <temp3> LIKE LINE OF lo_app->mt_tab.
    DATA temp4 LIKE sy-tabix.
    FIELD-SYMBOLS <temp274> LIKE LINE OF lo_app->mt_tab.
    DATA temp275 LIKE sy-tabix.
    DATA temp276 TYPE decfloat34.
    DATA temp63 TYPE decfloat34.
    FIELD-SYMBOLS <temp5> LIKE LINE OF lo_app->mt_tab.
    DATA temp6 LIKE sy-tabix.
    lo_app = typed_app( ).
    lo_model = typed_model( lo_app ).

    " accepted
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"PRICE":"1250.00"}}}` )
                                                iv_name      = `MT_TAB` ).
    temp250 = '1250.00'.
    temp2 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp1>.
    sy-tabix = temp2.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp61 = <temp1>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp250
                                        act = temp61 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the ISO spelling ajson wrote, and a plain date
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"DT":"2024-01-15","TM":"12:30:45","TS":"2024-01-15T12:30:45Z"},"1":{"DT":"20240115","TM":""}}}` )
                                                iv_name      = `MT_TAB` ).
    temp252 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp251>.
    sy-tabix = temp252.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp251>-dt ).
    temp254 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp253>.
    sy-tabix = temp254.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = <temp253>-tm ).
    temp256 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp255>.
    sy-tabix = temp256.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = <temp255>-ts ).
    temp258 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp257>.
    sy-tabix = temp258.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp257>-dt ).
    temp260 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp259>.
    sy-tabix = temp260.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp259>-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a cleared picker sends "" - the initial date/time, not eight blanks
    " (which is not IS INITIAL and which ajson shipped back as `    -  -  `)
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"DT":"","TM":""}}}` )
                                                iv_name      = `MT_TAB` ).
    temp262 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp261>.
    sy-tabix = temp262.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date_init
                                        act = <temp261>-dt ).
    temp264 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp263>.
    sy-tabix = temp264.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_time_init
                                        act = <temp263>-tm ).
    temp266 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp265>.
    sy-tabix = temp266.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp45 = boolc( <temp265>-dt IS INITIAL ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp45 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " an instant with a NEGATIVE offset is one ajson cannot read - it is a
    " refusal, not an initial timestamp assigned without a word: the old
    " value stands and the cell is traced
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"2024-01-15T12:30:45Z"}}}` )
                                                iv_name      = `MT_TAB` ).
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"2024-01-15T12:30:45-05:00"}}}` )
                                                iv_name      = `MT_TAB` ).
    temp268 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp267>.
    sy-tabix = temp268.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = <temp267>-ts ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    CLEAR lo_model->mt_skipped.

    " the initial timestamp as ajson writes it is the initial value, not a
    " refusal - it comes back untouched with every sibling edit
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"0000-00-00T00:00:00Z"}}}` )
                                                iv_name      = `MT_TAB` ).
    temp270 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp269>.
    sy-tabix = temp270.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp269>-ts ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a fraction a short TIMESTAMP cannot carry is cut off, not rounded:
    " rounded, .6 made second 60 - 20240115123060 is no timestamp at all
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"2024-01-15T12:30:59.6Z"}}}` )
                                                iv_name      = `MT_TAB` ).
    temp272 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp271>.
    sy-tabix = temp272.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts_cut
                                        act = <temp271>-ts ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " refused: the grouped thousands separator, text into a number - the
    " old value stands (on a system the failed conversion clears the target
    " first; the copy in delta_apply_field puts it back), the good cell in
    " the same delta lands, a field that is not in the delta is no finding
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"PRICE":"abc","NAME":"Laptop","NOT_A_COMPONENT":"x"},"1":{"PRICE":"1,250.00"}}}` )
                                                iv_name      = `MT_TAB` ).
    temp273 = '1250.00'.
    temp4 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp3>.
    sy-tabix = temp4.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp62 = <temp3>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp273
                                        act = temp62 ).
    temp275 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp274>.
    sy-tabix = temp275.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Laptop`
                                        act = <temp274>-name ).
    temp276 = '299.00'.
    temp6 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp5>.
    sy-tabix = temp6.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp63 = <temp5>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp276
                                        act = temp63 ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_model->mt_skipped ) ).

  ENDMETHOD.

  METHOD delta_trace.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA ls_skip TYPE /z2ui5/if_client=>ty_s_model_skip.
    FIELD-SYMBOLS <temp64> LIKE LINE OF lo_model->mt_skipped.
    DATA temp65 LIKE sy-tabix.
    FIELD-SYMBOLS <temp277> LIKE LINE OF lo_app->mt_tab.
    DATA temp278 LIKE sy-tabix.
    FIELD-SYMBOLS <temp66> LIKE LINE OF <temp277>-t_pos.
    DATA temp67 LIKE sy-tabix.
    FIELD-SYMBOLS <temp279> LIKE LINE OF lo_model->mt_skipped.
    DATA temp280 LIKE sy-tabix.
    lo_app = typed_app( ).
    lo_model = typed_model( lo_app ).

    " a top-level cell: name, row, field, the raw value, no parent
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"1":{"PRICE":"1,250.00"}}}` )
                                                iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp65 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp64>.
    sy-tabix = temp65.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_skip = <temp64>.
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
    temp278 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp277>.
    sy-tabix = temp278.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp67 = sy-tabix.
    READ TABLE <temp277>-t_pos INDEX 1 ASSIGNING <temp66>.
    sy-tabix = temp67.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = <temp66>-qty ).
    temp280 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp279>.
    sy-tabix = temp280.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_skip = <temp279>.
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
    DATA temp281 TYPE ltcl_app_typed=>ty_s_row.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp282 TYPE decfloat34.
    DATA temp68 TYPE decfloat34.
    FIELD-SYMBOLS <temp7> LIKE LINE OF lo_app->mt_sorted.
    DATA temp8 LIKE sy-tabix.
    FIELD-SYMBOLS <temp283> LIKE LINE OF lo_app->mt_sorted.
    DATA temp284 LIKE sy-tabix.
    DATA temp285 LIKE REF TO mo_app->mt_sorted.
    DATA temp286 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp287> LIKE LINE OF mo_app->mt_sorted.
    DATA temp288 LIKE sy-tabix.
    DATA temp289 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp290> LIKE LINE OF mo_app->mt_sorted.
    DATA temp291 LIKE sy-tabix.
    DATA temp292 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp293> LIKE LINE OF mo_app->mt_sorted.
    DATA temp294 LIKE sy-tabix.
    DATA lv_col2 TYPE i.
    lo_app = typed_app( ).
    CLEAR temp281.
    temp281-name = `Monitor`.
    temp281-price = '299.00'.
    INSERT temp281 INTO TABLE lo_app->mt_sorted.
    lo_model = typed_model( lo_app ).

    " a key and a non-key cell of the one row: written, the table re-sorted
    " by the new key (decided by RTTI: the ASSIGN to a standard-table field
    " symbol is a runtime error on a system)
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"PRICE":"1250.00","NAME":"Screen"}}}` )
                                                iv_name      = `MT_SORTED` ).
    temp282 = '1250.00'.
    temp8 = sy-tabix.
    READ TABLE lo_app->mt_sorted INDEX 1 ASSIGNING <temp7>.
    sy-tabix = temp8.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp68 = <temp7>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp282
                                        act = temp68 ).
    temp284 = sy-tabix.
    READ TABLE lo_app->mt_sorted INDEX 1 ASSIGNING <temp283>.
    sy-tabix = temp284.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Screen`
                                        act = <temp283>-name ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the fixture's sorted table, through the model path: a cell of the
    " first row in the order the model wrote it
    GET REFERENCE OF mo_app->mt_sorted INTO temp285.
bind( temp285 ).
    CREATE OBJECT temp286 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp286->main_json_to_attri( delta( `{"MT_SORTED":{"__delta":{"0":{"COL2":1}}}}` ) ).
    temp288 = sy-tabix.
    READ TABLE mo_app->mt_sorted INDEX 1 ASSIGNING <temp287>.
    sy-tabix = temp288.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = <temp287>-col2 ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

    " the key of the first row made the second row's: refused, traced, the
    " table as it was
    CREATE OBJECT temp289 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp289->main_json_to_attri( delta( `{"MT_SORTED":{"__delta":{"0":{"COL1":"y"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_app->mt_sorted ) ).
    temp291 = sy-tabix.
    READ TABLE mo_app->mt_sorted INDEX 1 ASSIGNING <temp290>.
    sy-tabix = temp291.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = <temp290>-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).

    " a refused cell next to the duplicate key is traced once, not once by
    " the cell and once more by the refused row
    CLEAR mo_model->mt_skipped.
    CREATE OBJECT temp292 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp292->main_json_to_attri(
        delta( `{"MT_SORTED":{"__delta":{"0":{"COL1":"y","COL2":"abc"}}}}` ) ).
    temp294 = sy-tabix.
    READ TABLE mo_app->mt_sorted INDEX 1 ASSIGNING <temp293>.
    sy-tabix = temp294.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = <temp293>-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_model->mt_skipped ) ).
    LOOP AT mo_model->mt_skipped TRANSPORTING NO FIELDS WHERE field = `COL2`. "#EC CI_SORTSEQ
      lv_col2 = lv_col2 + 1.
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lv_col2 ).

  ENDMETHOD.

  METHOD delta_sorted_dup_order.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA temp295 TYPE ltcl_app_typed=>ty_t_grp_sorted.
    DATA temp296 LIKE LINE OF temp295.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_before TYPE string.
    DATA lv_first TYPE ltcl_app_typed=>ty_s_grp-name.
    FIELD-SYMBOLS <temp69> LIKE LINE OF lo_app->mt_grp_sorted.
    DATA temp70 LIKE sy-tabix.
    DATA lv_after TYPE string.
    FIELD-SYMBOLS <temp297> LIKE LINE OF lo_app->mt_grp_sorted.
    DATA temp298 LIKE sy-tabix.
    lo_app = typed_app( ).
    CLEAR temp295.
    temp296-grp = 1.
    temp296-name = `A`.
    INSERT temp296 INTO TABLE temp295.
    temp296-grp = 1.
    temp296-name = `B`.
    INSERT temp296 INTO TABLE temp295.
    temp296-grp = 2.
    temp296-name = `C`.
    INSERT temp296 INTO TABLE temp295.
    lo_app->mt_grp_sorted = temp295.
    lo_model = typed_model( lo_app ).
    " the order the table has is the order the client got - whatever the
    " inserts above made of the two rows that share a key
    lv_before = lo_app->grp_sorted_names( ).
    temp70 = sy-tabix.
    READ TABLE lo_app->mt_grp_sorted INDEX 1 ASSIGNING <temp69>.
    sy-tabix = temp70.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    lv_first = <temp69>-name.

    " a non-key cell of the third row. The table goes through a standard
    " copy and back row by row, and an INSERT INTO TABLE puts a row BEFORE
    " the rows that have its key: rebuilt first row first, the two rows of
    " key 1 changed places - on every delta, and the next "row 0" was the
    " other row
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"2":{"NAME":"X"}}}` )
                                                iv_name      = `MT_GRP_SORTED` ).
    lv_after = replace( val  = lv_before
                              sub  = `C`
                              with = `X` ).
    cl_abap_unit_assert=>assert_equals( exp = lv_after
                                        act = lo_app->grp_sorted_names( ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_model->mv_client_stale ).

    " ... and a second one, into the group itself
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NAME":"Q"}}}` )
                                                iv_name      = `MT_GRP_SORTED` ).
    lv_after = replace( val  = lv_after
                        sub  = lv_first
                        with = `Q` ).
    cl_abap_unit_assert=>assert_equals( exp = lv_after
                                        act = lo_app->grp_sorted_names( ) ).
    temp298 = sy-tabix.
    READ TABLE lo_app->mt_grp_sorted INDEX 1 ASSIGNING <temp297>.
    sy-tabix = temp298.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Q`
                                        act = <temp297>-name ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_model->mv_client_stale ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD whole_sorted_array_stale.

    " a table sent whole (a row added on the client): a sorted one holds
    " the rows by its key, whatever the order of the array - the client
    " still calls the first row of ITS array row 0, and has to be told
    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA temp299 TYPE ltcl_app_typed=>ty_t_sorted.
    DATA temp300 LIKE LINE OF temp299.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp301 LIKE REF TO lo_app->mt_sorted.
    DATA temp302 LIKE REF TO lo_app->mt_tab.
    FIELD-SYMBOLS <temp303> LIKE LINE OF lo_app->mt_sorted.
    DATA temp304 LIKE sy-tabix.
    FIELD-SYMBOLS <temp305> LIKE LINE OF lo_app->mt_tab.
    DATA temp306 LIKE sy-tabix.
    lo_app = typed_app( ).
    CLEAR temp299.
    temp300-name = `A`.
    INSERT temp300 INTO TABLE temp299.
    lo_app->mt_sorted = temp299.
    lo_model = typed_model( lo_app ).
    GET REFERENCE OF lo_app->mt_sorted INTO temp301.
edge_bind( io_model = lo_model
               ir_val   = temp301
               iv_name  = `/MT_SORTED` ).
    GET REFERENCE OF lo_app->mt_tab INTO temp302.
edge_bind( io_model = lo_model
               ir_val   = temp302
               iv_name  = `/MT_TAB` ).

    model_in( lo_model )->main_json_to_attri( delta( `{"MT_SORTED":[{"NAME":"B"},{"NAME":"A"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_app->mt_sorted ) ).
    temp304 = sy-tabix.
    READ TABLE lo_app->mt_sorted INDEX 1 ASSIGNING <temp303>.
    sy-tabix = temp304.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `A`
                                        act = <temp303>-name ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_model->mv_client_stale ).

    " a standard table keeps the order it was sent in - nothing to tell
    lo_model->mv_client_stale = abap_false.
    model_in( lo_model )->main_json_to_attri( delta( `{"MT_TAB":[{"NAME":"B"},{"NAME":"A"}]}` ) ).
    temp306 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp305>.
    sy-tabix = temp306.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = <temp305>-name ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_model->mv_client_stale ).

  ENDMETHOD.

  METHOD delta_sorted_key_moves.

    " a unique key: the first row gets the highest key and is the last row
    " now. The client still calls it row 0 - it has to be told
    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA temp307 TYPE ltcl_app_typed=>ty_t_sorted.
    DATA temp308 LIKE LINE OF temp307.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp309> LIKE LINE OF lo_app->mt_sorted.
    DATA temp310 LIKE sy-tabix.
    FIELD-SYMBOLS <temp311> LIKE LINE OF lo_app->mt_sorted.
    DATA temp312 LIKE sy-tabix.
    DATA temp313 TYPE ltcl_app_typed=>ty_t_sorted.
    DATA temp314 LIKE LINE OF temp313.
    FIELD-SYMBOLS <temp315> LIKE LINE OF lo_app->mt_sorted.
    DATA temp316 LIKE sy-tabix.
    DATA temp317 TYPE ltcl_app_typed=>ty_t_grp_sorted.
    DATA temp318 LIKE LINE OF temp317.
    DATA lv_first TYPE ltcl_app_typed=>ty_s_grp-name.
    FIELD-SYMBOLS <temp71> LIKE LINE OF lo_app->mt_grp_sorted.
    DATA temp72 LIKE sy-tabix.
    DATA lv_rest TYPE string.
    lo_app = typed_app( ).
    CLEAR temp307.
    temp308-name = `A`.
    INSERT temp308 INTO TABLE temp307.
    temp308-name = `B`.
    INSERT temp308 INTO TABLE temp307.
    temp308-name = `C`.
    INSERT temp308 INTO TABLE temp307.
    lo_app->mt_sorted = temp307.
    lo_model = typed_model( lo_app ).

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NAME":"Z"}}}` )
                                                iv_name      = `MT_SORTED` ).
    temp310 = sy-tabix.
    READ TABLE lo_app->mt_sorted INDEX 1 ASSIGNING <temp309>.
    sy-tabix = temp310.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = <temp309>-name ).
    temp312 = sy-tabix.
    READ TABLE lo_app->mt_sorted INDEX 3 ASSIGNING <temp311>.
    sy-tabix = temp312.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Z`
                                        act = <temp311>-name ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_model->mv_client_stale ).

    " a key edit that keeps the row where it is moves nothing
    lo_app = typed_app( ).
    CLEAR temp313.
    temp314-name = `A`.
    INSERT temp314 INTO TABLE temp313.
    temp314-name = `C`.
    INSERT temp314 INTO TABLE temp313.
    lo_app->mt_sorted = temp313.
    lo_model = typed_model( lo_app ).

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NAME":"B","PRICE":"1.00"}}}` )
                                                iv_name      = `MT_SORTED` ).
    temp316 = sy-tabix.
    READ TABLE lo_app->mt_sorted INDEX 1 ASSIGNING <temp315>.
    sy-tabix = temp316.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = <temp315>-name ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_model->mv_client_stale ).

    " a non-unique key: the moved row is reported, the group it left and
    " the rows it joins keep their order
    lo_app = typed_app( ).
    CLEAR temp317.
    temp318-grp = 1.
    temp318-name = `A`.
    INSERT temp318 INTO TABLE temp317.
    temp318-grp = 1.
    temp318-name = `B`.
    INSERT temp318 INTO TABLE temp317.
    temp318-grp = 1.
    temp318-name = `C`.
    INSERT temp318 INTO TABLE temp317.
    temp318-grp = 2.
    temp318-name = `D`.
    INSERT temp318 INTO TABLE temp317.
    lo_app->mt_grp_sorted = temp317.
    lo_model = typed_model( lo_app ).

    temp72 = sy-tabix.
    READ TABLE lo_app->mt_grp_sorted INDEX 1 ASSIGNING <temp71>.
    sy-tabix = temp72.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    lv_first = <temp71>-name.
    lv_rest = condense( replace( val  = lo_app->grp_sorted_names( )
                                       sub  = lv_first
                                       with = `` ) ).

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"GRP":3}}}` )
                                                iv_name      = `MT_GRP_SORTED` ).
    cl_abap_unit_assert=>assert_equals( exp = |{ lv_rest } { lv_first }|
                                        act = lo_app->grp_sorted_names( ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = lo_model->mv_client_stale ).

  ENDMETHOD.

  METHOD delta_hashed_order.

    " a hashed table has no sort order: its rows stay where they are, key
    " edit or not, and nothing is stale
    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA temp319 TYPE ltcl_app_typed=>ty_t_grp_hashed.
    DATA temp320 LIKE LINE OF temp319.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp321> LIKE LINE OF lo_app->mt_grp_hashed.
    DATA temp322 LIKE sy-tabix.
    lo_app = typed_app( ).
    CLEAR temp319.
    temp320-grp = 1.
    temp320-name = `A`.
    INSERT temp320 INTO TABLE temp319.
    temp320-grp = 1.
    temp320-name = `B`.
    INSERT temp320 INTO TABLE temp319.
    temp320-grp = 2.
    temp320-name = `C`.
    INSERT temp320 INTO TABLE temp319.
    lo_app->mt_grp_hashed = temp319.
    lo_model = typed_model( lo_app ).

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NAME":"Z"},"1":{"GRP":7}}}` )
                                                iv_name      = `MT_GRP_HASHED` ).
    cl_abap_unit_assert=>assert_equals( exp = `Z B C`
                                        act = lo_app->grp_hashed_names( ) ).
    temp322 = sy-tabix.
    READ TABLE lo_app->mt_grp_hashed WITH KEY name = `B` ASSIGNING <temp321>.
    sy-tabix = temp322.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = <temp321>-grp ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_model->mv_client_stale ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_row_past_end.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA ls_skip TYPE /z2ui5/if_client=>ty_s_model_skip.
    FIELD-SYMBOLS <temp73> LIKE LINE OF lo_model->mt_skipped.
    DATA temp74 LIKE sy-tabix.
    FIELD-SYMBOLS <temp323> LIKE LINE OF lo_app->mt_tab.
    DATA temp324 LIKE sy-tabix.
    FIELD-SYMBOLS <temp325> LIKE LINE OF lo_app->mt_tab.
    DATA temp326 LIKE sy-tabix.
    FIELD-SYMBOLS <temp75> LIKE LINE OF <temp325>-t_pos.
    DATA temp76 LIKE sy-tabix.
    FIELD-SYMBOLS <temp327> LIKE LINE OF lo_model->mt_skipped.
    DATA temp328 LIKE sy-tabix.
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
    temp74 = sy-tabix.
    READ TABLE lo_model->mt_skipped WITH KEY field = `NAME` ASSIGNING <temp73>.
    sy-tabix = temp74.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_skip = <temp73>. "#EC CI_SORTSEQ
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
    temp324 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp323>.
    sy-tabix = temp324.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <temp323>-t_pos ) ).
    temp326 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp325>.
    sy-tabix = temp326.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp76 = sy-tabix.
    READ TABLE <temp325>-t_pos INDEX 1 ASSIGNING <temp75>.
    sy-tabix = temp76.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = <temp75>-qty ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp328 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp327>.
    sy-tabix = temp328.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_skip = <temp327>.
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
    FIELD-SYMBOLS <temp329> LIKE LINE OF lo_app->mt_tree.
    DATA temp330 LIKE sy-tabix.
    FIELD-SYMBOLS <temp331> LIKE LINE OF lo_app->mt_tree.
    DATA temp332 LIKE sy-tabix.
    FIELD-SYMBOLS <temp333> LIKE LINE OF lo_app->mt_tree.
    DATA temp334 LIKE sy-tabix.
    FIELD-SYMBOLS <temp335> LIKE LINE OF lo_app->mt_tree.
    DATA temp336 LIKE sy-tabix.
    FIELD-SYMBOLS <temp337> LIKE LINE OF lo_app->mt_tree.
    DATA temp338 LIKE sy-tabix.
    FIELD-SYMBOLS <temp339> LIKE LINE OF lo_app->mt_tree.
    DATA temp340 LIKE sy-tabix.
    lo_app = tree_app( ).
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " what the client sends for an edit of /MT_TREE/0/S_ADR/CITY: the whole
    " structure, read from its current model - every component lands
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"S_ADR":{"CITY":"New Town","ZIP":"00000"}}}}` )
                                                iv_name      = `MT_TREE` ).
    temp330 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp329>.
    sy-tabix = temp330.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `New Town`
                                        act = <temp329>-s_adr-city ).
    temp332 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp331>.
    sy-tabix = temp332.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `00000`
                                        act = <temp331>-s_adr-zip ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a component the object leaves out is cleared, not kept: the cell is a
    " replace (see delta_apply_field). The client leaves out only what it
    " never received - an initial value under omit_initial - so for its own
    " requests the two readings agree; this pins which one the model takes
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"S_ADR":{"CITY":"Other Town"}}}}` )
                                                iv_name      = `MT_TREE` ).
    temp334 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp333>.
    sy-tabix = temp334.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Other Town`
                                        act = <temp333>-s_adr-city ).
    temp336 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp335>.
    sy-tabix = temp336.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp335>-s_adr-zip ).
    " the sibling cells of the row are no part of the structure
    temp338 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp337>.
    sy-tabix = temp338.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Manager`
                                        act = <temp337>-user ).
    temp340 = sy-tabix.
    READ TABLE lo_app->mt_tree INDEX 1 ASSIGNING <temp339>.
    sy-tabix = temp340.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <temp339>-nodes ) ).

  ENDMETHOD.

  METHOD delta_kind_refused.

    " a cell whose column takes no value of the shape the wire carries is
    " traced and left alone, never assigned: a string into a REF TO data or
    " a scalar into a nested table is no class-based exception on a system
    " but a runtime error, so the skip has to be decided up front. The
    " reference cell needs no crafted request - ajson ships it as its plain
    " value, and an Input bound to it sends a string back
    DATA temp341 LIKE REF TO mo_app->mt_rows_ref.
    DATA lr_before TYPE REF TO string.
    FIELD-SYMBOLS <temp77> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp78 LIKE sy-tabix.
    DATA temp342 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp343> LIKE LINE OF mo_model->mt_skipped.
    DATA temp344 LIKE sy-tabix.
    FIELD-SYMBOLS <temp345> LIKE LINE OF mo_model->mt_skipped.
    DATA temp346 LIKE sy-tabix.
    FIELD-SYMBOLS <temp347> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp348 LIKE sy-tabix.
    DATA temp46 TYPE xsdboolean.
    FIELD-SYMBOLS <temp349> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp350 LIKE sy-tabix.
    DATA temp351 LIKE REF TO mo_app->mt_nested.
    DATA temp352 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp353> LIKE LINE OF mo_model->mt_skipped.
    DATA temp354 LIKE sy-tabix.
    FIELD-SYMBOLS <temp355> LIKE LINE OF mo_app->mt_nested.
    DATA temp356 LIKE sy-tabix.
    FIELD-SYMBOLS <temp357> LIKE LINE OF mo_app->mt_nested.
    DATA temp358 LIKE sy-tabix.
    GET REFERENCE OF mo_app->mt_rows_ref INTO temp341.
bind( temp341 ).
    temp78 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp77>.
    sy-tabix = temp78.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    lr_before = <temp77>-r_elem.
    CREATE OBJECT temp342 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp342->main_json_to_attri( delta( `{"MT_ROWS_REF":{"__delta":{"0":{"R_ELEM":"x"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 1
                                                                         act = lines( mo_model->mt_skipped ) ).
    temp344 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp343>.
    sy-tabix = temp344.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `R_ELEM`
                                        act = <temp343>-field ).
    temp346 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp345>.
    sy-tabix = temp346.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = <temp345>-value ).
    temp348 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp347>.
    sy-tabix = temp348.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp46 = boolc( <temp347>-r_elem = lr_before ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp46 ).
    temp350 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp349>.
    sy-tabix = temp350.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `cell-ref`
                                        act = <temp349>-r_elem->* ).

    " a scalar into a nested table column, next to a digit-only key that
    " would address a component by position: the first is traced, the
    " second skipped, the row is untouched
    CLEAR mo_model->mt_skipped.
    GET REFERENCE OF mo_app->mt_nested INTO temp351.
bind( temp351 ).
    CREATE OBJECT temp352 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp352->main_json_to_attri( delta( `{"MT_NESTED":{"__delta":{"0":{"T_ITEMS":"x","0":"y"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 1
                                                                         act = lines( mo_model->mt_skipped ) ).
    temp354 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp353>.
    sy-tabix = temp354.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `T_ITEMS`
                                        act = <temp353>-field ).
    temp356 = sy-tabix.
    READ TABLE mo_app->mt_nested INDEX 1 ASSIGNING <temp355>.
    sy-tabix = temp356.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <temp355>-t_items ) ).
    temp358 = sy-tabix.
    READ TABLE mo_app->mt_nested INDEX 1 ASSIGNING <temp357>.
    sy-tabix = temp358.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `n1`
                                        act = <temp357>-id ).

  ENDMETHOD.

  METHOD delta_mass_edit.

    DATA lo_app TYPE REF TO ltcl_app_typed.
      DATA temp359 TYPE ltcl_app_typed=>ty_s_row.
      DATA temp79 TYPE ltcl_app_typed=>ty_t_pos.
      DATA temp80 LIKE LINE OF temp79.
      DATA temp81 TYPE ltcl_app_typed=>ty_t_pos_sorted.
      DATA temp82 LIKE LINE OF temp81.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_json TYPE string.
      FIELD-SYMBOLS <temp360> LIKE LINE OF lo_app->mt_tab.
      DATA temp361 LIKE sy-tabix.
    DATA temp362 TYPE decfloat34.
    DATA temp83 TYPE decfloat34.
    FIELD-SYMBOLS <temp9> LIKE LINE OF lo_app->mt_tab.
    DATA temp10 LIKE sy-tabix.
    DATA temp363 TYPE decfloat34.
    DATA temp84 TYPE decfloat34.
    FIELD-SYMBOLS <temp11> LIKE LINE OF lo_app->mt_tab.
    DATA temp12 LIKE sy-tabix.
    DATA temp364 TYPE decfloat34.
    DATA temp85 TYPE decfloat34.
    FIELD-SYMBOLS <temp13> LIKE LINE OF lo_app->mt_tab.
    DATA temp14 LIKE sy-tabix.
    FIELD-SYMBOLS <temp365> LIKE LINE OF lo_app->mt_tab.
    DATA temp366 LIKE sy-tabix.
    FIELD-SYMBOLS <temp86> LIKE LINE OF <temp365>-t_pos.
    DATA temp87 LIKE sy-tabix.
    FIELD-SYMBOLS <temp367> LIKE LINE OF lo_app->mt_tab.
    DATA temp368 LIKE sy-tabix.
    FIELD-SYMBOLS <temp88> LIKE LINE OF <temp367>-t_sorted.
    DATA temp89 LIKE sy-tabix.
    FIELD-SYMBOLS <temp369> LIKE LINE OF lo_app->mt_tab.
    DATA temp370 LIKE sy-tabix.
    FIELD-SYMBOLS <temp90> LIKE LINE OF <temp369>-t_pos.
    DATA temp91 LIKE sy-tabix.
    DATA temp47 TYPE xsdboolean.
    DATA temp6 LIKE sy-subrc.
    CREATE OBJECT lo_app TYPE ltcl_app_typed.
    DO 6 TIMES.
      CLEAR temp359.
      temp359-name = |row-{ sy-index }|.
      temp359-price = sy-index * 100.
      CLEAR temp79.
      temp80-qty = sy-index.
      INSERT temp80 INTO TABLE temp79.
      temp359-t_pos = temp79.
      CLEAR temp81.
      temp82-qty = 1.
      INSERT temp82 INTO TABLE temp81.
      temp359-t_sorted = temp81.
      INSERT temp359 INTO TABLE lo_app->mt_tab.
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
      temp361 = sy-tabix.
      READ TABLE lo_app->mt_tab INDEX sy-index ASSIGNING <temp360>.
      sy-tabix = temp361.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = |edited-{ sy-index }|
                                          act = <temp360>-name ).
    ENDDO.
    temp362 = '10.50'.
    temp10 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp9>.
    sy-tabix = temp10.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp83 = <temp9>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp362
                                        act = temp83 ).
    temp363 = '60.50'.
    temp12 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 6 ASSIGNING <temp11>.
    sy-tabix = temp12.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp84 = <temp11>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp363
                                        act = temp84 ).
    " the refused price keeps its value - the good name in the SAME row was
    " written
    temp364 = '300'.
    temp14 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 3 ASSIGNING <temp13>.
    sy-tabix = temp14.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp85 = <temp13>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp364
                                        act = temp85 ).
    " the nested standard table took its cell, the nested sorted one too
    temp366 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 4 ASSIGNING <temp365>.
    sy-tabix = temp366.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp87 = sy-tabix.
    READ TABLE <temp365>-t_pos INDEX 1 ASSIGNING <temp86>.
    sy-tabix = temp87.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 9
                                        act = <temp86>-qty ).
    temp368 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 5 ASSIGNING <temp367>.
    sy-tabix = temp368.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp89 = sy-tabix.
    READ TABLE <temp367>-t_sorted INDEX 1 ASSIGNING <temp88>.
    sy-tabix = temp89.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 5
                                        act = <temp88>-qty ).
    " a cell the delta did not name is untouched, and no row came or went
    temp370 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp369>.
    sy-tabix = temp370.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp91 = sy-tabix.
    READ TABLE <temp369>-t_pos INDEX 1 ASSIGNING <temp90>.
    sy-tabix = temp91.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = <temp90>-qty ).
    cl_abap_unit_assert=>assert_equals( exp = 6
                                        act = lines( lo_app->mt_tab ) ).

    " exactly the one refusal is traced, naming its cell
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    READ TABLE lo_model->mt_skipped WITH KEY name = `MT_TAB` row = 3 field = `PRICE` value = `1,250.00` TRANSPORTING NO FIELDS.
    temp6 = sy-subrc.
    temp47 = boolc( temp6 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp47 ). "#EC CI_SORTSEQ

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
    FIELD-SYMBOLS <temp371> LIKE LINE OF lo_app->mt_tab.
    DATA temp372 LIKE sy-tabix.
    FIELD-SYMBOLS <temp373> LIKE LINE OF lo_app->mt_tab.
    DATA temp374 LIKE sy-tabix.
    FIELD-SYMBOLS <temp375> LIKE LINE OF lo_app->mt_tab.
    DATA temp376 LIKE sy-tabix.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp377 LIKE REF TO lo_app->mt_tab.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_out TYPE string.
    DATA temp92 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp378 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp93 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp379> LIKE LINE OF lo_app->mt_tab.
    DATA temp380 LIKE sy-tabix.
    FIELD-SYMBOLS <temp94> LIKE LINE OF lo_app->mt_tab.
    DATA temp95 LIKE sy-tabix.
    DATA temp48 TYPE xsdboolean.
    FIELD-SYMBOLS <temp381> LIKE LINE OF lo_app->mt_tab.
    DATA temp382 LIKE sy-tabix.
    FIELD-SYMBOLS <temp96> LIKE LINE OF lo_app->mt_tab.
    DATA temp97 LIKE sy-tabix.
    DATA temp49 TYPE xsdboolean.
    FIELD-SYMBOLS <temp383> LIKE LINE OF lo_app->mt_tab.
    DATA temp384 LIKE sy-tabix.
    FIELD-SYMBOLS <temp385> LIKE LINE OF lo_app->mt_tab.
    DATA temp386 LIKE sy-tabix.
    FIELD-SYMBOLS <temp387> LIKE LINE OF lo_app->mt_tab.
    DATA temp388 LIKE sy-tabix.
    FIELD-SYMBOLS <temp389> LIKE LINE OF lo_app->mt_tab.
    DATA temp390 LIKE sy-tabix.
    DATA temp391 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    lo_app = typed_app( ).
    " row 1 leaves all three initial, row 2 fills them
    temp372 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp371>.
    sy-tabix = temp372.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp371>-dt = lv_date.
    temp374 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp373>.
    sy-tabix = temp374.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp373>-tm = lv_time.
    temp376 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp375>.
    sy-tabix = temp376.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp375>-ts = lv_ts.
    lo_model = typed_model( lo_app ).
    GET REFERENCE OF lo_app->mt_tab INTO temp377.
lr_attri = lo_model->main_attri_search( temp377 ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_TAB`.
    CREATE OBJECT temp92 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_out = temp92->main_json_stringify( ).

    " the client sends the table back whole (a row added or removed on the
    " client replaces the delta with the array)
    CLEAR lo_app->mt_tab.
    temp378 ?= /z2ui5/cl_ui5_ajs=>parse( lv_out ).
    CREATE OBJECT temp93 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp93->main_json_to_attri( temp378 ).

    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_app->mt_tab ) ).
    temp380 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp379>.
    sy-tabix = temp380.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp95 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp94>.
    sy-tabix = temp95.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp48 = boolc( <temp379>-dt IS INITIAL ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp48
                                      msg = |an initial date came back as '{ <temp94>-dt }'| ).
    temp382 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp381>.
    sy-tabix = temp382.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp97 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp96>.
    sy-tabix = temp97.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp49 = boolc( <temp381>-tm IS INITIAL ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp49
                                      msg = |an initial time came back as '{ <temp96>-tm }'| ).
    temp384 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp383>.
    sy-tabix = temp384.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp383>-ts ).
    temp386 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp385>.
    sy-tabix = temp386.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp385>-dt ).
    temp388 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp387>.
    sy-tabix = temp388.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = <temp387>-tm ).
    temp390 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp389>.
    sy-tabix = temp390.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = <temp389>-ts ).
    " and the next render ships exactly what the first one did
    CREATE OBJECT temp391 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_out
                                        act = temp391->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD delta_null_clears.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    FIELD-SYMBOLS <temp392> LIKE LINE OF lo_app->mt_tab.
    DATA temp393 LIKE sy-tabix.
    FIELD-SYMBOLS <temp394> LIKE LINE OF lo_app->mt_tab.
    DATA temp395 LIKE sy-tabix.
    FIELD-SYMBOLS <temp396> LIKE LINE OF lo_app->mt_tab.
    DATA temp397 LIKE sy-tabix.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp398> LIKE LINE OF lo_app->mt_tab.
    DATA temp399 LIKE sy-tabix.
    FIELD-SYMBOLS <temp400> LIKE LINE OF lo_app->mt_tab.
    DATA temp401 LIKE sy-tabix.
    FIELD-SYMBOLS <temp402> LIKE LINE OF lo_app->mt_tab.
    DATA temp403 LIKE sy-tabix.
    FIELD-SYMBOLS <temp98> LIKE LINE OF lo_app->mt_tab.
    DATA temp99 LIKE sy-tabix.
    DATA temp50 TYPE xsdboolean.
    FIELD-SYMBOLS <temp404> LIKE LINE OF lo_app->mt_tab.
    DATA temp405 LIKE sy-tabix.
    FIELD-SYMBOLS <temp100> LIKE LINE OF lo_app->mt_tab.
    DATA temp101 LIKE sy-tabix.
    DATA temp51 TYPE xsdboolean.
    FIELD-SYMBOLS <temp406> LIKE LINE OF lo_app->mt_tab.
    DATA temp407 LIKE sy-tabix.
    FIELD-SYMBOLS <temp408> LIKE LINE OF lo_app->mt_tab.
    DATA temp409 LIKE sy-tabix.
    FIELD-SYMBOLS <temp410> LIKE LINE OF lo_app->mt_tab.
    DATA temp411 LIKE sy-tabix.
    lo_app = typed_app( ).
    temp393 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp392>.
    sy-tabix = temp393.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp392>-dt = '20240115'.
    temp395 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp394>.
    sy-tabix = temp395.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp394>-tm = '123045'.
    temp397 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp396>.
    sy-tabix = temp397.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp396>-ts = '20240115123045'.
    lo_model = typed_model( lo_app ).

    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"NAME":null,"PRICE":null,"DT":null,"TM":null,"TS":null}}}` )
        iv_name      = `MT_TAB` ).

    temp399 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp398>.
    sy-tabix = temp399.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp398>-name ).
    temp401 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp400>.
    sy-tabix = temp401.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp400>-price ).
    temp403 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp402>.
    sy-tabix = temp403.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp99 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp98>.
    sy-tabix = temp99.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp50 = boolc( <temp402>-dt IS INITIAL ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp50
                                      msg = |a null date became '{ <temp98>-dt }'| ).
    temp405 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp404>.
    sy-tabix = temp405.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp101 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp100>.
    sy-tabix = temp101.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp51 = boolc( <temp404>-tm IS INITIAL ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp51
                                      msg = |a null time became '{ <temp100>-tm }'| ).
    temp407 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp406>.
    sy-tabix = temp407.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp406>-ts ).
    " the other row and the nested table are not part of the delta
    temp409 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp408>.
    sy-tabix = temp409.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Monitor`
                                        act = <temp408>-name ).
    temp411 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp410>.
    sy-tabix = temp411.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <temp410>-t_pos ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_number_kinds.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_app TYPE REF TO ltcl_app_conv.
    DATA temp412 TYPE ltcl_app_conv=>ty_t_row.
    DATA temp413 LIKE LINE OF temp412.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp414 TYPE decfloat34.
    FIELD-SYMBOLS <temp102> LIKE LINE OF lo_app->mt_row.
    DATA temp103 LIKE sy-tabix.
    DATA temp415 TYPE string.
    FIELD-SYMBOLS <temp104> LIKE LINE OF lo_app->mt_row.
    DATA temp105 LIKE sy-tabix.
    DATA lv_big TYPE p LENGTH 16 DECIMALS 0.
    FIELD-SYMBOLS <temp416> LIKE LINE OF lo_app->mt_row.
    DATA temp417 LIKE sy-tabix.
    DATA temp418 TYPE decfloat34.
    DATA temp106 TYPE decfloat34.
    FIELD-SYMBOLS <temp15> LIKE LINE OF lo_app->mt_row.
    DATA temp16 LIKE sy-tabix.
    DATA temp419 TYPE decfloat34.
    DATA temp107 TYPE decfloat34.
    FIELD-SYMBOLS <temp17> LIKE LINE OF lo_app->mt_row.
    DATA temp18 LIKE sy-tabix.
    DATA temp420 TYPE decfloat34.
    DATA temp108 TYPE decfloat34.
    FIELD-SYMBOLS <temp19> LIKE LINE OF lo_app->mt_row.
    DATA temp20 LIKE sy-tabix.
    FIELD-SYMBOLS <temp421> LIKE LINE OF lo_app->mt_row.
    DATA temp422 LIKE sy-tabix.
    FIELD-SYMBOLS <temp423> LIKE LINE OF lo_app->mt_row.
    DATA temp424 LIKE sy-tabix.
    DATA temp425 TYPE string.
    FIELD-SYMBOLS <temp109> LIKE LINE OF lo_app->mt_row.
    DATA temp110 LIKE sy-tabix.
    FIELD-SYMBOLS <temp426> LIKE LINE OF lo_model->mt_skipped.
    DATA temp427 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_conv.
    CLEAR temp412.
    temp413-qty = 7.
    temp413-text = `seven`.
    INSERT temp413 INTO TABLE temp412.
    lo_app->mt_row = temp412.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " a JSON number and a JSON string carry the same text to the cell: the
    " raw text converts, no binary float sits in between (0.1 stays 0.1)
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DEC":0.1,"NUMC":"42","BIG":"9007199254740993","PRICE":-12.5}}}` )
        iv_name      = `MT_ROW` ).
    temp414 = '0.1'.
    temp103 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp102>.
    sy-tabix = temp103.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = temp414
                                        act = <temp102>-dec ).
    temp105 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp104>.
    sy-tabix = temp105.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp415 = <temp104>-numc.
    cl_abap_unit_assert=>assert_equals( exp = `00042`
                                        act = temp415 ).
    lv_big = 9007199254740992.
    lv_big = lv_big + 1.
    temp417 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp416>.
    sy-tabix = temp417.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_big
                                        act = <temp416>-big ).
    temp418 = '-12.5'.
    temp16 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp15>.
    sy-tabix = temp16.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp106 = <temp15>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp418
                                        act = temp106 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " more decimals than the packed cell has: rounded half away from zero,
    " as the text-to-packed conversion does it - not cut off, not refused
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"PRICE":"1.235"}}}` )
        iv_name      = `MT_ROW` ).
    temp419 = '1.24'.
    temp18 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp17>.
    sy-tabix = temp18.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp107 = <temp17>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp419
                                        act = temp107 ).
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"PRICE":"-1.235"}}}` )
        iv_name      = `MT_ROW` ).
    temp420 = '-1.24'.
    temp20 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp19>.
    sy-tabix = temp20.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp108 = <temp19>-price.
    cl_abap_unit_assert=>assert_equals( exp = temp420
                                        act = temp108 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a boolean into a number column is a refusal, traced, the old value
    " kept; into a boolean column it is the flag; into a text column the
    " text of the flag
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"QTY":true,"FLAG":true,"TEXT":true}}}` )
        iv_name      = `MT_ROW` ).
    temp422 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp421>.
    sy-tabix = temp422.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = <temp421>-qty ).
    temp424 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp423>.
    sy-tabix = temp424.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = <temp423>-flag ).
    temp425 = abap_true.
    temp110 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp109>.
    sy-tabix = temp110.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = temp425
                                        act = <temp109>-text ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp427 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp426>.
    sy-tabix = temp427.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `QTY`
                                        act = <temp426>-field ).

  ENDMETHOD.

  METHOD delta_three_levels.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_app TYPE REF TO ltcl_app_deep3.
    DATA temp428 TYPE ltcl_app_deep3=>ty_t_top.
    DATA temp429 LIKE LINE OF temp428.
    DATA temp111 TYPE ltcl_app_deep3=>ty_t_mid.
    DATA temp112 LIKE LINE OF temp111.
    DATA temp21 TYPE ltcl_app_deep3=>ty_t_leaf.
    DATA temp22 LIKE LINE OF temp21.
    DATA temp23 TYPE ltcl_app_deep3=>ty_t_leaf.
    DATA temp24 LIKE LINE OF temp23.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp430> LIKE LINE OF lo_app->mt_top.
    DATA temp431 LIKE sy-tabix.
    FIELD-SYMBOLS <temp113> LIKE LINE OF <temp430>-t_mid.
    DATA temp114 LIKE sy-tabix.
    FIELD-SYMBOLS <temp25> LIKE LINE OF <temp113>-t_leaf.
    DATA temp26 LIKE sy-tabix.
    FIELD-SYMBOLS <temp432> LIKE LINE OF lo_app->mt_top.
    DATA temp433 LIKE sy-tabix.
    FIELD-SYMBOLS <temp115> LIKE LINE OF <temp432>-t_mid.
    DATA temp116 LIKE sy-tabix.
    FIELD-SYMBOLS <temp27> LIKE LINE OF <temp115>-t_leaf.
    DATA temp28 LIKE sy-tabix.
    FIELD-SYMBOLS <temp434> LIKE LINE OF lo_app->mt_top.
    DATA temp435 LIKE sy-tabix.
    FIELD-SYMBOLS <temp117> LIKE LINE OF <temp434>-t_mid.
    DATA temp118 LIKE sy-tabix.
    FIELD-SYMBOLS <temp29> LIKE LINE OF <temp117>-t_leaf.
    DATA temp30 LIKE sy-tabix.
    FIELD-SYMBOLS <temp436> LIKE LINE OF lo_app->mt_top.
    DATA temp437 LIKE sy-tabix.
    FIELD-SYMBOLS <temp119> LIKE LINE OF <temp436>-t_mid.
    DATA temp120 LIKE sy-tabix.
    FIELD-SYMBOLS <temp31> LIKE LINE OF <temp119>-t_leaf.
    DATA temp32 LIKE sy-tabix.
    FIELD-SYMBOLS <temp438> LIKE LINE OF lo_app->mt_top.
    DATA temp439 LIKE sy-tabix.
    FIELD-SYMBOLS <temp121> LIKE LINE OF <temp438>-t_mid.
    DATA temp122 LIKE sy-tabix.
    DATA ls_skip TYPE /z2ui5/if_client=>ty_s_model_skip.
    FIELD-SYMBOLS <temp123> LIKE LINE OF lo_model->mt_skipped.
    DATA temp124 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_deep3.
    CLEAR temp428.
    temp429-id = `T1`.
    CLEAR temp111.
    temp112-name = `M1`.
    CLEAR temp21.
    temp22-qty = 1.
    temp22-txt = `L1`.
    INSERT temp22 INTO TABLE temp21.
    temp112-t_leaf = temp21.
    INSERT temp112 INTO TABLE temp111.
    temp112-name = `M2`.
    CLEAR temp23.
    temp24-qty = 2.
    temp24-txt = `L2`.
    INSERT temp24 INTO TABLE temp23.
    temp24-qty = 3.
    temp24-txt = `L3`.
    INSERT temp24 INTO TABLE temp23.
    temp112-t_leaf = temp23.
    INSERT temp112 INTO TABLE temp111.
    temp429-t_mid = temp111.
    INSERT temp429 INTO TABLE temp428.
    lo_app->mt_top = temp428.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " row 1 / mid row 2 / leaf row 2: one cell lands, one is refused
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"T_MID":{"__delta":{"1":{"T_LEAF":{"__delta":{"1":{"TXT":"edited","QTY":"lots"}}}}}}}}}` )
        iv_name      = `MT_TOP` ).

    temp431 = sy-tabix.
    READ TABLE lo_app->mt_top INDEX 1 ASSIGNING <temp430>.
    sy-tabix = temp431.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp114 = sy-tabix.
    READ TABLE <temp430>-t_mid INDEX 2 ASSIGNING <temp113>.
    sy-tabix = temp114.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp26 = sy-tabix.
    READ TABLE <temp113>-t_leaf INDEX 2 ASSIGNING <temp25>.
    sy-tabix = temp26.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = <temp25>-txt ).
    temp433 = sy-tabix.
    READ TABLE lo_app->mt_top INDEX 1 ASSIGNING <temp432>.
    sy-tabix = temp433.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp116 = sy-tabix.
    READ TABLE <temp432>-t_mid INDEX 2 ASSIGNING <temp115>.
    sy-tabix = temp116.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp28 = sy-tabix.
    READ TABLE <temp115>-t_leaf INDEX 2 ASSIGNING <temp27>.
    sy-tabix = temp28.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = <temp27>-qty ).
    " nothing else moved
    temp435 = sy-tabix.
    READ TABLE lo_app->mt_top INDEX 1 ASSIGNING <temp434>.
    sy-tabix = temp435.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp118 = sy-tabix.
    READ TABLE <temp434>-t_mid INDEX 2 ASSIGNING <temp117>.
    sy-tabix = temp118.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp30 = sy-tabix.
    READ TABLE <temp117>-t_leaf INDEX 1 ASSIGNING <temp29>.
    sy-tabix = temp30.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `L2`
                                        act = <temp29>-txt ).
    temp437 = sy-tabix.
    READ TABLE lo_app->mt_top INDEX 1 ASSIGNING <temp436>.
    sy-tabix = temp437.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp120 = sy-tabix.
    READ TABLE <temp436>-t_mid INDEX 1 ASSIGNING <temp119>.
    sy-tabix = temp120.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp32 = sy-tabix.
    READ TABLE <temp119>-t_leaf INDEX 1 ASSIGNING <temp31>.
    sy-tabix = temp32.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `L1`
                                        act = <temp31>-txt ).
    temp439 = sy-tabix.
    READ TABLE lo_app->mt_top INDEX 1 ASSIGNING <temp438>.
    sy-tabix = temp439.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp122 = sy-tabix.
    READ TABLE <temp438>-t_mid INDEX 2 ASSIGNING <temp121>.
    sy-tabix = temp122.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <temp121>-t_leaf ) ).

    " the trace names the innermost table by its full path, its row, and
    " the row of the table it sits in (the immediate parent, not the top)
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp124 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp123>.
    sy-tabix = temp124.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    ls_skip = <temp123>.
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
    DATA temp440 LIKE REF TO lo_app->mt_tab.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp441 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp442> LIKE LINE OF lo_app->mt_tab.
    DATA temp443 LIKE sy-tabix.
    FIELD-SYMBOLS <temp444> LIKE LINE OF lo_app->mt_tab.
    DATA temp445 LIKE sy-tabix.
    FIELD-SYMBOLS <temp125> LIKE LINE OF <temp444>-t_pos.
    DATA temp126 LIKE sy-tabix.
    DATA temp446 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp447> LIKE LINE OF lo_app->mt_tab.
    DATA temp448 LIKE sy-tabix.
    FIELD-SYMBOLS <temp449> LIKE LINE OF lo_app->mt_tab.
    DATA temp450 LIKE sy-tabix.
    FIELD-SYMBOLS <temp451> LIKE LINE OF lo_app->mt_tab.
    DATA temp452 LIKE sy-tabix.
    FIELD-SYMBOLS <temp453> LIKE LINE OF lo_app->mt_tab.
    DATA temp454 LIKE sy-tabix.
    DATA temp455 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    lo_app = typed_app( ).
    lo_model = typed_model( lo_app ).
    GET REFERENCE OF lo_app->mt_tab INTO temp440.
lr_attri = lo_model->main_attri_search( temp440 ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_TAB`.

    " the client removed the first row: the array is the table now
    CREATE OBJECT temp441 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp441->main_json_to_attri( delta( `{"MT_TAB":[{"NAME":"Monitor","PRICE":"299.00","T_POS":[{"QTY":2}]}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 1
                                                                         act = lines( lo_app->mt_tab ) ).
    temp443 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp442>.
    sy-tabix = temp443.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Monitor`
                                        act = <temp442>-name ).
    temp445 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp444>.
    sy-tabix = temp445.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp126 = sy-tabix.
    READ TABLE <temp444>-t_pos INDEX 1 ASSIGNING <temp125>.
    sy-tabix = temp126.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = <temp125>-qty ).

    " the client added two rows, one with a nested table of its own
    CREATE OBJECT temp446 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp446->main_json_to_attri( delta( `{"MT_TAB":[{"NAME":"Monitor"},{"NAME":"Mouse","T_POS":[{"QTY":4},{"QTY":5}]},{"NAME":"Pad"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 3
                                                                         act = lines( lo_app->mt_tab ) ).
    temp448 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp447>.
    sy-tabix = temp448.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <temp447>-t_pos ) ).
    temp450 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 3 ASSIGNING <temp449>.
    sy-tabix = temp450.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `Pad`
                                        act = <temp449>-name ).
    " a whole value is the whole row: what the array leaves out is initial
    temp452 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp451>.
    sy-tabix = temp452.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp451>-price ).
    temp454 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp453>.
    sy-tabix = temp454.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp453>-t_pos ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " and the empty array empties it
    CREATE OBJECT temp455 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp455->main_json_to_attri( delta( `{"MT_TAB":[]}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD calendar_limits.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lo_in TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp456> LIKE LINE OF lo_app->mt_tab.
    DATA temp457 LIKE sy-tabix.
    DATA temp458 TYPE string.
    FIELD-SYMBOLS <temp127> LIKE LINE OF lo_app->mt_tab.
    DATA temp128 LIKE sy-tabix.
    DATA temp459 TYPE string.
    FIELD-SYMBOLS <temp129> LIKE LINE OF lo_app->mt_tab.
    DATA temp130 LIKE sy-tabix.
    lo_app = typed_app( ).
    lo_model = typed_model( lo_app ).
    lo_in = model_in( lo_model ).
    lo_in->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"2000-02-29","TM":"23:59:59"},"1":{"DT":"00000000","TM":"000000"}}}` )
        iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    temp457 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp456>.
    sy-tabix = temp457.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp456>-dt ).

    lo_in->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"1900-02-29","TM":"24:00:00"},"1":{"DT":"20230431","TM":"126000"}}}` )
        iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = lines( lo_model->mt_skipped ) ).
    temp128 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp127>.
    sy-tabix = temp128.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp458 = <temp127>-dt.
    cl_abap_unit_assert=>assert_equals( exp = `20000229`
                                        act = temp458 ).
    temp130 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp129>.
    sy-tabix = temp130.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp459 = <temp129>-tm.
    cl_abap_unit_assert=>assert_equals( exp = `235959`
                                        act = temp459 ).

    CLEAR lo_model->mt_skipped.
    lo_in->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"20231301","TM":"235960"},"1":{"DT":"20240100"}}}` )
        iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lo_model->mt_skipped ) ).

  ENDMETHOD.

  METHOD date_time_held_kept.

    " 24:00:00 (the end of a day) and a date without a day come from the
    " database as they are. An Input bound to the field next to them sends
    " the structure whole, and its edit has to arrive
    DATA lv_date TYPE d.
    DATA lv_time TYPE t VALUE '240000'.
    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp460 LIKE REF TO lo_app->ms_form.
    lv_date = |20240100|.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    CLEAR lo_app->ms_form.
    lo_app->ms_form-name = `old`.
    lo_app->ms_form-dt = lv_date.
    lo_app->ms_form-tm = lv_time.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->ms_form INTO temp460.
edge_bind( io_model = lo_model
               ir_val   = temp460
               iv_name  = `/MS_FORM` ).
    model_in( lo_model )->main_json_to_attri(
        delta( `{"MS_FORM":{"NAME":"new","DT":"2024-01-00","TM":"24:00:00"}}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = `new`
                                        act = lo_app->ms_form-name ).
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = lo_app->ms_form-dt ).
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = lo_app->ms_form-tm ).

    " another one that does not exist is an edit, and refused
    model_in( lo_model )->main_json_to_attri(
        delta( `{"MS_FORM":{"NAME":"x","DT":"2024-01-00","TM":"25:00:00"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `new`
                                        act = lo_app->ms_form-name ).

  ENDMETHOD.

  METHOD date_time_text_refused.

    DATA lv_date TYPE d VALUE '20240115'.
    DATA lv_time TYPE t VALUE '123045'.

    DATA lo_app TYPE REF TO ltcl_app_typed.
    FIELD-SYMBOLS <temp461> LIKE LINE OF lo_app->mt_tab.
    DATA temp462 LIKE sy-tabix.
    FIELD-SYMBOLS <temp463> LIKE LINE OF lo_app->mt_tab.
    DATA temp464 LIKE sy-tabix.
    FIELD-SYMBOLS <temp465> LIKE LINE OF lo_app->mt_tab.
    DATA temp466 LIKE sy-tabix.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp467> LIKE LINE OF lo_app->mt_tab.
    DATA temp468 LIKE sy-tabix.
    FIELD-SYMBOLS <temp469> LIKE LINE OF lo_app->mt_tab.
    DATA temp470 LIKE sy-tabix.
    FIELD-SYMBOLS <temp471> LIKE LINE OF lo_app->mt_tab.
    DATA temp472 LIKE sy-tabix.
    FIELD-SYMBOLS <temp473> LIKE LINE OF lo_app->mt_tab.
    DATA temp474 LIKE sy-tabix.
    DATA temp52 TYPE xsdboolean.
    DATA temp7 LIKE sy-subrc.
    DATA temp8 LIKE sy-subrc.
    DATA temp9 LIKE sy-tabix.
    DATA temp53 TYPE xsdboolean.
    DATA temp10 LIKE sy-subrc.
    DATA temp11 LIKE sy-subrc.
    DATA temp12 LIKE sy-tabix.
    FIELD-SYMBOLS <temp475> LIKE LINE OF lo_app->mt_tab.
    DATA temp476 LIKE sy-tabix.
    FIELD-SYMBOLS <temp477> LIKE LINE OF lo_app->mt_tab.
    DATA temp478 LIKE sy-tabix.
    FIELD-SYMBOLS <temp479> LIKE LINE OF lo_app->mt_tab.
    DATA temp480 LIKE sy-tabix.
    FIELD-SYMBOLS <temp481> LIKE LINE OF lo_app->mt_tab.
    DATA temp482 LIKE sy-tabix.
    FIELD-SYMBOLS <temp483> LIKE LINE OF lo_app->mt_tab.
    DATA temp484 LIKE sy-tabix.
    DATA temp485 TYPE string.
    FIELD-SYMBOLS <temp131> LIKE LINE OF lo_app->mt_tab.
    DATA temp132 LIKE sy-tabix.
    DATA temp486 TYPE string.
    FIELD-SYMBOLS <temp133> LIKE LINE OF lo_app->mt_tab.
    DATA temp134 LIKE sy-tabix.
    DATA temp487 TYPE string.
    FIELD-SYMBOLS <temp135> LIKE LINE OF lo_app->mt_tab.
    DATA temp136 LIKE sy-tabix.
    DATA temp488 LIKE REF TO mo_app->mv_date.
    DATA temp489 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp490> LIKE LINE OF mo_model->mt_skipped.
    DATA temp491 LIKE sy-tabix.
    lo_app = typed_app( ).
    temp462 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp461>.
    sy-tabix = temp462.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp461>-dt = lv_date.
    temp464 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp463>.
    sy-tabix = temp464.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp463>-tm = lv_time.
    temp466 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp465>.
    sy-tabix = temp466.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp465>-dt = lv_date.
    lo_model = typed_model( lo_app ).

    " what a DatePicker / TimePicker without valueFormat writes: its display
    " format. Assigned as text, `15.01.2024` would become the date `15.01.20`
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"15.01.2024","TM":"12.30"},"1":{"DT":"Jan 15, 2024","NAME":"kept"}}}` )
        iv_name      = `MT_TAB` ).

    temp468 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp467>.
    sy-tabix = temp468.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp467>-dt ).
    temp470 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp469>.
    sy-tabix = temp470.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = <temp469>-tm ).
    temp472 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp471>.
    sy-tabix = temp472.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp471>-dt ).
    " the good cell of the same row still lands
    temp474 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp473>.
    sy-tabix = temp474.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `kept`
                                        act = <temp473>-name ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lo_model->mt_skipped ) ).
    temp8 = sy-subrc.
    temp9 = sy-tabix.
    READ TABLE lo_model->mt_skipped WITH KEY row = 1 field = `DT` value = `15.01.2024` TRANSPORTING NO FIELDS.
    temp7 = sy-subrc.
    sy-subrc = temp8.
    sy-tabix = temp9.
    temp52 = boolc( temp7 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp52 ). "#EC CI_SORTSEQ
    temp11 = sy-subrc.
    temp12 = sy-tabix.
    READ TABLE lo_model->mt_skipped WITH KEY row = 1 field = `TM` value = `12.30` TRANSPORTING NO FIELDS.
    temp10 = sy-subrc.
    sy-subrc = temp11.
    sy-tabix = temp12.
    temp53 = boolc( temp10 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp53 ). "#EC CI_SORTSEQ

    " A valid prefix does not excuse a stray suffix. A separator alone
    " does not clear a field either. Preserve the old values in both cases.
    CLEAR lo_model->mt_skipped.
    temp476 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp475>.
    sy-tabix = temp476.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp475>-tm = lv_time.
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"2024-02-29xyz","TM":"12:30:46junk"},"1":{"DT":"---","TM":":"}}}` )
        iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = lines( lo_model->mt_skipped ) ).
    temp478 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp477>.
    sy-tabix = temp478.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp477>-dt ).
    temp480 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp479>.
    sy-tabix = temp480.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = <temp479>-tm ).
    temp482 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp481>.
    sy-tabix = temp482.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = <temp481>-dt ).
    temp484 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp483>.
    sy-tabix = temp484.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = <temp483>-tm ).

    " Keep the T boundary accepted by ajson for a timestamp in a date.
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"2024-03-01T12:30:45Z"}}}` )
        iv_name      = `MT_TAB` ).
    temp132 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp131>.
    sy-tabix = temp132.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp485 = <temp131>-dt.
    cl_abap_unit_assert=>assert_equals( exp = `20240301`
                                        act = temp485 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the two spellings that ARE read keep working: ISO and plain digits
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"2024-02-29","TM":"235959"}}}` )
        iv_name      = `MT_TAB` ).
    temp134 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp133>.
    sy-tabix = temp134.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp486 = <temp133>-dt.
    cl_abap_unit_assert=>assert_equals( exp = `20240229`
                                        act = temp486 ).
    temp136 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp135>.
    sy-tabix = temp136.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp487 = <temp135>-tm.
    cl_abap_unit_assert=>assert_equals( exp = `235959`
                                        act = temp487 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the same rule for a bound scalar - the whole-value path shares it
    mo_app->mv_date = lv_date.
    GET REFERENCE OF mo_app->mv_date INTO temp488.
bind( temp488 ).
    CREATE OBJECT temp489 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp489->main_json_to_attri( delta( `{"MV_DATE":"15.01.2024"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = lv_date
                                                                         act = mo_app->mv_date ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).
    temp491 = sy-tabix.
    READ TABLE mo_model->mt_skipped INDEX 1 ASSIGNING <temp490>.
    sy-tabix = temp491.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MV_DATE`
                                        act = <temp490>-name ).

  ENDMETHOD.

  METHOD delta_on_structure.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_app TYPE REF TO ltcl_app_deep3.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp492> LIKE LINE OF lo_model->mt_skipped.
    DATA temp493 LIKE sy-tabix.
    FIELD-SYMBOLS <temp494> LIKE LINE OF lo_model->mt_skipped.
    DATA temp495 LIKE sy-tabix.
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
    temp493 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp492>.
    sy-tabix = temp493.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MS_HEAD`
                                        act = <temp492>-name ).
    temp495 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp494>.
    sy-tabix = temp495.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = <temp494>-value ).

  ENDMETHOD.

  METHOD special_chars_round_trip.

    " non-ASCII built at run time - the source stays 7-bit: a-umlaut, the
    " euro sign and an emoji outside the BMP (a surrogate pair in JSON)
    DATA lv_unicode TYPE string.
    DATA lv_text TYPE string.
    DATA lo_app TYPE REF TO ltcl_app_typed.
    FIELD-SYMBOLS <temp496> LIKE LINE OF lo_app->mt_tab.
    DATA temp497 LIKE sy-tabix.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp498 LIKE REF TO lo_app->mt_tab.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_out TYPE string.
    DATA temp137 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp499 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp138 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp500> LIKE LINE OF lo_app->mt_tab.
    DATA temp501 LIKE sy-tabix.
    DATA temp502 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA lv_exp TYPE string.
    FIELD-SYMBOLS <temp503> LIKE LINE OF lo_app->mt_tab.
    DATA temp504 LIKE sy-tabix.
    lv_unicode = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( `C3A4E282ACF09F9880` ).
    lv_text = |"double" 'single' \\\\ back\\slash / slash \{ brace \} </script>| &&
                 /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab &&
                 |{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }{ lv_unicode } trailing backslash \\|.

    lo_app = typed_app( ).
    temp497 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp496>.
    sy-tabix = temp497.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp496>-name = lv_text.
    lo_model = typed_model( lo_app ).
    GET REFERENCE OF lo_app->mt_tab INTO temp498.
lr_attri = lo_model->main_attri_search( temp498 ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_TAB`.
    CREATE OBJECT temp137 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_out = temp137->main_json_stringify( ).

    " whole: out and in again, unchanged
    CLEAR lo_app->mt_tab.
    temp499 ?= /z2ui5/cl_ui5_ajs=>parse( lv_out ).
    CREATE OBJECT temp138 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp138->main_json_to_attri( temp499 ).
    temp501 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 1 ASSIGNING <temp500>.
    sy-tabix = temp501.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_text
                                        act = <temp500>-name ).

    " a row delta carries the same characters in the JSON escapes a browser
    " writes - \" \\ \/ \t \r\n, and \u00e4 for the a-umlaut
    CREATE OBJECT temp502 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp502->main_json_to_attri( delta( `{"MT_TAB":{"__delta":{"1":{"NAME":"q\"b\\s\/t\tn\r\nu\u00e4"}}}}` ) ).
    lv_exp = |q"b\\s/t{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }| &&
                |n{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }| &&
                |u{ /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( `C3A4` ) }|.
    temp504 = sy-tabix.
    READ TABLE lo_app->mt_tab INDEX 2 ASSIGNING <temp503>.
    sy-tabix = temp504.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = <temp503>-name ).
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
    DATA temp505 TYPE ltcl_app_edge=>ty_t_line.
    DATA temp506 LIKE LINE OF temp505.
    DATA temp507 TYPE ltcl_app_edge=>ty_t_form.
    DATA temp508 LIKE LINE OF temp507.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp509 LIKE REF TO lo_app->ms_form.
    DATA temp510 LIKE REF TO lo_app->mt_line.
    DATA temp511 LIKE REF TO lo_app->mt_form.
    DATA temp512 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp513 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp514 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp515 TYPE string.
    DATA temp516 TYPE string.
    DATA temp517 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp518 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp519 TYPE string.
    DATA temp520 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp521> LIKE LINE OF lo_app->mt_line.
    DATA temp522 LIKE sy-tabix.
    DATA temp523 TYPE string.
    FIELD-SYMBOLS <temp139> LIKE LINE OF lo_app->mt_line.
    DATA temp140 LIKE sy-tabix.
    FIELD-SYMBOLS <temp524> LIKE LINE OF lo_app->mt_line.
    DATA temp525 LIKE sy-tabix.
    DATA temp526 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp527> LIKE LINE OF lo_app->mt_form.
    DATA temp528 LIKE sy-tabix.
    DATA temp529 TYPE string.
    FIELD-SYMBOLS <temp141> LIKE LINE OF lo_app->mt_form.
    DATA temp142 LIKE sy-tabix.
    FIELD-SYMBOLS <temp530> LIKE LINE OF lo_app->mt_form.
    DATA temp531 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    CLEAR lo_app->ms_form.
    lo_app->ms_form-name = `a`.
    lo_app->ms_form-dt = '20240115'.
    lo_app->ms_form-tm = '123000'.
    CLEAR temp505.
    temp506-id = 1.
    CLEAR temp506-s_form.
    temp506-s_form-name = `l1`.
    temp506-s_form-dt = '20240115'.
    temp506-s_form-tm = '123000'.
    INSERT temp506 INTO TABLE temp505.
    lo_app->mt_line = temp505.
    CLEAR temp507.
    temp508-name = `r1`.
    temp508-dt = '20240115'.
    INSERT temp508 INTO TABLE temp507.
    lo_app->mt_form = temp507.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->ms_form INTO temp509.
edge_bind( io_model = lo_model
               ir_val   = temp509
               iv_name  = `/MS_FORM` ).
    GET REFERENCE OF lo_app->mt_line INTO temp510.
edge_bind( io_model = lo_model
               ir_val   = temp510
               iv_name  = `/MT_LINE` ).
    GET REFERENCE OF lo_app->mt_form INTO temp511.
edge_bind( io_model = lo_model
               ir_val   = temp511
               iv_name  = `/MT_FORM` ).

    " an emptied date and time are initial: ajson ships an initial one as
    " "", and assigned as it comes that would be a date of blanks on a system
    CREATE OBJECT temp512 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp512->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"b","DT":"","TM":""}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `b`
                                                                         act = lo_app->ms_form-name ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-dt ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the blanks such a date goes out as come back initial - refusing them
    " would refuse the structure, and every later edit of it with them
    CREATE OBJECT temp513 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp513->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"c","DT":"    -  -  ","TM":"  :  :  "}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `c`
                                                                         act = lo_app->ms_form-name ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-dt ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " plain digits (valueFormat yyyyMMdd / HHmmss) read like the ISO form,
    " as a cell reads them
    CREATE OBJECT temp514 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp514->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"d","DT":"20240301","TM":"123000"}}` ) ).
    temp515 = lo_app->ms_form-dt.
    cl_abap_unit_assert=>assert_equals( exp                                  = `20240301`
                                                                         act = temp515 ).
    temp516 = lo_app->ms_form-tm.
    cl_abap_unit_assert=>assert_equals( exp = `123000`
                                        act = temp516 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " AJSON accepts the spelling alone. The calendar check must also
    " protect a whole structure, including the sibling field.
    CREATE OBJECT temp517 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp517->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"bad","DT":"2023-02-29"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `d`
                                        act = lo_app->ms_form-name ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    CLEAR lo_model->mt_skipped.

    " a date that is none still refuses the value - traced, the old one kept
    CREATE OBJECT temp518 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp518->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"e","DT":"Jan 15, 2024"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `d`
                                                                         act = lo_app->ms_form-name ).
    temp519 = lo_app->ms_form-dt.
    cl_abap_unit_assert=>assert_equals( exp = `20240301`
                                        act = temp519 ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    CLEAR lo_model->mt_skipped.

    " the same for a structure cell of a row ...
    CREATE OBJECT temp520 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp520->main_json_to_attri(
        delta( `{"MT_LINE":{"__delta":{"0":{"S_FORM":{"NAME":"l2","DT":"20240302","TM":""}}}}}` ) ).
    temp522 = sy-tabix.
    READ TABLE lo_app->mt_line INDEX 1 ASSIGNING <temp521>.
    sy-tabix = temp522.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp                                  = `l2`
                                                                         act = <temp521>-s_form-name ).
    temp140 = sy-tabix.
    READ TABLE lo_app->mt_line INDEX 1 ASSIGNING <temp139>.
    sy-tabix = temp140.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp523 = <temp139>-s_form-dt.
    cl_abap_unit_assert=>assert_equals( exp = `20240302`
                                        act = temp523 ).
    temp525 = sy-tabix.
    READ TABLE lo_app->mt_line INDEX 1 ASSIGNING <temp524>.
    sy-tabix = temp525.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp524>-s_form-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " ... and for a whole table
    CREATE OBJECT temp526 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp526->main_json_to_attri(
        delta( `{"MT_FORM":[{"NAME":"r1","DT":""},{"NAME":"r2","DT":"20240102","TM":"  :  :  "}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 2
                                                                         act = lines( lo_app->mt_form ) ).
    temp528 = sy-tabix.
    READ TABLE lo_app->mt_form INDEX 1 ASSIGNING <temp527>.
    sy-tabix = temp528.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp527>-dt ).
    temp142 = sy-tabix.
    READ TABLE lo_app->mt_form INDEX 2 ASSIGNING <temp141>.
    sy-tabix = temp142.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp529 = <temp141>-dt.
    cl_abap_unit_assert=>assert_equals( exp = `20240102`
                                        act = temp529 ).
    temp531 = sy-tabix.
    READ TABLE lo_app->mt_form INDEX 2 ASSIGNING <temp530>.
    sy-tabix = temp531.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp530>-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD whole_value_refs_kept.

    FIELD-SYMBOLS <inner> TYPE any.
    DATA lr_inner TYPE REF TO string.
    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp532 LIKE REF TO lo_app->ms_withref.
    DATA temp533 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp534 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp54 TYPE xsdboolean.

    CREATE DATA lr_inner.
    lr_inner->* = `inner`.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    lo_app->ms_withref-name = `x`.
    lo_app->ms_withref-r = lr_inner.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->ms_withref INTO temp532.
edge_bind( io_model = lo_model
               ir_val   = temp532
               iv_name  = `/MS_WITHREF` ).

    " what the client sends back when NAME is edited: the whole structure,
    " the data reference as ajson wrote it - its target's value, under a
    " lower-case name - and the object reference as null
    CREATE OBJECT temp533 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp533->main_json_to_attri( delta( `{"MS_WITHREF":{"NAME":"edited","r":"typed","O":null}}` ) ).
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
    CREATE OBJECT temp534 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp534->main_json_to_attri( delta( `{"MS_WITHREF":{"NAME":"again","O":null}}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = `again`
                                        act = lo_app->ms_withref-name ).
    temp54 = boolc( lo_app->ms_withref-o = lo_app ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp54 ).
    cl_abap_unit_assert=>assert_bound( lo_app->ms_withref-r ).

  ENDMETHOD.

  METHOD delta_ref_rows.

    DATA lr_row  TYPE REF TO ltcl_app_edge=>ty_s_row.
    DATA lr_none TYPE REF TO ltcl_app_edge=>ty_s_row.
    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp535 LIKE REF TO lo_app->mt_refs.
    DATA temp536 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp537 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp55 TYPE xsdboolean.
    DATA temp13 LIKE sy-subrc.
    DATA temp56 TYPE xsdboolean.
    DATA temp14 LIKE sy-subrc.

    CREATE DATA lr_row.
    lr_row->name = `r1`.
    lr_row->qty  = 1.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    INSERT lr_row INTO TABLE lo_app->mt_refs.
    INSERT lr_none INTO TABLE lo_app->mt_refs.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->mt_refs INTO temp535.
edge_bind( io_model = lo_model
               ir_val   = temp535
               iv_name  = `/MT_REFS` ).

    " ajson writes the row a reference points to - that is what the client
    " edits, and where the cells go
    CREATE OBJECT temp536 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp536->main_json_to_attri( delta( `{"MT_REFS":{"__delta":{"0":{"NAME":"edited","QTY":7}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `edited`
                                                                         act = lr_row->name ).
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = lr_row->qty ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a refused cell keeps its old value and is traced, and so is every
    " cell of a row whose reference points nowhere
    CREATE OBJECT temp537 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp537->main_json_to_attri( delta( `{"MT_REFS":{"__delta":{"0":{"QTY":"seven"},"1":{"NAME":"lost"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 7
                                                                         act = lr_row->qty ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_model->mt_skipped ) ).
    READ TABLE lo_model->mt_skipped WITH KEY row = 1 field = `QTY` TRANSPORTING NO FIELDS.
    temp13 = sy-subrc.
    temp55 = boolc( temp13 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp55 ). "#EC CI_SORTSEQ
    READ TABLE lo_model->mt_skipped WITH KEY row = 2 field = `NAME` TRANSPORTING NO FIELDS.
    temp14 = sy-subrc.
    temp56 = boolc( temp14 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp56 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD wide_numbers_quoted.

    DATA lv_path TYPE string.

    " every wide value set from its text, never copied from another
    " field: the transpiled runtime copies a packed through a double
    " (abap-check, section 4), a system does not
    DATA lo_app TYPE REF TO ltcl_app_edge.
    FIELD-SYMBOLS <row> TYPE ltcl_app_edge=>ty_s_wide.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp538 LIKE REF TO lo_app->ms_wide-name.
    DATA temp539 LIKE REF TO lo_app->ms_wide-changed_at.
    DATA temp540 LIKE REF TO lo_app->ms_flat.
    DATA temp541 LIKE REF TO lo_app->mt_wide.
    DATA temp542 LIKE REF TO lo_app->ms_deep.
    DATA temp543 LIKE REF TO lo_app->mv_big.
    DATA lo_out TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp143 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp544 TYPE string_table.
    DATA lt_quoted LIKE temp544.
    DATA temp546 TYPE string_table.
    DATA lt_number LIKE temp546.
    DATA temp548 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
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
    GET REFERENCE OF lo_app->ms_wide-name INTO temp538.
edge_bind( io_model = lo_model
               ir_val   = temp538
               iv_name  = `/MS_WIDE/NAME` ).
    GET REFERENCE OF lo_app->ms_wide-changed_at INTO temp539.
edge_bind( io_model = lo_model
               ir_val   = temp539
               iv_name  = `/MS_WIDE/CHANGED_AT` ).
    GET REFERENCE OF lo_app->ms_flat INTO temp540.
edge_bind( io_model = lo_model
               ir_val   = temp540
               iv_name  = `/MS_FLAT` ).
    GET REFERENCE OF lo_app->mt_wide INTO temp541.
edge_bind( io_model = lo_model
               ir_val   = temp541
               iv_name  = `/MT_WIDE` ).
    GET REFERENCE OF lo_app->ms_deep INTO temp542.
edge_bind( io_model = lo_model
               ir_val   = temp542
               iv_name  = `/MS_DEEP` ).
    GET REFERENCE OF lo_app->mv_big INTO temp543.
edge_bind( io_model = lo_model
               ir_val   = temp543
               iv_name  = `/MV_BIG` ).

    CREATE OBJECT temp143 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lo_out = delta( temp143->main_json_stringify( ) ).

    " a number a double rounds goes out as text - a component bound on its
    " own, a flat structure and the rows of a table (the fast road), a deep
    " value (the general road)
    CLEAR temp544.
    INSERT `/MS_WIDE/CHANGED_AT` INTO TABLE temp544.
    INSERT `/MS_FLAT/CHANGED_AT` INTO TABLE temp544.
    INSERT `/MT_WIDE/1/CHANGED_AT` INTO TABLE temp544.
    INSERT `/MS_DEEP/S_WIDE/CHANGED_AT` INTO TABLE temp544.
    INSERT `/MS_DEEP/T_WIDE/1/CHANGED_AT` INTO TABLE temp544.
    lt_quoted = temp544.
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
    CLEAR temp546.
    INSERT `/MS_FLAT/PRICE` INTO TABLE temp546.
    INSERT `/MS_FLAT/RATIO` INTO TABLE temp546.
    INSERT `/MT_WIDE/1/PRICE` INTO TABLE temp546.
    INSERT `/MS_DEEP/S_WIDE/PRICE` INTO TABLE temp546.
    INSERT `/MS_DEEP/S_WIDE/RATIO` INTO TABLE temp546.
    INSERT `/MV_BIG` INTO TABLE temp546.
    lt_number = temp546.
    LOOP AT lt_number INTO lv_path.
      cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-number
                                          act = lo_out->get_node_type( lv_path )
                                          msg = lv_path ).
    ENDLOOP.

    " the edit of a sibling sends the text back as it came: nothing moves
    CREATE OBJECT temp548 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp548->main_json_to_attri( delta( `{"MS_WIDE":{"NAME":"b","CHANGED_AT":"20240115123045.1234567"},` &&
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
    DATA temp549 LIKE REF TO lo_app->mv_ro.
    DATA temp550 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    DATA temp57 TYPE xsdboolean.
    DATA temp15 LIKE sy-subrc.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->mv_ro INTO temp549.
edge_bind( io_model = lo_model
               ir_val   = temp549
               iv_name  = `/MV_RO` ).

    cl_abap_unit_assert=>assert_equals( exp = abap_false act = lo_model->check_attri_read_only( `MV_BIG` ) ).
    " the transpiled runtime's RTTI leaves is_read_only empty (and does not
    " protect the attribute either) - the rest is what a system checks
    IF lo_model->check_attri_read_only( `MV_RO` ) = abap_false.
      RETURN.
    ENDIF.

    CREATE OBJECT temp550 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp550->main_json_to_attri( delta( `{"MV_RO":"typed"}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_app->mv_ro ).
    READ TABLE lo_model->mt_skipped WITH KEY name = `MV_RO` TRANSPORTING NO FIELDS.
    temp15 = sy-subrc.
    temp57 = boolc( temp15 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp57 ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD wide_numbers_hash_omit.

    DATA ls_wide TYPE ltcl_app_edge=>ty_s_wide.

    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp551 LIKE REF TO lo_app->mt_hash.
    DATA temp552 LIKE REF TO lo_app->ms_omit.
    DATA temp553 LIKE REF TO lo_app->ms_omit.
DATA lr_omit TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lo_out TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA temp144 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp554 TYPE string_table.
    DATA lt_quoted LIKE temp554.
    DATA lv_path LIKE LINE OF lt_quoted.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    wide_fill( CHANGING cs_wide = ls_wide ).
    INSERT ls_wide INTO TABLE lo_app->mt_hash.
    ls_wide-name = `b`.
    INSERT ls_wide INTO TABLE lo_app->mt_hash.
    wide_fill( CHANGING cs_wide = lo_app->ms_omit ).
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->mt_hash INTO temp551.
edge_bind( io_model = lo_model
               ir_val   = temp551
               iv_name  = `/MT_HASH` ).
    GET REFERENCE OF lo_app->ms_omit INTO temp552.
edge_bind( io_model = lo_model
               ir_val   = temp552
               iv_name  = `/MS_OMIT` ).
    GET REFERENCE OF lo_app->ms_omit INTO temp553.
lr_omit = lo_model->main_attri_search( temp553 ).
    CREATE OBJECT lr_omit->custom_filter TYPE ltcl_keep_all.

    CREATE OBJECT temp144 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lo_out = delta( temp144->main_json_stringify( ) ).

    CLEAR temp554.
    INSERT `/MT_HASH/1/CHANGED_AT` INTO TABLE temp554.
    INSERT `/MT_HASH/2/CHANGED_AT` INTO TABLE temp554.
    INSERT `/MS_OMIT/CHANGED_AT` INTO TABLE temp554.
    lt_quoted = temp554.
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
    DATA temp556 TYPE ltcl_app_conv=>ty_t_row.
    DATA temp557 LIKE LINE OF temp556.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp558 TYPE string_table.
    DATA lt_refused LIKE temp558.
    DATA lv_value LIKE LINE OF lt_refused.
      DATA temp560 TYPE string.
      FIELD-SYMBOLS <temp145> LIKE LINE OF lo_app->mt_row.
      DATA temp146 LIKE sy-tabix.
      FIELD-SYMBOLS <temp561> LIKE LINE OF lo_model->mt_skipped.
      DATA temp562 LIKE sy-tabix.
    DATA temp563 TYPE string.
    FIELD-SYMBOLS <temp147> LIKE LINE OF lo_app->mt_row.
    DATA temp148 LIKE sy-tabix.
    DATA temp564 TYPE string.
    FIELD-SYMBOLS <temp149> LIKE LINE OF lo_app->mt_row.
    DATA temp150 LIKE sy-tabix.
    FIELD-SYMBOLS <temp565> LIKE LINE OF lo_app->mt_row.
    DATA temp566 LIKE sy-tabix.
    DATA temp567 TYPE string.
    FIELD-SYMBOLS <temp151> LIKE LINE OF lo_app->mt_row.
    DATA temp152 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_conv.
    CLEAR temp556.
    temp557-numc = '00042'.
    INSERT temp557 INTO TABLE temp556.
    lo_app->mt_row = temp556.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " a letter, a sign, a digit more than the field has places: assigned,
    " the first would lose the letter, the second keep the sign on the
    " transpiled runtime, the third lose its first digit - so each is
    " refused, the old value kept
    CLEAR temp558.
    INSERT `12a3` INTO TABLE temp558.
    INSERT `-5` INTO TABLE temp558.
    INSERT `123456` INTO TABLE temp558.
    lt_refused = temp558.
    LOOP AT lt_refused INTO lv_value.
      CLEAR lo_model->mt_skipped.
      model_in( lo_model )->delta_apply_to_table(
          io_val_front = delta( |\{"__delta":\{"0":\{"NUMC":"{ lv_value }"\}\}\}| )
          iv_name      = `MT_ROW` ).
      temp146 = sy-tabix.
      READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp145>.
      sy-tabix = temp146.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp560 = <temp145>-numc.
      cl_abap_unit_assert=>assert_equals( exp = `00042`
                                          act = temp560
                                          msg = lv_value ).
      temp562 = sy-tabix.
      READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp561>.
      sy-tabix = temp562.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = lv_value
                                          act = <temp561>-value ).
    ENDLOOP.

    " leading zeros are no digits of the value, and the emptied field is 0
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NUMC":"0000007"}}}` )
                                                iv_name      = `MT_ROW` ).
    temp148 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp147>.
    sy-tabix = temp148.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp563 = <temp147>-numc.
    cl_abap_unit_assert=>assert_equals( exp = `00007`
                                        act = temp563 ).
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NUMC":""}}}` )
                                                iv_name      = `MT_ROW` ).
    temp150 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp149>.
    sy-tabix = temp150.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp564 = <temp149>-numc.
    cl_abap_unit_assert=>assert_equals( exp = `00000`
                                        act = temp564 ).
    " blanks as well, as in a structure
    temp566 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp565>.
    sy-tabix = temp566.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp565>-numc = '00042'.
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NUMC":"  "}}}` )
                                                iv_name      = `MT_ROW` ).
    temp152 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp151>.
    sy-tabix = temp152.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp567 = <temp151>-numc.
    cl_abap_unit_assert=>assert_equals( exp = `00000`
                                        act = temp567 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD char_overflow_refused.

    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA temp568 TYPE ltcl_app_edge=>ty_t_code.
    DATA temp569 LIKE LINE OF temp568.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp570 LIKE REF TO lo_app->mv_code.
    DATA temp571 LIKE REF TO lo_app->ms_code.
    DATA temp572 LIKE REF TO lo_app->mt_code.
    DATA temp573 TYPE string.
    FIELD-SYMBOLS <temp153> LIKE LINE OF lo_app->mt_code.
    DATA temp154 LIKE sy-tabix.
    FIELD-SYMBOLS <temp574> LIKE LINE OF lo_app->mt_code.
    DATA temp575 LIKE sy-tabix.
    FIELD-SYMBOLS <temp576> LIKE LINE OF lo_model->mt_skipped.
    DATA temp577 LIKE sy-tabix.
    FIELD-SYMBOLS <temp578> LIKE LINE OF lo_model->mt_skipped.
    DATA temp579 LIKE sy-tabix.
    DATA temp580 TYPE string.
    DATA temp581 TYPE string.
    DATA temp582 TYPE string.
    FIELD-SYMBOLS <temp155> LIKE LINE OF lo_app->mt_code.
    DATA temp156 LIKE sy-tabix.
    DATA temp583 TYPE string.
    DATA temp584 TYPE string.
    DATA temp585 TYPE string.
    FIELD-SYMBOLS <temp157> LIKE LINE OF lo_app->mt_code.
    DATA temp158 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    lo_app->mv_code = 'OLD'.
    CLEAR lo_app->ms_code.
    lo_app->ms_code-code = 'OLD'.
    lo_app->ms_code-name = `struct`.
    CLEAR temp568.
    temp569-code = 'OLD'.
    temp569-name = `row`.
    INSERT temp569 INTO TABLE temp568.
    lo_app->mt_code = temp568.
    lo_model = edge_model( lo_app ).
    GET REFERENCE OF lo_app->mv_code INTO temp570.
edge_bind( io_model = lo_model
               ir_val   = temp570
               iv_name  = `/MV_CODE` ).
    GET REFERENCE OF lo_app->ms_code INTO temp571.
edge_bind( io_model = lo_model
               ir_val   = temp571
               iv_name  = `/MS_CODE` ).
    GET REFERENCE OF lo_app->mt_code INTO temp572.
edge_bind( io_model = lo_model
               ir_val   = temp572
               iv_name  = `/MT_CODE` ).

    " a cell: the field would keep `ABC` of `ABCDE` without a word - the
    " old value stands, the trace quotes what arrived, and the cell next
    " to it is taken as ever
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"CODE":"ABCDE","NAME":"new"}}}` )
        iv_name      = `MT_CODE` ).
    temp154 = sy-tabix.
    READ TABLE lo_app->mt_code INDEX 1 ASSIGNING <temp153>.
    sy-tabix = temp154.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp573 = <temp153>-code.
    cl_abap_unit_assert=>assert_equals( exp = `OLD`
                                        act = temp573 ).
    temp575 = sy-tabix.
    READ TABLE lo_app->mt_code INDEX 1 ASSIGNING <temp574>.
    sy-tabix = temp575.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `new`
                                        act = <temp574>-name ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    temp577 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp576>.
    sy-tabix = temp577.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `CODE`
                                        act = <temp576>-field ).
    temp579 = sy-tabix.
    READ TABLE lo_model->mt_skipped INDEX 1 ASSIGNING <temp578>.
    sy-tabix = temp579.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `ABCDE`
                                        act = <temp578>-value ).

    " a scalar attribute
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->main_json_to_attri( delta( `{"MV_CODE":"ABCDE"}` ) ).
    temp580 = lo_app->mv_code.
    cl_abap_unit_assert=>assert_equals( exp = `OLD`
                                        act = temp580 ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).

    " a structure sent whole is refused whole, like any value of it that
    " does not convert
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->main_json_to_attri( delta( `{"MS_CODE":{"CODE":"ABCDE","NAME":"new"}}` ) ).
    temp581 = lo_app->ms_code-code.
    cl_abap_unit_assert=>assert_equals( exp = `OLD`
                                        act = temp581 ).
    cl_abap_unit_assert=>assert_equals( exp = `struct`
                                        act = lo_app->ms_code-name ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).

    " ...and so is a table sent whole, whose rows are built anew
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->main_json_to_attri( delta( `{"MT_CODE":[{"CODE":"XY","NAME":"a"},{"CODE":"ABCDE","NAME":"b"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_app->mt_code ) ).
    temp156 = sy-tabix.
    READ TABLE lo_app->mt_code INDEX 1 ASSIGNING <temp155>.
    sy-tabix = temp156.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp582 = <temp155>-code.
    cl_abap_unit_assert=>assert_equals( exp = `OLD`
                                        act = temp582 ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).

    " what fits is taken on every road - trailing blanks are no characters
    " of a fixed-length text
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->main_json_to_attri(
        delta( `{"MV_CODE":"XY   ","MS_CODE":{"CODE":"XYZ  ","NAME":"n"},"MT_CODE":[{"CODE":"Q","NAME":"a"}]}` ) ).
    temp583 = lo_app->mv_code.
    cl_abap_unit_assert=>assert_equals( exp = `XY`
                                        act = temp583 ).
    temp584 = lo_app->ms_code-code.
    cl_abap_unit_assert=>assert_equals( exp = `XYZ`
                                        act = temp584 ).
    temp158 = sy-tabix.
    READ TABLE lo_app->mt_code INDEX 1 ASSIGNING <temp157>.
    sy-tabix = temp158.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp585 = <temp157>-code.
    cl_abap_unit_assert=>assert_equals( exp = `Q`
                                        act = temp585 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD instant_whole_value.

    " what toISOString( ) writes into a member of a structure, which is sent
    " whole: ajson refuses the fraction for a short TIMESTAMP, and with it
    " went the edit of the field next to it
    DATA lo_app TYPE REF TO ltcl_app_conv.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp586 LIKE REF TO lo_app->ms_row.
    DATA temp587 LIKE REF TO lo_app->mt_row.
    DATA lv_ts TYPE timestamp VALUE '20240115123059'.
    DATA lv_tsl TYPE timestampl VALUE '20240115123059.5'.
    FIELD-SYMBOLS <temp588> LIKE LINE OF lo_app->mt_row.
    DATA temp589 LIKE sy-tabix.
    FIELD-SYMBOLS <temp590> LIKE LINE OF lo_app->mt_row.
    DATA temp591 LIKE sy-tabix.
    FIELD-SYMBOLS <temp592> LIKE LINE OF lo_app->mt_row.
    DATA temp593 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_conv.
    lo_app->ms_row-text = `old`.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.
    GET REFERENCE OF lo_app->ms_row INTO temp586.
edge_bind( io_model = lo_model
               ir_val   = temp586
               iv_name  = `/MS_ROW` ).
    GET REFERENCE OF lo_app->mt_row INTO temp587.
edge_bind( io_model = lo_model
               ir_val   = temp587
               iv_name  = `/MT_ROW` ).

    model_in( lo_model )->main_json_to_attri(
        delta( `{"MS_ROW":{"TS":"2024-01-15T12:30:59.600Z","TSL":"2024-01-15T12:30:59.5Z","TEXT":"new"},` &&
               `"MT_ROW":[{"TS":"2024-01-15T12:30:59.6Z","TEXT":"a"},{"TS":"2024-01-15T12:30:59Z","TEXT":"b"},{"TS":"0000-00-00T00:00:00Z","TEXT":"c"}]}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = `new`
                                        act = lo_app->ms_row-text ).
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = lo_app->ms_row-ts ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tsl
                                        act = lo_app->ms_row-tsl ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lo_app->mt_row ) ).
    temp589 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp588>.
    sy-tabix = temp589.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = <temp588>-ts ).
    temp591 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 2 ASSIGNING <temp590>.
    sy-tabix = temp591.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = <temp590>-ts ).
    temp593 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 3 ASSIGNING <temp592>.
    sy-tabix = temp593.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp592>-ts ).

  ENDMETHOD.

  METHOD instant_seven_digits.

    " the seventh digit of a fraction: in a structure sent whole for the
    " edit of another field, in a table sent whole and in a cell. Only a
    " system shows the digit - the transpiled runtime holds the number as a
    " double, which has no room for it
    DATA lv_tsl TYPE timestampl VALUE '20240115123045.1234567'.
    DATA lo_app TYPE REF TO ltcl_app_conv.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp594 LIKE REF TO lo_app->ms_row.
    DATA temp595 LIKE REF TO lo_app->mt_row.
    FIELD-SYMBOLS <temp596> LIKE LINE OF lo_app->mt_row.
    DATA temp597 LIKE sy-tabix.
    FIELD-SYMBOLS <temp598> LIKE LINE OF lo_app->mt_row.
    DATA temp599 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_conv.
    lo_app->ms_row-tsl = lv_tsl.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.
    GET REFERENCE OF lo_app->ms_row INTO temp594.
edge_bind( io_model = lo_model
               ir_val   = temp594
               iv_name  = `/MS_ROW` ).
    GET REFERENCE OF lo_app->mt_row INTO temp595.
edge_bind( io_model = lo_model
               ir_val   = temp595
               iv_name  = `/MT_ROW` ).
    model_in( lo_model )->main_json_to_attri(
        delta( `{"MS_ROW":{"TSL":"2024-01-15T12:30:45.1234567Z","TEXT":"new"},` &&
               `"MT_ROW":[{"TSL":"2024-01-15T12:30:45.1234567Z"},{"TSL":"2024-01-15T12:30:45.5Z"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `new`
                                        act = lo_app->ms_row-text ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tsl
                                        act = lo_app->ms_row-tsl ).
    temp597 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp596>.
    sy-tabix = temp597.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_tsl
                                        act = <temp596>-tsl ).

    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"1":{"TSL":"2024-01-15T12:30:45.1234567Z"}}}` )
        iv_name      = `MT_ROW` ).
    temp599 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 2 ASSIGNING <temp598>.
    sy-tabix = temp599.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_tsl
                                        act = <temp598>-tsl ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD instant_refused.

    " a date or a time that does not exist: ajson converts it unchecked, on
    " a system into an initial timestamp. The old value stands, in a
    " structure and in a cell
    DATA lv_ts TYPE timestamp VALUE '20240115120000'.
    DATA lo_app TYPE REF TO ltcl_app_conv.
    DATA temp600 TYPE ltcl_app_conv=>ty_t_row.
    DATA temp601 LIKE LINE OF temp600.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp602 LIKE REF TO lo_app->ms_row.
    DATA temp603 TYPE string_table.
    DATA lt_refused LIKE temp603.
    DATA lv_value LIKE LINE OF lt_refused.
      FIELD-SYMBOLS <temp605> LIKE LINE OF lo_app->mt_row.
      DATA temp606 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_conv.
    CLEAR lo_app->ms_row.
    lo_app->ms_row-ts = lv_ts.
    lo_app->ms_row-text = `old`.
    CLEAR temp600.
    temp601-ts = lv_ts.
    INSERT temp601 INTO TABLE temp600.
    lo_app->mt_row = temp600.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.
    GET REFERENCE OF lo_app->ms_row INTO temp602.
edge_bind( io_model = lo_model
               ir_val   = temp602
               iv_name  = `/MS_ROW` ).

    CLEAR temp603.
    INSERT `2024-13-45T12:30:59Z` INTO TABLE temp603.
    INSERT `2023-02-29T12:30:59.5Z` INTO TABLE temp603.
    INSERT `2024-01-15T25:00:00Z` INTO TABLE temp603.
    lt_refused = temp603.
    LOOP AT lt_refused INTO lv_value.
      CLEAR lo_model->mt_skipped.
      model_in( lo_model )->main_json_to_attri( delta( |\{"MS_ROW":\{"TS":"{ lv_value }","TEXT":"new"\}\}| ) ).
      model_in( lo_model )->delta_apply_to_table( io_val_front = delta( |\{"__delta":\{"0":\{"TS":"{ lv_value }"\}\}\}| )
                                                  iv_name      = `MT_ROW` ).
      cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                          act = lo_app->ms_row-ts
                                          msg = lv_value ).
      cl_abap_unit_assert=>assert_equals( exp = `old`
                                          act = lo_app->ms_row-text
                                          msg = lv_value ).
      temp606 = sy-tabix.
      READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp605>.
      sy-tabix = temp606.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                          act = <temp605>-ts
                                          msg = lv_value ).
      cl_abap_unit_assert=>assert_equals( exp = 2
                                          act = lines( lo_model->mt_skipped )
                                          msg = lv_value ).
    ENDLOOP.

  ENDMETHOD.

  METHOD packed_exponent_number.

    " Below 1e-6 and from 1e21 on JSON.stringify( ) writes a number with an
    " exponent. In a cell and in a whole value it is that number - rounded
    " to the decimals the field has - and no refusal
    DATA lo_app TYPE REF TO ltcl_app_conv.
    DATA temp607 TYPE ltcl_app_conv=>ty_t_row.
    DATA temp608 LIKE LINE OF temp607.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp609 LIKE REF TO lo_app->ms_row.
    DATA lv_big TYPE p LENGTH 16 DECIMALS 0 VALUE '1000000000000000000000'.
    DATA lv_price TYPE p LENGTH 9 DECIMALS 2.
    FIELD-SYMBOLS <temp610> LIKE LINE OF lo_app->mt_row.
    DATA temp611 LIKE sy-tabix.
    FIELD-SYMBOLS <temp612> LIKE LINE OF lo_app->mt_row.
    DATA temp613 LIKE sy-tabix.
    FIELD-SYMBOLS <temp614> LIKE LINE OF lo_app->mt_row.
    DATA temp615 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_conv.
    CLEAR lo_app->ms_row.
    lo_app->ms_row-price = '1.50'.
    lo_app->ms_row-text = `old`.
    CLEAR temp607.
    temp608-price = '1.50'.
    INSERT temp608 INTO TABLE temp607.
    lo_app->mt_row = temp607.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.
    GET REFERENCE OF lo_app->ms_row INTO temp609.
edge_bind( io_model = lo_model
               ir_val   = temp609
               iv_name  = `/MS_ROW` ).

    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"PRICE":5e-7,"BIG":1e+21}}}` )
        iv_name      = `MT_ROW` ).
    temp611 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp610>.
    sy-tabix = temp611.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp610>-price ).
    temp613 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp612>.
    sy-tabix = temp613.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = lv_big
                                        act = <temp612>-big ).

    " the whole value, which is the road a form field of a structure takes
    model_in( lo_model )->main_json_to_attri(
        delta( `{"MS_ROW":{"PRICE":1.25E-1,"BIG":1e+21,"TEXT":"new"}}` ) ).
    lv_price = '0.13'.
    cl_abap_unit_assert=>assert_equals( exp = lv_price
                                        act = lo_app->ms_row-price ).
    cl_abap_unit_assert=>assert_equals( exp = lv_big
                                        act = lo_app->ms_row-big ).
    cl_abap_unit_assert=>assert_equals( exp = `new`
                                        act = lo_app->ms_row-text ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a number the field has no room for is refused, and the value kept
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"PRICE":1e+30}}}` )
        iv_name      = `MT_ROW` ).
    temp615 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp614>.
    sy-tabix = temp615.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp614>-price ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).

  ENDMETHOD.

  METHOD numc_whole_refused.

    " An Input bound to a member of a structure sends the structure whole,
    " and a table that gained a row is sent whole too: the numeric text in
    " them is judged like the one in a cell (delta_numc_refused)
    DATA lo_app TYPE REF TO ltcl_app_conv.
    DATA temp616 TYPE ltcl_app_conv=>ty_t_row.
    DATA temp617 LIKE LINE OF temp616.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp618 LIKE REF TO lo_app->ms_row.
    DATA temp619 LIKE REF TO lo_app->mt_row.
    DATA temp620 TYPE string_table.
    DATA lt_refused LIKE temp620.
    DATA lv_value LIKE LINE OF lt_refused.
      DATA temp622 TYPE string.
      DATA temp623 TYPE string.
      FIELD-SYMBOLS <temp159> LIKE LINE OF lo_app->mt_row.
      DATA temp160 LIKE sy-tabix.
    DATA temp624 TYPE string.
    DATA temp625 TYPE string.
    FIELD-SYMBOLS <temp161> LIKE LINE OF lo_app->mt_row.
    DATA temp162 LIKE sy-tabix.
    DATA temp626 TYPE string.
    FIELD-SYMBOLS <temp163> LIKE LINE OF lo_app->mt_row.
    DATA temp164 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_conv.
    CLEAR lo_app->ms_row.
    lo_app->ms_row-numc = '00042'.
    lo_app->ms_row-text = `old`.
    CLEAR temp616.
    temp617-numc = '00042'.
    temp617-text = `old`.
    INSERT temp617 INTO TABLE temp616.
    lo_app->mt_row = temp616.
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.
    GET REFERENCE OF lo_app->ms_row INTO temp618.
edge_bind( io_model = lo_model
               ir_val   = temp618
               iv_name  = `/MS_ROW` ).
    GET REFERENCE OF lo_app->mt_row INTO temp619.
edge_bind( io_model = lo_model
               ir_val   = temp619
               iv_name  = `/MT_ROW` ).

    CLEAR temp620.
    INSERT `12a3` INTO TABLE temp620.
    INSERT `-5` INTO TABLE temp620.
    INSERT `123456` INTO TABLE temp620.
    lt_refused = temp620.
    LOOP AT lt_refused INTO lv_value.
      CLEAR lo_model->mt_skipped.
      model_in( lo_model )->main_json_to_attri(
          delta( |\{"MS_ROW":\{"NUMC":"{ lv_value }","TEXT":"new"\},"MT_ROW":[\{"NUMC":"{ lv_value }","TEXT":"new"\}]\}| ) ).
      temp622 = lo_app->ms_row-numc.
      cl_abap_unit_assert=>assert_equals( exp = `00042`
                                          act = temp622
                                          msg = lv_value ).
      cl_abap_unit_assert=>assert_equals( exp = `old`
                                          act = lo_app->ms_row-text
                                          msg = lv_value ).
      temp160 = sy-tabix.
      READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp159>.
      sy-tabix = temp160.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp623 = <temp159>-numc.
      cl_abap_unit_assert=>assert_equals( exp = `00042`
                                          act = temp623
                                          msg = lv_value ).
      cl_abap_unit_assert=>assert_equals( exp = 2
                                          act = lines( lo_model->mt_skipped )
                                          msg = lv_value ).
    ENDLOOP.

    " what the field can hold is taken on both roads: leading zeros are no
    " digits of the value, the emptied field is 0, a number is its digits
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->main_json_to_attri(
        delta( `{"MS_ROW":{"NUMC":"0000007","TEXT":"s"},"MT_ROW":[{"NUMC":"","TEXT":"a"},{"NUMC":815,"TEXT":"b"}]}` ) ).
    temp624 = lo_app->ms_row-numc.
    cl_abap_unit_assert=>assert_equals( exp = `00007`
                                        act = temp624 ).
    cl_abap_unit_assert=>assert_equals( exp = `s`
                                        act = lo_app->ms_row-text ).
    temp162 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 1 ASSIGNING <temp161>.
    sy-tabix = temp162.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp625 = <temp161>-numc.
    cl_abap_unit_assert=>assert_equals( exp = `00000`
                                        act = temp625 ).
    temp164 = sy-tabix.
    READ TABLE lo_app->mt_row INDEX 2 ASSIGNING <temp163>.
    sy-tabix = temp164.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp626 = <temp163>-numc.
    cl_abap_unit_assert=>assert_equals( exp = `00815`
                                        act = temp626 ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD member_name_selectors.

    DATA lo_app TYPE REF TO ltcl_app_edge.
    DATA temp627 TYPE ltcl_app_edge=>ty_t_code.
    DATA temp628 LIKE LINE OF temp627.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp629> LIKE LINE OF lo_app->mt_code.
    DATA temp630 LIKE sy-tabix.
    DATA temp631 TYPE string.
    FIELD-SYMBOLS <temp165> LIKE LINE OF lo_app->mt_code.
    DATA temp166 LIKE sy-tabix.
    FIELD-SYMBOLS <temp632> LIKE LINE OF lo_app->mt_code.
    DATA temp633 LIKE sy-tabix.
    CREATE OBJECT lo_app TYPE ltcl_app_edge.
    CLEAR temp627.
    temp628-code = 'ABC'.
    temp628-name = `row`.
    CLEAR temp628-s_form.
    temp628-s_form-name = `inner`.
    INSERT temp628 INTO TABLE temp627.
    lo_app->mt_code = temp627.
    lo_model = edge_model( lo_app ).

    " a dynamic component name reads a selector, an offset and a position
    " out of a text on a system - none of them is a column, so none of
    " them is written, and none is a refused VALUE either
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"S_FORM-NAME":"x","CODE+1(1)":"X","1":"ZZZ","NAME":"new"}}}` )
        iv_name      = `MT_CODE` ).
    temp630 = sy-tabix.
    READ TABLE lo_app->mt_code INDEX 1 ASSIGNING <temp629>.
    sy-tabix = temp630.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `inner`
                                        act = <temp629>-s_form-name ).
    temp166 = sy-tabix.
    READ TABLE lo_app->mt_code INDEX 1 ASSIGNING <temp165>.
    sy-tabix = temp166.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    temp631 = <temp165>-code.
    cl_abap_unit_assert=>assert_equals( exp = `ABC`
                                        act = temp631 ).
    temp633 = sy-tabix.
    READ TABLE lo_app->mt_code INDEX 1 ASSIGNING <temp632>.
    sy-tabix = temp633.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `new`
                                        act = <temp632>-name ).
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
    " S31/S32 - an anonymous structure and an anonymous value behind several
    " references: the draft carries each ONCE, on the reference that owns it
    METHODS shared_object_one_payload FOR TESTING RAISING cx_static_check.
    " ...references that part between two roundtrips come back as two
    " objects - the owner's and the one that named it
    METHODS shared_object_parted      FOR TESTING RAISING cx_static_check.
    " ...the OWNER cleared: the others go on sharing the object, and the
    " cleared one stays cleared
    METHODS shared_object_owner_cleared FOR TESTING RAISING cx_static_check.
    " ...and a reference that joins after the rows were dissolved, and
    " sorts last: the object is shared, the row bound before still served
    METHODS shared_object_joined_late FOR TESTING RAISING cx_static_check.
    " ...and the owner's payload unreadable while a row of another
    " reference at that object is bound: as loud as for the owner itself
    METHODS shared_object_broken_loud FOR TESTING RAISING cx_static_check.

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
    DATA temp167 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp634 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp635 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    bind_all( ).
    CREATE OBJECT temp167 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp167->main_json_stringify( ).

    CREATE OBJECT temp634 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp634->main_attri_db_save_srtti( ).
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

    CREATE OBJECT temp635 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp635->main_attri_db_load( ).
    inv_all( lv_before ).

  ENDMETHOD.

  METHOD roundtrip_new_instance.

    FIELD-SYMBOLS <tab>    TYPE STANDARD TABLE.
    FIELD-SYMBOLS <nested> TYPE any.
    DATA lv_before TYPE string.
    DATA temp168 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    FIELD-SYMBOLS <temp636> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp637 LIKE sy-tabix.
    FIELD-SYMBOLS <temp638> LIKE LINE OF mo_app->mt_rows_ref.
    DATA temp639 LIKE sy-tabix.
    FIELD-SYMBOLS <temp640> LIKE LINE OF mo_app->mt_comp.
    DATA temp641 LIKE sy-tabix.

    bind_all( ).
    CREATE OBJECT temp168 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp168->main_json_stringify( ).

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
    temp637 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp636>.
    sy-tabix = temp637.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `cell-ref`
                                        act = <temp636>-r_elem->* ).
    temp639 = sy-tabix.
    READ TABLE mo_app->mt_rows_ref INDEX 1 ASSIGNING <temp638>.
    sy-tabix = temp639.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `cell-obj`
                                        act = <temp638>-o_obj->mv_inner ).
    cl_abap_unit_assert=>assert_equals( exp = `protected`
                                        act = mo_app->get_protected( ) ).
    " the rows of the descriptor table survive, the descriptors they held do
    " not (an RTTI descriptor is not serializable), and neither is an error
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( mo_app->mt_comp ) ).
    temp641 = sy-tabix.
    READ TABLE mo_app->mt_comp INDEX 1 ASSIGNING <temp640>.
    sy-tabix = temp641.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_not_bound( <temp640>-type ).
    ASSIGN mo_app->mr_handle_nested->* TO <nested>.
    ASSIGN COMPONENT `T_ITEMS` OF STRUCTURE <nested> TO <tab>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).

  ENDMETHOD.

  METHOD second_roundtrip_clean.
    DATA lv_second TYPE string.
    DATA temp169 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_sel TYPE ltcl_app_shapes=>ty_s_row_sel.
    DATA lv_changed TYPE string.
    DATA temp170 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp58 TYPE xsdboolean.

    bind_all( ).
    roundtrip( ).
    CREATE OBJECT temp169 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_second = temp169->main_json_stringify( ).

    " the restored instance changes its data through the helper's reference
    " (sample 335) before the next draft; the change reaches the model of
    " the roundtrip after that, and the references stay one
    ASSIGN mo_app->mo_inner->mr_shared->* TO <tab>.
    ls_sel-col1 = `appended after the restore`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    CREATE OBJECT temp170 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_changed = temp170->main_json_stringify( ).
    cl_abap_unit_assert=>assert_differs( exp = lv_second
                                         act = lv_changed ).
    temp58 = boolc( lv_changed CS `"appended after the restore"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp58 ).

    roundtrip( ).
    inv_all( lv_changed ).
    ASSIGN mo_app->mr_shared_a->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).

  ENDMETHOD.

  METHOD payload_two_documents.
    DATA temp642 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp643 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    bind( mo_app->mr_shared_a ).
    CREATE OBJECT temp642 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp642->main_attri_db_save_srtti( ).

    " type and data on the canonical row, each a document of its own
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_type ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_A` )-srtti_type ).

    CREATE OBJECT temp643 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp643->main_attri_db_load( ).
    inv_identity_shared( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_B` )-srtti_type ).

  ENDMETHOD.

  METHOD payload_one_document_old.

    FIELD-SYMBOLS <val> TYPE any.
    DATA temp644 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_val TYPE REF TO data.
    DATA temp645 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    bind( mo_app->mr_shared_a ).
    CREATE OBJECT temp644 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp644->main_attri_db_save_srtti( ).

    " rewrite the row in the legacy shape: one combined document and no
    " type of its own
    lr_row = row_ref( `MR_SHARED_B` ).
    lr_val = /z2ui5/cl_ui5_util_context=>xml_srtti_parse_pair( iv_type = lr_row->srtti_type
                                                                    iv_data = lr_row->srtti_data ).
    ASSIGN lr_val->* TO <val>.
    lr_row->srtti_data = legacy_document( <val> ).
    CLEAR lr_row->srtti_type.

    CREATE OBJECT temp645 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp645->main_attri_db_load( ).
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
    DATA temp646 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp647 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lo_app TYPE REF TO ltcl_app_shared_last.
    DATA temp648 TYPE REF TO cl_abap_tabledescr.
    DATA lo_tab LIKE temp648.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA ls_bind TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_before TYPE string.
    DATA temp171 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp649 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    FIELD-SYMBOLS <temp650> LIKE LINE OF lr_attri->*.
    DATA temp651 LIKE sy-tabix.
    FIELD-SYMBOLS <temp652> LIKE LINE OF lr_attri->*.
    DATA temp653 LIKE sy-tabix.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp654 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp59 TYPE xsdboolean.
    DATA temp60 TYPE xsdboolean.
    DATA temp655 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    " the fixture's own shared table: the canonical row is MR_SHARED_B->*
    bind( mo_app->mr_shared_a ).
    CREATE OBJECT temp646 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp646->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MO_INNER->MR_SHARED` )-srtti_data ).
    CREATE OBJECT temp647 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp647->main_attri_db_load( ).
    inv_identity_shared( ).

    " and the app where the nested reference sorts LAST: the payload lives
    " on the nested object's row and the outer references are re-pointed
    " from there
    CREATE OBJECT lo_app TYPE ltcl_app_shared_last.
    CREATE OBJECT lo_app->mz_inner.
    temp648 ?= cl_abap_typedescr=>describe_by_data( lo_app->mz_inner->mt_own ).
    lo_tab = temp648.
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
    CREATE OBJECT temp171 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_before = temp171->main_json_stringify( ).

    CREATE OBJECT temp649 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp649->main_attri_db_save_srtti( ).
    temp651 = sy-tabix.
    READ TABLE lr_attri->* WITH KEY name = `MZ_INNER->MR_SHARED` ASSIGNING <temp650>.
    sy-tabix = temp651.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_not_initial( <temp650>-srtti_data ).
    temp653 = sy-tabix.
    READ TABLE lr_attri->* WITH KEY name = `MR_TABLE` ASSIGNING <temp652>.
    sy-tabix = temp653.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_initial( <temp652>-srtti_data ).

    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_app.
    CREATE OBJECT temp654 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp654->main_attri_db_load( ).

    temp59 = boolc( lo_app->mr_table = lo_app->mr_table_tmp ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp59 ).
    temp60 = boolc( lo_app->mr_table = lo_app->mz_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp60 ).
    CREATE OBJECT temp655 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp655->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD dead_objects_stay_quiet.
    DATA temp656 LIKE REF TO mo_app->mv_string.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    bind_all( ).
    roundtrip( ).

    " S15 - not serializable, so gone; and nothing raised on the way
    cl_abap_unit_assert=>assert_not_bound( mo_app->mo_dead ).
    " the row it left behind carries no descriptor and is skipped by the
    " search instead of dumping it
    cl_abap_unit_assert=>assert_not_bound( row( `MO_DEAD->MV_TEXT` )-o_typedescr ).
    GET REFERENCE OF mo_app->mv_string INTO temp656.
lr_attri = mo_model->main_attri_search( temp656 ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_STRING`
                                        act = lr_attri->name ).
    " a refresh drops the orphan rows for good
    mo_model->main_attri_refresh( ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = row_exists( `MO_DEAD->MV_TEXT` ) ).

  ENDMETHOD.

  METHOD broken_payload_bound_loud.
    DATA temp657 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_payload TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
        DATA temp658 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp61 TYPE xsdboolean.
        DATA temp62 TYPE xsdboolean.

    " the payload of a BOUND table is not what S-RTTI wrote (a system
    " upgrade, a type change): the load says so - the alternative is an
    " app running on a cleared reference and a view that comes back empty
    bind( mo_app->mr_handle_tab ).
    CREATE OBJECT temp657 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp657->main_attri_db_save_srtti( ).
    lr_payload = row_ref( `MR_HANDLE_TAB` ).
    lr_payload->srtti_data = `this is not the serialized type`.

    TRY.
        CREATE OBJECT temp658 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
        temp658->main_attri_db_load( ).
        cl_abap_unit_assert=>fail( `a failed restore of BOUND data must not pass silently` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp61 = boolc( lx->get_text( ) CS `APP_STATE_RESTORE_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp61 ).
        temp62 = boolc( lx->get_text( ) CS `MR_HANDLE_TAB` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp62 ).
    ENDTRY.

  ENDMETHOD.

  METHOD broken_payload_unbound_ok.

    " nothing reads it, so it keeps the lenient treatment - the payload
    " stays on the row (only a SUCCESSFUL restore clears it), the reference
    " the save cleared stays unbound, everything else is restored
    DATA temp659 LIKE REF TO mo_app->mv_string.
    DATA temp660 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_broken TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp661 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    GET REFERENCE OF mo_app->mv_string INTO temp659.
bind( temp659 ).
    CREATE OBJECT temp660 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp660->main_attri_db_save_srtti( ).
    lr_broken = row_ref( `MR_ELEM` ).
    lr_broken->srtti_data = `this is not the serialized type`.

    CREATE OBJECT temp661 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp661->main_attri_db_load( ).

    cl_abap_unit_assert=>assert_not_initial( row( `MR_ELEM` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_handle_tab ).

  ENDMETHOD.

  METHOD attribute_gone_skipped.
    DATA lv_before TYPE string.
    DATA temp172 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp662 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp663 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp664 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp665 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp666 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp667 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    " the class lost an attribute since the draft was written: its rows are
    " skipped by every restore step, the rest comes back, and a bind on
    " what is left works
    bind_all( ).
    CREATE OBJECT temp172 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp172->main_json_stringify( ).
    CREATE OBJECT temp662 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp662->main_attri_db_save_srtti( ).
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
    CLEAR temp663.
    temp663-name = `MV_GONE`.
    temp663-check_dissolved = abap_true.
    temp663-type_kind = row( `MV_STRING` )-type_kind.
    temp663-kind = row( `MV_STRING` )-kind.
    temp663-bind = abap_true.
    temp663-name_client = `/MV_GONE`.
    INSERT temp663 INTO TABLE mr_attri->*.
    CLEAR temp664.
    temp664-name = `MR_GONE`.
    temp664-check_dissolved = abap_true.
    temp664-type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
    temp664-srtti_data = `payload of a reference nobody has`.
    INSERT temp664 INTO TABLE mr_attri->*.
    CLEAR temp665.
    temp665-name = `MR_GONE->*`.
    temp665-name_parent = `MR_GONE`.
    temp665-check_dissolved = abap_true.
    temp665-type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
    temp665-name_ref = `MR_SHARED_B->*`.
    INSERT temp665 INTO TABLE mr_attri->*.

    model_renew( ).
    CREATE OBJECT temp666 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp666->main_attri_db_load( ).

    inv_identity_shared( ).
    inv_search_finds_bound( ).
    " the model is the old one - MV_GONE has no value to ship
    CREATE OBJECT temp667 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp667->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD attribute_new_found.
    DATA temp668 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp669 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp670 LIKE REF TO mo_app->mv_xstr.
DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    " the class gained an attribute since the draft was written: it has no
    " row yet, and the first bind on it finds it through a refresh - with
    " every earlier bind kept
    bind_all( ).
    CREATE OBJECT temp668 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp668->main_attri_db_save_srtti( ).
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
    CREATE OBJECT temp669 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp669->main_attri_db_load( ).

    GET REFERENCE OF mo_app->mv_xstr INTO temp670.
lr_attri = mo_model->main_attri_search( temp670 ).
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
    DATA temp671 LIKE REF TO lo_host->mv_selectedkey.
DATA ls_bind TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp672 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA lo_b TYPE REF TO ltcl_shp_sub_b.
    DATA temp673 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    FIELD-SYMBOLS <temp674> LIKE LINE OF lr_attri->*.
    DATA temp675 LIKE sy-tabix.
    DATA temp676 LIKE REF TO lo_host->mv_selectedkey.
    DATA temp63 TYPE xsdboolean.
    DATA temp16 LIKE sy-subrc.
    CREATE OBJECT lo_host TYPE ltcl_app_host.
    CREATE OBJECT lo_a TYPE ltcl_shp_sub_a.
    CREATE OBJECT lo_a->mo_layout.
    lo_a->fill( ).
    lo_host->mo_app = lo_a.
    lo_host->mv_selectedkey = `1`.

    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_host.
    GET REFERENCE OF lo_host->mv_selectedkey INTO temp671.
ls_bind = lo_model->main_attri_search( temp671 ).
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
    CREATE OBJECT temp672 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp672->main_attri_db_save_srtti( ).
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
    CREATE OBJECT temp673 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp673->main_attri_db_load( ).
    temp675 = sy-tabix.
    READ TABLE lr_attri->* WITH KEY name = `MO_APP->MO_LAYOUT->MV_INNER` ASSIGNING <temp674>.
    sy-tabix = temp675.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_not_bound( <temp674>-o_typedescr ).

    " the host's own bind first - it walks the A rows of its own kind and
    " must not dump on the first one without a descriptor
    GET REFERENCE OF lo_host->mv_selectedkey INTO temp676.
ls_bind = lo_model->main_attri_search( temp676 ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_SELECTEDKEY`
                                        act = ls_bind->name ).
    " then B's table: not in mt_attri, so the search refreshes and finds it
    ls_bind = lo_model->main_attri_search( lo_b->mt_data ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_APP->MT_DATA->*`
                                        act = ls_bind->name ).
    " the refresh dropped A's rows - nothing of the old class lingers
    READ TABLE lr_attri->* WITH KEY name = `MO_APP->MT_TABLE->*` TRANSPORTING NO FIELDS.
    temp16 = sy-subrc.
    temp63 = boolc( temp16 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp63 ).

  ENDMETHOD.

  METHOD class_swap_after_load.

    " the same switch AFTER the restore (the sample's own order: restore,
    " then the tab event creates B), and the draft roundtrip that follows
    DATA lo_host TYPE REF TO ltcl_app_host.
    DATA lo_a TYPE REF TO ltcl_shp_sub_a.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA ls_bind TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp677 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp678 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lo_b TYPE REF TO ltcl_shp_sub_b.
    DATA lv_before TYPE string.
    DATA temp173 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp64 TYPE xsdboolean.
    DATA temp679 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp680 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp681 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lo_b_restored TYPE REF TO ltcl_shp_sub_b.
    DATA temp65 TYPE xsdboolean.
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

    CREATE OBJECT temp677 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp677->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_host ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_host ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_host.
    CREATE OBJECT temp678 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp678->main_attri_db_load( ).

    CREATE OBJECT lo_b TYPE ltcl_shp_sub_b.
    CREATE OBJECT lo_b->mo_lay.
    lo_b->fill( ).
    lo_host->mo_app = lo_b.
    ls_bind = lo_model->main_attri_search( lo_b->mt_data ).
    ls_bind->bind = abap_true.
    ls_bind->name_client = `/MO_APP_MT_DATA`.
    CREATE OBJECT temp173 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_before = temp173->main_json_stringify( ).
    temp64 = boolc( lv_before CS `"MO_APP_MT_DATA"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp64 ).

    CREATE OBJECT temp679 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp679->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_host ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_host ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_host.
    CREATE OBJECT temp680 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp680->main_attri_db_load( ).

    CREATE OBJECT temp681 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp681->main_json_stringify( ) ).
    lo_b_restored ?= lo_host->mo_app.
    cl_abap_unit_assert=>assert_bound( lo_b_restored->mt_data ).
    temp65 = boolc( lo_b_restored->mt_data = lo_b_restored->mo_lay->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp65 ).
    ls_bind = lo_model->main_attri_search( lo_b_restored->mt_data ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_APP->MT_DATA->*`
                                        act = ls_bind->name ).

  ENDMETHOD.

  METHOD bind_options_survive.
    DATA temp682 LIKE REF TO mo_app->ms_flat.
DATA lr_flat TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp683 LIKE REF TO mo_app->mv_string.
DATA lr_json TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_before TYPE string.
    DATA temp174 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp66 TYPE xsdboolean.
    DATA temp67 TYPE xsdboolean.
    DATA temp684 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    " the filter and the json flag travel in mt_attri - a filter class that
    " is not serializable is refused at bind time (srv_bind)
    CLEAR mo_app->ms_flat-col1.
    GET REFERENCE OF mo_app->ms_flat INTO temp682.
lr_flat = bind( temp682 ).
    CREATE OBJECT lr_flat->custom_filter TYPE ltcl_shp_filter.
    mo_app->mv_string = `{"sap.app":{"type":"card"}}`.
    GET REFERENCE OF mo_app->mv_string INTO temp683.
lr_json = bind( temp683 ).
    lr_json->check_json = abap_true.
    CREATE OBJECT temp174 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp174->main_json_stringify( ).
    temp66 = boolc( lv_before CS `"COL2"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp66 ).
    temp67 = boolc( lv_before CS `"COL1"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp67 ).

    roundtrip( ).

    cl_abap_unit_assert=>assert_bound( row( `MS_FLAT` )-custom_filter ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MV_STRING` )-check_json ).
    CREATE OBJECT temp684 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp684->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD markup_survives.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_sel TYPE ltcl_app_shapes=>ty_s_row_sel.
    DATA temp685 LIKE REF TO mo_app->mv_markup.
    DATA lv_before TYPE string.
    DATA temp175 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lv_markup LIKE mo_app->mv_markup.

    " markup in a typed attribute (asXML) and in a cell of the runtime-built
    " table (S-RTTI inside asXML) - both serializations escape and unescape
    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    ls_sel-col1 = mo_app->mv_markup.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    GET REFERENCE OF mo_app->mv_markup INTO temp685.
bind( temp685 ).
    bind( mo_app->mr_handle_tab ).
    CREATE OBJECT temp175 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp175->main_json_stringify( ).
    lv_markup = mo_app->mv_markup.

    roundtrip( ).

    cl_abap_unit_assert=>assert_equals( exp = lv_markup
                                        act = mo_app->mv_markup ).
    inv_json_unchanged( lv_before ).

  ENDMETHOD.

  METHOD cell_bind_after_restore.
    DATA lo_cont TYPE REF TO /z2ui5/cl_ui5_app_cont.
    DATA lo_bind TYPE REF TO /z2ui5/cl_ui5_srv_bind.
    FIELD-SYMBOLS <temp686> TYPE ltcl_shp_inner=>ty_s_row.
DATA lr_row LIKE REF TO <temp686>.
    DATA temp687 LIKE REF TO mo_app->mo_inner->mt_own.
DATA temp176 LIKE REF TO lr_row->col1.
DATA temp33 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
DATA lv_path TYPE string.
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA temp68 TYPE xsdboolean.
    FIELD-SYMBOLS <cell> TYPE any.
    DATA temp688 TYPE REF TO data.
DATA temp177 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    DATA temp69 TYPE xsdboolean.

    bind_all( ).
    roundtrip( ).

    " the binder works on the container: the restored app and the restored
    " attribute table, exactly what the next render's _bind( ) sees
    CREATE OBJECT lo_cont TYPE /z2ui5/cl_ui5_app_cont.
    lo_cont->mo_app   = mo_app.
    lo_cont->mt_attri = mr_attri.
    CREATE OBJECT lo_bind TYPE /z2ui5/cl_ui5_srv_bind EXPORTING APP = lo_cont.

    " row 1 of the helper's own table, the layout row of sample 332
    READ TABLE mo_app->mo_inner->mt_own INDEX 1 ASSIGNING <temp686>.
IF sy-subrc <> 0.
  ASSERT 1 = 0.
ENDIF.
GET REFERENCE OF <temp686> INTO lr_row.
    GET REFERENCE OF mo_app->mo_inner->mt_own INTO temp687.
GET REFERENCE OF lr_row->col1 INTO temp176.
CLEAR temp33.
temp33-tab = temp687.
temp33-tab_index = 1.
lv_path = lo_bind->main( val    = temp176
                                   config = temp33 ).
    cl_abap_unit_assert=>assert_equals( exp = `{/MO_INNER_MT_OWN/0/COL1}`
                                        act = lv_path ).

    " ...and a cell of the runtime-built table behind the generic reference
    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    READ TABLE <tab> INDEX 2 ASSIGNING <row>.
    temp68 = boolc( <row> IS ASSIGNED ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp68 ).
    ASSIGN COMPONENT `COL1` OF STRUCTURE <row> TO <cell>.
    cl_abap_unit_assert=>assert_subrc( ).
GET REFERENCE OF <cell> INTO temp688.
CLEAR temp177.
temp177-tab = mo_app->mr_handle_tab.
temp177-tab_index = 2.
lv_path = lo_bind->main( val    = temp688
                             config = temp177 ).
    temp69 = boolc( lv_path CP `{/*/1/COL1}` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp69
                                      msg = |cell path after restore: { lv_path }| ).

  ENDMETHOD.

  METHOD interface_and_obj_table.

    DATA lo_other TYPE REF TO ltcl_app_shapes.
    DATA temp689 LIKE REF TO lo_other->mv_string.
    DATA temp690 LIKE REF TO mo_app->mv_string.
    DATA lv_before TYPE string.
    DATA temp178 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lo_restored TYPE REF TO ltcl_app_shapes.
    FIELD-SYMBOLS <temp691> LIKE LINE OF mo_app->mt_apps.
    DATA temp692 LIKE sy-tabix.
    CREATE OBJECT lo_other TYPE ltcl_app_shapes.
    lo_other->mv_string = `other`.
    mo_app->mi_app = lo_other.
    GET REFERENCE OF lo_other->mv_string INTO temp689.
bind( temp689 ).
    GET REFERENCE OF mo_app->mv_string INTO temp690.
bind( temp690 ).
    CREATE OBJECT temp178 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp178->main_json_stringify( ).

    roundtrip( ).

    " S28 - the interface-typed reference and the instance behind it
    lo_restored ?= mo_app->mi_app.
    cl_abap_unit_assert=>assert_equals( exp = `other`
                                        act = lo_restored->mv_string ).
    " S29 - the table of objects, row by row
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_app->mt_apps ) ).
    temp692 = sy-tabix.
    READ TABLE mo_app->mt_apps INDEX 1 ASSIGNING <temp691>.
    sy-tabix = temp692.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `in-table`
                                        act = <temp691>->mv_inner ).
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
    DATA temp693 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp694 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp695 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp696 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    " roundtrip 1: the alias into mt_std, as the fixture has it
    bind_all( ).
    CREATE OBJECT temp693 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp693->main_attri_db_save_srtti( ).
    CREATE OBJECT temp694 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp694->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MR_ALIAS_TAB->*` )-name_ref ).

    " main( ) of roundtrip 2: the app lets go of the alias
    CLEAR mo_app->mr_alias_tab.

    " the save drops the alias the child row carried - nothing to re-point
    CREATE OBJECT temp695 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp695->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_ALIAS_TAB->*` )-name_ref ).
    CREATE OBJECT temp696 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp696->main_attri_reattach( ).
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
    DATA temp697 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp698 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp699 TYPE ltcl_app_shapes=>ty_t_row.
    DATA temp700 LIKE LINE OF temp699.

    " roundtrip 1: the reference is INITIAL when the rows are dissolved
    CLEAR mo_app->mr_alias_tab.
    bind_all( ).
    CREATE OBJECT temp697 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp697->main_attri_db_save_srtti( ).
    CREATE OBJECT temp698 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp698->main_attri_reattach( ).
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
    CLEAR temp699.
    temp700-col1 = `late`.
    temp700-col2 = 7.
    INSERT temp700 INTO TABLE temp699.
    lt_exp = temp699.
    cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = <tab> ).

  ENDMETHOD.

  METHOD shared_object_one_payload.
    DATA temp701 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lt_rows TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp179 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    FIELD-SYMBOLS <temp702> LIKE LINE OF lt_rows.
    DATA temp703 LIKE sy-tabix.
    FIELD-SYMBOLS <temp704> LIKE LINE OF lt_rows.
    DATA temp705 LIKE sy-tabix.
    DATA temp706 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    bind_all( ).
    CREATE OBJECT temp701 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp701->main_attri_db_save_srtti( ).

    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_STRUC_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MO_INNER->MO_DEEPER->MR_SHARED` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_ELEM_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_ELEM_A` )-srtti_data ).
    " every one of them is detached, the owner or not
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_shared_struc_a ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_shared_struc_b ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mo_inner->mo_deeper->mr_shared ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_shared_elem_a ).

    " the rows the draft stores keep the alias and the payload
    CREATE OBJECT temp179 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    lt_rows = temp179->main_attri_db_rows( ).
    temp703 = sy-tabix.
    READ TABLE lt_rows WITH KEY name = `MR_SHARED_STRUC_A` ASSIGNING <temp702>.
    sy-tabix = temp703.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->*`
                                        act = <temp702>-name_ref ).
    temp705 = sy-tabix.
    READ TABLE lt_rows WITH KEY name = `MR_SHARED_ELEM_A` ASSIGNING <temp704>.
    sy-tabix = temp705.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_ELEM_B->*`
                                        act = <temp704>-name_ref ).

    CREATE OBJECT temp706 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp706->main_attri_reattach( ).
    inv_identity_shared( ).

  ENDMETHOD.

  METHOD shared_object_parted.

    FIELD-SYMBOLS <elem>  TYPE any.
    FIELD-SYMBOLS <struc> TYPE any.
    FIELD-SYMBOLS <id>    TYPE any.
    DATA lr_own TYPE REF TO data.
    DATA temp707 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp708 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp709 TYPE REF TO cl_abap_structdescr.
    DATA lo_struc LIKE temp709.
    DATA temp710 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp711 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp70 TYPE xsdboolean.
    DATA temp71 TYPE xsdboolean.
    DATA temp72 TYPE xsdboolean.

    " roundtrip 1: the references share, as the fixture has them
    bind_all( ).
    CREATE OBJECT temp707 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp707->main_attri_db_save_srtti( ).
    CREATE OBJECT temp708 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp708->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->*`
                                        act = row( `MR_SHARED_STRUC_A` )-name_ref ).

    " main( ) of roundtrip 2: the first reference at the structure gets an
    " object of its own - and so does the OWNER of the value
    temp709 ?= /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( mo_app->mr_shared_struc_b ).
    lo_struc = temp709.
    CREATE DATA lr_own TYPE HANDLE lo_struc.
    ASSIGN lr_own->* TO <struc>.
    ASSIGN COMPONENT `ID` OF STRUCTURE <struc> TO <id>.
    cl_abap_unit_assert=>assert_subrc( ).
    <id> = `own-struc`.
    mo_app->mr_shared_struc_a = lr_own.
    CREATE DATA mo_app->mr_shared_elem_b TYPE string.
    ASSIGN mo_app->mr_shared_elem_b->* TO <elem>.
    <elem> = `own-elem`.

    " the save: the parted reference owns its object and carries a payload
    " of its own, and so does the one the owner left behind; the helper's
    " reference stays with the structure it still shares
    CREATE OBJECT temp710 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp710->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_A` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_A->ID` )-name_ref ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_STRUC_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_STRUC_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->*`
                                        act = row( `MO_INNER->MO_DEEPER->MR_SHARED` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_ELEM_A` )-name_ref ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_ELEM_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_ELEM_B` )-srtti_data ).
    CREATE OBJECT temp711 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp711->main_attri_reattach( ).

    " ...and the draft read into a new instance follows
    roundtrip( ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_shared_struc_a ).
    temp70 = boolc( mo_app->mr_shared_struc_a = mo_app->mr_shared_struc_b ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp70 ).
    temp71 = boolc( mo_app->mr_shared_struc_b = mo_app->mo_inner->mo_deeper->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp71 ).
    ASSIGN mo_app->mr_shared_struc_a->* TO <struc>.
    ASSIGN COMPONENT `ID` OF STRUCTURE <struc> TO <id>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `own-struc`
                                        act = <id> ).
    ASSIGN mo_app->mr_shared_struc_b->* TO <struc>.
    ASSIGN COMPONENT `ID` OF STRUCTURE <struc> TO <id>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `shared-struc`
                                        act = <id> ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_shared_elem_a ).
    temp72 = boolc( mo_app->mr_shared_elem_a = mo_app->mr_shared_elem_b ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp72 ).
    ASSIGN mo_app->mr_shared_elem_a->* TO <elem>.
    cl_abap_unit_assert=>assert_equals( exp = `shared-elem`
                                        act = <elem> ).
    ASSIGN mo_app->mr_shared_elem_b->* TO <elem>.
    cl_abap_unit_assert=>assert_equals( exp = `own-elem`
                                        act = <elem> ).

  ENDMETHOD.

  METHOD shared_object_owner_cleared.

    FIELD-SYMBOLS <struc> TYPE any.
    FIELD-SYMBOLS <id>    TYPE any.
    DATA temp712 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp713 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp714 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp715 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp73 TYPE xsdboolean.

    " roundtrip 1: the references share, as the fixture has them
    bind_all( ).
    CREATE OBJECT temp712 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp712->main_attri_db_save_srtti( ).
    CREATE OBJECT temp713 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp713->main_attri_reattach( ).

    " main( ) of roundtrip 2: the app lets go of the reference that owns
    " the structure
    CLEAR mo_app->mr_shared_struc_b.

    " the save: the payload moves to the next owner, the third reference
    " names that one
    CREATE OBJECT temp714 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp714->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_A` )-name_ref ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_STRUC_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_A->*`
                                        act = row( `MO_INNER->MO_DEEPER->MR_SHARED` )-name_ref ).
    CREATE OBJECT temp715 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp715->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_shared_struc_b ).

    " ...and the draft read into a new instance: the cleared reference
    " stays cleared, the other two share the structure
    roundtrip( ).
    cl_abap_unit_assert=>assert_not_bound( act = mo_app->mr_shared_struc_b
                                           msg = `the restore pointed the cleared reference at the shared structure again` ).
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_shared_struc_a
                                       msg = `the structure went with the reference that owned it` ).
    temp73 = boolc( mo_app->mr_shared_struc_a = mo_app->mo_inner->mo_deeper->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp73 ).
    ASSIGN mo_app->mr_shared_struc_a->* TO <struc>.
    ASSIGN COMPONENT `ID` OF STRUCTURE <struc> TO <id>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `shared-struc`
                                        act = <id> ).

  ENDMETHOD.

  METHOD shared_object_joined_late.

    FIELD-SYMBOLS <elem> TYPE any.
    DATA lv_before TYPE string.
    DATA temp180 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp716 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp717 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp718 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp719 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp74 TYPE xsdboolean.
    DATA lv_after TYPE string.
    DATA temp181 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp75 TYPE xsdboolean.

    " roundtrip 1: mr_elem alone at its value, bound; mr_ref_ref initial
    bind_all( ).
    CREATE OBJECT temp180 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp180->main_json_stringify( ).
    CREATE OBJECT temp716 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp716->main_attri_db_save_srtti( ).
    CREATE OBJECT temp717 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp717->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_ELEM` )-name_ref ).

    " main( ) of roundtrip 2: a second reference at the same value - one
    " that sorts after the first, so it is the owner from now on
    mo_app->mr_ref_ref = mo_app->mr_elem.

    CREATE OBJECT temp718 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp718->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_REF_REF->*`
                                        act = row( `MR_ELEM` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_ELEM` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_REF_REF` )-srtti_data ).
    CREATE OBJECT temp719 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp719->main_attri_reattach( ).

    " the draft read into a new instance: one object, and the row that was
    " bound before the second reference came is read and written as before
    roundtrip( ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_elem ).
    temp74 = boolc( mo_app->mr_elem = mo_app->mr_ref_ref ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp74
                                      msg = `mr_ref_ref is a copy` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MR_ELEM->*` )-bind ).
    inv_json_unchanged( lv_before ).
    ASSIGN mo_app->mr_ref_ref->* TO <elem>.
    <elem> = `written through the late reference`.
    CREATE OBJECT temp181 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_after = temp181->main_json_stringify( ).
    temp75 = boolc( lv_after CS `"written through the late reference"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp75 ).

  ENDMETHOD.

  METHOD shared_object_broken_loud.
    DATA temp720 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp721 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp722 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_payload TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
        DATA temp723 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp76 TYPE xsdboolean.
        DATA temp77 TYPE xsdboolean.

    " the bound row is MR_ELEM->*, the payload sits on the reference that
    " owns the object since the second roundtrip, MR_REF_REF
    bind( mo_app->mr_elem ).
    CREATE OBJECT temp720 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp720->main_attri_db_save_srtti( ).
    CREATE OBJECT temp721 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp721->main_attri_reattach( ).
    mo_app->mr_ref_ref = mo_app->mr_elem.
    CREATE OBJECT temp722 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp722->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_REF_REF->*`
                                        act = row( `MR_ELEM` )-name_ref ).
    lr_payload = row_ref( `MR_REF_REF` ).
    lr_payload->srtti_data = `this is not the serialized type`.

    TRY.
        CREATE OBJECT temp723 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
        temp723->main_attri_db_load( ).
        cl_abap_unit_assert=>fail( `a failed restore of BOUND data must not pass silently` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp76 = boolc( lx->get_text( ) CS `APP_STATE_RESTORE_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp76 ).
        temp77 = boolc( lx->get_text( ) CS `MR_REF_REF` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp77 ).
    ENDTRY.

  ENDMETHOD.

  METHOD alias_repointed_survives.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_sel TYPE ltcl_app_shapes=>ty_s_row_sel.
    DATA lr_own TYPE REF TO data.
    DATA temp724 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp725 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp726 TYPE REF TO cl_abap_tabledescr.
    DATA lo_tab LIKE temp726.
    DATA lr_alias TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_own_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_changed TYPE string.
    DATA temp182 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp78 TYPE xsdboolean.
    DATA temp727 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp728 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_own_tab LIKE REF TO mo_app->mo_inner->mt_own.
    DATA temp79 TYPE xsdboolean.
    DATA temp80 TYPE xsdboolean.
    DATA temp81 TYPE xsdboolean.

    " roundtrip 1: the alias into mt_std, the shared trio, as the fixture
    " has them
    bind_all( ).
    CREATE OBJECT temp724 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp724->main_attri_db_save_srtti( ).
    CREATE OBJECT temp725 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp725->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MR_ALIAS_TAB->*` )-name_ref ).

    " main( ) of roundtrip 2: the alias points INTO the helper's table now,
    " the first of the shared references at a table of its own
    GET REFERENCE OF mo_app->mo_inner->mt_own INTO mo_app->mr_alias_tab.
    temp726 ?= /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( mo_app->mr_shared_b ).
    lo_tab = temp726.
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
    CREATE OBJECT temp182 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_changed = temp182->main_json_stringify( ).
    temp78 = boolc( lv_changed CS `"own"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp78 ).

    " the save: the rows say what the references say now - the typed table
    " stays the owner, the reference the alias; the parted one carries a
    " payload of its own
    CREATE OBJECT temp727 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp727->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MT_OWN`
                                        act = row( `MR_ALIAS_TAB->*` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MO_INNER->MT_OWN` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_A->*` )-name_ref ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_data ).
    CREATE OBJECT temp728 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp728->main_attri_reattach( ).

    " ...and the draft read into a new instance follows the new targets
    roundtrip( ).
    GET REFERENCE OF mo_app->mo_inner->mt_own INTO lr_own_tab.
    temp79 = boolc( mo_app->mr_alias_tab = lr_own_tab ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp79
                                      msg = `the restore pointed the alias at its old owner` ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_shared_a ).
    ASSIGN mo_app->mr_shared_a->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <tab> ) ).
    temp80 = boolc( mo_app->mr_shared_a = mo_app->mr_shared_b ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp80 ).
    temp81 = boolc( mo_app->mr_shared_b = mo_app->mo_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp81 ).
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
    DATA temp729 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp730 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp731 TYPE REF TO cl_abap_tabledescr.
    DATA lo_tab LIKE temp731.
    DATA lr_shared TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_elem TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_changed TYPE string.
    DATA temp183 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp82 TYPE xsdboolean.
    DATA temp83 TYPE xsdboolean.
    DATA temp84 TYPE xsdboolean.
    DATA lr_elem_2 LIKE mo_app->mr_elem.
    DATA temp732 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp733 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp85 TYPE xsdboolean.
    DATA temp86 TYPE xsdboolean.

    " roundtrip 1 on the live instance
    bind_all( ).
    CREATE OBJECT temp729 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp729->main_attri_db_save_srtti( ).
    CREATE OBJECT temp730 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp730->main_attri_db_load( ).

    " main( ) of roundtrip 2: the three references to the shared table are
    " pointed at a NEW table of the same line type, the elementary
    " reference is created again - no draft was read, the rows stay
    temp731 ?= /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( mo_app->mr_shared_a ).
    lo_tab = temp731.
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
    CREATE OBJECT temp183 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_changed = temp183->main_json_stringify( ).
    temp82 = boolc( lv_changed CS `"re-created"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp82 ).
    temp83 = boolc( lv_changed CS `"elem-2"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp83 ).
    temp84 = boolc( lv_changed CS `"shared"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp84 ).

    " the draft of roundtrip 2, restored in place: the new data, the three
    " references one object again - and, with the save handing the same
    " objects back, the very object main( ) created
    lr_elem_2 = mo_app->mr_elem.
    CREATE OBJECT temp732 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp732->main_attri_db_save_srtti( ).
    CREATE OBJECT temp733 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp733->main_attri_reattach( ).
    inv_all( lv_changed ).
    temp85 = boolc( mo_app->mr_shared_a = lr_new ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp85 ).
    temp86 = boolc( mo_app->mr_elem = lr_elem_2 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp86 ).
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
    DATA temp734 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp735 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_changed TYPE string.
    DATA temp184 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp87 TYPE xsdboolean.
    DATA temp736 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp737 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.

    bind_all( ).
    CREATE OBJECT temp734 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp734->main_attri_db_save_srtti( ).
    CREATE OBJECT temp735 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp735->main_attri_db_load( ).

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
    CREATE OBJECT temp184 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_changed = temp184->main_json_stringify( ).
    temp87 = boolc( lv_changed CS `"MR_ELEM_D":7` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp87 ).

    " the draft of that roundtrip brings the integer back, as an integer
    CREATE OBJECT temp736 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp736->main_attri_db_save_srtti( ).
    CREATE OBJECT temp737 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp737->main_attri_db_load( ).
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
    DATA temp185 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp738 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_payloads_1 TYPE i.
    DATA temp739 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lt_rows TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp740 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_payloads_2 TYPE i.
    DATA temp741 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp88 TYPE xsdboolean.
    DATA temp742 LIKE LINE OF lt_rows.
    DATA lr_old LIKE REF TO temp742.
      DATA lr_now TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    bind_all( ).
    CREATE OBJECT temp185 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp185->main_json_stringify( ).

    CREATE OBJECT temp738 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp738->main_attri_db_save_srtti( ).
    lv_payloads_1 = 0.
    LOOP AT mr_attri->* TRANSPORTING NO FIELDS WHERE srtti_data IS NOT INITIAL. "#EC CI_SORTSEQ
      lv_payloads_1 = lv_payloads_1 + 1.
    ENDLOOP.
    CREATE OBJECT temp739 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp739->main_attri_db_load( ).
    lt_rows = mr_attri->*.

    " a second save right away - nothing ran on the app in between
    CREATE OBJECT temp740 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp740->main_attri_db_save_srtti( ).
    lv_payloads_2 = 0.
    LOOP AT mr_attri->* TRANSPORTING NO FIELDS WHERE srtti_data IS NOT INITIAL. "#EC CI_SORTSEQ
      lv_payloads_2 = lv_payloads_2 + 1.
    ENDLOOP.
    CREATE OBJECT temp741 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp741->main_attri_db_load( ).

    " the same payloads, the same rows: names, owners, bindings, client
    " names, kinds - and the same model and data behind them
    temp88 = boolc( lv_payloads_1 > 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp88 ).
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
    DATA temp743 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp744 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lo_late TYPE REF TO ltcl_shp_inner.
    DATA temp745 LIKE REF TO lo_late->mv_inner.
DATA lr_value TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_table TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_changed TYPE string.
    DATA temp186 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp89 TYPE xsdboolean.
    DATA temp746 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp747 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_std LIKE REF TO mo_app->mt_std.
    DATA temp90 TYPE xsdboolean.
    DATA temp91 TYPE xsdboolean.

    bind_all( ).
    CREATE OBJECT temp743 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp743->main_attri_db_save_srtti( ).
    CREATE OBJECT temp744 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp744->main_attri_db_load( ).

    " main( ): the chain grows by one helper that points INTO the app -
    " created after the rows were dissolved, so no row knows it yet
    CREATE OBJECT lo_late TYPE ltcl_shp_inner.
    lo_late->mv_inner  = `late`.
    GET REFERENCE OF mo_app->mt_std INTO lo_late->mr_shared.
    mo_app->mo_inner->mo_deeper->mo_deeper = lo_late.

    " the render binds the helper's value and the table through its
    " reference: the value as its own row, the table as the OWNER's
    GET REFERENCE OF lo_late->mv_inner INTO temp745.
lr_value = bind( temp745 ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MO_DEEPER->MO_DEEPER->MV_INNER`
                                        act = lr_value->name ).
    lr_table = mo_model->main_attri_search( lo_late->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = lr_table->name ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MO_INNER->MO_DEEPER->MO_DEEPER->MR_SHARED->*` )-name_ref ).
    CREATE OBJECT temp186 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_changed = temp186->main_json_stringify( ).
    temp89 = boolc( lv_changed CS `"late"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp89 ).

    " the save keeps the alias an alias: restored in place and from a new
    " instance it points INTO mt_std again, not at a copy
    CREATE OBJECT temp746 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp746->main_attri_db_save_srtti( ).
    CREATE OBJECT temp747 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp747->main_attri_db_load( ).
    inv_all( lv_changed ).
    GET REFERENCE OF mo_app->mt_std INTO lr_std.
    temp90 = boolc( mo_app->mo_inner->mo_deeper->mo_deeper->mr_shared = lr_std ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp90 ).

    roundtrip( ).
    inv_all( lv_changed ).
    GET REFERENCE OF mo_app->mt_std INTO lr_std.
    temp91 = boolc( mo_app->mo_inner->mo_deeper->mo_deeper->mr_shared = lr_std ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp91 ).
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
    DATA temp748 TYPE ltcl_app_struct_alias=>ty_t_row.
    DATA temp749 LIKE LINE OF temp748.
    ms_nested-id      = `n1`.
    CLEAR temp748.
    temp749-col1 = `a`.
    temp749-col2 = 1.
    INSERT temp749 INTO TABLE temp748.
    ms_nested-t_items = temp748.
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
    DATA temp750 TYPE REF TO data.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp751 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp752 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lo_descr TYPE REF TO cl_abap_typedescr.
    DATA lr_struc LIKE REF TO lo_app->ms_nested.
    DATA temp92 TYPE xsdboolean.

    CREATE OBJECT lo_app.
    lo_app->fill( ).
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " the table bound through the alias, as _bind( mr_alias->t_items ) does
    ASSIGN lo_app->mr_alias->* TO <struc>.
    ASSIGN COMPONENT `T_ITEMS` OF STRUCTURE <struc> TO <tab>.
    cl_abap_unit_assert=>assert_subrc( ).
GET REFERENCE OF <tab> INTO temp750.
lr_row = lo_model->main_attri_search( temp750 ).
    lr_row->bind        = abap_true.
    lr_row->name_client = `/T_ITEMS`.

    " the draft roundtrip as the container runs it
    CREATE OBJECT temp751 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp751->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_app.
    CREATE OBJECT temp752 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp752->main_attri_db_load( ).

    " the alias points at the STRUCTURE again, not at its table component
    cl_abap_unit_assert=>assert_bound( act = lo_app->mr_alias
                                       msg = `alias lost across the draft` ).
    lo_descr = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( lo_app->mr_alias ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>kind_struct
                                        act = lo_descr->kind
                                        msg = |alias re-pointed - it derefs to kind { lo_descr->kind } ({ lo_descr->absolute_name })| ).
    GET REFERENCE OF lo_app->ms_nested INTO lr_struc.
    temp92 = boolc( lo_app->mr_alias = lr_struc ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp92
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
    DATA temp753 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp754 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_self LIKE REF TO lo_app->ms_nested-r_val.
    DATA temp93 TYPE xsdboolean.
    DATA lr_struc LIKE REF TO lo_app->ms_nested.
    DATA temp94 TYPE xsdboolean.

    CREATE OBJECT lo_app.
    lo_app->fill( ).
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " the first save of an app that bound nothing yet - the save's own
    " dissolve creates the rows, so the inherited name_ref is still there
    CREATE OBJECT temp753 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp753->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    CREATE OBJECT lo_model EXPORTING attri = lr_attri app = lo_app.
    CREATE OBJECT temp754 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp754->main_attri_db_load( ).

    GET REFERENCE OF lo_app->ms_nested-r_val INTO lr_self.
    cl_abap_unit_assert=>assert_bound( act = lo_app->ms_nested-r_val
                                       msg = `r_val lost across the draft` ).
    temp93 = boolc( lo_app->ms_nested-r_val = lr_self ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp93
                                       msg = `r_val points at itself` ).
    ASSIGN lo_app->ms_nested-r_val->* TO <lv_val>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `payload`
                                        act = <lv_val> ).
    GET REFERENCE OF lo_app->ms_nested INTO lr_struc.
    temp94 = boolc( lo_app->mr_alias = lr_struc ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp94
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
    DATA temp755 TYPE ltcl_app_two_refs=>ty_t_row.
    DATA temp756 LIKE LINE OF temp755.
    CLEAR temp755.
    temp756-col1 = `a`.
    INSERT temp756 INTO TABLE temp755.
    ma_tab = temp755.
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
    DATA temp757 TYPE REF TO data.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp758 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp759 LIKE LINE OF lr_attri->*.
    DATA lr_alias LIKE REF TO temp759.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp760 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lr_tab LIKE REF TO lo_app->ma_tab.
    DATA temp95 TYPE xsdboolean.
    DATA temp96 TYPE xsdboolean.

    CREATE OBJECT lo_app.
    lo_app->fill( ).
    CREATE DATA lr_attri.
    CREATE OBJECT lo_model TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = lr_attri app = lo_app.

    " the table bound through the FIRST reference, as _bind( mr_a->* ) does
    ASSIGN lo_app->mr_a->* TO <tab>.
GET REFERENCE OF <tab> INTO temp757.
lr_row = lo_model->main_attri_search( temp757 ).
    lr_row->bind        = abap_true.
    lr_row->name_client = `/MA_TAB`.

    " every alias names the typed owner, none names the other reference
    CREATE OBJECT temp758 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp758->main_attri_db_save_srtti( ).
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
    CREATE OBJECT temp760 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp760->main_attri_db_load( ).

    GET REFERENCE OF lo_app->ma_tab INTO lr_tab.
    cl_abap_unit_assert=>assert_bound( act = lo_app->mr_a
                                       msg = `mr_a lost across the draft` ).
    temp95 = boolc( lo_app->mr_a = lr_tab ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp95
                                      msg = `mr_a no longer points at ma_tab` ).
    cl_abap_unit_assert=>assert_bound( act = lo_app->mr_b
                                       msg = `mr_b lost across the draft` ).
    temp96 = boolc( lo_app->mr_b = lr_tab ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp96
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
    DATA temp761 TYPE ltcl_app_sub_view=>ty_t_row.
    DATA temp762 LIKE LINE OF temp761.
    CREATE OBJECT lo_sub TYPE ltcl_app_sub_view.
    CLEAR temp761.
    temp762-carrid = `LH`.
    INSERT temp762 INTO TABLE temp761.
    temp762-carrid = `UA`.
    INSERT temp762 INTO TABLE temp761.
    lo_sub->mt_table       = temp761.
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

    DATA temp763 LIKE sy-subrc.
    DATA temp97 TYPE xsdboolean.
    READ TABLE mr_attri->* WITH KEY name = iv_name TRANSPORTING NO FIELDS.
    temp763 = sy-subrc.
    temp97 = boolc( temp763 = 0 ).
    result = temp97.

  ENDMETHOD.

  METHOD rows_under.

    LOOP AT mr_attri->* TRANSPORTING NO FIELDS "#EC CI_SORTSEQ
         WHERE name CP |{ iv_prefix }*|.
      result = result + 1.
    ENDLOOP.

  ENDMETHOD.

  METHOD subapp_binds_under_host.
    DATA temp764 TYPE REF TO ltcl_app_sub_view.
    DATA lo_sub LIKE temp764.
    DATA temp765 LIKE REF TO lo_sub->mt_table.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_json TYPE string.
    DATA temp187 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp98 TYPE xsdboolean.
    DATA temp766 TYPE REF TO /z2ui5/if_ui5_ajs.
    DATA lo_front LIKE temp766.
    DATA temp767 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp768> LIKE LINE OF lo_sub->mt_table.
    DATA temp769 LIKE sy-tabix.

    mo_host->create_sub_app( ).
    mo_model->main_attri_refresh( ).

    " the row is the HOST's - the sub-app is reached through MO_APP, so that
    " is the name the draft saves and the model writes back into
    temp764 ?= mo_host->mo_app.
    lo_sub = temp764.
    GET REFERENCE OF lo_sub->mt_table INTO temp765.
lr_row = mo_model->main_attri_search( temp765 ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_APP->MT_TABLE`
                                        act = lr_row->name ).

    lr_row->bind        = abap_true.
    lr_row->name_client = `/MT_TABLE`.
    CREATE OBJECT temp187 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_json = temp187->main_json_stringify( ).
    temp98 = boolc( lv_json CS `"LH"` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp98
                                      msg = `the sub-app's rows never reached the host's model` ).

    " ...and the way back lands in the sub-app instance, not in a copy
    temp766 ?= /z2ui5/cl_ui5_ajs=>parse( lv_json ).
    lo_front = temp766.
    lo_front->set( iv_path = `/MT_TABLE/1/CARRID`
                   iv_val  = `AA` ).
    CREATE OBJECT temp767 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = mo_model.
    temp767->main_json_to_attri( lo_front ).
    temp769 = sy-tabix.
    READ TABLE lo_sub->mt_table INDEX 1 ASSIGNING <temp768>.
    sy-tabix = temp769.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = `AA`
                                        act = <temp768>-carrid ).

  ENDMETHOD.

  METHOD subapp_created_late_found.

    " roundtrip 1: the host renders and binds its own attribute; no sub-app
    " exists yet, so nothing of it can be in the rows
    DATA temp770 LIKE REF TO mo_host->mv_selectedkey.
DATA lr_key TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    FIELD-SYMBOLS <temp771> LIKE LINE OF mr_attri->*.
    DATA temp772 LIKE sy-tabix.
    GET REFERENCE OF mo_host->mv_selectedkey INTO temp770.
lr_key = mo_model->main_attri_search( temp770 ).
    lr_key->bind        = abap_true.
    lr_key->name_client = `/MV_SELECTEDKEY`.
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = row_exists( `MO_APP->MT_TABLE` ) ).

    " the tab switch creates it, inside the same request
    mo_host->create_sub_app( ).
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_equals( exp = abap_true act = row_exists( `MO_APP->MT_TABLE` ) ).
    " the host's own binding is untouched by the refresh
    temp772 = sy-tabix.
    READ TABLE mr_attri->* WITH KEY name = `MV_SELECTEDKEY` ASSIGNING <temp771>.
    sy-tabix = temp772.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = <temp771>-bind ).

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
    DATA temp773 TYPE REF TO ltcl_app_sub_view.
    DATA lo_live LIKE temp773.
    DATA temp774 LIKE REF TO lo_live->mt_table.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lv_before TYPE string.
    DATA temp188 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp775 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA lv_app_xml TYPE string.
    DATA lv_attri_xml TYPE string.
    DATA temp776 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp777 TYPE REF TO ltcl_app_sub_view.
    DATA lo_back LIKE temp777.
    DATA temp778 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    mo_host->create_sub_app( ).
    temp773 ?= mo_host->mo_app.
    lo_live = temp773.
    GET REFERENCE OF lo_live->mt_table INTO temp774.
lr_row = mo_model->main_attri_search( temp774 ).
    lr_row->bind        = abap_true.
    lr_row->name_client = `/MT_TABLE`.
    CREATE OBJECT temp188 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    lv_before = temp188->main_json_stringify( ).

    " the draft as the container writes and reads it
    CREATE OBJECT temp775 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp775->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( mo_host ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( mr_attri->* ).
    CLEAR mo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = mo_host ).
    CREATE DATA mr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = mr_attri->* ).
    CREATE OBJECT mo_model EXPORTING attri = mr_attri app = mo_host.
    CREATE OBJECT temp776 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = mo_model.
    temp776->main_attri_db_load( ).

    " the builder is not serializable and does not come back - and its
    " absence took nothing with it
    cl_abap_unit_assert=>assert_not_bound( act = mo_host->mo_main_page
                                           msg = `a view builder came back from a draft` ).
    " the sub-app did come back, as its own class, with its data
    cl_abap_unit_assert=>assert_bound( act = mo_host->mo_app
                                       msg = `the sub-app was lost across the draft` ).
    temp777 ?= mo_host->mo_app.
    lo_back = temp777.
    cl_abap_unit_assert=>assert_not_bound( act = lo_back->mo_parent_page
                                           msg = `the sub-app's page reference came back` ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_back->mt_table ) ).
    CREATE OBJECT temp778 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = mo_model.
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp778->main_json_stringify( ) ).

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

    DATA temp779 TYPE /z2ui5/if_ui5_types=>ty_s_bind_config.
    CLEAR temp779.
    temp779-path_only = abap_true.
    result = mo_bind->main( val    = ir_val
                            config = temp779 ).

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

    DATA temp780 LIKE REF TO mo_app->mv_own.
    DATA temp781 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    DATA temp782 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    DATA temp783 LIKE REF TO mo_app->mv_own.
    GET REFERENCE OF mo_app->mv_own INTO temp780.
cl_abap_unit_assert=>assert_equals( exp = `/MV_OWN`
                                        act = bind( temp780 ) ).
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp781.
cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( temp781 ) ).
    " a second bind finds the row the first one created
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp782.
cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( temp782 ) ).
    " and the class attribute keeps its path
    GET REFERENCE OF mo_app->mv_own INTO temp783.
cl_abap_unit_assert=>assert_equals( exp = `/MV_OWN`
                                        act = bind( temp783 ) ).

  ENDMETHOD.

  METHOD class_attribute_stays_lean.

    " the app implements three interfaces - none of their attributes is
    " dissolved while nothing binds one
    DATA temp784 LIKE REF TO mo_app->mv_own.
    GET REFERENCE OF mo_app->mv_own INTO temp784.
bind( temp784 ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = intf_rows( ) ).

  ENDMETHOD.

  METHOD intf_reference_bound.

    " a reference typed with the interface, no alias: the class of the
    " object behind it declares nothing of its own
    DATA temp785 LIKE REF TO mo_app->mi_state->mv_intf.
    DATA temp786 LIKE REF TO mo_app->mo_state->lif_intf_attr~mv_intf.
    GET REFERENCE OF mo_app->mi_state->mv_intf INTO temp785.
cl_abap_unit_assert=>assert_equals( exp = `/MI_STATE/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( temp785 ) ).
    " an object reference, its interface attribute spelled out
    GET REFERENCE OF mo_app->mo_state->lif_intf_attr~mv_intf INTO temp786.
cl_abap_unit_assert=>assert_equals( exp = `/MO_STATE/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( temp786 ) ).

  ENDMETHOD.

  METHOD intf_struct_and_table.

    DATA temp787 LIKE REF TO mo_app->lif_intf_attr~ms_intf-name.
    DATA temp788 LIKE REF TO mo_app->lif_intf_attr~mt_intf.
    DATA temp99 TYPE xsdboolean.
    DATA temp17 LIKE sy-subrc.
    GET REFERENCE OF mo_app->lif_intf_attr~ms_intf-name INTO temp787.
cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MS_INTF/NAME`
                                        act = bind( temp787 ) ).
    GET REFERENCE OF mo_app->lif_intf_attr~mt_intf INTO temp788.
cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MT_INTF`
                                        act = bind( temp788 ) ).
    " a constant of the interface is no row
    READ TABLE mo_cont->mt_attri->* WITH KEY name = `LIF_INTF_ATTR~C_CONST` TRANSPORTING NO FIELDS.
    temp17 = sy-subrc.
    temp99 = boolc( temp17 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp99 ).

  ENDMETHOD.

  METHOD intf_model_out_and_back.
    DATA temp789 TYPE lif_intf_attr=>ty_t_row.
    DATA temp790 LIKE LINE OF temp789.
    DATA temp791 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    DATA temp792 LIKE REF TO mo_app->lif_intf_attr~mt_intf.
    DATA temp793 LIKE REF TO mo_app->mi_state->mv_intf.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp189 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp794 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    FIELD-SYMBOLS <temp795> LIKE LINE OF mo_app->lif_intf_attr~mt_intf.
    DATA temp796 LIKE sy-tabix.
    FIELD-SYMBOLS <temp797> LIKE LINE OF mo_app->lif_intf_attr~mt_intf.
    DATA temp798 LIKE sy-tabix.

    mo_app->lif_intf_attr~mv_intf = `out`.
    CLEAR temp789.
    temp790-name = `A`.
    temp790-qty = 1.
    INSERT temp790 INTO TABLE temp789.
    temp790-name = `B`.
    temp790-qty = 2.
    INSERT temp790 INTO TABLE temp789.
    mo_app->lif_intf_attr~mt_intf = temp789.
    mo_app->mi_state->mv_intf = `ref-out`.
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp791.
bind( temp791 ).
    GET REFERENCE OF mo_app->lif_intf_attr~mt_intf INTO temp792.
bind( temp792 ).
    GET REFERENCE OF mo_app->mi_state->mv_intf INTO temp793.
bind( temp793 ).

    CREATE OBJECT temp189 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = model( ).
    li_doc = /z2ui5/cl_ui5_ajs=>parse( temp189->main_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `out`
                                        act = li_doc->get_string( `/LIF_INTF_ATTR~MV_INTF` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = li_doc->get_string( `/LIF_INTF_ATTR~MT_INTF/2/NAME` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `ref-out`
                                        act = li_doc->get_string( `/MI_STATE/LIF_INTF_ATTR~MV_INTF` ) ).

    " back in: a whole value, a row delta and a value behind the reference
    CREATE OBJECT temp794 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = model( ).
    temp794->main_json_to_attri( /z2ui5/cl_ui5_ajs=>parse(
        `{"LIF_INTF_ATTR~MV_INTF":"in","LIF_INTF_ATTR~MT_INTF":{"__delta":{"1":{"QTY":7}}},` &&
        `"MI_STATE":{"LIF_INTF_ATTR~MV_INTF":"ref-in"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `in`
                                                                         act = mo_app->lif_intf_attr~mv_intf ).
    temp796 = sy-tabix.
    READ TABLE mo_app->lif_intf_attr~mt_intf INDEX 2 ASSIGNING <temp795>.
    sy-tabix = temp796.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = <temp795>-qty ).
    temp798 = sy-tabix.
    READ TABLE mo_app->lif_intf_attr~mt_intf INDEX 1 ASSIGNING <temp797>.
    sy-tabix = temp798.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = <temp797>-qty ).
    cl_abap_unit_assert=>assert_equals( exp = `ref-in`
                                        act = mo_app->mi_state->mv_intf ).

  ENDMETHOD.

  METHOD intf_namespaced_level.
    DATA temp799 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    FIELD-SYMBOLS <temp800> LIKE LINE OF mo_cont->mt_attri->*.
    DATA temp801 LIKE sy-tabix.
    DATA temp802 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp803 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.

    " a namespaced interface - `/NS/IF~ATTR`, no local interface can be
    " named so - becomes a level of the model like every namespace
    " (z2ui5_cl_ui5_srv_bind=>get_client_name, ltcl_01_path): the row is
    " given that client name, and the value travels out and back under it
    mo_app->lif_intf_attr~mv_intf = `out`.
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp799.
bind( temp799 ).
    temp801 = sy-tabix.
    READ TABLE mo_cont->mt_attri->* WITH KEY name = `LIF_INTF_ATTR~MV_INTF` ASSIGNING <temp800>.
    sy-tabix = temp801.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    <temp800>-name_client = `/NS/LIF_INTF_ATTR~MV_INTF`.

    CREATE OBJECT temp802 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = model( ).
    cl_abap_unit_assert=>assert_equals( exp = `{"NS":{"LIF_INTF_ATTR~MV_INTF":"out"}}`
                                        act = temp802->main_json_stringify( ) ).

    CREATE OBJECT temp803 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = model( ).
    temp803->main_json_to_attri( /z2ui5/cl_ui5_ajs=>parse( `{"NS":{"LIF_INTF_ATTR~MV_INTF":"in"}}` ) ).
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
    DATA temp804 LIKE REF TO mo_app->lif_intf_alias~mv_shared.
DATA lv_path TYPE string.
    DATA temp805 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    DATA temp806 LIKE REF TO mo_app->lif_intf_alias~mv_shared.
    DATA lv_alias_row TYPE abap_bool.
    DATA temp190 LIKE sy-subrc.
    DATA temp100 TYPE xsdboolean.
    DATA lv_intf_row TYPE abap_bool.
    DATA temp191 LIKE sy-subrc.
    DATA temp101 TYPE xsdboolean.
    DATA lr_alias TYPE REF TO string.
    DATA lv_member TYPE string.
    DATA li_doc TYPE REF TO /z2ui5/cl_ui5_ajs.
    DATA temp192 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp807 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    GET REFERENCE OF mo_app->lif_intf_alias~mv_shared INTO temp804.
lv_path = bind( temp804 ).
    cl_abap_unit_assert=>assert_equals( exp = lv_path
                                        act = bind( alias_ref( ) ) ).
    " with the interface rows on (another interface attribute was looked
    " for), still the same row
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp805.
bind( temp805 ).
    GET REFERENCE OF mo_app->lif_intf_alias~mv_shared INTO temp806.
cl_abap_unit_assert=>assert_equals( exp = lv_path
                                        act = bind( temp806 ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_path
                                        act = bind( alias_ref( ) ) ).
    READ TABLE mo_cont->mt_attri->* WITH KEY name = `MV_SHARED` TRANSPORTING NO FIELDS.
    temp190 = sy-subrc.
    temp100 = boolc( temp190 = 0 ).
    lv_alias_row = temp100.
    READ TABLE mo_cont->mt_attri->* WITH KEY name = `LIF_INTF_ALIAS~MV_SHARED` TRANSPORTING NO FIELDS.
    temp191 = sy-subrc.
    temp101 = boolc( temp191 = 0 ).
    lv_intf_row = temp101.
    cl_abap_unit_assert=>assert_differs( exp = lv_alias_row
                                         act = lv_intf_row ).

    " written once, out and back
    lr_alias = alias_ref( ).
    lr_alias->* = `out`.
    lv_member = substring( val = lv_path
                                 off = 1 ).
    CREATE OBJECT temp192 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = model( ).
    li_doc = /z2ui5/cl_ui5_ajs=>parse( temp192->main_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( li_doc->members( `/` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `out`
                                        act = li_doc->get_string( lv_path ) ).
    CREATE OBJECT temp807 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = model( ).
    temp807->main_json_to_attri( /z2ui5/cl_ui5_ajs=>parse( |\{"{ lv_member }":"in"\}| ) ).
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
    DATA temp808 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    DATA temp809 TYPE abap_attrdescr_tab.
    DATA temp810 LIKE LINE OF temp809.
    DATA lt_descr LIKE temp809.
    DATA temp1 TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp102 TYPE xsdboolean.
    DATA temp18 LIKE sy-subrc.
    DATA temp103 TYPE xsdboolean.
    DATA temp19 LIKE sy-subrc.
    CLEAR temp808.
    temp808-name = `MV_SHARED`.
    INSERT temp808 INTO TABLE lt_result.
    CLEAR temp809.
    temp810-name = `LIF_INTF_ALIAS~MV_SHARED`.
    temp810-visibility = /z2ui5/cl_ui5_util_context=>cv_objectdescr_public.
    temp810-is_interface = abap_true.
    INSERT temp810 INTO TABLE temp809.
    temp810-name = `LIF_INTF_ATTR~MV_INTF`.
    temp810-visibility = /z2ui5/cl_ui5_util_context=>cv_objectdescr_public.
    temp810-is_interface = abap_true.
    INSERT temp810 INTO TABLE temp809.
    lt_descr = temp809.

    temp1 = model( ).
    temp1->diss_oref_intf( EXPORTING it_attri  = lt_descr
                                        iv_prefix = ``
                                        iv_parent = ``
                              CHANGING  ct_result = lt_result ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_result ) ).
    READ TABLE lt_result WITH KEY name = `LIF_INTF_ALIAS~MV_SHARED` TRANSPORTING NO FIELDS.
    temp18 = sy-subrc.
    temp102 = boolc( temp18 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false act = temp102 ).
    READ TABLE lt_result WITH KEY name = `LIF_INTF_ATTR~MV_INTF` TRANSPORTING NO FIELDS.
    temp19 = sy-subrc.
    temp103 = boolc( temp19 = 0 ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp103 ).

  ENDMETHOD.

  METHOD intf_survives_refresh.

    DATA temp811 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    FIELD-SYMBOLS <temp812> LIKE LINE OF mo_cont->mt_attri->*.
    DATA temp813 LIKE sy-tabix.
    DATA temp814 LIKE REF TO mo_app->lif_intf_attr~mv_intf.
DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp811.
bind( temp811 ).

    " the next roundtrip: a fresh model instance over the draft's rows,
    " rebuilt - the bound interface row is found again, bound
    lo_model = model( ).
    lo_model->main_attri_refresh( ).
    temp813 = sy-tabix.
    READ TABLE mo_cont->mt_attri->* WITH KEY name = `LIF_INTF_ATTR~MV_INTF` ASSIGNING <temp812>.
    sy-tabix = temp813.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = <temp812>-bind ).
    GET REFERENCE OF mo_app->lif_intf_attr~mv_intf INTO temp814.
lr_row = lo_model->main_attri_search( temp814 ).
    cl_abap_unit_assert=>assert_equals( exp = `LIF_INTF_ATTR~MV_INTF`
                                        act = lr_row->name ).

  ENDMETHOD.

  METHOD intf_dref_save_load.

    FIELD-SYMBOLS <tab> TYPE lif_intf_attr=>ty_t_row.
    DATA temp815 TYPE lif_intf_attr=>ty_s_row.
    DATA temp816 LIKE REF TO <tab>.
    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA lv_before TYPE string.
    DATA temp193 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA temp817 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp818 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp819 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.

    " CREATE DATA ... LIKE, not NEW: the downport writes the NEW of a type
    " of a local interface as CREATE OBJECT ... TYPE lif_intf_attr, and the
    " transpiled runtime refuses CREATE DATA ... TYPE lif_intf_attr=>ty_t_row
    CREATE DATA mo_app->lif_intf_attr~mr_intf LIKE mo_app->lif_intf_attr~mt_intf.
    ASSIGN mo_app->lif_intf_attr~mr_intf->* TO <tab>.
    CLEAR temp815.
    temp815-name = `R`.
    temp815-qty = 3.
    INSERT temp815 INTO TABLE <tab>.
    GET REFERENCE OF <tab> INTO temp816.
cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MR_INTF/*`
                                        act = bind( temp816 ) ).

    " the draft: the data reference is detached and its payload written,
    " the load puts it back - by the row's name, `~` and all
    lo_model = model( ).
    CREATE OBJECT temp193 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = lo_model.
    lv_before = temp193->main_json_stringify( ).
    CREATE OBJECT temp817 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp817->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->lif_intf_attr~mr_intf ).
    CREATE OBJECT temp818 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = lo_model.
    temp818->main_attri_db_load( ).
    cl_abap_unit_assert=>assert_bound( mo_app->lif_intf_attr~mr_intf ).
    CREATE OBJECT temp819 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = model( ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = temp819->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD no_attribute_still_refused.

    DATA lv_local TYPE string.
        DATA temp820 LIKE REF TO lv_local.
        DATA lx TYPE REF TO /z2ui5/cx_ui5_util_error.
        DATA temp104 TYPE xsdboolean.

    TRY.
        GET REFERENCE OF lv_local INTO temp820.
bind( temp820 ).
        cl_abap_unit_assert=>fail( `a local variable is no attribute` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        temp104 = boolc( lx->get_text( ) CS `BINDING_ERROR` ).
        cl_abap_unit_assert=>assert_equals( exp = abap_true act = temp104
                                          msg = lx->get_text( ) ).
    ENDTRY.

  ENDMETHOD.

ENDCLASS.
