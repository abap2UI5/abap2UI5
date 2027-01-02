sap.ui.define(
  [
    "sap/ui/core/Control",
    "z2ui5/core/Lib",
    "z2ui5/core/Env",
    "z2ui5/core/ViewSlots",
    "z2ui5/core/Context",
    "z2ui5/cc/lib",
  ],
  (Control, Lib, Env, ViewSlots, Context, CcLib) => {
    "use strict";

    // Invisible companion control for a sap.ui.table.Table (referenced via
    // tableId): saves the user's filters and sort order before each
    // roundtrip and re-applies them - including the column indicators -
    // when the response rebuilt the table binding, which would otherwise
    // lose them.
    //
    // The restored string is the column's filterValue, which
    // sap.ui.table.Column#_getFilter parses back when the user submits it
    // again from the column menu - so it is written in that grammar: "="
    // for EQ, "!=" for NE, "from..to" for BT, "v*" / "*v" for StartsWith /
    // EndsWith. EQ needs its "=": a bare value is read as Contains on a
    // string filter type, which is also the default when the column sets
    // none (Column._DEFAULT_FILTER_TYPE), and as defaultFilterOperator when
    // the column sets one - "=v" is EQ for every type, 1.71 included.
    const opSymbols = {
      EQ: "=",
      NE: "!=",
      LT: "<",
      LE: "<=",
      GT: ">",
      GE: ">=",
    };
    const filterDisplayFns = {
      Contains: (v) => `*${v ?? ""}*`,
      StartsWith: (v) => `${v ?? ""}*`,
      EndsWith: (v) => `*${v ?? ""}`,
    };

    // A few indicators cost less to scan directly. For many, group the
    // columns once per restore (several columns may display one property).
    function columnIndex(columns, count, property) {
      if (count < 16 || columns.length < 32) return null;
      const index = new Map();
      for (const column of columns) {
        const path = property(column);
        let matches = index.get(path);
        if (!matches) {
          matches = [];
          index.set(path, matches);
        }
        matches.push(column);
      }
      return index;
    }

    const UITableExt = Control.extend("z2ui5.cc.UITableExt", {
      metadata: {
        properties: {
          tableId: {
            type: "string",
          },
        },
      },

      init() {
        this._unhooks = [
          CcLib.hookCallback(this, "onBeforeRoundtrip", "readBackend"),
          // onAfterRENDERING, not onAfterRoundtrip: the latter fires
          // right after the request DISPATCH (see View1.eB), long before a
          // rebuild could have produced the fresh unfiltered binding this
          // re-apply exists for - the pass was unreachable there. After the
          // rendering the new binding exists and the compare below decides.
          CcLib.hookCallback(this, "onAfterRendering", "applyBackend"),
        ];
      },

      exit() {
        for (const unhook of this._unhooks) unhook();
      },

      // The table is resolved ONCE per pass here and handed down: every
      // _getTable( ) is a parent-chain walk over the five view slots
      // (ViewSlots.byIdOfOwner), and the two reads plus the two applies
      // used to walk it four times per roundtrip.
      readBackend() {
        const table = this._getTable();
        // A restore still waiting for this table's first rendering (a tab
        // not opened, a closed popup): its binding does not carry the
        // snapshot yet, and a table without DOM cannot have been filtered
        // or sorted by the user - there is nothing new to read. Read all
        // the same, the fresh empty binding replaced the snapshot the
        // deferral was going to apply, and the user's filter was gone.
        if (this._applyPending && this._pendingTable === table) return;
        // set by readFilter, which reads the binding under its own guard
        this._readPath = undefined;
        this.readFilter(table);
        this.readSort(table);
        // Kept on the component's context too: a view_display rebuild
        // destroys THIS companion with its view and the new one starts
        // without aFilters/aSorters - the snapshot on the instance alone
        // never reached the fresh binding it exists for. cc/Tree keeps its
        // expansion snapshot the same way. Keyed by slot AND table id (see
        // _stateKey), and the binding path goes with it (see _keptFor).
        const kept = this._tableStates();
        const key = this._stateKey();
        if (kept && key) {
          kept[key] = {
            filters: this.aFilters,
            sorters: this.aSorters,
            path: this._readPath,
          };
        }
      },

      // state.tableStates of the companion's context - null outside a
      // component, where there is nowhere to keep anything
      _tableStates() {
        return Context.of(this)?.state.tableStates ?? null;
      },

      // The key of this companion's snapshot: the slot it sits in plus the
      // table id. The id alone is LOCAL to a view or fragment - a table
      // "table" in MAIN and one in a popup both wrote kept["table"], the
      // companion that ran last won, and MAIN's rebuild then applied the
      // popup table's state (an unfiltered one is [], and filter([]) wiped
      // the MAIN filters this control exists to restore). The slot is the
      // one byIdOfOwner resolves the table in. Undefined without a table id.
      _stateKey() {
        const id = this.getProperty("tableId");
        if (!id) return undefined;
        const slot =
          ViewSlots.containingSlotKey(Context.of(this), this) ?? "MAIN";
        return `${slot}/${id}`;
      },

      // The predecessor's snapshot for this table - but only when it was
      // read from a binding of the same path. One app's screens reuse
      // local ids too, and the store is reset only on an app switch: the
      // NAME filter of screen 1's "table" landed on screen 2's "table", and
      // a Contains on a path that table does not have hid every row,
      // without a column showing the filter.
      // Runs in the deferred half (no try/catch around it): log, never throw.
      _keptFor(oTable) {
        try {
          const kept = this._tableStates()?.[this._stateKey()];
          if (!kept) return {};
          const path = oTable.getBinding()?.getPath?.();
          return kept.path === path ? kept : {};
        } catch (e) {
          Lib.logError(`UITableExt._keptFor failed${this._forTable()}`, e);
          return {};
        }
      },

      // The ONE apply path. There used to be a second, imperative one -
      // setFilter( )/setSort( ) with their own _applyToTable deferral - and it
      // lost its last caller when the hooks moved to readBackend/applyBackend:
      // nothing in bundle/webapp called it, and no backend-driven control call
      // can (it is not in the ControlCall whitelists). All it still pinned was
      // a deferral the app never takes, while the dedupe below - the one the
      // app runs on every roundtrip - went unpinned. Re-apply stays here.
      applyBackend() {
        try {
          const oTable = this._getTable();
          if (!oTable) return;
          // One deferral for both applies, and none while one is already
          // waiting: whenRendered leaves a rendering delegate on a table
          // without DOM (a collapsed tab, a closed popup) until it fires,
          // and two of them per roundtrip piled up on such a table - all
          // firing, and re-applying, on the eventual render. The callback
          // reads the CURRENT filters/sorters when it runs, so the one
          // pending deferral applies what the latest readBackend recorded.
          // The deferral belongs to the table INSTANCE it was registered
          // on: a rebuild that replaces the table before it ever rendered
          // (a closed popup rebuilt, a tab never opened) takes the delegate
          // with the dead instance, and the flag alone would then latch
          // forever - no re-apply for the rest of the session.
          if (this._applyPending && this._pendingTable === oTable) return;
          this._applyPending = true;
          this._pendingTable = oTable;
          Lib.whenRendered(oTable, this, () => {
            // a deferral of an older instance that fires after all: the
            // pending one is the newer table's, and stays
            if (this._pendingTable !== oTable) return;
            this._applyPending = false;
            this._pendingTable = null;
            // a companion created by the rebuild has read nothing yet -
            // what its predecessor read is on the context
            const kept = this._keptFor(oTable);
            this._applyGuarded(
              oTable,
              this.aFilters ?? kept.filters,
              "_applyFilters",
            );
            this._applyGuarded(
              oTable,
              this.aSorters ?? kept.sorters,
              "_applySorters",
            );
          });
        } catch (e) {
          this._applyPending = false;
          this._pendingTable = null;
          Lib.logError(`UITableExt.applyBackend failed${this._forTable()}`, e);
        }
      },

      // The deferred half of applyBackend runs outside its try/catch (a
      // later onAfterRendering); guard each apply on its own so a throw
      // is logged (log, never throw) and the other apply still runs.
      _applyGuarded(oTable, aValues, method) {
        try {
          this[method](oTable, aValues);
        } catch (e) {
          Lib.logError(`UITableExt.${method} failed${this._forTable()}`, e);
        }
      },

      // The tail of every log line: which table - a view with two tables
      // has two companions, and the line has to say whose apply failed.
      _forTable() {
        return ` for tableId '${this.getProperty("tableId")}'`;
      },

      _getTable() {
        return ViewSlots.byIdOfOwner(this, this.getProperty("tableId"));
      },

      readFilter(oTable) {
        try {
          // no fallback lookup: readBackend( ) already resolved the table,
          // and a second walk cannot find what the first did not
          const binding = oTable?.getBinding();
          // Remember the binding object we read from so the re-apply pass
          // can skip when that same binding is still in place (see
          // _applyFilters).
          this._filterBinding = binding;
          // the path the snapshot was read from (see _keptFor)
          this._readPath = binding?.getPath?.();
          // the release-dependent read (getFilters since 1.96, the private
          // aFilters before) lives in core/Env.js like every other one
          this.aFilters = Env.controlFilters(binding);
        } catch (e) {
          Lib.logError(`UITableExt.readFilter failed${this._forTable()}`, e);
        }
      },

      _applyFilters(oTable, aFilters) {
        if (!aFilters) return;
        const binding = oTable.getBinding();
        if (!binding) return;
        // The re-apply pass runs on onAfterRendering (see init), i.e. AFTER
        // a response may have rebuilt the table. When the binding is still
        // the exact object we read the filters from, it already carries
        // them and the column indicators are in sync - re-running
        // binding.filter() would re-evaluate the whole client dataset for
        // an identical result. Only re-apply when the binding was replaced
        // (a fresh view build produced a new, unfiltered binding).
        if (binding === this._filterBinding) return;
        // Nothing to restore: a fresh binding carries no control filter,
        // and filter([]) would still re-index the dataset and fire a
        // change for the identical result. (Not so for the sorters - an
        // empty list there is how a cleared view-defined sorter stays
        // cleared.)
        if (!aFilters.length) {
          this._filterBinding = binding;
          return;
        }
        // As CONTROL filters, which is what they were read as (readFilter,
        // Env.controlFilters) and what the column filter row applies. A
        // filter( ) without a type is the pre-1.x form UI5 keeps for old
        // callers: it sets the control filters AND empties the application
        // filters - the app's own `filters` of the binding, or the ones a
        // backend filter action set - so the rows the app had filtered out
        // were back after every rebuild.
        binding.filter(aFilters, "Control");
        // the NEW binding now carries these filters - remember it, or every
        // incidental re-render until the next roundtrip (theme, density, a
        // popup re-rendering the page) re-filtered the whole dataset again
        this._filterBinding = binding;
        const columns = oTable.getColumns();
        const byPath = columnIndex(columns, aFilters.length, (col) =>
          col.getFilterProperty?.(),
        );

        for (const oFilter of aFilters) {
          // Multi-filter? Pick the inner filter for the column lookup.
          let sProperty = oFilter.sPath;
          if (!sProperty && oFilter.aFilters?.[0]) {
            sProperty = oFilter.aFilters[0].sPath;
          }
          if (!sProperty) continue;

          const operator = oFilter.sOperator;
          // Pick the most meaningful value to display in the column header.
          let vValue = oFilter.oValue1;
          if (vValue === undefined) vValue = oFilter.oValue2;
          if (vValue === undefined && oFilter.aFilters?.[0]) {
            vValue = oFilter.aFilters[0].oValue1;
          }

          // Choose how to format the column header label for this operator.
          // The column parses its filterValue back when the user submits
          // the menu's filter field again, and its grammar knows only the
          // operators below: anything else (NotContains, NotStartsWith,
          // NotEndsWith, NB, a multi-filter without an operator of its
          // own) written as a bare value came back as Contains - the
          // column is marked filtered with the field left empty instead.
          let displayFn;
          if (operator === "BT") {
            // "between" displays "from..to" - Column's own BT syntax.
            displayFn = (v) => {
              const from = Lib.toText(v);
              const to = Lib.toText(oFilter.oValue2);
              return `${from}..${to}`;
            };
          } else if (filterDisplayFns[operator]) {
            displayFn = filterDisplayFns[operator];
          } else if (opSymbols[operator]) {
            // the operator's prefix (e.g. "!=" for NE) + value
            const prefix = opSymbols[operator];
            displayFn = (v) => `${prefix}${Lib.toText(v)}`;
          }
          const display = displayFn ? displayFn(vValue) : "";

          for (const oCol of byPath ? byPath.get(sProperty) || [] : columns) {
            if (byPath || oCol.getFilterProperty?.() === sProperty) {
              oCol.setFilterValue(display);
              oCol.setFiltered(displayFn ? Boolean(display) : true);
            }
          }
        }
      },

      readSort(oTable) {
        try {
          const binding = oTable?.getBinding();
          // Same binding reference the sort re-apply checks against (see
          // _applySorters).
          this._sortBinding = binding;
          // Private member access: ListBinding has no public getter for the
          // active sorters (unlike getFilters for filters).
          this.aSorters = binding ? binding.aSorters : undefined;
        } catch (e) {
          Lib.logError(`UITableExt.readSort failed${this._forTable()}`, e);
        }
      },

      _applySorters(oTable, aSorters) {
        if (!aSorters) return;
        const binding = oTable.getBinding();
        if (!binding) return;
        // Same redundancy guard as _applyFilters: skip the re-sort when the
        // binding is unchanged since readSort - it still holds these sorters
        // and re-running binding.sort() would re-sort the whole dataset for
        // an identical result. Re-apply only after a binding rebuild.
        if (binding === this._sortBinding) return;
        binding.sort(aSorters);
        // same as _applyFilters: the re-applied binding is the one to skip
        // from now on
        this._sortBinding = binding;

        const columns = oTable.getColumns();
        const byPath = columnIndex(columns, aSorters.length, (col) =>
          col.getSortProperty?.(),
        );
        for (const [index, sorter] of aSorters.entries()) {
          for (const oCol of byPath
            ? byPath.get(sorter.sPath) || []
            : columns) {
            if (byPath || oCol.getSortProperty?.() === sorter.sPath) {
              // UI5 2.x has no `sorted` any more: the indicator follows
              // sortOrder alone there, and the call threw before it was set
              if (oCol.setSorted) oCol.setSorted(true);
              oCol.setSortOrder(
                sorter.bDescending ? "Descending" : "Ascending",
              );
              // setSortIndex is only available on some column variants.
              if (oCol.setSortIndex) oCol.setSortIndex(index);
            }
          }
        }
        if (aSorters.length) this._clearStaleSorted(columns, aSorters);
      },

      // A column the VIEW marks as sorted (its default order) got the
      // indicator back with every rebuild, next to the one the user had
      // sorted by instead: two columns with an arrow, the rows in the order
      // of one. UI5 takes it off every column a sort leaves out
      // (Column#sort), so does the re-apply. Not without a sorter: the
      // mark of a table the BACKEND sorts has none on the binding.
      _clearStaleSorted(columns, aSorters) {
        const paths = new Set(aSorters.map((sorter) => sorter.sPath));
        for (const oCol of columns) {
          if (paths.has(oCol.getSortProperty?.())) continue;
          if (oCol.setSorted) {
            if (oCol.getSorted?.()) oCol.setSorted(false);
          } else if ((oCol.getSortOrder?.() ?? "None") !== "None") {
            // UI5 2.x: the indicator follows sortOrder alone (see above)
            oCol.setSortOrder("None");
          }
        }
      },

      renderer: Lib.EMPTY_RENDERER,
    });
    return Env.ownClass(UITableExt);
  },
);
