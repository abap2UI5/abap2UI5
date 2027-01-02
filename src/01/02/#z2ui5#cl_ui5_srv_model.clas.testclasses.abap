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
    TYPES ty_t_nodes TYPE STANDARD TABLE OF ty_s_node WITH EMPTY KEY.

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
    TYPES ty_t_tree TYPE STANDARD TABLE OF ty_s_root WITH EMPTY KEY.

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
    TYPES ty_t_pos TYPE STANDARD TABLE OF ty_s_pos WITH EMPTY KEY.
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
    TYPES ty_t_tab TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.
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
    LOOP AT mt_grp_sorted REFERENCE INTO DATA(lr_row).
      result = |{ result } { lr_row->name }|.
    ENDLOOP.
    result = condense( result ).
  ENDMETHOD.

  METHOD grp_hashed_names.
    LOOP AT mt_grp_hashed REFERENCE INTO DATA(lr_row).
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
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.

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
    TYPES ty_t_form TYPE STANDARD TABLE OF ty_s_form WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_s_line,
        id     TYPE i,
        s_form TYPE ty_s_form,
      END OF ty_s_line.
    TYPES ty_t_line TYPE STANDARD TABLE OF ty_s_line WITH EMPTY KEY.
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
    TYPES ty_t_refs TYPE STANDARD TABLE OF REF TO ty_s_row WITH EMPTY KEY.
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
    TYPES ty_t_wide TYPE STANDARD TABLE OF ty_s_wide WITH EMPTY KEY.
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
    TYPES ty_t_code TYPE STANDARD TABLE OF ty_s_code WITH EMPTY KEY.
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
    TYPES ty_t_leaf TYPE STANDARD TABLE OF ty_s_leaf WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_s_mid,
        name   TYPE string,
        t_leaf TYPE ty_t_leaf,
      END OF ty_s_mid.
    TYPES ty_t_mid TYPE STANDARD TABLE OF ty_s_mid WITH EMPTY KEY.
    TYPES:
      BEGIN OF ty_s_top,
        id    TYPE string,
        t_mid TYPE ty_t_mid,
      END OF ty_s_top.
    TYPES ty_t_top TYPE STANDARD TABLE OF ty_s_top WITH EMPTY KEY.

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
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.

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
    TYPES ty_t_row    TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.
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
    TYPES ty_t_nested TYPE STANDARD TABLE OF ty_s_nested WITH EMPTY KEY.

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
    TYPES ty_t_row_ref TYPE STANDARD TABLE OF ty_s_row_ref WITH EMPTY KEY.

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
    DATA mt_apps TYPE STANDARD TABLE OF REF TO ltcl_shp_inner WITH EMPTY KEY.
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
    result = REF #( mv_protected ).
  ENDMETHOD.

  METHOD fill.

    FIELD-SYMBOLS <tab>   TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row>   TYPE any.
    FIELD-SYMBOLS <elem>  TYPE any.
    DATA ls_sel TYPE ty_s_row_sel.

    mv_string = `text`.
    mv_int    = 42.
    mv_packed = '1234.56'.
    mv_date   = '20240115'.
    mv_time   = '123045'.
    mv_bool   = abap_true.
    mv_xstr   = 'DEADBEEF'.

    ms_flat = VALUE #( col1 = `flat` col2 = 1 ).
    ms_deep-v1          = `v1`.
    ms_deep-l1-v2       = `v2`.
    ms_deep-l1-l2-v3    = `v3`.
    ms_deep-l1-l2-l3-v4 = abap_true.

    mt_std     = VALUE #( ( col1 = `a` col2 = 1 ) ( col1 = `b` col2 = 2 ) ).
    mt_sorted  = VALUE #( ( col1 = `x` col2 = 9 ) ( col1 = `y` col2 = 8 ) ).
    mt_strings = VALUE #( ( `one` ) ( `two` ) ).
    mt_nested  = VALUE #( ( id = `n1` t_items = VALUE #( ( col1 = `n1a` col2 = 1 ) ) )
                          ( id = `n2` t_items = VALUE #( ( col1 = `n2a` col2 = 2 ) ( col1 = `n2b` col2 = 3 ) ) ) ).

    CREATE DATA mr_typed_tab.
    mr_typed_tab->* = VALUE #( ( col1 = `typed` col2 = 7 ) ).
    CREATE DATA mr_typed_struc.
    mr_typed_struc->* = VALUE #( col1 = `typed-struc` col2 = 8 ).
    CREATE DATA mr_typed_elem.
    mr_typed_elem->* = `typed-elem`.

    " the anonymous line type of a runtime-built table: the components of a
    " known structure plus a field that exists in NO dictionary (SELKZ in
    " the samples)
    DATA(lo_line) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_data( ms_flat ) ).
    DATA(lt_comp) = lo_line->get_components( ).
    " c LENGTH 1, not abap_bool: a type-pool type carries a full absolute
    " name (\TYPE-POOL=ABAP\TYPE=ABAP_BOOL) that S-RTTI resolves by name -
    " fine on a system, unknown to the NodeJS runtime, which only answers
    " for the built-in types by their anonymous names
    DATA lv_flag TYPE c LENGTH 1.
    INSERT VALUE #( name = `SELKZ`
                    type = CAST #( cl_abap_datadescr=>describe_by_data( lv_flag ) ) ) INTO TABLE lt_comp.
    DATA(lo_struc) = cl_abap_structdescr=>create( lt_comp ).
    DATA(lo_tab)   = cl_abap_tabledescr=>create( p_line_type  = lo_struc
                                                 p_table_kind = cl_abap_tabledescr=>tablekind_std ).

    CREATE DATA mr_handle_tab TYPE HANDLE lo_tab.
    ASSIGN mr_handle_tab->* TO <tab>.
    ls_sel = VALUE #( col1 = `handle-row-1` selkz = abap_true ).
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    ls_sel = VALUE #( col1 = `handle-row-2` ).
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.

    CREATE DATA mr_handle_struc TYPE HANDLE lo_struc.
    ASSIGN mr_handle_struc->* TO <row>.
    ls_sel = VALUE #( col1 = `handle-struc` ).
    MOVE-CORRESPONDING ls_sel TO <row>.

    CREATE DATA mr_elem TYPE string.
    ASSIGN mr_elem->* TO <elem>.
    <elem> = `elem`.

    mr_alias_struc = REF #( ms_flat ).
    mr_alias_tab   = REF #( mt_std ).

    " one data object, three references - two here, one in the helper
    CREATE DATA mr_shared_a TYPE HANDLE lo_tab.
    ASSIGN mr_shared_a->* TO <tab>.
    ls_sel = VALUE #( col1 = `shared` ).
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    mr_shared_b = mr_shared_a.

    mo_inner = NEW #( ).
    mo_inner->mv_inner  = `inner`.
    mo_inner->mt_own    = VALUE #( ( col1 = `own` col2 = 5 ) ).
    mo_inner->mr_shared = mr_shared_a.
    mo_inner->mo_deeper = NEW #( ).
    mo_inner->mo_deeper->mv_inner = `deeper`.

    mo_inner_2 = NEW #( ).
    mo_inner_2->mv_inner  = `inner-2`.
    mo_inner_2->mr_shared = REF #( mt_std ).

    mo_dead = NEW #( ).
    mo_dead->mv_text = `dead`.

    mt_comp = lt_comp.

    " a structure that exists at runtime only, with a table inside
    DATA lt_nested_comp TYPE abap_component_tab.
    INSERT VALUE #( name = `ID`
                    type = CAST #( cl_abap_datadescr=>describe_by_data( mv_string ) ) ) INTO TABLE lt_nested_comp.
    INSERT VALUE #( name = `T_ITEMS`
                    type = CAST #( cl_abap_datadescr=>describe_by_data( mt_std ) ) ) INTO TABLE lt_nested_comp.
    " a variable as the handle: a method call in this position is a syntax
    " error on a system ("No method can be specified in the current
    " position") and a parser_error of abaplint; the transpiler runs it
    DATA(lo_nested) = cl_abap_structdescr=>create( lt_nested_comp ).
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
    ms_with_oref-o_obj = NEW #( ).
    ms_with_oref-o_obj->mv_inner = `in-struc`.

    ms_with_dref-text = `with-dref`.
    CREATE DATA ms_with_dref-r_tab TYPE HANDLE lo_tab.
    ASSIGN ms_with_dref-r_tab->* TO <tab>.
    ls_sel = VALUE #( col1 = `in-struc-tab` ).
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.

    INSERT INITIAL LINE INTO TABLE mt_rows_ref ASSIGNING FIELD-SYMBOL(<row_ref>).
    <row_ref>-id = `r1`.
    CREATE DATA <row_ref>-r_elem.
    <row_ref>-r_elem->* = `cell-ref`.
    <row_ref>-o_obj = NEW #( ).
    <row_ref>-o_obj->mv_inner = `cell-obj`.

    mv_protected = `protected`.
    mo_hidden = NEW #( ).

    INSERT NEW ltcl_shp_inner( ) INTO TABLE mt_apps.
    mt_apps[ 1 ]->mv_inner = `in-table`.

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
    DATA(lo_line) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_data( ls_line ) ).
    DATA(lt_comp) = lo_line->get_components( ).
    INSERT VALUE #( name = `SELKZ`
                    type = CAST #( cl_abap_datadescr=>describe_by_data( lv_selkz ) ) ) INTO TABLE lt_comp.
    DATA(lo_tab) = cl_abap_tabledescr=>create( p_line_type  = cl_abap_structdescr=>create( lt_comp )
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
    DATA(lo_line) = CAST cl_abap_structdescr( cl_abap_typedescr=>describe_by_data( ls_line ) ).
    DATA(lt_comp) = lo_line->get_components( ).
    INSERT VALUE #( name = `SELKZ`
                    type = CAST #( cl_abap_datadescr=>describe_by_data( lv_selkz ) ) ) INTO TABLE lt_comp.
    DATA(lo_tab) = cl_abap_tabledescr=>create( p_line_type  = cl_abap_structdescr=>create( lt_comp )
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
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.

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
    rv_keep = xsdbool( is_node-type <> /z2ui5/if_ui5_ajs_types=>node_type-string OR is_node-value IS NOT INITIAL ).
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

    mo_app = NEW #( ).
    mo_app->fill( ).
    CREATE DATA mr_attri.
    model_renew( ).

  ENDMETHOD.

  METHOD model_renew.

    mo_model = NEW #( attri = mr_attri
                      app   = mo_app ).

  ENDMETHOD.

  METHOD bind.

    result = mo_model->main_attri_search( ir_val ).
    result->bind = abap_true.
    " a path the ajson writer accepts: no `-` and no `->` inside a segment
    DATA(lv_path) = result->name.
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
    IF NOT line_exists( mt_bound[ table_line = result->name ] ).
      INSERT result->name INTO TABLE mt_bound.
    ENDIF.

  ENDMETHOD.

  METHOD bind_all.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.

    CLEAR mt_bound.

    " S01
    bind( REF #( mo_app->mv_string ) ).
    bind( REF #( mo_app->mv_int ) ).
    bind( REF #( mo_app->mv_packed ) ).
    bind( REF #( mo_app->mv_date ) ).
    bind( REF #( mo_app->mv_time ) ).
    bind( REF #( mo_app->mv_bool ) ).
    bind( REF #( mo_app->mv_markup ) ).
    " S02/S03 - the structure and a leaf four levels down
    bind( REF #( mo_app->ms_flat ) ).
    bind( REF #( mo_app->ms_deep-l1-l2-l3-v4 ) ).
    " S04-S07
    bind( REF #( mo_app->mt_std ) ).
    bind( REF #( mo_app->mt_sorted ) ).
    bind( REF #( mo_app->mt_strings ) ).
    bind( REF #( mo_app->mt_nested ) ).
    " S08 - the dereferenced data, exactly what _bind( <fs> ) hands over
    bind( mo_app->mr_typed_tab ).
    bind( REF #( mo_app->mr_typed_struc->col1 ) ).
    bind( mo_app->mr_typed_elem ).
    " S09/S10
    bind( mo_app->mr_handle_tab ).
    bind( mo_model->attri_get_val_ref( `MR_HANDLE_STRUC->COL1` ) ).
    bind( mo_app->mr_elem ).
    " S12 - the shared table through the helper's reference
    bind( mo_app->mo_inner->mr_shared ).
    " S14 - data inside the helper and its chain
    bind( REF #( mo_app->mo_inner->mv_inner ) ).
    bind( REF #( mo_app->mo_inner->mt_own ) ).
    bind( REF #( mo_app->mo_inner->mo_deeper->mv_inner ) ).
    " S26 - the table inside the anonymous structure
    bind( mo_model->attri_get_val_ref( `MR_HANDLE_NESTED->T_ITEMS` ) ).
    " S27 - the typed table, reached through the second helper's reference
    bind( REF #( mo_app->mo_inner_2->mv_inner ) ).
    " S19/S20 - through the component
    bind( REF #( mo_app->ms_with_oref-o_obj->mv_inner ) ).
    ASSIGN mo_app->ms_with_dref-r_tab->* TO <tab>.
    bind( REF #( <tab> ) ).
    " S31/S32 - the shared structure and the shared value, each through a
    " reference that does not own it
    bind( mo_model->attri_get_val_ref( `MR_SHARED_STRUC_A->ID` ) ).
    bind( mo_app->mr_shared_elem_a ).

  ENDMETHOD.

  METHOD roundtrip.

    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).

    " the container serializes itself with the app AND mt_attri inside -
    " o_typedescr is a REF TO cl_abap_typedescr and does not survive this,
    " which is the state every restore starts from
    DATA(lv_app_xml)   = /z2ui5/cl_ui5_util_context=>xml_stringify( mo_app ).
    DATA(lv_attri_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( mr_attri->* ).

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
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).

  ENDMETHOD.

  METHOD row.

    " no chained dereference of a functional method call - 7.50 rejects
    " `row_ref( ... )->*`, the reference needs its own variable first
    DATA(lr_row) = row_ref( iv_name ).
    result = lr_row->*.

  ENDMETHOD.

  METHOD row_ref.

    ASSIGN mr_attri->*[ name = iv_name ] TO FIELD-SYMBOL(<attri>).
    IF <attri> IS NOT ASSIGNED.
      cl_abap_unit_assert=>fail( |no row { iv_name }| ).
      RETURN.
    ENDIF.
    result = REF #( <attri> ).

  ENDMETHOD.

  METHOD row_exists.

    result = xsdbool( line_exists( mr_attri->*[ name = iv_name ] ) ).

  ENDMETHOD.

  METHOD inv_types_known.

    " I1 - every row knows its type across the draft: the absolute name
    " travels as a string on the row (the search prefilters by it), while
    " the descriptor object is rebuilt only where the restore parses a
    " payload. A row without a name is a legacy draft (no TYPE_NAME
    " component) - not a state a roundtrip may produce
    LOOP AT mr_attri->* REFERENCE INTO DATA(lr_attri).
      cl_abap_unit_assert=>assert_not_initial( act = lr_attri->type_name
                                               msg = |I1: no type name on { lr_attri->name }| ).
      cl_abap_unit_assert=>assert_not_initial( act = lr_attri->type_kind
                                               msg = |I1: no type kind on { lr_attri->name }| ).
    ENDLOOP.
    " ...and the payload rows carry their descriptor again
    LOOP AT mt_bound INTO DATA(lv_name).
      DATA(ls_row) = row( lv_name ).
      IF ls_row-name_parent IS INITIAL OR ls_row-name_ref IS NOT INITIAL.
        CONTINUE.
      ENDIF.
      DATA(ls_parent) = row( ls_row-name_parent ).
      IF ls_parent-type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
        CONTINUE.
      ENDIF.
      cl_abap_unit_assert=>assert_bound( act = ls_parent-o_typedescr
                                         msg = |I1: no descriptor on the restored { ls_parent-name }| ).
    ENDLOOP.

  ENDMETHOD.

  METHOD inv_rows_reachable.

    " I3 - every row names data that exists on the instance
    LOOP AT mr_attri->* REFERENCE INTO DATA(lr_attri).
      IF lr_attri->name CP `MO_DEAD->*`.
        CONTINUE.
      ENDIF.
      TRY.
          DATA(lr_ref) = mo_model->attri_get_val_ref( lr_attri->name ).
          cl_abap_unit_assert=>assert_bound( act = lr_ref
                                             msg = |I3: { lr_attri->name } not reachable| ).
        CATCH cx_root.
          cl_abap_unit_assert=>fail( |I3: { lr_attri->name } not reachable| ).
      ENDTRY.
    ENDLOOP.

  ENDMETHOD.

  METHOD inv_identity_shared.

    " I4 - references that shared a data object share ONE again (identity,
    " not content: the sample toasts compare content and would miss a copy)
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_shared_a
                                       msg = `I4: mr_shared_a lost` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mr_shared_a = mo_app->mr_shared_b )
                                      msg = `I4: mr_shared_a and mr_shared_b are two objects now` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mr_shared_a = mo_app->mo_inner->mr_shared )
                                      msg = `I4: the helper's mr_shared is a copy` ).
    " ...two helpers stay two objects (334)...
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mo_inner <> mo_app->mo_inner_2 )
                                      msg = `I4: the two helpers collapsed into one object` ).
    " ...and the aliases point INTO their owner again, the one inside the
    " second helper included (347)
    DATA(lr_flat) = REF #( mo_app->ms_flat ).
    DATA(lr_std)  = REF #( mo_app->mt_std ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mr_alias_struc = lr_flat )
                                      msg = `I4: mr_alias_struc detached from ms_flat` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mr_alias_tab = lr_std )
                                      msg = `I4: mr_alias_tab detached from mt_std` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mo_inner_2->mr_shared = lr_std )
                                      msg = `I4: the helper's alias of mt_std is a copy` ).
    " ...and an anonymous STRUCTURE and an anonymous elementary value are
    " shared like the anonymous table (S31, S32)
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_shared_struc_a
                                       msg = `I4: mr_shared_struc_a lost` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mr_shared_struc_a = mo_app->mr_shared_struc_b )
                                      msg = `I4: mr_shared_struc_a and mr_shared_struc_b are two objects now` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mr_shared_struc_a = mo_app->mo_inner->mo_deeper->mr_shared )
                                      msg = `I4: the helper's reference at the shared structure is a copy` ).
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_shared_elem_a
                                       msg = `I4: mr_shared_elem_a lost` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mr_shared_elem_a = mo_app->mr_shared_elem_b )
                                      msg = `I4: mr_shared_elem_a and mr_shared_elem_b are two objects now` ).

  ENDMETHOD.

  METHOD inv_search_finds_bound.

    " I5 - the binding search answers with the same row for every bound
    " attribute, on the instance as it is NOW
    LOOP AT mt_bound INTO DATA(lv_name).
      DATA(lr_ref) = mo_model->attri_get_val_ref( lv_name ).
      DATA(lr_attri) = mo_model->main_attri_search( lr_ref ).
      cl_abap_unit_assert=>assert_equals( act = lr_attri->name
                                          exp = lv_name
                                          msg = |I5: { lv_name } found as { lr_attri->name }| ).
    ENDLOOP.

  ENDMETHOD.

  METHOD inv_json_unchanged.

    " I2/I6 - the model the next render ships is the model before the save
    DATA(lv_after) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_equals( act = lv_after
                                        exp = iv_before
                                        msg = `I2: the model changed across the draft` ).
    LOOP AT mt_bound INTO DATA(lv_name).
      DATA(lv_key) = substring( val = row( lv_name )-name_client
                                off = 1 ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( lv_after CS |"{ lv_key }"| )
                                        msg = |I6: { lv_name } missing from the model| ).
    ENDLOOP.

  ENDMETHOD.

  METHOD inv_srtti_cleared.

    " I8 - a successful restore leaves no payload behind
    LOOP AT mr_attri->* REFERENCE INTO DATA(lr_attri) "#EC CI_SORTSEQ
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

    mo_model->main_attri_refresh( ).

    DATA(lt_expected) = VALUE string_table(
        ( `MV_STRING` ) ( `MV_PACKED` ) ( `MV_XSTR` ) ( `MV_MARKUP` )
        ( `MS_FLAT` ) ( `MS_FLAT-COL1` )
        ( `MS_DEEP` ) ( `MS_DEEP-L1` ) ( `MS_DEEP-L1-L2` ) ( `MS_DEEP-L1-L2-L3` ) ( `MS_DEEP-L1-L2-L3-V4` )
        ( `MT_STD` ) ( `MT_SORTED` ) ( `MT_STRINGS` ) ( `MT_NESTED` )
        ( `MR_TYPED_TAB` ) ( `MR_TYPED_TAB->*` )
        ( `MR_TYPED_STRUC` ) ( `MR_TYPED_STRUC->COL1` )
        ( `MR_TYPED_ELEM` ) ( `MR_TYPED_ELEM->*` )
        ( `MR_HANDLE_TAB` ) ( `MR_HANDLE_TAB->*` )
        ( `MR_HANDLE_STRUC` ) ( `MR_HANDLE_STRUC->SELKZ` )
        ( `MR_ELEM` ) ( `MR_ELEM->*` )
        ( `MR_ALIAS_STRUC` ) ( `MR_ALIAS_STRUC->COL1` )
        ( `MR_ALIAS_TAB` ) ( `MR_ALIAS_TAB->*` )
        ( `MR_SHARED_A` ) ( `MR_SHARED_A->*` ) ( `MR_SHARED_B->*` )
        ( `MR_REF_REF` )
        ( `MO_INNER` ) ( `MO_INNER->MV_INNER` ) ( `MO_INNER->MT_OWN` )
        ( `MO_INNER->MR_SHARED` ) ( `MO_INNER->MR_SHARED->*` )
        ( `MO_INNER->MO_DEEPER` ) ( `MO_INNER->MO_DEEPER->MV_INNER` )
        ( `MO_DEAD` ) ( `MO_DEAD->MV_TEXT` )
        ( `MS_WITH_OREF-O_OBJ` ) ( `MS_WITH_OREF-O_OBJ->MV_INNER` )
        ( `MS_WITH_DREF-R_TAB` ) ( `MS_WITH_DREF-R_TAB->*` )
        ( `MT_ROWS_REF` ) ( `MT_COMP` ) ( `MT_APPS` ) ( `MI_APP` )
        ( `MR_HANDLE_NESTED` ) ( `MR_HANDLE_NESTED->ID` ) ( `MR_HANDLE_NESTED->T_ITEMS` )
        ( `MO_INNER_2` ) ( `MO_INNER_2->MR_SHARED` ) ).

    LOOP AT lt_expected INTO DATA(lv_name).
      cl_abap_unit_assert=>assert_true( act = row_exists( lv_name )
                                        msg = |no row for { lv_name }| ).
    ENDLOOP.

    " protected attributes are not dissolved - nothing can bind them
    cl_abap_unit_assert=>assert_false( row_exists( `MV_PROTECTED` ) ).
    cl_abap_unit_assert=>assert_false( row_exists( `MO_HIDDEN` ) ).

    " every row is done - nothing pending after a full refresh
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( mr_attri->*[ check_dissolved = abap_false ] ) ) ). "#EC CI_SORTSEQ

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

    mo_model->main_attri_refresh( ).

    DATA(lv_canonical) = 0.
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
    DATA(lo_app) = NEW ltcl_app_samples( ).
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = REF #( lt_attri )
                                                 app   = lo_app ).
    lo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_true( xsdbool( line_exists(
        lt_attri[ name = `MS_DATA-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-VAL` ] ) ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lt_attri[ check_dissolved = abap_false ] ) ) ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD cycle_self_ends.

    mo_app->mo_inner->mo_deeper = mo_app->mo_inner.
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_true( row_exists( `MO_INNER->MO_DEEPER->MO_DEEPER->MV_INNER` ) ).
    DATA(lv_deepest) = 0.
    LOOP AT mr_attri->* REFERENCE INTO DATA(lr_attri).
      DATA(lv_hops) = count( val = lr_attri->name
                             sub = `->` ).
      IF lv_hops > lv_deepest.
        lv_deepest = lv_hops.
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>assert_true( act = xsdbool( lv_deepest <= 5 )
                                      msg = |the cycle ran { lv_deepest } hops deep| ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( mr_attri->*[ check_dissolved = abap_false ] ) ) ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD cycle_two_objects_ends.

    " A holds B, B holds A - the hop count is the only thing that ends it
    mo_app->mo_inner->mo_deeper   = mo_app->mo_inner_2.
    mo_app->mo_inner_2->mo_deeper = mo_app->mo_inner.
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_true( row_exists( `MO_INNER->MO_DEEPER->MO_DEEPER->MV_INNER` ) ).
    cl_abap_unit_assert=>assert_true( row_exists( `MO_INNER_2->MO_DEEPER->MO_DEEPER->MV_INNER` ) ).
    DATA(lv_deepest) = 0.
    LOOP AT mr_attri->* REFERENCE INTO DATA(lr_attri).
      DATA(lv_hops) = count( val = lr_attri->name
                             sub = `->` ).
      IF lv_hops > lv_deepest.
        lv_deepest = lv_hops.
      ENDIF.
    ENDLOOP.
    cl_abap_unit_assert=>assert_true( xsdbool( lv_deepest <= 5 ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( mr_attri->*[ check_dissolved = abap_false ] ) ) ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD table_of_objects_is_leaf.

    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_true( row_exists( `MT_APPS` ) ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_datadescr=>typekind_table
                                        act = row( `MT_APPS` )-type_kind ).
    LOOP AT mr_attri->* TRANSPORTING NO FIELDS "#EC CI_SORTSEQ
         WHERE name CP `MT_APPS-*` OR name CP `MT_APPS->*`.
      cl_abap_unit_assert=>fail( `the rows of a table of objects are not attributes` ).
    ENDLOOP.

  ENDMETHOD.

  METHOD interface_ref_followed.

    " S28 - a REF TO z2ui5_if_app holding another instance of the app class
    DATA(lo_other) = NEW ltcl_app_shapes( ).
    lo_other->mv_string = `other`.
    mo_app->mi_app = lo_other.
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_true( row_exists( `MI_APP->MV_STRING` ) ).
    cl_abap_unit_assert=>assert_true( row_exists( `MI_APP->MT_STD` ) ).
    DATA(lr_attri) = mo_model->main_attri_search( REF #( lo_other->mv_string ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MI_APP->MV_STRING`
                                        act = lr_attri->name ).

  ENDMETHOD.

  METHOD refresh_keeps_bindings.

    DATA(lr_attri) = bind( REF #( mo_app->ms_flat ) ).
    lr_attri->custom_filter = NEW ltcl_shp_filter( ).
    lr_attri->check_json    = abap_false.
    DATA(lr_json) = bind( REF #( mo_app->mv_string ) ).
    lr_json->check_json = abap_true.

    mo_model->main_attri_refresh( ).

    DATA(lr_after) = row_ref( `MS_FLAT` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_after->bind ).
    cl_abap_unit_assert=>assert_equals( exp = `/MS_FLAT`
                                        act = lr_after->name_client ).
    cl_abap_unit_assert=>assert_bound( lr_after->custom_filter ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MV_STRING` )-check_json ).

  ENDMETHOD.

  METHOD refresh_finds_late_obj.

    " the app creates its helper AFTER the first bind (sample 117: mo_app is
    " created in render_sub_app, the host's own view was bound before)
    CLEAR mo_app->mi_app.
    bind( REF #( mo_app->mv_string ) ).
    cl_abap_unit_assert=>assert_false( row_exists( `MI_APP->MV_STRING` ) ).

    mo_app->mi_app = NEW ltcl_app_shapes( ).
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_true( row_exists( `MI_APP->MV_STRING` ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MV_STRING` )-bind ).

  ENDMETHOD.

  METHOD refresh_drops_orphans.

    mo_model->main_attri_refresh( ).
    cl_abap_unit_assert=>assert_true( row_exists( `MO_DEAD->MV_TEXT` ) ).

    CLEAR mo_app->mo_dead.
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_true( row_exists( `MO_DEAD` ) ).
    cl_abap_unit_assert=>assert_false( row_exists( `MO_DEAD->MV_TEXT` ) ).

  ENDMETHOD.

  METHOD dissolve_idempotent.

    mo_model->main_attri_refresh( ).
    DATA(lv_rows) = lines( mr_attri->* ).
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
    DATA(lr_row) = bind( REF #( mo_app->mv_string ) ).

    ASSIGN mo_model->mt_ref_idx[ name = `MV_STRING` ] TO FIELD-SYMBOL(<idx>).
    cl_abap_unit_assert=>assert_true( act = xsdbool( <idx> IS ASSIGNED )
                                      msg = `the resolved row was not indexed` ).
    DATA(lr_val) = REF #( mo_app->mv_string ).
    cl_abap_unit_assert=>assert_true( xsdbool( <idx>-ref = lr_val ) ).

    " the second search lands on the same row
    DATA(lr_again) = mo_model->main_attri_search( REF #( mo_app->mv_string ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lr_again = lr_row ) ).

  ENDMETHOD.

  METHOD every_form_found.

    bind_all( ).

    " every form landed on a row of its own, and each is found again
    cl_abap_unit_assert=>assert_equals( exp = 29
                                        act = lines( mt_bound ) ).
    LOOP AT mt_bound INTO DATA(lv_name).
      cl_abap_unit_assert=>assert_equals( exp = abap_true
                                          act = row( lv_name )-bind
                                          msg = |{ lv_name } is not bound| ).
    ENDLOOP.
    inv_search_finds_bound( ).

  ENDMETHOD.

  METHOD address_per_form.

    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_true( xsdbool( mo_model->attri_get_val_ref( `MV_STRING` ) = REF #( mo_app->mv_string ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_model->attri_get_val_ref( `MR_ELEM->*` ) = mo_app->mr_elem ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_model->attri_get_val_ref( `MO_INNER->MV_INNER` ) = REF #( mo_app->mo_inner->mv_inner ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_model->attri_get_val_ref( `MO_INNER->MR_SHARED->*` ) = mo_app->mo_inner->mr_shared ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_model->attri_get_val_ref( `MS_DEEP-L1-L2-L3-V4` ) = REF #( mo_app->ms_deep-l1-l2-l3-v4 ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_model->attri_get_val_ref( `MR_TYPED_STRUC->COL1` ) = REF #( mo_app->mr_typed_struc->col1 ) ) ).

    TRY.
        mo_model->attri_get_val_ref( `NOT_AN_ATTRIBUTE` ).
        cl_abap_unit_assert=>fail( `an unknown name must raise` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD alias_binds_as_owner.

    DATA(lr_attri) = mo_model->main_attri_search( mo_app->mr_alias_struc ).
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

    DATA(lr_a) = mo_model->main_attri_search( mo_app->mr_shared_a ).
    DATA(lr_b) = mo_model->main_attri_search( mo_app->mr_shared_b ).
    DATA(lr_i) = mo_model->main_attri_search( mo_app->mo_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_B->*`
                                        act = lr_a->name ).
    cl_abap_unit_assert=>assert_equals( exp = lr_a->name
                                        act = lr_b->name ).
    cl_abap_unit_assert=>assert_equals( exp = lr_a->name
                                        act = lr_i->name ).

  ENDMETHOD.

  METHOD shared_object_binds_owner.

    " whichever reference the view dereferences, the row is the owner's
    DATA(lr_a) = mo_model->main_attri_search( mo_model->attri_get_val_ref( `MR_SHARED_STRUC_A->ID` ) ).
    DATA(lr_i) = mo_model->main_attri_search( mo_model->attri_get_val_ref( `MO_INNER->MO_DEEPER->MR_SHARED->ID` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->ID`
                                        act = lr_a->name ).
    cl_abap_unit_assert=>assert_equals( exp = lr_a->name
                                        act = lr_i->name ).
    DATA(lr_e) = mo_model->main_attri_search( mo_app->mr_shared_elem_a ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_ELEM_B->*`
                                        act = lr_e->name ).

  ENDMETHOD.

  METHOD reference_itself_refused.

    " _bind( mr_handle_tab ) hands the REFERENCE over, not the table behind
    " it - refused with a message that says what to do instead
    TRY.
        mo_model->main_attri_search( REF #( mo_app->mr_handle_tab ) ).
        cl_abap_unit_assert=>fail( `a reference itself must not be bindable` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        cl_abap_unit_assert=>assert_true( xsdbool( lx->get_text( ) CS `NO DATA REFERENCES` ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD alias_grandchild_as_owner.

    DATA(lo_app) = NEW ltcl_app_samples( ).
    lo_app->mr_alias = REF #( lo_app->ms_data ).
    lo_app->ms_data-ms_data2-val = `two`.
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = REF #( lt_attri )
                                                 app   = lo_app ).

    " the leaf reached THROUGH the reference is the owner's leaf
    DATA(lr_leaf) = lo_model->attri_get_val_ref( `MR_ALIAS->MS_DATA2-VAL` ).
    DATA(lr_attri) = lo_model->main_attri_search( lr_leaf ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-VAL`
                                        act = lr_attri->name ).
    " ...because every row under the alias names the owner's path
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2`
                                        act = lt_attri[ name = `MR_ALIAS->MS_DATA2` ]-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-VAL`
                                        act = lt_attri[ name = `MR_ALIAS->MS_DATA2-VAL` ]-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-MS_DATA2-VAL`
                                        act = lt_attri[ name = `MR_ALIAS->MS_DATA2-MS_DATA2-VAL` ]-name_ref ).

  ENDMETHOD.

  METHOD alias_prefix_cut_once.

    " an object whose reference attribute is named like the attribute that
    " holds it - a linked node, MO_NEXT->MO_NEXT->MV_X. The rows below the
    " alias take the owner's path in place of the alias' prefix; cut with
    " shift_left( sub ), which takes EVERY repetition off, the second level
    " went with the first and the leaf was bound one level too high
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = REF #( lt_attri )
                                                 app   = NEW ltcl_app_samples( ) ).
    CLEAR lt_attri.
    INSERT VALUE #( name        = `MO_NEXT->MO_NEXT->MV_X`
                    name_parent = `MO_NEXT` ) INTO TABLE lt_attri.
    INSERT VALUE #( name        = `MO_NEXT->MV_X`
                    name_parent = `MO_NEXT` ) INTO TABLE lt_attri.

    lo_model->refs_below_set( iv_parent = `MO_NEXT`
                              iv_from   = `MO_NEXT->`
                              iv_to     = `MO_OWNER->` ).

    cl_abap_unit_assert=>assert_equals( exp = `MO_OWNER->MO_NEXT->MV_X`
                                        act = lt_attri[ name = `MO_NEXT->MO_NEXT->MV_X` ]-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_OWNER->MV_X`
                                        act = lt_attri[ name = `MO_NEXT->MV_X` ]-name_ref ).

  ENDMETHOD.

  METHOD deep_leaf_found.

    DATA(lo_app) = NEW ltcl_app_samples( ).
    lo_app->ms_data-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-val = `deep`.
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = REF #( lt_attri )
                                                 app   = lo_app ).
    DATA(lr_attri) = lo_model->main_attri_search(
        REF #( lo_app->ms_data-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-ms_data2-val ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-MS_DATA2-VAL`
                                        act = lr_attri->name ).
    DATA(lr_upper) = lo_model->main_attri_search( REF #( lo_app->ms_data-ms_data2-val ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_DATA-MS_DATA2-VAL`
                                        act = lr_upper->name ).

  ENDMETHOD.

  METHOD unreachable_row_skipped.

    " a row whose o_typedescr the restore could not re-resolve - the same
    " type_kind and kind as the searched value, so the prefilter visits it
    " first, and no descriptor. It is skipped, never a CX_SY_REF_IS_INITIAL dump
    DATA(lo_descr) = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( REF #( mo_app->mv_string ) ).
    INSERT VALUE #( name            = `AA_GONE`
                    check_dissolved = abap_true
                    type_kind       = lo_descr->type_kind
                    kind            = lo_descr->kind ) INTO TABLE mr_attri->*.

    DATA(lr_attri) = mo_model->main_attri_search( REF #( mo_app->mv_string ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_STRING`
                                        act = lr_attri->name ).

  ENDMETHOD.

  METHOD search_refreshes_late_obj.

    CLEAR mo_app->mi_app.
    bind( REF #( mo_app->mv_string ) ).
    mo_app->mi_app = NEW ltcl_app_shapes( ).
    DATA lo_other TYPE REF TO ltcl_app_shapes.
    lo_other ?= mo_app->mi_app.

    " not in mt_attri yet - the search dissolves, finds nothing, refreshes
    DATA(lr_attri) = mo_model->main_attri_search( REF #( lo_other->mv_int ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MI_APP->MV_INT`
                                        act = lr_attri->name ).
    " and the earlier bind survived the refresh
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MV_STRING` )-bind ).

  ENDMETHOD.

  METHOD unknown_value_is_error.

    DATA lv_local TYPE string.
    TRY.
        mo_model->main_attri_search( REF #( lv_local ) ).
        cl_abap_unit_assert=>fail( `a value outside the app must raise` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        cl_abap_unit_assert=>assert_true( xsdbool( lx->get_text( ) CS `BINDING_ERROR` ) ).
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

    " the first render binds the target of the generic reference and the
    " helper's value
    bind( mo_app->mr_elem ).
    bind( REF #( mo_app->mo_inner->mv_inner ) ).
    DATA(lr_old_elem)  = mo_app->mr_elem.
    DATA(lo_old_inner) = mo_app->mo_inner.

    " main( ) of the next roundtrip: CREATE DATA and CREATE OBJECT again -
    " new objects under the same names, the old ones still alive in a local
    CREATE DATA mo_app->mr_elem TYPE string.
    ASSIGN mo_app->mr_elem->* TO <elem>.
    <elem> = `elem-new`.
    mo_app->mo_inner = NEW #( ).
    mo_app->mo_inner->mv_inner = `inner-new`.

    " the search answers with the rows, resolved against the NEW objects,
    " and the binding they carried stays
    DATA(lr_attri) = mo_model->main_attri_search( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_ELEM->*`
                                        act = lr_attri->name ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_attri->bind ).
    lr_attri = mo_model->main_attri_search( REF #( mo_app->mo_inner->mv_inner ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MV_INNER`
                                        act = lr_attri->name ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lr_attri->bind ).

    " the model reads the new objects
    DATA(lv_model) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_model CS `"elem-new"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_model CS `"inner-new"` ) ).

    " after the render, the objects it replaced are nobody's attribute: a
    " named error, never the stale row
    TRY.
        mo_model->main_attri_search( lr_old_elem ).
        cl_abap_unit_assert=>fail( `the replaced data object must not bind` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        cl_abap_unit_assert=>assert_true( xsdbool( lx->get_text( ) CS `BINDING_ERROR` ) ).
    ENDTRY.
    TRY.
        mo_model->main_attri_search( REF #( lo_old_inner->mv_inner ) ).
        cl_abap_unit_assert=>fail( `the replaced helper must not bind` ).
      CATCH /z2ui5/cx_ui5_util_error INTO lx.
        cl_abap_unit_assert=>assert_true( xsdbool( lx->get_text( ) CS `BINDING_ERROR` ) ).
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

    bind_all( ).
    DATA(lt_snapshot) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_snapshot( ).
    cl_abap_unit_assert=>assert_false( NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_snapshot_changed( lt_snapshot ) ).

    mo_app->mv_string = `changed`.
    cl_abap_unit_assert=>assert_true( NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_snapshot_changed( lt_snapshot ) ).

    " a bound row whose reference is gone: in no snapshot, and no change
    CLEAR mo_app->mr_elem.
    lt_snapshot = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_snapshot( ).
    cl_abap_unit_assert=>assert_false( NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_snapshot_changed( lt_snapshot ) ).

  ENDMETHOD.

  METHOD snapshot_ref_cleared.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.

    " the rows behind a generic reference are bound and on the client ...
    bind( mo_app->mr_handle_tab ).
    bind( REF #( mo_app->mv_string ) ).
    DATA(lo_out) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model ).
    DATA(lt_snapshot) = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_false( lo_out->main_snapshot_changed( lt_snapshot ) ).

    " ... and main( ) clears the reference: nothing resolves any more. Read
    " as "no value, no change" the client went on showing the rows
    CLEAR mo_app->mr_handle_tab.
    cl_abap_unit_assert=>assert_true( lo_out->main_snapshot_changed( lt_snapshot ) ).

    " once: the next roundtrip's snapshot leaves the row out, and a row in
    " no snapshot that resolves to nothing is no change
    lt_snapshot = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_false( lo_out->main_snapshot_changed( lt_snapshot ) ).

    " a reference pointed at new data is compared by value, as before
    mo_app->fill( ).
    bind( mo_app->mr_handle_tab ).
    lt_snapshot = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_false( lo_out->main_snapshot_changed( lt_snapshot ) ).
    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    INSERT INITIAL LINE INTO TABLE <tab>.
    cl_abap_unit_assert=>assert_true( lo_out->main_snapshot_changed( lt_snapshot ) ).

  ENDMETHOD.

  METHOD snapshot_behind_ref.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.

    " a table whose rows hold a reference: the cell value sits behind it
    bind( REF #( mo_app->mt_rows_ref ) ).
    ASSIGN mo_app->mt_rows_ref[ 1 ] TO FIELD-SYMBOL(<row>).
    DATA(lo_out) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model ).
    DATA(lt_snapshot) = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_false( lo_out->main_snapshot_changed( lt_snapshot ) ).

    " the same reference, another value behind it
    <row>-r_elem->* = `changed behind the reference`.
    cl_abap_unit_assert=>assert_true( lo_out->main_snapshot_changed( lt_snapshot ) ).

    " settled with the next snapshot, and a plain cell of such a row still
    " counts
    lt_snapshot = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_false( lo_out->main_snapshot_changed( lt_snapshot ) ).
    <row>-id = `r1-changed`.
    cl_abap_unit_assert=>assert_true( lo_out->main_snapshot_changed( lt_snapshot ) ).

    " another reference in the cell is a change of the row itself, as it
    " always was - whatever it points to
    lt_snapshot = lo_out->main_snapshot( ).
    DATA(lv_value) = <row>-r_elem->*.
    CREATE DATA <row>-r_elem.
    <row>-r_elem->* = lv_value.
    cl_abap_unit_assert=>assert_true( lo_out->main_snapshot_changed( lt_snapshot ) ).

    " a structure with a reference to a TABLE: a row added behind it
    bind( REF #( mo_app->ms_with_dref ) ).
    lt_snapshot = lo_out->main_snapshot( ).
    cl_abap_unit_assert=>assert_false( lo_out->main_snapshot_changed( lt_snapshot ) ).
    ASSIGN mo_app->ms_with_dref-r_tab->* TO <tab>.
    INSERT INITIAL LINE INTO TABLE <tab>.
    cl_abap_unit_assert=>assert_true( lo_out->main_snapshot_changed( lt_snapshot ) ).

  ENDMETHOD.

  METHOD snapshot_refs_by_type.

    bind( REF #( mo_app->mt_rows_ref ) ).
    bind( REF #( mo_app->mt_std ) ).
    bind( REF #( mo_app->mt_nested ) ).
    bind( REF #( mo_app->ms_flat ) ).
    bind( REF #( mo_app->mv_string ) ).
    DATA(lt_snapshot) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_snapshot( ).

    " rows with a data reference: the copy, and one entry per bound
    " reference with a copy of its target. The live object in the same row
    " is no data reference and is not followed
    DATA(ls_rows) = lt_snapshot[ name = `MT_ROWS_REF` ].
    cl_abap_unit_assert=>assert_bound( ls_rows-o_data ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( ls_rows-t_ref ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( ls_rows-t_ref[ 1 ]-o_ref = mo_app->mt_rows_ref[ 1 ]-r_elem ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( ls_rows-t_ref[ 1 ]-o_data = ls_rows-t_ref[ 1 ]-o_ref ) ).

    " everything else is the copy alone - a table of plain rows, one with a
    " nested table, a structure, a scalar
    cl_abap_unit_assert=>assert_initial( lt_snapshot[ name = `MT_STD` ]-t_ref ).
    cl_abap_unit_assert=>assert_bound( lt_snapshot[ name = `MT_STD` ]-o_data ).
    cl_abap_unit_assert=>assert_initial( lt_snapshot[ name = `MT_NESTED` ]-t_ref ).
    cl_abap_unit_assert=>assert_initial( lt_snapshot[ name = `MS_FLAT` ]-t_ref ).
    cl_abap_unit_assert=>assert_initial( lt_snapshot[ name = `MV_STRING` ]-t_ref ).

    " a second row with a bound reference: one more entry
    DATA lr_inner TYPE REF TO string.
    CREATE DATA lr_inner.
    lr_inner->* = `inner`.
    INSERT VALUE #( id     = `r2`
                    r_elem = lr_inner ) INTO TABLE mo_app->mt_rows_ref.
    lt_snapshot = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_snapshot( ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_snapshot[ name = `MT_ROWS_REF` ]-t_ref ) ).
    " an initial reference has nothing behind it
    INSERT VALUE #( id = `r3` ) INTO TABLE mo_app->mt_rows_ref.
    lt_snapshot = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_snapshot( ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_snapshot[ name = `MT_ROWS_REF` ]-t_ref ) ).

  ENDMETHOD.

  METHOD every_bound_row.

    bind_all( ).
    DATA(lv_json) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).

    LOOP AT mt_bound INTO DATA(lv_name).
      DATA(lv_key) = substring( val = row( lv_name )-name_client
                                off = 1 ).
      cl_abap_unit_assert=>assert_true( act = xsdbool( lv_json CS |"{ lv_key }"| )
                                        msg = |{ lv_name } missing from the model| ).
    ENDLOOP.
    " a reference row itself never travels - only the data behind it
    cl_abap_unit_assert=>assert_false( xsdbool( lv_json CS `"MR_HANDLE_TAB":` OR lv_json CS `"MO_INNER":` ) ).
    " and an unbound attribute does not either
    cl_abap_unit_assert=>assert_false( xsdbool( lv_json CS `"MV_XSTR"` ) ).

  ENDMETHOD.

  METHOD nothing_bound_is_empty.

    mo_model->main_attri_refresh( ).
    cl_abap_unit_assert=>assert_equals( exp = `{}`
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD values_per_form.

    bind_all( ).
    DATA(lo_json) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ) ) ).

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

    DATA(lo_app) = NEW ltcl_app_samples( ).
    lo_app->mt_rows = VALUE #( ( id = 1 descr = `initial` )
                               ( id = 2 descr = `zeros` adate = '00000000' atime = '000000' )
                               ( id = 3 descr = `valid` adate = '20240115' atime = '123045' )
                               ( id = 4 descr = `empty string moved in` adate = lv_empty atime = lv_empty ) ).

    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = REF #( lt_attri )
                                                 app   = lo_app ).
    DATA(lr_attri) = lo_model->main_attri_search( REF #( lo_app->mt_rows ) ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_ROWS`.

    DATA(lv_json) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_json CS `"empty string moved in"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_json CS `2024-01-15` ) ).

  ENDMETHOD.

  METHOD markup_escaped.

    bind( REF #( mo_app->mv_markup ) ).
    DATA(lv_json) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    " parsed back, the value is what the attribute holds - quotes, angle
    " brackets, ampersand and the line break included
    DATA(lo_json) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>parse( lv_json ) ).
    cl_abap_unit_assert=>assert_equals( exp = mo_app->mv_markup
                                        act = lo_json->get_string( `/MV_MARKUP` ) ).

  ENDMETHOD.

  METHOD json_bind_spliced.

    mo_app->mv_string = `{"_version":"1.0","sap.app":{"type":"card"},"sap.card":{"type":"List"}}`.
    DATA(lr_attri) = bind( REF #( mo_app->mv_string ) ).
    lr_attri->check_json = abap_true.

    DATA(lo_result) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-object
                                        act = lo_result->get_node_type( `/MV_STRING` )
                                        msg = `the raw JSON must become a node, not a quoted string` ).
    cl_abap_unit_assert=>assert_equals( exp = `card`
                                        act = lo_result->get_string( `/MV_STRING/sap.app/type` ) ).

  ENDMETHOD.

  METHOD json_bind_invalid_raises.

    mo_app->mv_string = `not json at all`.
    DATA(lr_attri) = bind( REF #( mo_app->mv_string ) ).
    lr_attri->check_json = abap_true.
    TRY.
        NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
        cl_abap_unit_assert=>fail( `an unparseable json bind must raise` ).
      CATCH /z2ui5/cx_ui5_util_error ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD json_bind_initial_null.

    CLEAR mo_app->mv_string.
    DATA(lr_attri) = bind( REF #( mo_app->mv_string ) ).
    lr_attri->check_json = abap_true.

    DATA(lv_json) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    DATA(lo_result) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>parse( lv_json ) ).
    cl_abap_unit_assert=>assert_true( act = lo_result->exists( lr_attri->name_client )
                                      msg = lv_json ).
    cl_abap_unit_assert=>assert_equals( exp = `null`
                                        act = lo_result->get_node_type( lr_attri->name_client ) ).

  ENDMETHOD.

  METHOD filter_applied.

    " the behaviour behind _bind( omit_initial ): an INITIAL field stays
    " absent, so the control keeps its own default instead of receiving ``
    CLEAR mo_app->ms_flat-col1.
    mo_app->ms_flat-col2 = 7.
    DATA(lr_attri) = bind( REF #( mo_app->ms_flat ) ).
    lr_attri->custom_filter = NEW ltcl_shp_filter( ).

    DATA(lo_result) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ) ) ).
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

    result = NEW #( ).
    result->mt_tab = VALUE #( ( name  = `Notebook`
                                price = '1249.00'
                                t_pos = VALUE #( ( qty = 1 ) ) )
                              ( name  = `Monitor`
                                price = '299.00'
                                t_pos = VALUE #( ( qty = 2 ) ) ) ).

  ENDMETHOD.

  METHOD model_in.

    result = NEW #( io_model ).

  ENDMETHOD.

  METHOD typed_model.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    result = NEW #( attri = lr_attri
                    app   = io_app ).

  ENDMETHOD.

  METHOD tree_app.

    result = NEW #( ).
    result->mt_tree = VALUE #( ( user    = `Manager`
                                 enabled = abap_false
                                 s_adr   = VALUE #( city = `Old Town`
                                                    zip  = `00000` )
                                 nodes   = VALUE #( ( user = `E1` validated = abap_false )
                                                    ( user = `E2` validated = abap_false ) ) ) ).

  ENDMETHOD.

  METHOD delta.

    result = /z2ui5/cl_ui5_ajs=>parse( iv_json ).

  ENDMETHOD.

  METHOD whole_value_per_form.

    bind_all( ).
    DATA(lo_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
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

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( lo_front ).

    FIELD-SYMBOLS <elem> TYPE any.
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

    mo_model->main_attri_refresh( ).
    DATA(lr_attri) = row_ref( `MV_STRING` ).
    lr_attri->bind        = abap_false.
    lr_attri->name_client = `/MV_STRING`.
    DATA(lo_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    lo_front->set( iv_path = `/MV_STRING`
                   iv_val  = `should_not_update` ).

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `text`
                                        act = mo_app->mv_string ).

  ENDMETHOD.

  METHOD json_bind_not_read_back.

    mo_app->mv_string = `{"sap.app":{"type":"card"}}`.
    DATA(lr_attri) = bind( REF #( mo_app->mv_string ) ).
    lr_attri->check_json = abap_true.
    DATA(lo_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    lo_front->set( iv_path = `/MV_STRING`
                   iv_val  = `overwritten` ).

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `{"sap.app":{"type":"card"}}`
                                        act = mo_app->mv_string
                                        msg = `a json bind must not be read back from the client model` ).

  ENDMETHOD.

  METHOD alias_written_once.

    " the same variable under two client paths: only the path the client
    " carries is written, the other entry is passed over
    DATA(lr_attri) = bind( REF #( mo_app->mv_string ) ).
    DATA(ls_extra) = lr_attri->*.
    ls_extra-name        = `MV_STRING_ALIAS`.
    ls_extra-name_client = `/ALIAS`.
    INSERT ls_extra INTO TABLE mr_attri->*.
    DATA(lo_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    lo_front->set( iv_path = `/MV_STRING`
                   iv_val  = `once` ).

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `once`
                                        act = mo_app->mv_string ).

  ENDMETHOD.

  METHOD scalar_refused_traced.

    " `1,250.00` typed into an Input bound to a packed SCALAR: traced with
    " the attribute name, row 0 and the raw value, the old value kept
    bind( REF #( mo_app->mv_packed ) ).
    DATA(lo_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    lo_front->set( iv_path = `/MV_PACKED`
                   iv_val  = `1,250.00` ).

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '1234.56' )
                                        act = CONV decfloat34( mo_app->mv_packed ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_PACKED`
                                        act = mo_model->mt_skipped[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = mo_model->mt_skipped[ 1 ]-row ).
    cl_abap_unit_assert=>assert_equals( exp = `1,250.00`
                                        act = mo_model->mt_skipped[ 1 ]-value ).

  ENDMETHOD.

  METHOD whole_scalar_typed.

    bind( REF #( mo_app->mv_date ) ).
    bind( REF #( mo_app->mv_time ) ).
    bind( REF #( mo_app->mv_bool ) ).
    bind( REF #( mo_app->mv_int ) ).
    bind( REF #( mo_app->mv_string ) ).

    " the spellings ajson writes outbound - unpacked like a delta cell
    DATA(lo_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    lo_front->set( iv_path = `/MV_DATE`
                   iv_val  = `2024-01-15` ).
    lo_front->set( iv_path = `/MV_TIME`
                   iv_val  = `12:30:45` ).
    lo_front->set_boolean( iv_path = `/MV_BOOL`
                           iv_val  = abap_true ).
    lo_front->set( iv_path = `/MV_INT`
                   iv_val  = 42 ).
    lo_front->set_null( `/MV_STRING` ).

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `20240115`
                                        act = CONV string( mo_app->mv_date ) ).
    cl_abap_unit_assert=>assert_equals( exp = `123045`
                                        act = CONV string( mo_app->mv_time ) ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mo_app->mv_bool ).
    cl_abap_unit_assert=>assert_equals( exp = 42
                                        act = mo_app->mv_int ).
    " a null is the cleared target - what to_abap( ) left behind for it
    cl_abap_unit_assert=>assert_initial( mo_app->mv_string ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

    " a plain date keeps the direct assignment, like a delta cell does
    lo_front = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    lo_front->set( iv_path = `/MV_DATE`
                   iv_val  = `20240116` ).

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = `20240116`
                                        act = CONV string( mo_app->mv_date ) ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

  ENDMETHOD.

  METHOD whole_scalar_into_struc.

    bind( REF #( mo_app->ms_flat ) ).
    DATA(ls_before) = mo_app->ms_flat.
    DATA(lo_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>create_empty( ) ).
    lo_front->set( iv_path = `/MS_FLAT`
                   iv_val  = `not a structure` ).

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( lo_front ).

    cl_abap_unit_assert=>assert_equals( exp = ls_before
                                        act = mo_app->ms_flat ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_FLAT`
                                        act = mo_model->mt_skipped[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `not a structure`
                                        act = mo_model->mt_skipped[ 1 ]-value ).

  ENDMETHOD.

  METHOD markup_round_trips.

    bind( REF #( mo_app->mv_markup ) ).
    DATA(lv_out) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    DATA(lv_before) = mo_app->mv_markup.
    CLEAR mo_app->mv_markup.

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>parse( lv_out ) ) ).

    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = mo_app->mv_markup ).

  ENDMETHOD.

  METHOD whole_table_round_trips.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.

    bind( mo_app->mr_typed_tab ).
    " the backend appends two rows and ships the table...
    INSERT VALUE #( col1 = `second` ) INTO TABLE mo_app->mr_typed_tab->*.
    INSERT VALUE #( col1 = `third` ) INTO TABLE mo_app->mr_typed_tab->*.
    DATA(lv_json) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_json CS `"third"` ) ).

    " ...the client sends the whole table back with its next event, and the
    " backend holds exactly what it shipped
    CLEAR mo_app->mr_typed_tab->*.
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>parse( lv_json ) ) ).
    ASSIGN mo_app->mr_typed_tab->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( <tab> ) ).
    cl_abap_unit_assert=>assert_equals( exp = `third`
                                        act = mo_app->mr_typed_tab->*[ 3 ]-col1 ).

  ENDMETHOD.

  METHOD delta_rows.

    bind( REF #( mo_app->mt_std ) ).

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"0":{"COL1":"X"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `X`
                                                                         act = mo_app->mt_std[ 1 ]-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = mo_app->mt_std[ 1 ]-col2 ).
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = mo_app->mt_std[ 2 ]-col1 ).

    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"1":{"COL2":9}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 9
                                                                         act = mo_app->mt_std[ 2 ]-col2 ).
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = mo_app->mt_std[ 2 ]-col1 ).

    " out of range, garbled and negative indexes: no crash, table unchanged
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"5":{"COL1":"Z"},"x":{"COL1":"Z"},"-1":{"COL1":"Z"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 2
                                                                         act = lines( mo_app->mt_std ) ).
    cl_abap_unit_assert=>assert_equals( exp = `X`
                                        act = mo_app->mt_std[ 1 ]-col1 ).

    " a key that CONVERTS but is no row index: `1.5` rounds to 2, `+1`
    " converts to 1 - each would land the cell in a row the client
    " never named. Digits only, so neither writes (a blank-padded and the
    " empty key are in delta_malformed_survives)
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MT_STD":{"__delta":{"1.5":{"COL1":"Z"},"+1":{"COL1":"Z"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `X`
                                                                         act = mo_app->mt_std[ 1 ]-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = `b`
                                        act = mo_app->mt_std[ 2 ]-col1 ).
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
    bind( REF #( mo_app->mt_std ) ).

    DATA(lt_hostile) = VALUE string_table(
      " __delta itself is not an object
      ( `{"MT_STD":{"__delta":"boom"}}` )
      ( `{"MT_STD":{"__delta":42}}` )
      ( `{"MT_STD":{"__delta":null}}` )
      ( `{"MT_STD":{"__delta":["a","b"]}}` )
      " a ROW that is not a cell object
      ( `{"MT_STD":{"__delta":{"0":"boom"}}}` )
      ( `{"MT_STD":{"__delta":{"0":[1,2]}}}` )
      ( `{"MT_STD":{"__delta":{"0":null}}}` )
      " an index no row has, and two no ABAP index conversion takes
      ( `{"MT_STD":{"__delta":{"999999999999":{"COL1":"Z"}}}}` )
      ( `{"MT_STD":{"__delta":{"1e3":{"COL1":"Z"}}}}` )
      " an object member with an EMPTY key, at the three depths it can sit
      ( `{"MT_STD":{"":"boom"}}` )
      ( `{"MT_STD":{"__delta":{"":{"COL1":"Z"}}}}` )
      ( `{"MT_STD":{"__delta":{"0":{"":"Z"}}}}` )
      " a cell the row does not have, including the marker's own name
      ( `{"MT_STD":{"__delta":{"0":{"NOPE":"Z"}}}}` )
      ( `{"MT_STD":{"__delta":{"0":{"__DELTA":"Z"}}}}` )
      " a nested __delta under a cell that is no table - a string and a
      " number, the two column kinds that take no rows
      ( `{"MT_STD":{"__delta":{"0":{"COL1":{"__delta":{"0":{"X":1}}}}}}}` )
      ( `{"MT_STD":{"__delta":{"0":{"COL2":{"__delta":{"0":{"X":1}}}}}}}` )
      " a scalar where the model expects a table (the ARRAY form is the
      " legitimate whole-value write - see whole_table_round_trips)
      ( `{"MT_STD":"boom"}` )
      ( `{"MT_STD":42}` ) ).

    LOOP AT lt_hostile INTO DATA(lv_json).
      TRY.
          NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( lv_json ) ).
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
      cl_abap_unit_assert=>assert_equals( exp = `a`
                                          act = mo_app->mt_std[ 1 ]-col1
                                          msg = |row 1 changed by { lv_json }| ).
      cl_abap_unit_assert=>assert_equals( exp = `b`
                                          act = mo_app->mt_std[ 2 ]-col1
                                          msg = |row 2 changed by { lv_json }| ).
    ENDLOOP.

    " A PADDED index is not one of those: `" 1 "` converts like any other
    " ABAP numeric text and addresses the row it names. Stated because it
    " looks like the shapes above and is not one - it stays inside the
    " table, which is all this test is about
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MT_STD":{"__delta":{" 1 ":{"COL1":"Z"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 2
                                                                         act = lines( mo_app->mt_std ) ).
    cl_abap_unit_assert=>assert_equals( exp = `a`
                                        act = mo_app->mt_std[ 1 ]-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = `Z`
                                        act = mo_app->mt_std[ 2 ]-col1 ).

  ENDMETHOD.

  METHOD delta_into_dref_table.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    FIELD-SYMBOLS <col> TYPE any.

    " the runtime-built table behind a generic reference (samples 339, 344)
    DATA(lr_attri) = bind( mo_app->mr_handle_tab ).
    DATA(lv_key) = substring( val = lr_attri->name_client
                              off = 1 ).
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( |\{"{ lv_key }":\{"__delta":\{"1":\{"COL1":"edited"\}\}\}\}| ) ).

    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    ASSIGN <tab>[ 2 ] TO <row>.
    cl_abap_unit_assert=>assert_true( xsdbool( <row> IS ASSIGNED ) ).
    ASSIGN COMPONENT `COL1` OF STRUCTURE <row> TO <col>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = <col> ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_into_helper_table.

    " the table inside the helper object (the layout rows of sample 332)
    bind( REF #( mo_app->mo_inner->mt_own ) ).
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MO_INNER_MT_OWN":{"__delta":{"0":{"COL1":"own-edited","COL2":6}}}}` ) ).

    cl_abap_unit_assert=>assert_equals( exp                                  = `own-edited`
                                                                         act = mo_app->mo_inner->mt_own[ 1 ]-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = 6
                                        act = mo_app->mo_inner->mt_own[ 1 ]-col2 ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_nested.

    DATA(lo_app) = tree_app( ).
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).

    " a cell inside the nested table, a root cell next to it
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"ENABLED":true,"NODES":{"__delta":{"1":{"VALIDATED":true}}}}}}` )
                                                iv_name      = `MT_TREE` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lo_app->mt_tree[ 1 ]-enabled ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lo_app->mt_tree[ 1 ]-nodes[ 2 ]-validated ).
    cl_abap_unit_assert=>assert_equals( exp = abap_false
                                        act = lo_app->mt_tree[ 1 ]-nodes[ 1 ]-validated ).
    cl_abap_unit_assert=>assert_equals( exp = `Manager`
                                        act = lo_app->mt_tree[ 1 ]-user ).

    " a structure cell ships whole
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"S_ADR":{"CITY":"Berlin","ZIP":"10115"}}}}` )
                                                iv_name      = `MT_TREE` ).
    cl_abap_unit_assert=>assert_equals( exp = `Berlin`
                                        act = lo_app->mt_tree[ 1 ]-s_adr-city ).

    " a whole sub-table value replaces the nested table
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NODES":[{"USER":"NEW","VALIDATED":true}]}}}` )
                                                iv_name      = `MT_TREE` ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_app->mt_tree[ 1 ]-nodes ) ).
    cl_abap_unit_assert=>assert_equals( exp = `NEW`
                                        act = lo_app->mt_tree[ 1 ]-nodes[ 1 ]-user ).

  ENDMETHOD.

  METHOD delta_typed_cells.

    DATA(lo_app) = typed_app( ).
    DATA(lo_model) = typed_model( lo_app ).

    " accepted
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"PRICE":"1250.00"}}}` )
                                                iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '1250.00' )
                                        act = CONV decfloat34( lo_app->mt_tab[ 1 ]-price ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the ISO spelling ajson wrote, and a plain date
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"DT":"2024-01-15","TM":"12:30:45","TS":"2024-01-15T12:30:45Z"},"1":{"DT":"20240115","TM":""}}}` )
                                                iv_name      = `MT_TAB` ).
    DATA lv_date TYPE d VALUE '20240115'.
    DATA lv_time TYPE t VALUE '123045'.
    DATA lv_ts   TYPE timestamp VALUE '20240115123045'.
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = lo_app->mt_tab[ 1 ]-dt ).
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = lo_app->mt_tab[ 1 ]-tm ).
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = lo_app->mt_tab[ 1 ]-ts ).
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = lo_app->mt_tab[ 2 ]-dt ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab[ 2 ]-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a cleared picker sends "" - the initial date/time, not eight blanks
    " (which is not IS INITIAL and which ajson shipped back as `    -  -  `)
    DATA lv_date_init TYPE d.
    DATA lv_time_init TYPE t.
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"DT":"","TM":""}}}` )
                                                iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = lv_date_init
                                        act = lo_app->mt_tab[ 1 ]-dt ).
    cl_abap_unit_assert=>assert_equals( exp = lv_time_init
                                        act = lo_app->mt_tab[ 1 ]-tm ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_app->mt_tab[ 1 ]-dt IS INITIAL ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " an instant with a NEGATIVE offset is one ajson cannot read - it is a
    " refusal, not an initial timestamp assigned without a word: the old
    " value stands and the cell is traced
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"2024-01-15T12:30:45Z"}}}` )
                                                iv_name      = `MT_TAB` ).
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"2024-01-15T12:30:45-05:00"}}}` )
                                                iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = lo_app->mt_tab[ 1 ]-ts ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    CLEAR lo_model->mt_skipped.

    " the initial timestamp as ajson writes it is the initial value, not a
    " refusal - it comes back untouched with every sibling edit
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"0000-00-00T00:00:00Z"}}}` )
                                                iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab[ 1 ]-ts ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a fraction a short TIMESTAMP cannot carry is cut off, not rounded:
    " rounded, .6 made second 60 - 20240115123060 is no timestamp at all
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TS":"2024-01-15T12:30:59.6Z"}}}` )
                                                iv_name      = `MT_TAB` ).
    DATA lv_ts_cut TYPE timestamp VALUE '20240115123059'.
    cl_abap_unit_assert=>assert_equals( exp = lv_ts_cut
                                        act = lo_app->mt_tab[ 1 ]-ts ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " refused: the grouped thousands separator, text into a number - the
    " old value stands (on a system the failed conversion clears the target
    " first; the copy in delta_apply_field puts it back), the good cell in
    " the same delta lands, a field that is not in the delta is no finding
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"PRICE":"abc","NAME":"Laptop","NOT_A_COMPONENT":"x"},"1":{"PRICE":"1,250.00"}}}` )
                                                iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '1250.00' )
                                        act = CONV decfloat34( lo_app->mt_tab[ 1 ]-price ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Laptop`
                                        act = lo_app->mt_tab[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '299.00' )
                                        act = CONV decfloat34( lo_app->mt_tab[ 2 ]-price ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_model->mt_skipped ) ).

  ENDMETHOD.

  METHOD delta_trace.

    DATA(lo_app) = typed_app( ).
    DATA(lo_model) = typed_model( lo_app ).

    " a top-level cell: name, row, field, the raw value, no parent
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"1":{"PRICE":"1,250.00"}}}` )
                                                iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    DATA(ls_skip) = lo_model->mt_skipped[ 1 ].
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
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lo_app->mt_tab[ 2 ]-t_pos[ 1 ]-qty ).
    ls_skip = lo_model->mt_skipped[ 1 ].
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

    DATA(lo_app) = typed_app( ).
    INSERT VALUE #( name = `Monitor` price = '299.00' ) INTO TABLE lo_app->mt_sorted.
    DATA(lo_model) = typed_model( lo_app ).

    " a key and a non-key cell of the one row: written, the table re-sorted
    " by the new key (decided by RTTI: the ASSIGN to a standard-table field
    " symbol is a runtime error on a system)
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"PRICE":"1250.00","NAME":"Screen"}}}` )
                                                iv_name      = `MT_SORTED` ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '1250.00' )
                                        act = CONV decfloat34( lo_app->mt_sorted[ 1 ]-price ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Screen`
                                        act = lo_app->mt_sorted[ 1 ]-name ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the fixture's sorted table, through the model path: a cell of the
    " first row in the order the model wrote it
    bind( REF #( mo_app->mt_sorted ) ).
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MT_SORTED":{"__delta":{"0":{"COL2":1}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = mo_app->mt_sorted[ 1 ]-col2 ).
    cl_abap_unit_assert=>assert_initial( mo_model->mt_skipped ).

    " the key of the first row made the second row's: refused, traced, the
    " table as it was
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MT_SORTED":{"__delta":{"0":{"COL1":"y"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_app->mt_sorted ) ).
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = mo_app->mt_sorted[ 1 ]-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).

    " a refused cell next to the duplicate key is traced once, not once by
    " the cell and once more by the refused row
    CLEAR mo_model->mt_skipped.
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri(
        delta( `{"MT_SORTED":{"__delta":{"0":{"COL1":"y","COL2":"abc"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = mo_app->mt_sorted[ 1 ]-col1 ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( mo_model->mt_skipped ) ).
    DATA lv_col2 TYPE i.
    LOOP AT mo_model->mt_skipped TRANSPORTING NO FIELDS WHERE field = `COL2`. "#EC CI_SORTSEQ
      lv_col2 = lv_col2 + 1.
    ENDLOOP.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lv_col2 ).

  ENDMETHOD.

  METHOD delta_sorted_dup_order.

    DATA(lo_app) = typed_app( ).
    lo_app->mt_grp_sorted = VALUE #( ( grp = 1 name = `A` )
                                     ( grp = 1 name = `B` )
                                     ( grp = 2 name = `C` ) ).
    DATA(lo_model) = typed_model( lo_app ).
    " the order the table has is the order the client got - whatever the
    " inserts above made of the two rows that share a key
    DATA(lv_before) = lo_app->grp_sorted_names( ).
    DATA(lv_first) = lo_app->mt_grp_sorted[ 1 ]-name.

    " a non-key cell of the third row. The table goes through a standard
    " copy and back row by row, and an INSERT INTO TABLE puts a row BEFORE
    " the rows that have its key: rebuilt first row first, the two rows of
    " key 1 changed places - on every delta, and the next "row 0" was the
    " other row
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"2":{"NAME":"X"}}}` )
                                                iv_name      = `MT_GRP_SORTED` ).
    DATA(lv_after) = replace( val  = lv_before
                              sub  = `C`
                              with = `X` ).
    cl_abap_unit_assert=>assert_equals( exp = lv_after
                                        act = lo_app->grp_sorted_names( ) ).
    cl_abap_unit_assert=>assert_false( lo_model->mv_client_stale ).

    " ... and a second one, into the group itself
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NAME":"Q"}}}` )
                                                iv_name      = `MT_GRP_SORTED` ).
    lv_after = replace( val  = lv_after
                        sub  = lv_first
                        with = `Q` ).
    cl_abap_unit_assert=>assert_equals( exp = lv_after
                                        act = lo_app->grp_sorted_names( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Q`
                                        act = lo_app->mt_grp_sorted[ 1 ]-name ).
    cl_abap_unit_assert=>assert_false( lo_model->mv_client_stale ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD whole_sorted_array_stale.

    " a table sent whole (a row added on the client): a sorted one holds
    " the rows by its key, whatever the order of the array - the client
    " still calls the first row of ITS array row 0, and has to be told
    DATA(lo_app) = typed_app( ).
    lo_app->mt_sorted = VALUE #( ( name = `A` ) ).
    DATA(lo_model) = typed_model( lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_sorted )
               iv_name  = `/MT_SORTED` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_tab )
               iv_name  = `/MT_TAB` ).

    model_in( lo_model )->main_json_to_attri( delta( `{"MT_SORTED":[{"NAME":"B"},{"NAME":"A"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_app->mt_sorted ) ).
    cl_abap_unit_assert=>assert_equals( exp = `A`
                                        act = lo_app->mt_sorted[ 1 ]-name ).
    cl_abap_unit_assert=>assert_true( lo_model->mv_client_stale ).

    " a standard table keeps the order it was sent in - nothing to tell
    lo_model->mv_client_stale = abap_false.
    model_in( lo_model )->main_json_to_attri( delta( `{"MT_TAB":[{"NAME":"B"},{"NAME":"A"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = lo_app->mt_tab[ 1 ]-name ).
    cl_abap_unit_assert=>assert_false( lo_model->mv_client_stale ).

  ENDMETHOD.

  METHOD delta_sorted_key_moves.

    " a unique key: the first row gets the highest key and is the last row
    " now. The client still calls it row 0 - it has to be told
    DATA(lo_app) = typed_app( ).
    lo_app->mt_sorted = VALUE #( ( name = `A` ) ( name = `B` ) ( name = `C` ) ).
    DATA(lo_model) = typed_model( lo_app ).

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NAME":"Z"}}}` )
                                                iv_name      = `MT_SORTED` ).
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = lo_app->mt_sorted[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `Z`
                                        act = lo_app->mt_sorted[ 3 ]-name ).
    cl_abap_unit_assert=>assert_true( lo_model->mv_client_stale ).

    " a key edit that keeps the row where it is moves nothing
    lo_app = typed_app( ).
    lo_app->mt_sorted = VALUE #( ( name = `A` ) ( name = `C` ) ).
    lo_model = typed_model( lo_app ).

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NAME":"B","PRICE":"1.00"}}}` )
                                                iv_name      = `MT_SORTED` ).
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = lo_app->mt_sorted[ 1 ]-name ).
    cl_abap_unit_assert=>assert_false( lo_model->mv_client_stale ).

    " a non-unique key: the moved row is reported, the group it left and
    " the rows it joins keep their order
    lo_app = typed_app( ).
    lo_app->mt_grp_sorted = VALUE #( ( grp = 1 name = `A` )
                                     ( grp = 1 name = `B` )
                                     ( grp = 1 name = `C` )
                                     ( grp = 2 name = `D` ) ).
    lo_model = typed_model( lo_app ).

    DATA(lv_first) = lo_app->mt_grp_sorted[ 1 ]-name.
    DATA(lv_rest) = condense( replace( val  = lo_app->grp_sorted_names( )
                                       sub  = lv_first
                                       with = `` ) ).

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"GRP":3}}}` )
                                                iv_name      = `MT_GRP_SORTED` ).
    cl_abap_unit_assert=>assert_equals( exp = |{ lv_rest } { lv_first }|
                                        act = lo_app->grp_sorted_names( ) ).
    cl_abap_unit_assert=>assert_true( lo_model->mv_client_stale ).

  ENDMETHOD.

  METHOD delta_hashed_order.

    " a hashed table has no sort order: its rows stay where they are, key
    " edit or not, and nothing is stale
    DATA(lo_app) = typed_app( ).
    lo_app->mt_grp_hashed = VALUE #( ( grp = 1 name = `A` )
                                     ( grp = 1 name = `B` )
                                     ( grp = 2 name = `C` ) ).
    DATA(lo_model) = typed_model( lo_app ).

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NAME":"Z"},"1":{"GRP":7}}}` )
                                                iv_name      = `MT_GRP_HASHED` ).
    cl_abap_unit_assert=>assert_equals( exp = `Z B C`
                                        act = lo_app->grp_hashed_names( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = lo_app->mt_grp_hashed[ name = `B` ]-grp ).
    cl_abap_unit_assert=>assert_false( lo_model->mv_client_stale ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_row_past_end.

    DATA(lo_app) = typed_app( ).
    DATA(lo_model) = typed_model( lo_app ).

    " row index 5 of a two-row table: no row is appended, and every cell of
    " the row is traced like a sorted-table row - it must not vanish without
    " an entry while the browser keeps showing the edit
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"4":{"PRICE":"1.00","NAME":"Ghost"}}}` )
                                                iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_app->mt_tab ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_model->mt_skipped ) ).
    DATA(ls_skip) = lo_model->mt_skipped[ field = `NAME` ]. "#EC CI_SORTSEQ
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
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_app->mt_tab[ 2 ]-t_pos ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lo_app->mt_tab[ 2 ]-t_pos[ 1 ]-qty ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    ls_skip = lo_model->mt_skipped[ 1 ].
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

    DATA(lo_app) = tree_app( ).
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).

    " what the client sends for an edit of /MT_TREE/0/S_ADR/CITY: the whole
    " structure, read from its current model - every component lands
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"S_ADR":{"CITY":"New Town","ZIP":"00000"}}}}` )
                                                iv_name      = `MT_TREE` ).
    cl_abap_unit_assert=>assert_equals( exp = `New Town`
                                        act = lo_app->mt_tree[ 1 ]-s_adr-city ).
    cl_abap_unit_assert=>assert_equals( exp = `00000`
                                        act = lo_app->mt_tree[ 1 ]-s_adr-zip ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a component the object leaves out is cleared, not kept: the cell is a
    " replace (see delta_apply_field). The client leaves out only what it
    " never received - an initial value under omit_initial - so for its own
    " requests the two readings agree; this pins which one the model takes
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"S_ADR":{"CITY":"Other Town"}}}}` )
                                                iv_name      = `MT_TREE` ).
    cl_abap_unit_assert=>assert_equals( exp = `Other Town`
                                        act = lo_app->mt_tree[ 1 ]-s_adr-city ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tree[ 1 ]-s_adr-zip ).
    " the sibling cells of the row are no part of the structure
    cl_abap_unit_assert=>assert_equals( exp = `Manager`
                                        act = lo_app->mt_tree[ 1 ]-user ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_app->mt_tree[ 1 ]-nodes ) ).

  ENDMETHOD.

  METHOD delta_kind_refused.

    " a cell whose column takes no value of the shape the wire carries is
    " traced and left alone, never assigned: a string into a REF TO data or
    " a scalar into a nested table is no class-based exception on a system
    " but a runtime error, so the skip has to be decided up front. The
    " reference cell needs no crafted request - ajson ships it as its plain
    " value, and an Input bound to it sends a string back
    bind( REF #( mo_app->mt_rows_ref ) ).
    DATA(lr_before) = mo_app->mt_rows_ref[ 1 ]-r_elem.
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MT_ROWS_REF":{"__delta":{"0":{"R_ELEM":"x"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 1
                                                                         act = lines( mo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `R_ELEM`
                                        act = mo_model->mt_skipped[ 1 ]-field ).
    cl_abap_unit_assert=>assert_equals( exp = `x`
                                        act = mo_model->mt_skipped[ 1 ]-value ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_app->mt_rows_ref[ 1 ]-r_elem = lr_before ) ).
    cl_abap_unit_assert=>assert_equals( exp = `cell-ref`
                                        act = mo_app->mt_rows_ref[ 1 ]-r_elem->* ).

    " a scalar into a nested table column, next to a digit-only key that
    " would address a component by position: the first is traced, the
    " second skipped, the row is untouched
    CLEAR mo_model->mt_skipped.
    bind( REF #( mo_app->mt_nested ) ).
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MT_NESTED":{"__delta":{"0":{"T_ITEMS":"x","0":"y"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 1
                                                                         act = lines( mo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `T_ITEMS`
                                        act = mo_model->mt_skipped[ 1 ]-field ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_app->mt_nested[ 1 ]-t_items ) ).
    cl_abap_unit_assert=>assert_equals( exp = `n1`
                                        act = mo_app->mt_nested[ 1 ]-id ).

  ENDMETHOD.

  METHOD delta_mass_edit.

    DATA(lo_app) = NEW ltcl_app_typed( ).
    DO 6 TIMES.
      INSERT VALUE #( name     = |row-{ sy-index }|
                      price    = sy-index * 100
                      t_pos    = VALUE #( ( qty = sy-index ) )
                      t_sorted = VALUE #( ( qty = 1 ) ) ) INTO TABLE lo_app->mt_tab.
    ENDDO.
    DATA(lo_model) = typed_model( lo_app ).

    " the select-all shape: one cell in every row - plus a price that does
    " not convert in the third, a nested standard-table cell under the
    " fourth and a nested SORTED table under the fifth
    DATA(lv_json) = `{"__delta":{`.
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
      cl_abap_unit_assert=>assert_equals( exp = |edited-{ sy-index }|
                                          act = lo_app->mt_tab[ sy-index ]-name ).
    ENDDO.
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '10.50' )
                                        act = CONV decfloat34( lo_app->mt_tab[ 1 ]-price ) ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '60.50' )
                                        act = CONV decfloat34( lo_app->mt_tab[ 6 ]-price ) ).
    " the refused price keeps its value - the good name in the SAME row was
    " written
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '300' )
                                        act = CONV decfloat34( lo_app->mt_tab[ 3 ]-price ) ).
    " the nested standard table took its cell, the nested sorted one too
    cl_abap_unit_assert=>assert_equals( exp = 9
                                        act = lo_app->mt_tab[ 4 ]-t_pos[ 1 ]-qty ).
    cl_abap_unit_assert=>assert_equals( exp = 5
                                        act = lo_app->mt_tab[ 5 ]-t_sorted[ 1 ]-qty ).
    " a cell the delta did not name is untouched, and no row came or went
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lo_app->mt_tab[ 2 ]-t_pos[ 1 ]-qty ).
    cl_abap_unit_assert=>assert_equals( exp = 6
                                        act = lines( lo_app->mt_tab ) ).

    " exactly the one refusal is traced, naming its cell
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lo_model->mt_skipped[ name  = `MT_TAB`
                                                                                 row   = 3
                                                                                 field = `PRICE`
                                                                                 value = `1,250.00` ] ) ) ). "#EC CI_SORTSEQ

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

    DATA(lo_app) = typed_app( ).
    " row 1 leaves all three initial, row 2 fills them
    lo_app->mt_tab[ 2 ]-dt = lv_date.
    lo_app->mt_tab[ 2 ]-tm = lv_time.
    lo_app->mt_tab[ 2 ]-ts = lv_ts.
    DATA(lo_model) = typed_model( lo_app ).
    DATA(lr_attri) = lo_model->main_attri_search( REF #( lo_app->mt_tab ) ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_TAB`.
    DATA(lv_out) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).

    " the client sends the table back whole (a row added or removed on the
    " client replaces the delta with the array)
    CLEAR lo_app->mt_tab.
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>parse( lv_out ) ) ).

    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_app->mt_tab ) ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lo_app->mt_tab[ 1 ]-dt IS INITIAL )
                                      msg = |an initial date came back as '{ lo_app->mt_tab[ 1 ]-dt }'| ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lo_app->mt_tab[ 1 ]-tm IS INITIAL )
                                      msg = |an initial time came back as '{ lo_app->mt_tab[ 1 ]-tm }'| ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab[ 1 ]-ts ).
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = lo_app->mt_tab[ 2 ]-dt ).
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = lo_app->mt_tab[ 2 ]-tm ).
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = lo_app->mt_tab[ 2 ]-ts ).
    " and the next render ships exactly what the first one did
    cl_abap_unit_assert=>assert_equals( exp = lv_out
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD delta_null_clears.

    DATA(lo_app) = typed_app( ).
    lo_app->mt_tab[ 1 ]-dt = '20240115'.
    lo_app->mt_tab[ 1 ]-tm = '123045'.
    lo_app->mt_tab[ 1 ]-ts = '20240115123045'.
    DATA(lo_model) = typed_model( lo_app ).

    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"NAME":null,"PRICE":null,"DT":null,"TM":null,"TS":null}}}` )
        iv_name      = `MT_TAB` ).

    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab[ 1 ]-name ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab[ 1 ]-price ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lo_app->mt_tab[ 1 ]-dt IS INITIAL )
                                      msg = |a null date became '{ lo_app->mt_tab[ 1 ]-dt }'| ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lo_app->mt_tab[ 1 ]-tm IS INITIAL )
                                      msg = |a null time became '{ lo_app->mt_tab[ 1 ]-tm }'| ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab[ 1 ]-ts ).
    " the other row and the nested table are not part of the delta
    cl_abap_unit_assert=>assert_equals( exp = `Monitor`
                                        act = lo_app->mt_tab[ 2 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_app->mt_tab[ 1 ]-t_pos ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD delta_number_kinds.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA(lo_app) = NEW ltcl_app_conv( ).
    lo_app->mt_row = VALUE #( ( qty = 7 text = `seven` ) ).
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).

    " a JSON number and a JSON string carry the same text to the cell: the
    " raw text converts, no binary float sits in between (0.1 stays 0.1)
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DEC":0.1,"NUMC":"42","BIG":"9007199254740993","PRICE":-12.5}}}` )
        iv_name      = `MT_ROW` ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '0.1' )
                                        act = lo_app->mt_row[ 1 ]-dec ).
    cl_abap_unit_assert=>assert_equals( exp = `00042`
                                        act = CONV string( lo_app->mt_row[ 1 ]-numc ) ).
    DATA lv_big TYPE p LENGTH 16 DECIMALS 0.
    lv_big = 9007199254740992.
    lv_big = lv_big + 1.
    cl_abap_unit_assert=>assert_equals( exp = lv_big
                                        act = lo_app->mt_row[ 1 ]-big ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '-12.5' )
                                        act = CONV decfloat34( lo_app->mt_row[ 1 ]-price ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " more decimals than the packed cell has: rounded half away from zero,
    " as the text-to-packed conversion does it - not cut off, not refused
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"PRICE":"1.235"}}}` )
        iv_name      = `MT_ROW` ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '1.24' )
                                        act = CONV decfloat34( lo_app->mt_row[ 1 ]-price ) ).
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"PRICE":"-1.235"}}}` )
        iv_name      = `MT_ROW` ).
    cl_abap_unit_assert=>assert_equals( exp = CONV decfloat34( '-1.24' )
                                        act = CONV decfloat34( lo_app->mt_row[ 1 ]-price ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a boolean into a number column is a refusal, traced, the old value
    " kept; into a boolean column it is the flag; into a text column the
    " text of the flag
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"QTY":true,"FLAG":true,"TEXT":true}}}` )
        iv_name      = `MT_ROW` ).
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = lo_app->mt_row[ 1 ]-qty ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = lo_app->mt_row[ 1 ]-flag ).
    cl_abap_unit_assert=>assert_equals( exp = CONV string( abap_true )
                                        act = lo_app->mt_row[ 1 ]-text ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `QTY`
                                        act = lo_model->mt_skipped[ 1 ]-field ).

  ENDMETHOD.

  METHOD delta_three_levels.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA(lo_app) = NEW ltcl_app_deep3( ).
    lo_app->mt_top = VALUE #( ( id    = `T1`
                                t_mid = VALUE #( ( name   = `M1`
                                                   t_leaf = VALUE #( ( qty = 1 txt = `L1` ) ) )
                                                 ( name   = `M2`
                                                   t_leaf = VALUE #( ( qty = 2 txt = `L2` )
                                                                     ( qty = 3 txt = `L3` ) ) ) ) ) ).
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).

    " row 1 / mid row 2 / leaf row 2: one cell lands, one is refused
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"T_MID":{"__delta":{"1":{"T_LEAF":{"__delta":{"1":{"TXT":"edited","QTY":"lots"}}}}}}}}}` )
        iv_name      = `MT_TOP` ).

    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = lo_app->mt_top[ 1 ]-t_mid[ 2 ]-t_leaf[ 2 ]-txt ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lo_app->mt_top[ 1 ]-t_mid[ 2 ]-t_leaf[ 2 ]-qty ).
    " nothing else moved
    cl_abap_unit_assert=>assert_equals( exp = `L2`
                                        act = lo_app->mt_top[ 1 ]-t_mid[ 2 ]-t_leaf[ 1 ]-txt ).
    cl_abap_unit_assert=>assert_equals( exp = `L1`
                                        act = lo_app->mt_top[ 1 ]-t_mid[ 1 ]-t_leaf[ 1 ]-txt ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_app->mt_top[ 1 ]-t_mid[ 2 ]-t_leaf ) ).

    " the trace names the innermost table by its full path, its row, and
    " the row of the table it sits in (the immediate parent, not the top)
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    DATA(ls_skip) = lo_model->mt_skipped[ 1 ].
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

    DATA(lo_app) = typed_app( ).
    DATA(lo_model) = typed_model( lo_app ).
    DATA(lr_attri) = lo_model->main_attri_search( REF #( lo_app->mt_tab ) ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_TAB`.

    " the client removed the first row: the array is the table now
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MT_TAB":[{"NAME":"Monitor","PRICE":"299.00","T_POS":[{"QTY":2}]}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 1
                                                                         act = lines( lo_app->mt_tab ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Monitor`
                                        act = lo_app->mt_tab[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lo_app->mt_tab[ 1 ]-t_pos[ 1 ]-qty ).

    " the client added two rows, one with a nested table of its own
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MT_TAB":[{"NAME":"Monitor"},{"NAME":"Mouse","T_POS":[{"QTY":4},{"QTY":5}]},{"NAME":"Pad"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 3
                                                                         act = lines( lo_app->mt_tab ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_app->mt_tab[ 2 ]-t_pos ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Pad`
                                        act = lo_app->mt_tab[ 3 ]-name ).
    " a whole value is the whole row: what the array leaves out is initial
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab[ 1 ]-price ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab[ 1 ]-t_pos ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " and the empty array empties it
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MT_TAB":[]}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD calendar_limits.

    DATA(lo_app) = typed_app( ).
    DATA(lo_model) = typed_model( lo_app ).
    DATA(lo_in) = model_in( lo_model ).
    lo_in->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"2000-02-29","TM":"23:59:59"},"1":{"DT":"00000000","TM":"000000"}}}` )
        iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_tab[ 2 ]-dt ).

    lo_in->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"1900-02-29","TM":"24:00:00"},"1":{"DT":"20230431","TM":"126000"}}}` )
        iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `20000229`
                                        act = CONV string( lo_app->mt_tab[ 1 ]-dt ) ).
    cl_abap_unit_assert=>assert_equals( exp = `235959`
                                        act = CONV string( lo_app->mt_tab[ 1 ]-tm ) ).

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
    lv_date = |20240100|.
    DATA(lo_app) = NEW ltcl_app_edge( ).
    lo_app->ms_form = VALUE #( name = `old`
                               dt   = lv_date
                               tm   = lv_time ).
    DATA(lo_model) = edge_model( lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_form )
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

    DATA(lo_app) = typed_app( ).
    lo_app->mt_tab[ 1 ]-dt = lv_date.
    lo_app->mt_tab[ 1 ]-tm = lv_time.
    lo_app->mt_tab[ 2 ]-dt = lv_date.
    DATA(lo_model) = typed_model( lo_app ).

    " what a DatePicker / TimePicker without valueFormat writes: its display
    " format. Assigned as text, `15.01.2024` would become the date `15.01.20`
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"15.01.2024","TM":"12.30"},"1":{"DT":"Jan 15, 2024","NAME":"kept"}}}` )
        iv_name      = `MT_TAB` ).

    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = lo_app->mt_tab[ 1 ]-dt ).
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = lo_app->mt_tab[ 1 ]-tm ).
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = lo_app->mt_tab[ 2 ]-dt ).
    " the good cell of the same row still lands
    cl_abap_unit_assert=>assert_equals( exp = `kept`
                                        act = lo_app->mt_tab[ 2 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lo_model->mt_skipped[ row   = 1
                                                                                 field = `DT`
                                                                                 value = `15.01.2024` ] ) ) ). "#EC CI_SORTSEQ
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lo_model->mt_skipped[ row   = 1
                                                                                 field = `TM`
                                                                                 value = `12.30` ] ) ) ). "#EC CI_SORTSEQ

    " A valid prefix does not excuse a stray suffix. A separator alone
    " does not clear a field either. Preserve the old values in both cases.
    CLEAR lo_model->mt_skipped.
    lo_app->mt_tab[ 2 ]-tm = lv_time.
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"2024-02-29xyz","TM":"12:30:46junk"},"1":{"DT":"---","TM":":"}}}` )
        iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = 4
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = lo_app->mt_tab[ 1 ]-dt ).
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = lo_app->mt_tab[ 1 ]-tm ).
    cl_abap_unit_assert=>assert_equals( exp = lv_date
                                        act = lo_app->mt_tab[ 2 ]-dt ).
    cl_abap_unit_assert=>assert_equals( exp = lv_time
                                        act = lo_app->mt_tab[ 2 ]-tm ).

    " Keep the T boundary accepted by ajson for a timestamp in a date.
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"2024-03-01T12:30:45Z"}}}` )
        iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = `20240301`
                                        act = CONV string( lo_app->mt_tab[ 1 ]-dt ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the two spellings that ARE read keep working: ISO and plain digits
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"DT":"2024-02-29","TM":"235959"}}}` )
        iv_name      = `MT_TAB` ).
    cl_abap_unit_assert=>assert_equals( exp = `20240229`
                                        act = CONV string( lo_app->mt_tab[ 1 ]-dt ) ).
    cl_abap_unit_assert=>assert_equals( exp = `235959`
                                        act = CONV string( lo_app->mt_tab[ 1 ]-tm ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the same rule for a bound scalar - the whole-value path shares it
    mo_app->mv_date = lv_date.
    bind( REF #( mo_app->mv_date ) ).
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( delta( `{"MV_DATE":"15.01.2024"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = lv_date
                                                                         act = mo_app->mv_date ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_DATE`
                                        act = mo_model->mt_skipped[ 1 ]-name ).

  ENDMETHOD.

  METHOD delta_on_structure.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA(lo_app) = NEW ltcl_app_deep3( ).
    lo_app->ms_head = VALUE #( qty = 1 txt = `head` ).
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).

    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"TXT":"edited"}}}` )
                                                iv_name      = `MS_HEAD` ).

    cl_abap_unit_assert=>assert_equals( exp = `head`
                                        act = lo_app->ms_head-txt ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MS_HEAD`
                                        act = lo_model->mt_skipped[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = `edited`
                                        act = lo_model->mt_skipped[ 1 ]-value ).

  ENDMETHOD.

  METHOD special_chars_round_trip.

    " non-ASCII built at run time - the source stays 7-bit: a-umlaut, the
    " euro sign and an emoji outside the BMP (a surrogate pair in JSON)
    DATA(lv_unicode) = /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( `C3A4E282ACF09F9880` ).
    DATA(lv_text) = |"double" 'single' \\\\ back\\slash / slash \{ brace \} </script>| &&
                 /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab &&
                 |{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }{ lv_unicode } trailing backslash \\|.

    DATA(lo_app) = typed_app( ).
    lo_app->mt_tab[ 1 ]-name = lv_text.
    DATA(lo_model) = typed_model( lo_app ).
    DATA(lr_attri) = lo_model->main_attri_search( REF #( lo_app->mt_tab ) ).
    lr_attri->bind        = abap_true.
    lr_attri->name_client = `/MT_TAB`.
    DATA(lv_out) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).

    " whole: out and in again, unchanged
    CLEAR lo_app->mt_tab.
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>parse( lv_out ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_text
                                        act = lo_app->mt_tab[ 1 ]-name ).

    " a row delta carries the same characters in the JSON escapes a browser
    " writes - \" \\ \/ \t \r\n, and \u00e4 for the a-umlaut
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MT_TAB":{"__delta":{"1":{"NAME":"q\"b\\s\/t\tn\r\nu\u00e4"}}}}` ) ).
    DATA(lv_exp) = |q"b\\s/t{ /z2ui5/cl_ui5_util_context=>cv_char_util_horizontal_tab }| &&
                |n{ /z2ui5/cl_ui5_util_context=>cv_char_util_cr_lf }| &&
                |u{ /z2ui5/cl_ui5_util_context=>conv_get_string_by_xstring( `C3A4` ) }|.
    cl_abap_unit_assert=>assert_equals( exp = lv_exp
                                        act = lo_app->mt_tab[ 2 ]-name ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD edge_model.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    result = NEW #( attri = lr_attri
                    app   = io_app ).

  ENDMETHOD.

  METHOD edge_bind.

    DATA(lr_attri) = io_model->main_attri_search( ir_val ).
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

    DATA(lo_app) = NEW ltcl_app_edge( ).
    lo_app->ms_form = VALUE #( name = `a`
                               dt   = '20240115'
                               tm   = '123000' ).
    lo_app->mt_line = VALUE #( ( id     = 1
                                 s_form = VALUE #( name = `l1`
                                                   dt   = '20240115'
                                                   tm   = '123000' ) ) ).
    lo_app->mt_form = VALUE #( ( name = `r1`
                                 dt   = '20240115' ) ).
    DATA(lo_model) = edge_model( lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_form )
               iv_name  = `/MS_FORM` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_line )
               iv_name  = `/MT_LINE` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_form )
               iv_name  = `/MT_FORM` ).

    " an emptied date and time are initial: ajson ships an initial one as
    " "", and assigned as it comes that would be a date of blanks on a system
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"b","DT":"","TM":""}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `b`
                                                                         act = lo_app->ms_form-name ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-dt ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " the blanks such a date goes out as come back initial - refusing them
    " would refuse the structure, and every later edit of it with them
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"c","DT":"    -  -  ","TM":"  :  :  "}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `c`
                                                                         act = lo_app->ms_form-name ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-dt ).
    cl_abap_unit_assert=>assert_initial( lo_app->ms_form-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " plain digits (valueFormat yyyyMMdd / HHmmss) read like the ISO form,
    " as a cell reads them
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"d","DT":"20240301","TM":"123000"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `20240301`
                                                                         act = CONV string( lo_app->ms_form-dt ) ).
    cl_abap_unit_assert=>assert_equals( exp = `123000`
                                        act = CONV string( lo_app->ms_form-tm ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " AJSON accepts the spelling alone. The calendar check must also
    " protect a whole structure, including the sibling field.
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"bad","DT":"2023-02-29"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `d`
                                        act = lo_app->ms_form-name ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    CLEAR lo_model->mt_skipped.

    " a date that is none still refuses the value - traced, the old one kept
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MS_FORM":{"NAME":"e","DT":"Jan 15, 2024"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `d`
                                                                         act = lo_app->ms_form-name ).
    cl_abap_unit_assert=>assert_equals( exp = `20240301`
                                        act = CONV string( lo_app->ms_form-dt ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    CLEAR lo_model->mt_skipped.

    " the same for a structure cell of a row ...
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri(
        delta( `{"MT_LINE":{"__delta":{"0":{"S_FORM":{"NAME":"l2","DT":"20240302","TM":""}}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `l2`
                                                                         act = lo_app->mt_line[ 1 ]-s_form-name ).
    cl_abap_unit_assert=>assert_equals( exp = `20240302`
                                        act = CONV string( lo_app->mt_line[ 1 ]-s_form-dt ) ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_line[ 1 ]-s_form-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " ... and for a whole table
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri(
        delta( `{"MT_FORM":[{"NAME":"r1","DT":""},{"NAME":"r2","DT":"20240102","TM":"  :  :  "}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 2
                                                                         act = lines( lo_app->mt_form ) ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_form[ 1 ]-dt ).
    cl_abap_unit_assert=>assert_equals( exp = `20240102`
                                        act = CONV string( lo_app->mt_form[ 2 ]-dt ) ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_form[ 2 ]-tm ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD whole_value_refs_kept.

    FIELD-SYMBOLS <inner> TYPE any.
    DATA lr_inner TYPE REF TO string.

    lr_inner = NEW #( `inner` ).
    DATA(lo_app) = NEW ltcl_app_edge( ).
    lo_app->ms_withref-name = `x`.
    lo_app->ms_withref-r = lr_inner.
    DATA(lo_model) = edge_model( lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_withref )
               iv_name  = `/MS_WITHREF` ).

    " what the client sends back when NAME is edited: the whole structure,
    " the data reference as ajson wrote it - its target's value, under a
    " lower-case name - and the object reference as null
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MS_WITHREF":{"NAME":"edited","r":"typed","O":null}}` ) ).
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
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MS_WITHREF":{"NAME":"again","O":null}}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).
    cl_abap_unit_assert=>assert_equals( exp = `again`
                                        act = lo_app->ms_withref-name ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_app->ms_withref-o = lo_app ) ).
    cl_abap_unit_assert=>assert_bound( lo_app->ms_withref-r ).

  ENDMETHOD.

  METHOD delta_ref_rows.

    DATA lr_row  TYPE REF TO ltcl_app_edge=>ty_s_row.
    DATA lr_none TYPE REF TO ltcl_app_edge=>ty_s_row.

    CREATE DATA lr_row.
    lr_row->name = `r1`.
    lr_row->qty  = 1.
    DATA(lo_app) = NEW ltcl_app_edge( ).
    INSERT lr_row INTO TABLE lo_app->mt_refs.
    INSERT lr_none INTO TABLE lo_app->mt_refs.
    DATA(lo_model) = edge_model( lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_refs )
               iv_name  = `/MT_REFS` ).

    " ajson writes the row a reference points to - that is what the client
    " edits, and where the cells go
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MT_REFS":{"__delta":{"0":{"NAME":"edited","QTY":7}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `edited`
                                                                         act = lr_row->name ).
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = lr_row->qty ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

    " a refused cell keeps its old value and is traced, and so is every
    " cell of a row whose reference points nowhere
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MT_REFS":{"__delta":{"0":{"QTY":"seven"},"1":{"NAME":"lost"}}}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = 7
                                                                         act = lr_row->qty ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lo_model->mt_skipped[ row   = 1
                                                                                 field = `QTY` ] ) ) ). "#EC CI_SORTSEQ
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lo_model->mt_skipped[ row   = 2
                                                                                 field = `NAME` ] ) ) ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD wide_numbers_quoted.

    DATA lv_path TYPE string.

    " every wide value set from its text, never copied from another
    " field: the transpiled runtime copies a packed through a double
    " (abap-check, section 4), a system does not
    DATA(lo_app) = NEW ltcl_app_edge( ).
    wide_fill( CHANGING cs_wide = lo_app->ms_wide ).
    wide_fill( CHANGING cs_wide = lo_app->ms_flat ).
    wide_fill( CHANGING cs_wide = lo_app->ms_deep-s_wide ).
    INSERT INITIAL LINE INTO TABLE lo_app->mt_wide ASSIGNING FIELD-SYMBOL(<row>).
    wide_fill( CHANGING cs_wide = <row> ).
    INSERT INITIAL LINE INTO TABLE lo_app->ms_deep-t_wide ASSIGNING <row>.
    wide_fill( CHANGING cs_wide = <row> ).
    lo_app->mv_big = '12.5'.
    DATA(lo_model) = edge_model( lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_wide-name )
               iv_name  = `/MS_WIDE/NAME` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_wide-changed_at )
               iv_name  = `/MS_WIDE/CHANGED_AT` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_flat )
               iv_name  = `/MS_FLAT` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_wide )
               iv_name  = `/MT_WIDE` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_deep )
               iv_name  = `/MS_DEEP` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mv_big )
               iv_name  = `/MV_BIG` ).

    DATA(lo_out) = delta( NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).

    " a number a double rounds goes out as text - a component bound on its
    " own, a flat structure and the rows of a table (the fast road), a deep
    " value (the general road)
    DATA(lt_quoted) = VALUE string_table( ( `/MS_WIDE/CHANGED_AT` )
                                          ( `/MS_FLAT/CHANGED_AT` )
                                          ( `/MT_WIDE/1/CHANGED_AT` )
                                          ( `/MS_DEEP/S_WIDE/CHANGED_AT` )
                                          ( `/MS_DEEP/T_WIDE/1/CHANGED_AT` ) ).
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
    DATA(lt_number) = VALUE string_table( ( `/MS_FLAT/PRICE` )
                                          ( `/MS_FLAT/RATIO` )
                                          ( `/MT_WIDE/1/PRICE` )
                                          ( `/MS_DEEP/S_WIDE/PRICE` )
                                          ( `/MS_DEEP/S_WIDE/RATIO` )
                                          ( `/MV_BIG` ) ).
    LOOP AT lt_number INTO lv_path.
      cl_abap_unit_assert=>assert_equals( exp = /z2ui5/if_ui5_ajs_types=>node_type-number
                                          act = lo_out->get_node_type( lv_path )
                                          msg = lv_path ).
    ENDLOOP.

    " the edit of a sibling sends the text back as it came: nothing moves
    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MS_WIDE":{"NAME":"b","CHANGED_AT":"20240115123045.1234567"},` &&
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

    DATA(lo_app) = NEW ltcl_app_edge( ).
    DATA(lo_model) = edge_model( lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mv_ro )
               iv_name  = `/MV_RO` ).

    cl_abap_unit_assert=>assert_false( lo_model->check_attri_read_only( `MV_BIG` ) ).
    " the transpiled runtime's RTTI leaves is_read_only empty (and does not
    " protect the attribute either) - the rest is what a system checks
    IF lo_model->check_attri_read_only( `MV_RO` ) = abap_false.
      RETURN.
    ENDIF.

    NEW /z2ui5/cl_ui5_srv_model_in( lo_model )->main_json_to_attri( delta( `{"MV_RO":"typed"}` ) ).
    cl_abap_unit_assert=>assert_initial( lo_app->mv_ro ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lo_model->mt_skipped[ name = `MV_RO` ] ) ) ). "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD wide_numbers_hash_omit.

    DATA ls_wide TYPE ltcl_app_edge=>ty_s_wide.

    DATA(lo_app) = NEW ltcl_app_edge( ).
    wide_fill( CHANGING cs_wide = ls_wide ).
    INSERT ls_wide INTO TABLE lo_app->mt_hash.
    ls_wide-name = `b`.
    INSERT ls_wide INTO TABLE lo_app->mt_hash.
    wide_fill( CHANGING cs_wide = lo_app->ms_omit ).
    DATA(lo_model) = edge_model( lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_hash )
               iv_name  = `/MT_HASH` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_omit )
               iv_name  = `/MS_OMIT` ).
    DATA(lr_omit) = lo_model->main_attri_search( REF #( lo_app->ms_omit ) ).
    lr_omit->custom_filter = NEW ltcl_keep_all( ).

    DATA(lo_out) = delta( NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).

    DATA(lt_quoted) = VALUE string_table( ( `/MT_HASH/1/CHANGED_AT` )
                                          ( `/MT_HASH/2/CHANGED_AT` )
                                          ( `/MS_OMIT/CHANGED_AT` ) ).
    LOOP AT lt_quoted INTO DATA(lv_path).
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

    DATA(lo_app) = NEW ltcl_app_conv( ).
    lo_app->mt_row = VALUE #( ( numc = '00042' ) ).
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).

    " a letter, a sign, a digit more than the field has places: assigned,
    " the first would lose the letter, the second keep the sign on the
    " transpiled runtime, the third lose its first digit - so each is
    " refused, the old value kept
    DATA(lt_refused) = VALUE string_table( ( `12a3` ) ( `-5` ) ( `123456` ) ).
    LOOP AT lt_refused INTO DATA(lv_value).
      CLEAR lo_model->mt_skipped.
      model_in( lo_model )->delta_apply_to_table(
          io_val_front = delta( |\{"__delta":\{"0":\{"NUMC":"{ lv_value }"\}\}\}| )
          iv_name      = `MT_ROW` ).
      cl_abap_unit_assert=>assert_equals( exp = `00042`
                                          act = CONV string( lo_app->mt_row[ 1 ]-numc )
                                          msg = lv_value ).
      cl_abap_unit_assert=>assert_equals( exp = lv_value
                                          act = lo_model->mt_skipped[ 1 ]-value ).
    ENDLOOP.

    " leading zeros are no digits of the value, and the emptied field is 0
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NUMC":"0000007"}}}` )
                                                iv_name      = `MT_ROW` ).
    cl_abap_unit_assert=>assert_equals( exp = `00007`
                                        act = CONV string( lo_app->mt_row[ 1 ]-numc ) ).
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NUMC":""}}}` )
                                                iv_name      = `MT_ROW` ).
    cl_abap_unit_assert=>assert_equals( exp = `00000`
                                        act = CONV string( lo_app->mt_row[ 1 ]-numc ) ).
    " blanks as well, as in a structure
    lo_app->mt_row[ 1 ]-numc = '00042'.
    model_in( lo_model )->delta_apply_to_table( io_val_front = delta( `{"__delta":{"0":{"NUMC":"  "}}}` )
                                                iv_name      = `MT_ROW` ).
    cl_abap_unit_assert=>assert_equals( exp = `00000`
                                        act = CONV string( lo_app->mt_row[ 1 ]-numc ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD char_overflow_refused.

    DATA(lo_app) = NEW ltcl_app_edge( ).
    lo_app->mv_code = 'OLD'.
    lo_app->ms_code = VALUE #( code = 'OLD'
                               name = `struct` ).
    lo_app->mt_code = VALUE #( ( code = 'OLD'
                                 name = `row` ) ).
    DATA(lo_model) = edge_model( lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mv_code )
               iv_name  = `/MV_CODE` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_code )
               iv_name  = `/MS_CODE` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_code )
               iv_name  = `/MT_CODE` ).

    " a cell: the field would keep `ABC` of `ABCDE` without a word - the
    " old value stands, the trace quotes what arrived, and the cell next
    " to it is taken as ever
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"CODE":"ABCDE","NAME":"new"}}}` )
        iv_name      = `MT_CODE` ).
    cl_abap_unit_assert=>assert_equals( exp = `OLD`
                                        act = CONV string( lo_app->mt_code[ 1 ]-code ) ).
    cl_abap_unit_assert=>assert_equals( exp = `new`
                                        act = lo_app->mt_code[ 1 ]-name ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).
    cl_abap_unit_assert=>assert_equals( exp = `CODE`
                                        act = lo_model->mt_skipped[ 1 ]-field ).
    cl_abap_unit_assert=>assert_equals( exp = `ABCDE`
                                        act = lo_model->mt_skipped[ 1 ]-value ).

    " a scalar attribute
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->main_json_to_attri( delta( `{"MV_CODE":"ABCDE"}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `OLD`
                                        act = CONV string( lo_app->mv_code ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).

    " a structure sent whole is refused whole, like any value of it that
    " does not convert
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->main_json_to_attri( delta( `{"MS_CODE":{"CODE":"ABCDE","NAME":"new"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `OLD`
                                        act = CONV string( lo_app->ms_code-code ) ).
    cl_abap_unit_assert=>assert_equals( exp = `struct`
                                        act = lo_app->ms_code-name ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).

    " ...and so is a table sent whole, whose rows are built anew
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->main_json_to_attri( delta( `{"MT_CODE":[{"CODE":"XY","NAME":"a"},{"CODE":"ABCDE","NAME":"b"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_app->mt_code ) ).
    cl_abap_unit_assert=>assert_equals( exp = `OLD`
                                        act = CONV string( lo_app->mt_code[ 1 ]-code ) ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).

    " what fits is taken on every road - trailing blanks are no characters
    " of a fixed-length text
    CLEAR lo_model->mt_skipped.
    model_in( lo_model )->main_json_to_attri(
        delta( `{"MV_CODE":"XY   ","MS_CODE":{"CODE":"XYZ  ","NAME":"n"},"MT_CODE":[{"CODE":"Q","NAME":"a"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `XY`
                                        act = CONV string( lo_app->mv_code ) ).
    cl_abap_unit_assert=>assert_equals( exp = `XYZ`
                                        act = CONV string( lo_app->ms_code-code ) ).
    cl_abap_unit_assert=>assert_equals( exp = `Q`
                                        act = CONV string( lo_app->mt_code[ 1 ]-code ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD instant_whole_value.

    " what toISOString( ) writes into a member of a structure, which is sent
    " whole: ajson refuses the fraction for a short TIMESTAMP, and with it
    " went the edit of the field next to it
    DATA(lo_app) = NEW ltcl_app_conv( ).
    lo_app->ms_row-text = `old`.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_row )
               iv_name  = `/MS_ROW` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_row )
               iv_name  = `/MT_ROW` ).
    DATA lv_ts  TYPE timestamp VALUE '20240115123059'.
    DATA lv_tsl TYPE timestampl VALUE '20240115123059.5'.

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
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = lo_app->mt_row[ 1 ]-ts ).
    cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                        act = lo_app->mt_row[ 2 ]-ts ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_row[ 3 ]-ts ).

  ENDMETHOD.

  METHOD instant_seven_digits.

    " the seventh digit of a fraction: in a structure sent whole for the
    " edit of another field, in a table sent whole and in a cell. Only a
    " system shows the digit - the transpiled runtime holds the number as a
    " double, which has no room for it
    DATA lv_tsl TYPE timestampl VALUE '20240115123045.1234567'.
    DATA(lo_app) = NEW ltcl_app_conv( ).
    lo_app->ms_row-tsl = lv_tsl.
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_row )
               iv_name  = `/MS_ROW` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_row )
               iv_name  = `/MT_ROW` ).
    model_in( lo_model )->main_json_to_attri(
        delta( `{"MS_ROW":{"TSL":"2024-01-15T12:30:45.1234567Z","TEXT":"new"},` &&
               `"MT_ROW":[{"TSL":"2024-01-15T12:30:45.1234567Z"},{"TSL":"2024-01-15T12:30:45.5Z"}]}` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `new`
                                        act = lo_app->ms_row-text ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tsl
                                        act = lo_app->ms_row-tsl ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tsl
                                        act = lo_app->mt_row[ 1 ]-tsl ).

    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"1":{"TSL":"2024-01-15T12:30:45.1234567Z"}}}` )
        iv_name      = `MT_ROW` ).
    cl_abap_unit_assert=>assert_equals( exp = lv_tsl
                                        act = lo_app->mt_row[ 2 ]-tsl ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD instant_refused.

    " a date or a time that does not exist: ajson converts it unchecked, on
    " a system into an initial timestamp. The old value stands, in a
    " structure and in a cell
    DATA lv_ts TYPE timestamp VALUE '20240115120000'.
    DATA(lo_app) = NEW ltcl_app_conv( ).
    lo_app->ms_row = VALUE #( ts   = lv_ts
                              text = `old` ).
    lo_app->mt_row = VALUE #( ( ts = lv_ts ) ).
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_row )
               iv_name  = `/MS_ROW` ).

    DATA(lt_refused) = VALUE string_table( ( `2024-13-45T12:30:59Z` ) ( `2023-02-29T12:30:59.5Z` ) ( `2024-01-15T25:00:00Z` ) ).
    LOOP AT lt_refused INTO DATA(lv_value).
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
      cl_abap_unit_assert=>assert_equals( exp = lv_ts
                                          act = lo_app->mt_row[ 1 ]-ts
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
    DATA(lo_app) = NEW ltcl_app_conv( ).
    lo_app->ms_row = VALUE #( price = '1.50'
                              text  = `old` ).
    lo_app->mt_row = VALUE #( ( price = '1.50' ) ).
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_row )
               iv_name  = `/MS_ROW` ).
    DATA lv_big TYPE p LENGTH 16 DECIMALS 0 VALUE '1000000000000000000000'.
    DATA lv_price TYPE p LENGTH 9 DECIMALS 2.

    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"PRICE":5e-7,"BIG":1e+21}}}` )
        iv_name      = `MT_ROW` ).
    cl_abap_unit_assert=>assert_initial( lo_app->mt_row[ 1 ]-price ).
    cl_abap_unit_assert=>assert_equals( exp = lv_big
                                        act = lo_app->mt_row[ 1 ]-big ).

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
    cl_abap_unit_assert=>assert_initial( lo_app->mt_row[ 1 ]-price ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( lo_model->mt_skipped ) ).

  ENDMETHOD.

  METHOD numc_whole_refused.

    " An Input bound to a member of a structure sends the structure whole,
    " and a table that gained a row is sent whole too: the numeric text in
    " them is judged like the one in a cell (delta_numc_refused)
    DATA(lo_app) = NEW ltcl_app_conv( ).
    lo_app->ms_row = VALUE #( numc = '00042'
                              text = `old` ).
    lo_app->mt_row = VALUE #( ( numc = '00042'
                                text = `old` ) ).
    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->ms_row )
               iv_name  = `/MS_ROW` ).
    edge_bind( io_model = lo_model
               ir_val   = REF #( lo_app->mt_row )
               iv_name  = `/MT_ROW` ).

    DATA(lt_refused) = VALUE string_table( ( `12a3` ) ( `-5` ) ( `123456` ) ).
    LOOP AT lt_refused INTO DATA(lv_value).
      CLEAR lo_model->mt_skipped.
      model_in( lo_model )->main_json_to_attri(
          delta( |\{"MS_ROW":\{"NUMC":"{ lv_value }","TEXT":"new"\},"MT_ROW":[\{"NUMC":"{ lv_value }","TEXT":"new"\}]\}| ) ).
      cl_abap_unit_assert=>assert_equals( exp = `00042`
                                          act = CONV string( lo_app->ms_row-numc )
                                          msg = lv_value ).
      cl_abap_unit_assert=>assert_equals( exp = `old`
                                          act = lo_app->ms_row-text
                                          msg = lv_value ).
      cl_abap_unit_assert=>assert_equals( exp = `00042`
                                          act = CONV string( lo_app->mt_row[ 1 ]-numc )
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
    cl_abap_unit_assert=>assert_equals( exp = `00007`
                                        act = CONV string( lo_app->ms_row-numc ) ).
    cl_abap_unit_assert=>assert_equals( exp = `s`
                                        act = lo_app->ms_row-text ).
    cl_abap_unit_assert=>assert_equals( exp = `00000`
                                        act = CONV string( lo_app->mt_row[ 1 ]-numc ) ).
    cl_abap_unit_assert=>assert_equals( exp = `00815`
                                        act = CONV string( lo_app->mt_row[ 2 ]-numc ) ).
    cl_abap_unit_assert=>assert_initial( lo_model->mt_skipped ).

  ENDMETHOD.

  METHOD member_name_selectors.

    DATA(lo_app) = NEW ltcl_app_edge( ).
    lo_app->mt_code = VALUE #( ( code   = 'ABC'
                                 name   = `row`
                                 s_form = VALUE #( name = `inner` ) ) ).
    DATA(lo_model) = edge_model( lo_app ).

    " a dynamic component name reads a selector, an offset and a position
    " out of a text on a system - none of them is a column, so none of
    " them is written, and none is a refused VALUE either
    model_in( lo_model )->delta_apply_to_table(
        io_val_front = delta( `{"__delta":{"0":{"S_FORM-NAME":"x","CODE+1(1)":"X","1":"ZZZ","NAME":"new"}}}` )
        iv_name      = `MT_CODE` ).
    cl_abap_unit_assert=>assert_equals( exp = `inner`
                                        act = lo_app->mt_code[ 1 ]-s_form-name ).
    cl_abap_unit_assert=>assert_equals( exp = `ABC`
                                        act = CONV string( lo_app->mt_code[ 1 ]-code ) ).
    cl_abap_unit_assert=>assert_equals( exp = `new`
                                        act = lo_app->mt_code[ 1 ]-name ).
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

    bind_all( ).
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).

    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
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

    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).
    inv_all( lv_before ).

  ENDMETHOD.

  METHOD roundtrip_new_instance.

    FIELD-SYMBOLS <tab>    TYPE STANDARD TABLE.
    FIELD-SYMBOLS <nested> TYPE any.

    bind_all( ).
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).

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
    cl_abap_unit_assert=>assert_equals( exp = `cell-ref`
                                        act = mo_app->mt_rows_ref[ 1 ]-r_elem->* ).
    cl_abap_unit_assert=>assert_equals( exp = `cell-obj`
                                        act = mo_app->mt_rows_ref[ 1 ]-o_obj->mv_inner ).
    cl_abap_unit_assert=>assert_equals( exp = `protected`
                                        act = mo_app->get_protected( ) ).
    " the rows of the descriptor table survive, the descriptors they held do
    " not (an RTTI descriptor is not serializable), and neither is an error
    cl_abap_unit_assert=>assert_equals( exp = 3
                                        act = lines( mo_app->mt_comp ) ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mt_comp[ 1 ]-type ).
    ASSIGN mo_app->mr_handle_nested->* TO <nested>.
    ASSIGN COMPONENT `T_ITEMS` OF STRUCTURE <nested> TO <tab>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).

  ENDMETHOD.

  METHOD second_roundtrip_clean.

    bind_all( ).
    roundtrip( ).
    DATA(lv_second) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).

    " the restored instance changes its data through the helper's reference
    " (sample 335) before the next draft; the change reaches the model of
    " the roundtrip after that, and the references stay one
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_sel TYPE ltcl_app_shapes=>ty_s_row_sel.
    ASSIGN mo_app->mo_inner->mr_shared->* TO <tab>.
    ls_sel-col1 = `appended after the restore`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    DATA(lv_changed) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_differs( exp = lv_second
                                         act = lv_changed ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_changed CS `"appended after the restore"` ) ).

    roundtrip( ).
    inv_all( lv_changed ).
    ASSIGN mo_app->mr_shared_a->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( <tab> ) ).

  ENDMETHOD.

  METHOD payload_two_documents.

    bind( mo_app->mr_shared_a ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).

    " type and data on the canonical row, each a document of its own
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_type ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_A` )-srtti_type ).

    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).
    inv_identity_shared( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_B` )-srtti_type ).

  ENDMETHOD.

  METHOD payload_one_document_old.

    FIELD-SYMBOLS <val> TYPE any.

    bind( mo_app->mr_shared_a ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).

    " rewrite the row in the legacy shape: one combined document and no
    " type of its own
    DATA(lr_row) = row_ref( `MR_SHARED_B` ).
    DATA(lr_val) = /z2ui5/cl_ui5_util_context=>xml_srtti_parse_pair( iv_type = lr_row->srtti_type
                                                                    iv_data = lr_row->srtti_data ).
    ASSIGN lr_val->* TO <val>.
    lr_row->srtti_data = legacy_document( <val> ).
    CLEAR lr_row->srtti_type.

    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_shared_a
                                       msg = `the one-document payload was not restored` ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_B` )-srtti_data ).
    inv_identity_shared( ).

  ENDMETHOD.

  METHOD legacy_document.

    DATA(lo_srtti) = /z2ui5/cl_ui5_util_context=>xml_srtti_descr( data ).
    CALL TRANSFORMATION id SOURCE srtti = lo_srtti dobj = data RESULT XML result.

  ENDMETHOD.

  METHOD payload_on_canonical_row.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    DATA ls_row TYPE ltcl_shp_inner=>ty_s_row.

    " the fixture's own shared table: the canonical row is MR_SHARED_B->*
    bind( mo_app->mr_shared_a ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MO_INNER->MR_SHARED` )-srtti_data ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).
    inv_identity_shared( ).

    " and the app where the nested reference sorts LAST: the payload lives
    " on the nested object's row and the outer references are re-pointed
    " from there
    DATA(lo_app) = NEW ltcl_app_shared_last( ).
    lo_app->mz_inner = NEW #( ).
    DATA(lo_tab) = CAST cl_abap_tabledescr( cl_abap_typedescr=>describe_by_data( lo_app->mz_inner->mt_own ) ).
    CREATE DATA lo_app->mr_table TYPE HANDLE lo_tab.
    ASSIGN lo_app->mr_table->* TO <tab>.
    ls_row-col1 = `shared`.
    INSERT ls_row INTO TABLE <tab>.
    lo_app->mr_table_tmp = lo_app->mr_table.
    lo_app->mz_inner->mr_shared = lo_app->mr_table.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).
    DATA(ls_bind) = lo_model->main_attri_search( lo_app->mr_table ).
    ls_bind->bind = abap_true.
    ls_bind->name_client = `/MR_TABLE`.
    cl_abap_unit_assert=>assert_equals( exp = `MZ_INNER->MR_SHARED->*`
                                        act = ls_bind->name ).
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).

    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_not_initial( lr_attri->*[ name = `MZ_INNER->MR_SHARED` ]-srtti_data ).
    cl_abap_unit_assert=>assert_initial( lr_attri->*[ name = `MR_TABLE` ]-srtti_data ).

    DATA(lv_app_xml)   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    DATA(lv_attri_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    lo_model = NEW #( attri = lr_attri
                      app   = lo_app ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_load( ).

    cl_abap_unit_assert=>assert_true( xsdbool( lo_app->mr_table = lo_app->mr_table_tmp ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_app->mr_table = lo_app->mz_inner->mr_shared ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD dead_objects_stay_quiet.

    bind_all( ).
    roundtrip( ).

    " S15 - not serializable, so gone; and nothing raised on the way
    cl_abap_unit_assert=>assert_not_bound( mo_app->mo_dead ).
    " the row it left behind carries no descriptor and is skipped by the
    " search instead of dumping it
    cl_abap_unit_assert=>assert_not_bound( row( `MO_DEAD->MV_TEXT` )-o_typedescr ).
    DATA(lr_attri) = mo_model->main_attri_search( REF #( mo_app->mv_string ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_STRING`
                                        act = lr_attri->name ).
    " a refresh drops the orphan rows for good
    mo_model->main_attri_refresh( ).
    cl_abap_unit_assert=>assert_false( row_exists( `MO_DEAD->MV_TEXT` ) ).

  ENDMETHOD.

  METHOD broken_payload_bound_loud.

    " the payload of a BOUND table is not what S-RTTI wrote (a system
    " upgrade, a type change): the load says so - the alternative is an
    " app running on a cleared reference and a view that comes back empty
    bind( mo_app->mr_handle_tab ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    DATA(lr_payload) = row_ref( `MR_HANDLE_TAB` ).
    lr_payload->srtti_data = `this is not the serialized type`.

    TRY.
        NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).
        cl_abap_unit_assert=>fail( `a failed restore of BOUND data must not pass silently` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        cl_abap_unit_assert=>assert_true( xsdbool( lx->get_text( ) CS `APP_STATE_RESTORE_ERROR` ) ).
        cl_abap_unit_assert=>assert_true( xsdbool( lx->get_text( ) CS `MR_HANDLE_TAB` ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD broken_payload_unbound_ok.

    " nothing reads it, so it keeps the lenient treatment - the payload
    " stays on the row (only a SUCCESSFUL restore clears it), the reference
    " the save cleared stays unbound, everything else is restored
    bind( REF #( mo_app->mv_string ) ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    DATA(lr_broken) = row_ref( `MR_ELEM` ).
    lr_broken->srtti_data = `this is not the serialized type`.

    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).

    cl_abap_unit_assert=>assert_not_initial( row( `MR_ELEM` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_handle_tab ).

  ENDMETHOD.

  METHOD attribute_gone_skipped.

    " the class lost an attribute since the draft was written: its rows are
    " skipped by every restore step, the rest comes back, and a bind on
    " what is left works
    bind_all( ).
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    DATA(lv_app_xml)   = /z2ui5/cl_ui5_util_context=>xml_stringify( mo_app ).
    DATA(lv_attri_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( mr_attri->* ).
    CLEAR mo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = mo_app ).
    CREATE DATA mr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = mr_attri->* ).
    " the rows of the attribute that is gone: a plain one, and a dref with
    " a payload nobody can put anywhere
    INSERT VALUE #( name            = `MV_GONE`
                    check_dissolved = abap_true
                    type_kind       = row( `MV_STRING` )-type_kind
                    kind            = row( `MV_STRING` )-kind
                    bind            = abap_true
                    name_client     = `/MV_GONE` ) INTO TABLE mr_attri->*.
    INSERT VALUE #( name            = `MR_GONE`
                    check_dissolved = abap_true
                    type_kind       = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
                    srtti_data      = `payload of a reference nobody has` ) INTO TABLE mr_attri->*.
    INSERT VALUE #( name            = `MR_GONE->*`
                    name_parent     = `MR_GONE`
                    check_dissolved = abap_true
                    type_kind       = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table
                    name_ref        = `MR_SHARED_B->*` ) INTO TABLE mr_attri->*.

    model_renew( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).

    inv_identity_shared( ).
    inv_search_finds_bound( ).
    " the model is the old one - MV_GONE has no value to ship
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD attribute_new_found.

    " the class gained an attribute since the draft was written: it has no
    " row yet, and the first bind on it finds it through a refresh - with
    " every earlier bind kept
    bind_all( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    DATA(lv_app_xml)   = /z2ui5/cl_ui5_util_context=>xml_stringify( mo_app ).
    DATA(lv_attri_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( mr_attri->* ).
    CLEAR mo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = mo_app ).
    CREATE DATA mr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = mr_attri->* ).
    DELETE mr_attri->* WHERE name = `MV_XSTR`.
    model_renew( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).

    DATA(lr_attri) = mo_model->main_attri_search( REF #( mo_app->mv_xstr ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_XSTR`
                                        act = lr_attri->name ).
    inv_search_finds_bound( ).

  ENDMETHOD.

  METHOD class_swap_before_load.

    " roundtrip 1: the host renders sub-app A and binds A's table
    DATA(lo_host) = NEW ltcl_app_host( ).
    DATA(lo_a) = NEW ltcl_shp_sub_a( ).
    lo_a->mo_layout = NEW #( ).
    lo_a->fill( ).
    lo_host->mo_app = lo_a.
    lo_host->mv_selectedkey = `1`.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_host ).
    DATA(ls_bind) = lo_model->main_attri_search( REF #( lo_host->mv_selectedkey ) ).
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
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_save_srtti( ).
    DATA(lv_app_xml)   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_host ).
    DATA(lv_attri_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_host ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    DATA(lo_b) = NEW ltcl_shp_sub_b( ).
    lo_b->mo_lay = NEW #( ).
    lo_b->fill( ).
    lo_host->mo_app = lo_b.
    lo_model = NEW #( attri = lr_attri
                      app   = lo_host ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_load( ).
    cl_abap_unit_assert=>assert_not_bound( lr_attri->*[ name = `MO_APP->MO_LAYOUT->MV_INNER` ]-o_typedescr ).

    " the host's own bind first - it walks the A rows of its own kind and
    " must not dump on the first one without a descriptor
    ls_bind = lo_model->main_attri_search( REF #( lo_host->mv_selectedkey ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MV_SELECTEDKEY`
                                        act = ls_bind->name ).
    " then B's table: not in mt_attri, so the search refreshes and finds it
    ls_bind = lo_model->main_attri_search( lo_b->mt_data ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_APP->MT_DATA->*`
                                        act = ls_bind->name ).
    " the refresh dropped A's rows - nothing of the old class lingers
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lr_attri->*[ name = `MO_APP->MT_TABLE->*` ] ) ) ).

  ENDMETHOD.

  METHOD class_swap_after_load.

    " the same switch AFTER the restore (the sample's own order: restore,
    " then the tab event creates B), and the draft roundtrip that follows
    DATA(lo_host) = NEW ltcl_app_host( ).
    DATA(lo_a) = NEW ltcl_shp_sub_a( ).
    lo_a->mo_layout = NEW #( ).
    lo_a->fill( ).
    lo_host->mo_app = lo_a.

    DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_host ).
    DATA(ls_bind) = lo_model->main_attri_search( lo_a->mt_table ).
    ls_bind->bind = abap_true.
    ls_bind->name_client = `/MO_APP_MT_TABLE`.

    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_save_srtti( ).
    DATA(lv_app_xml)   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_host ).
    DATA(lv_attri_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_host ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    lo_model = NEW #( attri = lr_attri
                      app   = lo_host ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_load( ).

    DATA(lo_b) = NEW ltcl_shp_sub_b( ).
    lo_b->mo_lay = NEW #( ).
    lo_b->fill( ).
    lo_host->mo_app = lo_b.
    ls_bind = lo_model->main_attri_search( lo_b->mt_data ).
    ls_bind->bind = abap_true.
    ls_bind->name_client = `/MO_APP_MT_DATA`.
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_before CS `"MO_APP_MT_DATA"` ) ).

    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_save_srtti( ).
    lv_app_xml   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_host ).
    lv_attri_xml = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_host ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    lo_model = NEW #( attri = lr_attri
                      app   = lo_host ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_load( ).

    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ) ).
    DATA lo_b_restored TYPE REF TO ltcl_shp_sub_b.
    lo_b_restored ?= lo_host->mo_app.
    cl_abap_unit_assert=>assert_bound( lo_b_restored->mt_data ).
    cl_abap_unit_assert=>assert_true( xsdbool( lo_b_restored->mt_data = lo_b_restored->mo_lay->mr_shared ) ).
    ls_bind = lo_model->main_attri_search( lo_b_restored->mt_data ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_APP->MT_DATA->*`
                                        act = ls_bind->name ).

  ENDMETHOD.

  METHOD bind_options_survive.

    " the filter and the json flag travel in mt_attri - a filter class that
    " is not serializable is refused at bind time (srv_bind)
    CLEAR mo_app->ms_flat-col1.
    DATA(lr_flat) = bind( REF #( mo_app->ms_flat ) ).
    lr_flat->custom_filter = NEW ltcl_shp_filter( ).
    mo_app->mv_string = `{"sap.app":{"type":"card"}}`.
    DATA(lr_json) = bind( REF #( mo_app->mv_string ) ).
    lr_json->check_json = abap_true.
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_before CS `"COL2"` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_before CS `"COL1"` ) ).

    roundtrip( ).

    cl_abap_unit_assert=>assert_bound( row( `MS_FLAT` )-custom_filter ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MV_STRING` )-check_json ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD markup_survives.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_sel TYPE ltcl_app_shapes=>ty_s_row_sel.

    " markup in a typed attribute (asXML) and in a cell of the runtime-built
    " table (S-RTTI inside asXML) - both serializations escape and unescape
    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    ls_sel-col1 = mo_app->mv_markup.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    bind( REF #( mo_app->mv_markup ) ).
    bind( mo_app->mr_handle_tab ).
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    DATA(lv_markup) = mo_app->mv_markup.

    roundtrip( ).

    cl_abap_unit_assert=>assert_equals( exp = lv_markup
                                        act = mo_app->mv_markup ).
    inv_json_unchanged( lv_before ).

  ENDMETHOD.

  METHOD cell_bind_after_restore.

    bind_all( ).
    roundtrip( ).

    " the binder works on the container: the restored app and the restored
    " attribute table, exactly what the next render's _bind( ) sees
    DATA(lo_cont) = NEW /z2ui5/cl_ui5_app_cont( ).
    lo_cont->mo_app   = mo_app.
    lo_cont->mt_attri = mr_attri.
    DATA(lo_bind) = NEW /z2ui5/cl_ui5_srv_bind( lo_cont ).

    " row 1 of the helper's own table, the layout row of sample 332
    DATA(lr_row) = REF #( mo_app->mo_inner->mt_own[ 1 ] ).
    DATA(lv_path) = lo_bind->main( val    = REF #( lr_row->col1 )
                                   config = VALUE #( tab       = REF #( mo_app->mo_inner->mt_own )
                                                     tab_index = 1 ) ).
    cl_abap_unit_assert=>assert_equals( exp = `{/MO_INNER_MT_OWN/0/COL1}`
                                        act = lv_path ).

    " ...and a cell of the runtime-built table behind the generic reference
    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    ASSIGN mo_app->mr_handle_tab->* TO <tab>.
    ASSIGN <tab>[ 2 ] TO <row>.
    cl_abap_unit_assert=>assert_true( xsdbool( <row> IS ASSIGNED ) ).
    ASSIGN COMPONENT `COL1` OF STRUCTURE <row> TO FIELD-SYMBOL(<cell>).
    cl_abap_unit_assert=>assert_subrc( ).
    lv_path = lo_bind->main( val    = REF #( <cell> )
                             config = VALUE #( tab       = mo_app->mr_handle_tab
                                               tab_index = 2 ) ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lv_path CP `{/*/1/COL1}` )
                                      msg = |cell path after restore: { lv_path }| ).

  ENDMETHOD.

  METHOD interface_and_obj_table.

    DATA(lo_other) = NEW ltcl_app_shapes( ).
    lo_other->mv_string = `other`.
    mo_app->mi_app = lo_other.
    bind( REF #( lo_other->mv_string ) ).
    bind( REF #( mo_app->mv_string ) ).
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).

    roundtrip( ).

    " S28 - the interface-typed reference and the instance behind it
    DATA lo_restored TYPE REF TO ltcl_app_shapes.
    lo_restored ?= mo_app->mi_app.
    cl_abap_unit_assert=>assert_equals( exp = `other`
                                        act = lo_restored->mv_string ).
    " S29 - the table of objects, row by row
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( mo_app->mt_apps ) ).
    cl_abap_unit_assert=>assert_equals( exp = `in-table`
                                        act = mo_app->mt_apps[ 1 ]->mv_inner ).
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
    cl_abap_unit_assert=>assert_true( row_exists( `MR_REF_REF->*->*` ) ).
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

    " roundtrip 1: the alias into mt_std, as the fixture has it
    bind_all( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MR_ALIAS_TAB->*` )-name_ref ).

    " main( ) of roundtrip 2: the app lets go of the alias
    CLEAR mo_app->mr_alias_tab.

    " the save drops the alias the child row carried - nothing to re-point
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_ALIAS_TAB->*` )-name_ref ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).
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

    " roundtrip 1: the reference is INITIAL when the rows are dissolved
    CLEAR mo_app->mr_alias_tab.
    bind_all( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_false( row_exists( `MR_ALIAS_TAB->*` ) ).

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
    lt_exp = VALUE #( ( col1 = `late` col2 = 7 ) ).
    cl_abap_unit_assert=>assert_equals( exp = lt_exp
                                        act = <tab> ).

  ENDMETHOD.

  METHOD shared_object_one_payload.

    bind_all( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).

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
    DATA(lt_rows) = NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_rows( ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->*`
                                        act = lt_rows[ name = `MR_SHARED_STRUC_A` ]-name_ref ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_ELEM_B->*`
                                        act = lt_rows[ name = `MR_SHARED_ELEM_A` ]-name_ref ).

    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).
    inv_identity_shared( ).

  ENDMETHOD.

  METHOD shared_object_parted.

    FIELD-SYMBOLS <elem>  TYPE any.
    FIELD-SYMBOLS <struc> TYPE any.
    FIELD-SYMBOLS <id>    TYPE any.
    DATA lr_own TYPE REF TO data.

    " roundtrip 1: the references share, as the fixture has them
    bind_all( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->*`
                                        act = row( `MR_SHARED_STRUC_A` )-name_ref ).

    " main( ) of roundtrip 2: the first reference at the structure gets an
    " object of its own - and so does the OWNER of the value
    DATA(lo_struc) = CAST cl_abap_structdescr( /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( mo_app->mr_shared_struc_b ) ).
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
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_A` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_A->ID` )-name_ref ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_STRUC_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_STRUC_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_B->*`
                                        act = row( `MO_INNER->MO_DEEPER->MR_SHARED` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_ELEM_A` )-name_ref ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_ELEM_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_ELEM_B` )-srtti_data ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).

    " ...and the draft read into a new instance follows
    roundtrip( ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_shared_struc_a ).
    cl_abap_unit_assert=>assert_false( xsdbool( mo_app->mr_shared_struc_a = mo_app->mr_shared_struc_b ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_app->mr_shared_struc_b = mo_app->mo_inner->mo_deeper->mr_shared ) ).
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
    cl_abap_unit_assert=>assert_false( xsdbool( mo_app->mr_shared_elem_a = mo_app->mr_shared_elem_b ) ).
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

    " roundtrip 1: the references share, as the fixture has them
    bind_all( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).

    " main( ) of roundtrip 2: the app lets go of the reference that owns
    " the structure
    CLEAR mo_app->mr_shared_struc_b.

    " the save: the payload moves to the next owner, the third reference
    " names that one
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_A` )-name_ref ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_STRUC_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_STRUC_B` )-srtti_data ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_STRUC_A->*`
                                        act = row( `MO_INNER->MO_DEEPER->MR_SHARED` )-name_ref ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->mr_shared_struc_b ).

    " ...and the draft read into a new instance: the cleared reference
    " stays cleared, the other two share the structure
    roundtrip( ).
    cl_abap_unit_assert=>assert_not_bound( act = mo_app->mr_shared_struc_b
                                           msg = `the restore pointed the cleared reference at the shared structure again` ).
    cl_abap_unit_assert=>assert_bound( act = mo_app->mr_shared_struc_a
                                       msg = `the structure went with the reference that owned it` ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_app->mr_shared_struc_a = mo_app->mo_inner->mo_deeper->mr_shared ) ).
    ASSIGN mo_app->mr_shared_struc_a->* TO <struc>.
    ASSIGN COMPONENT `ID` OF STRUCTURE <struc> TO <id>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `shared-struc`
                                        act = <id> ).

  ENDMETHOD.

  METHOD shared_object_joined_late.

    FIELD-SYMBOLS <elem> TYPE any.

    " roundtrip 1: mr_elem alone at its value, bound; mr_ref_ref initial
    bind_all( ).
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_initial( row( `MR_ELEM` )-name_ref ).

    " main( ) of roundtrip 2: a second reference at the same value - one
    " that sorts after the first, so it is the owner from now on
    mo_app->mr_ref_ref = mo_app->mr_elem.

    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_REF_REF->*`
                                        act = row( `MR_ELEM` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_ELEM` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_REF_REF` )-srtti_data ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).

    " the draft read into a new instance: one object, and the row that was
    " bound before the second reference came is read and written as before
    roundtrip( ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mr_elem = mo_app->mr_ref_ref )
                                      msg = `mr_ref_ref is a copy` ).
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = row( `MR_ELEM->*` )-bind ).
    inv_json_unchanged( lv_before ).
    ASSIGN mo_app->mr_ref_ref->* TO <elem>.
    <elem> = `written through the late reference`.
    DATA(lv_after) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_after CS `"written through the late reference"` ) ).

  ENDMETHOD.

  METHOD shared_object_broken_loud.

    " the bound row is MR_ELEM->*, the payload sits on the reference that
    " owns the object since the second roundtrip, MR_REF_REF
    bind( mo_app->mr_elem ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).
    mo_app->mr_ref_ref = mo_app->mr_elem.
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_REF_REF->*`
                                        act = row( `MR_ELEM` )-name_ref ).
    DATA(lr_payload) = row_ref( `MR_REF_REF` ).
    lr_payload->srtti_data = `this is not the serialized type`.

    TRY.
        NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).
        cl_abap_unit_assert=>fail( `a failed restore of BOUND data must not pass silently` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        cl_abap_unit_assert=>assert_true( xsdbool( lx->get_text( ) CS `APP_STATE_RESTORE_ERROR` ) ).
        cl_abap_unit_assert=>assert_true( xsdbool( lx->get_text( ) CS `MR_REF_REF` ) ).
    ENDTRY.

  ENDMETHOD.

  METHOD alias_repointed_survives.

    FIELD-SYMBOLS <tab> TYPE STANDARD TABLE.
    FIELD-SYMBOLS <row> TYPE any.
    DATA ls_sel TYPE ltcl_app_shapes=>ty_s_row_sel.
    DATA lr_own TYPE REF TO data.

    " roundtrip 1: the alias into mt_std, the shared trio, as the fixture
    " has them
    bind_all( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MR_ALIAS_TAB->*` )-name_ref ).

    " main( ) of roundtrip 2: the alias points INTO the helper's table now,
    " the first of the shared references at a table of its own
    mo_app->mr_alias_tab = REF #( mo_app->mo_inner->mt_own ).
    DATA(lo_tab) = CAST cl_abap_tabledescr( /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( mo_app->mr_shared_b ) ).
    CREATE DATA lr_own TYPE HANDLE lo_tab.
    ASSIGN lr_own->* TO <tab>.
    ls_sel-col1 = `own`.
    INSERT INITIAL LINE INTO TABLE <tab> ASSIGNING <row>.
    MOVE-CORRESPONDING ls_sel TO <row>.
    mo_app->mr_shared_a = lr_own.

    " the render: the alias binds as its NEW owner, the parted reference
    " as a row of its own
    DATA(lr_alias) = bind( mo_app->mr_alias_tab ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MT_OWN`
                                        act = lr_alias->name ).
    DATA(lr_own_row) = bind( mo_app->mr_shared_a ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_A->*`
                                        act = lr_own_row->name ).
    DATA(lv_changed) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_changed CS `"own"` ) ).

    " the save: the rows say what the references say now - the typed table
    " stays the owner, the reference the alias; the parted one carries a
    " payload of its own
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MT_OWN`
                                        act = row( `MR_ALIAS_TAB->*` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MO_INNER->MT_OWN` )-name_ref ).
    cl_abap_unit_assert=>assert_initial( row( `MR_SHARED_A->*` )-name_ref ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_A` )-srtti_data ).
    cl_abap_unit_assert=>assert_not_initial( row( `MR_SHARED_B` )-srtti_data ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).

    " ...and the draft read into a new instance follows the new targets
    roundtrip( ).
    DATA(lr_own_tab) = REF #( mo_app->mo_inner->mt_own ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( mo_app->mr_alias_tab = lr_own_tab )
                                      msg = `the restore pointed the alias at its old owner` ).
    cl_abap_unit_assert=>assert_bound( mo_app->mr_shared_a ).
    ASSIGN mo_app->mr_shared_a->* TO <tab>.
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = lines( <tab> ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( mo_app->mr_shared_a = mo_app->mr_shared_b ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_app->mr_shared_b = mo_app->mo_inner->mr_shared ) ).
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

    " roundtrip 1 on the live instance
    bind_all( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).

    " main( ) of roundtrip 2: the three references to the shared table are
    " pointed at a NEW table of the same line type, the elementary
    " reference is created again - no draft was read, the rows stay
    DATA(lo_tab) = CAST cl_abap_tabledescr( /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( mo_app->mr_shared_a ) ).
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
    DATA(lr_shared) = bind( mo_app->mo_inner->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_SHARED_B->*`
                                        act = lr_shared->name ).
    DATA(lr_elem) = bind( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_ELEM->*`
                                        act = lr_elem->name ).
    DATA(lv_changed) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_changed CS `"re-created"` ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_changed CS `"elem-2"` ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( lv_changed CS `"shared"` ) ).

    " the draft of roundtrip 2, restored in place: the new data, the three
    " references one object again - and, with the save handing the same
    " objects back, the very object main( ) created
    DATA(lr_elem_2) = mo_app->mr_elem.
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_reattach( ).
    inv_all( lv_changed ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_app->mr_shared_a = lr_new ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_app->mr_elem = lr_elem_2 ) ).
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

    bind_all( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).

    " main( ) of roundtrip 2: the elementary reference is created again
    " with ANOTHER type - the row MR_ELEM->* still describes a string
    CREATE DATA mo_app->mr_elem TYPE i.
    ASSIGN mo_app->mr_elem->* TO <elem>.
    <elem> = 7.

    " the render binds it: the row, not a dump on the stale description,
    " described as what it is now, the binding it carried kept
    DATA(lr_attri) = bind( mo_app->mr_elem ).
    cl_abap_unit_assert=>assert_equals( exp = `MR_ELEM->*`
                                        act = lr_attri->name ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>typekind_int
                                        act = lr_attri->type_kind ).
    DATA(lv_changed) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_changed CS `"MR_ELEM_D":7` ) ).

    " the draft of that roundtrip brings the integer back, as an integer
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).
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

    bind_all( ).
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).

    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    DATA(lv_payloads_1) = 0.
    LOOP AT mr_attri->* TRANSPORTING NO FIELDS WHERE srtti_data IS NOT INITIAL. "#EC CI_SORTSEQ
      lv_payloads_1 = lv_payloads_1 + 1.
    ENDLOOP.
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).
    DATA(lt_rows) = mr_attri->*.

    " a second save right away - nothing ran on the app in between
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    DATA(lv_payloads_2) = 0.
    LOOP AT mr_attri->* TRANSPORTING NO FIELDS WHERE srtti_data IS NOT INITIAL. "#EC CI_SORTSEQ
      lv_payloads_2 = lv_payloads_2 + 1.
    ENDLOOP.
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).

    " the same payloads, the same rows: names, owners, bindings, client
    " names, kinds - and the same model and data behind them
    cl_abap_unit_assert=>assert_true( xsdbool( lv_payloads_1 > 0 ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_payloads_1
                                        act = lv_payloads_2 ).
    cl_abap_unit_assert=>assert_equals( exp = lines( lt_rows )
                                        act = lines( mr_attri->* ) ).
    LOOP AT lt_rows REFERENCE INTO DATA(lr_old).
      DATA(lr_now) = row_ref( lr_old->name ).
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

    bind_all( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).

    " main( ): the chain grows by one helper that points INTO the app -
    " created after the rows were dissolved, so no row knows it yet
    DATA(lo_late) = NEW ltcl_shp_inner( ).
    lo_late->mv_inner  = `late`.
    lo_late->mr_shared = REF #( mo_app->mt_std ).
    mo_app->mo_inner->mo_deeper->mo_deeper = lo_late.

    " the render binds the helper's value and the table through its
    " reference: the value as its own row, the table as the OWNER's
    DATA(lr_value) = bind( REF #( lo_late->mv_inner ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_INNER->MO_DEEPER->MO_DEEPER->MV_INNER`
                                        act = lr_value->name ).
    DATA(lr_table) = mo_model->main_attri_search( lo_late->mr_shared ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = lr_table->name ).
    cl_abap_unit_assert=>assert_equals( exp = `MT_STD`
                                        act = row( `MO_INNER->MO_DEEPER->MO_DEEPER->MR_SHARED->*` )-name_ref ).
    DATA(lv_changed) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( xsdbool( lv_changed CS `"late"` ) ).

    " the save keeps the alias an alias: restored in place and from a new
    " instance it points INTO mt_std again, not at a copy
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).
    inv_all( lv_changed ).
    DATA(lr_std) = REF #( mo_app->mt_std ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_app->mo_inner->mo_deeper->mo_deeper->mr_shared = lr_std ) ).

    roundtrip( ).
    inv_all( lv_changed ).
    lr_std = REF #( mo_app->mt_std ).
    cl_abap_unit_assert=>assert_true( xsdbool( mo_app->mo_inner->mo_deeper->mo_deeper->mr_shared = lr_std ) ).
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
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.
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
    ms_nested-id      = `n1`.
    ms_nested-t_items = VALUE #( ( col1 = `a` col2 = 1 ) ).
    mr_alias = REF #( ms_nested ).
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

    lo_app = NEW #( ).
    lo_app->fill( ).
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).

    " the table bound through the alias, as _bind( mr_alias->t_items ) does
    ASSIGN lo_app->mr_alias->* TO <struc>.
    ASSIGN COMPONENT `T_ITEMS` OF STRUCTURE <struc> TO <tab>.
    cl_abap_unit_assert=>assert_subrc( ).
    DATA(lr_row) = lo_model->main_attri_search( REF #( <tab> ) ).
    lr_row->bind        = abap_true.
    lr_row->name_client = `/T_ITEMS`.

    " the draft roundtrip as the container runs it
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_save_srtti( ).
    DATA(lv_app_xml)   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    DATA(lv_attri_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    lo_model = NEW #( attri = lr_attri
                      app   = lo_app ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_load( ).

    " the alias points at the STRUCTURE again, not at its table component
    cl_abap_unit_assert=>assert_bound( act = lo_app->mr_alias
                                       msg = `alias lost across the draft` ).
    DATA(lo_descr) = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( lo_app->mr_alias ).
    cl_abap_unit_assert=>assert_equals( exp = cl_abap_typedescr=>kind_struct
                                        act = lo_descr->kind
                                        msg = |alias re-pointed - it derefs to kind { lo_descr->kind } ({ lo_descr->absolute_name })| ).
    DATA(lr_struc) = REF #( lo_app->ms_nested ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lo_app->mr_alias = lr_struc )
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
    mr_alias = REF #( ms_nested ).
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

    lo_app = NEW #( ).
    lo_app->fill( ).
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).

    " the first save of an app that bound nothing yet - the save's own
    " dissolve creates the rows, so the inherited name_ref is still there
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_save_srtti( ).
    DATA(lv_app_xml)   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    DATA(lv_attri_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    lo_model = NEW #( attri = lr_attri
                      app   = lo_app ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_load( ).

    DATA(lr_self) = REF #( lo_app->ms_nested-r_val ).
    cl_abap_unit_assert=>assert_bound( act = lo_app->ms_nested-r_val
                                       msg = `r_val lost across the draft` ).
    cl_abap_unit_assert=>assert_false( act = xsdbool( lo_app->ms_nested-r_val = lr_self )
                                       msg = `r_val points at itself` ).
    ASSIGN lo_app->ms_nested-r_val->* TO <lv_val>.
    cl_abap_unit_assert=>assert_subrc( ).
    cl_abap_unit_assert=>assert_equals( exp = `payload`
                                        act = <lv_val> ).
    DATA(lr_struc) = REF #( lo_app->ms_nested ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lo_app->mr_alias = lr_struc )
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
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.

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
    ma_tab = VALUE #( ( col1 = `a` ) ).
    mr_a   = REF #( ma_tab ).
    mr_b   = REF #( ma_tab ).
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

    lo_app = NEW #( ).
    lo_app->fill( ).
    CREATE DATA lr_attri.
    DATA(lo_model) = NEW /z2ui5/cl_ui5_srv_model( attri = lr_attri
                                                 app   = lo_app ).

    " the table bound through the FIRST reference, as _bind( mr_a->* ) does
    ASSIGN lo_app->mr_a->* TO <tab>.
    DATA(lr_row) = lo_model->main_attri_search( REF #( <tab> ) ).
    lr_row->bind        = abap_true.
    lr_row->name_client = `/MA_TAB`.

    " every alias names the typed owner, none names the other reference
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_save_srtti( ).
    LOOP AT lr_attri->* REFERENCE INTO DATA(lr_alias) "#EC CI_SORTSEQ
         WHERE name_ref IS NOT INITIAL.
      cl_abap_unit_assert=>assert_equals( exp = `MA_TAB`
                                          act = lr_alias->name_ref
                                          msg = |{ lr_alias->name } names { lr_alias->name_ref }| ).
    ENDLOOP.

    " the draft roundtrip as the container runs it
    DATA(lv_app_xml)   = /z2ui5/cl_ui5_util_context=>xml_stringify( lo_app ).
    DATA(lv_attri_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( lr_attri->* ).
    CLEAR lo_app.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = lo_app ).
    CREATE DATA lr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = lr_attri->* ).
    lo_model = NEW #( attri = lr_attri
                      app   = lo_app ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_load( ).

    DATA(lr_tab) = REF #( lo_app->ma_tab ).
    cl_abap_unit_assert=>assert_bound( act = lo_app->mr_a
                                       msg = `mr_a lost across the draft` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lo_app->mr_a = lr_tab )
                                      msg = `mr_a no longer points at ma_tab` ).
    cl_abap_unit_assert=>assert_bound( act = lo_app->mr_b
                                       msg = `mr_b lost across the draft` ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lo_app->mr_b = lr_tab )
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
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.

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
    DATA(lo_sub) = NEW ltcl_app_sub_view( ).
    lo_sub->mt_table       = VALUE #( ( carrid = `LH` ) ( carrid = `UA` ) ).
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

    mo_host = NEW #( ).
    mo_host->mv_selectedkey = `1`.
    mo_host->render( ).
    CREATE DATA mr_attri.
    mo_model = NEW #( attri = mr_attri
                      app   = mo_host ).

  ENDMETHOD.

  METHOD row_exists.

    result = xsdbool( line_exists( mr_attri->*[ name = iv_name ] ) ).

  ENDMETHOD.

  METHOD rows_under.

    LOOP AT mr_attri->* TRANSPORTING NO FIELDS "#EC CI_SORTSEQ
         WHERE name CP |{ iv_prefix }*|.
      result = result + 1.
    ENDLOOP.

  ENDMETHOD.

  METHOD subapp_binds_under_host.

    mo_host->create_sub_app( ).
    mo_model->main_attri_refresh( ).

    " the row is the HOST's - the sub-app is reached through MO_APP, so that
    " is the name the draft saves and the model writes back into
    DATA(lo_sub) = CAST ltcl_app_sub_view( mo_host->mo_app ).
    DATA(lr_row) = mo_model->main_attri_search( REF #( lo_sub->mt_table ) ).
    cl_abap_unit_assert=>assert_equals( exp = `MO_APP->MT_TABLE`
                                        act = lr_row->name ).

    lr_row->bind        = abap_true.
    lr_row->name_client = `/MT_TABLE`.
    DATA(lv_json) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).
    cl_abap_unit_assert=>assert_true( act = xsdbool( lv_json CS `"LH"` )
                                      msg = `the sub-app's rows never reached the host's model` ).

    " ...and the way back lands in the sub-app instance, not in a copy
    DATA(lo_front) = CAST /z2ui5/if_ui5_ajs( /z2ui5/cl_ui5_ajs=>parse( lv_json ) ).
    lo_front->set( iv_path = `/MT_TABLE/1/CARRID`
                   iv_val  = `AA` ).
    NEW /z2ui5/cl_ui5_srv_model_in( mo_model )->main_json_to_attri( lo_front ).
    cl_abap_unit_assert=>assert_equals( exp = `AA`
                                        act = lo_sub->mt_table[ 1 ]-carrid ).

  ENDMETHOD.

  METHOD subapp_created_late_found.

    " roundtrip 1: the host renders and binds its own attribute; no sub-app
    " exists yet, so nothing of it can be in the rows
    DATA(lr_key) = mo_model->main_attri_search( REF #( mo_host->mv_selectedkey ) ).
    lr_key->bind        = abap_true.
    lr_key->name_client = `/MV_SELECTEDKEY`.
    cl_abap_unit_assert=>assert_false( row_exists( `MO_APP->MT_TABLE` ) ).

    " the tab switch creates it, inside the same request
    mo_host->create_sub_app( ).
    mo_model->main_attri_refresh( ).

    cl_abap_unit_assert=>assert_true( row_exists( `MO_APP->MT_TABLE` ) ).
    " the host's own binding is untouched by the refresh
    cl_abap_unit_assert=>assert_equals( exp = abap_true
                                        act = mr_attri->*[ name = `MV_SELECTEDKEY` ]-bind ).

  ENDMETHOD.

  METHOD builder_carries_no_rows.

    mo_model->main_attri_refresh( ).

    " the reference itself is a row - it is a public attribute of the app
    cl_abap_unit_assert=>assert_true( act = row_exists( `MO_MAIN_PAGE` )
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
    DATA(lo_node) = mo_host->mo_main_page.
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
    cl_abap_unit_assert=>assert_true( row_exists( `MO_APP->MT_TABLE` ) ).

  ENDMETHOD.

  METHOD host_survives_roundtrip.

    mo_host->create_sub_app( ).
    DATA(lo_live) = CAST ltcl_app_sub_view( mo_host->mo_app ).
    DATA(lr_row) = mo_model->main_attri_search( REF #( lo_live->mt_table ) ).
    lr_row->bind        = abap_true.
    lr_row->name_client = `/MT_TABLE`.
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ).

    " the draft as the container writes and reads it
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_save_srtti( ).
    DATA(lv_app_xml)   = /z2ui5/cl_ui5_util_context=>xml_stringify( mo_host ).
    DATA(lv_attri_xml) = /z2ui5/cl_ui5_util_context=>xml_stringify( mr_attri->* ).
    CLEAR mo_host.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_app_xml
                                          IMPORTING any = mo_host ).
    CREATE DATA mr_attri.
    /z2ui5/cl_ui5_util_context=>xml_parse( EXPORTING xml = lv_attri_xml
                                          IMPORTING any = mr_attri->* ).
    mo_model = NEW #( attri = mr_attri
                      app   = mo_host ).
    NEW /z2ui5/cl_ui5_srv_model_db( mo_model )->main_attri_db_load( ).

    " the builder is not serializable and does not come back - and its
    " absence took nothing with it
    cl_abap_unit_assert=>assert_not_bound( act = mo_host->mo_main_page
                                           msg = `a view builder came back from a draft` ).
    " the sub-app did come back, as its own class, with its data
    cl_abap_unit_assert=>assert_bound( act = mo_host->mo_app
                                       msg = `the sub-app was lost across the draft` ).
    DATA(lo_back) = CAST ltcl_app_sub_view( mo_host->mo_app ).
    cl_abap_unit_assert=>assert_not_bound( act = lo_back->mo_parent_page
                                           msg = `the sub-app's page reference came back` ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lo_back->mt_table ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( mo_model )->main_json_stringify( ) ).

  ENDMETHOD.

ENDCLASS.


INTERFACE lif_intf_attr.
  TYPES:
    BEGIN OF ty_s_row,
      name TYPE string,
      qty  TYPE i,
    END OF ty_s_row.
  TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH EMPTY KEY.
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

    mo_app = NEW #( ).
    mo_app->mo_state = NEW #( ).
    mo_app->mi_state = NEW ltcl_intf_impl( ).
    mo_cont = NEW #( ).
    mo_cont->mo_app = mo_app.
    mo_bind = NEW #( mo_cont ).

  ENDMETHOD.

  METHOD bind.

    result = mo_bind->main( val    = ir_val
                            config = VALUE #( path_only = abap_true ) ).

  ENDMETHOD.

  METHOD model.

    result = NEW /z2ui5/cl_ui5_srv_model( attri = mo_cont->mt_attri
                                         app   = mo_app ).

  ENDMETHOD.

  METHOD intf_rows.

    LOOP AT mo_cont->mt_attri->* TRANSPORTING NO FIELDS WHERE name CA `~`. "#EC CI_SORTSEQ
      result = result + 1.
    ENDLOOP.

  ENDMETHOD.

  METHOD intf_attribute_bound.

    cl_abap_unit_assert=>assert_equals( exp = `/MV_OWN`
                                        act = bind( REF #( mo_app->mv_own ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( REF #( mo_app->lif_intf_attr~mv_intf ) ) ).
    " a second bind finds the row the first one created
    cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( REF #( mo_app->lif_intf_attr~mv_intf ) ) ).
    " and the class attribute keeps its path
    cl_abap_unit_assert=>assert_equals( exp = `/MV_OWN`
                                        act = bind( REF #( mo_app->mv_own ) ) ).

  ENDMETHOD.

  METHOD class_attribute_stays_lean.

    " the app implements three interfaces - none of their attributes is
    " dissolved while nothing binds one
    bind( REF #( mo_app->mv_own ) ).
    cl_abap_unit_assert=>assert_equals( exp = 0
                                        act = intf_rows( ) ).

  ENDMETHOD.

  METHOD intf_reference_bound.

    " a reference typed with the interface, no alias: the class of the
    " object behind it declares nothing of its own
    cl_abap_unit_assert=>assert_equals( exp = `/MI_STATE/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( REF #( mo_app->mi_state->mv_intf ) ) ).
    " an object reference, its interface attribute spelled out
    cl_abap_unit_assert=>assert_equals( exp = `/MO_STATE/LIF_INTF_ATTR~MV_INTF`
                                        act = bind( REF #( mo_app->mo_state->lif_intf_attr~mv_intf ) ) ).

  ENDMETHOD.

  METHOD intf_struct_and_table.

    cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MS_INTF/NAME`
                                        act = bind( REF #( mo_app->lif_intf_attr~ms_intf-name ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MT_INTF`
                                        act = bind( REF #( mo_app->lif_intf_attr~mt_intf ) ) ).
    " a constant of the interface is no row
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( mo_cont->mt_attri->*[ name = `LIF_INTF_ATTR~C_CONST` ] ) ) ).

  ENDMETHOD.

  METHOD intf_model_out_and_back.

    mo_app->lif_intf_attr~mv_intf = `out`.
    mo_app->lif_intf_attr~mt_intf = VALUE #( ( name = `A` qty = 1 ) ( name = `B` qty = 2 ) ).
    mo_app->mi_state->mv_intf = `ref-out`.
    bind( REF #( mo_app->lif_intf_attr~mv_intf ) ).
    bind( REF #( mo_app->lif_intf_attr~mt_intf ) ).
    bind( REF #( mo_app->mi_state->mv_intf ) ).

    DATA(li_doc) = /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( model( ) )->main_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = `out`
                                        act = li_doc->get_string( `/LIF_INTF_ATTR~MV_INTF` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `B`
                                        act = li_doc->get_string( `/LIF_INTF_ATTR~MT_INTF/2/NAME` ) ).
    cl_abap_unit_assert=>assert_equals( exp = `ref-out`
                                        act = li_doc->get_string( `/MI_STATE/LIF_INTF_ATTR~MV_INTF` ) ).

    " back in: a whole value, a row delta and a value behind the reference
    NEW /z2ui5/cl_ui5_srv_model_in( model( ) )->main_json_to_attri( /z2ui5/cl_ui5_ajs=>parse(
        `{"LIF_INTF_ATTR~MV_INTF":"in","LIF_INTF_ATTR~MT_INTF":{"__delta":{"1":{"QTY":7}}},` &&
        `"MI_STATE":{"LIF_INTF_ATTR~MV_INTF":"ref-in"}}` ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `in`
                                                                         act = mo_app->lif_intf_attr~mv_intf ).
    cl_abap_unit_assert=>assert_equals( exp = 7
                                        act = mo_app->lif_intf_attr~mt_intf[ 2 ]-qty ).
    cl_abap_unit_assert=>assert_equals( exp = 1
                                        act = mo_app->lif_intf_attr~mt_intf[ 1 ]-qty ).
    cl_abap_unit_assert=>assert_equals( exp = `ref-in`
                                        act = mo_app->mi_state->mv_intf ).

  ENDMETHOD.

  METHOD intf_namespaced_level.

    " a namespaced interface - `/NS/IF~ATTR`, no local interface can be
    " named so - becomes a level of the model like every namespace
    " (z2ui5_cl_ui5_srv_bind=>get_client_name, ltcl_01_path): the row is
    " given that client name, and the value travels out and back under it
    mo_app->lif_intf_attr~mv_intf = `out`.
    bind( REF #( mo_app->lif_intf_attr~mv_intf ) ).
    mo_cont->mt_attri->*[ name = `LIF_INTF_ATTR~MV_INTF` ]-name_client = `/NS/LIF_INTF_ATTR~MV_INTF`.

    cl_abap_unit_assert=>assert_equals( exp = `{"NS":{"LIF_INTF_ATTR~MV_INTF":"out"}}`
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( model( ) )->main_json_stringify( ) ).

    NEW /z2ui5/cl_ui5_srv_model_in( model( ) )->main_json_to_attri( /z2ui5/cl_ui5_ajs=>parse( `{"NS":{"LIF_INTF_ATTR~MV_INTF":"in"}}` ) ).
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
    DATA(lv_path) = bind( REF #( mo_app->lif_intf_alias~mv_shared ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_path
                                        act = bind( alias_ref( ) ) ).
    " with the interface rows on (another interface attribute was looked
    " for), still the same row
    bind( REF #( mo_app->lif_intf_attr~mv_intf ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_path
                                        act = bind( REF #( mo_app->lif_intf_alias~mv_shared ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = lv_path
                                        act = bind( alias_ref( ) ) ).
    DATA(lv_alias_row) = xsdbool( line_exists( mo_cont->mt_attri->*[ name = `MV_SHARED` ] ) ).
    DATA(lv_intf_row) = xsdbool( line_exists( mo_cont->mt_attri->*[ name = `LIF_INTF_ALIAS~MV_SHARED` ] ) ).
    cl_abap_unit_assert=>assert_differs( exp = lv_alias_row
                                         act = lv_intf_row ).

    " written once, out and back
    DATA(lr_alias) = alias_ref( ).
    lr_alias->* = `out`.
    DATA(lv_member) = substring( val = lv_path
                                 off = 1 ).
    DATA(li_doc) = /z2ui5/cl_ui5_ajs=>parse( NEW /z2ui5/cl_ui5_srv_mdl_out( model( ) )->main_json_stringify( ) ).
    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( li_doc->members( `/` ) ) ).
    cl_abap_unit_assert=>assert_equals( exp = `out`
                                        act = li_doc->get_string( lv_path ) ).
    NEW /z2ui5/cl_ui5_srv_model_in( model( ) )->main_json_to_attri( /z2ui5/cl_ui5_ajs=>parse( |\{"{ lv_member }":"in"\}| ) ).
    cl_abap_unit_assert=>assert_equals( exp                                  = `in`
                                                                         act = mo_app->lif_intf_alias~mv_shared ).

  ENDMETHOD.

  METHOD alias_ref.
    result = REF #( mo_app->mv_shared ).
  ENDMETHOD.

  METHOD alias_dedupe_by_reference.

    " the class pass wrote the alias's row - the interface spelling of the
    " same data object is not added next to it, another one is
    DATA lt_result TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    INSERT VALUE #( name = `MV_SHARED` ) INTO TABLE lt_result.
    DATA(lt_descr) = VALUE abap_attrdescr_tab(
        ( name = `LIF_INTF_ALIAS~MV_SHARED` visibility = /z2ui5/cl_ui5_util_context=>cv_objectdescr_public is_interface = abap_true )
        ( name = `LIF_INTF_ATTR~MV_INTF`    visibility = /z2ui5/cl_ui5_util_context=>cv_objectdescr_public is_interface = abap_true ) ).

    model( )->diss_oref_intf( EXPORTING it_attri  = lt_descr
                                        iv_prefix = ``
                                        iv_parent = ``
                              CHANGING  ct_result = lt_result ).

    cl_abap_unit_assert=>assert_equals( exp = 2
                                        act = lines( lt_result ) ).
    cl_abap_unit_assert=>assert_false( xsdbool( line_exists( lt_result[ name = `LIF_INTF_ALIAS~MV_SHARED` ] ) ) ).
    cl_abap_unit_assert=>assert_true( xsdbool( line_exists( lt_result[ name = `LIF_INTF_ATTR~MV_INTF` ] ) ) ).

  ENDMETHOD.

  METHOD intf_survives_refresh.

    bind( REF #( mo_app->lif_intf_attr~mv_intf ) ).

    " the next roundtrip: a fresh model instance over the draft's rows,
    " rebuilt - the bound interface row is found again, bound
    DATA(lo_model) = model( ).
    lo_model->main_attri_refresh( ).
    cl_abap_unit_assert=>assert_equals(
        exp = abap_true
        act = mo_cont->mt_attri->*[ name = `LIF_INTF_ATTR~MV_INTF` ]-bind ).
    DATA(lr_row) = lo_model->main_attri_search( REF #( mo_app->lif_intf_attr~mv_intf ) ).
    cl_abap_unit_assert=>assert_equals( exp = `LIF_INTF_ATTR~MV_INTF`
                                        act = lr_row->name ).

  ENDMETHOD.

  METHOD intf_dref_save_load.

    FIELD-SYMBOLS <tab> TYPE lif_intf_attr=>ty_t_row.

    " CREATE DATA ... LIKE, not NEW: the downport writes the NEW of a type
    " of a local interface as CREATE OBJECT ... TYPE lif_intf_attr, and the
    " transpiled runtime refuses CREATE DATA ... TYPE lif_intf_attr=>ty_t_row
    CREATE DATA mo_app->lif_intf_attr~mr_intf LIKE mo_app->lif_intf_attr~mt_intf.
    ASSIGN mo_app->lif_intf_attr~mr_intf->* TO <tab>.
    INSERT VALUE #( name = `R`
                    qty  = 3 ) INTO TABLE <tab>.
    cl_abap_unit_assert=>assert_equals( exp = `/LIF_INTF_ATTR~MR_INTF/*`
                                        act = bind( REF #( <tab> ) ) ).

    " the draft: the data reference is detached and its payload written,
    " the load puts it back - by the row's name, `~` and all
    DATA(lo_model) = model( ).
    DATA(lv_before) = NEW /z2ui5/cl_ui5_srv_mdl_out( lo_model )->main_json_stringify( ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_save_srtti( ).
    cl_abap_unit_assert=>assert_not_bound( mo_app->lif_intf_attr~mr_intf ).
    NEW /z2ui5/cl_ui5_srv_model_db( lo_model )->main_attri_db_load( ).
    cl_abap_unit_assert=>assert_bound( mo_app->lif_intf_attr~mr_intf ).
    cl_abap_unit_assert=>assert_equals( exp = lv_before
                                        act = NEW /z2ui5/cl_ui5_srv_mdl_out( model( ) )->main_json_stringify( ) ).

  ENDMETHOD.

  METHOD no_attribute_still_refused.

    DATA lv_local TYPE string.

    TRY.
        bind( REF #( lv_local ) ).
        cl_abap_unit_assert=>fail( `a local variable is no attribute` ).
      CATCH /z2ui5/cx_ui5_util_error INTO DATA(lx).
        cl_abap_unit_assert=>assert_true( act = xsdbool( lx->get_text( ) CS `BINDING_ERROR` )
                                          msg = lx->get_text( ) ).
    ENDTRY.

  ENDMETHOD.

ENDCLASS.
