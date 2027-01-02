"! The model in the DRAFT: the S-RTTI payloads of generic references
"! written before the app is serialized (main_attri_db_save_srtti), the
"! rows the draft stores (main_attri_db_rows), and the restore of those
"! references after a load (main_attri_db_load). Part of
"! z2ui5_cl_ui5_srv_model, which owns the attribute table; the caller
"! creates the part it needs.
CLASS /z2ui5/cl_ui5_srv_model_db DEFINITION PUBLIC CREATE PUBLIC.

  PUBLIC SECTION.

    METHODS constructor
      IMPORTING
        model TYPE REF TO /z2ui5/cl_ui5_srv_model.

    METHODS main_attri_db_save_srtti.

    "! The rows the draft stores - a COPY of the attribute table without
    "! what the table holds only as a cache of the binding search, and
    "! without the type descriptors. Called after main_attri_db_save_srtti,
    "! so the payloads travel with it; the live table is not touched, a
    "! sticky session goes on with every row it had. See the method body
    "! for which rows stay
    METHODS main_attri_db_rows
      RETURNING
        VALUE(result) TYPE /z2ui5/if_ui5_types=>ty_t_attri.

    METHODS main_attri_db_load.

    "! Put the data references main_attri_db_save_srtti detached back onto
    "! the live instance - the SAME references, no parse. The counterpart of
    "! main_attri_db_load for the instance that goes on rendering after its
    "! draft was written: identity is kept by construction (the objects never
    "! changed hands), and the S-RTTI payloads on the rows are cleared as a
    "! load clears them. Only valid on the instance the save ran on.
    METHODS main_attri_reattach.

  PROTECTED SECTION.
    DATA mo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    " the owning model's attribute table - the same reference, never reassigned there
    DATA mt_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.


    METHODS main_attri_db_load_resolve.

    "! whether main_attri_db_rows stores the row - see there
    METHODS check_attri_stored
      IMPORTING
        ir_attri      TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
      RETURNING
        VALUE(result) TYPE abap_bool.

    " a READ-ONLY reference attribute is write-protected from here: the
    " CLEAR of the detach (and the reattach after the save) would end the
    " request with a runtime error no CATCH stops. Asked before anything is
    " detached, raised as a readable error
    METHODS check_raise_read_only
      IMPORTING
        it_dref TYPE /z2ui5/cl_ui5_srv_model=>ty_t_ref_idx.

    " Is anything the VIEW reads stored under this attribute - the attribute
    " itself, or one of its dissolved descendants at ANY depth (the bound row
    " below a struct alias sits two levels down)? Decides how loud a failed
    " restore is (main_attri_db_load_resolve).
    METHODS check_attri_bound
      IMPORTING
        iv_name       TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.

    " Re-create the cleared outer reference of a dref-to-dref chain so the
    " child row's payload has somewhere to go (main_attri_db_load_resolve).
    " Raises when the parent cannot be reached or cannot take a generic
    " data object.
    METHODS dref_parent_recreate
      IMPORTING
        iv_name TYPE string.

    "! the S-RTTI payload of a row: type and data as two documents, so the
    "! restore parses each once (see z2ui5_cl_ui5_util_context)
    METHODS attri_srtti_store
      IMPORTING
        ir_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
        iv_val   TYPE any.

    "! the payload back into a data object - from the two documents, or from
    "! the one combined document a draft without srtti_type carries
    METHODS attri_srtti_parse
      IMPORTING
        is_attri      TYPE /z2ui5/if_ui5_types=>ty_s_attri
      RETURNING
        VALUE(result) TYPE REF TO data.

    "! the parsed data as a reference the attribute can take - see there
    METHODS attri_srtti_parse_into
      IMPORTING
        is_attri      TYPE /z2ui5/if_ui5_types=>ty_s_attri
        ir_ref        TYPE REF TO data
      RETURNING
        VALUE(result) TYPE REF TO data.

    " the references that share an anonymous object (`<owner>->*`) and are
    " bound on the instance as it is - see main_attri_db_load
    METHODS shared_refs_bound
      RETURNING
        VALUE(result) TYPE string_table.

    METHODS main_attri_db_load_table
      IMPORTING
        ir_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    METHODS main_attri_db_load_dref
      IMPORTING
        ir_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    " does the `<iv_name>->*` row of a reference at a table alias the
    " table of another owner (name_ref) - see main_attri_db_save_srtti
    METHODS dref_check_table_alias
      IMPORTING
        iv_name       TYPE string
      RETURNING
        VALUE(result) TYPE abap_bool.

    " abap_true when a reference row takes a payload of its own on the save
    " (it is bound and owns its target); drops the alias of the children of
    " a CLEARed reference on the way - see main_attri_db_save_srtti
    METHODS dref_check_payload
      IMPORTING
        ir_attri      TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri
        iv_dref       TYPE any
      RETURNING
        VALUE(result) TYPE abap_bool.
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_srv_model_db IMPLEMENTATION.

  METHOD constructor.

    mo_model = model.
    mt_attri = model->mt_attri.

  ENDMETHOD.

  METHOD main_attri_db_load.

    " asked before the payloads: a reference bound by now belongs to a live
    " instance (main_attri_db_load_resolve says why it is the newer state)
    DATA lt_live TYPE string_table.
    DATA temp1 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp1.
      DATA temp2 LIKE sy-subrc.
    lt_live = shared_refs_bound( ).

    main_attri_db_load_resolve( ).

    LOOP AT mt_attri->* REFERENCE INTO lr_attri   "#EC CI_SORTSEQ
         WHERE name_ref IS NOT INITIAL.
      CASE lr_attri->type_kind.
        WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
          main_attri_db_load_table( lr_attri ).
        WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
          IF mo_model->check_alias_capable( lr_attri->name_ref ) = abap_false.
            main_attri_db_load_dref( lr_attri ).
          ENDIF.
      ENDCASE.
    ENDLOOP.

    " a reference that shares an ANONYMOUS object with another one names
    " `<owner>->*` (z2ui5_cl_ui5_srv_model=>entry_refs_pair_shared), and is
    " pointed at that object last: the owner has its object back from the
    " payload by now, and when the way to the owner leads through an alias
    " of the loop above, that alias points at its own owner again. Not on a
    " live instance, whose references still point where the callee left
    " them: one it gave an object of its own would lose that object
    LOOP AT mt_attri->* REFERENCE INTO lr_attri          "#EC CI_SORTSEQ
         WHERE name_ref IS NOT INITIAL
               AND type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
      READ TABLE lt_live WITH KEY table_line = lr_attri->name TRANSPORTING NO FIELDS.
      temp2 = sy-subrc.
      IF mo_model->check_alias_capable( lr_attri->name_ref ) = abap_true
          AND NOT temp2 = 0. "#EC CI_SORTSEQ
        main_attri_db_load_dref( lr_attri ).
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD shared_refs_bound.

    FIELD-SYMBOLS <ref> TYPE any.

    DATA temp3 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp3.
          DATA lr_ref TYPE REF TO data.
    LOOP AT mt_attri->* REFERENCE INTO lr_attri   "#EC CI_SORTSEQ
         WHERE name_ref IS NOT INITIAL
               AND type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
      IF mo_model->check_alias_capable( lr_attri->name_ref ) = abap_false.
        CONTINUE.
      ENDIF.
      TRY.
          lr_ref = mo_model->attri_get_val_ref( lr_attri->name ).
        CATCH cx_root.
          CONTINUE.
      ENDTRY.
      ASSIGN lr_ref->* TO <ref>.
      IF <ref> IS NOT INITIAL.
        INSERT lr_attri->name INTO TABLE result.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD main_attri_db_load_resolve.

    " Only the rows that CARRY a payload are touched: everything the search
    " needs from the other rows travels with them (type_name, type_kind,
    " kind), and a row is resolved fresh whenever it is read or written
    " (attri_get_val_ref). Visiting every row without an owner would cost
    " a dynamic ASSIGN and an RTTI call each, only to rebuild a descriptor
    " the prefilter does not read.
    DATA temp4 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp4.
          DATA lr_ref TYPE REF TO data.
      FIELD-SYMBOLS <live> TYPE data.
          DATA lr_parsed TYPE REF TO data.
          DATA x TYPE REF TO cx_root.
    LOOP AT mt_attri->* REFERENCE INTO lr_attri   "#EC CI_SORTSEQ
         WHERE name_ref IS INITIAL
               AND srtti_data IS NOT INITIAL.

      " Resolving the attribute is allowed to fail quietly: a draft outlives
      " the class it was taken from, so an attribute renamed or deleted in
      " the class meanwhile simply has no address.
      TRY.
          lr_ref = mo_model->attri_get_val_ref( lr_attri->name ).
        CATCH cx_root.
          " ...with one exception: a row that sits behind a reference the
          " save cleared - a dref whose target is itself a dref (`MR_REF->*`
          " holds the payload, `MR_REF` was cleared, so `MO_APP->MR_REF->*`
          " has no address). The outer reference is re-created here so the
          " inner one can be put back below; only a generic REF TO data
          " parent can take the new object, a typed one fails the
          " assignment and keeps the lenient treatment
          IF lr_attri->name_parent IS INITIAL.
            CONTINUE.
          ENDIF.
          TRY.
              dref_parent_recreate( lr_attri->name_parent ).
              lr_ref = mo_model->attri_get_val_ref( lr_attri->name ).
            CATCH cx_root.
              CONTINUE.
          ENDTRY.
      ENDTRY.
      TRY.
          lr_attri->o_typedescr = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data_ref( lr_ref ).
        CATCH cx_root.
          CONTINUE.
      ENDTRY.

      " A reference that is BOUND on the instance the draft is restored
      " against is newer than the payload, and keeps its object: the draft
      " was written when this app went onto the stack, the live instance
      " came back through the callee's draft after the callee ran - and
      " whatever the callee wrote through that reference is in the object,
      " not in the payload (db_load_by_app). A fresh instance from the
      " draft has every reference detached, so it always takes the payload;
      " and skipping here keeps the way back through get_app( id ) from
      " parsing the same payload a second time into the object the first
      " parse built
      ASSIGN lr_ref->* TO <live>.
      IF <live> IS NOT INITIAL.
        CLEAR: lr_attri->srtti_data, lr_attri->srtti_type.
        CONTINUE.
      ENDIF.

      " Bringing the data BACK is a different matter, and it must not fail
      " quietly. main_attri_db_save_srtti has just CLEARED the live reference
      " (the data lives in srtti_data until this line puts it back), so a
      " swallowed failure here leaves the running app holding an unbound
      " reference and an empty table - with nothing raised, nothing logged
      " and nothing to search for. The app renders the round-trip it is in
      " correctly (main_end serializes the model BEFORE db_save) and comes
      " back EMPTY on the next one, which reads as "the view lost its
      " binding" rather than as the state failure it is.
      "
      " Where it surfaces: db_load restores a draft with no TRY of its own, so
      " the round-trip that reads a draft it cannot bring back now answers with
      " the framework's own 500 and the full exception chain - naming the
      " attribute instead of rendering an empty view. (all_xml_stringify never
      " comes through here: the live instance gets its objects back by
      " main_attri_reattach, which has nothing to parse and nothing to raise.)
      "
      " Scoped to attributes the VIEW is bound to - the attribute itself or
      " one of its dissolved children (the data of a dref that dereferences
      " to a table is stored on the PARENT, while the bind flag sits on the
      " `<name>->*` child). Data no view reads keeps the lenient treatment:
      " a scratch reference of an exotic type is no reason to end a session.
      TRY.
          lr_parsed = attri_srtti_parse_into( is_attri = lr_attri->*
                                                    ir_ref   = lr_ref ).
          " a down-cast, not a MOVE - see main_attri_reattach
          <live> ?= lr_parsed.
          CLEAR: lr_attri->srtti_data, lr_attri->srtti_type.
        CATCH cx_root INTO x.
          IF check_attri_bound( lr_attri->name ) = abap_false.
            CONTINUE.
          ENDIF.
          RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
            EXPORTING
              val      = |APP_STATE_RESTORE_ERROR - the data of attribute '{ lr_attri->name }' | &&
                         |could not be restored from the draft|
              previous = x.
      ENDTRY.

    ENDLOOP.

  ENDMETHOD.

  METHOD attri_srtti_store.

    /z2ui5/cl_ui5_util_context=>xml_srtti_stringify_pair( EXPORTING data    = iv_val
                                                         IMPORTING ev_type = ir_attri->srtti_type
                                                                   ev_data = ir_attri->srtti_data ).

  ENDMETHOD.

  METHOD attri_srtti_parse.

    IF is_attri-srtti_type IS NOT INITIAL.
      result = /z2ui5/cl_ui5_util_context=>xml_srtti_parse_pair( iv_type = is_attri-srtti_type
                                                                iv_data = is_attri-srtti_data ).
    ELSE.
      " a draft without srtti_type: one combined document, lexed twice
      result = /z2ui5/cl_ui5_util_context=>xml_srtti_parse( is_attri-srtti_data ).
    ENDIF.

  ENDMETHOD.

  METHOD attri_srtti_parse_into.

    " The parse creates its data object from the type in the payload - a
    " type of its own, structurally equal to the attribute's. A generic
    " REF TO data takes it as it is; a TYPED reference does not: on a
    " system the down-cast of a structure or a table of such a type onto
    " the declared one is refused (CX_SY_MOVE_CAST_ERROR, "not compatible
    " for the purposes of assignment"), while the transpiled runtime does
    " not compare the two. So a typed reference gets a new object of its
    " own type, and the parsed value is copied into it
    FIELD-SYMBOLS <target> TYPE any.
    FIELD-SYMBOLS <source> TYPE any.

    DATA lr_parsed TYPE REF TO data.
    FIELD-SYMBOLS <ref> TYPE data.
    lr_parsed = attri_srtti_parse( is_attri ).
    ASSIGN ir_ref->* TO <ref>.
    result = /z2ui5/cl_ui5_util_context=>rtti_create_data_by_ref_type( <ref> ).
    IF result IS NOT BOUND.
      result = lr_parsed.
      RETURN.
    ENDIF.
    ASSIGN result->* TO <target>.
    ASSIGN lr_parsed->* TO <source>.
    <target> = <source>.

  ENDMETHOD.

  METHOD dref_parent_recreate.

    FIELD-SYMBOLS <parent> TYPE any.
    DATA lr_new TYPE REF TO data.

    DATA lr_parent TYPE REF TO data.
    lr_parent = mo_model->attri_get_val_ref( iv_name ).
    ASSIGN lr_parent->* TO <parent>.
    IF <parent> IS NOT INITIAL.
      RETURN.
    ENDIF.
    " a data object of type REF TO data - the outer reference points at it,
    " the restore of the child row fills it
    CREATE DATA lr_new TYPE REF TO data.
    " a down-cast (see main_attri_reattach): only a parent of type REF TO
    " data takes it, a typed one raises CX_SY_MOVE_CAST_ERROR - the failure
    " main_attri_db_load_resolve catches. A MOVE would end the request
    <parent> ?= lr_new.

  ENDMETHOD.

  METHOD check_attri_bound.

    " every bound row, and the chain of parents above it: the method used
    " to look one level down only, while its promise (and the restore that
    " decides on it) is about every dissolved child
    DATA lv_object TYPE string.
    DATA temp5 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp5.
      DATA lv_name LIKE lr_attri->name.
        DATA lr_up TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    lv_object = |{ iv_name }->*|.
    LOOP AT mt_attri->* REFERENCE INTO lr_attri   "#EC CI_SORTSEQ
         WHERE bind = abap_true.
      lv_name = lr_attri->name.
      WHILE lv_name IS NOT INITIAL.
        IF lv_name = iv_name.
          result = abap_true.
          RETURN.
        ENDIF.
        READ TABLE mt_attri->* REFERENCE INTO lr_up
             WITH TABLE KEY name = lv_name.
        IF sy-subrc <> 0.
          EXIT.
        ENDIF.
        " ...or a row of that chain reads the object iv_name OWNS: the
        " `->*` row of a table alias, a reference that shares the object
        " of this one - both name `<owner>->*`
        IF lr_up->name_ref = lv_object.
          result = abap_true.
          RETURN.
        ENDIF.
        lv_name = lr_up->name_parent.
      ENDWHILE.
    ENDLOOP.

  ENDMETHOD.

  METHOD main_attri_db_load_table.
    DATA lr_ref_source TYPE REF TO data.
    DATA lr_attri_parent TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_parent TYPE REF TO data.
    FIELD-SYMBOLS <parent_ref> TYPE data.

    " only the `<name>->*` row is the alias of a table. The row BELOW a
    " struct alias - `<alias>->comp`, carrying `<owner>-comp` as name_ref
    " for the binding search - is not one: the struct alias itself is
    " re-pointed by main_attri_db_load_dref, and following its table
    " component here would re-point the reference at that component on
    " every restore (the parent-is-dref guard below holds for both rows and
    " cannot tell them apart) - a REF TO data at `{ id, t_items }` would
    " come back dereferencing to the table
    IF mo_model->check_alias_capable( ir_attri->name ) = abap_false.
      RETURN.
    ENDIF.

    " a row whose owner cannot be reached is skipped, like an unreachable
    " row in main_attri_db_load_resolve: the draft outlives the class it was
    " taken from, and a host that holds its sub-app in a REF TO object can
    " have swapped it for an instance of another class (sample 338) - the
    " rows of the old class name attributes the new one does not have
    TRY.
        lr_ref_source = mo_model->attri_get_val_ref( ir_attri->name_ref ).
      CATCH cx_root.
        RETURN.
    ENDTRY.

    READ TABLE mt_attri->* REFERENCE INTO lr_attri_parent
         WITH TABLE KEY name = ir_attri->name_parent.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    " only a data reference can be pointed at the owner's object - the
    " alias pass pairs no other row as an alias (check_alias_capable), and
    " a draft that says otherwise is not followed into a typed attribute
    IF lr_attri_parent->type_kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
      RETURN.
    ENDIF.

    " through the model's own resolution - see main_attri_db_load_dref
    TRY.
        lr_parent = mo_model->attri_get_val_ref( lr_attri_parent->name ).
      CATCH cx_root.
        RETURN.
    ENDTRY.
    ASSIGN lr_parent->* TO <parent_ref>.

    " the owner's data object itself - the reference attri_get_val_ref
    " answered points at it already. A down-cast: the parent may be a typed
    " reference (REF TO ty_t_head), see main_attri_reattach
    <parent_ref> ?= lr_ref_source.

  ENDMETHOD.

  METHOD main_attri_db_load_dref.

    " only a reference the alias pass paired ITSELF is followed. A reference
    " row BELOW an alias - `<alias>->r_val` - carries `<owner>-r_val` as
    " name_ref only because refs_below_set rewrites every row under the
    " alias for the binding search; once the alias is re-pointed at its
    " owner both paths name the SAME variable, and following the row made
    " it point at itself, the payload lost on restore. The owner's own row
    " restores that component whenever it is an alias of its own
    DATA lr_attri_parent TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    DATA lr_source TYPE REF TO data.
    DATA lr_target TYPE REF TO data.
    FIELD-SYMBOLS <source_ref> TYPE any.
    FIELD-SYMBOLS <parent_ref> TYPE any.
    FIELD-SYMBOLS <copy> TYPE any.
        DATA lr_copy TYPE REF TO data.
    READ TABLE mt_attri->* REFERENCE INTO lr_attri_parent
         WITH TABLE KEY name = ir_attri->name_parent.
    IF sy-subrc = 0 AND lr_attri_parent->name_ref IS NOT INITIAL.
      RETURN.
    ENDIF.

    " both ends through the model's own resolution: a path that leads over
    " an interface-typed object reference has no address for a plain
    " dynamic ASSIGN on a system (attri_walk_hops), and a reference left
    " unbound for that reason would be worse than the copy it replaced. An
    " end that cannot be reached is skipped, as in main_attri_db_load_table
    TRY.
        lr_source = mo_model->attri_get_val_ref( ir_attri->name_ref ).
        lr_target = mo_model->attri_get_val_ref( ir_attri->name ).
      CATCH cx_root.
        RETURN.
    ENDTRY.
    ASSIGN lr_source->* TO <source_ref>.
    ASSIGN lr_target->* TO <parent_ref>.

    " by down-cast: the attribute may be typed (REF TO ty_t_head), see
    " main_attri_reattach
    TRY.
        <parent_ref> ?= lr_source.
      CATCH cx_sy_move_cast_error.
        " a TYPED reference that shares the object of a generic one: the
        " owner's object came from the payload with a type of its own
        " (attri_srtti_parse_into), which a system does not cast onto the
        " declared one. The value then, in an object of the declared type -
        " the state before the two were paired, and no failed restore
        lr_copy = /z2ui5/cl_ui5_util_context=>rtti_create_data_by_ref_type( <parent_ref> ).
        IF lr_copy IS NOT BOUND.
          RETURN.
        ENDIF.
        ASSIGN lr_copy->* TO <copy>.
        <copy> = <source_ref>.
        <parent_ref> ?= lr_copy.
    ENDTRY.

  ENDMETHOD.

  METHOD main_attri_db_save_srtti.
    DATA lt_dref TYPE /z2ui5/cl_ui5_srv_model=>ty_t_ref_idx.
    FIELD-SYMBOLS <dref> TYPE any.
    FIELD-SYMBOLS <val_deref> TYPE any.
    DATA temp6 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp6.
          DATA lr_dref_var TYPE REF TO data.
      DATA temp7 TYPE REF TO data.
