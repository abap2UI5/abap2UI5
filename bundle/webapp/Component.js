sap.ui.define(
  [
    "sap/ui/core/UIComponent",
    "z2ui5/model/models",
    "z2ui5/core/Server",
    "z2ui5/core/Session",
    "sap/ui/VersionInfo",
    "z2ui5/devtools/DevTools",
    "z2ui5/core/Lib",
    "z2ui5/core/Env",
    "z2ui5/core/Context",
    "z2ui5/core/Router",
    "z2ui5/core/ScrollFocus",
    "z2ui5/core/ViewSlots",
    "z2ui5/core/actions/Shortcuts",
    "sap/ui/util/Mobile",
    "z2ui5/core/ErrorView",
  ],
  (
    UIComponent,
    Models,
    Server,
    Session,
    VersionInfo,
    DevTools,
    Lib,
    Env,
    Context,
    Router,
    ScrollFocus,
    ViewSlots,
    Shortcuts,
    Mobile,
    ErrorView,
  ) => {
    "use strict";

    // Where the two sibling BSP roots of init() move from the system to the
    // page: what the page's endpoint puts in front of the path the node has
    // on the system - the prefix of a proxy, and the endpoint's origin when
    // it is not the page's. "" when the endpoint is the node's own path on
    // the page's origin, null when nothing can be said: no endpoint, no node
    // path, or an endpoint that does not end in the node path (a proxy that
    // rewrites the path). A trailing slash on either side does not count -
    // /sap/bc/z2ui5/ is the same node. Only the top level of the component
    // data feeds this (init), and an endpoint that does not parse says
    // nothing either.
    function resourceRootPrefix(endpoint, nodePath) {
      if (!endpoint || !nodePath) return null;
      let url;
      try {
        url = new URL(endpoint, window.location.href);
      } catch {
        return null;
      }
      const path = url.pathname.replace(/\/+$/, "");
      const node = nodePath.replace(/\/+$/, "");
      if (!node.startsWith("/") || !path.endsWith(node)) return null;
      const prefix = path.slice(0, path.length - node.length);
      return (url.origin === window.location.origin ? "" : url.origin) + prefix;
    }

    // A root with that prefix in front - an absolute path only, which is
    // what the backend hands over; a root a host passed as a URL of its own
    // is left alone, and so is a missing one.
    function rebaseResourceRoot(root, prefix) {
      if (!root || !prefix || !root.startsWith("/")) return root;
      return prefix + root;
    }

    const Component = UIComponent.extend("z2ui5.Component", {
      metadata: {
        manifest: "json",
        interfaces: ["sap.ui.core.IAsyncContentCreation"],
      },

      init() {
        // The context of THIS component (core/Context.js): its state, its
        // request bookkeeping, its listeners. Nothing of it is shared with
        // another z2ui5.Component on the page - several can run side by
        // side since 2026-09-23 - and every module below the component
        // reaches it through the controllers App.controller creates, or
        // through Context.of for a control. Fresh defaults, also on an FLP
        // re-launch, so the base init() and all helpers can rely on a fully
        // initialized state from here on.
        this.ctx = Context.create(this);
        const state = this.ctx.state;

        // The z2ui5/embed module of ?z2ui5-bundle passes its settings as
        // component data (embedded, nodePath, the two resource roots), and
        // so does a host app that embeds this component (endpoint, ownsPage,
        // ownsHash, see below); they configure the frontend and are not app
        // data, so they are split off here and never travel to the backend
        // with the rest of the component data. The component is no page of
        // its own any more: the page the backend answers a GET with runs it
        // in a z2ui5.embed.Container as every other host does (its direct
        // start, checkLocal, went 2026-11-13).
        const {
          ccResourceRoot,
          cccResourceRoot,
          endpoint,
          ownsHash,
          ownsPage,
          nodePath,
          ...componentData
        } = this.getComponentData() || {};
        // no setting any more, and no app data either: a host of its own
        // ComponentContainer or @abap2ui5/embed-control 0.3.0 may pass it
        delete componentData.embedded;
        state.ccResourceRoot = ccResourceRoot || null;
        state.cccResourceRoot = cccResourceRoot || null;

        // The component always runs inside a host's page: the embed control
        // creates it (core/Embed.js) in a freestyle app, a custom page or
        // section of Fiori elements and on the backend's own page alike.
        // There is no page of the component's own any more, so what it used
        // to do only when a host said `embedded` it always does (the flag
        // itself is still split off above - a host or an older control may
        // pass it, and it is no app data):
        // ... the window is the host's: the frontend's classes keep no
        // global on it (UI5 1.x exports every class it creates -
        // Env.ownClass)
        Env.dropClassGlobals();
        // ... a restart restarts the app in place instead of reloading the
        // host's page (core/ErrorView.js restart)
        this.ctx.restart = () => this._restartApp();
        // What belongs to the PAGE rather than to an area of it - the URL
        // hash, the document title and the favicon, the global busy
        // indicator, the browser's "leave page?" prompt - is the host's,
        // unless the host hands the page over with ownsPage. A host whose
        // page is this one component and nothing else (the backend's own
        // page: a z2ui5.embed.Container filling it) does, and its app has
        // what an app has on a page of its own: hash routing,
        // set_push_state / hash_replace, the hash listener, Back and Forward
        // between routed apps, a route restored on reload (core/Router.js,
        // core/Server.js ask state.ownsPage), SET_TITLE / SET_FAVICON
        // (core/actions/Browser.js), the global busy indicator (Server /
        // View1 showBusy), the prompt (cc/Dirty), the full-screen root
        // (App.controller.js) and the developer tools' console capture
        // (devtools/DevTools.js). Without it the title and the favicon stay
        // the host's, a roundtrip shows its busy state on the component's
        // own area (Lib.setComponentBusy), and unsaved changes do not keep
        // the user on the host's page.
        //
        // ownsHash is the older name of the same switch, which
        // @abap2ui5/embed-control 0.3.0 passes next to it. Both are opt-in
        // and read on the TOP level only like the endpoint: a launchpad link
        // must not take the page from a host that routes by it, and the
        // bundle does not pass them - only a host does. One such component
        // per page, the hash is page-wide (core/Context.js).
        state.ownsPage = ownsPage === true || ownsHash === true;

        // The page's mobile setup is the host's as well - unless the page
        // was handed over. sap/ui/util/Mobile.init( ) runs once per page,
        // with the settings of whoever calls it first: html { height: 100%
        // }, a viewport meta tag that disables zooming, a format-detection
        // meta tag, and on iOS native scrolling off (position: fixed on
        // <html>) and the browser UI hidden. On a host's page that took the
        // host's zoom and, on an iPad, its scrolling. The component's root
        // there is a sap.m.NavContainer, which never calls it
        // (App.controller.js, createRoot), but a sap.m.Shell or a
        // sap.m.SplitApp in the app's view does, when it is created - the
        // hello world app has a Shell - so the call is made here first, with
        // everything off. On a page of the app's own the root is a
        // sap.m.App, whose own full setup is the one the page needs.
        if (!state.ownsPage) {
          Mobile.init({
            viewport: false,
            hideBrowser: false,
            preventScroll: false,
            preventPhoneNumberDetection: false,
            useFullScreenHeight: false,
          });
        }

        // The backend URL of a host app that embeds this component, e.g.
        // new ComponentContainer({ name: "z2ui5", settings: { componentData:
        // { endpoint: "/sap/bc/z2ui5_other" } } }) - for a service node not
        // at the manifest's /sap/bc/z2ui5. It wins over the manifest and the
        // page URL (App.controller). Only the TOP level of the component data
        // is read: in the launchpad the URL's parameters arrive under
        // startupParameters, and a link must never be able to point the
        // roundtrips - and the data they carry - at another server.
        state.endpoint =
          typeof endpoint === "string" && endpoint.trim()
            ? endpoint.trim()
            : null;

        // The path the service node has on the SYSTEM - /sap/bc/z2ui5 - as
        // the z2ui5/embed module of ?z2ui5-bundle reports it
        // (z2ui5_cl_ui5_http_get=>_http_get_bundle): the one thing that
        // says how the endpoint above relates to the system's own paths,
        // see the resource roots below. Read like the endpoint, on the TOP
        // level only, and an empty one (a stack that reported no path) is
        // none.
        state.nodePath =
          typeof nodePath === "string" && nodePath.trim()
            ? nodePath.trim()
            : null;

        // Two sibling BSPs carry frontend artefacts the framework itself does
        // not ship: z2ui5_cci (abap2UI5-addons/custom-controls) and z2ui5_ccc
        // (abap2UI5/customer-frontend-extension, the customer's own library).
        // The two roots differ in one letter and are NOT the same BSP - each
        // matches the ABAP prefix of its repository (z2ui5_cl_cci for the
        // community controls, z2ui5_cl_ccc for the customer extension).
        // Both are normally found through their reserved resourceRoot in
        // manifest.json ("z2ui5_cci": "../z2ui5_cci/", "z2ui5_ccc":
        // "../z2ui5_ccc/"), a sibling of THIS BSP. In the standalone HTTP
        // service there is no BSP for them to be a sibling of, so the backend
        // hands the absolute paths over as component data instead
        // (z2ui5_cl_ui5_http_handler=>_http_get).
        //
        // They have to be applied HERE and not in the page: the manifest
        // registers its own value while the component is being created, which
        // is after everything the shell can run, so a registration made there
        // is overwritten again. init() runs after manifest processing.
        // Absent in BSP and Launchpad mode, where the manifest entries are
        // right. Neither BSP is loaded from here - nothing is requested until
        // a view actually names the namespace - so a system that has only one
        // of them installed (or neither) never pays for the other.
        //
        // The roots the backend hands over are the SYSTEM's: absolute paths,
        // right on the node's own origin and behind a proxy that passes the
        // path through. A page that reaches the node through a proxy with a
        // path prefix of its own - the destination proxy of SAP Build Work
        // Zone (/dynamic_dest/<name>/sap/bc/z2ui5), an approuter route -
        // loads the bundle from that prefixed URL, and there the system's
        // absolute path finds nothing: an embedded app naming a control of
        // z2ui5_cci failed to load it. The bundle says which path the node
        // has on the system (nodePath above), the host's endpoint says how
        // the page reaches it: when the endpoint ends in the node path,
        // what stands before it is the proxy's prefix, and both roots get
        // it (and the endpoint's origin when that is not the page's). An
        // endpoint that does not end in it is a proxy that rewrites the
        // path - nothing is known about the roots then, and they stay as
        // they are, as before. The GET page passes no endpoint and no node
        // path, the BSP and the launchpad none of the three, so nothing
        // moves there.
        const prefix = resourceRootPrefix(state.endpoint, state.nodePath);
        state.endpointPrefix = prefix;
        state.ccResourceRoot = rebaseResourceRoot(state.ccResourceRoot, prefix);
        state.cccResourceRoot = rebaseResourceRoot(
          state.cccResourceRoot,
          prefix,
        );
        // one loader.config( ) for both roots - each call re-runs the
        // loader's whole configuration merge
        const paths = {};
        if (state.ccResourceRoot) paths.z2ui5_cci = state.ccResourceRoot;
        if (state.cccResourceRoot) paths.z2ui5_ccc = state.cccResourceRoot;
        if (Object.keys(paths).length) sap.ui.loader.config({ paths });

        UIComponent.prototype.init.call(this);

        // absent (as before the split) when nothing but the page settings
        // was passed, so a standalone request carries no empty object
        state.oConfig.ComponentData = Object.keys(componentData).length
          ? componentData
          : undefined;

        state.oDeviceModel = Models.createDeviceModel();
        this.setModel(state.oDeviceModel, "device");

        // Warm-load the messaging module so Env.getMessaging's synchronous
        // sap.ui.require resolves it before the first view is displayed.
        // On UI5 2.x sap/ui/core/Messaging is the only messaging API (the
        // sap.ui.getCore().getMessageManager() fallback is gone), and
        // nothing else pulls the module into the graph - without this the
        // message> model and validation collection would silently no-op.
        // Only attempt it where the module exists (1.118+): on older releases
        // (e.g. 1.71) the require would 404 and make the ui5loader retry
        // loudly via synchronous XHR; there Env.getMessaging falls back to
        // sap.ui.getCore().getMessageManager() instead.
        if (Env.hasMessagingModule()) {
          sap.ui.require(
            ["sap/ui/core/Messaging"],
            () => {},
            () => {},
          );
        }

        this._initLaunchpad();
        this._initVersionInfo();

        // The developer tools own everything of their own: the Ctrl+F12
        // shortcut, the dialog instance, the roundtrip recorder and the
        // "?z2ui5-devtools=" auto open. This call and the exit() below are
        // the framework's ENTIRE coupling to devtools/ - keep it that
        // way (see the module header there).
        //
        // BEFORE the unload listener, on purpose: the console capture and
        // the recorder persist their history on "pagehide", and the
        // component's own pagehide listener destroys the component - whose
        // exit( ) uninstalls both, taking their pagehide listeners off in
        // the middle of the dispatch. A listener removed before it ran is
        // skipped, so registered after the teardown, nothing was ever
        // carried across a reload - the one case the history is kept for.
        DevTools.install(this.ctx);
        this._installUnloadListener();
        this._installScrollListener();
        this._installRouterListener();
      },

      // ------------------------------------------------------------------
      // Event listeners installed in init() and removed in exit()
      // ------------------------------------------------------------------

      _installUnloadListener() {
        this._boundUnload = this._onUnload.bind(this);
        // "pagehide", not "beforeunload": pagehide fires only after the
        // navigation is committed (any "leave page?" prompt was answered),
        // so tearing the app down here can neither swallow the cc/Dirty
        // unsaved-changes prompt (destroying the app mid-beforeunload
        // removed its window.onbeforeunload handler before the browser
        // invoked it) nor kill the live session when the user chooses to
        // stay. It is also the reliable event on iOS Safari, which never
        // fired beforeunload dependably.
        this._unloadEvent = "pagehide";
        window.addEventListener(this._unloadEvent, this._boundUnload);
      },

      _installScrollListener() {
        // Scroll events do not bubble, but they do trigger capture-phase
        // listeners on ancestors - a single document-level listener observes
        // every scrollable container. ScrollFocus.onScrollCapture records the
        // last scrolled element per view slot for the S_SCROLL request info -
        // of THIS component's slots only, so a second component's listener
        // records its own and ignores ours.
        const ctx = this.ctx;
        this._boundScroll = (event) => ScrollFocus.onScrollCapture(ctx, event);
        document.addEventListener("scroll", this._boundScroll, {
          capture: true,
          passive: true,
        });
        // Embedded, the focus is the host's until the user works in the app
        // - the guard in core/ScrollFocus.js records where they go. A no-op
        // on a page of the app's own.
        ScrollFocus.watchFocus(ctx);
      },

      _installRouterListener() {
        // Hash-based app routing (UI5 Router style), owned by core/Router.js.
        // It sits on the HashChanger - the same engine
        // sap.ui.core.routing.Router uses, and inside the FLP the shell's own
        // one - so the native browser Back/Forward buttons and the launchpad
        // back button drive navigation. Only apps that opted in via
        // follow_up_action( cs_event-hash_routing ) act on it, so apps that
        // manage their own hash are unaffected. Server does the actual
        // restore roundtrip; it is injected here so the router stays free of
        // a Server dependency.
        const ctx = this.ctx;
        Router.init(ctx, () => Server.restoreFromRoute(ctx));
      },

      // ------------------------------------------------------------------
      // SAP Fiori Launchpad integration (only when running inside FLP)
      // ------------------------------------------------------------------

      _initLaunchpad() {
        const Container = sap.ui.require("sap/ushell/Container");
        if (!Container) return; // not running inside the launchpad -> nothing to do

        const launchpad = { Container };
        this._launchpad = launchpad;
        this.ctx.state.oLaunchpad = launchpad;

        // The FLP services load asynchronously. By the time they resolve, the
        // component may already have been destroyed (e.g. user navigated away
        // before the services were ready). setIfAlive guards against writing
        // to a stale launchpad object in that case.
        const setIfAlive = (key, value) => {
          if (Lib.isAlive(this) && this._launchpad === launchpad) {
            launchpad[key] = value;
          }
        };

        // ShellUIService is a UI5 service (factory
        // sap.ushell.ui5service.ShellUIService, declared in manifest.json),
        // not a Container service. Requesting it via Container.getServiceAsync
        // resolves to sap/ushell/services/ShellUIService.js, which does not
        // exist in the (ABAP) launchpad and fails with a 404. The component's
        // getService() honors the manifest declaration and returns the
        // correctly scoped instance.
        this.getService("ShellUIService")
          .then((s) => {
            setIfAlive("ShellUIService", s);
            // a title that arrived before the service (Lib.setShellTitle:
            // the first response of a launch can outrun it) is set now
            if (this._launchpad === launchpad && "pendingTitle" in launchpad) {
              Lib.setShellTitle(
                this.ctx,
                launchpad.pendingTitle,
                "Component: pending shell title",
              );
            }
            // cc/Dirty decides its branch per call and only takes the FLP
            // flag once this service is there: a mark set before it arrived
            // (the first render of a restored, dirty app) armed the browser
            // prompt and left the flag down - a shell navigation then lost
            // the changes without asking. Re-applied once it is here.
            if (this._launchpad === launchpad) {
              sap.ui.require("z2ui5/cc/Dirty")?.sync?.(this.ctx);
            }
          })
          .catch((e) =>
            Lib.logError("Component: ShellUIService init failed", e),
          );

        Container.getServiceAsync("CrossApplicationNavigation")
          .then((s) => setIfAlive("CrossAppNavigator", s))
          .catch((e) =>
            Lib.logError(
              "Component: CrossApplicationNavigation init failed",
              e,
            ),
          );

        sap.ui.require(
          ["sap/ushell/services/AppConfiguration"],
          (ac) => setIfAlive("AppConfiguration", ac),
          (e) => Lib.logError("Component: AppConfiguration init failed", e),
        );
      },

      // Fire-and-forget on purpose: the first roundtrip does not wait for
      // the version info (a network fetch of sap-ui-version.json), and
      // core/Session.js sends it on the first roundtrip that finds it
      // loaded - alone, not with the device profile again.
      async _initVersionInfo() {
        try {
          const info = await VersionInfo.load();
          if (Lib.isAlive(this)) {
            this.ctx.state.oConfig.S_UI5 = {
              VERSION: info.version,
              BUILDTIMESTAMP: info.buildTimestamp,
              GAV: info.gav,
              THEME: Env.getTheme(),
            };
          }
        } catch (e) {
          Lib.logError("Component: VersionInfo load failed", e);
        }
      },

      _onUnload(event) {
        // pagehide with persisted = true means the page enters the browser's
        // back/forward cache and may be shown again - keep the app alive.
        if (event?.persisted) return;
        // destroy() runs exit(), which removes the unload listener (and every
        // other one) - no need to remove it here too.
        this.destroy();
      },

      // ------------------------------------------------------------------
      // Component teardown
      // ------------------------------------------------------------------

      exit() {
        const ctx = this.ctx;
        window.removeEventListener(this._unloadEvent, this._boundUnload);
        document.removeEventListener("scroll", this._boundScroll, {
          capture: true,
        });
        ScrollFocus.unwatchFocus(ctx);
        Router.exit(ctx);

        // Drops the shortcut, the dialog instance and the recorded history
        // of this context's developer tools.
        DevTools.exit(ctx);

        // The fatal-error surface - the friendly dialog in the static area
        // and the raw overlay in document.body - is no part of the
        // component's tree, so nothing below took it down: a host that tore
        // the container down left the modal on its page, and its Retry sent
        // the old body to a state whose url is null (a POST to ".../null").
        // Here and not in _endApp( ): the in-place restart is started BY the
        // dialog's Restart, which closes it itself
        ErrorView.closeErrorDialog(ctx);

        // Everything of the app that ran - its session, its requests, its
        // popups, its timers (see there; the in-place restart of an embedded
        // app runs the same)
        this._endApp();

        // What would outlive the component (FLP keeps the page alive): a
        // device model keeps its handlers on the Device singleton unless it
        // is destroyed. Everything that is only a plain state field is back
        // at its default by itself once Context.destroy( ) below rebuilds
        // the state.
        if (ctx.state.oDeviceModel) {
          ctx.state.oDeviceModel.destroy();
        }

        // Launchpad teardown: drop this component's own reference to the
        // shared launchpad object, which is what turns every still-pending
        // init Promise into a no-op (setIfAlive compares against it). The
        // state's field is not nulled here - Context.destroy( ) below
        // rebuilds the state and with it that field.
        //
        // The FLP dirty flag is NOT cleared here. cc/Dirty is the only
        // writer, and its reset (_endApp above) already re-synced the flag
        // from the marks that remain - an unconditional false written after
        // it cleared the unsaved changes of ANOTHER component on the page,
        // and an embedded component cleared its host's own flag on exit.
        this._launchpad = null;

        // Last: the context itself. Context.destroy( ) is what
        // Lib.isControllerAlive documents as the end of a controller's life:
        // the context reads dead and its state is rebuilt with the slot
        // fields null, so every guard on it (timers, shortcuts, variant
        // polls, the hash dispatcher) answers "dead" from here on - instead
        // of the state holding the five views, their controllers and the
        // last response's model for as long as something still referenced
        // it.
        Context.destroy(ctx);

        if (UIComponent.prototype.exit) UIComponent.prototype.exit.call(this);
      },

      // The end of the app that ran in this component, shared by exit( )
      // and the in-place restart below: what a rebuilt or reset state
      // cannot release by itself.
      _endApp() {
        const ctx = this.ctx;

        // The APP's keyboard shortcuts: the registry is app-scoped and the
        // state rebuild empties it, but the `document` keydown listener
        // behind it has to come off explicitly - see
        // core/actions/Shortcuts.reset.
        Shortcuts.reset(ctx);

        Server.endSession(ctx);
        // and drop the request bookkeeping with it - see Server.reset
        Server.reset(ctx);
        // ... and the busy overlay of a roundtrip that was still running.
        // The reset above made its response stale, and a stale response is
        // dropped before the two places that hide the overlay
        // (View1._processAfterRendering, Server.responseError). On a page
        // the component owns that overlay is the GLOBAL BusyIndicator: an
        // app left in the middle of a roundtrip (an FLP navigation, a host
        // destroying the container) kept the whole page blocked for good.
        if (ctx.state.isBusy) {
          Lib.hideBusy(ctx);
          ctx.state.isBusy = false;
        }
        // ... and the once-per-page-load send latches of the session block
        // - see Session.reset
        Session.reset(ctx);

        // The two STANDALONE view slots. MAIN and its nested views sit in the
        // component's own control tree and fall with it; a popup and a
        // popover are opened outside it (UI5 puts them in the static area),
        // so nothing here reached them: an FLP re-launch keeps the page
        // alive, and the dialog of the app that just ended stayed on screen
        // over the one that replaced it. Everything inside them stayed alive
        // with it - no inner control ran its exit( ), so a Websocket kept its
        // connection and cc/Dirty kept
        // window.onbeforeunload installed for unsaved changes of an app that
        // no longer exists (its reset( ) below is the symptom patch that
        // predates this line, and stays as the backstop for a Dirty control
        // in a slot this does not cover). ViewSlots.destroy( ) closes the
        // fragment first and unregisters the view from the messaging facade,
        // the same way an app switch and a MAIN rebuild take them down.
        ViewSlots.destroy(ctx, "POPUP");
        ViewSlots.destroy(ctx, "POPOVER");

        // A pending timeout keeps firing unless it is cancelled - a state
        // rebuild only drops the handle.
        Lib.cancelPendingTimers(ctx);

        // The unsaved-changes guard of cc/Dirty is MODULE state (one page
        // prompt, one FLP dirty flag, so the control has to know about every
        // live instance at once). The backstop for a Dirty control whose
        // exit( ) did not run (see above): its entry kept the prompt
        // installed for an app that is already gone. Only THIS context's
        // instances are dropped.
        // Resolved lazily: an app that uses no Dirty control has not loaded
        // the module, and then there is nothing to reset.
        sap.ui.require("z2ui5/cc/Dirty")?.reset?.(ctx);

        // The OData clients the framework created for MAIN (the inventory
        // state.odataClients, documented in core/AppState.js): a model is no aggregation,
        // so neither the view's destroy nor a state reset releases one - a
        // reset only drops the inventory - and an FLP re-launch kept every
        // client that was open alive, $metadata request, caches and queues
        // included. Each destroy on its own: one that throws must not stop
        // the rest of this teardown.
        for (const oClient of ctx.state.odataClients) {
          try {
            oClient.destroy();
          } catch (e) {
            Lib.logError("Component: destroying an OData client failed", e);
          }
        }

        // The scroll cache: ScrollFocus keeps the DOM node and the control
        // of the last scroll gesture until the NEXT roundtrip releases them,
        // and there is none after an exit.
        ScrollFocus.reset(ctx);
      },

      // Restart the app in place - the Restart of the fatal-error overlay
      // (ctx.restart, core/ErrorView.js). A page reload reloaded the host,
      // and took everything the user had there with it. The app that ran
      // ends as it does on exit( ), MAIN goes with it,
      // every field of the app is back at its default (Context.resetApp),
      // and the App controller starts over: new View1 controllers and the
      // first roundtrip, with the component data the component was created
      // with - the app it names starts fresh, in a new backend session.
      _restartApp() {
        const ctx = this.ctx;
        if (!ctx?.alive) return;
        this._endApp();
        // the page a plain swap replaced and has not destroyed yet (it
        // waits for the new page's rendering, actions/Slots
        // leaveOnceRendered) goes first - as the next MAIN display runs it
        // first thing. Context.resetApp nulls the field below, and a page
        // that was only removeAllPages()'d kept its exits (cc/Websocket)
        // from ever running
        ctx.state.mainLeaving?.();
        ViewSlots.destroy(ctx, "MAIN");
        Context.resetApp(ctx);
        this.getRootControl()?.getController?.()?.startApp();
      },
    });
    return Env.ownClass(Component);
  },
);
