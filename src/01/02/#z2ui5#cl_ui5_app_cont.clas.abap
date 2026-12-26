CLASS /z2ui5/cl_ui5_app_cont DEFINITION PUBLIC.

  PUBLIC SECTION.

    INTERFACES if_serializable_object.

    DATA mt_attri TYPE REF TO /z2ui5/if_ui5_types=>ty_t_attri.
    DATA mo_app   TYPE REF TO object.
    DATA ms_draft TYPE /z2ui5/cl_ui5_srv_draft=>ty_s_draft.
    " Hash routing mode of THIS app (z2ui5_if_client=>cs_nav_mode), set via
    " follow_up_action( cs_event-hash_routing ). It lives on the app - and therefore in its
    " draft - rather than on the session, so it is re-sent with every response
    " of this app: an app configures routing ONCE (in check_on_init, the way a
    " UI5 app configures it once in the manifest) instead of re-asserting it on
    " every render, and an app the user navigates back to keeps its own mode
    " even when the app in between ran with a different one.
    DATA mv_nav_mode TYPE string.

    " Whether THIS app handed out app-state links, set via
    " client->app_state_set_active( ) or
    " follow_up_action( cs_event-app_state_set_active ). The app state IS
    " KEEP routing (mv_nav_mode above, which app_state_set_active sets with
    " it): the URL carries the route #/app/<CLASS>/<DRAFT>, and there is no
    " hash format and no frontend action of its own. The flag stays for the
    " two things the routing mode alone does not say: the chain of such an
    " app is not pruned (db_save) - every URL it handed out names a draft a
    " bookmark may hold - and a draft saved before the two were one carries
    " only the flag, from which z2ui5_cl_ui5_handler=>main_end_nav gives it
    " the mode. On the app - and therefore in its draft - for the same
    " reason as mv_nav_mode.
    DATA mv_app_state_active TYPE abap_bool.

    " What the browser told us about itself. It lives on the app - and
    " therefore in its draft - so the frontend sends it once per page load
    " instead of with every roundtrip. A draft reopened from a DIFFERENT
    " browser overwrites it: that browser's first roundtrip carries its own
    " block, and z2ui5_cl_ui5_handler=>session_merge takes whatever a request
    " brings over whatever the draft held.
    DATA ms_session TYPE /z2ui5/if_ui5_types=>ty_s_session.

    " Lifecycle state of THIS app. Both live here, not on z2ui5_if_app:
    " they are framework bookkeeping, not something an app
    " implements, and every reader already holds this wrapper. They live on
    " the app - and therefore in its draft - exactly like mv_nav_mode above,
    " so a restored draft knows whether its app already ran its init block and
    " whether the session is sticky.
    " An app asks client->check_on_init( ) whether this is the first render, and
    " client->set_session_stateful( ) to switch sticky on.
    DATA mv_check_sticky      TYPE abap_bool.
    DATA mv_check_initialized TYPE abap_bool.

    " The tag THIS app gave its last nav_app_call( tag = ... ) - why it
    " called. On the app - and therefore in its draft, saved at the hop - so
    " it is there again when the called app leaves and this app is restored
    " from the stack: z2ui5_if_client~get_nav_tag( ) answers it on that one
    " roundtrip. Every nav_app_call( ) writes it, an untagged one clears it.
    DATA mv_nav_tag TYPE string.

    " automatic model update: set when main( ) changed a bound value and the
    " roundtrip then LEFT this app without a response of its own - a
    " nav_app_call ends the dispatch iteration in factory_stack_call, and
    " the change is never pushed. The next roundtrip this app answers
    " (coming back from the called app) pushes the model even when its own
    " main( ) changed nothing; main_end clears it with every display or
    " push. Set as well for an app that is returned to (factory_stack_leave):
    " the app being left may have written into it. No digest of the client model is kept here: the pre-main( )
    " snapshot is a copy of the bound values
    " (z2ui5_cl_ui5_srv_mdl_out=>main_snapshot), cheap enough to take on every
    " roundtrip, so nothing about the client model has to survive a draft
    " except this one bit
    DATA mv_model_client_stale TYPE abap_bool.

    " Draft ids pruning must never delete (z2ui5_if_ui5_draft_store=>
    " prune_chain, through draft_keep_per_chain): an id handed out
    " as an app state link (z2ui5_if_client~app_state_get_href) and the
    " draft a route or app state restore started from. On the app - and
    " therefore in its draft - because pruning walks the chain from the
    " draft being saved, and the ids it must stop at are known only to the
    " roundtrip that handed them out; every later draft of the app carries
    " them on, and a session restored from a share link inherits them. A
    " draft is a candidate exactly once, when it falls to depth keep + 1,
    " so the list keeps only the last c_draft_keep_max ids. A draft that
    " carries no element for it deserializes with an empty list
    DATA mt_draft_keep TYPE string_table.

    CONSTANTS c_draft_keep_max TYPE i VALUE 50.

    " The declarative timer of THIS app (z2ui5_if_client~timer_set /
    " timer_stop) and the one last sent to the browser for it - see
    " z2ui5_if_ui5_types=>ty_s_timer. On the app - and therefore in its
    " draft - so the app need not remember whether the browser still runs
    " it: z2ui5_cl_ui5_handler=>main_end_timer arms it again whenever the app
    " gets the screen (a start, a restore, every hop back to it) and sends
    " nothing while it is unchanged and running. A hop away clears
    " ms_timer_sent (z2ui5_cl_ui5_action=>prepare_app_stack). A draft that
    " carries no element for either deserializes with no timer
    DATA ms_timer      TYPE /z2ui5/if_ui5_types=>ty_s_timer.
    DATA ms_timer_sent TYPE /z2ui5/if_ui5_types=>ty_s_timer.

    "! the pre-main( ) snapshot of the bound values - see
    "! z2ui5_cl_ui5_srv_mdl_out=>main_snapshot
    METHODS model_snapshot
      RETURNING
        VALUE(result) TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_snapshot.

    METHODS model_snapshot_changed
      IMPORTING
        snapshot      TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_snapshot
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! Refresh z2ui5_if_app~id_draft on the wrapped app. Not a courtesy: it is
    "! the handle db_load_by_app( ) resolves an app reference by, so it has to
    "! follow ms_draft-id whenever that changes.
    METHODS app_refresh_draft_id.

    METHODS model_update
      IMPORTING
        it_before  TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_t_snapshot
        is_request TYPE /z2ui5/if_ui5_types=>ty_s_request
      EXPORTING
        ev_model   TYPE string
        ev_base    TYPE string
        ev_cells   TYPE string.

    METHODS model_json_stringify
      RETURNING
        VALUE(result) TYPE string.

    "! Apply the incoming client model to the app's bound attributes and
    "! return what the delta could NOT apply (see
    "! z2ui5_if_client=>ty_s_model_skip). The list is RETURNED rather than
    "! stored on this object on purpose: this object is serialized into the
    "! draft, and a trace that outlived its roundtrip would be handed to the
    "! app again after the next restore.
    "! iv_path is the node of io_model the attributes sit below - the MODEL
    "! path of a request tree (ty_s_request-model_path), or nothing when
    "! io_model is the model itself
    METHODS model_json_parse
      IMPORTING
        io_model      TYPE REF TO /z2ui5/if_ui5_ajs
        iv_path       TYPE string OPTIONAL
      RETURNING
        VALUE(result) TYPE /z2ui5/if_client=>ty_t_model_skip.

    METHODS all_xml_stringify
      RETURNING
        VALUE(result) TYPE string.

    CLASS-METHODS all_xml_parse
      IMPORTING
        !xml          TYPE clike
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_app_cont.

    "! The serializer the framework uses. Without set_serializer( ) this
    "! answers a fresh z2ui5_cl_ui5_serializer on every call - the asXML
    "! round trip that has always run here - so a system that installs
    "! nothing behaves identically.
    CLASS-METHODS get_serializer
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/if_ui5_serializer.

    "! Install a host's own serializer. Meant for a runtime that is not an
    "! SAP system, where CALL TRANSFORMATION id over a type descriptor has no
    "! counterpart, and for tests. An unbound reference restores the default.
    "! @parameter serializer | the implementation to use from now on
    CLASS-METHODS set_serializer
      IMPORTING
        serializer TYPE REF TO /z2ui5/if_ui5_serializer.

    TYPES:
      BEGIN OF ty_s_buffer,
        id         TYPE string,
        app        TYPE REF TO /z2ui5/cl_ui5_app_cont,
        " the draft as it was read - what z2ui5_cl_ui5_action=>
        " factory_by_frontend hands main_end_reuse to compare against. Empty
        " for a container db_load_by_app built around a live instance
        data       TYPE string,
        timestampl TYPE timestampl,
        s_draft    TYPE /z2ui5/if_ui5_draft_store=>ty_s_draft,
      END OF ty_s_buffer.

    CLASS-DATA mt_buffer TYPE SORTED TABLE OF ty_s_buffer WITH UNIQUE KEY id.

    CLASS-METHODS db_load
      IMPORTING
        !id           TYPE clike
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_app_cont.

    CLASS-METHODS db_load_by_app
      IMPORTING
        app           TYPE REF TO /z2ui5/if_app
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_app_cont.

    CLASS-METHODS db_load_buffer_clear.

    METHODS constructor.
    METHODS db_save.

    "! What db_load( ) read for this id in this request - empty when it was
    "! not read here
    CLASS-METHODS db_load_buffered
      IMPORTING
        !id           TYPE clike
      RETURNING
        VALUE(result) TYPE ty_s_buffer.

    "! Whether this container, saved under the ids of the draft it was
    "! loaded from, would be that draft byte for byte. When it would, the
    "! container takes those ids back (and the app its id_draft) and the
    "! caller answers with that draft instead of saving a new one; when it
    "! would not, nothing changed. See z2ui5_cl_ui5_handler=>main_end_reuse
    METHODS db_check_unchanged
      IMPORTING
        is_loaded     TYPE ty_s_buffer
      RETURNING
        VALUE(result) TYPE abap_bool.

    "! Remember a draft id pruning must keep - see mt_draft_keep
    METHODS draft_keep
      IMPORTING
        !id TYPE clike.

  PROTECTED SECTION.
    TYPES:
      BEGIN OF ty_s_heap_tok,
        off TYPE i,
        len TYPE i,
        id  TYPE string,
      END OF ty_s_heap_tok.
    TYPES ty_t_heap_tok TYPE STANDARD TABLE OF ty_s_heap_tok WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_heap_id,
        id TYPE string,
      END OF ty_s_heap_id.
    TYPES ty_t_heap_id TYPE HASHED TABLE OF ty_s_heap_id WITH UNIQUE KEY id.

    " Unbound unless a host installed one. Deliberately NOT pre-filled: the
    " shipped serializer holds no state, so answering a fresh one behaves
    " exactly like sharing one.
    CLASS-DATA gi_serializer TYPE REF TO /z2ui5/if_ui5_serializer.

    METHODS create_model
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_srv_model.

    " the draft's document, read and parsed into a new container - the
    " first half of db_load_by_app (db_load does the same two steps inline:
    " it keeps the document and its timestamp for the buffer)
    CLASS-METHODS draft_parse
      IMPORTING
        iv_id         TYPE clike
      RETURNING
        VALUE(result) TYPE REF TO /z2ui5/cl_ui5_app_cont.

    CLASS-METHODS xml_norm_heap_ids
      IMPORTING
        iv_xml        TYPE string
      RETURNING
        VALUE(result) TYPE string.
    CLASS-METHODS xml_heap_scan
      IMPORTING
        iv_xml        TYPE string
        iv_needle     TYPE string
        iv_allow_open TYPE abap_bool
      CHANGING
        ct_tok        TYPE ty_t_heap_tok
        ct_ids        TYPE ty_t_heap_id.
    CLASS-METHODS xml_heap_id_at
      IMPORTING
        iv_xml        TYPE string
        iv_start      TYPE i
        iv_allow_open TYPE abap_bool
      RETURNING
        VALUE(result) TYPE string.
    CLASS-METHODS xml_heap_delim_ok
      IMPORTING
        iv_xml        TYPE string
        iv_after      TYPE i
        iv_allow_open TYPE abap_bool
      RETURNING
        VALUE(result) TYPE abap_bool.
  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_ui5_app_cont IMPLEMENTATION.

  METHOD all_xml_parse.

    result ?= get_serializer( )->parse( xml ).

  ENDMETHOD.

  METHOD get_serializer.

    IF gi_serializer IS BOUND.
      result = gi_serializer.
      RETURN.
    ENDIF.
    CREATE OBJECT result TYPE /z2ui5/cl_ui5_serializer.

  ENDMETHOD.

  METHOD set_serializer.

    gi_serializer = serializer.

  ENDMETHOD.

  METHOD all_xml_stringify.

    result = get_serializer( )->stringify( me ).

  ENDMETHOD.

  METHOD constructor.

    CREATE DATA mt_attri.

  ENDMETHOD.

  METHOD db_load.

    DATA temp34 TYPE string.
    DATA lv_id LIKE temp34.
    DATA lr_buf TYPE REF TO /z2ui5/cl_ui5_app_cont=>ty_s_buffer.
    DATA ls_db TYPE /z2ui5/if_ui5_draft_store=>ty_s_db.
    DATA ls_draft LIKE result->ms_draft.
    DATA temp35 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp36 TYPE /z2ui5/cl_ui5_app_cont=>ty_s_buffer.
    temp34 = id.
    lv_id = temp34.

    READ TABLE mt_buffer REFERENCE INTO lr_buf WITH TABLE KEY id = lv_id.
    IF sy-subrc = 0.
      result = lr_buf->app.
      RETURN.
    ENDIF.

    ls_db = /z2ui5/cl_ui5_srv_draft=>get_instance( )->read_draft( id ).
    result = all_xml_parse( ls_db-data ).
    " the ids before anybody changed them - factory_by_frontend mints the
    " next ones right after
    ls_draft = result->ms_draft.
    CREATE OBJECT temp35 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = result->create_model( ).
    temp35->main_attri_db_load( ).

    CLEAR temp36.
    temp36-id = lv_id.
    temp36-app = result.
    temp36-data = ls_db-data.
    temp36-timestampl = ls_db-timestampl.
    temp36-s_draft = ls_draft.
    INSERT temp36 INTO TABLE mt_buffer.

  ENDMETHOD.

  METHOD db_load_buffer_clear.

    CLEAR mt_buffer.

  ENDMETHOD.

  METHOD db_load_by_app.

    " the container this request already built for the draft, when its app
    " IS the instance handed in. nav_app_leave( ) without a target resolves
    " the caller through get_app( ), which parses the draft and buffers the
    " container, and the stack hop then asked for the same draft again - the
    " asXML parse of the caller's whole state twice per popup close and
    " value-help return. The identity check is exactly what the comment
    " below asks for: that container's references ARE restored against
    " `app`, because `app` is the instance it deserialized. A buffered
    " container around a DIFFERENT instance of the same id stays unusable
    " here, as before
    DATA lr_buf TYPE REF TO /z2ui5/cl_ui5_app_cont=>ty_s_buffer.
    DATA temp37 TYPE REF TO /z2ui5/cl_ui5_srv_model_db.
    DATA temp38 TYPE /z2ui5/cl_ui5_app_cont=>ty_s_buffer.
    READ TABLE mt_buffer REFERENCE INTO lr_buf
         WITH TABLE KEY id = app->id_draft.
    IF sy-subrc = 0 AND lr_buf->app->mo_app = app.
      result = lr_buf->app.
      RETURN.
    ENDIF.

    result = draft_parse( app->id_draft ).

    " mo_app is assigned BEFORE the attribute load, and that ordering is the
    " whole difference to db_load( ): the references are restored against the
    " LIVE app instance the stack is navigating to, not against the one the
    " draft deserialized into.
    result->mo_app = app.
    CREATE OBJECT temp37 TYPE /z2ui5/cl_ui5_srv_model_db EXPORTING MODEL = result->create_model( ).
    temp37->main_attri_db_load( ).

    " Publish the container in the per-request buffer so a later db_load( ) of
    " the same draft id hands back THIS object instead of parsing the draft a
    " second time into a second container - two containers for one draft mean
    " whoever reaches the other one mutates state nobody else sees.
    " Never answered from an EXISTING buffer entry (beyond the identity case
    " at the top): a container that came from db_load( ) has its attributes
    " restored against the deserialized app, and this method's caller needs
    " them pointing at `app`. So the two loaders stay distinct in that
    " direction on purpose - do not "simplify" this into a buffer lookup.
    " An entry for the id around ANOTHER instance is REPLACED, not kept: the
    " stack now runs `app`, so that is what a later db_load( ) of the id has
    " to answer, and a second hop to `app` finds it at the top instead of
    " parsing the draft again. A plain INSERT would fail on the unique key
    " with sy-subrc 4, silently, and the stale container would stay
    DELETE TABLE mt_buffer WITH TABLE KEY id = app->id_draft.
    CLEAR temp38.
    temp38-id = app->id_draft.
    temp38-app = result.
    INSERT temp38 INTO TABLE mt_buffer.

  ENDMETHOD.

  METHOD app_refresh_draft_id.
    DATA temp39 TYPE REF TO /z2ui5/if_app.

    IF mo_app IS NOT BOUND.
      RETURN.
    ENDIF.

    temp39 ?= mo_app.
    temp39->id_draft = ms_draft-id.

  ENDMETHOD.

  METHOD db_save.
    DATA li_store TYPE REF TO /z2ui5/if_ui5_draft_store.
    DATA temp40 TYPE /z2ui5/if_ui5_exit=>ty_s_http_config_post.
    DATA ls_config LIKE temp40.

    IF mo_app IS BOUND.
      mv_check_initialized = abap_true.
      app_refresh_draft_id( ).
    ENDIF.

    li_store = /z2ui5/cl_ui5_srv_draft=>get_instance( ).
    li_store->create( draft     = ms_draft
                      model_xml = all_xml_stringify( ) ).

    " draft_keep_per_chain (2 by default): the draft that fell out of the window
    " goes now instead of when cleanup( ) finds it old. Not for an app
    " whose app state hash is active - its URL names every draft, and a
    " bookmark of any of them must last until the expiry. A failure here
    " costs nothing but the draft's earlier end: the save above is done
    " and committed, and cleanup( ) still takes the draft by age
    IF mv_app_state_active = abap_true.
      RETURN.
    ENDIF.
    CLEAR temp40.
    ls_config = temp40.
    /z2ui5/cl_ui5_user_exit=>config_http_post( CHANGING cs_config = ls_config ).
    IF ls_config-draft_keep_per_chain <= 0.
      RETURN.
    ENDIF.
    TRY.
        li_store->prune_chain( draft     = ms_draft
                               keep      = ls_config-draft_keep_per_chain
                               t_protect = mt_draft_keep ).
      CATCH cx_root ##NO_HANDLER.
    ENDTRY.

  ENDMETHOD.

  METHOD db_load_buffered.

    DATA temp41 TYPE string.
    DATA lv_id LIKE temp41.
    temp41 = id.
    lv_id = temp41.
    READ TABLE mt_buffer INTO result WITH TABLE KEY id = lv_id.
    IF sy-subrc <> 0.
      CLEAR result.
    ENDIF.

  ENDMETHOD.

  METHOD db_check_unchanged.
    DATA ls_draft LIKE ms_draft.
    DATA lv_initialized LIKE mv_check_initialized.
    DATA lv_now TYPE string.

    " Only the shipped serializer, whose text IS the state. A host's own
    " need not answer the same text for the same state - the Node host's
    " (node/srv/zcl_serializer_live) answers a fresh id per call and keeps
    " a live copy behind each - so the compare could never succeed there
    " and would cost a copy per tick
    IF is_loaded-data IS INITIAL OR mo_app IS NOT BOUND OR gi_serializer IS BOUND.
      RETURN.
    ENDIF.

    " exactly what db_save( ) would write, under the loaded ids: the two
    " fields db_save( ) sets before it serializes, and the ids the draft
    " carried - every other byte is the app's state after main( )
    ls_draft = ms_draft.
    lv_initialized = mv_check_initialized.
    ms_draft = is_loaded-s_draft.
    mv_check_initialized = abap_true.
    app_refresh_draft_id( ).

    lv_now = all_xml_stringify( ).
    IF lv_now = is_loaded-data
        OR xml_norm_heap_ids( lv_now ) = xml_norm_heap_ids( is_loaded-data ).
      result = abap_true.
      RETURN.
    ENDIF.

    ms_draft = ls_draft.
    mv_check_initialized = lv_initialized.
    app_refresh_draft_id( ).

  ENDMETHOD.

  METHOD draft_keep.

    DATA temp42 TYPE string.
    DATA lv_id LIKE temp42.
    DATA temp43 LIKE sy-subrc.
    temp42 = id.
    lv_id = temp42.
    IF NOT ( lv_id IS INITIAL ).
      READ TABLE mt_draft_keep WITH KEY table_line = lv_id TRANSPORTING NO FIELDS.
      temp43 = sy-subrc.
    ENDIF.
    IF lv_id IS INITIAL OR temp43 = 0. "#EC CI_SORTSEQ
      RETURN.
    ENDIF.
    INSERT lv_id INTO TABLE mt_draft_keep.
    WHILE lines( mt_draft_keep ) > c_draft_keep_max.
      DELETE mt_draft_keep INDEX 1.
    ENDWHILE.

  ENDMETHOD.

  METHOD model_json_parse.

    DATA lo_model TYPE REF TO /z2ui5/cl_ui5_srv_model.
    DATA temp44 TYPE REF TO /z2ui5/cl_ui5_srv_model_in.
    lo_model = create_model( ).
    CREATE OBJECT temp44 TYPE /z2ui5/cl_ui5_srv_model_in EXPORTING MODEL = lo_model.
    temp44->main_json_to_attri( model     = io_model
                                                                   iv_prefix = iv_path ).
    result = lo_model->mt_skipped.
    " a delta that moved a row: the client's array has the old order, and
    " the pre-main( ) snapshot is taken AFTER this parse - the automatic
    " model update compares against the moved table and finds no change
    IF lo_model->mv_client_stale = abap_true.
      mv_model_client_stale = abap_true.
    ENDIF.

  ENDMETHOD.

  METHOD model_update.
    DATA lo_out TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    DATA lt_keys TYPE string_table.
    DATA ls_changes TYPE /z2ui5/cl_ui5_srv_mdl_out=>ty_s_changes.
      DATA lv_key LIKE LINE OF lt_keys.

    CLEAR ev_base.
    CLEAR ev_cells.
    ev_model = `{}`.
    CREATE OBJECT lo_out TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = create_model( ).
    IF is_request-model_path IS NOT INITIAL.
      lt_keys = is_request-o_model->members( is_request-model_path ).
    ENDIF.
    ls_changes = lo_out->main_changes( snapshot     = it_before
                                             iv_collect   = abap_true
                                             iv_cells     = is_request-cell_patch
                                             it_submitted = lt_keys ).
    IF ls_changes-changed = abap_false.
      RETURN.
    ENDIF.

    " The snapshot is taken AFTER parsing the edit. Echo submitted roots
    " on a push as well, including any conversion the server performed.
    IF is_request-model_path IS NOT INITIAL AND ls_changes-skip IS NOT INITIAL.
      LOOP AT lt_keys INTO lv_key.
        DELETE TABLE ls_changes-skip FROM lv_key.
      ENDLOOP.
    ENDIF.
    ev_model = lo_out->main_json_stringify( ls_changes-skip ).
    ev_cells = ls_changes-cells.
    IF ls_changes-skip IS NOT INITIAL AND ( ev_model <> `{}` OR ev_cells IS NOT INITIAL ).
      ev_base = is_request-model_base.
    ENDIF.

  ENDMETHOD.

  METHOD model_json_stringify.

    DATA temp45 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    CREATE OBJECT temp45 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = create_model( ).
    result = temp45->main_json_stringify( ).

  ENDMETHOD.

  METHOD model_snapshot.

    DATA temp46 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    CREATE OBJECT temp46 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = create_model( ).
    result = temp46->main_snapshot( ).

  ENDMETHOD.

  METHOD model_snapshot_changed.

    DATA temp47 TYPE REF TO /z2ui5/cl_ui5_srv_mdl_out.
    CREATE OBJECT temp47 TYPE /z2ui5/cl_ui5_srv_mdl_out EXPORTING MODEL = create_model( ).
    result = temp47->main_snapshot_changed( snapshot ).

  ENDMETHOD.

  METHOD draft_parse.

    DATA ls_db TYPE /z2ui5/if_ui5_draft_store=>ty_s_db.
    ls_db = /z2ui5/cl_ui5_srv_draft=>get_instance( )->read_draft( iv_id ).
    result = all_xml_parse( ls_db-data ).

  ENDMETHOD.

  METHOD create_model.

    CREATE OBJECT result TYPE /z2ui5/cl_ui5_srv_model EXPORTING attri = mt_attri app = mo_app.

  ENDMETHOD.

  METHOD xml_norm_heap_ids.

    " CALL TRANSFORMATION id numbers <asx:heap> entries with internal-session
    " kernel object/data box ids (`o29`, `d120`) that differ every time a
    " draft is parsed and re-serialized, even when nothing in the app state
    " changed. Renumbering each distinct heap id sequentially in order of
    " first appearance preserves reference-sharing identity while making two
    " serializations of the same state compare equal.
    TYPES:
      BEGIN OF ty_s_map,
        orig TYPE string,
        norm TYPE string,
      END OF ty_s_map.

    DATA lt_tok  TYPE ty_t_heap_tok.
    DATA lt_refs TYPE ty_t_heap_id.
    DATA lt_defs TYPE ty_t_heap_id.
    DATA lt_map  TYPE HASHED TABLE OF ty_s_map WITH UNIQUE KEY orig.
    DATA lt_out  TYPE string_table.
    DATA lv_len TYPE i.
    DATA lv_pos TYPE i VALUE 0.
    DATA lv_seq TYPE i VALUE 0.
    DATA ls_tok LIKE LINE OF lt_tok.
      DATA temp48 LIKE sy-subrc.
      DATA temp49 LIKE sy-subrc.
      DATA temp4 LIKE sy-subrc.
      DATA temp5 LIKE sy-subrc.
      DATA lr_map TYPE REF TO ty_s_map.
        DATA temp50 TYPE ty_s_map.
        DATA lv_chunk_len TYPE /z2ui5/cl_ui5_app_cont=>ty_s_heap_tok-off.

    result = iv_xml.
    lv_len = strlen( iv_xml ).
    IF lv_len = 0.
      RETURN.
    ENDIF.

    xml_heap_scan( EXPORTING iv_xml        = iv_xml
                             iv_needle     = ` href="#`
                             iv_allow_open = abap_false
                   CHANGING  ct_tok        = lt_tok
                             ct_ids        = lt_refs ).
    IF lt_refs IS INITIAL.
      RETURN.
    ENDIF.
    xml_heap_scan( EXPORTING iv_xml        = iv_xml
                             iv_needle     = ` id="`
                             iv_allow_open = abap_true
                   CHANGING  ct_tok        = lt_tok
                             ct_ids        = lt_defs ).
    IF lt_defs IS INITIAL.
      RETURN.
    ENDIF.

    SORT lt_tok BY off.

    LOOP AT lt_tok INTO ls_tok.
      temp49 = sy-subrc.
      READ TABLE lt_refs WITH KEY id = ls_tok-id TRANSPORTING NO FIELDS.
      temp48 = sy-subrc.
      sy-subrc = temp49.
      IF temp48 = 0.
        temp5 = sy-subrc.
        READ TABLE lt_defs WITH KEY id = ls_tok-id TRANSPORTING NO FIELDS.
        temp4 = sy-subrc.
        sy-subrc = temp5.
      ENDIF.
      IF NOT (     temp48 = 0
               AND temp4 = 0 ). "#EC CI_SORTSEQ
        CONTINUE.
      ENDIF.
      READ TABLE lt_map REFERENCE INTO lr_map WITH TABLE KEY orig = ls_tok-id.
      IF sy-subrc <> 0.
        lv_seq = lv_seq + 1.
        CLEAR temp50.
        temp50-orig = ls_tok-id.
        temp50-norm = |{ ls_tok-id(1) }{ lv_seq }|.
        INSERT temp50
               INTO TABLE lt_map REFERENCE INTO lr_map.
      ENDIF.
      IF ls_tok-off > lv_pos.
        lv_chunk_len = ls_tok-off - lv_pos.
        INSERT iv_xml+lv_pos(lv_chunk_len) INTO TABLE lt_out.
      ENDIF.
      INSERT lr_map->norm INTO TABLE lt_out.
      lv_pos = ls_tok-off + ls_tok-len.
    ENDLOOP.

    IF lv_pos = 0.
      RETURN.
    ENDIF.
    IF lv_pos < lv_len.
      INSERT iv_xml+lv_pos INTO TABLE lt_out.
    ENDIF.
    result = concat_lines_of( lt_out ).

  ENDMETHOD.

  METHOD xml_heap_scan.

    DATA lt_match TYPE match_result_tab.
    DATA ls_m LIKE LINE OF lt_match.
      DATA lv_start TYPE i.
      DATA lv_val TYPE string.
        DATA temp51 TYPE /z2ui5/cl_ui5_app_cont=>ty_s_heap_tok.
        DATA temp52 TYPE /z2ui5/cl_ui5_app_cont=>ty_s_heap_id.
    FIND ALL OCCURRENCES OF iv_needle IN iv_xml RESULTS lt_match.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    LOOP AT lt_match INTO ls_m.
      lv_start = ls_m-offset + ls_m-length.
      lv_val = xml_heap_id_at( iv_xml        = iv_xml
                                     iv_start      = lv_start
                                     iv_allow_open = iv_allow_open ).
      IF lv_val IS NOT INITIAL.
        CLEAR temp51.
        temp51-off = lv_start.
        temp51-len = strlen( lv_val ).
        temp51-id = lv_val.
        INSERT temp51 INTO TABLE ct_tok.
        CLEAR temp52.
        temp52-id = lv_val.
        INSERT temp52 INTO TABLE ct_ids.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.

  METHOD xml_heap_id_at.

    DATA lv_len TYPE i.
    DATA lv_min_end TYPE i.
    DATA lv_prefix TYPE string.
    DATA lv_end LIKE lv_min_end.
    DATA lv_after TYPE i.
    DATA lv_id_len TYPE i.
    lv_len = strlen( iv_xml ).
    lv_min_end = iv_start + 1.
    IF lv_min_end >= lv_len.
      RETURN.
    ENDIF.

    lv_prefix = iv_xml+iv_start(1).
    IF lv_prefix <> `o` AND lv_prefix <> `d`.
      RETURN.
    ENDIF.

    lv_end = lv_min_end.
    WHILE lv_end < lv_len AND iv_xml+lv_end(1) CA `0123456789`.
      lv_end = lv_end + 1.
    ENDWHILE.

    IF lv_end = lv_min_end OR lv_end >= lv_len.
      RETURN.
    ENDIF.
    IF iv_xml+lv_end(1) <> `"`.
      RETURN.
    ENDIF.

    lv_after = lv_end + 1.
    IF xml_heap_delim_ok( iv_xml        = iv_xml
                          iv_after      = lv_after
                          iv_allow_open = iv_allow_open ) = abap_false.
      RETURN.
    ENDIF.

    lv_id_len = lv_end - iv_start.
    result = iv_xml+iv_start(lv_id_len).

  ENDMETHOD.

  METHOD xml_heap_delim_ok.

    DATA lv_rem TYPE i.
    lv_rem = strlen( iv_xml ) - iv_after.
    IF lv_rem >= 2 AND iv_xml+iv_after(2) = `/>`.
      result = abap_true.
      RETURN.
    ENDIF.
    IF lv_rem >= 5 AND iv_xml+iv_after(5) = `/&gt;`.
      result = abap_true.
      RETURN.
    ENDIF.
    IF iv_allow_open = abap_false.
      RETURN.
    ENDIF.
    IF lv_rem >= 1 AND iv_xml+iv_after(1) = `>`.
      result = abap_true.
      RETURN.
    ENDIF.
    IF lv_rem >= 4 AND iv_xml+iv_after(4) = `&gt;`.
      result = abap_true.
    ENDIF.

  ENDMETHOD.
ENDCLASS.
