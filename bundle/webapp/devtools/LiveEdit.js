// Live view-XML editing of the developer tools.
//
// Takes the XML currently shown in a developer-tools view tab, re-renders
// the slot with it and keeps the slot's model - so a layout change can be
// tried out in the running app WITHOUT an ABAP roundtrip and without
// activating anything. The next real roundtrip overwrites it again, which
// is the intended lifetime: this is an experiment surface, not a way to
// patch an app.
//
// Outside the framework like the rest of devtools/: it drives the
// same public slot-display entry point (core/actions/Slots.action) a
// response's VIEWS section is applied through, and adds nothing to it.
// The slot it re-renders belongs to one component context
// (core/Context.js), so every function that touches a slot takes the
// context first.
sap.ui.define(
  [
    "z2ui5/core/actions/Slots",
    "z2ui5/core/Lib",
    "z2ui5/core/ViewSlots",
    "z2ui5/devtools/Tabs",
  ],
  (Slots, Lib, ViewSlots, Tabs) => {
    "use strict";

    // Which view slot a developer-tools tab edits, read from the tab
    // registry - which already carries the slot and the aspect of every
    // tab, and promises that adding one is a single entry there
    // (devtools/Tabs.js). The private copy of that mapping this module
    // used to keep is exactly the drift the registry exists to prevent: a
    // new slot tab would have been offered everywhere except here.
    //
    // Only the XML aspect can be applied: the model and bindings
    // sub-views name a slot too, but show nothing that could be rendered
    // back into it.
    function slotOfTab(tabKey) {
      const tab = Tabs.get(tabKey);
      return tab?.aspect === "XML" ? tab.slot : undefined;
    }

    // True when the given tab can be applied right now: it maps to a slot
    // and that slot actually holds something to replace.
    function canApply(ctx, tabKey) {
      const slotKey = slotOfTab(tabKey);
      if (!slotKey) return false;
      return Boolean(ViewSlots.getView(ctx, slotKey));
    }

    // The framework's own model of a slot - in switch mode MAIN's default
    // model is the app's OData client (ViewSlots.trackedModel).
    function slotModel(view) {
      return ViewSlots.trackedModel(view) ?? view?.getModel?.();
    }

    // Re-render `tabKey`'s slot with `xml`. Returns a short result message
    // for the dialog to show. Never throws: a typo in the edited XML is the
    // expected case, and it must leave the app alive.
    //
    // The model is carried over explicitly: a display builds a FRESH
    // JSONModel from the last response's model data, and that is not what
    // the user currently sees - a response that changed nothing bound
    // carries no model at all (the view came back empty), one of a popup
    // app carries the popup's. The edits not sent yet go along, or the
    // next event would not ship what still stands in the fields.
    async function apply(ctx, tabKey, xml) {
      const slotKey = slotOfTab(tabKey);
      if (!slotKey) return "This tab shows no view slot - nothing to apply.";
      if (!xml || !xml.trim()) return "The editor is empty - nothing to apply.";

      const oldView = ViewSlots.getView(ctx, slotKey);
      if (!oldView) return `Slot ${slotKey} is not filled - nothing to apply.`;
      const oldModel = slotModel(oldView);
      const modelData = oldModel?.getData?.();
      const unsent = Array.from(oldModel?._z2ui5ChangedPaths || []);

      try {
        // seq undefined: this display belongs to no roundtrip, so the
        // superseded-request guard must not discard it (Slots.isSuperseded
        // treats undefined as "not superseded"). MAIN reuses the options of
        // its last real display (switch-mode OData default model included) -
        // an empty {} stripped them and broke the preview of exactly those
        // apps.
        const options =
          slotKey === "MAIN"
            ? ctx.state.lastMainDisplayOptions
            : ctx.state.lastSlotDisplayOptions?.[slotKey];
        await Slots.action(
          ctx,
          "display",
          slotKey,
          xml,
          options || {},
          undefined,
        );
        if (!ViewSlots.getView(ctx, slotKey)) {
          return (
            `Slot ${slotKey} could not be displayed again and is empty now - ` +
            `see the Log tab. The next roundtrip that displays it brings it back.`
          );
        }
      } catch (e) {
        Lib.logError("DevTools LiveEdit: applying the edited XML failed", e);
        return `Could not build the view: ${e?.message || e}`;
      }

      // Restore what the user was looking at. The nested slots inherit
      // MAIN's model by propagation - the same model before and after, with
      // nothing to restore.
      try {
        const newModel = slotModel(ViewSlots.getView(ctx, slotKey));
        if (modelData && newModel?.setData && newModel !== oldModel) {
          newModel.setData(modelData);
          for (const path of unsent) newModel._z2ui5ChangedPaths?.add(path);
          // the draft this data belongs to - what a MODEL_PATCH is built on
          newModel._z2ui5ModelBase = oldModel._z2ui5ModelBase;
        }
      } catch (e) {
        Lib.logError("DevTools LiveEdit: restoring the model failed", e);
      }

      return (
        `Applied to slot ${slotKey}. This is a LOCAL preview - the backend ` +
        `knows nothing about it, and the next roundtrip replaces it.`
      );
    }

    // True while a roundtrip is running - applying then would race the
    // response's own display of the same slot.
    function isBusy(ctx) {
      return Boolean(ctx?.state?.isBusy);
    }

    // No originalXml( ) here any more: the dialog's Reset reads the slot
    // through the tab registry like every other view (DeveloperTools
    // backendXml -> Tabs.render), so a second reader of the same XML -
    // with its own copy of the private viewContent access - had no caller
    // left.
    return { apply, canApply, slotOfTab, isBusy };
  },
);
