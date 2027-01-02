CLASS /z2ui5/cl_ui5_srv_model DEFINITION PUBLIC CREATE PUBLIC.

  PUBLIC SECTION.

    METHODS constructor
      IMPORTING
        attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri
        app   TYPE REF TO object.

    METHODS main_attri_search
      IMPORTING
        val           TYPE REF TO data
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    METHODS main_attri_refresh.

    DATA mt_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA mo_app   TYPE REF TO object.

    "! The table cells this parse could not apply - one entry per delta cell
    "! whose value would not convert (delta_apply_field's CATCH), whose column
    "! takes no value of that shape at all (delta_check_refused), or whose row
    "! sits in a table that cannot take the delta (delta_skip_nodes: no table
    "! at all, or a keyed table whose key the edit makes a duplicate) or past
    "! the table's end (delta_skip_row). The instance is created per roundtrip
    "! (z2ui5_cl_ui5_app_cont->create_model), so the list covers exactly one
    "! model parse; the caller hands it to the app as client->get( )-t_model_skipped.
    DATA mt_skipped TYPE /z2ui5/if_client=>ty_t_model_skip.

    "! This parse left a bound value in a shape the client's model does not
    "! have: a row delta moved a row of a sorted table (an edited sort key -
    "! z2ui5_cl_ui5_srv_model_in=>delta_apply_keyed), and the client still
    "! addresses its rows by the old position. Per parse, like mt_skipped;
    "! the caller turns it into a model push with the response
    "! (z2ui5_cl_ui5_app_cont->mv_model_client_stale)
    DATA mv_client_stale TYPE abap_bool.

    "! a component name `/ABC/FIELD` split into its namespace `ABC` and
    "! its name `FIELD` - both empty for a name without a namespace
    CLASS-METHODS ns_split
      IMPORTING
        iv_name  TYPE string
      EXPORTING
        ev_ns    TYPE string
        ev_field TYPE string.

    " The rows BELOW a struct alias, any depth - `<alias>-><path>` - get
    " `<owner>-<path>` as their name_ref (iv_to = the owner's name and a
    " `-`), or none (iv_to initial). Recursive over the parent key: a
    " component's components sit one level down under their own parent
    " row. Recursive so that a leaf two levels below the reference binds
    " under the owner's path, not under its own
    METHODS refs_below_set
      IMPORTING
        iv_parent TYPE string
        iv_from   TYPE string
        iv_to     TYPE string.

    METHODS attri_get_val_ref
      IMPORTING
        iv_path       TYPE clike
      RETURNING
        VALUE(result) TYPE REF TO data.

    "! Is the attribute behind this row name a READ-ONLY attribute of the
    "! object it belongs to (the app, or an object reached through `->`)?
    "! The framework reaches it from outside its class, so it holds a
    "! write-protected data object there - a write through it is the runtime
    "! error MOVE_TO_LIT_NOTALLOWED_NODATA, which no CATCH stops. The data a
    "! read-only REFERENCE points to (`MR_X->*`) is no such attribute
    METHODS check_attri_read_only
      IMPORTING
        iv_name       TYPE clike
      RETURNING
        VALUE(result) TYPE abap_bool.

    METHODS dissolve.

    TYPES:
      BEGIN OF ty_s_ref_idx,
        name TYPE string,
        ref  TYPE REF TO data,
      END OF ty_s_ref_idx.
    " NO secondary key on ref, although the binding search scans this
    " table for it (attri_search): a sorted secondary key on a REF TO data
    " component is accepted by every abaplint target and refused by the
    " transpiled runtime, whose secondary index sorts the rows by
    " comparing the references' targets (@abaplint/runtime 2.13.91:
    " "table, no header line" from compare/lt on the first keyed loop) -
    " so the unit suite cannot run it. Re-check on the next runtime bump
    TYPES ty_t_ref_idx TYPE SORTED TABLE OF ty_s_ref_idx WITH UNIQUE KEY name.

    " the references main_attri_db_save_srtti cleared, by attribute path -
    " what main_attri_reattach puts back
    DATA mt_detached TYPE ty_t_ref_idx.

    " Can this row be an ALIAS - a row that names another as its owner and
    " is pointed at the owner's data object on the restore? Only the deref
    " of a data reference (`<name>->*`) can: a reference can be re-pointed,
    " a typed attribute cannot. Pairing a typed table as the alias of a
    " reference would leave the restore trying to write a data reference
    " into the typed attribute's parent
    METHODS check_alias_capable
      IMPORTING
        iv_name       TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.

  PROTECTED SECTION.
    " check_attri_read_only: the READ-ONLY attribute names of one owner
    " object (the app: an empty owner), asked once per instance
    TYPES:
      BEGIN OF ty_s_read_only,
        owner TYPE string,
        names TYPE string_table,
      END OF ty_s_read_only.
    TYPES temp2_8bd1d4b785 TYPE HASHED TABLE OF ty_s_read_only WITH UNIQUE KEY owner.