DATA temp1 TYPE /z2ui5/cl_ui5_srv_model=>ty_s_ref_idx.
      DATA lo_descr TYPE REF TO cl_abap_typedescr.
    DATA temp8 LIKE LINE OF lt_dref.
    DATA lr_dref LIKE REF TO temp8.
        DATA temp9 TYPE /z2ui5/cl_ui5_srv_model=>ty_s_ref_idx.

    " what an earlier save on this instance detached is gone: put back by
    " main_attri_reattach, or replaced by the parse of main_attri_db_load.
    " Kept, it would be what a later reattach hands out - the objects of
    " a previous roundtrip, silently, because the INSERT below cannot
    " replace an entry of the same name (found by live_recreated_same_type)
    CLEAR mo_model->mt_detached.

    mo_model->dissolve( ).

    " every data reference of the instance, resolved ONCE: the address of
    " the reference variable is kept for the detach below, the target it
    " points at is described and stored here. Two passes on purpose: a
    " reference whose target is itself a reference (`MR_REF->*` holds the
    " payload) is reached through its parent, which has to stay bound
    " until every payload is taken

    LOOP AT mt_attri->* REFERENCE INTO lr_attri   "#EC CI_SORTSEQ
         WHERE type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.

      " through the model's own resolution: behind an interface-typed object
      " reference a plain dynamic ASSIGN finds no attribute of the class
      " (attri_walk_hops) - the reference was then skipped here, went into
      " the asXML as it is and failed there (APP_SERIALIZATION_ERROR)
      TRY.
          lr_dref_var = mo_model->attri_get_val_ref( lr_attri->name ).
        CATCH cx_root.
          CONTINUE.
      ENDTRY.
      ASSIGN lr_dref_var->* TO <dref>.
      " never this row table itself: a public object attribute of the app
      " can lead the dissolve walk back to the container (diss_oref skips
      " the client for that reason), and detaching THIS reference writes an
      " empty MT_ATTRI into the draft - a second guard, so no other route
      " into the framework graph can do it either
      IF <dref> = mt_attri.
        CONTINUE.
      ENDIF.
