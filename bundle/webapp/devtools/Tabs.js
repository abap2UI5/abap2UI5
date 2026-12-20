// The developer tools' tab registry - ONE table that says what a tab is.
//
// Before this module the same fact was written down four times: a source
// table (jsonSources / xmlSources / textSources), a hand-maintained list
// of the tabs that had their own branch in renderTab, the scan list of
// the cross-tab search, and the hand-written section list of the export.
// They drifted, exactly as that arrangement invites: the search never
// looked at the Model Diff or the picked control, and the export's
// section titles ("ROUNDTRIP HISTORY") named tabs that do not exist, so
// its own truncation hint pointed at nothing.
//
// Now every consumer reads this table:
//
//   the dialog   which sub-views a group offers, and what to render
//   the search   every searchable tab, evaluated the way it renders
//   the export   every exported tab, in exportOrder
//
// Adding a tab is one entry here. Nothing else has to be touched.
//
// The tab KEYS are a compatibility surface and deliberately unchanged:
// "?z2ui5-devtools=HISTORY" and the remembered last tab in
// sessionStorage both store them, and a key that stopped resolving would
// silently reopen on the default tab. What changed is only how they are
// GROUPED for display.
//
// The table is static; what a tab SHOWS is the state of one component
// context (core/Context.js). So every probe of an entry - produce, enabled,
// rendered, inExport - and every lookup below that runs one takes the
// context first, and the dialog hands its own in (DeveloperTools.ctx).
sap.ui.define(
  [
    "z2ui5/core/ViewSlots",
    "z2ui5/devtools/Format",
    "z2ui5/devtools/History",
    "z2ui5/devtools/Inspect",
    "z2ui5/devtools/Journey",
    "z2ui5/devtools/Picker",
    "z2ui5/devtools/Recorder",
    "z2ui5/devtools/SlotXml",
  ],
  (ViewSlots, Format, History, Inspect, Journey, Picker, Recorder, SlotXml) => {
    "use strict";

    // ------------------------------------------------------------------
    // Slot readers - the developer tools' view onto ViewSlots
    // ------------------------------------------------------------------

    // The framework-owned JSON model of a slot, as DATA. Resolved through
    // the shared resolver, not with a bare getModel( ): with
    // SWITCH_DEFAULT_MODEL_PATH the DEFAULT model of the MAIN view is the
    // app's OData client and the framework model sits under "http>" - the
    // OData client carries no getData( ) at all, so this answered undefined
    // and hasModelData( ) below then hid BOTH the Model and the Bindings
    // sub-view of every switch-mode app, while the bindings renderer next
    // door (devtools/Inspect.js) resolved the model correctly and had plenty
    // to show. ViewSlots.trackedModel is the one answer to "which model is
    // the framework's" (see there - this was the fifth call site that
    // answered it its own way); the fallback keeps a slot whose model
    // predates the tracker readable, exactly as actions/ViewOps does it.
    function getModelJson(view) {
      const model = ViewSlots.trackedModel(view) ?? view?.getModel?.();
      return model?.getData?.();
    }

    // A model tab is only worth offering when the slot's model carries
    // DATA - an app without bound attributes serves an empty object, and
    // omitting the sub-view says "nothing here" more clearly than
    // rendering {}.
    function hasModelData(ctx, slotKey) {
      const data = getModelJson(ViewSlots.getView(ctx, slotKey));
      return Boolean(data) && Object.keys(data).length > 0;
    }

    function getRenderedContent(view) {
      // Private member access (developer tools only): _xContent holds the
      // view XML after XML templating ran; there is no public equivalent.
      return view?._xContent?.outerHTML;
    }

    // The view XML a slot currently holds - the shared reader of
    // devtools/SlotXml.js, which says where it reads from and why.
    const getSlotXml = SlotXml.slotXml;

    function slotFilled(ctx, slotKey) {
      return Boolean(getSlotXml(ctx, slotKey));
    }

    // ------------------------------------------------------------------
    // Groups - the five questions the tools are opened with, plus the search
    // ------------------------------------------------------------------

    // A group is a top-level tab. They are ordered the way a session
    // runs: what is going on, what broke, what went over the wire, what
    // the screen is made of, what the system underneath looks like -
    // and last the cross-tab search, which is about all of them at once.
    const GROUPS = [
      { key: "OVERVIEW", label: "Overview" },
      { key: "PROBLEMS", label: "Problems" },
      { key: "ROUNDTRIPS", label: "Roundtrips" },
      { key: "VIEWDATA", label: "View & Data" },
      { key: "SYSTEM", label: "System" },
      { key: "SEARCH", label: "Search" },
    ];

    const DEFAULT_GROUP = "OVERVIEW";

    // The View & Data group is TWO dimensions - which slot, and which
    // aspect of it - rather than the eight flat tabs it used to be
    // (VIEW / MODEL / POPUP / POPUP_MODEL / POPOVER / POPOVER_MODEL /
    // NEST1 / NEST2, most of them greyed out most of the time). The slot
    // is picked in one selector, the aspect in another, and only the
    // combinations that actually exist are offered.
    const SLOTS = [
      { key: "MAIN", label: "Main" },
      { key: "POPUP", label: "Popup" },
      { key: "POPOVER", label: "Popover" },
      { key: "NEST", label: "Nested 1" },
      { key: "NEST2", label: "Nested 2" },
    ];

    // Aspect order inside a slot: the XML is what the backend sent, the
    // model is what fills it, the bindings are the check between the two.
    const ASPECTS = ["XML", "MODEL", "BINDINGS"];

    // ------------------------------------------------------------------
    // The table
    // ------------------------------------------------------------------

    // Every entry:
    //   key          stable identity (URL parameter, remembered last tab)
    //   group        the top-level tab it appears under
    //   label        its name in the sub-view selector
    //   kind         "json" | "xml" | "text" | "source" - how it renders
    //   produce(ctx)   the finished display string
    //   rendered(ctx)  optional: the post-XML-templating variant (xml only)
    //   enabled(ctx)   optional: false hides the sub-view entirely
    //   inExport(ctx)  optional: false keeps an enabled tab out of the export
    //   slot/aspect  View & Data only - the two selector dimensions
    //   exportOrder  position in the export; absent = not exported
    //   exportTitle  section title; defaults to the upper-cased label
    //   searchable   false keeps a tab out of the cross-tab search
    const TABS = [
      // -------- Overview --------
      {
        key: "OVERVIEW",
        group: "OVERVIEW",
        label: "Overview",
        kind: "text",
        produce: (ctx) => Inspect.formatOverview(ctx),
        // Not exported and not searched: every line of it is a summary of
        // a section the export already carries in full.
        searchable: false,
      },

      // -------- Problems --------
      {
        key: "ERROR",
        group: "PROBLEMS",
        label: "Error",
        kind: "text",
        produce: (ctx) => Inspect.formatError(ctx),
        enabled: (ctx) => Boolean(ctx.state.lastError),
        exportOrder: 20,
      },
      {
        key: "LOG",
        group: "PROBLEMS",
        label: "Log",
        kind: "text",
        produce: (ctx) => Inspect.formatLog(ctx),
        exportOrder: 30,
      },

      // -------- Roundtrips --------
      {
        key: "HISTORY",
        group: "ROUNDTRIPS",
        label: "History",
        kind: "text",
        produce: (ctx) => History.formatHistory(ctx),
        exportOrder: 40,
      },
      {
        key: "REQUEST",
        group: "ROUNDTRIPS",
        label: "Request",
        kind: "json",
        produce: (ctx) => Format.toJson(ctx.state.oBody),
        exportOrder: 80,
      },
      {
        key: "PLAIN",
        group: "ROUNDTRIPS",
        label: "Response",
        kind: "json",
        produce: (ctx) => Format.toJson(ctx.state.responseData),
        exportOrder: 70,
      },
      {
        key: "ACTIONS",
        group: "ROUNDTRIPS",
        label: "Actions",
        kind: "text",
        produce: (ctx) => Inspect.formatActions(ctx),
        exportOrder: 60,
      },
      {
        key: "DIFF",
        group: "ROUNDTRIPS",
        label: "Model Diff",
        kind: "text",
        produce: (ctx) => History.formatModelDiff(ctx),
        // Only in the export when it says something: without payload
        // recording it is a one-line "switch it on" notice, and a report
        // full of those reads as if the tools were broken.
        exportOrder: 50,
        inExport: (_ctx) => Recorder.isRecordingPayloads(),
      },
      {
        key: "VIEWDIFF",
        group: "ROUNDTRIPS",
        label: "View Diff",
        kind: "text",
        produce: (ctx) => History.formatViewDiff(ctx),
        exportOrder: 51,
        inExport: (_ctx) => Recorder.isRecordingPayloads(),
      },
      // The journey recorder: a click-through as steps, exported as an
      // ABAP Unit test for the headless frontend (devtools/Journey.js). In
      // the Roundtrips group because a step IS a roundtrip - the event and
      // the model delta of its request, the screen of its response.
      {
        key: "JOURNEY",
        group: "ROUNDTRIPS",
        label: "Journey",
        kind: "text",
        produce: (ctx) => Journey.formatJourney(ctx),
        // In the bug report once something was recorded: a journey is the
        // "steps to reproduce" written down by the app itself.
        exportOrder: 45,
        inExport: (ctx) => Journey.stepCount(ctx) > 0,
      },

      // -------- View & Data --------
      // MAIN
      {
        key: "VIEW",
        group: "VIEWDATA",
        slot: "MAIN",
        aspect: "XML",
        label: "XML",
        kind: "xml",
        produce: (ctx) => Format.prettifyXml(getSlotXml(ctx, "MAIN")),
        rendered: (ctx) =>
          Format.prettifyXml(
            getRenderedContent(ViewSlots.getView(ctx, "MAIN")),
          ),
        enabled: (ctx) => slotFilled(ctx, "MAIN"),
        exportOrder: 90,
        exportTitle: "VIEW",
      },
      {
        key: "MODEL",
        group: "VIEWDATA",
        slot: "MAIN",
        aspect: "MODEL",
        label: "Model",
        kind: "json",
        produce: (ctx) =>
          Format.toJson(getModelJson(ViewSlots.getView(ctx, "MAIN"))),
        enabled: (ctx) => hasModelData(ctx, "MAIN"),
        exportOrder: 91,
        exportTitle: "VIEW MODEL",
      },
      {
        key: "BINDINGS",
        group: "VIEWDATA",
        slot: "MAIN",
        aspect: "BINDINGS",
        label: "Bindings",
        kind: "text",
        produce: (ctx) => Inspect.formatBindings(ctx, "MAIN"),
        enabled: (ctx) => hasModelData(ctx, "MAIN"),
        exportOrder: 92,
        exportTitle: "VIEW BINDINGS",
      },
      // POPUP
      {
        key: "POPUP",
        group: "VIEWDATA",
        slot: "POPUP",
        aspect: "XML",
        label: "XML",
        kind: "xml",
        produce: (ctx) => Format.prettifyXml(getSlotXml(ctx, "POPUP")),
        enabled: (ctx) => slotFilled(ctx, "POPUP"),
        exportOrder: 100,
        // Every slot has a sub-view called "XML", so the export title
        // has to name the slot - the default (the label) would produce
        // three sections called "XML".
        exportTitle: "POPUP",
      },
      {
        key: "POPUP_MODEL",
        group: "VIEWDATA",
        slot: "POPUP",
        aspect: "MODEL",
        label: "Model",
        kind: "json",
        produce: (ctx) =>
          Format.toJson(getModelJson(ViewSlots.getView(ctx, "POPUP"))),
        enabled: (ctx) => hasModelData(ctx, "POPUP"),
        exportOrder: 101,
        exportTitle: "POPUP MODEL",
      },
      {
        key: "POPUP_BINDINGS",
        group: "VIEWDATA",
        slot: "POPUP",
        aspect: "BINDINGS",
        label: "Bindings",
        kind: "text",
        produce: (ctx) => Inspect.formatBindings(ctx, "POPUP"),
        enabled: (ctx) => hasModelData(ctx, "POPUP"),
        exportOrder: 102,
        exportTitle: "POPUP BINDINGS",
      },
      // POPOVER
      {
        key: "POPOVER",
        group: "VIEWDATA",
        slot: "POPOVER",
        aspect: "XML",
        label: "XML",
        kind: "xml",
        produce: (ctx) => Format.prettifyXml(getSlotXml(ctx, "POPOVER")),
        enabled: (ctx) => slotFilled(ctx, "POPOVER"),
        exportOrder: 110,
        exportTitle: "POPOVER",
      },
      {
        key: "POPOVER_MODEL",
        group: "VIEWDATA",
        slot: "POPOVER",
        aspect: "MODEL",
        label: "Model",
        kind: "json",
        produce: (ctx) =>
          Format.toJson(getModelJson(ViewSlots.getView(ctx, "POPOVER"))),
        enabled: (ctx) => hasModelData(ctx, "POPOVER"),
        exportOrder: 111,
        exportTitle: "POPOVER MODEL",
      },
      {
        key: "POPOVER_BINDINGS",
        group: "VIEWDATA",
        slot: "POPOVER",
        aspect: "BINDINGS",
        label: "Bindings",
        kind: "text",
        produce: (ctx) => Inspect.formatBindings(ctx, "POPOVER"),
        enabled: (ctx) => hasModelData(ctx, "POPOVER"),
        exportOrder: 112,
        exportTitle: "POPOVER BINDINGS",
      },
      // The nested slots carry no model of their own - they inherit
      // MAIN's by UI5 propagation, so only the XML is an aspect here.
      {
        key: "NEST1",
        group: "VIEWDATA",
        slot: "NEST",
        aspect: "XML",
        label: "XML",
        kind: "xml",
        produce: (ctx) => Format.prettifyXml(getSlotXml(ctx, "NEST")),
        rendered: (ctx) =>
          Format.prettifyXml(
            getRenderedContent(ViewSlots.getView(ctx, "NEST")),
          ),
        enabled: (ctx) => slotFilled(ctx, "NEST"),
        exportOrder: 120,
        exportTitle: "NEST1",
      },
      {
        key: "NEST2",
        group: "VIEWDATA",
        slot: "NEST2",
        aspect: "XML",
        label: "XML",
        kind: "xml",
        produce: (ctx) => Format.prettifyXml(getSlotXml(ctx, "NEST2")),
        rendered: (ctx) =>
          Format.prettifyXml(
            getRenderedContent(ViewSlots.getView(ctx, "NEST2")),
          ),
        enabled: (ctx) => slotFilled(ctx, "NEST2"),
        exportOrder: 121,
        exportTitle: "NEST2",
      },
      // The picked control belongs to this group - going from a control
      // on screen to the attribute that feeds it is the same question
      // the bindings answer from the other end - but it is the one entry
      // here that is NOT about a slot, so it hides the slot selector.
      {
        key: "PICK",
        group: "VIEWDATA",
        aspect: "PICK",
        label: "Picked Control",
        kind: "text",
        produce: (ctx) =>
          Picker.lastReport(ctx) ||
          'No control picked yet - press "Pick Control", then click any' +
            " control in the app.",
        searchable: true,
      },

      // -------- Search --------
      // The cross-tab search as a tab of its own. It used to be a
      // permanent field in the dialog's sub-header, and the result
      // silently replaced whatever tab was open underneath - which read
      // as the tab's own content having changed. As a tab, entering and
      // leaving the result is the same navigation as everywhere else.
      {
        key: "SEARCH",
        group: "SEARCH",
        label: "Search",
        // Rendered by the dialog, not by produce(): the result depends
        // on the entered term, which lives in the dialog model.
        kind: "search",
        produce: () => "",
        // The search must not scan its own result.
        searchable: false,
      },

      // -------- System --------
      {
        key: "ENV",
        group: "SYSTEM",
        label: "Environment",
        kind: "text",
        produce: (ctx) => Inspect.formatEnvironment(ctx),
        // First section of the export on purpose: versions, UI5
        // distribution, launchpad and device are what a reader of a
        // shared report needs before anything else, and asking for them
        // is the standard first reply to a bug report.
        exportOrder: 10,
      },
      {
        key: "REGISTRY",
        group: "SYSTEM",
        label: "Registry",
        kind: "text",
        produce: (ctx) => Inspect.formatRegistry(ctx),
        exportOrder: 61,
      },
      {
        key: "SOURCE",
        group: "SYSTEM",
        label: "ABAP Source",
        // Not the code editor: the ADT endpoint renders the class itself,
        // framed by the dialog (see devtools/AbapSource.js).
        kind: "source",
        produce: () => "",
        // The class source travels in the export, but it is fetched
        // asynchronously and passed in - Report.js places it, not this.
        searchable: false,
      },
    ];

    const byKey = new Map(TABS.map((tab) => [tab.key, tab]));

    // ------------------------------------------------------------------
    // Lookup
    // ------------------------------------------------------------------

    function get(tabKey) {
      return byKey.get(tabKey);
    }

    function isKnown(tabKey) {
      return Boolean(tabKey && byKey.has(tabKey));
    }

    function isEnabled(ctx, tab) {
      if (!tab) return false;
      try {
        return tab.enabled ? Boolean(tab.enabled(ctx)) : true;
      } catch {
        // A source that throws while deciding whether it has anything to
        // show must not take the whole tab strip with it.
        return false;
      }
    }

    function groupOf(tabKey) {
      return get(tabKey)?.group || DEFAULT_GROUP;
    }

    // The tabs of a group that have something to show right now, in
    // table order.
    function enabledTabs(ctx, groupKey) {
      return TABS.filter(
        (tab) => tab.group === groupKey && isEnabled(ctx, tab),
      );
    }

    // The tab a group opens on when it is selected without a specific
    // sub-view - the first one that is enabled.
    function firstTabOf(ctx, groupKey) {
      // find( ) stops at the first hit: enabledTabs( ) would run every
      // probe of the group to hand back one entry
      const first = TABS.find(
        (tab) => tab.group === groupKey && isEnabled(ctx, tab),
      );
      return first?.key || "";
    }

    // The slots that hold something, in SLOTS order. Drives the slot
    // selector of View & Data; empty slots are not offered at all.
    function enabledSlots(ctx) {
      const available = new Set(
        enabledTabs(ctx, "VIEWDATA")
          .filter((tab) => tab.slot)
          .map((tab) => tab.slot),
      );
      return SLOTS.filter((slot) => available.has(slot.key));
    }

    // The aspects available for one slot, in ASPECTS order.
    function aspectsOfSlot(ctx, slotKey) {
      return enabledTabs(ctx, "VIEWDATA")
        .filter((tab) => tab.slot === slotKey)
        .sort((a, b) => ASPECTS.indexOf(a.aspect) - ASPECTS.indexOf(b.aspect));
    }

    // The tab for a (slot, aspect) pair, falling back to the slot's
    // first available aspect - switching from Popup/Model to a slot that
    // has no model must land somewhere rather than nowhere.
    function tabFor(ctx, slotKey, aspect) {
      const aspects = aspectsOfSlot(ctx, slotKey);
      const exact = aspects.find((tab) => tab.aspect === aspect);
      return (exact || aspects[0])?.key || "";
    }

    // ------------------------------------------------------------------
    // Content
    // ------------------------------------------------------------------

    // The finished display string of a tab. Guarded: one broken source
    // may not blank the dialog, and the message says which tab broke.
    function render(ctx, tabKey) {
      const tab = get(tabKey);
      if (!tab) return "";
      try {
        return tab.produce(ctx) ?? "";
      } catch (e) {
        return `(${tab.label} could not be rendered: ${e?.message || e})`;
      }
    }

    // The post-XML-templating variant, for the tabs that have one.
    function renderTemplated(ctx, tabKey) {
      const tab = get(tabKey);
      if (!tab?.rendered) return "";
      try {
        return tab.rendered(ctx) || "";
      } catch {
        return "";
      }
    }

    // Every tab the cross-tab search looks at. A tab that is disabled
    // right now holds nothing, so searching it would only cost time.
    function searchableTabs(ctx) {
      return TABS.filter(
        (tab) => tab.searchable !== false && isEnabled(ctx, tab),
      );
    }

    // Every tab the export carries, in exportOrder. `inExport` is the
    // second gate, for content that exists but says nothing worth
    // shipping (a model diff without payload recording).
    function exportTabs(ctx) {
      return TABS.filter((tab) => {
        if (tab.exportOrder === undefined) return false;
        if (!isEnabled(ctx, tab)) return false;
        try {
          return tab.inExport ? Boolean(tab.inExport(ctx)) : true;
        } catch {
          return false;
        }
      }).sort((a, b) => a.exportOrder - b.exportOrder);
    }

    function exportTitle(tab) {
      return tab.exportTitle || tab.label.toUpperCase();
    }

    // ------------------------------------------------------------------
    // Cross-tab search
    // ------------------------------------------------------------------

    // Hits reported per tab. A term that matches a whole model would
    // otherwise bury the tabs that matched it once.
    const MAX_HITS_PER_TAB = 20;

    // The name a hit is reported under. A View & Data tab needs its slot
    // to be identifiable at all - three slots have a sub-view called
    // "XML", and "[XML] 4 hits" would say nothing about where to look.
    function searchLabel(tab) {
      const group = GROUPS.find((entry) => entry.key === tab.group);
      const slot = SLOTS.find((entry) => entry.key === tab.slot);
      const parts = [group?.label || tab.group];
      if (slot) parts.push(slot.label);
      parts.push(tab.label);
      return parts.join(" > ");
    }

    // Search every tab at once and report which of them contain the term.
    // With more than twenty views, "where does CUSTOMER appear?" is a
    // question the dialog could not answer at all - the developer had to
    // open each one and use the editor's own find.
    //
    // Tabs.render is guarded per tab, so one throwing source can never
    // blank the whole result.
    function search(ctx, term) {
      const needle = String(term || "").toLowerCase();
      if (!needle) return "(enter a search term)";
      const sections = [];
      let totalHits = 0;

      for (const tab of searchableTabs(ctx)) {
        const text = render(ctx, tab.key);
        if (!text) continue;
        const lines = String(text).split("\n");
        const hits = [];
        for (let i = 0; i < lines.length; i += 1) {
          if (!lines[i].toLowerCase().includes(needle)) continue;
          hits.push(`    ${String(i + 1).padStart(5)}: ${lines[i].trim()}`);
          if (hits.length >= MAX_HITS_PER_TAB) break;
        }
        if (!hits.length) continue;
        totalHits += hits.length;
        sections.push(
          `  [${searchLabel(tab)}]  ${hits.length}` +
            `${hits.length >= MAX_HITS_PER_TAB ? "+" : ""} hit(s)`,
        );
        sections.push(...hits);
        sections.push("");
      }

      const head = [
        `Search for "${term}" across every tab`,
        "",
        totalHits
          ? `${totalHits} hit(s) - the tab is named in brackets.`
          : "(no hit in any tab)",
        "",
      ];
      return head.concat(sections).join("\n");
    }

    return {
      GROUPS,
      SLOTS,
      ASPECTS,
      DEFAULT_GROUP,
      get,
      isKnown,
      isEnabled,
      groupOf,
      enabledTabs,
      firstTabOf,
      enabledSlots,
      aspectsOfSlot,
      tabFor,
      render,
      renderTemplated,
      search,
      searchableTabs,
      exportTabs,
      exportTitle,
      // exposed for the unit specs
      _internals: { TABS, getSlotXml, hasModelData, searchLabel },
    };
  },
);