DATA mt_read_only TYPE temp2_8bd1d4b785.

    " how many REFERENCE hops (`->`) a dissolved name may carry - the bound
    " that ends a cyclic object graph (an attribute pointing back at its
    " owner). Structure nesting (`-`) is finite by itself and not counted
    CONSTANTS max_dissolve_depth TYPE i VALUE 5.
    " how many passes one dissolve( ) makes at most - one pass per level, so
    " this only has to exceed the deepest structure an app nests plus the
    " reference hops above; sample 138 binds a leaf eight components down
    CONSTANTS max_dissolve_passes TYPE i VALUE 25.

    METHODS attri_update_entry_refs.
    METHODS attri_update_refs_children
      IMPORTING
        ir_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    METHODS attri_search
      IMPORTING
        val           TYPE REF TO data
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    "! the scan of the binding search over the rows of the sought kind -
    "! either the rows this instance has not resolved yet (iv_indexed =
    "! abap_false) or the ones it has (abap_true), each confirmed by a fresh
    "! ASSIGN and put into the index
    METHODS attri_search_scan
      IMPORTING
        io_descr      TYPE REF TO cl_abap_typedescr
        ir_val        TYPE REF TO data
        iv_indexed    TYPE abap_bool
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    METHODS dissolve_run.

    METHODS diss_struc
      IMPORTING
        ir_attri      TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_types=>ty_t_attri.

    METHODS diss_dref
      IMPORTING
        ir_attri      TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_types=>ty_t_attri.

    METHODS diss_oref
      IMPORTING
        ir_attri      TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_types=>ty_t_attri.

    METHODS diss_oref_intf
      IMPORTING
        it_attri  TYPE abap_attrdescr_tab
        iv_prefix TYPE string
        iv_parent TYPE string
      CHANGING
        ct_result TYPE /z2ui5/if_ui5_types=>ty_t_attri.

    " dissolve the attributes interfaces declare as well (`<intf>~<attr>`) -
    " off until a binding asks for one, see main_attri_search
    DATA mv_intf TYPE abap_bool.

    METHODS attri_create_new
      IMPORTING
        name          TYPE string
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_types=>ty_s_attri.

    " re-entrancy latch of dissolve( ) - see the CATCH there
    DATA mv_dissolve_refreshing TYPE abap_bool.

    " name -> data reference, as resolved the last time this INSTANCE walked
    " the row (dissolve, the alias pass). A prefilter for the binding search
    " and nothing else: every answer it suggests is confirmed by a fresh
    " dynamic ASSIGN before it is returned, and a miss falls back to the
    " full fresh scan - so a stale entry (an app that re-pointed a reference
    " between two binds) costs one extra ASSIGN, never a wrong row. Lives as
    " long as the instance: one render for the bind service, one save or
    " load for the container
    DATA mt_ref_idx TYPE ty_t_ref_idx.

    METHODS ref_idx_put
      IMPORTING
        iv_name TYPE string
        ir_ref  TYPE REF TO data.

    " one dissolved row with its reference resolved - the alias pass pairs
    " these instead of resolving on every compare
    TYPES:
      BEGIN OF ty_s_resolved,
        name      TYPE string,
        type_kind TYPE string,
        attri     TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri,
        ref       TYPE REF TO data,
        deref     TYPE REF TO data,
      END OF ty_s_resolved.
    TYPES ty_t_resolved TYPE SORTED TABLE OF ty_s_resolved WITH UNIQUE KEY name.

    METHODS entry_refs_pair_table
      IMPORTING
        ir_res      TYPE REF TO ty_s_resolved
        it_resolved TYPE ty_t_resolved.

    " Does the alias a row carries still hold - its owner reachable and
    " pointing at the same data object? If not, the alias is dropped (with
    " the children rewritten from it), and the pairing below finds the new
    " owner, or none. Without the recheck, an app that points a reference
    " at ANOTHER attribute between two roundtrips keeps the old name_ref
    " forever: the restore of the next draft re-points the reference at the
    " old owner, and the change is undone without a word
    METHODS entry_refs_recheck
      IMPORTING
        ir_res      TYPE REF TO ty_s_resolved
        it_resolved TYPE ty_t_resolved.

    METHODS entry_refs_pair_dref
      IMPORTING
        ir_res      TYPE REF TO ty_s_resolved
        it_resolved TYPE ty_t_resolved.

    " Several references at ONE data object that no attribute owns - an
    " anonymous structure or an anonymous elementary value (CREATE DATA,
    " then `mr_b = mr_a`, or a helper object that keeps the app's
    " reference). One of them OWNS the object: its row carries the payload
    " in the draft. Every other one names `<owner>->*` - the object the
    " owner points at - and is pointed at it again on the restore
    " (z2ui5_cl_ui5_srv_model_db=>main_attri_db_load); its rows name the
    " owner's rows, so a binding through any of the references lands on
    " ONE row. Without the pairing each reference stores a payload of its
    " own and comes back with an object of its own: what the app writes
    " through one of them after the restore, the others no longer read.
    " The owner is the row the others name already, else the one with the
    " FEWEST hops, of those the LAST in name order - a binding lands on the
    " owner's rows, and a reference max_dissolve_depth hops down has none.
    " It names no owner itself, the restore follows ONE step. A table is not paired
    " here (its `->*` rows are, above), and neither is a `<name>->*` row,
    " the reference behind a reference
    METHODS entry_refs_pair_shared
      IMPORTING
        ir_res      TYPE REF TO ty_s_resolved
        it_resolved TYPE ty_t_resolved.

    " the owner of the object ir_res points at, by name - empty when no
    " other reference points at it, and when ir_res is the owner itself
    METHODS entry_refs_shared_owner
      IMPORTING
        ir_res        TYPE REF TO ty_s_resolved
        it_resolved   TYPE ty_t_resolved
      RETURNING
        VALUE(result) TYPE string.

    " does the alias entry_refs_pair_shared wrote still hold: the owner
    " still the owner, and no structure attribute owns the object by now
    " (entry_refs_pair_dref comes first)
    METHODS entry_refs_check_shared
      IMPORTING
        ir_res        TYPE REF TO ty_s_resolved
        it_resolved   TYPE ty_t_resolved
      RETURNING
        VALUE(result) TYPE abap_bool.

    " can the row iv_owner own the object ir_res points at - another
    " reference VARIABLE at the same object that names no owner itself,
    " and no leaf of the dissolve when ir_res has rows of its own
    METHODS check_shared_owner
      IMPORTING
        ir_res        TYPE REF TO ty_s_resolved
        iv_owner      TYPE string
        it_resolved   TYPE ty_t_resolved
      RETURNING
        VALUE(result) TYPE abap_bool.
    METHODS attri_walk_hops
      IMPORTING
        iv_path       TYPE string
      RETURNING
        VALUE(result) TYPE REF TO data.
    METHODS attri_step_hop
      IMPORTING
        ir_cur        TYPE REF TO data
        iv_hop        TYPE string
      RETURNING
        VALUE(result) TYPE REF TO data.
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_srv_model IMPLEMENTATION.
  METHOD ns_split.
    DATA lv_rest TYPE string.
    DATA lv_off TYPE i.
    DATA lv_last TYPE i.

    CLEAR: ev_ns, ev_field.
    " `/ABC/FIELD`: a leading slash, a namespace, a second slash, a name
    IF strlen( iv_name ) < 4 OR iv_name(1) <> `/`.
      RETURN.
    ENDIF.
    lv_rest = substring( val = iv_name
                               off = 1 ).
    lv_off = find( val = lv_rest
                         sub = `/` ).
    lv_last = strlen( lv_rest ) - 1.
    IF lv_off < 1 OR lv_off >= lv_last.
      RETURN.
    ENDIF.
    ev_ns = substring( val = lv_rest
                       len = lv_off ).
    ev_field = substring( val = lv_rest
                          off = lv_off + 1 ).

  ENDMETHOD.

  METHOD ref_idx_put.

    DATA lr_idx TYPE REF TO /z2ui5/cl_ui5_srv_model=>ty_s_ref_idx.
      DATA temp821 TYPE /z2ui5/cl_ui5_srv_model=>ty_s_ref_idx.
    READ TABLE mt_ref_idx REFERENCE INTO lr_idx WITH TABLE KEY name = iv_name.
    IF sy-subrc = 0.
      lr_idx->ref = ir_ref.
    ELSE.
      CLEAR temp821.
      temp821-name = iv_name.
      temp821-ref = ir_ref.
      INSERT temp821 INTO TABLE mt_ref_idx.
    ENDIF.

  ENDMETHOD.

  METHOD main_attri_search.

    result = attri_search( val ).
    IF result IS BOUND.
      RETURN.
    ENDIF.

    dissolve( ).
    result = attri_search( val ).
    IF result IS BOUND.
      RETURN.
    ENDIF.

    main_attri_refresh( ).
    result = attri_search( val ).
    IF result IS BOUND.
      RETURN.
    ENDIF.

    " the fourth attempt: an attribute an INTERFACE declares
    " (`zif_state~mv_value`, or `mi_state->mv_value` through an interface
    " reference without ALIASES). Those rows are left out of the dissolve
    " until a binding misses everything else - every app implements
    " z2ui5_if_app, and dissolving its id_draft and id_app, and whatever
    " other interface an app or an object it holds implements, put rows
    " into every draft that no app binds. Once on, the rebuilt table keeps
    " them, and the next roundtrip finds the bound row in the draft;
    " main_attri_refresh turns it on again for a table that carries a bound
    " interface row. An app that never binds one pays nothing, and its
    " draft and model stay what they were
    IF mv_intf = abap_false.
      mv_intf = abap_true.
      main_attri_refresh( ).
      result = attri_search( val ).
      IF result IS BOUND.
        RETURN.
      ENDIF.
    ENDIF.

    RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
      EXPORTING
        val = `BINDING_ERROR - No class attribute for binding found - Please check if the bound values are public attributes of your class`.

  ENDMETHOD.

  METHOD attri_get_val_ref.

    " The dynamic ASSIGN below is resolved FRESH on every call. The rule
    " is "a cache is a prefilter, never an answer", and the paragraph
    " below is why the answer half must stay. The name->ref
    " mapping is not stable enough to be an answer by itself: apps create and
    " re-point REF TO data attributes at runtime, dissolve( ) rebuilds
    " mt_attri, and app code in main( ) may swap a dref target between any
    " two calls. A reference taken from a cache then points at the old,
    " detached data object and fails SILENTLY - the bind reads or writes a
    " copy, values go stale without an exception, and that class of defect
    " has only ever been found by users on real systems (see #1937 for how
    " differently ASSIGN behaves across releases). So every read and write
    " of a value goes through this method, and the one index the instance
    " keeps (mt_ref_idx) is a PREFILTER for the binding search whose every
    " hit is confirmed here before it counts - see attri_search.
    FIELD-SYMBOLS <attri> TYPE any.
      DATA lv_name TYPE string.

    IF iv_path IS INITIAL.
      ASSIGN mo_app TO <attri>.
    ELSE.
      lv_name = |MO_APP->{ iv_path }|.
      ASSIGN (lv_name) TO <attri>.
      IF <attri> IS NOT ASSIGNED AND iv_path CS `->`.
        result = attri_walk_hops( iv_path ).
        IF result IS BOUND.
          RETURN.
        ENDIF.
      ENDIF.
    ENDIF.

    IF <attri> IS NOT ASSIGNED.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = |ATTRI_GET_VAL_REF_ERROR - the bound attribute '{ iv_path }' of the app cannot be reached - check that | &&
                |it still exists and is PUBLIC, and that a data reference on the way to it is bound|.
    ENDIF.

    GET REFERENCE OF <attri> INTO result.

  ENDMETHOD.

  METHOD constructor.

    mt_attri = attri.
    mo_app = app.

  ENDMETHOD.

  METHOD attri_search.

    DATA lo_datadescr TYPE REF TO cl_abap_typedescr.
    DATA temp822 LIKE LINE OF mt_ref_idx.
    DATA lr_idx LIKE REF TO temp822.
      DATA lr_hit TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
          DATA lr_fresh TYPE REF TO data.
    lo_datadescr = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( val ).

    IF lo_datadescr->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
        OR lo_datadescr->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.
      RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
        EXPORTING
          val = |NO DATA REFERENCES FOR BINDING ALLOWED: DEREFERENCE YOUR DATA FIRST - _bind( ) was handed a reference. | &&
                |Bind the data itself: _bind( lr_data->* ) for a data reference, the PUBLIC attributes of an object for an object|.
    ENDIF.

    " first the index: a row this instance resolved before that pointed at
    " exactly this data object. The hit is confirmed by a fresh ASSIGN - an
    " app that re-pointed the reference since is caught here, and the scan
    " below then decides as if there had been no index. A sequential scan
    " on purpose - see ty_t_ref_idx for the key the runtime refuses
    LOOP AT mt_ref_idx REFERENCE INTO lr_idx WHERE ref = val. "#EC CI_SORTSEQ
      READ TABLE mt_attri->* REFERENCE INTO lr_hit
           WITH TABLE KEY name = lr_idx->name.
      IF sy-subrc <> 0 OR lr_hit->name_ref IS NOT INITIAL
          OR lr_hit->type_kind <> lo_datadescr->type_kind
          OR lr_hit->kind <> lo_datadescr->kind.
        CONTINUE.
      ENDIF.
      TRY.
          lr_fresh = attri_get_val_ref( lr_hit->name ).
        CATCH cx_root.
          CONTINUE.
      ENDTRY.
      lr_idx->ref = lr_fresh.
      IF lr_fresh = val.
        result = lr_hit.
        RETURN.
      ENDIF.
    ENDLOOP.

    " the rows this instance has not resolved yet first: the index pass
    " above compared every indexed row that could match already, and
    " re-resolving the others - one dynamic ASSIGN each - on every miss made
    " a form of k elementary attributes, bound in name order, pay k*k/2
    " ASSIGNs per roundtrip instead of k (dissolve indexes tables, references
    " and structures, the elementary rows only ever reach the index through
    " this scan). Indexed rows are re-resolved only when that pass finds
    " nothing - an app that re-pointed a reference since. Every hit is still
    " confirmed by a fresh ASSIGN: the index stays a prefilter, never an
    " answer
    result = attri_search_scan( io_descr   = lo_datadescr
                                ir_val     = val
                                iv_indexed = abap_false ).
    IF result IS INITIAL.
      result = attri_search_scan( io_descr   = lo_datadescr
                                  ir_val     = val
                                  iv_indexed = abap_true ).
    ENDIF.

  ENDMETHOD.

  METHOD attri_search_scan.

    DATA lv_name_val LIKE io_descr->absolute_name.
    DATA temp823 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp823.
      DATA temp1 TYPE xsdboolean.
          DATA lr_ref TYPE REF TO data.
    lv_name_val = io_descr->absolute_name.
    LOOP AT mt_attri->* REFERENCE INTO lr_attri   "#EC CI_SORTSEQ
         WHERE name_ref IS INITIAL
               AND type_kind = io_descr->type_kind
               AND kind = io_descr->kind.

      " which rows this pass visits - see attri_search
      READ TABLE mt_ref_idx WITH TABLE KEY name = lr_attri->name TRANSPORTING NO FIELDS.
      temp1 = boolc( sy-subrc = 0 ).
      IF temp1 <> iv_indexed.
        CONTINUE.
      ENDIF.

      " compare by name - descriptor instances are not stable in the
      " abaplint transpiler runtime; the data reference check below is
      " the definitive match, this is only a prefilter. Generated names
      " of anonymous types (containing %) are not comparable either.
      " The name is the row's own STRING (type_name), written when the row
      " was created: the descriptor it came from is an object reference
      " that does not survive the draft, and re-resolving it for every row
      " of a restored draft would cost one dynamic ASSIGN and one RTTI call
      " per row on every load - for a prefilter. A row without a name (a
      " draft that carries no such component) skips the prefilter, not the
      " row: the data-reference compare below still decides
      IF lr_attri->type_name IS NOT INITIAL
          AND lr_attri->type_name <> lv_name_val
          AND lr_attri->type_name NS `%`
          AND lv_name_val NS `%`.
        CONTINUE.
      ENDIF.

      TRY.
          lr_ref = attri_get_val_ref( lr_attri->name ).
        CATCH cx_root.
          CONTINUE.
      ENDTRY.
      ref_idx_put( iv_name = lr_attri->name
                   ir_ref  = lr_ref ).

      IF lr_ref = ir_val.
        result = lr_attri.
        RETURN.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD attri_create_new.

    DATA lr_ref TYPE REF TO data.
    DATA lo_descr TYPE REF TO cl_abap_typedescr.
    DATA temp824 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    lr_ref = attri_get_val_ref( name ).
    ref_idx_put( iv_name = name
                 ir_ref  = lr_ref ).
    lo_descr = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( lr_ref ).
    CLEAR temp824.
    temp824-name = name.
    temp824-o_typedescr = lo_descr.
    temp824-type_name = lo_descr->absolute_name.
    temp824-type_kind = lo_descr->type_kind.
    temp824-kind = lo_descr->kind.
    result = temp824.

  ENDMETHOD.

  METHOD diss_dref.

    DATA lr_ref_tmp TYPE REF TO data.
    DATA lr_ref TYPE REF TO data.
    DATA lo_descr TYPE REF TO cl_abap_typedescr.
        DATA temp825 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    lr_ref_tmp = attri_get_val_ref( ir_attri->name ).

    IF /z2ui5/cl_ui5_util_context=>check_unassign_initial( lr_ref_tmp ) IS NOT INITIAL.
      RETURN.
    ENDIF.

    lr_ref = /z2ui5/cl_ui5_util_context=>unassign_data( lr_ref_tmp ).
    IF lr_ref IS INITIAL.
      RETURN.
    ENDIF.

    lo_descr = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( lr_ref ).

    CASE lo_descr->kind.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_struct.
        result = diss_struc( ir_attri ).

      WHEN OTHERS.

        CLEAR temp825.
        temp825-name = |{ ir_attri->name }->*|.
        temp825-name_parent = ir_attri->name.
        temp825-o_typedescr = lo_descr.
        temp825-type_name = lo_descr->absolute_name.
        temp825-type_kind = lo_descr->type_kind.
        temp825-kind = lo_descr->kind.
        INSERT temp825 INTO TABLE result.

    ENDCASE.

  ENDMETHOD.

  METHOD diss_oref.

    DATA lr_val TYPE REF TO data.
    DATA lr_ref TYPE REF TO object.
    DATA li_client TYPE REF TO /z2ui5/if_client.
    DATA lt_attri TYPE abap_attrdescr_tab.
    DATA temp826 TYPE string.
    DATA lv_prefix LIKE temp826.
    DATA temp827 LIKE LINE OF lt_attri.
    DATA lr_attri LIKE REF TO temp827.
          DATA ls_new TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    lr_val = attri_get_val_ref( ir_attri->name ).

    IF /z2ui5/cl_ui5_util_context=>check_unassign_initial( lr_val ) IS NOT INITIAL.
      RETURN.
    ENDIF.

    lr_ref = /z2ui5/cl_ui5_util_context=>unassign_object( lr_val ).

    " Nothing bindable lives behind the framework's own client object, and
    " walking it walks the whole roundtrip graph: client -> action -> handler
    " -> app container -> this row table, and round again. The shipped start
    " app holds its client PUBLIC, which without this check puts some 300
    " rows under CLIENT-> into every draft of the start page - and one of
    " them resolves to this very row table, which the save then detaches
    " (main_attri_db_save_srtti) and writes as an empty MT_ATTRI, so the
    " next roundtrip of the start page finds no rows to load.
    " Asked through the client INTERFACE, named by a typed reference: a
    " class name literal is not rewritten by a namespace rename
    " (rtti_get_ref_type_name), and a reference to the class itself
    " would close a cycle (client -> srv_bind -> app_cont -> this class).
    " The shipped client is the one implementation; a stand-in client an
    " app holds has nothing bindable behind it either
    IF /z2ui5/cl_ui5_util_context=>rtti_check_class_impl_intf(
           class = /z2ui5/cl_ui5_util_context=>rtti_get_classname_by_ref( lr_ref )
           intf  = /z2ui5/cl_ui5_util_context=>rtti_get_ref_type_name( li_client ) ) = abap_true.
      RETURN.
    ENDIF.

    lt_attri = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_oref( lr_ref ).

    IF ir_attri->name IS NOT INITIAL.
      temp826 = |{ ir_attri->name }->|.
    ELSE.
      CLEAR temp826.
    ENDIF.
    lv_prefix = temp826.

    LOOP AT lt_attri REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE visibility   = /z2ui5/cl_ui5_util_context=>cv_objectdescr_public
               AND is_interface = abap_false
               AND is_class     = abap_false
               AND is_constant  = abap_false.
      TRY.
          ls_new = attri_create_new( lv_prefix && lr_attri->name ).
          ls_new-name_parent = ir_attri->name.
          INSERT ls_new INTO TABLE result.

        CATCH cx_root ##NO_HANDLER.
      ENDTRY.
    ENDLOOP.

    IF mv_intf = abap_true.
      diss_oref_intf( EXPORTING it_attri  = lt_attri
                                iv_prefix = lv_prefix
                                iv_parent = ir_attri->name
                      CHANGING  ct_result = result ).
    ENDIF.

  ENDMETHOD.

  METHOD diss_oref_intf.

    " The attributes an INTERFACE declares, `<intf>~<attr>` - only once a
    " binding asked for one (mv_intf, see main_attri_search). The rows the
    " class pass wrote come first: an ALIASES name is a row of its own
    " there (`MV_VALUE` for `ZIF_STATE~MV_VALUE`) and addresses the SAME
    " data object, so the interface spelling of an attribute an alias
    " already carries is left out - compared by reference, the way the
    " binding search decides (attri_search), not by the alias_for of the
    " descriptor, which not every runtime fills. One row per data object:
    " a _bind( ) of either spelling finds the alias row and answers its
    " path, and the attribute is written and read back once
    TYPES temp3 TYPE STANDARD TABLE OF REF TO data WITH DEFAULT KEY.
