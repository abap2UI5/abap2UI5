// Access layer for the five view slots of the multi-view architecture
// (main view, two nested views, popup, popover). The live view and
// controller instances are state of the owning component's context
// (core/Context.js, `ctx.state`); this module is the one place that
// knows which slot is which - lookups, in-slot control resolution (byId)
// and teardown go through here instead of touching ctx.state.oView /
// oViewPopup / ... directly. Every function that reads the state takes
// the context first; the ones a control calls on itself (byIdOfOwner,
// trackedModel) resolve it from the control.
sap.ui.define(
  [
    "sap/ui/core/Fragment",
    "z2ui5/core/Lib",
    "z2ui5/core/Env",
    "z2ui5/core/Context",
  ],
  (Fragment, Lib, Env, Context) => {
    "use strict";

    // `key`    short slot name used in frontend event args and as the
    //           request's S_SCROLL keys
    // `prop` / `controllerProp`  AppState fields holding the live instances
    // `fragmentId`  only on the fragment-based slots (popup/popover): the
    //               LOCAL id their inner controls are registered under
    //               (the live one is ownId(fragmentId) - see there), and the
    //               marker that the slot must be close()d before destroy
    const slots = [
      {
        key: "MAIN",
        // holds its own JSON model - NEST/NEST2 are inserted into
        // the MAIN control tree and inherit theirs by UI5 propagation
        ownsModel: true,
        // ...and they die with it: destroy() routes these through the same
        // teardown before MAIN goes down (see there)
        dependentSlots: ["NEST", "NEST2"],
        prop: "oView",
        controllerProp: "oController",
      },
      {
        key: "NEST",
        // NEST2 may be placed INSIDE this view (nest2_view_display with a
        // parent of the first nested view): then it dies with it - see
        // destroy( ). One placed in MAIN is left alone.
        containedSlots: ["NEST2"],
        prop: "oViewNest",
        controllerProp: "oControllerNest",
      },
      {
        key: "NEST2",
        prop: "oViewNest2",
        controllerProp: "oControllerNest2",
      },
      {
        key: "POPUP",
        // holds its own JSON model - opened standalone, outside the MAIN
        // control tree
        ownsModel: true,
        prop: "oViewPopup",
        controllerProp: "oControllerPopup",
        fragmentId: "popupId",
      },
      {
        key: "POPOVER",
        // holds its own JSON model - opened standalone, outside the MAIN
        // control tree
        ownsModel: true,
        prop: "oViewPopover",
        controllerProp: "oControllerPopover",
        fragmentId: "popoverId",
      },
    ];

    // The id the framework's own views and fragments are created under:
    // the local id prefixed with the owner component's id
    // ("mainView" -> "<component>---mainView"), the prefix UI5 itself gives
    // a manifest rootView. A bare id is page-global, so the MAIN view and
    // the popup/popover fragments collided with any host control of the same
    // name the moment the component shared a page with anything else, and
    // two component instances with each other. Falls back to the bare id
    // without a component (the Node specs, a bare bootstrap).
    function ownId(ctx, localId) {
      const owner = ctx?.component;
      return owner?.createId ? owner.createId(localId) : localId;
    }

    // The live fragment id of a fragment slot (popup/popover), undefined
    // for the view slots.
    function fragmentIdOf(ctx, slot) {
      return slot.fragmentId ? ownId(ctx, slot.fragmentId) : undefined;
    }

    // Constant-time lookups for the frequently used resolutions (byId,
    // getView run on every roundtrip and scroll/focus capture)
    // instead of a linear find() per call.
    const slotsByKey = new Map(slots.map((s) => [s.key, s]));

    function byKey(key) {
      return slotsByKey.get(key);
    }

    // Live view (or fragment) instance of a slot, undefined when not open.
    function getView(ctx, key) {
      const slot = byKey(key);
      return slot ? ctx?.state[slot.prop] : undefined;
    }

    // Fill a slot. `xml` is the view XML the slot was built from; it is
    // recorded next to the live instance because neither a Fragment nor an
    // XMLView created from a `definition` keeps its source (mProperties.
    // viewContent stays empty), and the developer tools have no other way
    // back to it. Recorded HERE and dropped in destroy(), so the record
    // follows the slot itself - not the response that happened to fill it.
    function setView(ctx, key, view, xml) {
      const slot = byKey(key);
      if (!slot) return;
      ctx.state[slot.prop] = view;
      // the fallback of Context.of for a control whose parent chain ends
      // in this view without an owner component of its own
      Context.registerView(ctx, view);
      slotXmlStore(ctx)[key] = xml;
      // ...and WHICH APP filled it, recorded the same way and for the same
      // reason: a response carries the model of exactly one app, and the
      // slots do not all belong to the same one. An app that is called only
      // to open a dialog (client->nav_app_call to a popup app - the shape
      // every z2ui5_cl_pop_* has) displays no main view, so MAIN keeps the
      // CALLER's view while POPUP holds the callee's.
      slotAppStore(ctx)[key] = ctx.state.oResponse?.APP;
      // ...and WHICH RESPONSE built it: an event a control of this view
      // fires while that response is still being processed comes from the
      // screen it is building, not from a click on the one before
      // (View1.eB). The response's token, not its record - the record holds
      // the whole model and every view XML, and a slot would keep them
      // alive for as long as its view stands (Server.readHttp, TOKEN)
      ctx.state.slotToken[key] = ctx.state.oResponse?.TOKEN;
      delete ctx.state.slotLeaving[key];
      attachSharedModels(ctx, view);
    }

    // The XML a slot currently holds, undefined once it was torn down.
    function getViewXml(ctx, key) {
      return slotXmlStore(ctx)[key];
    }

    // The record lives on the state (so an app restart resets it with
    // everything else) and has its default in AppState.createState( ) -
    // rule 8 of AGENTS.md, no lazy bootstrapping here.
    function slotXmlStore(ctx) {
      return ctx.state.slotXml;
    }

    // The app that filled a slot, undefined once it was torn down (and for
    // a slot filled before any response named an app).
    function getViewApp(ctx, key) {
      return slotAppStore(ctx)[key];
    }

    function slotAppStore(ctx) {
      return ctx.state.slotApp;
    }

    // The app an event of a slot belongs to - `app` when the dispatcher
    // knows it (a shortcut, a timer tick, a box's answer: actions/Shortcuts,
    // actions/ViewOps, actions/ControlCall), the app that filled the slot
    // otherwise - when that is NOT the app the last response came from;
    // undefined when it is, or when either is unknown. A request names no
    // app, only the draft of the response it follows (View1.eB, oBody.ID),
    // so the backend runs an event in whatever app answered last: while a
    // popup app answers (nav_app_call to an app that opens only a dialog,
    // MAIN still showing the caller) an event of the caller's page went
    // into the popup app's draft, which ignored it - the event was lost.
    // The same owner rule the model push applies (actions/Slots
    // updateModelIfRequired).
    // Only while the app answering holds a slot of its own: then it has a
    // screen to be reached from (the popup app's dialog). One that holds
    // none - another APP answered and its response displayed nothing - is
    // reachable from no control on the page, and holding back every event
    // of the slots that remain would leave the page dead, the click that
    // could still take a stale popup down included (protocol 3,
    // spec/response.md#view-slots: the frontend reads no rule out of an
    // APP that changed; conformance check slots.app-change).
    function foreignApp(ctx, key, app = getViewApp(ctx, key)) {
      const answering = ctx?.state?.oResponse?.APP;
      if (!app || !answering || app === answering) return undefined;
      const owners = Object.values(slotAppStore(ctx) || {});
      return owners.includes(answering) ? app : undefined;
    }

    // The token of the response that built the view a slot holds
    // (oResponse.TOKEN), undefined once it was torn down.
    function getViewToken(ctx, key) {
      return ctx.state.slotToken[key];
    }

    // Attach the models every slot shares: the one device model (created
    // once in Component.js, never destroyed) and the central UI5 message
    // model, plus register the view for automatic validation-message
    // collection (handleValidation). Done HERE - the single funnel every
    // successful display path goes through, and the module that also owns
    // destroy() - so attach and the unregister in destroy() stay symmetric:
    // a display path that destroys a view on an error guard never reached
    // setView, so nothing was registered and nothing leaks.
    function attachSharedModels(ctx, view) {
      if (!view) return;
      if (ctx.state.oDeviceModel) {
        view.setModel(ctx.state.oDeviceModel, "device");
      }
      const messaging = Env.getMessaging?.();
      if (messaging) {
        view.setModel(messaging.getMessageModel(), "message");
        messaging.registerObject(view, true);
      }
    }

    // Controller instance serving a slot (created once in App.controller).
    function getController(ctx, key) {
      const slot = byKey(key);
      return slot ? ctx?.state[slot.controllerProp] : undefined;
    }

    // Returns the key of the slot whose controller is `controller` -
    // i.e. which slot an event handler was invoked for. The controller
    // carries its context (App.controller), so none is passed.
    function keyOfController(controller) {
      const state = controller?.ctx?.state;
      if (!state) return undefined;
      const slot = slots.find((s) => state[s.controllerProp] === controller);
      return slot ? slot.key : undefined;
    }

    // Resolve a control id inside a slot: views resolve via view.byId, the
    // fragment slots via their fragment id. Returns undefined when the slot
    // is not open or the id is unknown there.
    function byId(ctx, key, id) {
      const slot = byKey(key);
      if (!slot) return undefined;
      const view = ctx?.state[slot.prop];
      if (!view) return undefined;
      if (slot.fragmentId) return Fragment.byId(fragmentIdOf(ctx, slot), id);
      return view.byId(id);
    }

    // Resolve a control id the backend named (popover openBy, message box
    // dependentOn) to its control: search every open slot first - the ids
    // apps use are the local ids they wrote in the XML, which resolve inside
    // their view/fragment - then fall back to the global UI5 registry for a
    // fully-qualified id. Returns null when nothing matches.
    function resolveById(ctx, id) {
      if (!id) return null;
      for (const slot of slots) {
        const found = byId(ctx, slot.key, id);
        if (found) return found;
      }
      return Env.getElementById(id);
    }

    // The framework-owned JSON model as seen from a view or control: the
    // DEFAULT model normally, the NAMED "http" model when the app switched
    // the default slot to OData (SWITCH_DEFAULT_MODEL_PATH). Undefined when
    // neither carries the _z2ui5Tracked marker. THE one resolver - five
    // call sites used to answer "which model is the framework's" five
    // different ways, and four of them silently picked the OData model in
    // switch mode (SET_SIZE_LIMIT, scroll dirty-marking, the devtools
    // bindings tab).
    function trackedModel(owner) {
      const isOurs = (m) => (m?._z2ui5Tracked ? m : undefined);
      if (!owner?.getModel) return undefined;
      return isOurs(owner.getModel()) ?? isOurs(owner.getModel("http"));
    }

    // The model a HANDLER-queued action of the last response reads its
    // `${/X}` arguments from: the framework model of the slot the
    // responding app filled. The custom actions always run on the MAIN
    // controller (Server.responseSuccess), but a response carries the
    // model of ONE app, and MAIN need not be its: an app called only to
    // open a dialog (nav_app_call to a popup app) has its model in POPUP
    // while MAIN still shows the caller - resolved against MAIN, its
    // `${/FIELD}` found nothing (or the caller's value of the same name).
    // MAIN first, so a same-app popup over the app's own page keeps
    // reading the shared root model; a slot without a recorded owner
    // never matches. Falls back to the calling controller's view when no
    // slot is the responding app's (a slot filled before any response
    // named an app, a stub controller).
    function responseModel(ctx, oController) {
      const app = ctx?.state?.oResponse?.APP;
      let oView;
      if (app) {
        for (const slot of slots) {
          if (getViewApp(ctx, slot.key) !== app) continue;
          const candidate = getView(ctx, slot.key);
          if (candidate) {
            oView = candidate;
            break;
          }
        }
      }
      if (!oView) oView = oController?.getView?.();
      if (!oView) return undefined;
      return trackedModel(oView) ?? oView.getModel?.();
    }

    // Returns the key of the slot of `ctx` a UI5 element belongs to, by
    // walking up the control tree until a live slot view is hit (innermost
    // slot wins, e.g. nested views). Undefined when the element is in none
    // of this context's slots.
    function containingSlotKey(ctx, element) {
      const state = ctx?.state;
      if (!state) return undefined;
      let current = element;
      while (current) {
        for (const slot of slots) {
          if (state[slot.prop] === current) return slot.key;
        }
        current = current.getParent?.();
      }
      return undefined;
    }

    // Resolve a control id in the SAME slot as `owner` - an invisible
    // companion control (Tree, MultiInputExt, ...) authored
    // in that slot's view next to the control it drives. Preferred over
    // resolveById for companions: it resolves the target in the companion's
    // own slot, so a same local id in another open slot (e.g. a dialog) is
    // never picked by accident, and it works when the companion sits in a
    // popup/popover/nested view - not only in MAIN. Falls back to MAIN when
    // the owner is not attached to a slot yet; undefined for a control
    // that belongs to no context at all.
    function byIdOfOwner(owner, id) {
      const ctx = Context.of(owner);
      if (!ctx) return undefined;
      return byId(ctx, containingSlotKey(ctx, owner) ?? "MAIN", id);
    }

    // Shared teardown: close (popup/popover only), destroy and clear the
    // slot. Safe to call for slots that are not open.
    function destroy(ctx, key) {
      const slot = byKey(key);
      if (!slot || !ctx?.state) return;
      // The nested views live INSIDE the MAIN control tree, so MAIN's
      // view.destroy() below would cascade to their controls anyway - but
      // the slot references and the messaging registration would stay
      // behind, leaving getView("NEST") truthy long after an app switch
      // (stale shortcut slot scopes, developer tools showing the previous
      // app's nest XML). Route the dependent slots through this same
      // teardown first, BEFORE the open-check: it keeps unregisterObject
      // symmetric to attachSharedModels and clears a stale nest reference
      // even when MAIN itself is already gone.
      for (const dep of slot.dependentSlots ?? []) destroy(ctx, dep);
      // Drop the recorded XML BEFORE the empty-slot exit below: a slot whose
      // live instance is already gone (an app restart reset AppState, a
      // fragment load that failed after recording) must not keep a stale
      // source behind - the developer tools read "is this slot filled" off
      // this record.
      delete slotXmlStore(ctx)[key];
      delete slotAppStore(ctx)[key];
      delete ctx.state.slotToken[key];
      delete ctx.state.slotLeaving[key];
      const view = ctx.state[slot.prop];
      if (!view) return;
      // a slot that sits inside this view goes down with it - asked of the
      // control tree, not declared like dependentSlots, because it may as
      // well sit elsewhere. Left in its slot, the destroyed NEST2 still
      // counted as open: its scoped shortcuts fired, the devtools listed it
      for (const inner of slot.containedSlots ?? []) {
        if (isInside(ctx.state[byKey(inner).prop], view)) destroy(ctx, inner);
      }
      if (slot.fragmentId) {
        try {
          if (view.close) view.close();
        } catch (e) {
          Lib.logError(`ViewSlots.destroy: view.close() failed for ${key}`, e);
        }
      }
      try {
        // Drop the validation registration attachSharedModels added, so
        // the messaging facade holds no stale entry for the destroyed view.
        Env.getMessaging?.()?.unregisterObject(view);
      } catch (e) {
        Lib.logError(
          `ViewSlots.destroy: unregisterObject failed for ${key}`,
          e,
        );
      }
      try {
        view.destroy();
      } catch (e) {
        Lib.logError(`ViewSlots.destroy: view.destroy() failed for ${key}`, e);
      }
      ctx.state[slot.prop] = null;
    }

    // whether `control` sits somewhere below `container` in the UI5 tree
    function isInside(control, container) {
      let node = control?.getParent?.();
      for (let depth = 0; node && depth < 200; depth++) {
        if (node === container) return true;
        node = node.getParent?.();
      }
      return false;
    }

    // Empty a slot WITHOUT destroying what it holds, and hand the instance
    // back: the page transition of the MAIN view keeps the old page on
    // screen while the new one arrives, and destroys it itself once the
    // NavContainer is done (actions/Slots). Everything destroy( ) does to
    // the SLOT happens here too - the records dropped, the validation
    // registration undone, the dependent slots (NEST/NEST2, which live
    // inside MAIN's tree) emptied the same way - so the slot reads empty and
    // the next display fills it as if destroy( ) had run. Only the instance
    // itself stays alive, and its nested views with it: they leave the
    // screen as part of the old page. Undefined when the slot is not open.
    function detach(ctx, key) {
      const slot = byKey(key);
      if (!slot || !ctx?.state) return undefined;
      for (const dep of slot.dependentSlots ?? []) detach(ctx, dep);
      delete slotXmlStore(ctx)[key];
      delete slotAppStore(ctx)[key];
      delete ctx.state.slotToken[key];
      const view = ctx.state[slot.prop];
      if (!view) return undefined;
      // the view leaves the slot but stays on screen until its successor is
      // swapped in (Slots.displayMain/displayPaged): a click on it meanwhile
      // is a click on an earlier response's screen (View1._firedWhileBuilding)
      ctx.state.slotLeaving[key] = view;
      try {
        Env.getMessaging?.()?.unregisterObject(view);
      } catch (e) {
        Lib.logError(`ViewSlots.detach: unregisterObject failed for ${key}`, e);
      }
      ctx.state[slot.prop] = null;
      return view;
    }

    return {
      slots,
      getView,
      getViewXml,
      getViewApp,
      foreignApp,
      getViewToken,
      setView,
      getController,
      keyOfController,
      byId,
      byIdOfOwner,
      ownId,
      fragmentIdOf,
      resolveById,
      containingSlotKey,
      trackedModel,
      responseModel,
      destroy,
      detach,
    };
  },
);
