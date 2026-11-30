sap.ui.define(
  [
    "sap/ui/core/mvc/XMLView",
    "sap/ui/core/Fragment",
    "z2ui5/core/Lib",
    "z2ui5/core/Env",
    "z2ui5/core/ViewSlots",
    "z2ui5/core/Context",
    "z2ui5/core/WindowModel",
    "z2ui5/core/CustomControls",
  ],
  (
    XMLView,
    Fragment,
    Lib,
    Env,
    ViewSlots,
    Context,
    WindowModel,
    CustomControls,
  ) => {
    "use strict";

    // ------------------------------------------------------------------
    // The view-slot actions: everything a backend response does to
    // the five view slots - destroy one, display one (each slot with its
    // own loader), push the model into the open ones - plus the
    // framework-owned JSON model with its change tracking, which the
    // displays create and the eB roundtrip reads back
    // (View1._pickModelForRoundtrip via resolveTrackedModel). Every
    // function takes the component's context first (core/Context.js): the
    // slots, the response and the build chain are per component, and the
    // views and fragments are created under the component as owner
    // (Context.runAsOwner) so every control inside them resolves it.
    // ------------------------------------------------------------------

    function applyStoredSizeLimit(ctx, viewKey, oModel) {
      if (!oModel) return;
      // For the root slots (MAIN/NEST/NEST2) this is the max limit across them,
      // since they share this one model; popup/popover get their own limit.
      const limit = Lib.effectiveSizeLimit(ctx.state.viewSizeLimits, viewKey);
      if (limit !== undefined) oModel.setSizeLimit(limit);
    }

    // ------------------------------------------------------------------
    // Model change tracking - remembers which model paths the user edited
    // so the next roundtrip only ships the delta.
    // ------------------------------------------------------------------
    function trackChanges(oModel) {
      // Mark the model as framework-owned: updateModelIfRequired may only
      // reuse models that carry this change tracker.
      oModel._z2ui5Tracked = true;
      // Edited paths are tracked PER MODEL, not in one shared set: the main
      // view and a popup/popover each have their own JSON model, and a
      // roundtrip ships only the picked model's own edits. A single shared
      // set would build the delta of one model against another's data (a
      // path missing there serializes as `undefined` and clears the field
      // on the backend) and would drop the other model's still-unsent edits.
      oModel._z2ui5ChangedPaths = new Set();
      oModel.attachPropertyChange((e) => {
        const params = e.getParameters();
        const raw = params.path;
        const ctx = params.context;
        if (!raw) return;
        // Resolve relative paths against the binding context.
        const changedPath =
          ctx && !raw.startsWith("/") ? `${ctx.getPath()}/${raw}` : raw;
        if (changedPath.startsWith("/")) {
          oModel._z2ui5ChangedPaths.add(changedPath);
        }
      });
      return oModel;
    }

    // The framework-owned JSON model on a slot's view - the shared
    // resolver lives on ViewSlots so cc/ and devtools/ modules reach it
    // without importing this action module.
    function resolveTrackedModel(oView) {
      return ViewSlots.trackedModel(oView);
    }

    // A standalone slot (POPUP, POPOVER) binds its OWN copy of the response
    // data. JSONModel copies in neither its constructor nor setData( )
    // (checked in 1.71.80), so MAIN and a dialog used to share one oData:
    // trackChanges keeps the edited paths per model precisely so one slot's
    // edits are not built against another's data - but the restore of
    // MAIN's unsent edits (updateModelIfRequired) wrote them into the
    // shared object and the dialog rendered them, and a setProperty in the
    // dialog changed MAIN's data behind its bindings. The copy is
    // structuredClone where the browser has it, else a JSON round trip -
    // exact either way, the data came out of response.json( ). Cost: one
    // copy of the model per push into a FILLED standalone slot - paid while
    // a POPUP / POPOVER fragment sits in its slot, which includes one the
    // user closed in the browser (a click outside the popover, Escape on
    // the dialog) until the backend closes or replaces it; MAIN and the
    // nested views keep sharing one root model by design (UI5 propagation,
    // see _pickModelForRoundtrip).
    function dataForSlot(slotKey, data) {
      if (!data || Lib.isRootModelSlot(slotKey)) return data;
      if (typeof structuredClone === "function") return structuredClone(data);
      return JSON.parse(JSON.stringify(data));
    }

    // A window request of a windowed table that comes while a roundtrip
    // runs - the list asking for its second window while the response that
    // built it is still being processed, the user scrolling during a
    // roundtrip. Kept by TABLE, by its model path (the request's first
    // argument), the last one winning - except that a request for more rows
    // does not replace a kept sort or filter of the same table
    // (WindowModel.keepRestart) - and with the MODEL that asked: what says
    // at dispatch time whether the table is still there is its model being
    // the slot's, not a view kept at the time, since a list asks for rows
    // while its view is still being built and has reached no slot yet.
    //
    // Until 2026-11 these went through View1.eB's busy guard into ONE place
    // for all tables, with the view of the slot at that moment: the lists
    // of one page overwrote each other, and a request of a view that was
    // still being built was dropped when it was due, because the slot held
    // another view by then. On a page's first roundtrip nobody saw either -
    // it was not busy, so the first request simply went out.
    function keepWindowRequest(ctx, oModel, slotKey, args, noBusy) {
      const path = String(args[0]);
      const windows = ctx.state.oQueuedWindow || {};
      const kept = windows[path];
      windows[path] = {
        model: oModel,
        slotKey,
        args:
          kept?.model === oModel
            ? WindowModel.keepRestart(args, kept.args)
            : args,
        noBusy: !!noBusy,
      };
      ctx.state.oQueuedWindow = windows;
    }

    // The model a slot's own events ship - the tracked root model for MAIN
    // and the nested views, the default model of a popup or popover.
    function slotModel(ctx, slotKey) {
      const oView = ViewSlots.getView(ctx, slotKey);
      if (!oView) return undefined;
      return Lib.isRootModelSlot(slotKey)
        ? resolveTrackedModel(oView)
        : oView.getModel();
    }

    // Send the kept window requests, as long as the app is idle: the first
    // one is the roundtrip, the others stay for the end of it. A request
    // whose table is gone - the popup closed, the view replaced by one with
    // a model of its own - is dropped.
    function dispatchQueuedWindows(ctx) {
      const windows = ctx.state.oQueuedWindow;
      if (!windows) return;
      for (const path of Object.keys(windows)) {
        if (ctx.state.isBusy) break;
        const queued = windows[path];
        delete windows[path];
        const oController = ViewSlots.getController(ctx, queued.slotKey);
        if (!Lib.isControllerAlive(oController)) continue;
        if (slotModel(ctx, queued.slotKey) !== queued.model) continue;
        oController.eB(
          [WindowModel.EVENT, { noBusy: queued.noBusy }],
          ...queued.args,
        );
      }
      if (!Object.keys(windows).length) ctx.state.oQueuedWindow = null;
    }

    // The tracked framework model for a response's data - the ONE place
    // that makes one (displayView's MAIN model included), so the copy
    // policy above applies to every slot or to none.
    function createViewModel(
      ctx,
      slotKey = "MAIN",
      data = ctx.state.oResponse?.OVIEWMODEL,
    ) {
      // a WindowModel: a JSONModel whose list bindings of a windowed table
      // (window_bind_tab( )) ask the app for their rows, sorted and
      // filtered - and plain JSONModel bindings for everything else
      const oModel = trackChanges(new WindowModel(dataForSlot(slotKey, data)));
      // the way a windowed list reaches the backend: the eB of the slot the
      // model belongs to, so the request carries this model's delta like
      // any roundtrip of the slot. A request that comes while another
      // roundtrip runs is kept and sent after it, not dropped
      // (keepWindowRequest)
      oModel._z2ui5WindowSend = (args, noBusy) => {
        const oController = ViewSlots.getController(ctx, slotKey);
        if (typeof oController?.eB !== "function") {
          Lib.logError(`WINDOW: slot ${slotKey} has no controller`);
          return;
        }
        if (ctx.state.isBusy) {
          keepWindowRequest(ctx, oModel, slotKey, args, noBusy);
          return;
        }
        oController.eB([WindowModel.EVENT, { noBusy: !!noBusy }], ...args);
      };
      // A model built from THIS response remembers the response - as its
      // token, never the record: the record holds the data this model is
      // built from, and a model that kept it would keep that data alive
      // long after the next push replaced it (Server.readHttp, TOKEN) - so
      // the model push the same response carries (updateModelIfRequired)
      // knows the slot is already filled. The backend ships MODEL with every
      // display, and the push used to land in the model just built from it:
      // a full binding sweep on MAIN, and for a popup or popover a second
      // deep copy of the whole model on every open.
      if (data && data === ctx.state.oResponse?.OVIEWMODEL) {
        oModel._z2ui5BuiltFrom = ctx.state.oResponse.TOKEN;
      }
      return oModel;
    }

    // True when this response was superseded by a newer request while an
    // async view build was awaiting (undefined seq = no check, for callers
    // outside the system-action phase).
    function isSuperseded(ctx, seq) {
      return seq !== undefined && seq !== ctx.server.requestSeq;
    }

    // ------------------------------------------------------------------
    // Display: popups, popovers, nested views, main view
    // ------------------------------------------------------------------

    // What a view's XML names and the page may not have yet, loaded before
    // the build - in parallel, both are requests: the libraries, as their
    // preload bundles (Env.loadViewLibraries), and the frontend's own custom
    // controls, which are a bundle of their own (core/CustomControls.js). All
    // three builds of this module wait here, and they are the only places
    // that turn XML into controls. The libraries never fail the build; the
    // controls do when their bundle cannot be loaded, and the rejection is
    // the build's - it surfaces in the error overlay like any view that
    // cannot be built, instead of a loader error about a file that was
    // never there.
    function loadViewResources(ctx, xml) {
      return Promise.all([
        Env.loadViewLibraries(xml),
        CustomControls.ensure(ctx, xml),
      ]);
    }

    // Shared load path of the two fragment slots (popup, popover): create
    // the slot's own JSON model, load the fragment and attach the model.
    // Returns null when the app was torn down while the fragment loaded or a
    // newer request superseded this response - we must not open a dialog the
    // backend no longer knows about.
    async function loadSlotFragment(ctx, slotKey, fragmentId, xml, seq) {
      const oModel = createViewModel(ctx, slotKey);
      applyStoredSizeLimit(ctx, slotKey, oModel);
      let oFragment;
      try {
        // the libraries the fragment names, as their preload bundles - one
        // request per library instead of one per control (Env, there) - and
        // the custom controls it names
        await loadViewResources(ctx, xml);
        // UI5 1.71 to 1.82 process a fragment synchronously - the controls
        // it needs must be loaded before, or they are eval'd (Lib, there).
        // After the line above on purpose: a custom control is required
        // here by its module id, which only its bundle registers
        await Env.preloadFragmentModules(xml);
        // under the component as owner, so every control of the fragment
        // resolves its context (Context.of) - UI5 carries the owner into
        // the async processing itself
        oFragment = await Context.runAsOwner(ctx, () =>
          Fragment.load({
            definition: xml,
            controller: ViewSlots.getController(ctx, slotKey),
            id: ViewSlots.ownId(ctx, fragmentId),
          }),
        );
      } catch (e) {
        // the model never reached a fragment - nothing else would free it
        oModel.destroy();
        throw e;
      }
      // The model was created up front and is no aggregation of the
      // fragment: a discarded build destroys both, as displayView's
      // discardBuild does - the fragment alone left the model (its data
      // copy and its change tracker) behind.
      if (!Lib.isAlive(ctx.state.oApp) || isSuperseded(ctx, seq)) {
        oFragment.destroy();
        oModel.destroy();
        return null;
      }
      oFragment.setModel(oModel);
      return oFragment;
    }

    async function displayFragment(ctx, xml, seq) {
      const oFragment = await loadSlotFragment(
        ctx,
        "POPUP",
        "popupId",
        xml,
        seq,
      );
      if (!oFragment) return;
      // The shared device + message models are attached inside
      // ViewSlots.setView (the single funnel), so error paths that
      // destroy a view without reaching setView never register it.
      ViewSlots.setView(ctx, "POPUP", oFragment, xml);
      oFragment.open();
    }

    async function displayPopover(ctx, xml, openById, seq) {
      // No catch-all here on purpose: a malformed-XML load or render
      // failure must propagate to _processAfterRendering and surface the
      // fatal "App Terminated" overlay, exactly like displayFragment and
      // displayNestedView. The explicit returns below stay graceful - they
      // handle expected, non-error conditions (app torn down mid-load, or
      // the openBy anchor not being present), matching the parent-not-found
      // guard in displayNestedView.
      const oFragment = await loadSlotFragment(
        ctx,
        "POPOVER",
        "popoverId",
        xml,
        seq,
      );
      if (!oFragment) return;

      // Find the control to attach the popover to: any open slot first,
      // then the global UI5 control registry as a last resort.
      const oControl = ViewSlots.resolveById(ctx, openById);

      if (!oControl) {
        Lib.logError(`displayPopover: openBy control '${openById}' not found`);
        oFragment.destroy();
        return;
      }
      ViewSlots.setView(ctx, "POPOVER", oFragment, xml);
      // The anchor may not be in the DOM yet: a response can build the MAIN
      // view and open a popover on one of its controls in the SAME
      // roundtrip - the build is awaited, but its rendering happens later.
      // whenRendered opens immediately for an already-rendered anchor and
      // defers to the anchor's onAfterRendering otherwise.
      Lib.whenRendered(oControl, oFragment, () => oFragment.openBy(oControl));
    }

    // The `preprocessors` setting of a view build - only for a view that
    // uses XML templating. The setting switches the on-demand XMLPreprocessor
    // on, and that is a full walk over every element and every bound
    // attribute of the view, run on top of the parse UI5 does anyway: paid
    // on every MAIN and nested build for a feature nearly no app uses
    // (Lib.usesXmlTemplating). Undefined leaves the build as it was.
    function templatePreprocessors(xml, oTemplateModel) {
      if (!Lib.usesXmlTemplating(xml)) return undefined;
      return { xml: { models: { template: oTemplateModel } } };
    }

    async function displayNestedView(ctx, xml, slotKey, mOptions, seq) {
      // Nested views do NOT create their own model. They are inserted into
      // the MAIN control tree below and inherit its default JSON model via
      // UI5 model propagation, so every view binds against the same data with
      // one change tracker and one refresh per roundtrip - no duplicate
      // models pointing at the same data. The model passed to the XML
      // preprocessor here only feeds {template>...} bindings at build time;
      // it is the MAIN view's JSON model (the named "http" model when
      // SWITCH_DEFAULT_MODEL_PATH moved OData into the default slot, otherwise
      // the default model), mirroring displayView's template model.
      const oMainView = ViewSlots.getView(ctx, "MAIN");
      const oTemplateModel =
        oMainView?.getModel("http") ?? oMainView?.getModel();
      // the libraries the view names, as their preload bundles (Env), and
      // the custom controls it names
      await loadViewResources(ctx, xml);
      const oView = await Context.runAsOwner(ctx, () =>
        XMLView.create({
          definition: xml,
          controller: ViewSlots.getController(ctx, slotKey),
          preprocessors: templatePreprocessors(xml, oTemplateModel),
        }),
      );

      if (!Lib.isAlive(ctx.state.oApp) || isSuperseded(ctx, seq)) {
        oView.destroy();
        return;
      }

      // The options travel with the action that carries the XML, so they
      // always belong to the same response - there is no live global to
      // re-read and no way to mix this response's view with a newer
      // response's parent id and insert/destroy methods.
      const {
        id: ID,
        methodDestroy: METHOD_DESTROY,
        methodInsert: METHOD_INSERT,
      } = mOptions;

      // NEST2 may sit inside the first nested view (z2ui5_if_client
      // nest2_view_display: "a control of the main view or of the first
      // nested view"). That view has no id of its own, so MAIN's byId never
      // finds its controls - every such display was discarded
      const oParent =
        ViewSlots.byId(ctx, "MAIN", ID) ??
        (slotKey === "NEST2" ? ViewSlots.byId(ctx, "NEST", ID) : undefined);
      if (!oParent) {
        Lib.logError(
          `displayNestedView: parent control '${ID}' not found, nested view discarded`,
        );
        oView.destroy();
        return;
      }

      // METHOD_DESTROY is optional: only call it when the app asked for a
      // parent teardown method. An empty value used to reach oParent[""]()
      // and throw on every render (e.g. app 065 passes only method_insert).
      if (METHOD_DESTROY) {
        try {
          oParent[METHOD_DESTROY]();
        } catch (e) {
          Lib.logError(
            `displayNestedView: parent destroy method '${METHOD_DESTROY}' failed`,
            e,
          );
        }
      }
      try {
        oParent[METHOD_INSERT](oView);
      } catch (e) {
        Lib.logError("displayNestedView: parent insert method failed", e);
        oView.destroy();
        return;
      }
      ViewSlots.setView(ctx, slotKey, oView, xml);
    }

    // The local id of the MAIN view. A page transition builds the arriving
    // page under the OTHER one while the leaving page still holds this one
    // (displayPaged) - so a MAIN view is "mainView" or "mainView2", and code
    // that needs its id asks the view (ViewSlots.getView), never spells it.
    const MAIN_VIEW_ID = "mainView";
    const MAIN_VIEW_ID_ALT = "mainView2";

    // The local id the next MAIN view is built under: the one the page
    // leaving the slot (`oOld`, undefined when the slot was empty) does not
    // hold, so the build never claims an id that is still registered.
    function freeMainViewId(ctx, oOld) {
      return oOld && oOld.getId() === ViewSlots.ownId(ctx, MAIN_VIEW_ID)
        ? MAIN_VIEW_ID_ALT
        : MAIN_VIEW_ID;
    }

    // Replace the main app view with the XML coming from the backend.
    // Deliberately WITHOUT a request stamp: displayMain has already checked
    // it before it enters the build chain, and the build that starts is
    // installed even when a newer request supersedes it meanwhile - see the
    // reasoning at the await below. The parameter used to sit here unread,
    // which reads like a guard that is honoured somewhere in this function.
    // `place` puts the built view on screen - the plain swap by default, the
    // page transition's navigation for displayPaged - and `localId` is the
    // id it is built under. Answers what `place` answered, undefined when
    // the build was discarded.
    async function displayView(
      ctx,
      xml,
      viewModel,
      mOptions = {},
      place = swapAlone,
      localId = MAIN_VIEW_ID,
    ) {
      const oViewModel = createViewModel(ctx, "MAIN", viewModel);
      // The MAIN controller this build is for, taken before the first
      // await: an in-place restart (Component._restartApp, the error
      // overlay's Restart) keeps the context and the app control alive but
      // starts over with new controllers - a build of the app that ended
      // must not land over the restarted one (see the guard below).
      const oMainController = ViewSlots.getController(ctx, "MAIN");

      const switchPath = mOptions.switchDefaultModelPath;

      // When the app wants OData as the default model, build it here and
      // keep the JSON model as the named "http" model.
      let oModel;
      if (switchPath) {
        // loaded on first use - see Lib.requireODataModel
        const ODataModel = await Lib.requireODataModel();
        oModel = new ODataModel({
          serviceUrl: switchPath,
          annotationURI: mOptions.switchDefaultModelAnnoUri || "",
        });
        // records the OData client as FRAMEWORK-created, so the next MAIN
        // rebuild destroys it (displayMain). SET_ODATA_MODEL records its
        // clients in the same inventory and for the same reason: both are
        // built by the framework from a service URL the app named, and
        // neither dies with the view - what an app puts on a view itself
        // is not in the inventory and is never touched
        ctx.state.odataClients.add(oModel);
      } else {
        oModel = oViewModel;
      }
      // the stored limit reaches BOTH models in switch mode: the tracked
      // JSON model is what the app's SET_SIZE_LIMIT was about (its bound
      // tables live there under http>), and the OData default model kept
      // getting it as before
      applyStoredSizeLimit(ctx, "MAIN", oViewModel);
      if (switchPath) applyStoredSizeLimit(ctx, "MAIN", oModel);

      // The libraries the view names, loaded as their preload bundles
      // before the build: XMLView.create would otherwise fetch every
      // control of a library not loaded yet as a module of its own (Env
      // loadViewLibraries has the numbers) - and the custom controls it
      // names, which are a bundle of their own. The old page is still up
      // while this waits (displayMain).
      await loadViewResources(ctx, xml);
      const oView = await Context.runAsOwner(ctx, () =>
        XMLView.create({
          definition: xml,
          models: oModel,
          // the one taken before the awaits: after a restart in place the
          // slot's new controller must not be wired to a build that is
          // discarded below
          controller: oMainController,
          // component-prefixed, never page-global - see ViewSlots.ownId
          id: ViewSlots.ownId(ctx, localId),
          preprocessors: templatePreprocessors(xml, oViewModel),
        }),
      );

      // oModel covers oViewModel too when they are the same object (no
      // switchPath); with an OData default model both must go.
      const discardBuild = () => {
        oView.destroy();
        // ...and out of the inventory again: this build never reached the
        // slot, so no later rebuild must find its client there
        ctx.state.odataClients.delete(oModel);
        oModel.destroy();
        if (switchPath) oViewModel.destroy();
      };

      // Guard against the app being destroyed during the await above - or
      // restarted in place: then the app control lives on, but the MAIN
      // controller this build was created with is no longer the slot's.
      if (
        !Lib.isAlive(ctx.state.oApp) ||
        ViewSlots.getController(ctx, "MAIN") !== oMainController
      ) {
        discardBuild();
        return undefined;
      }

      // A MAIN build superseded by a newer request while XMLView.create was
      // awaiting is still INSTALLED: displayMain emptied the slot
      // synchronously before this await (the old page detached, not
      // destroyed - it stays on screen until this one is placed) and
      // serialises every MAIN build through ctx.server.viewBuild, so no
      // newer view can have taken the slot in the meantime - the newer
      // request's own build is chained behind this one and replaces it. A
      // guard here that discarded the build "when a newer view took the
      // slot" could therefore never fire, and dropping the build without
      // that condition would leave the app blank whenever the superseding
      // response was data-only. The cost is one stale render that the
      // chained build replaces a moment later.

      ViewSlots.setView(ctx, "MAIN", oView, xml);
      if (switchPath) oView.setModel(oViewModel, "http");
      return place(ctx, oView);
    }

    // The plain swap: the new page takes the old one's place. The old page
    // stayed in the container while the new one was built - displayMain
    // detached it from the SLOT, it never destroyed it - so the screen kept
    // showing it instead of going blank for the whole build (the destroy,
    // the XML processing, a library load); it leaves the container in the
    // same synchronous step the new page enters it, and the container
    // renders both changes in one pass. Destroyed only AFTER that pass
    // (leaveOnceRendered): the destroy takes the old DOM away at once,
    // and the pass that draws the new page is a timer away - the blank
    // would have been the gap between the two. `oOld` is undefined on the
    // first display and after a view_destroy( ).
    function swapAlone(ctx, oView, oOld, aOldClients) {
      const oApp = ctx.state.oApp;
      oApp.removeAllPages();
      oApp.insertPage(oView);
      if (oOld) leaveOnceRendered(ctx, oView, oOld, aOldClients);
      return true;
    }

    // The longest the page a plain swap replaced may outlive its
    // replacement when the new page never reports a rendering (a
    // container that is not in the DOM) - a safety net, like
    // TRANSITION_TIMEOUT; the next MAIN display ends it earlier.
    const SWAP_TIMEOUT = 3000;

    // The old page's end, after the new one is on screen: its destroy
    // (nested views inside it included) and that of the OData clients it
    // was bound to - a page bound to a destroyed model empties while it
    // is still showing. Whichever comes first ends it: the new page's
    // rendering, the safety timeout, or the next MAIN display
    // (state.mainLeaving, which displayMain runs first thing - the page
    // that left would otherwise still hold the id the next build needs).
    function leaveOnceRendered(ctx, oView, oOld, aOldClients) {
      const state = ctx.state;
      let timer = null;
      const finish = () => {
        if (state.mainLeaving !== finish) return;
        state.mainLeaving = null;
        clearTimeout(timer);
        leavePage(ctx, oOld, aOldClients);
      };
      state.mainLeaving = finish;
      freezePage(oOld);
      timer = setTimeout(finish, SWAP_TIMEOUT);
      Lib.whenRendered(oView, oView, finish);
    }

    // ------------------------------------------------------------------
    // Page transitions of the MAIN view - view_display( transition )
    // ------------------------------------------------------------------
    //
    // The root control is a sap.m.NavContainer (a sap.m.App, or the plain
    // NavContainer of an embedded component - App.controller), and its
    // to( ) / backToPage( ) play the animations - with BOTH pages in the
    // container at once. The plain swap has two only for the length of a
    // build: the old page stays in the container until the new one is
    // ready and then leaves in the same step (swapAlone). A page change
    // builds the new view under the other id the same way, leaves the old
    // page on screen until the new one is ready, navigates, and destroys
    // the old page once the NavContainer reports the navigation done
    // (afterNavigate).
    //
    // WHICH animation plays is the sap.m.NavContainer rule, the one UI5's
    // own router follows. Forward, the transition the new page names. Back,
    // the transition the page being left ARRIVED with, reversed - through
    // insertPreviousPage + backToPage, exactly as sap/m/routing/
    // TargetHandler does it. The container remembers an arrival only for a
    // page it navigated to itself, and the plain swap puts a page up without
    // navigating, so the arrival is tracked here (state.mainArrival) and
    // written into the container right before a way back: on a one-page
    // stack, to( <the current page>, <transition> ) sets the entry's
    // transition and navigates nowhere (UI5 logs a warning for it - the
    // router's initial page gets the same one).

    // the options that make a display a page change - a re-display of the
    // same screen outside a roundtrip (devtools LiveEdit) reuses the rest
    const TRANSITION_OPTIONS = [
      "transition",
      "transitionBack",
      "navBack",
      "appInstance",
    ];

    // The longest a page change may take before the old page goes anyway.
    // A safety net only - the slowest built-in transition (flip) ends after
    // well under a second, and UI5 itself warns after five.
    const TRANSITION_TIMEOUT = 3000;

    // Does the page on screen belong to the app instance this display is
    // for? A display that is part of a page change carries its instance
    // (appInstance, z2ui5_cl_ui5_client=>view_display); without one on
    // either side the app CLASS decides, the owner every display records
    // (ViewSlots.getViewApp).
    function isSameOwner(ctx, options) {
      const state = ctx.state;
      const instance = options.appInstance || "";
      if (instance && state.mainInstance) {
        return instance === state.mainInstance;
      }
      const pageApp = ViewSlots.getViewApp(ctx, "MAIN");
      return Boolean(pageApp) && pageApp === state.oResponse?.APP;
    }

    // What a MAIN display does with the page on screen: null for the plain
    // swap, else { back, name } - the direction, and the transition the
    // NavContainer plays: forward the one the new page names, back the one
    // the page being left arrived with.
    function transitionPlan(ctx, options) {
      const state = ctx.state;
      const oCurrent = ViewSlots.getView(ctx, "MAIN");
      // nothing to leave, or nothing rendered to move: the first display, a
      // view_destroy( ) before, a component that is not rendered yet
      if (!oCurrent?.getDomRef?.() || !state.oApp?.getDomRef?.()) return null;
      // the app's own way back (transition_back) - and the recognized ones:
      // a return through nav_app_leave( ), a browser Back through a route
      const explicitBack = options.transitionBack === true;
      const recognizedBack =
        options.navBack === true ||
        (state.navFromHash && state.navDirection === "back");
      if (explicitBack || recognizedBack) {
        // the page being left came without a transition - nothing to reverse
        if (!state.mainArrival) return null;
        // a return from an app that never took the MAIN slot, a
        // popup-as-app: the caller's page is still up and leaves nothing
        if (!explicitBack && isSameOwner(ctx, options)) return null;
        return { back: true, name: state.mainArrival };
      }
      if (!options.transition) return null;
      return { back: false, name: String(options.transition) };
    }

    // The arrival the plain swap leaves behind. The SAME app putting up its
    // screen again keeps what the page came with - the way back from it
    // still reverses that; another app's page arrives with what it names.
    function rememberPlainArrival(ctx, options, bSameOwner) {
      const state = ctx.state;
      if (!bSameOwner || options.transition) {
        state.mainArrival = String(options.transition || "");
      }
      state.mainInstance =
        options.appInstance || (bSameOwner ? state.mainInstance : "");
    }

    // A page on its way out takes no pointer input: an event from it would
    // run through the MAIN controller under the NEW page's model and draft.
    // The focus stays - the NavContainer hands it to the new page when the
    // move ends (autoFocus), which it only does for a focus it finds there.
    function freezePage(oPage) {
      const dom = oPage?.getDomRef?.();
      if (dom?.style) dom.style.pointerEvents = "none";
    }

    // The old page's end: out of the container, destroyed with the nested
    // views inside it, and the OData clients it was bound to after it.
    function leavePage(ctx, oOld, aOldClients) {
      const oApp = ctx.state.oApp;
      try {
        if (Lib.isAlive(oApp) && Lib.isAlive(oOld)) oApp.removePage(oOld);
      } catch (e) {
        Lib.logError("Slots: removing the page that left failed", e);
      }
      try {
        if (Lib.isAlive(oOld)) oOld.destroy();
      } catch (e) {
        Lib.logError("Slots: destroying the page that left failed", e);
      }
      for (const oClient of aOldClients) {
        try {
          oClient.destroy();
        } catch (e) {
          Lib.logError("displayMain: destroying an OData client failed", e);
        }
      }
    }

    // Navigate from the old page to the new one - both are in the slot's
    // hands now, the new one already registered - and settle the change
    // once the NavContainer is done. The change is state.mainTransition
    // until then: the next MAIN display and the follow-up actions of this
    // response wait for it (View1._processAfterRendering).
    function navigatePage(ctx, oOld, oView, plan, mOptions, aOldClients) {
      const state = ctx.state;
      const oApp = state.oApp;
      let settle;
      let timer = null;
      const change = new Promise((resolve) => {
        settle = resolve;
      });
      // only the navigation to THIS page ends this change - a queued one of
      // the container could report first
      const onAfterNavigate = (oEvent) => {
        if (oEvent.getParameter("toId") === oView.getId()) finish();
      };
      const finish = () => {
        if (!settle) return;
        const fnSettle = settle;
        settle = null;
        clearTimeout(timer);
        // the safety timeout can fire after the component went down - a
        // destroyed container has no event registry left to detach from
        if (Lib.isAlive(oApp)) oApp.detachAfterNavigate(onAfterNavigate);
        leavePage(ctx, oOld, aOldClients);
        if (state.mainTransition === change) state.mainTransition = null;
        fnSettle();
      };
      state.mainTransition = change;
      oApp.attachAfterNavigate(onAfterNavigate);
      // a navigation that never reports back must not keep the old page
      // and the follow-up actions waiting
      timer = setTimeout(finish, TRANSITION_TIMEOUT);

      // the new page's arrival, for its own way back later: forward the
      // transition it came with, back the one it names for itself
      state.mainArrival = plan.back
        ? String(mOptions.transition || "")
        : plan.name;
      state.mainInstance = mOptions.appInstance || "";

      oApp.addPage(oView);
      try {
        if (plan.back) {
          // the leaving page's entry carries its arrival - what backToPage
          // reverses. The "show" transition runs synchronously, and with it
          // afterNavigate and finish( )
          oApp.to(oOld.getId(), plan.name);
          oApp.insertPreviousPage(
            oView.getId(),
            mOptions.transition || plan.name,
          );
          oApp.backToPage(oView.getId());
        } else {
          oApp.to(oView.getId(), plan.name);
        }
      } catch (e) {
        Lib.logError("Slots: the page transition failed", e);
        finish();
      }
      return true;
    }

    // The page change: the new view is built while the old page stays up,
    // under the id the old one does not hold, and navigatePage takes it
    // from there. Resolves once the navigation STARTED, so the nested views,
    // the popups and the model push of the same response go in while the
    // pages move.
    async function displayPaged(ctx, xml, mOptions, plan) {
      const state = ctx.state;
      // out of the SLOT now, off the screen once the new page is in -
      // detached, not destroyed, with the nested views that leave with it
      const oOld = ViewSlots.detach(ctx, "MAIN");
      // ...and its OData clients stay until it is gone: a page bound to a
      // destroyed model empties while it is still moving
      const aOldClients = [...state.odataClients];
      state.odataClients.clear();
      // the standalone slots go right away, as with the plain swap
      ViewSlots.destroy(ctx, "POPUP");
      ViewSlots.destroy(ctx, "POPOVER");
      freezePage(oOld);
      const localId = freeMainViewId(ctx, oOld);
      let bPlaced;
      try {
        bPlaced = await displayView(
          ctx,
          xml,
          state.oResponse?.OVIEWMODEL,
          mOptions,
          (c, oView) =>
            navigatePage(c, oOld, oView, plan, mOptions, aOldClients),
          localId,
        );
      } catch (e) {
        // the build failed: the old page must not stay behind, frozen,
        // under the fatal overlay the failure raises
        leavePage(ctx, oOld, aOldClients);
        throw e;
      }
      // discarded - the app was torn down while the view was built
      if (!bPlaced) leavePage(ctx, oOld, aOldClients);
    }

    // A display under a FIXED id cannot simply run: XMLView.create claims
    // the "mainView" id (or its alternate - two ids, one for the page on
    // screen and one for the page being built, see MAIN_VIEW_ID)
    // synchronously and Fragment.load({ id }) does the
    // same for the popup and popover ids, so two overlapping builds of the
    // same slot (a slow library load plus a parallel request - a
    // Back/Forward restore while a popup is still loading) would throw
    // "duplicate id", and that throw is the fatal overlay. Such builds are
    // serialized through ctx.server.viewBuild: one chain for all three
    // slots, so a MAIN build and a popup build never interleave either
    // (the MAIN build tears the popup down). Each queued build re-checks
    // that it has not been superseded before it starts, and the teardown
    // of the slot happens inside the step, not at action time - an early
    // destroy empties the slot while an OLDER queued build may still be
    // awaiting, and that build would then land in a slot the newer one
    // believes to be its own. A rejected build never blocks the chain.
    function chainBuild(ctx, seq, build) {
      ctx.server.viewBuild = Promise.resolve(ctx.server.viewBuild)
        .catch(() => {})
        .then(() => {
          if (isSuperseded(ctx, seq)) {
            return undefined;
          }
          return build();
        });
      return ctx.server.viewBuild;
    }

    // The MAIN rebuild, serialized through chainBuild (see there).
    function displayMain(ctx, xml, mOptions, seq) {
      return chainBuild(ctx, seq, async () => {
        // A page change still in motion ends first: its leaving page is
        // still in the container, and every display starts from one page.
        // Time passed - the stamp is asked again.
        if (ctx.state.mainTransition) {
          await ctx.state.mainTransition;
          if (isSuperseded(ctx, seq)) return undefined;
        }
        // the page a previous plain swap replaced and has not destroyed
        // yet (it waits for the new page's rendering) goes now: the id it
        // holds is the one this build may need
        ctx.state.mainLeaving?.();
        const plan = transitionPlan(ctx, mOptions);
        if (plan) return displayPaged(ctx, xml, mOptions, plan);
        // asked BEFORE the slot is emptied below, which drops the record it
        // reads
        rememberPlainArrival(ctx, mOptions, isSameOwner(ctx, mOptions));
        // The previous MAIN view leaves the SLOT here, in the same
        // synchronous step that claims the view id (XMLView.create in
        // displayView) - never earlier at action time: an early teardown
        // empties the slot while an OLDER queued build may still be
        // awaiting, which would let that stale build slip past
        // displayView's "a newer view took the slot" guard and then crash
        // THIS build on a duplicate id. Detached, not destroyed: it stays
        // on screen, with its nested views, while the new one is built,
        // and is destroyed once the new one is placed and rendered
        // (swapAlone) - the destroy used to run here, on the critical
        // path, and the screen was blank from here until the new page
        // rendered. The new view is built under the id the old one does
        // not hold (MAIN_VIEW_ID / MAIN_VIEW_ID_ALT, as a page change
        // does it).
        const oOld = ViewSlots.detach(ctx, "MAIN");
        // The previous MAIN's framework-created OData clients do not die
        // with the view (a model is no aggregation): without this every
        // switch-mode rebuild leaked a full OData client - its $metadata
        // request, caches and queues included. EVERY tracked client goes,
        // not just the one in the default slot: this used to inspect
        // getModel() alone, so a NAMED SET_ODATA_MODEL client (see
        // actions/ViewOps) survived the view that carried it and the next
        // re-issue found nothing to destroy - the same leak, one model
        // name over. Only clients the framework created are in the
        // inventory; dependent slots are already out of their slots at
        // this point. They go WITH the old page (leavePage, one destroy
        // each in its own try - a client whose $metadata request is still
        // pending can throw, and a throw here would reject the serialised
        // build chain into the fatal overlay), not before it: a page bound
        // to a destroyed model empties while it is still showing.
        const aOldClients = [...ctx.state.odataClients];
        ctx.state.odataClients.clear();
        // A new MAIN view means a new screen, so the two STANDALONE slots
        // go with it. They live outside the MAIN control tree and would
        // otherwise float on top of a page they no longer belong to - a
        // dialog of the previous screen over the new one. This rule is the
        // frontend's alone: the backend neither relies on it nor repeats
        // it, a teardown an app asks for next to its MAIN display simply
        // finds the slot closed. A popup/popover the SAME response opens
        // still opens: View1 applies MAIN first, and each entry is awaited
        // before the next (View1._applyViews).
        ViewSlots.destroy(ctx, "POPUP");
        ViewSlots.destroy(ctx, "POPOVER");
        const localId = freeMainViewId(ctx, oOld);
        let bPlaced;
        try {
          bPlaced = await displayView(
            ctx,
            xml,
            ctx.state.oResponse?.OVIEWMODEL,
            mOptions,
            (c, oView) => swapAlone(c, oView, oOld, aOldClients),
            localId,
          );
        } catch (e) {
          // the build failed: the old page must not stay behind, frozen,
          // under the fatal overlay the failure raises
          if (oOld) leavePage(ctx, oOld, aOldClients);
          throw e;
        }
        // discarded - the app was torn down while the view was built
        if (!bPlaced && oOld) leavePage(ctx, oOld, aOldClients);
        return bPlaced;
      });
    }

    // The two fragment slots, serialized through the same chain: the slot
    // is replaced inside the step, once every earlier build has settled.
    function displayStandalone(ctx, slotKey, xml, mOptions, seq) {
      return chainBuild(ctx, seq, () => {
        ViewSlots.destroy(ctx, slotKey);
        if (slotKey === "POPUP") return displayFragment(ctx, xml, seq);
        return displayPopover(ctx, xml, mOptions.openById, seq);
      });
    }

    // The table a model path reaches by row index, and the index -
    // { table: "/T", row: "3" } for "/T/3/F" -
    // when its number of rows differs between `before` and `after` (or it
    // is no table any more); undefined when every table on the path kept
    // its length, and for a path that goes through no table at all. The
    // first such table counts: an inner table of a reshaped outer one is
    // somebody else's anyway.
    function reshapedTable(path, before, after) {
      const segments = String(path).split("/").filter(Boolean);
      let old = before;
      let now = after;
      for (let i = 0; i < segments.length; i++) {
        if (old === null || typeof old !== "object") return undefined;
        if (Array.isArray(old) && /^\d+$/.test(segments[i])) {
          if (!Array.isArray(now) || now.length !== old.length) {
            return {
              table: `/${segments.slice(0, i).join("/")}`,
              row: segments[i],
            };
          }
        }
        old = old[segments[i]];
        now =
          now !== null && typeof now === "object"
            ? now[segments[i]]
            : undefined;
      }
      return undefined;
    }

    // Push the response's model into one slot, if it is open at all.
    function updateModelIfRequired(ctx, slotKey) {
      const oView = ViewSlots.getView(ctx, slotKey);
      if (!oView) return;

      // ...and only when the model BELONGS to it. A response carries the
      // model of exactly one app - the attributes of the class that answered
      // - while the open slots need not all come from that class: an app
      // called only to open a dialog (nav_app_call to a popup app, the shape
      // every z2ui5_cl_pop_* has) displays no main view, so MAIN still holds
      // the CALLER's view. Pushing the callee's model into it replaced the
      // caller's data with a model that does not contain its binding paths
      // at all: the table behind the dialog rendered empty, and every
      // `visible="{= !${/...} }"` over a now-missing path flipped the other
      // way. It healed only if the caller re-displayed later, so it read as
      // "opening the popup lost the binding".
      // An unknown owner (a slot filled before any response named an app)
      // keeps the old unconditional behaviour rather than going quiet.
      const sSlotApp = ViewSlots.getViewApp(ctx, slotKey);
      const sResponseApp = ctx.state.oResponse?.APP;
      if (sSlotApp && sResponseApp && sSlotApp !== sResponseApp) return;

      // Reuse the existing model whenever it is ours: setData() keeps the
      // view's bindings alive and only refreshes what changed, while a new
      // model + setModel() destroys and recreates every binding - measured
      // ~3x slower with all values changed and ~150x slower when little
      // changed (see node/tests-examples/modelUpdate.bench.spec.js).
      // Never overwrite an OData default (switch mode) with a fresh JSON model.
      const tracked = resolveTrackedModel(oView);
      if (tracked) {
        // built from this very response (createViewModel): it holds the data
        // already, its pending set is empty and it has its size limit - the
        // push would only sweep every binding again, and clone the whole
        // model a second time for a standalone slot
        if (
          tracked._z2ui5BuiltFrom &&
          tracked._z2ui5BuiltFrom === ctx.state.oResponse?.TOKEN
        ) {
          return;
        }
        applyStoredSizeLimit(ctx, slotKey, tracked);
        // Edits this slot has not sent yet survive the push. Change tracking
        // is per model, and a roundtrip from another slot (a MAIN timer
        // tick, an unscoped shortcut, the hash listener) ships only that
        // slot's edits - the winning response then fans its MODEL out into
        // every open slot, and setData( ) alone overwrote what the user had
        // typed into a dialog with the backend's stale value while the
        // dialog's changed paths stayed pending: its next event shipped the
        // already-reverted value. The model the winning request carried has
        // its set cleared before this runs (Server.readHttp), so a non-empty
        // set here is by definition unsent. Re-applied through setProperty,
        // which fires no propertyChange - the paths stay pending and travel
        // with this slot's own next roundtrip.
        //
        // ... except an edit addressed by a table ROW INDEX (/T/3/F) whose
        // table the response reshaped: the index names a position, not a
        // record. A popover of the same app that deleted row 1 answers with
        // the table shifted by one, and the edit typed into row 3 was written
        // into what is now another record's row - and, still pending, went
        // out with MAIN's next event as that record's change. A table whose
        // length changed between the data the edit was made on and the new
        // data drops the edit (unsent, and said so); one of the same length
        // keeps it, as before - an index that still counts the same rows is
        // the one cheap identity there is (the rows themselves arrive as new
        // objects with every response).
        const pending = tracked._z2ui5ChangedPaths;
        const next = dataForSlot(slotKey, ctx.state.oResponse?.OVIEWMODEL);
        const keep = [];
        if (pending?.size) {
          const before = tracked.getData();
          for (const path of pending) {
            const reshaped = reshapedTable(path, before, next);
            if (reshaped) {
              pending.delete(path);
              Lib.logError(
                `updateModel: the unsent edit of ${path} in ${slotKey} is discarded - the response changed the number of rows of ${reshaped.table}, so row ${reshaped.row} is no longer the row it was typed into`,
              );
              continue;
            }
            const value = tracked.getProperty(path);
            // an unreadable path has nothing to re-apply; dropped HERE so
            // the batch below ends on a write that exists
            if (value !== undefined) keep.push([path, value]);
          }
        }
        tracked.setData(next);
        // Batched: JSONModel#setProperty ends in checkUpdate, and without
        // the async flag every call sweeps ALL bindings synchronously - a
        // dialog with N unsent fields paid N sweeps on top of setData's.
        // Only the last write triggers the synchronous sweep; the earlier
        // ones publish with it (the flag is on setProperty since 1.71).
        keep.forEach(([path, value], i) => {
          tracked.setProperty(path, value, undefined, i < keep.length - 1);
        });
        return;
      }

      // No framework-owned model on this slot at all: bind a fresh default
      // JSON model (keeps the previous behavior for that edge case).
      const oModel = createViewModel(ctx, slotKey);
      applyStoredSizeLimit(ctx, slotKey, oModel);
      oView.setModel(oModel);
    }

    // The one entry point for a slot: View1 applies a response's VIEWS
    // section and its model push through it, and the developer tools
    // re-display a slot with it (devtools/LiveEdit). No action of the wire
    // reaches it any more - the one slot call a view still wires, the
    // roundtrip-free close, goes to ViewSlots.destroy directly
    // (VIEW_SLOTS in actions/ControlCall's GLOBAL_TARGETS). destroy is
    // ViewSlots' own method; display and updateModel live here, because
    // loading a fragment and owning the model is this module's job. `seq`
    // is the stamp of the
    // request the processed response belongs to (View1._applyViews) - a
    // display superseded by a newer request discards its build instead of
    // overwriting the newer view.
    function action(ctx, method, slotKey, xml, mOptions, seq) {
      // The options are optional on the wire - a display that needs none
      // (a popup, or the devtools' local re-render) carries no fourth
      // argument at all. Normalized once, for every slot: MAIN was the
      // only one that took care of it, while the POPOVER read
      // mOptions.openById and the nested display destructured mOptions
      // straight away, so exactly those two died on the shape MAIN
      // tolerated.
      const options = mOptions || {};
      if (method === "destroy") {
        ViewSlots.destroy(ctx, slotKey);
        return undefined;
      }
      if (method === "updateModel") {
        // no slot is named - push into every OPEN slot that carries a
        // model of its own
        for (const slot of ViewSlots.slots) {
          if (slot.ownsModel) updateModelIfRequired(ctx, slot.key);
        }
        return undefined;
      }
      // display. A superseded response must not even START: its teardown
      // would destroy what the newer response has already built (and the
      // fragment slots load under FIXED ids - a stale Fragment.load next to
      // the newer response's live fragment would die on a duplicate id).
      if (isSuperseded(ctx, seq)) return undefined;
      // A display REPLACES the slot, so tear down whatever it holds first -
      // implicitly, the backend sends no destroy action with a display
      // (destroying an empty slot is a no-op). The slots built under a
      // fixed id - MAIN and the two fragment slots - tear down inside the
      // serialized build chain (see chainBuild): their slot may still be
      // claimed by an older awaiting build.
      if (slotKey === "MAIN") {
        // remembered per display so a NON-roundtrip re-display of the same
        // slot (devtools LiveEdit) can reuse them: a switch-mode MAIN
        // re-displayed with empty options came back without its OData
        // default model and looked broken in the preview. Without the page
        // transition - a re-display shows the same screen, it goes nowhere
        const reusable = { ...options };
        for (const key of TRANSITION_OPTIONS) delete reusable[key];
        ctx.state.lastMainDisplayOptions = reusable;
        return displayMain(ctx, xml, options, seq);
      }
      if (slotKey === "POPUP" || slotKey === "POPOVER") {
        return displayStandalone(ctx, slotKey, xml, options, seq);
      }
      ViewSlots.destroy(ctx, slotKey);
      return displayNestedView(ctx, xml, slotKey, options, seq);
    }

    // action is the module's entry point (View1, devtools/LiveEdit);
    // resolveTrackedModel is what eB's model pick needs (View1.controller).
    // Everything else on this file is internal to the display machinery.
    return {
      action,
      resolveTrackedModel,
      dispatchQueuedWindows,
    };
  },
);