DATA lt_refs TYPE temp3.

    DATA temp828 LIKE LINE OF ct_result.
    DATA lr_row LIKE REF TO temp828.
    DATA temp829 LIKE LINE OF it_attri.
    DATA lr_attri LIKE REF TO temp829.
          DATA ls_new TYPE /z2ui5/if_ui5_types=>ty_s_attri.
          DATA lr_ref TYPE REF TO data.
          DATA temp830 LIKE sy-subrc.
    LOOP AT ct_result REFERENCE INTO lr_row.
      TRY.
          INSERT attri_get_val_ref( lr_row->name ) INTO TABLE lt_refs.
        CATCH cx_root ##NO_HANDLER.
      ENDTRY.
    ENDLOOP.

    LOOP AT it_attri REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE visibility   = /z2ui5/cl_ui5_util_context=>cv_objectdescr_public
               AND is_interface = abap_true
               AND is_class     = abap_false
               AND is_constant  = abap_false.
      TRY.
          ls_new = attri_create_new( iv_prefix && lr_attri->name ).
          lr_ref = attri_get_val_ref( ls_new-name ).
          READ TABLE lt_refs WITH KEY table_line = lr_ref TRANSPORTING NO FIELDS.
          temp830 = sy-subrc.
          IF temp830 = 0. "#EC CI_SORTSEQ
            CONTINUE.
          ENDIF.
          ls_new-name_parent = iv_parent.
          INSERT ls_new INTO TABLE ct_result.

        CATCH cx_root ##NO_HANDLER.
      ENDTRY.
    ENDLOOP.

  ENDMETHOD.

  METHOD diss_struc.

    DATA lr_val TYPE REF TO data.
      DATA lv_name TYPE string.
      DATA lr_ref TYPE REF TO data.
    DATA lt_attri TYPE abap_component_tab.
    DATA temp831 LIKE LINE OF lt_attri.
    DATA lr_comp LIKE REF TO temp831.
      DATA ls_new TYPE /z2ui5/if_ui5_types=>ty_s_attri.
    lr_val = attri_get_val_ref( ir_attri->name ).

    IF ir_attri->o_typedescr->kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_ref.
      lv_name = |{ ir_attri->name }->|.
      lr_ref = /z2ui5/cl_ui5_util_context=>unassign_data( lr_val ).
    ELSE.
      lv_name = |{ ir_attri->name }-|.
      lr_ref = lr_val.
    ENDIF.

    IF lr_ref IS NOT BOUND.
      RETURN.
    ENDIF.

    lt_attri = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_any( lr_ref ).
    LOOP AT lt_attri REFERENCE INTO lr_comp.
      ls_new = attri_create_new( lv_name && lr_comp->name ).
      ls_new-name_parent = ir_attri->name.
      INSERT ls_new INTO TABLE result.
    ENDLOOP.

  ENDMETHOD.

  METHOD dissolve.
      DATA temp832 LIKE sy-subrc.

    " DO ... TIMES with the pending check inside the body, not
    " WHILE line_exists( ... ): the v702 downport of the transpiled browser
    " build hoists the LINE_EXISTS read out of a WHILE condition and
    " evaluates it once, before the loop. With an initially empty table that
    " single evaluation says "nothing pending" forever, so only the first
    " pass would run and nested components (MS_NESTED-INNER-DEEP1) would
    " never be resolved. The pass count is NOT the cycle guard - that is the
    " hop count per name in dissolve_run - it only has to be large enough
    " for the deepest structure an app nests (five passes are not: a leaf
    " eight components down, sample 138, is not reached and is answered
    " with BINDING_ERROR)
    DO max_dissolve_passes TIMES.

      " EXIT, not RETURN - attri_update_entry_refs must still run for the
      " already dissolved rows, otherwise name_ref stays empty and the
      " serialize/deserialize ref de-duplication silently breaks
      IF mt_attri->* IS NOT INITIAL.
        READ TABLE mt_attri->* WITH KEY check_dissolved = abap_false TRANSPORTING NO FIELDS.
        temp832 = sy-subrc.
      ENDIF.
      IF mt_attri->* IS NOT INITIAL
          AND NOT temp832 = 0. "#EC CI_SORTSEQ
        EXIT.
      ENDIF.

      TRY.
          dissolve_run( ).
        CATCH cx_root.
          " main_attri_refresh dissolves again - a dissolve_run that keeps
          " raising would recurse without end. One refresh per dissolve;
          " the second failure ends the pass with what was resolved so far
          IF mv_dissolve_refreshing = abap_true.
            EXIT.
          ENDIF.
          mv_dissolve_refreshing = abap_true.
          main_attri_refresh( ).
          mv_dissolve_refreshing = abap_false.
      ENDTRY.

    ENDDO.

    attri_update_entry_refs( ).

  ENDMETHOD.

  METHOD attri_update_entry_refs.

    " Every row that can OWN or ALIAS a data object is resolved ONCE here -
    " one dynamic ASSIGN per row, fresh (see attri_get_val_ref for why a
    " stored reference is no answer) - and the pairing runs over the
    " resolved list: the same O(n^2) compare as before, on references
    " instead of on ASSIGNs. Tables and structures are owners, the deref
    " of a reference an alias, the reference itself a struct alias - or
    " the alias of another reference at the same anonymous object
    " (entry_refs_pair_shared); an elementary row is none of these, and
    " the name_ref an alias's elementary children carry is written and
    " dropped with the parent (refs_below_set, entry_refs_recheck)
    DATA lt_resolved TYPE ty_t_resolved.
    DATA lt_structs  TYPE ty_t_resolved.
    FIELD-SYMBOLS <ref> TYPE any.

    DATA temp833 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp833.
          DATA lr_ref TYPE REF TO data.
      DATA temp834 TYPE ty_s_resolved.
      DATA ls_resolved LIKE temp834.
    DATA temp835 LIKE LINE OF lt_resolved.
    DATA lr_res LIKE REF TO temp835.
    LOOP AT mt_attri->* REFERENCE INTO lr_attri   "#EC CI_SORTSEQ
         WHERE check_dissolved = abap_true
               AND (    type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table
                     OR type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
                     OR type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
                     OR type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2 ).
      TRY.
          lr_ref = attri_get_val_ref( lr_attri->name ).
        CATCH cx_root.
          CONTINUE.
      ENDTRY.
      ref_idx_put( iv_name = lr_attri->name
                   ir_ref  = lr_ref ).
      CLEAR temp834.
      temp834-name = lr_attri->name.
      temp834-type_kind = lr_attri->type_kind.
      temp834-attri = lr_attri.
      temp834-ref = lr_ref.
      ls_resolved = temp834.
      IF lr_attri->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
        ASSIGN lr_ref->* TO <ref>.
        ls_resolved-deref = <ref>.
      ENDIF.
      INSERT ls_resolved INTO TABLE lt_resolved.
    ENDLOOP.

    " the aliases already known come first: one that no longer holds is
    " dropped here and paired again below
    LOOP AT lt_resolved REFERENCE INTO lr_res.
      " Only structures can own a dereferenced value. Keep name order for
      " equal-length ties and the live attribute references for rechecks.
      IF lr_res->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
          OR lr_res->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
        INSERT lr_res->* INTO TABLE lt_structs.
      ENDIF.
      IF lr_res->attri->name_ref IS NOT INITIAL.
        entry_refs_recheck( ir_res      = lr_res
                            it_resolved = lt_resolved ).
      ENDIF.
    ENDLOOP.

    LOOP AT lt_resolved REFERENCE INTO lr_res.
      IF lr_res->attri->name_ref IS NOT INITIAL.
        CONTINUE.
      ENDIF.
      CASE lr_res->type_kind.
        WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
          entry_refs_pair_table( ir_res      = lr_res
                                 it_resolved = lt_resolved ).
        WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
          IF lt_structs IS NOT INITIAL.
            entry_refs_pair_dref( ir_res      = lr_res
                                  it_resolved = lt_structs ).
          ENDIF.
          " no attribute owns the object: another reference at it may
          entry_refs_pair_shared( ir_res      = lr_res
                                  it_resolved = lt_resolved ).
      ENDCASE.
    ENDLOOP.

  ENDMETHOD.

  METHOD entry_refs_pair_table.
    DATA temp836 LIKE LINE OF it_resolved.
    DATA lr_other LIKE REF TO temp836.

    IF check_alias_capable( ir_res->name ) = abap_false.
      RETURN.
    ENDIF.

    LOOP AT it_resolved REFERENCE INTO lr_other "#EC CI_SORTSEQ
         WHERE type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table
               AND ref = ir_res->ref
               AND name <> ir_res->name.
      IF lr_other->attri->name_ref IS NOT INITIAL.
        CONTINUE.
      ENDIF.
      ir_res->attri->name_ref = lr_other->name.
      " a typed attribute owns its table and is never an alias itself: the
      " final answer. Among `->*` rows of other references the LAST in name
      " order is kept (the loop runs on) - that is the one left without an
      " owner when its own turn comes, every earlier one names it by then.
      " A typed owner that sorts BEFORE the references must not lose to the
      " later `->*` row: MR_A->* would name MR_B->*, MR_B->* the table, and
      " the fresh-instance load would resolve MR_A while MR_B is still
      " initial - the miss is swallowed and mr_a comes back unbound
      IF check_alias_capable( lr_other->name ) = abap_false.
        RETURN.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD entry_refs_recheck.

    DATA lv_holds TYPE abap_bool.
      DATA lr_owner TYPE REF TO /z2ui5/cl_ui5_srv_model=>ty_s_resolved.
          DATA temp2 TYPE xsdboolean.
          DATA temp3 TYPE xsdboolean.

    IF ir_res->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
        AND check_alias_capable( ir_res->attri->name_ref ) = abap_true.
      " a reference that names `<owner>->*`: the object another reference
      " points at, which no row stands for
      lv_holds = entry_refs_check_shared( ir_res      = ir_res
                                          it_resolved = it_resolved ).
    ELSE.
      READ TABLE it_resolved REFERENCE INTO lr_owner
           WITH TABLE KEY name = ir_res->attri->name_ref.
      IF sy-subrc = 0.
        " a table row points at the owner's object; a data reference (the
        " struct alias) dereferences to it
        IF ir_res->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
          temp2 = boolc( ir_res->deref IS BOUND AND ir_res->deref = lr_owner->ref ).
          lv_holds = temp2.
        ELSE.
          temp3 = boolc( ir_res->ref = lr_owner->ref ).
          lv_holds = temp3.
        ENDIF.
      ENDIF.
    ENDIF.
    IF lv_holds = abap_true.
      RETURN.
    ENDIF.

    CLEAR ir_res->attri->name_ref.
    " the rows below an alias carry the owner's path - gone with the
    " owner; a new owner rewrites them (attri_update_refs_children,
    " entry_refs_pair_shared)
    refs_below_set( iv_parent = ir_res->name
                    iv_from   = |{ ir_res->name }->|
                    iv_to     = `` ).

  ENDMETHOD.

  METHOD check_alias_capable.

    DATA lv_len TYPE i.
    DATA lv_off TYPE i.
    DATA lv_tail TYPE string.
    DATA temp4 TYPE xsdboolean.
    lv_len = strlen( iv_name ).
    IF lv_len < 3.
      RETURN.
    ENDIF.
    lv_off = lv_len - 3.
    " substring( ), not iv_name+lv_off(3): the caller passes a component of a
    " dereferenced data reference, and offset/length access on that
    " parameter dumps with GETWA_NOT_ASSIGNED on 7.02 kernels
    lv_tail = substring( val = iv_name
                               off = lv_off
                               len = 3 ).
    temp4 = boolc( lv_tail = `->*` ).
    result = temp4.

  ENDMETHOD.

  METHOD entry_refs_pair_dref.
    DATA temp837 LIKE LINE OF it_resolved.
    DATA lr_other LIKE REF TO temp837.

    IF ir_res->deref IS NOT BOUND.
      RETURN.
    ENDIF.

    LOOP AT it_resolved REFERENCE INTO lr_other "#EC CI_SORTSEQ
         WHERE ref = ir_res->deref
               AND name <> ir_res->name.
      IF lr_other->attri->name_ref IS NOT INITIAL.
        CONTINUE.
      ENDIF.

      " several dissolved struct attributes can address the SAME data
      " object (a nested component and the ref target pointing at it).
      " Of those candidates keep the one with the SHORTEST name - the
      " outermost, least-nested spelling of the owner - as the
      " canonical name_ref: a candidate replaces an already-set
      " name_ref only when its own name is strictly shorter, so the
      " children rewritten from it (attri_update_refs_children,
      " `<name_ref>-<component>`) get the shortest stable paths too
      IF ir_res->attri->name_ref IS NOT INITIAL
          AND strlen( ir_res->attri->name_ref ) <= strlen( lr_other->name ).
        CONTINUE.
      ENDIF.

      ir_res->attri->name_ref = lr_other->name.
      attri_update_refs_children( ir_res->attri ).
    ENDLOOP.

  ENDMETHOD.

  METHOD entry_refs_pair_shared.

    FIELD-SYMBOLS <target> TYPE any.
    DATA lv_owner TYPE string.
    DATA lr_target LIKE ir_res->deref.
    DATA lv_kind TYPE c LENGTH 1.

    IF ir_res->attri->name_ref IS NOT INITIAL OR ir_res->deref IS NOT BOUND
        OR check_alias_capable( ir_res->name ) = abap_true.
      RETURN.
    ENDIF.

    lv_owner = entry_refs_shared_owner( ir_res      = ir_res
                                              it_resolved = it_resolved ).
    IF lv_owner IS INITIAL.
      RETURN.
    ENDIF.

    " asked only once a second reference is found: a table is paired over
    " its `->*` rows, and a reference behind the reference has no payload
    " an owner could carry (main_attri_db_save_srtti)
    lr_target = ir_res->deref.
    ASSIGN lr_target->* TO <target>.
    lv_kind = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data( <target> )->kind.
    IF lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_struct
        AND lv_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_elem.
      RETURN.
    ENDIF.

    ir_res->attri->name_ref = |{ lv_owner }->*|.
    refs_below_set( iv_parent = ir_res->name
                    iv_from   = |{ ir_res->name }->|
                    iv_to     = |{ lv_owner }->| ).

  ENDMETHOD.

  METHOD entry_refs_shared_owner.

    DATA lv_last TYPE string.

    DATA lv_me TYPE string.
    DATA lv_least TYPE i.
    DATA temp838 LIKE LINE OF it_resolved.
    DATA lr_other LIKE REF TO temp838.
      DATA lv_named LIKE lr_other->attri->name_ref.
        DATA lv_hops TYPE i.
        DATA lv_candidate TYPE string.
    lv_me = |{ ir_res->name }->*|.
    lv_least = count( val = ir_res->name
                            sub = `->` ).
    LOOP AT it_resolved REFERENCE INTO lr_other "#EC CI_SORTSEQ
         WHERE type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
               AND deref = ir_res->deref
               AND name <> ir_res->name.
      " the same VARIABLE under a second name is no second reference - a
      " component reached through a struct alias (`MR_ALIAS->R_VAL`) and
      " through its owner (`MS_DATA-R_VAL`)
      IF lr_other->ref = ir_res->ref.
        CONTINUE.
      ENDIF.
      lv_named = lr_other->attri->name_ref.
      IF lv_named IS INITIAL.
        " without an owner so far: the fewest hops, then the last in name
        " order. One further down than this row names this row instead
        lv_hops = count( val = lr_other->name
                               sub = `->` ).
        IF lv_hops <= lv_least AND check_alias_capable( lr_other->name ) = abap_false.
          lv_least = lv_hops.
          lv_last  = lr_other->name.
        ENDIF.
        CONTINUE.
      ENDIF.
      " the object has an owner already: this row, which therefore names
      " no other - or the row this one has to name as well
      IF lv_named = lv_me.
        CLEAR result.
        RETURN.
      ENDIF.
      IF result IS INITIAL AND check_alias_capable( lv_named ) = abap_true.
        lv_candidate = substring( val = lv_named
                                        len = strlen( lv_named ) - 3 ).
        IF check_shared_owner( ir_res      = ir_res
                               iv_owner    = lv_candidate
                               it_resolved = it_resolved ) = abap_true.
          result = lv_candidate.
        ENDIF.
      ENDIF.
    ENDLOOP.

    IF result IS INITIAL.
      result = lv_last.
    ENDIF.

  ENDMETHOD.

  METHOD entry_refs_check_shared.
    DATA lv_named LIKE ir_res->attri->name_ref.
    DATA lv_owner TYPE string.
    DATA temp839 LIKE LINE OF it_resolved.
    DATA lr_struct LIKE REF TO temp839.

    IF ir_res->deref IS NOT BOUND OR check_alias_capable( ir_res->name ) = abap_true.
      RETURN.
    ENDIF.

    " `<owner>->*` without its tail
    lv_named = ir_res->attri->name_ref.
    lv_owner = substring( val = lv_named
                                len = strlen( lv_named ) - 3 ).
    IF check_shared_owner( ir_res      = ir_res
                           iv_owner    = lv_owner
                           it_resolved = it_resolved ) = abap_false.
      RETURN.
    ENDIF.

    LOOP AT it_resolved REFERENCE INTO lr_struct "#EC CI_SORTSEQ
         WHERE ref = ir_res->deref
               AND (    type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1
                     OR type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2 ).
      IF lr_struct->attri->name_ref IS INITIAL.
        RETURN.
      ENDIF.
    ENDLOOP.

    result = abap_true.

  ENDMETHOD.

  METHOD check_shared_owner.
    DATA lv_hops TYPE i.
    DATA lv_own TYPE i.
    DATA lr_owner TYPE REF TO /z2ui5/cl_ui5_srv_model=>ty_s_resolved.
    DATA temp5 TYPE xsdboolean.

    IF check_alias_capable( iv_owner ) = abap_true.
      RETURN.
    ENDIF.
    lv_hops = count( val = iv_owner
                           sub = `->` ).
    lv_own = count( val = ir_res->name
                          sub = `->` ).
    IF lv_hops >= max_dissolve_depth AND lv_hops > lv_own.
      RETURN.
    ENDIF.
    READ TABLE it_resolved REFERENCE INTO lr_owner
         WITH TABLE KEY name = iv_owner.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    temp5 = boolc( lr_owner->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref
AND lr_owner->attri->name_ref IS INITIAL
AND lr_owner->deref = ir_res->deref
AND lr_owner->ref <> ir_res->ref ).
    result = temp5.

  ENDMETHOD.

  METHOD attri_update_refs_children.

    refs_below_set( iv_parent = ir_attri->name
                    iv_from   = |{ ir_attri->name }->|
                    iv_to     = |{ ir_attri->name_ref }-| ).

  ENDMETHOD.

  METHOD refs_below_set.

    DATA temp840 LIKE LINE OF mt_attri->*.
    DATA lr_child LIKE REF TO temp840.
        DATA lv_tail LIKE lr_child->name.
    LOOP AT mt_attri->* REFERENCE INTO lr_child USING KEY parent
         WHERE name_parent = iv_parent.
      IF iv_to IS INITIAL.
        CLEAR lr_child->name_ref.
      ELSE.
        " the prefix ONCE: shift_left( sub ) takes every repetition of it
        " off, and a name can repeat it - an object whose reference
        " attribute is named like the one that holds it (a linked node,
        " MO_NEXT->MO_NEXT->MV_X) lost a level of its path
        lv_tail = lr_child->name.
        IF find( val = lv_tail
                 sub = iv_from ) = 0.
          lv_tail = substring( val = lv_tail
                               off = strlen( iv_from ) ).
        ENDIF.
        lr_child->name_ref = iv_to && lv_tail.
      ENDIF.
      refs_below_set( iv_parent = lr_child->name
                      iv_from   = iv_from
                      iv_to     = iv_to ).
    ENDLOOP.

  ENDMETHOD.

  METHOD dissolve_run.
      DATA temp841 TYPE /z2ui5/if_ui5_types=>ty_s_attri.
      DATA ls_attri LIKE temp841.
      DATA temp842 LIKE REF TO ls_attri.
