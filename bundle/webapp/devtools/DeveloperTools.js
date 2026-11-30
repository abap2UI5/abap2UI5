// The developer tools dialog.
//
// Only the dialog: which group is selected, which sub-view inside it,
// and getting the right string into the editor. What a tab IS lives in
// devtools/Tabs.js, the report in devtools/Report.js, the ABAP class in
// devtools/AbapSource.js, and the lifecycle (Ctrl+F12, auto open,
// teardown) in devtools/DevTools.js.
//
// The structure this renders is six groups, not twenty-two flat tabs:
//
//   Overview     which app, which roundtrip, is anything broken
//   Problems     Error / Log
//   Roundtrips   History / Request / Response / Actions / the two diffs
//   View & Data  slot x aspect, plus the picked control
//   System       Environment / Registry / ABAP Source
//   Search       one term across every other tab at once
//
// The tab KEYS underneath are unchanged, because they are a
// compatibility surface: "?z2ui5-devtools=HISTORY" and the remembered
// last tab in sessionStorage both store them.
//
// One dialog per component context (core/Context.js): DevTools.get( )
// creates the instance and puts the context on it as `ctx` before anything
// else touches it, and every view below shows THAT context's state - the
// dialog hands `this.ctx` to the tab registry, the inspectors, the
// recorder, the picker, the live editor and the report, none of which
// reach a singleton. What is not per context is named where it is read:
// Lib.errors (the page-wide error ring) and the console capture.
sap.ui.define(
  [
    "sap/ui/core/Control",
    "sap/ui/core/Fragment",
    "sap/ui/model/json/JSONModel",
    "z2ui5/core/Lib",
    "z2ui5/core/ErrorView",
    "z2ui5/devtools/AbapSource",
    "z2ui5/devtools/Console",
    "z2ui5/devtools/Inspect",
    "z2ui5/devtools/Journey",
    "z2ui5/devtools/LiveEdit",
    "z2ui5/devtools/Persist",
    "z2ui5/devtools/Picker",
    "z2ui5/devtools/Recorder",
    "z2ui5/devtools/Report",
    "z2ui5/devtools/Tabs",
    "z2ui5/core/Env",
  ],
  (
    Control,
    Fragment,
    JSONModel,
    Lib,
    ErrorView,
    AbapSource,
    Console,
    Inspect,
    Journey,
    LiveEdit,
    Persist,
    Picker,
    Recorder,
    Report,
    Tabs,
    Env,
  ) => {
    "use strict";

    // Suffix of the fragment id under which the dialog's controls are
    // registered (see fragmentId below); used to resolve controls by their
    // id instead of by content position.
    const FRAGMENT_SUFFIX = "tools";

    // The sub-view the tools were last on. Reopening where you were
    // working is what makes them usable across a debugging session -
    // landing on the same place every time means re-navigating after
    // every close. In sessionStorage, so it survives a reload too.
    const LAST_TAB_KEY = "z2ui5.devtools.lastTab";

    // Where the tools open when nothing else is known. Used to be the raw
    // response JSON, which answers no question anybody arrives with.
    const DEFAULT_TAB = "OVERVIEW";

    // How long a one-line result (Apply, Report a Bug) stays under the
    // action bar before it clears itself.
    const STATUS_MS = 6000;

    function readLastTab() {
      return Persist.read(LAST_TAB_KEY);
    }

    function writeLastTab(tabKey) {
      Persist.write(LAST_TAB_KEY, tabKey);
    }

    // The sub-view to open on. A remembered or requested key that no
    // longer resolves - stored by an older version, a typo in the URL
    // parameter, or a popup that has since closed - falls back to its
    // group's first available view, and only then to the default.
    function resolveTab(ctx, tabKey) {
      if (Tabs.isEnabled(ctx, Tabs.get(tabKey))) return tabKey;
      if (Tabs.isKnown(tabKey)) {
        const sibling = Tabs.firstTabOf(ctx, Tabs.groupOf(tabKey));
        if (sibling) return sibling;
      }
      return DEFAULT_TAB;
    }

    // Preload the sap.ui.codeeditor modules used by the fragment. On older
    // UI5 releases (e.g. 1.71) Fragment.load still processes the XML with
    // the sync strategy, so an unloaded CodeEditor would be fetched via
    // synchronous XHR and executed with eval - which a Content-Security-
    // Policy without 'unsafe-eval' blocks. Requiring the modules
    // asynchronously up front makes the sync lookup a cache hit.
    /** @returns {Promise<void>} */
    function preloadCodeEditor() {
      return new Promise((resolve) => {
        sap.ui.require(
          ["sap/ui/codeeditor/library", "sap/ui/codeeditor/CodeEditor"],
          () => resolve(),
          // On failure continue anyway and let Fragment.load surface the
          // real error.
          () => resolve(),
        );
      });
    }

    // A stretched popup around one TextArea: the help and the exported
    // journey are shown this way (Report.openDialog builds the export
    // popup the same way). `buttons(Button, area)` builds the caller's own
    // buttons once the modules are loaded; Close is added behind them -
    // emphasized when it is the only one - and the dialog destroys itself
    // after closing. A modal dialog confirms on its own buttons
    // (Report.confirmOnButton), a toast behind it would be invisible.
    /**
     * @param {{ title: string, text: string, editable: boolean,
     *   buttons?: (Button: any, area: any) => any[] }} options
     */
    function openTextDialog({ title, text, editable, buttons }) {
      sap.ui.require(
        ["sap/m/Dialog", "sap/m/TextArea", "sap/m/Button"],
        (Dialog, TextArea, Button) => {
          const area = new TextArea({
            editable,
            width: "100%",
            rows: 25,
            growing: false,
          });
          area.setValue(text);
          const own = buttons ? buttons(Button, area) : [];
          const close = { text: "Close", press: () => dialog.close() };
          if (!own.length) close.type = "Emphasized";
          const dialog = new Dialog({
            title,
            stretch: true,
            content: [area],
            // `buttons`, not beginButton/endButton - see Report.openDialog
            buttons: own.concat(new Button(close)),
            afterClose: () => dialog.destroy(),
          });
          dialog.open();
        },
      );
    }

    const DeveloperTools = Control.extend("z2ui5.devtools.DeveloperTools", {
      // The fragment id the dialog's controls are registered under,
      // derived from THIS instance's id: a fixed page-global id would
      // register a second instance's editor under the same
      // "...--developerToolsEditor" and fail its load. Stable for the
      // instance's life, so the fragment is loaded once and reused (rule
      // 17 of AGENTS.md) - see close( ).
      fragmentId() {
        return `${this.getId()}--${FRAGMENT_SUFFIX}`;
      },

      // ----------------------------------------------------------------
      // Navigation
      // ----------------------------------------------------------------

      // The single place a sub-view becomes the shown one. Every entry
      // point routes through here: the group tabs, the two selectors,
      // show(initialTab), the pick that returns, the payload toggle.
      renderTab(tabKey, oModel) {
        const ctx = this.ctx;
        const key = resolveTab(ctx, tabKey);
        const tab = Tabs.get(key);
        const data = oModel.getData();

        data.selectedTab = key;
        data.selectedGroup = tab.group;
        writeLastTab(key);

        // The two selectors of View & Data. The slot list is rebuilt on
        // every selection because a popup opens and closes underneath
        // the tools while they are open.
        const slots = Tabs.enabledSlots(ctx).map((slot) => ({
          key: slot.key,
          text: slot.label,
        }));
        data.slots = slots;
        // The picked control is in this group but is not about a slot, so
        // it keeps whichever slot was being looked at rather than
        // resetting it, and hides the selector instead of pointing it at
        // an unrelated slot.
        data.selectedSlot = tab.slot || data.selectedSlot || "MAIN";
        data.showSlotBar = Boolean(tab.slot) && slots.length > 1;

        // In View & Data the sub-view bar is the ASPECTS of the selected
        // slot - never every tab of the group, which would put all five
        // slots' aspects in one row and bring back the flat list this
        // regrouping exists to remove. The picked control is appended
        // because it belongs to the group rather than to a slot.
        let views;
        if (tab.group === "VIEWDATA") {
          views = Tabs.aspectsOfSlot(ctx, data.selectedSlot).concat(
            Tabs.get("PICK"),
          );
        } else {
          views = Tabs.enabledTabs(ctx, tab.group);
        }
        data.views = views.map((entry) => ({
          key: entry.key,
          text: entry.label,
        }));
        data.showViewBar = data.views.length > 1;

        // Group flags drive the action bar.
        data.isOverview = tab.group === "OVERVIEW";
        data.isRoundtrips = tab.group === "ROUNDTRIPS";
        data.isViewData = tab.group === "VIEWDATA";
        data.isSearch = tab.group === "SEARCH";
        data.isErrorView = key === "ERROR";
        data.isSourceView = key === "SOURCE";
        data.isJourney = key === "JOURNEY";
        data.recordJourney = Journey.isRecording(ctx);
        // Only while the error still holds the app (responseError set
        // the flag): once a Retry or a restart got it going again, the
        // recorded closure re-sent a request that had already run.
        data.hasRetry =
          key === "ERROR" &&
          ctx.state.terminated === true &&
          typeof ctx.state.lastError?.onRetry === "function";
        data.recordPayloads = Recorder.isRecordingPayloads();
        data.openOnError = Console.isAlertOnError();
        // Refreshed per selection, not only on open: a timer or a late
        // rejection can log while the dialog stands open.
        data.problemCount = this.problemCount();

        if (tab.kind === "search") {
          // The result is rendered from the term in the dialog model; a
          // fresh open shows the "(enter a search term)" prompt.
          this.displayEditor(oModel, Tabs.search(ctx, data.searchTerm), "text");
          // Set after displayEditor, which derives the templating toggle
          // from the content - a hit inside a templated view XML carries
          // the "xmlns:template" that would otherwise offer the toggle
          // over a list of search hits.
          data.isTemplating = false;
          oModel.refresh();
          return;
        }

        if (tab.kind === "source") {
          // The editor-only controls have to be cleared here as well -
          // this branch does not go through displayEditor, so arriving
          // from a view tab would leave Apply / Reset on screen over a
          // framed ABAP class.
          data.canApply = false;
          data.isTemplating = false;
          data.templatingSource = false;
          this.showAbapSource(oModel);
          return;
        }

        // The post-templating variant is NOT computed here: producing it
        // means serializing and prettifying the whole rendered DOM of the
        // view, and the toggle that shows it is only visible for a view
        // that carries "xmlns:template" - which nearly no app does. Paying
        // for it on every single sub-view selection bought nothing; it is
        // computed on the first press instead (see onTemplatingPress).
        this.displayEditor(oModel, Tabs.render(ctx, key), tab.kind);
        // A view tab is editable: its XML can be rendered back into the
        // slot without a roundtrip (devtools/LiveEdit.js).
        data.canApply = LiveEdit.canApply(ctx, key);
        oModel.refresh();
      },

      onGroupSelect(oEvent) {
        const oModel = oEvent.getSource().getModel();
        const groupKey = oEvent.getSource().getSelectedKey();
        this.renderTab(
          Tabs.firstTabOf(this.ctx, groupKey) || DEFAULT_TAB,
          oModel,
        );
      },

      onViewSelect(oEvent) {
        const oSource = oEvent.getSource();
        this.renderTab(oSource.getSelectedKey(), oSource.getModel());
      },

      // Switching the slot keeps the aspect where that is possible -
      // going from Main/Bindings to a popup should land on the popup's
      // bindings, not throw the user back to its XML. Tabs.tabFor falls
      // back when the new slot has no such aspect.
      onSlotSelect(oEvent) {
        const oSource = oEvent.getSource();
        const oModel = oSource.getModel();
        const aspect = Tabs.get(oModel.getData().selectedTab)?.aspect;
        this.renderTab(
          Tabs.tabFor(this.ctx, oSource.getSelectedKey(), aspect),
          oModel,
        );
      },

      // ----------------------------------------------------------------
      // Search
      // ----------------------------------------------------------------

      // Enter / the magnifier of the Search tab's field: keep the term
      // in the model and re-render the tab with the result.
      onSearch(oEvent) {
        const oSource = oEvent.getSource();
        const oModel = oSource.getModel();
        oModel.getData().searchTerm = oSource.getValue();
        this.renderTab("SEARCH", oModel);
      },

      // ----------------------------------------------------------------
      // Content
      // ----------------------------------------------------------------

      // Populates the dialog model so the right editor / source area is
      // shown with the given content. The post-templating variant the
      // "After Templating" toggle switches to is filled in lazily, on the
      // first press - it is cleared here so a stale one from the previous
      // sub-view can never be shown.
      displayEditor(oModel, content, type) {
        const data = oModel.getData();
        data.editor_visible = true;
        data.source_visible = false;
        // Only the view tabs re-enable this (see renderTab) - every other
        // view shows content that has no slot to be applied to.
        data.canApply = false;
        data.isTemplating = Boolean(content?.includes("xmlns:template"));
        // the toggle always starts on the original source for this view
        data.templatingSource = false;
        data.value = content;
        data.previousValue = content;
        data.xContent = "";
        data.type = type;
        oModel.refresh();
      },

      onTemplatingPress(oEvent) {
        const oSource = oEvent.getSource();
        const oModel = oSource.getModel();
        const data = oModel.getData();
        // Toggle between the original (previousValue) and the rendered
        // DOM (xContent) representation. The rendered one is produced HERE,
        // the first time it is asked for, and kept in the model for the
        // next press - see displayEditor for why not on every selection.
        if (oSource.getPressed()) {
          if (!data.xContent) {
            data.xContent = Tabs.renderTemplated(this.ctx, data.selectedTab);
          }
          data.value = data.xContent;
        } else {
          data.value = data.previousValue;
        }
        oModel.refresh();
      },

      // Show the ABAP source of the running app inside an iframe.
      showAbapSource(oModel) {
        const contentControl = Fragment.byId(this.fragmentId(), "sourceHtml");
        // setContent (not a bare setProperty) so an already rendered
        // iframe is replaced in the live DOM; a plain property set never
        // reached the DOM once the control had rendered, leaving a stale
        // class on screen after navigating to another app.
        contentControl?.setContent(AbapSource.iframeHtml(this.ctx));

        // Warm the source cache in the background so the ADT button can
        // deep-link at the current event's line. Opening this view is the
        // moment a developer is heading for the source, and the fetch must
        // not block the switch - failures are swallowed by fetchSource.
        // A refresh, not the cached answer: the iframe above shows the
        // class as it is now, and the deep link must resolve its line in
        // that text - the class may have been edited since the last fetch.
        AbapSource.fetchSource(this.ctx, { refresh: true });

        if (!oModel) return;
        const data = oModel.getData();
        data.editor_visible = false;
        data.source_visible = true;
        oModel.refresh();
      },

      onOpenAbapInAdt() {
        AbapSource.openInAdt(this.ctx);
      },

      // ----------------------------------------------------------------
      // Actions
      // ----------------------------------------------------------------

      // A one-line result under the action bar. The dialog is modal, so a
      // MessageToast behind it would be invisible.
      showStatus(oModel, text) {
        const data = oModel.getData();
        data.statusText = text;
        data.hasStatusText = Boolean(text);
        oModel.refresh();
        if (!text) return;
        clearTimeout(this._statusTimer);
        this._statusTimer = setTimeout(() => {
          if (Lib.isDestroyed(this)) return;
          data.statusText = "";
          data.hasStatusText = false;
          oModel.refresh();
        }, STATUS_MS);
      },

      // The most common reason these tools are opened: the whole session
      // state as a GitHub issue body, on the clipboard, in one press - and
      // the bug report form of the repository in a new tab, where it is
      // pasted. The tab opens AFTER the copy, never before: a page that has
      // lost the focus to a new tab may no longer write the clipboard. A
      // browser that refuses a window after the awaits above (Safari wants
      // it inside the press itself) leaves the link under the action bar,
      // which is the same address behind a press of its own.
      // The copy happens inside the press when the class source is already
      // in hand (the source view and an earlier press warm it): after an
      // await on the network the browser may refuse the clipboard, and the
      // message then says so instead of "copied".
      async onReportBug(oEvent) {
        const oModel = oEvent.getSource().getModel();
        const cached = AbapSource.cachedSource?.(this.ctx);
        const source = cached ?? (await AbapSource.fetchSource(this.ctx));
        if (Lib.isDestroyed(this)) return;
        const message = await Report.copyMarkdown(this.ctx, source);
        if (Lib.isDestroyed(this)) return;
        const copied = message === Report.COPIED;
        const data = oModel.getData();
        data.issueUrl = copied ? Report.issueUrl() : "";
        data.hasIssueLink = copied;
        this.showStatus(oModel, message);
        if (!copied) return;
        try {
          window.open(data.issueUrl, "_blank", "noopener,noreferrer");
        } catch (e) {
          Lib.logError("DevTools: opening the issue form failed", e);
        }
      },

      async onExport() {
        // the await is a network fetch to the ADT endpoint, so the dialog can
        // be gone by the time it resolves - same guard its two siblings carry
        const source = await AbapSource.fetchSource(this.ctx);
        if (Lib.isDestroyed(this)) return;
        Report.openDialog(this.ctx, AbapSource.appName(this.ctx), source);
      },

      // Put what is shown on the clipboard. A CodeEditor has no select-all
      // affordance of its own, so copying a report used to mean dragging
      // across thousands of lines - or going through Export, which builds
      // everything rather than the one view being looked at.
      async onCopyTab(oEvent) {
        const oSource = oEvent.getSource();
        const data = oSource.getModel().getData();
        let text = data.value || "";
        if (data.isSourceView) {
          // The ABAP Source view shows the class in an IFRAME and never
          // goes through displayEditor, so `value` still holds whatever
          // sub-view was open before it - Copy put THAT on the clipboard
          // and confirmed "Copied" over a framed ABAP class. Take the class
          // text the way Report a Bug and Export take it; the fetch is
          // cached and the view warmed it on arrival, so this is normally
          // already in hand.
          const cached = AbapSource.cachedSource?.(this.ctx);
          text = cached ?? (await AbapSource.fetchSource(this.ctx));
          if (Lib.isDestroyed(oSource)) return;
        }
        // Confirm on the button itself and put the label back - the dialog
        // is modal, so a toast behind it would be invisible. Report owns
        // that feedback for the export popup's copy buttons; the same one
        // serves here, and says "Copied" only for a copy that happened.
        await Report.copyWithFeedback(oSource, text);
      },

      // The Error view's actions mirror the ErrorView overlay: re-run the
      // captured request, restart, or log out (reusing ErrorView's own
      // restart and logout so that logic stays in one place).
      // Both take the error popup down first (ErrorView.closeErrorDialog):
      // left standing behind the tools, its own Retry re-sent the request a
      // second time. The Retry only while the error still holds the app -
      // the same test that shows the button (renderTab, hasRetry).
      onErrorRetry() {
        const ctx = this.ctx;
        const onRetry = ctx.state.terminated
          ? ctx.state.lastError?.onRetry
          : null;
        // Retrying re-runs the request, so don't bounce back to the error
        // popup.
        this.reopenErrorOnClose = false;
        this.close();
        if (typeof onRetry !== "function") return;
        ErrorView.closeErrorDialog(ctx);
        onRetry();
      },
      // ErrorView's restart: a reload, or in place for an embedded app
      onErrorRestart() {
        this.reopenErrorOnClose = false;
        this.close();
        ErrorView.closeErrorDialog(this.ctx);
        ErrorView.restart(this.ctx);
      },
      onErrorLogout() {
        ErrorView.handleLogout(this.ctx);
      },

      // Tier 2 of the recorder: keeping request/response bodies is the
      // expensive half of the history, so it is opt-in and switched here.
      // Switching it OFF also drops what was already retained, so a
      // developer can free the memory again without reloading the app.
      // The current view is re-rendered because both diff views and the
      // history report the flag's state.
      onToggleRecordPayloads(oEvent) {
        const oSource = oEvent.getSource();
        Recorder.setRecordingPayloads(this.ctx, oSource.getPressed());
        const oModel = oSource.getModel();
        this.renderTab(oModel.getData().selectedTab, oModel);
      },

      // The journey recorder (devtools/Journey.js): pressed starts a
      // recording, released stops it. Recording goes on while the dialog
      // is closed - that is when the developer clicks through the app -
      // so the toggle only reflects the state, it does not own it.
      onToggleRecordJourney(oEvent) {
        const oSource = oEvent.getSource();
        if (oSource.getPressed()) Journey.start(this.ctx);
        else Journey.stop(this.ctx);
        const oModel = oSource.getModel();
        this.renderTab(oModel.getData().selectedTab, oModel);
      },

      onClearJourney(oEvent) {
        Journey.clear(this.ctx);
        const oModel = oEvent.getSource().getModel();
        this.renderTab(oModel.getData().selectedTab, oModel);
      },

      // The exported test class in a stretched popup: a TextArea to read
      // it through, Copy for the paste into the test include, Download
      // for the file.
      onExportJourney() {
        const fileName = Journey.exportFileName(this.ctx);
        openTextDialog({
          title: "abap2UI5 - Journey as ABAP Unit test",
          text: Journey.buildAbapUnit(this.ctx),
          editable: true,
          buttons: (Button, area) => [
            new Button({
              text: "Copy",
              type: "Emphasized",
              press: (oEvent) =>
                Report.copyWithFeedback(oEvent.getSource(), area.getValue()),
            }),
            new Button({
              text: "Download",
              press: () => Report.downloadText(fileName, area.getValue()),
            }),
          ],
        });
      },

      // Pop the tools open on the Log as soon as anything logs at error
      // level. Off by default - a modal dialog jumping up is the last
      // thing a productive user needs - but in a test system it is the
      // difference between noticing a broken roundtrip and not. The
      // setting lives in devtools/Console.js, which is where the errors
      // are and which both this dialog and the lifecycle facade can reach
      // without importing each other.
      onToggleOpenOnError(oEvent) {
        const oSource = oEvent.getSource();
        Console.setAlertOnError(oSource.getPressed());
        const oModel = oSource.getModel();
        oModel.getData().openOnError = Console.isAlertOnError();
        oModel.refresh();
      },

      // Pick a control on the screen and report what feeds it. The dialog
      // has to get out of the way first (it is modal and covers the app),
      // so it closes for the duration of the pick and reopens on the
      // picked-control view with the result. Escape cancels and reopens
      // on the view the user came from.
      onPickControl() {
        const previousTab = this.oDialog?.getModel()?.getData()?.selectedTab;
        this.reopenErrorOnClose = false;
        this.close();
        Picker.start(this.ctx, (report) => {
          if (Lib.isDestroyed(this)) return;
          this.show(report ? "PICK" : previousTab);
        });
      },

      // Render the edited XML back into its view slot. Local preview only
      // - LiveEdit's result message says so, and it is shown under the
      // action bar so the developer knows it landed.
      async onApplyXml(oEvent) {
        const oModel = oEvent.getSource().getModel();
        const data = oModel.getData();
        if (LiveEdit.isBusy(this.ctx)) {
          this.showStatus(oModel, "A roundtrip is running - try again.");
          return;
        }
        const tabKey = data.selectedTab;
        // The backend's XML, read BEFORE this Apply overwrites the slot
        // with the edit. On a second Apply this is still the FIRST one -
        // backendXml hands the recorded original back - so an edit can
        // never promote itself to the original.
        const before = this.backendXml(tabKey);
        const result = await LiveEdit.apply(this.ctx, tabKey, data.value);
        if (Lib.isDestroyed(this)) return;
        if (!this._appliedXml) this._appliedXml = {};
        this._appliedXml[tabKey] = {
          original: before,
          // What this Apply put there, so a later Reset can tell a slot
          // that still holds the edit from one a roundtrip has replaced.
          applied: Tabs.render(this.ctx, tabKey),
        };
        this.showStatus(oModel, result);
      },

      // The XML the BACKEND delivered for a view sub-view - what Reset puts
      // back. Normally that is simply what the slot holds, but Apply
      // re-renders the slot FROM the editor: from the first Apply on the
      // slot - and with it Tabs.render - answers the EDIT, and Reset handed
      // the developer their own edit back as "the original". The pre-Apply
      // XML recorded in onApplyXml is used instead, and only for as long as
      // the slot still holds what Apply put there: once it does not, a real
      // roundtrip has replaced the view and ITS XML is the original now.
      backendXml(tabKey) {
        const current = Tabs.render(this.ctx, tabKey);
        const record = this._appliedXml?.[tabKey];
        if (!record) return current;
        if (record.applied !== current) {
          delete this._appliedXml[tabKey];
          return current;
        }
        return record.original;
      },

      // Put the backend's original XML back into the editor. Does not
      // re-render - press Apply for that.
      onResetXml(oEvent) {
        const oModel = oEvent.getSource().getModel();
        const data = oModel.getData();
        const xml = this.backendXml(data.selectedTab);
        data.value = xml;
        data.previousValue = xml;
        oModel.refresh();
        this.showStatus(oModel, "");
      },

      // The help used to be a tab of its own, which put a page of prose
      // in the same row as the twenty-two tabs that show live state. It is
      // reached from the info icon in the footer now and opens in its own
      // dialog, so it does not take the current view away.
      onShowHelp() {
        openTextDialog({
          title: "abap2UI5 - Developer Tools Help",
          text: Inspect.formatHelp(),
          editable: false,
        });
      },

      // ----------------------------------------------------------------
      // Lifecycle
      // ----------------------------------------------------------------

      onClose() {
        this.close();
      },

      // sap.m.Dialog closes on Escape without routing through onClose;
      // handle it ourselves (reject the default, run our close) so Escape
      // behaves exactly like the Close button - including re-showing the
      // error popup. Wired in show() with setEscapeHandler, not as an XML
      // attribute: on 1.71 `escapeHandler` is a property of type "any"
      // (it became "function" later), so the XML processor keeps the
      // literal ".onEscape" and the dialog's onsapescape finds no function
      // - Escape closed the tools without this method, and the error popup
      // the Details action came from was never re-shown (the ui5-check
      // skill, section 4, has the evidence).
      onEscape(oPromise) {
        oPromise.reject();
        this.close();
      },

      // Open the developer tools dialog. `initialTab` (a tab key, e.g.
      // "ERROR") opens it directly on that view - used by the error
      // popup's Details action; defaults to where the developer left off.
      async show(initialTab) {
        // Guard against double-clicks while the fragment is still loading.
        if (this._showPending) return;
        this._showPending = true;
        try {
          if (!this.oDialog) {
            await preloadCodeEditor();
            this.oDialog = await Fragment.load({
              name: "z2ui5.devtools.DeveloperTools",
              controller: this,
              id: this.fragmentId(),
            });
            // see onEscape: a function set in code works on every release
            this.oDialog.setEscapeHandler?.((oPromise) =>
              this.onEscape(oPromise),
            );
          }
          // If the user closed the app while the fragment was loading we
          // must throw the freshly created dialog away.
          if (Lib.isDestroyed(this)) {
            if (this.oDialog) this.oDialog.destroy();
            this.oDialog = null;
            return;
          }

          // A caller-named view wins (the error popup's Details jumps to
          // ERROR); otherwise reopen where the developer left off.
          const requested =
            typeof initialTab === "string" && initialTab
              ? initialTab
              : readLastTab();

          const appName = AbapSource.appName(this.ctx);
          const oModel = new JSONModel({
            // The dialog title always names the app the tools are looking
            // at - every view below shows that app's data, and after a
            // navigation the previous app's name is the first thing that
            // would mislead.
            title: appName
              ? `abap2UI5 - Developer Tools - ${appName}`
              : "abap2UI5 - Developer Tools",
            selectedGroup: Tabs.DEFAULT_GROUP,
            selectedTab: DEFAULT_TAB,
            selectedSlot: "MAIN",
            searchTerm: "",
            slots: [],
            views: [],
            showSlotBar: false,
            showViewBar: false,
            isOverview: true,
            isRoundtrips: false,
            isViewData: false,
            isSearch: false,
            isErrorView: false,
            isSourceView: false,
            isJourney: false,
            recordJourney: Journey.isRecording(this.ctx),
            hasRetry: false,
            canApply: false,
            isTemplating: false,
            templatingSource: false,
            statusText: "",
            hasStatusText: false,
            issueUrl: "",
            hasIssueLink: false,
            // The count badge on the Problems tab: the reason to look
            // there at all, visible without opening it.
            problemCount: this.problemCount(),
            recordPayloads: Recorder.isRecordingPayloads(),
            openOnError: Console.isAlertOnError(),
            type: "text",
            value: "",
            previousValue: "",
            xContent: "",
            source_visible: false,
            editor_visible: true,
          });

          const oDialog = this.oDialog;
          oDialog.setModel(oModel);
          this.renderTab(requested, oModel);
          oDialog.open();
        } catch (e) {
          Lib.logError("DeveloperTools.show failed", e);
        } finally {
          this._showPending = false;
        }
      },

      // What the Problems tab badge shows: a fatal error of this context
      // counts, and so does anything the (page-wide) error ring captured.
      // "" hides the badge - IconTabFilter renders a "0" otherwise, which
      // reads as a problem in itself.
      problemCount() {
        const errors = (Lib.errors || []).length;
        const total = errors + (this.ctx?.state?.lastError ? 1 : 0);
        return total ? String(total) : "";
      },

      close() {
        if (!this.oDialog?.isOpen()) return;
        // When the dialog was opened from the error popup's Details
        // action, closing it (Close or Escape) re-shows that popup so the
        // user never ends up on the dismissed, broken app.
        const reopenError = this.reopenErrorOnClose;
        this.reopenErrorOnClose = false;
        // Keep the dialog (and its fragment controls, e.g. the
        // CodeEditor) and reuse it on the next show(). Destroying and
        // re-loading the fragment each time raced the close animation on
        // older UI5 (1.71): the CodeEditor's fragment-scoped id survived
        // long enough that the reload threw "adding element with
        // duplicate id '<fragmentId()>--developerToolsEditor'". The
        // instance is destroyed once in exit() when the control itself
        // goes away.
        this.oDialog.close();
        if (reopenError) ErrorView.reopenErrorDialog(this.ctx);
      },

      // The dialog is not an aggregation of this control, so destroy()
      // alone would leave it (and its fragment controls) alive - clean it
      // up when the control is destroyed (Component.exit). Never re-show
      // the error popup while the app itself is being torn down.
      exit() {
        this.reopenErrorOnClose = false;
        clearTimeout(this._statusTimer);
        this._appliedXml = null;
        if (this.oDialog) {
          this.oDialog.close();
          this.oDialog.destroy();
          this.oDialog = null;
        }
      },

      toggle() {
        if (this.oDialog?.isOpen()) {
          this.close();
        } else {
          this.show();
        }
      },

      // The control itself renders nothing - it just provides the dialog
      // API.
      renderer: Lib.EMPTY_RENDERER,
    });

    // The lifecycle around this control - creation, the Ctrl+F12
    // shortcut, auto open and teardown - belongs to
    // devtools/DevTools.js, which is the single entry point the framework
    // calls. This module is only the dialog.
    return Env.ownClass(DeveloperTools);
  },
);