GET REFERENCE OF <dref> INTO temp7.
CLEAR temp1.
temp1-name = lr_attri->name.
temp1-ref = temp7.
INSERT temp1 INTO TABLE lt_dref.

      IF dref_check_payload( ir_attri = lr_attri
                             iv_dref  = <dref> ) = abap_false.
        CONTINUE.
      ENDIF.
      UNASSIGN <val_deref>.
      ASSIGN <dref>->* TO <val_deref>.
      IF <val_deref> IS NOT ASSIGNED.
        CONTINUE.
      ENDIF.
      lo_descr = /z2ui5/cl_ui5_util_context=>rtti_get_typedescr_by_data( <val_deref> ).

      CASE lo_descr->type_kind.

        WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.

          " a dref whose deref is a TABLE has at most ONE dissolved child:
          " diss_dref's non-struct branch creates the single `<name>->*` row
          " (only a struct deref fans out into several children, and that
          " case is the struct branch below). When that child aliases a
          " table of another owner (name_ref), the load points the reference
          " at that owner again and there is no payload. Every other table
          " is stored - also one WITHOUT a child: a reference that was still
          " INITIAL when the rows were dissolved and got its table later,
          " never bound, is never dissolved again (dissolve has nothing
          " pending), and storing only when the child exists would lose
          " that table from the draft. Only the REFERENCE is detached (below) -
          " the table itself stays as it is, and main_attri_reattach hands
          " it back to the live instance untouched
          IF dref_check_table_alias( lr_attri->name ) = abap_false.
            attri_srtti_store( ir_attri = lr_attri
                               iv_val   = <val_deref> ).
          ENDIF.

        WHEN /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct1 OR /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_struct2.
          attri_srtti_store( ir_attri = lr_attri
                             iv_val   = <val_deref> ).

        WHEN OTHERS.
          " an ELEMENTARY deref (CREATE DATA mr TYPE string / i / ...) is
          " neither a table (one dissolved child, above) nor a structure.
          " Falling through this CASE would let the detach below clear the
          " reference with nothing to restore it, so a bound `mr->*` would be
          " gone after the first roundtrip - in memory and in the draft.
          " Same stringify as the struct branch, restored the same way by
          " main_attri_db_load_resolve. A deref that is itself a reference
          " is left alone: S-RTTI cannot serialize it, so it is cleared
          IF lo_descr->kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_elem.
            attri_srtti_store( ir_attri = lr_attri
                               iv_val   = <val_deref> ).
          ENDIF.

      ENDCASE.

    ENDLOOP.

    check_raise_read_only( lt_dref ).

    " the detach, over the addresses resolved above. Clearing the ref
    " detaches the target data object from serialization; dereferencing
    " and clearing the target itself is unnecessary. The reference is kept
    " aside for main_attri_reattach - the live instance gets the same
    " object back instead of a parsed copy
    LOOP AT lt_dref REFERENCE INTO lr_dref.
      ASSIGN lr_dref->ref->* TO <dref>.
      " only a bound reference is written: an initial one has nothing to
      " detach, and a READ-ONLY one that check_raise_read_only let through
      " for being initial must not be written at all
      IF <dref> IS BOUND.
        CLEAR temp9.
        temp9-name = lr_dref->name.
        temp9-ref = <dref>.
        INSERT temp9 INTO TABLE mo_model->mt_detached.
        CLEAR <dref>.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD main_attri_db_rows.

    " Most rows of the table are no state: dissolving an app writes one row
    " per component of every public structure, of every object it holds -
    " an app shaped like a large warehouse app has 436 rows, 21 of them
    " bound, and those are a tenth of its draft. The bound rows are what
    " the model reads and writes (main_json_stringify, main_json_to_attri,
    " the snapshot - each loops `bind = abap_true`); the others are a cache
    " of the binding search. A row the draft leaves out costs, when a later
    " _bind( ) asks for it, one miss and one main_attri_refresh - which
    " writes the whole table again (main_attri_search).
    "
    " So only LEAVES are left out: elementary rows (no child can hang below
    " them) that are not bound, carry no alias and do not sit below a data
    " reference. Every other row stays, and why it must:
    " - tables, structures and references own or alias a data object: the
    "   alias pass (attri_update_entry_refs) clears the name_ref of a row
    "   whose owner row is missing, and the alias comes back from the next
    "   draft as a COPY - the draft grows, the app writes into a twin
    " - the chain of parents of a kept row: check_attri_bound walks it, and
    "   main_attri_db_load_dref asks the parent of an alias - a chain is
    "   kept whole, since every parent is a structure or a reference
    " - every row below a data reference: the payload and its restore are
    "   decided on that chain (main_attri_db_load_resolve, the alias guard)
    " An unbound row an INTERFACE declares (`LIF~ATTR`) is an ordinary leaf:
    " a binding that misses it rebuilds the table like any other, and
    " main_attri_refresh turns the interface rows on again for a table that
    " carries a bound `~` row; with none, the fourth attempt of
    " main_attri_search does.
    "
    " The type descriptor is never stored: an object reference that the
    " load cannot use - dissolve_run resolves the descriptor of a row
    " afresh from the live attribute when it needs one, and everything the
    " search compares travels as text (type_name, type_kind, kind)
    DATA temp10 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp10.
      DATA lr_row TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.
    LOOP AT mt_attri->* REFERENCE INTO lr_attri.
      IF check_attri_stored( lr_attri ) = abap_false.
        CONTINUE.
      ENDIF.
      " one copy per row, cleared where it lands (o_typedescr is in no key)
      INSERT lr_attri->* INTO TABLE result REFERENCE INTO lr_row.
      CLEAR lr_row->o_typedescr.
    ENDLOOP.

  ENDMETHOD.

  METHOD check_attri_stored.
    DATA lv_parent LIKE ir_attri->name_parent.
      DATA lr_up TYPE REF TO /z2ui5/if_ui5_types=>ty_s_attri.

    " a row without a kind (written by a draft older than the component)
    " is kept: nothing says it is a leaf
    IF ir_attri->bind = abap_true
        OR ir_attri->kind <> /z2ui5/cl_ui5_util_context=>cv_typedescr_kind_elem
        OR ir_attri->name_ref IS NOT INITIAL.
      result = abap_true.
      RETURN.
    ENDIF.

    lv_parent = ir_attri->name_parent.
    WHILE lv_parent IS NOT INITIAL.
      READ TABLE mt_attri->* REFERENCE INTO lr_up
           WITH TABLE KEY name = lv_parent.
      IF sy-subrc <> 0.
        RETURN.
      ENDIF.
      IF lr_up->type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_dref.
        result = abap_true.
        RETURN.
      ENDIF.
      lv_parent = lr_up->name_parent.
    ENDWHILE.

  ENDMETHOD.

  METHOD main_attri_reattach.

    FIELD-SYMBOLS <dref> TYPE any.

    DATA temp11 LIKE LINE OF mo_model->mt_detached.
    DATA lr_detached LIKE REF TO temp11.
          DATA lr_dref_var TYPE REF TO data.
    DATA temp12 LIKE LINE OF mt_attri->*.
    DATA lr_attri LIKE REF TO temp12.
    LOOP AT mo_model->mt_detached REFERENCE INTO lr_detached.
      " the way the save reached it - see main_attri_db_save_srtti
      TRY.
          lr_dref_var = mo_model->attri_get_val_ref( lr_detached->name ).
        CATCH cx_root.
          CONTINUE.
      ENDTRY.
      ASSIGN lr_dref_var->* TO <dref>.
      " a down-cast, not a MOVE: the row keeps the reference as REF TO data,
      " the attribute is typed (REF TO string, REF TO ty_t_head, ...). On a
      " system `=` between two data references of different static types is
      " OBJECTS_NOT_COMPATIBLE - a runtime error, no exception - while the
      " transpiled runtime does not compare reference types at all
      <dref> ?= lr_detached->ref.
    ENDLOOP.
    CLEAR mo_model->mt_detached.

    " the payloads served their purpose in the draft; on the live rows they
    " would only be stale by the next save, which writes them again
    LOOP AT mt_attri->* REFERENCE INTO lr_attri "#EC CI_SORTSEQ
         WHERE srtti_data IS NOT INITIAL.
      CLEAR: lr_attri->srtti_data, lr_attri->srtti_type.
    ENDLOOP.

  ENDMETHOD.

  METHOD dref_check_table_alias.

    LOOP AT mt_attri->* TRANSPORTING NO FIELDS USING KEY parent
         WHERE name_parent = iv_name
               AND name_ref IS NOT INITIAL
               AND type_kind = /z2ui5/cl_ui5_util_context=>cv_typedescr_typekind_table.
      result = abap_true.
      RETURN.
    ENDLOOP.

  ENDMETHOD.

  METHOD dref_check_payload.
    DATA temp1 TYPE xsdboolean.

    " a reference the app CLEARed points at nothing - and its dissolved
    " children still carry the alias of the target it pointed at
    " (name_ref on the `->*` row). The load re-points the reference at that
    " owner unconditionally, so the CLEAR would be undone by the next restore:
    " the alias only gets re-checked for rows a live reference resolves,
    " which an unbound one cannot be. Drop it here instead
    IF iv_dref IS INITIAL.
      mo_model->refs_below_set( iv_parent = ir_attri->name
                      iv_from             = |{ ir_attri->name }->|
                      iv_to               = `` ).
      RETURN.
    ENDIF.

    " a payload only for a reference that OWNS its target - an alias
    " (name_ref) is pointed at its owner again on the load
    temp1 = boolc( ir_attri->name_ref IS INITIAL ).
    result = temp1.

  ENDMETHOD.

  METHOD check_raise_read_only.

    FIELD-SYMBOLS <dref> TYPE any.
    DATA temp13 LIKE LINE OF it_dref.
    DATA lr_dref LIKE REF TO temp13.
    LOOP AT it_dref REFERENCE INTO lr_dref.
      " an initial reference is not written by the detach's CLEAR either
      " (the reattach has nothing to put back) - an app with a READ-ONLY
      " reference it never fills keeps saving
      UNASSIGN <dref>.
      ASSIGN lr_dref->ref->* TO <dref>.
      IF <dref> IS NOT ASSIGNED OR <dref> IS INITIAL.
        CONTINUE.
      ENDIF.
      IF mo_model->check_attri_read_only( lr_dref->name ) = abap_true.
        RAISE EXCEPTION TYPE /z2ui5/cx_ui5_util_error
          EXPORTING
            val = |APP_SERIALIZATION_ERROR - the data reference '{ lr_dref->name }' is READ-ONLY: | &&
                  |the framework detaches it for the draft and cannot write it. Remove READ-ONLY|.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

ENDCLASS.