DATA lt_init TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp843 TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA lt_attri_new LIKE temp843.
    DATA temp844 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp844.
        DATA ls_entry TYPE /z2ui5/if_ui5_types=>ty_s_attri.
          DATA lt_attri_struc TYPE /z2ui5/if_ui5_types=>ty_t_attri.
              DATA lt_attri_oref TYPE /z2ui5/if_ui5_types=>ty_t_attri.
              DATA lt_attri_dref TYPE /z2ui5/if_ui5_types=>ty_t_attri.

    IF mt_attri->* IS INITIAL.
      CLEAR temp841.
      ls_attri = temp841.
      GET REFERENCE OF ls_attri INTO temp842.
lt_init = diss_oref( temp842 ).
      INSERT LINES OF lt_init INTO TABLE mt_attri->*.
    ENDIF.

    CLEAR temp843.
    lt_attri_new = temp843.

    LOOP AT mt_attri->* REFERENCE INTO lr_attri   "#EC CI_SORTSEQ
         WHERE check_dissolved = abap_false.

      lr_attri->check_dissolved = abap_true.

      IF lr_attri->o_typedescr IS NOT BOUND.
        ls_entry = attri_create_new( lr_attri->name ).
        lr_attri->o_typedescr = ls_entry-o_typedescr.
      ENDIF.

      " a reference more than max_dissolve_depth hops down stays a leaf: an
      " object graph can be cyclic (an attribute pointing back at its owner,
      " a helper holding the app), and every hop is another `->` in the name
      IF lr_attri->o_typedescr->kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_ref
          AND count( val = lr_attri->name
                     sub = `->` ) >= max_dissolve_depth.
        CONTINUE.
      ENDIF.

      CASE lr_attri->o_typedescr->kind.

        WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_struct.
          lt_attri_struc = diss_struc( lr_attri ).
          INSERT LINES OF lt_attri_struc INTO TABLE lt_attri_new.

        WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_ref.

          CASE lr_attri->o_typedescr->type_kind.

            WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.
              lt_attri_oref = diss_oref( lr_attri ).
              INSERT LINES OF lt_attri_oref INTO TABLE lt_attri_new.
            WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
              lt_attri_dref = diss_dref( lr_attri ).
              INSERT LINES OF lt_attri_dref INTO TABLE lt_attri_new.
            WHEN OTHERS.
              " an unexpected ref type_kind is left as a non-dissolvable leaf -
              " an ASSERT here would raise the uncatchable ASSERTION_FAILED and
              " defeat the TRY/CATCH around dissolve_run, dumping the whole request
          ENDCASE.
        WHEN OTHERS.
          " same as above: an unknown typedescr kind stays a non-dissolvable leaf
      ENDCASE.

    ENDLOOP.

    INSERT LINES OF lt_attri_new INTO TABLE mt_attri->*.

  ENDMETHOD.

  METHOD main_attri_refresh.

    " only the bound rows are carried over - the few of them are copied,
    " instead of the whole table copied and then the unbound majority
    " deleted from the copy again
    DATA lt_attri TYPE /z2ui5/if_ui5_types=>ty_t_attri.
    DATA temp845 LIKE LINE OF mt_attri->*.
    DATA lr_bound LIKE REF TO temp845.
    DATA temp846 LIKE LINE OF lt_attri.
    DATA lr_old LIKE REF TO temp846.
      DATA lr_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    LOOP AT mt_attri->* REFERENCE INTO lr_bound   "#EC CI_SORTSEQ
         WHERE bind = abap_true.
      INSERT lr_bound->* INTO TABLE lt_attri.
      " a bound attribute an interface declares is only found again with
      " the interface rows dissolved - see main_attri_search
      IF lr_bound->name CA `~`.
        mv_intf = abap_true.
      ENDIF.
    ENDLOOP.
    CLEAR mt_attri->*.

    dissolve( ).

    LOOP AT lt_attri REFERENCE INTO lr_old.
      READ TABLE mt_attri->* REFERENCE INTO lr_attri WITH TABLE KEY name = lr_old->name.
      IF sy-subrc = 0.
        " restore everything update_model_attri stored on the bound attribute -
        " dropping the filter ref here would silently serialize the attribute
        " unfiltered after a refresh
        lr_attri->bind          = lr_old->bind.
        lr_attri->name_client   = lr_old->name_client.
        lr_attri->custom_filter = lr_old->custom_filter.
        lr_attri->check_json    = lr_old->check_json.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD check_attri_read_only.

    DATA lo_owner TYPE REF TO object.
    FIELD-SYMBOLS <owner> TYPE any.

    DATA temp847 TYPE string.
    DATA lv_name LIKE temp847.
    DATA lv_owner TYPE string.
    DATA lv_cut TYPE i.
    DATA lv_rest TYPE string.
    FIELD-SYMBOLS <known> TYPE /z2ui5/cl_ui5_srv_model=>ty_s_read_only.
      DATA temp848 TYPE /z2ui5/cl_ui5_srv_model=>ty_s_read_only.
            DATA lr_owner TYPE REF TO data.
            DATA lt_attri TYPE abap_attrdescr_tab.
            DATA ls_attri LIKE LINE OF lt_attri.
                DATA temp849 LIKE LINE OF <known>-names.
    DATA temp850 TYPE string.
    DATA temp194 LIKE sy-subrc.
    DATA temp6 TYPE xsdboolean.
    temp847 = iv_name.
    lv_name = temp847.
    lv_owner = ``.
    lv_cut = find( val = lv_name
                         sub = `->`
                         occ = -1 ).
    IF lv_cut >= 0.
      lv_owner = substring( val = lv_name
                            len = lv_cut ).
      lv_name  = substring( val = lv_name
                            off = lv_cut + 2 ).
    ENDIF.
    " a component of a structure is protected with its attribute
    SPLIT lv_name AT `-` INTO lv_name lv_rest ##NEEDED.
    IF lv_name IS INITIAL OR lv_name(1) = `*`.
      RETURN.
    ENDIF.

    READ TABLE mt_read_only WITH KEY owner = lv_owner ASSIGNING <known>. "#EC CI_SORTSEQ
    IF <known> IS NOT ASSIGNED.
      CLEAR temp848.
      temp848-owner = lv_owner.
      INSERT temp848 INTO TABLE mt_read_only ASSIGNING <known>.
      TRY.
          IF lv_owner IS INITIAL.
            lo_owner = mo_app.
          ELSE.
            " the owner may as well be a data reference (`MR_X->*-...`):
            " only an object reference has attributes of its own
            lr_owner = attri_get_val_ref( lv_owner ).
            ASSIGN lr_owner->* TO <owner>.
            IF <owner> IS ASSIGNED
                AND /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <owner> )
                    = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.
              lo_owner = <owner>.
            ENDIF.
          ENDIF.
          IF lo_owner IS BOUND.
            lt_attri = /z2ui5/cl_ui5_util_context=>rtti_get_t_attri_by_oref( lo_owner ).
            LOOP AT lt_attri INTO ls_attri.
              IF ls_attri-is_read_only = abap_true.
                temp849 = ls_attri-name.
                INSERT temp849 INTO TABLE <known>-names.
              ENDIF.
            ENDLOOP.
          ENDIF.
        CATCH cx_root ##NO_HANDLER.
          " no owner to ask - nothing is known read-only, as before
      ENDTRY.
    ENDIF.

    temp850 = to_upper( lv_name ).
    READ TABLE <known>-names WITH KEY table_line = temp850 TRANSPORTING NO FIELDS.
    temp194 = sy-subrc.
    temp6 = boolc( temp194 = 0 ).
    result = temp6. "#EC CI_SORTSEQ

  ENDMETHOD.

  METHOD attri_walk_hops.

    " Chained dynamic ASSIGN across an interface-typed reference (e.g.
    " MI_APP TYPE REF TO z2ui5_if_app -> MV_STRING) resolves only the
    " interface's own members on an ABAP system and fails for attributes
    " of the implementing class. Stepping hop-by-hop through REF TO object
    " resolves each hop against the dynamic class instead.
    FIELD-SYMBOLS <cur> TYPE any.
    DATA lo_obj  TYPE REF TO object.
    DATA lv_name TYPE string.

    TYPES temp4 TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
