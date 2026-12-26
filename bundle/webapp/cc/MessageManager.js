sap.ui.define(
  [
    "sap/ui/core/Control",
    "sap/ui/core/message/Message",
    "z2ui5/core/Lib",
    "z2ui5/core/Env",
    "z2ui5/core/ViewSlots",
    "z2ui5/core/Context",
    "z2ui5/cc/lib",
  ],
  (Control, Message, Lib, Env, ViewSlots, Context, CcLib) => {
    "use strict";

    // A message key that is stable across a round-trip: two rows describing
    // the same problem (same text, type and target) map to the same key, so
    // reconciling never adds a duplicate or drops a still-wanted message.
    // Joined with a control char (0x01) that cannot occur in message
    // text/type/target, so distinct rows never collide into one key. Built
    // via fromCharCode so the separator stays visible in the source (a raw
    // control-char literal is invisible and easily mangled by tooling).
    //
    // Upper case only: `items` is an ABAP table, so its components arrive
    // upper-cased, and reconcile( ) builds the Message from those columns
    // alone. Reading a lower-case twin here keyed a row that the add path
    // would then have built empty - a key for a message that could not
    // exist.
    const KEY_SEP = String.fromCharCode(1);
    // every column the Message is built from is part of the identity: a row
    // whose description, additional text or code changed while message,
    // type and target stayed the same is a DIFFERENT message and is removed
    // and re-added. With the three-column key it mapped onto the existing
    // entry and the popover kept showing the old long text / group
    const keyOf = (o) =>
      [
        o.MESSAGE,
        o.TYPE,
        o.TARGET,
        o.DESCRIPTION,
        o.ADDITIONALTEXT,
        o.CODE,
      ].join(KEY_SEP);

    // Invisible companion control that bridges the UI5 message manager to a
    // bound ABAP table (`items`). The table is the app's OWN messages:
    // on every backend update the control reconciles the message manager to
    // match it - adding new rows as sap.ui.core.message.Message objects (with
    // a target + the view's model as processor, so they set the bound field's
    // valueState) and removing the app rows that are gone. Messages the
    // framework auto-collects from binding-type/constraint validation stay in
    // the message> model untouched; a MessagePopover bound to {message>/}
    // shows both. Mirrors the MultiInputExt companion-control pattern.
    const MessageManager = Control.extend("z2ui5.cc.MessageManager", {
      metadata: {
        properties: {
          items: { type: "object" },
          checkInit: { type: "boolean", defaultValue: false },
        },
        events: {
          change: { allowPreventDefault: true, parameters: {} },
        },
      },

      init() {
        // Messages this control has added, by key, so it removes exactly its
        // own rows and never touches auto-collected validation messages.
        this._added = new Map();
        this._ready = false;
        this._unhook = CcLib.hookCallback(this, "onAfterRendering", "setup");
      },
      exit() {
        this._unhook();
        // remove this control's own rows from the message model, otherwise a
        // full view rebuild leaves them behind and re-adds a duplicate set
        if (this._added.size && this._messaging) {
          this._messaging.removeMessages([...this._added.values()]);
        }
        this._added.clear();
      },
      renderer: Lib.EMPTY_RENDERER,

      setup() {
        const messaging = Env.getMessaging();
        if (!CcLib.claimOnce(this, messaging)) return;
        this._messaging = messaging;
        // the processor is the model of the slot view this control sits in,
        // resolved in its own component. In no component (Context.of
        // answers null) there is no slot view: the messages still reach the
        // message manager, but without a processor a target sets no
        // field's valueState - logged, the control carries on
        const ctx = Context.of(this);
        if (!ctx) {
          Lib.logError(
            "MessageManager.setup: no component context, messages carry no processor",
          );
        }
        const view = ctx
          ? ViewSlots.getView(
              ctx,
              ViewSlots.containingSlotKey(ctx, this) ?? "MAIN",
            )
          : undefined;
        // The model the app's fields are bound to is the framework's JSON
        // model. With an OData client as the default model it is the named
        // "http" one: a message on the client reached no field
        this._processor =
          ViewSlots.trackedModel(view) ?? view?.getModel?.() ?? null;
        this._ready = true;
        // reconcile whatever arrived before the control was ready
        this.reconcile();
      },

      // property setter override: the binding calls this when the
      // backend ships a new message table (base setProperty is used for the
      // internal store, so it never re-enters here)
      setItems(aItems) {
        this.setProperty("items", aItems, true);
        if (this._ready) this.reconcile();
        return this;
      },

      // Bring the message manager in line with the `items` table: add rows
      // that are not yet present, remove the control's own rows that are gone.
      reconcile() {
        const rows = this.getProperty("items") || [];
        const wanted = new Map();
        for (const row of rows) wanted.set(keyOf(row), row);
        // `change` reports an actual message update, so it only fires when
        // this pass added or removed something. Firing unconditionally made
        // every model update (the table is bound, so it arrives on
        // each roundtrip) look like a change - and an app that binds the
        // event to a backend roundtrip would answer with the next model
        // update, i.e. loop.
        const removed = [];
        const added = [];
        const removedKeys = [];
        const addedKeys = [];

        // remove app rows no longer wanted
        for (const [key, oMessage] of this._added) {
          if (!wanted.has(key)) {
            removed.push(oMessage);
            removedKeys.push(key);
          }
        }
        // add newly wanted rows
        for (const [key, r] of wanted) {
          if (this._added.has(key)) continue;

          const oMessage = new Message({
            message: r.MESSAGE ?? "",
            description: r.DESCRIPTION ?? "",
            // `||`, not `??`: an ABAP table sends an unfilled TYPE as "",
            // never as undefined, so `??` never reached the default and
            // Message turned the "" into MessageType.None - a row without
            // a type showed as an unmarked message instead of an error
            type: r.TYPE || "Error",
            target: r.TARGET ?? "",
            additionalText: r.ADDITIONALTEXT ?? "",
            // a free string column the app fills server-side (e.g. a display
            // group for MessageItem.groupName - sap.ui.core.message.Message has
            // no groupName slot, so grouping stays a backend decision bound to
            // {message>code} rather than a frontend expression)
            code: r.CODE ?? "",
            processor: this._processor,
          });
          added.push(oMessage);
          addedKeys.push(key);
        }
        // UI5 updates its message model on each call. Batch only this
        // control's own changes, with removals before replacements.
        // Commit each batch only after UI5 accepted it so a failed
        // update can be retried on the next reconcile.
        if (removed.length) {
          this._messaging.removeMessages(removed);
          for (const key of removedKeys) this._added.delete(key);
        }
        if (added.length) {
          this._messaging.addMessages(added);
          addedKeys.forEach((key, i) => this._added.set(key, added[i]));
        }
        if (removed.length || added.length) this.fireChange();
      },
    });
    return Env.ownClass(MessageManager);
  },
);
