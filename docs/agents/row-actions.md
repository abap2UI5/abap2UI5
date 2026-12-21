# Build a table with row actions

[Run the complete example](../../node/srv/zcl_tst_row_actions.clas.abap)
or inspect the [browser test](../../node/tests/e2e/row-actions.spec.js).
Both documents have the same title. Open the second one, cancel a delete on
the first one and confirm on the second. Only document 17 should remain.

**Splitting a chain.** Each ABAP source line must fit in 255 characters.
Continue the chain on the next line or keep the child returned by `ele( )`.
Calling `root->ele( … )` again creates a sibling. A second root is invalid.

```abap
" Wrong after root->ele( n = `View` ns = `mvc` ) if its result was discarded
" root->ele( `Page` ).
DATA(root) = z2ui5_cl_ui5_view_builder=>factory( ).
DATA(view) = root->ele( n = `View` ns = `mvc` ).
view->a( n = `xmlns` v = `sap.m` ).
view->a( n = `xmlns:mvc` v = `sap.ui.core.mvc` ).
DATA(page) = view->ele( `Page` ).
page->tag( `Text` )->a( n = `text` v = `Hello` ).
client->view_display( root->stringify( ) ).
```

- **Repeated titles and sorted lists.** Use a stable key even when two rows
  have the same title. Write `` client->_event( val = `OPEN` arg = `${ID}` ) ``.
  Name every parameter when passing more than one. In the handler check
  the lookup result before displaying or changing the record.
  See `node tools/agent-data.mjs source row-actions` in a checkout.
- **Confirmation across two roundtrips.** Store the validated row ID on
  the app instance. Pass a backend event name directly to `onclose`.
  The first argument of that event is the action. The default for confirm
  is OK/CANCEL, so specify both buttons for Yes/No.

```abap
WHEN `ASK`.
  pending_id = client->get_event_arg( ).
  IF NOT line_exists( rows[ id = pending_id ] ).
    CLEAR pending_id.
    RETURN.
  ENDIF.
  client->message_box_display( text    = `Delete this row?`
                               type    = `confirm`
                               actions = VALUE #( ( `Yes` ) ( `No` ) )
                               onclose = `ANSWER` ).
WHEN `ANSWER`.
  IF to_upper( client->get_event_arg( ) ) = `YES` AND pending_id IS NOT INITIAL.
    DELETE rows WHERE id = pending_id.
  ENDIF.
  CLEAR pending_id.
```