DATA lt_hop TYPE temp4.
    DATA lv_hop LIKE LINE OF lt_hop.
        DATA temp851 TYPE REF TO data.
DATA lr_next TYPE REF TO data.
    SPLIT iv_path AT `->` INTO TABLE lt_hop.
    lo_obj = mo_app.

    LOOP AT lt_hop INTO lv_hop.
      IF sy-tabix = 1.
        UNASSIGN <cur>.
        lv_name = |LO_OBJ->{ lv_hop }|.
        ASSIGN (lv_name) TO <cur>.
      ELSE.
GET REFERENCE OF <cur> INTO temp851.
lr_next = attri_step_hop( ir_cur = temp851
                                        iv_hop = lv_hop ).
        UNASSIGN <cur>.
        IF lr_next IS BOUND.
          ASSIGN lr_next->* TO <cur>.
        ENDIF.
      ENDIF.
      IF <cur> IS NOT ASSIGNED.
        RETURN.
      ENDIF.
    ENDLOOP.

    IF <cur> IS ASSIGNED.
      GET REFERENCE OF <cur> INTO result.
    ENDIF.

  ENDMETHOD.

  METHOD attri_step_hop.

    FIELD-SYMBOLS <cur>  TYPE any.
    FIELD-SYMBOLS <next> TYPE any.
    DATA lo_obj  TYPE REF TO object.
    DATA lr_dat  TYPE REF TO data.
    DATA lv_name TYPE string.
    DATA lv_kind TYPE string.
          TYPES temp5 TYPE STANDARD TABLE OF string WITH DEFAULT KEY.
