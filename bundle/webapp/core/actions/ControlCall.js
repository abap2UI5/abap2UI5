sap.ui.define(
  [
    "sap/m/MessageBox",
    "sap/ui/core/BusyIndicator",
    "sap/ui/core/Popup",
    "z2ui5/core/Lib",
    "z2ui5/core/Env",
    "z2ui5/core/ViewSlots",
    "z2ui5/core/ScrollFocus",
  ],
  (MessageBox, BusyIndicator, CorePopup, Lib, Env, ViewSlots, ScrollFocus) => {
    "use strict";

    // sap/m/MessageToast is required LAZILY instead of being listed as a
    // dependency: its module factory captures
    // DataType.getType("sap.ui.core.Popup.Dock") in a closure at load time,
    // and sibling dependencies carry no execution-order guarantee - when the
    // toast factory ran before Popup's, the captured type stayed broken for
    // the whole session and every toast logged '"center bottom" is not of
    // type "sap.ui.core.Popup.Dock"' (even for valid values). This require
    // runs while THIS factory executes, i.e. strictly after sap/ui/core/Popup
    // (a hard dependency above) has loaded, so the capture always works.
    let MessageToast;
    sap.ui.require(["sap/m/MessageToast"], (MT) => {
      MessageToast = MT;
    });

    // ------------------------------------------------------------------
    // The generic, whitelisted call surface of the action protocol:
    // CONTROL_GLOBAL / CONTROL_BY_ID call a method on a global object or a
    // control resolved by id - each detailed at its own section below. Its
    // third member, BINDING_CALL (a declarative filter/sorter on an
    // aggregation binding), lives in core/actions/BindingCall.js.
    // ------------------------------------------------------------------

    // ------------------------------------------------------------------
    // MESSAGE_TOAST / MESSAGE_BOX display hooks (moved here from the former
    // core/Messages.js). The options arrive as a plain object already
    // carrying the UI5 option names (duration, my, actions, ...): the backend
    // sends only what the app actually set and normalizes everything it can
    // decide on its own, so there is no mapping layer and no mirrored UI5
    // default here. What is left are the three things only the client can do
    // - turn an ONCLOSE event name into a callback that round-trips through
    // the controller's eB(), sanitize the message box details, and resolve a
    // control id to the live element dependentOn needs.
    // ------------------------------------------------------------------

    // `class` is not a MessageToast option: a toast carries no id, so the
    // classes go onto the DOM node of the newest toast (several can be open at
    // once). The element may not exist right after show(), so retry once on the
    // next animation frame.
    function applyToastClass(sClass) {
      const classes = sClass.trim().split(/\s+/).filter(Boolean);
      if (!classes.length) return;
      const apply = () => {
        const toasts = document.querySelectorAll(".sapMMessageToast");
        const toastEl = toasts[toasts.length - 1];
        if (toastEl) toastEl.classList.add(...classes);
        return Boolean(toastEl);
      };
      if (!apply()) requestAnimationFrame(apply);
    }

    // The event a toast's or a box's close sends, naming the app that showed
    // it - the one answering now. The callback runs on the MAIN controller,
    // and MAIN is the caller's while a popup app answers: eB asks the app of
    // the slot unless the event names its own (ViewSlots.foreignApp), and
    // the popup app's "Delete?" would be taken for the caller's and not sent.
    function answerEvent(oController, sEvent) {
      const app = oController?.ctx?.state.oResponse?.APP;
      return app ? [sEvent, { app }] : [sEvent];
    }

    // The close callback of a toast or a box fires when the USER is done -
    // any time, also while another roundtrip is in flight; it goes through
    // Lib.dispatchWhenIdle, which waits for that roundtrip instead of
    // meeting the busy guard.
    function showToast(sText, mOptions, oController) {
      const o = { ...(mOptions || {}) };
      const sClass = o.class;
      delete o.class;
      if (o.onClose) {
        const sEvent = o.onClose;
        // A toast closes on its own, seconds after the roundtrip that showed
        // it: an app reset or an FLP re-launch in between leaves this
        // callback pointing at a dead controller, whose eB( ) would round-
        // trip the old session's event into the app that replaced it. Same
        // guard the timer tick and the SET_FOCUS retry carry.
        // ... and the answer names the app that showed the toast: eB holds it
        // against the app answering (ViewSlots.foreignApp)
        const aEvent = answerEvent(oController, sEvent);
        o.onClose = () => Lib.dispatchWhenIdle(oController, [aEvent]);
      }
      // MessageToast is always resolved here: the only caller is the
      // MESSAGE_TOAST.display hook, and evControlCall refuses the call with
      // "not available" BEFORE the hook runs when MESSAGE_TOAST.get( ) - the
      // same module variable - is still unset. A lazy-require fallback used
      // to sit here for exactly that case and was unreachable behind that
      // guard; deferring a toast until the module lands would have to skip
      // the guard for display targets, not add a branch here
      // no option set -> a plain show(), so UI5 owns every default
      if (Object.keys(o).length) MessageToast.show(sText, o);
      else MessageToast.show(sText);
      if (sClass) applyToastClass(sClass);
    }

    // A message box whose details this module expands needs an id to be found
    // by afterwards. MessageBox has no `id` option in the ABAP signature, so
    // one is never sent from an app - but the check stays, because an id we
    // overwrote would take the app's box out of its own reach.
    let iBoxNo = 0;

    // sap.m.MessageBox renders `details` as a VBox of
    // [ message, "Show details" link, FormattedText(visible=false) ] and there
    // is no option that opens it - the link's press handler is the only thing
    // that sets the FormattedText visible. abap2UI5 shows the details
    // straight away instead: what message_box_display( ) renders out of a
    // table, a structure or a tree IS the message, and a rendering behind a
    // link the user has to find first is not shown at all.
    //
    // The text is set here as well, not only the visibility. 1.71 put the
    // details into the FormattedText when it built the box; from 1.120 on
    // (_getDetailsLayout, still so in 1.144) the FormattedText is created
    // EMPTY and the press handler is what fills it - so showing it without
    // the text showed nothing, and hiding the link took away the one way to
    // get at it (the protocol's frontend suite, portable.box-details, found
    // it; the message-box-details e2e spec now holds it on both releases).
    // The details travel as a string - sanitizeMessageDetails returns one -
    // and MessageBox's own formatting of a string is the identity, so the
    // text set here is the text the press handler would have set. Firing the
    // press instead would also run its focus handling, against a dialog that
    // is not rendered yet; the aria label it adds is added here.
    //
    // Every call here is a public control API (getContent/getItems/setVisible
    // /isA/getHtmlText/setHtmlText/addAriaLabelledBy) over controls
    // MessageBox built one statement earlier, and every step is guarded: a
    // release that lays the box out differently leaves the details collapsed
    // - the behaviour before this - rather than throwing.
    function expandBoxDetails(sDialogId, sDetails) {
      const oDialog = Env.getElementById(sDialogId);
      const oLayout = oDialog?.getContent?.()[0];
      if (!oLayout?.getItems) return;
      for (const oItem of oLayout.getItems()) {
        if (!oItem?.isA) continue;
        // the details themselves - filled when the release left them empty,
        // labelled and shown. The message is a sap.m.Text (showBox always
        // passes a string), so the details are the one FormattedText here
        if (oItem.isA("sap.m.FormattedText")) {
          if (!oItem.getHtmlText()) oItem.setHtmlText(sDetails);
          oDialog.addAriaLabelledBy?.(oItem);
          oItem.setVisible(true);
        }
        // ... and the link that would have revealed them has nothing left to
        // do, so it does not stand under the text as a dead "Show details"
        else if (oItem.isA("sap.m.Link")) oItem.setVisible(false);
      }
    }

    // MessageBox hands the title and every action text to its Dialog and
    // Buttons as SETTINGS, and a string setting is read as binding syntax
    // (the page boots with bindingSyntax="complex"): "Total {net}" came out
    // empty, "Price {net" threw and the box never opened. The text and the
    // details go through setters and need nothing. Backslash first - the
    // parser unescapes \\, \{ and \}.
    const escapeSetting = (v) =>
      typeof v === "string" ? v.replace(/[\\{}]/g, (c) => `\\${c}`) : v;

    function showBox(sType, sText, mOptions, oController) {
      const o = { ...(mOptions || {}) };
      if (o.title !== undefined) o.title = escapeSetting(o.title);
      // the action a button reports back is the string it was given - so
      // the escaped spelling is mapped back before it reaches the backend,
      // which compares it to the action it sent
      const actionOf = new Map();
      if (Array.isArray(o.actions)) {
        o.actions = o.actions.map((a) => {
          const escaped = escapeSetting(a);
          if (escaped !== a) actionOf.set(escaped, a);
          return escaped;
        });
        for (const key of ["emphasizedAction", "initialFocus"]) {
          if (typeof o[key] === "string") o[key] = escapeSetting(o[key]);
        }
      }
      if (o.onClose) {
        // the pressed action must ride OUTSIDE the event array: eB treats
        // args[0] as the event array (name + flags) and Server.roundtrip
        // shifts the WHOLE array away, so anything placed inside it never
        // reaches T_EVENT_ARG - the action then has to be the first
        // positional argument
        const aEvent = answerEvent(oController, o.onClose);
        // ... and the same liveness guard showToast carries: a message box
        // waits for a user, so the app it belongs to may well be gone by the
        // time an action is pressed.
        o.onClose = (sAction) =>
          Lib.dispatchWhenIdle(oController, [
            aEvent,
            actionOf.get(sAction) ?? sAction,
          ]);
      }
      if (o.details) {
        o.details = Lib.sanitizeMessageDetails(o.details);
        if (!o.id) o.id = `z2ui5MessageBox${++iBoxNo}`;
      }
      if (o.dependentOn) {
        // dependentOn (UI5 >= 1.124) ties the message box to an element's
        // lifecycle - the backend sends the control id, resolved here. A
        // missing/unresolvable id drops the option instead of passing a
        // string UI5 would choke on.
        const oDependentOn = ViewSlots.resolveById(
          oController?.ctx,
          o.dependentOn,
        );
        if (oDependentOn) o.dependentOn = oDependentOn;
        else delete o.dependentOn;
      }
      // The backend lowercases the type, but an app can still spell one that
      // is no MessageBox display method at all. Restrict the lookup to
      // functions (MessageBox also carries enum objects like Action and Icon)
      // and never drop a requested message box silently: fall back to show().
      let showFn = MessageBox[sType];
      if (typeof showFn !== "function") {
        Lib.logError(
          `ControlCall: unknown message box type '${sType}', shown via show()`,
        );
        showFn = MessageBox.show;
      }
      // no option set -> the bare per-method call, so UI5 owns every default
      if (Object.keys(o).length) showFn(sText, o);
      else showFn(sText);

      // after show( ): the dialog and its content exist from here on -
      // MessageBox builds both synchronously and only the opening animation
      // is deferred
      if (o.details) expandBoxDetails(o.id, o.details);
    }

    // ------------------------------------------------------------------
    // CONTROL_GLOBAL / CONTROL_BY_ID: call a whitelisted method on a
    // control (by id) or a global object. The whitelist is the safety
    // boundary; each entry lists the kind of every positional argument so
    // string payloads are cast/resolved (never "call anything with
    // anything"). Scope: imperative methods that have no binding equivalent.
    // NavContainer navigation (NAV_CONTAINER_TO and the NEST/NEST2/POPUP/
    // POPOVER variants) is dispatched here too: the backend routes those
    // events through the generic CONTROL_BY_ID path (method "to", the
    // slot passed as the view), handled by evControlCallById below.
    // ------------------------------------------------------------------

    // control method -> kinds of its positional args. Args beyond the
    // declared kinds are dropped; trailing args the caller did not send are
    // not passed at all (so `open()` stays a true no-arg call).
    // This table and the two whitelists below are prototype-less - see the
    // Object.setPrototypeOf right after each one. They are indexed with a name
    // that comes off the wire, and a plain object answers for every key
    // Object.prototype has: with a method named "constructor" the
    // CONTROL_METHODS lookup below returned a truthy value, skipped
    // isSafeControlMethod( ) entirely and then invoked
    // control["constructor"](...); BINDING_METHODS["toString"] silently ran
    // Object.prototype.toString instead of logging "method not allowed".
    // Not a security boundary by this module's own model - the backend is
    // trusted - but it defeated the deny-list and turned a malformed payload
    // into a silent wrong call rather than the log line that says what
    // happened.
    const CONTROL_METHODS = {
      // `pageId`, NOT `controlId`: the three containers that own a `to( )`
      // disagree about what the first argument may be. sap.m.NavContainer
      // normalises a Control to its id on its own first line, but
      // sap.f.FlexibleColumnLayout.to and sap.m.SplitContainer.to PROBE the
      // columns with `getPage( sPageId )`, which compares `aPages[i].getId()
      // == pageId` - a Control never equals an id string, so every probe
      // misses and the trailing `else` navigates the LAST column instead of
      // the one that owns the page. Measured on samples-controls app 578,
      // whose begin column never moved. Handing over the RESOLVED control's
      // id serves all three: NavContainer would compute exactly that id
      // itself, and the two probing containers finally match.
      to: ["pageId", "string"], // target page + optional transitionName
      back: [],
      // Same `pageId` kind as `to`, and MEASURED the same way (2026-08-27,
      // samples-controls app 101 on the live Node backend). Unlike `to`,
      // sap.m.NavContainer.backToPage does NOT rescue a raw id:
      // `_backTo` normalises only a Control (`if (sRequestedPageId instanceof
      // Control) sRequestedPageId = sRequestedPageId.getId()`), then hands the
      // value to `_findClosestPreviousPageInfo`, which walks `_pageStack` and
      // compares `info.id === sRequestedPreviousPageId` - strict, no prefixing.
      // Every `_pageStack` entry was pushed as `page.getId()`, so it carries
      // the view prefix the backend never sees. The unlisted-method path used
      // to hand over the raw ABAP literal, which therefore matched nothing:
      // UI5 logged "Cannot navigate backToPage('wizardContentPage') because
      // target page was not found among the previous pages." and `_backTo`
      // returned without navigating - a SILENT miss, the review page stayed up
      // and app 101's four "Edit" links and its Cancel/Submit legs did nothing.
      // Resolving to `mainView--wizardContentPage` navigates.
      backToPage: ["pageId"],
      // sap.m.SplitApp/SplitContainer: show a detail / master page. The
      // transition name is their second argument as it is `to`'s - declared
      // with one kind, castArgs cut a "flip" or "slide" off unseen
      toDetail: ["controlId", "string"],
      toMaster: ["controlId", "string"],
      backDetail: [], // sap.m.SplitApp/SplitContainer: back in the detail stack
      backMaster: [], // sap.m.SplitApp/SplitContainer: back in the master stack
      setMode: ["string"], // sap.m.SplitApp/SplitContainer: SplitAppMode
      navigateBack: [], // sap.m.QuickView/QuickViewCard: navigate one page back
      focus: [],
      scrollToIndex: ["int"],
      scrollTo: ["int", "int"],
      open: ["string"], // optional page key (ViewSettingsDialog); PDFViewer/Dialog ignore it
      close: [],
      setExpanded: ["bool"],
      discardProgress: ["controlId"],
      setNextStep: ["controlId"],
      setCurrentStep: ["controlId"], // Wizard: force the wizard onto a step
      goToStep: ["controlId", "bool"], // Wizard: target step + focus flag
      openBy: ["anchor"], // DatePicker/TimePicker/Menu/MessagePopover... anchored open
      toggleBy: ["anchor"], // sap.m.Menu/MessagePopover: open anchored if closed, close if open
      setActivePage: ["controlId"], // sap.m.Carousel
      expandToLevel: ["int"], // sap.m.Tree / sap.ui.table.TreeTable: expand to N levels
      collapseAll: [], // sap.m.Tree / sap.ui.table.TreeTable: collapse every node
      expandSelected: [], // NOT a UI5 method: expand the tree's selected nodes
      collapseSelected: [], // NOT a UI5 method: collapse the tree's selected nodes
      setHiddenInPopin: ["object"], // sap.m.Table: hide columns by importance (JSON array of Priority keys)
      setSticky: ["object"], // sap.m.ListBase/sap.m.Table: JSON array of sap.m.Sticky keys
      setSelectedSection: ["controlIdOrNull"], // sap.uxap.ObjectPageLayout: an EMPTY argument clears the association
      setSelectedItem: ["controlIdOrNull"], // sap.m.List/sap.m.Select/...: an EMPTY argument clears the selection
      setP13nData: ["object"], // sap.m.p13n.*Panel: JSON array of the panel's items

      // sap.m.Button badge bounds. The `int` kind is load-bearing, not
      // decoration: both setters compare the incoming value against the
      // STORED bound (`iMax >= this._badgeMinValue`), so an undeclared
      // numeric string makes the second comparison a STRING comparison -
      // "50" >= "9" is false - and the setter drops the value into an `else`
      // whose only effect is a Log.warning. min 9 / max 50 is the smallest
      // pair that breaks (samples-controls app 249 drives both).
      setBadgeMinValue: ["int"], // below this value the badge stays hidden
      setBadgeMaxValue: ["int"], // above this value the badge reads "999+"

      css: ["string", "string"], // NOT a UI5 method: set one CSS property on the control's own DOM node
      enablePostButton: ["bool"], // sap.m.FeedInput: toggle the Post button independent of `enabled`
      addStyleClass: ["string"], // sap.ui.core.Control: add a CSS style class
      removeStyleClass: ["string"], // sap.ui.core.Control: remove a CSS style class
      toggleStyleClass: ["string"], // sap.ui.core.Control: toggle a CSS style class
      setAsyncURLHandler: ["string"], // sap.m.MessagePopover: name of a URL_POLICY below
    };
    // Prototype-less, but written as a plain literal on purpose: the
    // abap2UI5 linter mirrors this set and finds it by the exact source text
    // `const CONTROL_METHODS = {` in the embedded carrier (its
    // scripts/check-upstream.mjs). Wrapping the literal in a call made that
    // lookup miss, and the mirror check degraded to "SKIPPED, not verified" -
    // a cross-repository check that stops checking without failing. Same
    // effect, marker intact.
    Object.setPrototypeOf(CONTROL_METHODS, null);

    // sap.m.MessagePopover.setAsyncURLHandler expects a live JS callback that
    // resolves a promise per message link - a shape no backend payload can
    // carry, and one round-trip per link would be the wrong ergonomics anyway.
    // The backend names one of these built-in policies instead, so the
    // link-gating stays declarative data on the wire (see rule "the frontend is
    // a thin, data-driven executor").
    const URL_POLICIES = {
      ALLOW_ALL: () => true,
      // the sap.m MessagePopover demo case: in-app links (#/x, /path, ?q=) may
      // be followed, anything that leaves the app (http:, mailto:, //host) is
      // disabled in the popover.
      RELATIVE_ONLY: (url) => !isAbsoluteUrl(url),
      DENY_ALL: () => false,
    };

    // CONTROL_METHODS.css writes ONE declaration onto the control's own DOM
    // node. It exists for the case where a control has no property for the
    // value at all - sap.m.Page has no `width`, so a sample that resizes its
    // container (a Slider driving `byId(...).$().width(v + "%")`) has nothing
    // to bind and no method to call. Where the target DOES have the property,
    // a bound property stays the correct path (rule "prefer a bindable
    // property"); this is the residue, not a general styling API.
    //
    // The property name is checked against this list so the wire stays a
    // narrow, declarative contract instead of "write anything anywhere"; the
    // value goes through CSSOM setProperty, which drops an invalid declaration
    // (a smuggled second declaration never parses).
    const CSS_PROPERTIES = [
      "width",
      "min-width",
      "max-width",
      "height",
      "min-height",
      "max-height",
      "color",
      "background-color",
      "font-size",
      "opacity",
    ];

    // Whether the link leaves the app, asked of the URL PARSER, not of the
    // spelling: resolved against a placeholder origin, an in-app link (#/x,
    // /path, ?q=) keeps it, and anything that leaves - a scheme, //host -
    // does not. A pattern on the raw string let through what the browser
    // reads differently: "/\\evil.com" and "\\\\evil.com" are //evil.com to
    // it, a leading control character or a line break inside "java
    // script:" is dropped before the scheme is read. Unparseable counts as
    // leaving.
    const URL_PROBE_BASE = new URL("https://z2ui5.invalid/");
    function isAbsoluteUrl(url) {
      try {
        return (
          new URL(String(url ?? ""), URL_PROBE_BASE).origin !==
          URL_PROBE_BASE.origin
        );
      } catch {
        return true;
      }
    }

    // A method LISTED above carries explicit arg kinds (and some, like openBy/
    // toggleBy, get special handling). A method NOT listed is still callable as
    // long as it is a public control method that is not framework-hostile - so
    // ordinary setters/toggles (setVisible, enablePostButton, setLayout, ...) work
    // without enumerating each one here. The denylist protects abap2UI5's own
    // invariants: nothing that frees or reparents a tracked control, swaps the
    // model/binding out from under the framework, tampers with event handlers, or
    // drives the render lifecycle by hand. (The backend is the trusted driver, so
    // this is a footgun guard, not a security boundary - and control[method] is
    // still checked to be a function before the call, so a typo just no-ops.)
    // Named setters/mutators (setVisible, addItem, removeItem, ...) stay
    // allowed - they are the API the backend legitimately drives. Denied are
    // the framework-hostile methods: teardown/reparenting/duplication (destroy,
    // exit, setParent, addDependent, placeAt, clone, applySettings),
    // model/binding swaps (setModel,
    // setBinding*, bind*/unbind*), event-handler tampering (attach*/detach*,
    // fireEvent), the render lifecycle (rerender, invalidate) and the GENERIC
    // reflection mutators (setAggregation/addAggregation/insertAggregation/
    // removeAggregation/removeAllAggregation and their Association twins),
    // which take the member NAME as an argument and reparent tracked controls
    // behind the framework's back.
    // Two lists, because the two halves need different matching. A generic
    // reflection mutator has ONE spelling, so it is denied by EXACT name -
    // matching it by prefix would swallow the named per-aggregation methods
    // that share those first characters (removeAllSelectedDates,
    // removeAllItems, destroySpecialDates, ...), which are exactly the API
    // this allowlist is meant to offer: they detach or destroy children the
    // control itself owns - the same footprint the already-allowed removeItem
    // has - and carry no invariant beyond it. The other half is hostile in
    // every spelling (bindProperty as much as bind), so it stays a PREFIX.
    // Built from lists (not one long literal) so no single source line is too
    // long once embedded into the ABAP string constant (trans2abap.js caps
    // generated lines at 255 chars).
    const CONTROL_METHOD_DENY_EXACT = [
      "destroy",
      "exit",
      // the rest of the lifecycle UI5 calls itself: a second init( ) builds
      // a control's inner controls again (a duplicate id, or the state it
      // holds reset), the rendering hooks run against a DOM that did not
      // just render
      "init",
      "onBeforeRendering",
      "onAfterRendering",
      "fireEvent",
      "clone",
      "applySettings",
      "setAggregation",
      "addAggregation",
      "insertAggregation",
      "removeAggregation",
      "removeAllAggregation",
      "destroyAggregation",
      "setAssociation",
      "addAssociation",
      "removeAssociation",
      "removeAllAssociation",
    ];

    const CONTROL_METHOD_DENY_PREFIXES = [
      "_",
      "bind",
      "unbind",
      "attach",
      "detach",
      "addDependent",
      "placeAt",
      "rerender",
      "invalidate",
      "setModel",
      "setBinding", // covers setBindingContext
      "setParent",
    ];

    const CONTROL_METHOD_DENY = new RegExp(
      "^(" + CONTROL_METHOD_DENY_PREFIXES.join("|") + ")",
    );

    const CONTROL_METHOD_DENY_SET = new Set(CONTROL_METHOD_DENY_EXACT);

    function isSafeControlMethod(method) {
      return (
        typeof method === "string" &&
        method.length > 0 &&
        !CONTROL_METHOD_DENY_SET.has(method) &&
        !CONTROL_METHOD_DENY.test(method)
      );
    }

    // global object -> lazy getter + its allowed methods (with arg kinds).
    const GLOBAL_TARGETS = {
      // The two message targets carry a `display` hook: the call is routed
      // through the local showToast/showBox instead of straight at the
      // global, so the option
      // handling client->message_toast_display( ) / message_box_display( )
      // relies on - an ONCLOSE event name turned into an eB() round-trip, the
      // details sanitizing, dependentOn, the toast style class - lives in one
      // place. A bare app call simply arrives without options.
      MESSAGE_TOAST: {
        get: () => MessageToast,
        methods: { show: ["string"] },
        display: (oController, method, aArgs, mOptions) =>
          showToast(aArgs[0], mOptions, oController),
      },
      MESSAGE_BOX: {
        get: () => MessageBox,
        // the method IS the box type - showBox itself falls back to show()
        // for a type this UI5 version does not carry
        methods: {
          show: ["string"],
          alert: ["string"],
          confirm: ["string"],
          information: ["string"],
          warning: ["string"],
          error: ["string"],
          success: ["string"],
        },
        display: (oController, method, aArgs, mOptions) =>
          showBox(method, aArgs[0], mOptions, oController),
      },
      // Not a UI5 global but the framework's own view-slot registry: the
      // slots (MAIN, NEST, NEST2, POPUP, POPOVER). A RESPONSE opens, fills
      // and tears them down through its VIEWS section, which View1 applies
      // itself (_applyViews) - what reaches this target is a view's own
      // roundtrip-free close, .eF('CONTROL_GLOBAL','VIEW_SLOTS','destroy',
      // 'POPUP') (cs_event-popup_close / popover_close), and nothing else:
      // `display` and `updateModel` were whitelisted here while the views
      // and the model push travelled as an action list (until protocol 3)
      // and had no writer left - a view wire could still have named them.
      // The hook exists for the first argument: ViewSlots.destroy takes the
      // component's context, which no argument kind produces.
      VIEW_SLOTS: {
        get: () => ViewSlots,
        methods: { destroy: ["string"] },
        display: (oController, method, aArgs) =>
          ViewSlots.destroy(oController?.ctx, aArgs[0]),
      },
      // Routed through Lib.showBusy / hideBusy, never at the global itself:
      // on a host's page (state.ownsPage false, embedded) the global
      // BusyIndicator blocks the HOST's whole page, and its hide( ) took down
      // an indicator the host had raised for its own work. The pair puts the
      // overlay on the component's own area there and asks the global only
      // on a page the component owns - the same split the roundtrip's busy
      // state takes. The delay as BusyIndicator.show reads it: none given
      // (or not a number) leaves UI5's default.
      BUSY_INDICATOR: {
        get: () => BusyIndicator,
        methods: { show: ["int"], hide: [] },
        display: (oController, method, aArgs) => {
          if (method === "hide") {
            Lib.hideBusy(oController?.ctx);
            return;
          }
          const delay = aArgs.length ? Number(aArgs[0]) : undefined;
          Lib.showBusy(
            oController?.ctx,
            Number.isFinite(delay) ? delay : undefined,
          );
        },
      },
      // A UI5 icon collection outside the default SAP-icons font - sap.tnt's
      // SAP-icons-TNT is the common one - resolves only once something has
      // called IconPool.registerFont({ fontFamily, fontURI }). In a normal UI5
      // app that call sits in the Component's init. An abap2UI5 app has no
      // Component of its own, and IconPool is a module-level SINGLETON rather
      // than a control, so CONTROL_BY_ID cannot address it and no global target
      // reached it: a sap-icon://SAP-icons-TNT/... URI rendered no glyph at
      // all, silently (samples-controls app 350).
      //
      // Two positional arguments rather than the config object UI5 takes,
      // because that is what a t_arg can carry; the hook assembles it.
      ICON_POOL: {
        get: () => sap.ui.require("sap/ui/core/IconPool"),
        methods: { registerFont: ["string", "string"] },
        // the resolved global rides along as the hook's last argument (see
        // evControlCall) - registerIconFont needs the module itself
        display: (oController, method, aArgs, mOptions, oIconPool) =>
          registerIconFont(oIconPool, aArgs[0], aArgs[1]),
      },
      // sap/ui/core/Theming only exists since UI5 1.118, so it must NOT be a
      // hard dependency (it 404s on 1.71 and kills the whole component load).
      // Env.getThemingModule is the shared lazy probe: on modern UI5 the
      // core has the module loaded, on 1.71 it answers null and the
      // dispatch reports "not available".
      THEMING: {
        get: () => Env.getThemingModule(),
        methods: { setTheme: ["string"] },
      },
      // sap/ui/core/Popup is a HARD dependency of this module on purpose:
      // loading it registers the Popup.Dock enum with the DataType registry,
      // which MessageToast's dock validation needs - and MessageToast itself
      // is required lazily (see the module top) so its factory can only run
      // AFTER Popup's, capturing a working Dock type. The module exists on
      // every supported release; only setWithinArea is @since 1.89, and the
      // "not available" guard below covers that.
      POPUP: {
        get: () => CorePopup,
        methods: { setWithinArea: ["within"] },
      },
      // sap/ui/core/InvisibleMessage is @since 1.78 and is a SINGLETON: it
      // renders nothing, so it has no id CONTROL_BY_ID could resolve - a
      // global target is the only way a backend-driven content change can be
      // announced to a screen reader. No define-dependency (1.71 would fail
      // the component load), and no synchronous probe either: nothing else
      // loads the module, so sap.ui.require( id ) answered undefined on
      // every release and the call always logged "not available". It is
      // loaded HERE, asynchronously, at the call (announceInvisible) - on
      // 1.71 that load fails and is logged, never thrown. `get` therefore
      // only says "dispatchable"; the display hook is the executor.
      // announce(sText, sMode) with sMode Polite (default) | Assertive.
      INVISIBLE_MESSAGE: {
        get: () => true,
        methods: { announce: ["string", "string"] },
        display: (oController, method, aArgs) =>
          announceInvisible(oController, method, aArgs),
      },
      // sap/base/i18n/Formatting (@since 1.120) carries the global formatting
      // configuration. Custom currencies are the case an app cannot express
      // otherwise: the digit count of a currency code is neither a control
      // property nor something a per-binding formatter can register for the
      // standard sap.ui.model.type.Currency. The payload is a JSON object -
      // data the backend owns anyway. Lazy-require like THEMING.
      // The two are NOT interchangeable and the difference is silent: set
      // REPLACES the whole registration, add MERGES codes into it. An app
      // that registers currencies as it loads more data and reaches for
      // `set` drops the ones it registered before - and the symptom is a
      // wrong digit count in a table, never an error.
      // Both names are the module's own and were WRONG here until 2026-08-23:
      // the target read `sap/ui/core/Formatting`, which is not a module in any
      // UI5 release (Core.js loads the base one), so the require returned
      // undefined and every call logged "not available" and did nothing; and
      // the second method was spelled `addCustomCurrency`, which the module
      // does not have either - it is addCustomCurrencies, taking the same map
      // as set. Found through samples-controls app 196.
      FORMATTING: {
        get: () => sap.ui.require("sap/base/i18n/Formatting"),
        methods: {
          setCustomCurrencies: ["object"], // REPLACES: { CODE: { digits: n }, ... }
          addCustomCurrencies: ["object"], // MERGES: same shape, keeps the rest
        },
      },
    };
    // Prototype-less, but written as a plain literal on purpose: the
    // abap2UI5 linter mirrors this set and finds it by the exact source text
    // `const GLOBAL_TARGETS = {` in the embedded carrier (its
    // scripts/check-upstream.mjs). Wrapping the literal in a call made that
    // lookup miss, and the mirror check degraded to "SKIPPED, not verified" -
    // a cross-repository check that stops checking without failing. Same
    // effect, marker intact.
    Object.setPrototypeOf(GLOBAL_TARGETS, null);

    // Cast one raw string argument to the kind the whitelist declared.
    // `view` (optional) is the slot the owning control was resolved in, so a
    // controlId argument resolves against the same view first - this keeps
    // slot-local ids unambiguous (e.g. a NavContainer navigating to one of
    // its own pages) before falling back to the global lookup. `ctx` is the
    // calling controller's context (core/Context.js), whose slots the ids
    // resolve in; it rides LAST so the kinds that need no control (the
    // boolean cast BindingCall borrows) are called without one.
    // A control CLONED from an aggregation template has no id the backend can
    // spell. UI5 mints it as `<templateId>-<parentId>-<index>` - deterministic,
    // but the parent id carries the VIEW PREFIX the framework assigns at
    // runtime (`v1--tpl-v1--car-0`), which the backend never sees. So an
    // aggregation item is addressed positionally instead:
    //
    //     "<controlId>/<aggregation>/<index>"     e.g. "carousel/pages/2"
    //
    // resolved here, on the client, where both the prefix and the aggregation
    // are known. This is the equivalent of the UI5 controller idiom
    // `oCarousel.setActivePage(oCarousel.getPages()[i])`, which no id-based
    // call can express. A plain id (no slashes) resolves exactly as before.
    const AGG_ITEM = /^([^/]+)\/([A-Za-z_][\w]*)\/(\d+)$/;

    function resolveControl(raw, view, ctx) {
      const byId = (id) =>
        (view && ViewSlots.byId(ctx, view.toUpperCase(), id)) ||
        ViewSlots.resolveById(ctx, id);

      const m = AGG_ITEM.exec(String(raw ?? ""));
      if (!m) return byId(raw);

      const owner = byId(m[1]);
      if (!owner || typeof owner.getAggregation !== "function") {
        Lib.logError(`aggregation item '${raw}': no control '${m[1]}'`);
        return null;
      }
      const items = owner.getAggregation(m[2]);
      if (!Array.isArray(items)) {
        Lib.logError(
          `aggregation item '${raw}': '${m[2]}' is no multiple aggregation of ${m[1]}`,
        );
        return null;
      }
      const item = items[Number(m[3])];
      if (!item) {
        // out of range is not an error the app can see otherwise - the method
        // would silently receive undefined and do nothing
        Lib.logError(
          `aggregation item '${raw}': ${m[2]} has ${items.length} item(s)`,
        );
        return null;
      }
      return item;
    }

    // The "empty means null" contract shared by the `controlIdOrNull` and
    // `within` kinds: an EMPTY argument is the app CLEARING the association /
    // the within-area, so it has to arrive as an explicit null - and a
    // non-empty id that resolves to nothing is null too, never `undefined`,
    // which some UI5 setters read as "no argument given" instead of "clear".
    function resolveControlOrNull(raw, view, ctx) {
      if (raw === "" || raw === undefined || raw === null) return null;
      return resolveControl(raw, view, ctx) || null;
    }

    // A text argument as text. The backend embeds every argument that parses
    // as a JSON object or array (srv_event get_event_client_ajson) without
    // knowing what it is for, so a text like `["A"]` or `{"a":1}` arrives
    // parsed: UI5 then cast it to a string itself and the field showed "A"
    // or "[object Object]". Written back as JSON text, as CLIPBOARD_COPY
    // does. Only an array or a plain object - a Date or a control an
    // expression of a view wire hands over stays what it is.
    function textArg(raw) {
      if (raw === null || typeof raw !== "object") return raw;
      const proto = Object.getPrototypeOf(raw);
      const isData =
        Array.isArray(raw) ||
        proto === null ||
        Object.getPrototypeOf(proto) === null;
      return isData ? JSON.stringify(raw) : raw;
    }

    function castArg(kind, raw, view, ctx) {
      switch (kind) {
        case "string":
          return textArg(raw);
        case "int":
          return Number(raw);
        case "bool":
          return raw === "true" || raw === "X" || raw === true;
        case "controlId":
          return resolveControl(raw, view, ctx);
        case "pageId": {
          // Like `controlId`, but hands the container the resolved control's
          // ID rather than the control. Only for methods whose UI5 signature
          // is a page ID and which do NOT normalise a Control themselves -
          // see the `to` entry in CONTROL_METHODS for the measurement. The
          // resolution step is what makes this safe: the rendered id carries
          // the view prefix the backend never sees, so passing the raw ABAP
          // literal instead would break every existing navigation.
          const page = resolveControl(raw, view, ctx);
          if (page && typeof page.getId === "function") return page.getId();
          // No control under that id. Today the container absorbs this
          // silently (it just navigates its last column and logs a UI5
          // warning nobody reads), so name it here; the raw value is still
          // handed over, which is the best effort an already-qualified id
          // needs and is never worse than the `undefined` this used to pass.
          Lib.logError(
            `CONTROL_CALL: no control '${raw}' for the page argument`,
          );
          return raw;
        }
        case "controlIdOrNull":
          // an ASSOCIATION cannot be data-bound, so clearing one
          // (setSelectedSection(null), setSelectedItem(null)) can only travel
          // as a method argument - and an EMPTY argument must arrive as null,
          // not as the `false` castArgAuto would infer. Same "empty means
          // null" contract as the `within` kind below, so both go through the
          // one helper.
          return resolveControlOrNull(raw, view, ctx);
        case "anchor":
          // anchor argument for openBy-style methods: resolve the control id
          // and hand over the CONTROL itself, not its DOM element. Every
          // sap.m openBy accepts a control, and MessagePopover.openBy
          // dereferences oControl.getParent() on its argument, so a bare DOM
          // element throws ("getParent is not a function") and the popup never
          // opens. DatePicker/TimePicker/Menu accept a control just as well,
          // so a control is the universally-correct anchor.
          return resolveControl(raw, view, ctx);
        case "within":
          // sap.ui.core.Popup.setWithinArea: a control id confines every popup
          // to that control, an EMPTY argument releases the restriction (the
          // popup is bounded by the window again). Popup.convertWithin()
          // accepts a sap.ui.core.Element and dereferences its DOM node when a
          // popup opens, so handing over the CONTROL - not its DOM element -
          // is what survives a re-render of the area in between.
          return resolveControlOrNull(raw, view, ctx);
        case "object":
          // the backend embeds an argument that starts with { or [ as real
          // JSON (get_event_client_ajson), so on that path the value arrives
          // already parsed; only the eF( ) string form of a view wire needs
          // parsing.
          if (raw && typeof raw === "object") return raw;
          try {
            return JSON.parse(raw);
          } catch {
            // not called at all (castArgs answers null): an empty object in
            // its place only made the method fail a second time, with a UI5
            // type error that named no argument - every "object" method
            // takes an array or a map whose content IS the call
            Lib.logError(
              `CONTROL_CALL: malformed object argument '${raw}' - not called`,
            );
            return MALFORMED;
          }
        default:
          return raw;
      }
    }

    // Infer the type of an argument for a method with no declared kinds (the
    // generalized-allowlist path). abap2UI5 sends booleans as the ABAP tokens
    // 'X'/space, so recognize those; everything else passes through as a string
    // (UI5 coerces numeric strings for index/number setters). A method that needs
    // a literal 'X'/'true'/'false' string or a JSON object must be declared in
    // CONTROL_METHODS with an explicit kind, which overrides this inference.
    function castArgAuto(raw) {
      if (raw === "X" || raw === "true") return true;
      if (raw === "" || raw === " " || raw === "false") return false;
      return raw;
    }

    // The one case where inference is provably wrong: a string-typed property.
    // castArgAuto has to map ""/" " to false - that is how an ABAP boolean
    // travels - which leaves the EMPTY STRING with no spelling at all, so every
    // string setter on the unlisted path can be given any value except "".
    // UI5 then hides the failure instead of reporting it: validateProperty does
    // not reject a boolean for a string property, it casts implicitly
    // (`oValue = "" + oValue`), so setText("") arrives as setText(false) and
    // renders the four characters "false" - no error, no warning, and a
    // screenshot that reads like a typo rather than a type bug.
    //
    // The control and the method are both known here, so UI5's own declaration
    // can settle it instead of a guess: for a setXxx whose property is a
    // string - declared `string` OR a string-derived type - pass the raw
    // value through untouched. Everything else keeps the inference, so the
    // "X"/space boolean contract is untouched.
    //
    // The PRIMITIVE type decides, not the declared name: ManagedObject
    // coerces a boolean to text only for the type named exactly "string"
    // (validateProperty), every derived type - sap.ui.core.CSSSize, URI,
    // ID, CSSColor - is validated as it is. So `setWidth("")` inferred to
    // `false` threw '"false" is of type boolean, expected sap.ui.core.CSSSize',
    // and `setSrc("")` passed URI validation as the relative path "false"
    // and showed it. Property.getType( ) and DataType.getPrimitiveType( )
    // both exist in 1.71; a metadata double without them falls back to the
    // declared name.
    function setsStringProperty(control, method) {
      if (!control || typeof method !== "string" || !/^set[A-Z]/.test(method))
        return false;
      const prop = control.getMetadata?.()?.getAllProperties?.()[
        method.charAt(3).toLowerCase() + method.slice(4)
      ];
      if (!prop) return false;
      const primitive = prop.getType?.()?.getPrimitiveType?.()?.getName?.();
      return primitive ? primitive === "string" : prop.type === "string";
    }

    // kinds whose EMPTY value is meaningful (null), so a missing trailing
    // argument still has to be passed: the backend wire drops a trailing empty
    // t_arg entry, and "clear this association" is exactly a call whose only
    // argument is empty.
    const NULLABLE_KINDS = ["controlIdOrNull", "within"];

    // what castArg answers for an argument it could not read - castArgs
    // then answers null, and the call is not made
    const MALFORMED = Object.freeze({});

    // `target` (optional) is the { control, method } the call will land on -
    // only the CONTROL_BY_ID path can supply it, and it is only consulted on
    // the inferred branch.
    function castArgs(kinds, rawArgs, view, target, ctx) {
      // kinds === null: unlisted-but-allowed method, infer each arg's type
      if (kinds === null) {
        // a setXxx takes its value first, and that is the only position a
        // declared property type can speak for
        const keepString = setsStringProperty(target?.control, target?.method);
        return rawArgs.map((raw, i) =>
          i === 0 && keepString ? textArg(raw) : castArgAuto(raw),
        );
      }
      // only cast args the caller actually sent - padding missing trailing
      // args would turn open() into open(undefined) and ints into NaN. The one
      // exception is a nullable kind (see above): pad it so the call carries
      // an explicit null instead of relying on the control's no-arg handling.
      let count = rawArgs.length;
      while (count < kinds.length && NULLABLE_KINDS.includes(kinds[count]))
        count++;
      const cast = kinds
        .slice(0, count)
        .map((kind, i) => castArg(kind, rawArgs[i], view, ctx));
      // an argument castArg could not read (logged there): no call at all
      return cast.includes(MALFORMED) ? null : cast;
    }

    // Collections already registered in this session. UI5 tolerates a repeat
    // registerFont but Log.warning's on it, and a port issuing this from its
    // init branch would do so on every single round-trip.
    const registeredIconFonts = new Set();

    // `IconPool` is handed in, not required a second time: evControlCall has
    // already resolved the target and refused the call when it was absent
    // ("ICON_POOL.registerFont not available"), so a probe here could only
    // ever answer "loaded" - it was a guard that could not fire.
    function registerIconFont(IconPool, fontFamily, fontURI) {
      if (!fontFamily || !fontURI) {
        Lib.logError(
          "ICON_POOL: registerFont needs a fontFamily AND a fontURI",
        );
        return;
      }
      if (registeredIconFonts.has(fontFamily)) return;
      /* fontURI is a MODULE PATH in every real use ('sap/tnt/themes/base/fonts/'),
       * and resolving it through sap.ui.require.toUrl is what makes the
       * registration survive a different mount point - it is also what the UI5
       * samples pass. Anything that already looks like a URL is left alone. */
      const uri = /^(?:[a-z]+:)?\/\//i.test(fontURI)
        ? fontURI
        : sap.ui.require.toUrl(fontURI);
      IconPool.registerFont({ fontFamily, fontURI: uri });
      registeredIconFonts.add(fontFamily);
    }

    // The selected rows of a tree, as the row INDICES its expand()/collapse()
    // take. Two shapes, because the two tree controls disagree:
    //   sap.ui.table.TreeTable - getSelectedIndices() gives them directly
    //   sap.m.Tree             - getSelectedItems() + indexOfItem() per item
    // Returns null when the control is neither, so the caller can say so
    // rather than silently doing nothing. An index of -1 (an item the tree no
    // longer holds) is dropped: expand(-1) is not a smaller mistake than
    // expand(undefined).
    function selectedIndicesOf(control) {
      if (typeof control.getSelectedIndices === "function") {
        return control.getSelectedIndices();
      }
      if (
        typeof control.getSelectedItems === "function" &&
        typeof control.indexOfItem === "function"
      ) {
        return control
          .getSelectedItems()
          .map((item) => control.indexOfItem(item))
          .filter((i) => i >= 0);
      }
      return null;
    }

    // Run fn once the openBy/toggleBy anchor is in the DOM. A control anchor
    // goes through Lib.whenRendered (immediate if already rendered, otherwise
    // after its next onAfterRendering); anything else (a bare DOM element, or a
    // missing anchor) runs fn straight away.
    //
    // The controller liveness is asked HERE, not left to Lib.whenRendered's
    // `owner` guard: that guard asks isDestroyed( ), which cannot answer for a
    // controller - sap.ui.core.mvc.Controller is no ManagedObject, so it reads
    // "alive" for an app that was torn down (see Lib.isControllerAlive), and
    // the guard was dead on this path. The deferred branch can fire a whole
    // roundtrip later, so it needs the same check the timer tick and the
    // SET_FOCUS retry carry.
    function whenAnchorRendered(anchor, oController, fn) {
      const guarded = () => {
        if (!Lib.isControllerAlive(oController)) return;
        fn();
      };
      if (anchor && typeof anchor.getDomRef === "function") {
        // keyed: one pending open per anchor - N openBy calls on a still
        // hidden anchor used to open N times at once when it rendered
        Lib.whenRendered(anchor, oController, guarded, "open");
      } else {
        guarded();
      }
    }

    // ------------------------------------------------------------------
    // The PSEUDO-METHODS of the CONTROL_BY_ID wire: names an app sends like
    // a control method that NO control has. They live in a table rather than
    // as branches in the dispatcher because each one is a small method in its
    // own right - it decides for itself what "callable" means here (toggleBy
    // needs openBy, openBy accepts a plain open( ) as well, css needs a DOM
    // node, expandSelected needs a readable selection) and says so in its own
    // log line. The dispatcher below only resolves the target and hands over.
    //
    // Prototype-less for the reason CONTROL_METHODS is (see there): the key
    // comes off the wire, and a plain object answers for every name
    // Object.prototype has.
    //
    // Each entry is called with ONE record: { control, id, view, method,
    // kinds, args, oController } - `args` is the raw wire array
    // [_, id, view, method, ...params], so an entry that reads its parameters
    // positionally (css, setAsyncURLHandler - both are LISTED in
    // CONTROL_METHODS with string kinds they do not use, because what they
    // take is a CSS property name and a policy name, neither of which any
    // castArg kind describes) can do so.
    // ------------------------------------------------------------------

    // toggleBy: open the control anchored to the anchor control if it is
    // closed, close it if it is already open (mirrors openBy for a
    // press-to-toggle button). The popup's open state lives client-side, so
    // the decision stays here rather than round-tripping.
    function pseudoToggleBy({ control, id, view, kinds, args, oController }) {
      if (!control || typeof control.openBy !== "function") {
        Lib.logError(
          `CONTROL_BY_ID: 'toggleBy' not callable on control '${id}'`,
        );
        return;
      }
      const anchor = castArgs(
        kinds,
        args.slice(4),
        view,
        undefined,
        oController?.ctx,
      )?.[0];
      // Defer the open until the anchor is rendered: a Save-style roundtrip
      // can make the anchor (e.g. a button hidden until there are messages)
      // visible in the same response, so it may not be in the DOM yet.
      whenAnchorRendered(anchor, oController, () => {
        if (control.isOpen?.()) control.close();
        else control.openBy(anchor);
      });
    }

    // openBy resolves BEFORE the generic callable check of the dispatcher: a
    // control without an own openBy (sap.ui.unified.Menu) still supports the
    // anchored open via its open(bWithKeyboard, opener, my, at, of)
    // signature - the anchor doubles as opener and dock reference.
    function pseudoOpenBy({ control, id, view, kinds, args, oController }) {
      if (
        !control ||
        (typeof control.openBy !== "function" &&
          typeof control.open !== "function")
      ) {
        Lib.logError(`CONTROL_BY_ID: 'openBy' not callable on control '${id}'`);
        return;
      }
      const anchor = castArgs(
        kinds,
        args.slice(4),
        view,
        undefined,
        oController?.ctx,
      )?.[0];
      // Same reason as toggleBy: wait for the anchor to render.
      whenAnchorRendered(anchor, oController, () => {
        if (typeof control.openBy === "function") control.openBy(anchor);
        else control.open(false, anchor, "begin top", "begin bottom", anchor);
      });
    }

    // css writes one whitelisted CSS declaration onto the control's own DOM
    // node, for the case where the control has no property carrying that
    // value (sap.m.Page has no `width`). Like the original jQuery-style
    // samples do, the declaration lives on the element and is gone after a
    // re-render - the backend re-sends it with the next view, exactly as it
    // re-sends every property.
    function pseudoCss({ control, id, args }) {
      const prop = String(args[4] ?? "").toLowerCase();
      if (!CSS_PROPERTIES.includes(prop)) {
        Lib.logError(
          `CONTROL_BY_ID: css property '${args[4]}' not allowed (allowed: ${CSS_PROPERTIES.join(", ")})`,
        );
        return;
      }
      const el = control?.getDomRef?.();
      if (!el) {
        Lib.logError(`CONTROL_BY_ID: 'css' - control '${id}' has no DOM ref`);
        return;
      }
      el.style.setProperty(prop, String(args[5] ?? ""));
    }

    // expandSelected / collapseSelected: both trees take INDICES
    // (`expand(int|int[])`, `collapse(int|int[])`), and only
    // sap.ui.table.TreeTable can hand them over - it has
    // getSelectedIndices(). sap.m.Tree offers getSelectedItems() plus
    // indexOfItem(), so the mapping is a LOOP - and a loop written into an
    // event argument needs a JS callback, which UI5's ExpressionParser has no
    // grammar for (no `function` keyword, `{` is the object-literal nud), so
    // `.getSelectedItems().map(function (o) { ... })` does not fail on that
    // argument, it takes the WHOLE handler down and every argument with it.
    // The loop therefore lives here, which is the same reason `css` does: the
    // app has no spelling for it at all. It stays a thin executor - no
    // decision is made, the selection is read and handed straight back to the
    // control's own method.
    function pseudoExpandCollapse({ control, id, method }) {
      const op = method === "expandSelected" ? "expand" : "collapse";
      if (!control || typeof control[op] !== "function") {
        Lib.logError(
          `CONTROL_BY_ID: '${method}' not callable on control '${id}'`,
        );
        return;
      }
      const indices = selectedIndicesOf(control);
      if (indices === null) {
        Lib.logError(
          `CONTROL_BY_ID: '${method}' - control '${id}' exposes no selection`,
        );
        return;
      }
      // an empty selection is not an error: nothing selected, nothing to
      // expand. Calling expand([]) would be a no-op anyway, but skipping it
      // keeps a stray re-render off a tree the user did not touch.
      if (indices.length) control[op](indices);
    }

    // setAsyncURLHandler takes a FUNCTION, so the argument names a policy
    // (see URL_POLICIES) and the client installs the matching built-in
    // validator - the wire still carries data, never code.
    function pseudoSetAsyncURLHandler({ control, id, args }) {
      const policy = String(args[4] ?? "").toUpperCase();
      const isAllowed = URL_POLICIES[policy];
      if (!isAllowed) {
        Lib.logError(
          `CONTROL_BY_ID: unknown URL policy '${args[4]}' (allowed: ${Object.keys(URL_POLICIES).join(", ")})`,
        );
        return;
      }
      if (!control || typeof control.setAsyncURLHandler !== "function") {
        Lib.logError(
          `CONTROL_BY_ID: 'setAsyncURLHandler' not callable on control '${id}'`,
        );
        return;
      }
      control.setAsyncURLHandler((config) => {
        // the control hands over { url, id, promise }; the promise's
        // resolve() decides whether the link stays clickable
        config?.promise?.resolve({
          allowed: isAllowed(config.url),
          id: config.id,
        });
      });
    }

    // Does `obj` get `method` from the ROOT prototype of its realm - the
    // Object.prototype every plain object ends in? Walked along the chain
    // rather than compared with this module's Object.prototype: a control
    // created in another realm (an iframe, the unit-test sandbox) has a
    // root prototype of its own, and an identity compare would let its
    // hasOwnProperty through.
    function isRootPrototypeMethod(obj, method) {
      let owner = obj;
      while (
        owner !== null &&
        owner !== undefined &&
        !Object.prototype.hasOwnProperty.call(owner, method)
      ) {
        owner = Object.getPrototypeOf(owner);
      }
      return !!owner && Object.getPrototypeOf(owner) === null;
    }

    const PSEUDO_METHODS = Object.assign(Object.create(null), {
      toggleBy: pseudoToggleBy,
      openBy: pseudoOpenBy,
      css: pseudoCss,
      expandSelected: pseudoExpandCollapse,
      collapseSelected: pseudoExpandCollapse,
      setAsyncURLHandler: pseudoSetAsyncURLHandler,
    });

    // args: [_, id, view, method, ...params]
    function evControlCallById(oController, args) {
      const [, id, view, method] = args;
      let kinds = CONTROL_METHODS[method];
      if (!kinds) {
        // not explicitly listed: allow any public, non-hostile control method
        // (kinds = null -> arg types are inferred), else fail closed.
        if (!isSafeControlMethod(method)) {
          Lib.logError(`CONTROL_BY_ID: method '${method}' not allowed`);
          return;
        }
        kinds = null;
      }
      // The target resolves through resolveControl, the same helper the
      // `controlId` argument kind uses: slot first, registry fallback. It
      // used to be re-implemented here and slot-ONLY when `view` was set, so
      // a fully-qualified id (the form UI5 messages return from
      // getControlIds()) resolved fine as an argument and reported "not
      // callable" as the target of the very same call.
      const ctx = oController?.ctx;
      // focus( ) is a focus move like SET_FOCUS: an embedded app makes it
      // only while the user works in it (ScrollFocus.mayMoveFocus)
      if (method === "focus" && !ScrollFocus.mayMoveFocus(ctx)) return;
      const control = resolveControl(id, view, ctx);
      const pseudo = PSEUDO_METHODS[method];
      if (pseudo) {
        pseudo({ control, id, view, method, kinds, args, oController });
        return;
      }
      // a method the control only INHERITS from Object.prototype - toString,
      // hasOwnProperty, valueOf ... - is no control method, whatever
      // `typeof control[method]` answers, and `constructor` is the class
      // itself; this wire has no whitelist of its own (the target decides),
      // so the check is what stands between the wire and Object.prototype. A
      // control that implements its own toString keeps it callable.
      if (!control) {
        // its own message: "not callable" sent whoever read the log looking
        // for a wrong method name when the id was what did not resolve - a
        // typo, a control of a closed popup, a view that is not rendered
        Lib.logError(
          `CONTROL_BY_ID: no control '${id}'${view ? ` in view '${view}'` : ""} - '${method}' not called`,
        );
        return;
      }
      const inherited =
        method === "constructor" || isRootPrototypeMethod(control, method);
      if (inherited || typeof control[method] !== "function") {
        Lib.logError(
          `CONTROL_BY_ID: '${method}' not callable on control '${id}'`,
        );
        return;
      }
      const cast = castArgs(
        kinds,
        args.slice(4),
        view,
        { control, method },
        ctx,
      );
      if (cast) control[method](...cast);
    }

    // INVISIBLE_MESSAGE's executor: loads sap/ui/core/InvisibleMessage
    // (@since 1.78) asynchronously and announces through its singleton. The
    // promise always resolves - a load that fails (1.71) or a method the
    // release does not carry is logged, never thrown - and is handed back
    // through eF, so the custom-action runner awaits the announcement.
    function announceInvisible(oController, method, aArgs) {
      const name = "INVISIBLE_MESSAGE";
      const kinds = GLOBAL_TARGETS[name].methods[method];
      /** @type {Promise<void>} */
      const announced = new Promise((resolve) => {
        sap.ui.require(
          ["sap/ui/core/InvisibleMessage"],
          (IM) => {
            try {
              const obj = IM?.getInstance?.();
              if (typeof obj?.[method] !== "function") {
                Lib.logError(
                  `CONTROL_GLOBAL: '${name}.${method}' not available`,
                );
              } else {
                const cast = castArgs(
                  kinds,
                  aArgs,
                  undefined,
                  undefined,
                  oController?.ctx,
                );
                if (cast) obj[method](...cast);
              }
            } catch (e) {
              Lib.logError(`CONTROL_GLOBAL: '${name}.${method}' failed`, e);
            }
            resolve();
          },
          (e) => {
            Lib.logError(
              `CONTROL_GLOBAL: '${name}.${method}' not available`,
              e,
            );
            resolve();
          },
        );
      });
      return announced;
    }

    // args: [_, object, method, ...params]
    function evControlCall(oController, args) {
      const [, name, method] = args;
      const target = GLOBAL_TARGETS[name];
      // an OWN property only: the per-target methods maps are plain
      // literals, so a wire name like `constructor` resolved to
      // Object.prototype's and passed as allowed - the outer map is
      // prototype-less for exactly this reason (see GLOBAL_TARGETS)
      const kinds =
        target && Object.prototype.hasOwnProperty.call(target.methods, method)
          ? target.methods[method]
          : undefined;
      if (!kinds) {
        Lib.logError(`CONTROL_GLOBAL: '${name}.${method}' not allowed`);
        return;
      }
      const obj = target.get();
      if (!obj) {
        Lib.logError(`CONTROL_GLOBAL: '${name}.${method}' not available`);
        return;
      }
      let raw = args.slice(3);
      // A `display` target additionally takes an OPTIONS OBJECT as its last
      // argument (the full set client->message_toast_display( ) sends). It
      // needs no marker to be told apart from the template values below: the
      // backend embeds a JSON object argument as real JSON
      // (get_event_client_ajson), so it arrives here already parsed, while
      // every positional and template value is a string - unless it reads as
      // JSON itself (textArg): the FIRST argument is the text and an array is
      // no options object, so neither is taken for one.
      let mOptions;
      if (target.display) {
        const last = raw.length > 1 ? raw[raw.length - 1] : undefined;
        if (last && typeof last === "object" && !Array.isArray(last)) {
          mOptions = last;
          raw = raw.slice(0, -1);
        }
        raw = raw.map(textArg);
      }
      // a single-string method (MessageToast.show, MessageBox.*) may receive
      // extra positional values: the first arg is then a template and its
      // {0},{1},... placeholders are replaced by the client-resolved extras, so
      // a "X has been activated" toast can be composed on the frontend without a
      // server round-trip. A lone string is passed through unchanged.
      if (kinds.length === 1 && kinds[0] === "string" && raw.length > 1) {
        raw = [formatTemplate(String(raw[0]), raw.slice(1))];
      }
      // A display hook is the executor, not obj[method] - so only the plain
      // path needs the "does this UI5 version carry it" probe.
      // The resolved global travels as the last argument: a hook that needs
      // the object itself (ICON_POOL) would otherwise re-resolve what the
      // `get( )` above already produced and re-check what it already refused.
      if (target.display) {
        return target.display(oController, method, raw, mOptions || {}, obj);
      }
      if (typeof obj[method] !== "function") {
        Lib.logError(`CONTROL_GLOBAL: '${name}.${method}' not available`);
        return;
      }
      const cast = castArgs(kinds, raw, undefined, undefined, oController?.ctx);
      if (cast) obj[method](...cast);
    }

    // replace placeholders in a template with the positional values (as
    // strings). Two forms:
    //   {N}                -> the Nth value verbatim
    //   {N?trueText:falseText} -> trueText when the Nth value is truthy, else
    //                         falseText (a boolean event param arrives as
    //                         "true"/"false", so a toggle can toast
    //                         "Pressed"/"Unpressed" without a server round-trip;
    //                         trueText/falseText carry no ":" or "}")
    // an out-of-range placeholder is left as-is.
    function formatTemplate(tpl, values) {
      return tpl.replace(
        /\{(\d+)(?:\?([^:}]*):([^}]*))?\}/g,
        (m, i, tText, fText) => {
          const n = Number(i);
          if (n >= values.length) return m;
          const v = String(values[n]);
          if (tText === undefined) return v;
          const truthy = v !== "" && !/^(false|0|undefined|null)$/i.test(v);
          return truthy ? tText : fText;
        },
      );
    }

    // The events this module owns in the eF dispatch (see
    // core/FrontendAction.js, which merges the domain modules' handler maps).
    const handlers = {
      CONTROL_BY_ID: evControlCallById,
      CONTROL_GLOBAL: evControlCall,
    };

    // Every whitelisted global target is dispatchable by its own name too:
    // a backend-built action travels as ["MESSAGE_TOAST","show",...] - the
    // CONTROL_GLOBAL prefix of the eF( ) form is a dispatch constant, not
    // information, so the wire drops it. The alias re-prepends it, so both
    // forms share one execution path (and the prefixed form stays accepted
    // for apps and skewed backends).
    for (const name of Object.keys(GLOBAL_TARGETS)) {
      handlers[name] = (oController, args) =>
        evControlCall(oController, ["CONTROL_GLOBAL", ...args]);
    }

    // castArg is exported for core/actions/BindingCall.js and for
    // START_TIMER's no-busy flag in core/actions/ViewOps.js, so every
    // action reads an ABAP boolean the same way.
    return { handlers, castArg };
  },
);