DATA lt_comp TYPE temp5.
          DATA lv_comp LIKE LINE OF lt_comp.
            DATA lr_struc TYPE REF TO data.

    ASSIGN ir_cur->* TO <cur>.
    lv_kind = /z2ui5/cl_ui5_util_context=>rtti_get_type_kind( <cur> ).

    CASE lv_kind.
      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_oref.
        lo_obj = <cur>.
        IF lo_obj IS NOT BOUND.
          RETURN.
        ENDIF.
        lv_name = |LO_OBJ->{ iv_hop }|.
        ASSIGN (lv_name) TO <next>.

      WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
        lr_dat = <cur>.
        IF lr_dat IS NOT BOUND.
          RETURN.
        ENDIF.
        ASSIGN lr_dat->* TO <next>.
        IF <next> IS ASSIGNED AND iv_hop <> `*`.
          SPLIT iv_hop AT `-` INTO TABLE lt_comp.
          LOOP AT lt_comp INTO lv_comp.
GET REFERENCE OF <next> INTO lr_struc.
            UNASSIGN <cur>.
            ASSIGN lr_struc->* TO <cur>.
            UNASSIGN <next>.
            ASSIGN COMPONENT lv_comp OF STRUCTURE <cur> TO <next>.
            IF <next> IS NOT ASSIGNED.
              RETURN.
            ENDIF.
          ENDLOOP.
        ENDIF.

      WHEN OTHERS.
        RETURN.
    ENDCASE.

    IF <next> IS ASSIGNED.
      GET REFERENCE OF <next> INTO result.
    ENDIF.

  ENDMETHOD.
ENDCLASS.
