// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { loadEnv } = require("./loadLibModule");

// Tests the real bundle/webapp/cc/UITableExt.js. The control reads the active
// filters/sorters of a sap.ui.table before a roundtrip (onBeforeRoundtrip)
// and re-applies them after the re-render (onAfterRendering - only there
// does the rebuilt binding exist), so a view rebuild does not drop the
// column filter/sort state.
//
// Driven through the LIVE pair, readBackend / applyBackend - the two
// methods the hooks in init( ) call. The imperative setFilter( )/setSort( )
// these specs used to drive were unreachable in the app and are gone.
//
// Three behaviors are pinned here:
//   1. Preservation: when the table binding was replaced (e.g. a fresh view
//      build produced a new, unfiltered binding) the stored filters/sorters
//      are re-applied to the new binding and reflected on the columns.
//   2. Redundancy guard: when the binding is still the exact object the
//      state was read from, re-applying is skipped - it already carries the
//      filters/sorters and re-running binding.filter()/sort() would
//      re-evaluate the whole client dataset for an identical result.
//   3. Deferral dedupe: applyBackend defers ONE re-apply per roundtrip.
//      whenRendered leaves its delegate on a table without DOM until that
//      table renders, so two deferrals piled up there and both fired.

// Minimal Control.extend stub: returns a constructor whose prototype carries
// the control's methods, so the specs can instantiate it and call them.
function controlStub() {
  return {
    extend(_name, def) {
      function Ctrl() {}
      Object.assign(Ctrl.prototype, def);
      return Ctrl;
    },
  };
}

// `deferRender: true` keeps the whenRendered callbacks pending (as UI5 does
// for a table without DOM - a collapsed tab, a closed popup) so a spec can
// count them and run them itself.
function load({ deferRender = false, slotOf = () => "MAIN" } = {}) {
  const errors = [];
  const pendingRenders = [];
  const callbacks = { onBeforeRoundtrip: [], onAfterRendering: [] };
  const z2ui5 = {};
  // The currently resolvable MAIN-view table; tests set it via setTable.
  let currentTable = null;
  const ctx = { state: { tableStates: Object.create(null) } };

  const Lib = {
    toText: (v) => (v == null ? "" : String(v)),
    logError: (m) => errors.push(m),
    registerCallback: (name, fn) => {
      (callbacks[name] = callbacks[name] || []).push(fn);
    },
    unregisterCallback: (name, fn) => {
      if (callbacks[name])
        callbacks[name] = callbacks[name].filter((f) => f !== fn);
    },
    hookCallback(owner, name, method) {
      const bound = owner[method].bind(owner);
      this.registerCallback(name, bound);
      return () => this.unregisterCallback(name, bound);
    },
    // Simulate an already-rendered control: run the work immediately -
    // unless the spec asked for the not-yet-rendered case.
    whenRendered: (_control, _owner, fn) => {
      if (deferRender) pendingRenders.push(fn);
      else fn();
    },
  };

  const ViewSlots = {
    // the slot the companion sits in - the first half of its snapshot key
    containingSlotKey: (_ctx, owner) => slotOf(owner),
    byId: (key) => (key === "MAIN" ? currentTable : undefined),
    // UITableExt resolves the table in its own slot; the companion sits in
    // MAIN in this test, so return the current table.
    byIdOfOwner: () => currentTable,
  };

  const { module: Ext } = loadModule("cc/UITableExt.js", {
    deps: {
      "sap/ui/core/Control": controlStub(),
      "z2ui5/core/Lib": Lib,
      // the stub carries the controls' helpers too (cc/lib)
      "z2ui5/cc/lib": Lib,
      // the real release bridge: getFilters("Control") where the binding
      // has it (1.96+), the private aFilters before
      "z2ui5/core/Env": loadEnv().Env,
      "z2ui5/core/ViewSlots": ViewSlots,
      // the companion's component context, where the snapshot outlives
      // the companion instance
      "z2ui5/core/Context": { of: () => ctx },
    },
    sandbox: { z2ui5 },
  });

  return {
    Ext,
    errors,
    callbacks,
    pendingRenders,
    flushRenders: () => {
      const fns = pendingRenders.splice(0);
      for (const fn of fns) fn();
    },
    setTable: (t) => {
      currentTable = t;
    },
    tableStates: ctx.state.tableStates,
  };
}

function makeExt(env) {
  const ext = new env.Ext();
  ext.getProperty = (name) => (name === "tableId" ? "TABLE1" : undefined);
  return ext;
}

// A fake sap.ui.table column that records the indicator setters the control
// calls on it.
function makeColumn(prop) {
  const state = {};
  return {
    state,
    getFilterProperty: () => prop,
    getSortProperty: () => prop,
    setFilterValue: (v) => (state.filterValue = v),
    setFiltered: (v) => (state.filtered = v),
    setSorted: (v) => (state.sorted = v),
    setSortOrder: (v) => (state.sortOrder = v),
    setSortIndex: (v) => (state.sortIndex = v),
  };
}

// A fake ListBinding that records filter()/sort() invocations.
function makeBinding({ filters = [], sorters = [], path = "/TAB" } = {}) {
  const calls = {
    filter: 0,
    sort: 0,
    lastFilters: null,
    lastFilterType: null,
    lastSorters: null,
  };
  return {
    aSorters: sorters,
    getPath: () => path,
    // the real ListBinding answers the CONTROL filters (what the column
    // filter row applies) only for "Control"; "Application" is the app's own
    // binding filters, which the fixture leaves empty - asking for the wrong
    // type reads [] and restores nothing after a rebuild
    getFilters: (type) => (type === "Control" ? filters : []),
    filter(f, type) {
      calls.filter++;
      calls.lastFilters = f;
      calls.lastFilterType = type;
    },
    sort(s) {
      calls.sort++;
      calls.lastSorters = s;
    },
    calls,
  };
}

// A fake table whose binding can be swapped (table._binding) to simulate a
// view rebuild that produced a fresh binding.
function makeTable(binding, columns) {
  const t = { _binding: binding, getColumns: () => columns };
  t.getBinding = () => t._binding;
  return t;
}

test.describe("callback registration", () => {
  test("init registers and exit unregisters the roundtrip hooks", () => {
    const env = load();
    const ext = makeExt(env);
    ext.init();
    expect(env.callbacks.onBeforeRoundtrip).toHaveLength(1);
    // the re-apply pass hooks onAfterRENDERING, not onAfterRoundtrip: the
    // latter fires right after the request dispatch, before any rebuild
    expect(env.callbacks.onAfterRendering).toHaveLength(1);
    ext.exit();
    expect(env.callbacks.onBeforeRoundtrip).toHaveLength(0);
    expect(env.callbacks.onAfterRendering).toHaveLength(0);
  });
});

test.describe("filter preservation across a binding rebuild", () => {
  test("a companion re-created by the rebuild applies its predecessor's snapshot", () => {
    // view_display destroys the companion with its view: the one that runs
    // the re-apply is a NEW instance that never read anything
    const env = load();
    const col = makeColumn("NAME");
    const b0 = makeBinding({
      filters: [{ sPath: "NAME", sOperator: "EQ", oValue1: "Bob" }],
      sorters: [{ sPath: "NAME", bDescending: true }],
    });
    const table0 = makeTable(b0, [col]);
    env.setTable(table0);
    const before = makeExt(env);
    before.init();
    before.readBackend();
    before.exit();

    const b1 = makeBinding({ filters: [] });
    env.setTable(makeTable(b1, [col]));
    const after = makeExt(env);
    after.init();
    after.applyBackend();

    expect(b1.calls.filter).toBe(1);
    expect(b1.calls.lastFilters).toEqual([
      { sPath: "NAME", sOperator: "EQ", oValue1: "Bob" },
    ]);
    expect(b1.calls.sort).toBe(1);
    expect(col.state.filtered).toBe(true);
  });

  // The table id is local to its view or fragment: MAIN and a popup may
  // both hold a "TABLE1". Keyed by the id alone, the companion that read
  // last won - an unfiltered popup table left [] behind, and MAIN's rebuild
  // applied filter([]), wiping the filters this control exists to restore.
  test("a same-id table in a popup does not overwrite MAIN's snapshot", () => {
    const env = load({ slotOf: (owner) => owner._slot });
    const col = makeColumn("NAME");
    const mainFilters = [{ sPath: "NAME", sOperator: "EQ", oValue1: "Bob" }];
    const main = makeExt(env);
    main._slot = "MAIN";
    env.setTable(makeTable(makeBinding({ filters: mainFilters }), [col]));
    main.readBackend();
    const popup = makeExt(env);
    popup._slot = "POPUP";
    env.setTable(makeTable(makeBinding({ filters: [] }), [col]));
    popup.readBackend();

    expect(Object.keys(env.tableStates).sort()).toEqual([
      "MAIN/TABLE1",
      "POPUP/TABLE1",
    ]);

    // MAIN is rebuilt: its new companion applies MAIN's filters
    const b1 = makeBinding({ filters: [] });
    env.setTable(makeTable(b1, [col]));
    const fresh = makeExt(env);
    fresh._slot = "MAIN";
    fresh.applyBackend();
    expect(b1.calls.lastFilters).toEqual(mainFilters);
  });

  // One app's screens reuse ids as well, and the store is reset only on an
  // app switch: a NAME filter of screen 1 applied to screen 2's table, bound
  // elsewhere, hid every row without a column showing why.
  test("a snapshot read from another binding path is not applied", () => {
    const env = load();
    const col = makeColumn("NAME");
    env.setTable(
      makeTable(
        makeBinding({
          filters: [{ sPath: "NAME", sOperator: "Contains", oValue1: "x" }],
          sorters: [{ sPath: "NAME", bDescending: false }],
        }),
        [col],
      ),
    );
    const before = makeExt(env);
    before.readBackend();

    const b1 = makeBinding({ path: "/OTHER" });
    env.setTable(makeTable(b1, [col]));
    const after = makeExt(env);
    after.applyBackend();

    expect(b1.calls.filter).toBe(0);
    expect(b1.calls.sort).toBe(0);
    expect(col.state.filtered).toBeUndefined();
  });

  test("re-applies stored filters to a fresh binding and flags the column", () => {
    const env = load();
    const ext = makeExt(env);
    const col = makeColumn("NAME");
    const b0 = makeBinding({
      filters: [{ sPath: "NAME", sOperator: "EQ", oValue1: "Bob" }],
    });
    const table = makeTable(b0, [col]);
    env.setTable(table);

    ext.readBackend();
    // Simulate a full view rebuild: a new, unfiltered binding takes over.
    const b1 = makeBinding({ filters: [] });
    table._binding = b1;
    ext.applyBackend();

    expect(b1.calls.filter).toBe(1);
    expect(b1.calls.lastFilters).toEqual([
      { sPath: "NAME", sOperator: "EQ", oValue1: "Bob" },
    ]);
    expect(col.state.filterValue).toBe("=Bob");
    expect(col.state.filtered).toBe(true);
    // as CONTROL filters: a filter( ) without a type also empties the
    // application filters - the app's own filters of the rebuilt binding
    expect(b1.calls.lastFilterType).toBe("Control");
  });

  test("reads the CONTROL filters - the ones the column filter row applies", () => {
    // sap.ui.table.Column.filter( ) applies the row as FilterType.Control;
    // "Application" (what was asked for) answers the app's binding filters,
    // so on every release with getFilters (>= 1.96) nothing was restored
    const env = load();
    const ext = makeExt(env);
    const col = makeColumn("NAME");
    const asked = [];
    const b0 = makeBinding();
    b0.getFilters = (type) => {
      asked.push(type);
      return type === "Control"
        ? [{ sPath: "NAME", sOperator: "EQ", oValue1: "Bob" }]
        : [{ sPath: "APP", sOperator: "EQ", oValue1: "own" }];
    };
    env.setTable(makeTable(b0, [col]));

    ext.readBackend();

    expect(asked).toEqual(["Control"]);
    expect(ext.aFilters).toEqual([
      { sPath: "NAME", sOperator: "EQ", oValue1: "Bob" },
    ]);
  });

  const displayCases = [
    {
      name: "EQ",
      filter: { sPath: "C", sOperator: "EQ", oValue1: "Bob" },
      display: "=Bob",
    },
    {
      name: "EQ on a number",
      filter: { sPath: "C", sOperator: "EQ", oValue1: 5 },
      display: "=5",
    },
    {
      name: "NE",
      filter: { sPath: "C", sOperator: "NE", oValue1: "Bob" },
      display: "!=Bob",
    },
    {
      name: "GT",
      filter: { sPath: "C", sOperator: "GT", oValue1: "5" },
      display: ">5",
    },
    {
      name: "Contains",
      filter: { sPath: "C", sOperator: "Contains", oValue1: "ab" },
      display: "*ab*",
    },
    {
      name: "StartsWith",
      filter: { sPath: "C", sOperator: "StartsWith", oValue1: "ab" },
      display: "ab*",
    },
    {
      name: "EndsWith",
      filter: { sPath: "C", sOperator: "EndsWith", oValue1: "ab" },
      display: "*ab",
    },
    {
      name: "BT",
      filter: { sPath: "C", sOperator: "BT", oValue1: "1", oValue2: "9" },
      display: "1..9",
    },
  ];

  for (const { name, filter, display } of displayCases) {
    test(`formats the ${name} column header as "${display}"`, () => {
      const env = load();
      const ext = makeExt(env);
      const col = makeColumn("C");
      const table = makeTable(makeBinding({ filters: [filter] }), [col]);
      env.setTable(table);

      ext.readBackend();
      table._binding = makeBinding({ filters: [] });
      ext.applyBackend();

      expect(col.state.filterValue).toBe(display);
      expect(col.state.filtered).toBe(true);
    });
  }

  test("resolves path and value from the inner filter of a multi-filter", () => {
    const env = load();
    const ext = makeExt(env);
    const col = makeColumn("NAME");
    const multi = {
      aFilters: [{ sPath: "NAME", sOperator: "Contains", oValue1: "x" }],
    };
    const table = makeTable(makeBinding({ filters: [multi] }), [col]);
    env.setTable(table);

    ext.readBackend();
    table._binding = makeBinding({ filters: [] });
    ext.applyBackend();

    // The outer (multi) filter has no operator the column grammar could
    // express: a bare "x" came back as Contains on the next submit, so the
    // column is only marked filtered and its field left empty.
    expect(col.state.filterValue).toBe("");
    expect(col.state.filtered).toBe(true);
  });

  // The column parses its filterValue back when the user submits the
  // field again; a bare value is Contains there. Written for an operator
  // the grammar cannot express, a NotContains came back as Contains.
  for (const operator of [
    "NotContains",
    "NotStartsWith",
    "NotEndsWith",
    "NB",
  ]) {
    test(`a restored ${operator} filter marks the column filtered with an empty field`, () => {
      const env = load();
      const ext = makeExt(env);
      const col = makeColumn("C");
      const filter = {
        sPath: "C",
        sOperator: operator,
        oValue1: "ab",
        oValue2: "z",
      };
      const table = makeTable(makeBinding({ filters: [filter] }), [col]);
      env.setTable(table);

      ext.readBackend();
      table._binding = makeBinding({ filters: [] });
      ext.applyBackend();

      expect(table._binding.calls.lastFilters).toEqual([filter]);
      expect(col.state.filterValue).toBe("");
      expect(col.state.filtered).toBe(true);
    });
  }
});

test.describe("sort preservation across a binding rebuild", () => {
  test("re-applies stored sorters to a fresh binding and flags the column", () => {
    const env = load();
    const ext = makeExt(env);
    const col = makeColumn("AGE");
    const b0 = makeBinding({ sorters: [{ sPath: "AGE", bDescending: true }] });
    const table = makeTable(b0, [col]);
    env.setTable(table);

    ext.readBackend();
    const b1 = makeBinding({ sorters: [] });
    table._binding = b1;
    ext.applyBackend();

    expect(b1.calls.sort).toBe(1);
    expect(col.state.sorted).toBe(true);
    expect(col.state.sortOrder).toBe("Descending");
    expect(col.state.sortIndex).toBe(0);
  });

  // The view marks its default sort column (sorted="true") - and every
  // rebuild brought that mark back beside the column the user sorted by.
  test("a column the view marks as sorted loses the mark to the user's sort", () => {
    const rebuild = (sorters, v2) => {
      const env = load();
      const ext = makeExt(env);
      const column = (prop, state) => {
        const col = makeColumn(prop);
        Object.assign(col.state, state);
        col.getSorted = () => Boolean(col.state.sorted);
        col.getSortOrder = () => col.state.sortOrder;
        if (v2) {
          delete col.setSorted;
          delete col.getSorted;
        }
        return col;
      };
      const view = () => [
        column("NAME", { sorted: true, sortOrder: "Ascending" }),
        column("AGE", { sortOrder: "None" }),
      ];
      env.setTable(makeTable(makeBinding({ sorters }), view()));
      ext.readBackend();
      const fresh = view();
      env.setTable(makeTable(makeBinding(), fresh));
      ext.applyBackend();
      expect(env.errors).toEqual([]);
      return fresh.map((col) =>
        v2 ? col.state.sortOrder : Boolean(col.state.sorted),
      );
    };
    const byAge = [{ sPath: "AGE", bDescending: true }];

    expect(rebuild(byAge, false)).toEqual([false, true]);
    expect(rebuild(byAge, true)).toEqual(["None", "Descending"]);
    // no sorter on the binding: the rows are in the backend's order, and
    // the mark in the view is the backend's too
    expect(rebuild([], false)).toEqual([true, false]);
  });

  // sap.ui.table.Column lost `sorted` with UI5 2.x
  test("restores the sort indicator of a column without setSorted", () => {
    const env = load();
    const ext = makeExt(env);
    const col = makeColumn("AGE");
    delete col.setSorted;
    const table = makeTable(
      makeBinding({ sorters: [{ sPath: "AGE", bDescending: true }] }),
      [col],
    );
    env.setTable(table);
    ext.readBackend();
    table._binding = makeBinding({ sorters: [] });
    ext.applyBackend();
    expect(col.state.sortOrder).toBe("Descending");
    expect(env.errors).toEqual([]);
  });
});

test.describe("redundancy guard: binding unchanged since read", () => {
  test("does not re-run binding.filter() and leaves columns untouched", () => {
    const env = load();
    const ext = makeExt(env);
    const col = makeColumn("NAME");
    const b0 = makeBinding({
      filters: [{ sPath: "NAME", sOperator: "EQ", oValue1: "Bob" }],
    });
    const table = makeTable(b0, [col]);
    env.setTable(table);

    ext.readBackend();
    ext.applyBackend(); // binding is still b0 -> redundant, must skip

    expect(b0.calls.filter).toBe(0);
    expect(col.state.filterValue).toBeUndefined();
    expect(col.state.filtered).toBeUndefined();
  });

  // A table nobody filtered: the fresh binding of a rebuild carries no
  // control filter either, and filter([]) would re-index the dataset and
  // fire a change for the identical result.
  test("a rebuild with no filter to restore does not call binding.filter()", () => {
    const env = load();
    const ext = makeExt(env);
    const col = makeColumn("NAME");
    env.setTable(makeTable(makeBinding(), [col]));
    ext.readBackend();

    const b1 = makeBinding();
    env.setTable(makeTable(b1, [col]));
    ext.applyBackend();
    ext.applyBackend(); // an incidental re-render

    expect(b1.calls.filter).toBe(0);
    // the sorters are applied all the same: an empty list is how a cleared
    // view-defined sorter stays cleared
    expect(b1.calls.sort).toBe(1);
  });

  // The guard has to follow the re-apply: after a rebuild the state was
  // written into the NEW binding, and that one is now the binding to skip.
  // It kept pointing at the binding readBackend saw, so every incidental
  // re-render until the next roundtrip (theme, density, a popup
  // re-rendering the page) re-filtered and re-sorted the whole dataset.
  test("a re-render after the re-apply does not filter or sort again", () => {
    const env = load();
    const ext = makeExt(env);
    const col = makeColumn("NAME");
    const b0 = makeBinding({
      filters: [{ sPath: "NAME", sOperator: "EQ", oValue1: "Bob" }],
      sorters: [{ sPath: "NAME", bDescending: true }],
    });
    const table = makeTable(b0, [col]);
    env.setTable(table);

    ext.readBackend();
    const b1 = makeBinding();
    table._binding = b1;
    ext.applyBackend(); // rebuild -> re-apply once
    ext.applyBackend(); // an incidental re-render of the same binding

    expect(b1.calls.filter).toBe(1);
    expect(b1.calls.sort).toBe(1);
  });

  test("does not re-run binding.sort() when the binding is unchanged", () => {
    const env = load();
    const ext = makeExt(env);
    const col = makeColumn("AGE");
    const b0 = makeBinding({ sorters: [{ sPath: "AGE", bDescending: false }] });
    const table = makeTable(b0, [col]);
    env.setTable(table);

    ext.readBackend();
    ext.applyBackend(); // binding is still b0 -> redundant, must skip

    expect(b0.calls.sort).toBe(0);
    expect(col.state.sorted).toBeUndefined();
  });
});

test.describe("one deferred re-apply per roundtrip", () => {
  // Every log line of the companion names its table: a view with two
  // tables has two companions, and "applyBackend failed" alone said
  // nothing about whose.
  test("a throwing apply is logged with the table id, never thrown", () => {
    const env = load();
    env.setTable({
      getBinding: () => {
        throw new Error("no binding");
      },
      getColumns: () => [],
    });
    const ext = makeExt(env);

    expect(() => ext.readBackend()).not.toThrow();

    expect(env.errors).toEqual([
      "UITableExt.readFilter failed for tableId 'TABLE1'",
      "UITableExt.readSort failed for tableId 'TABLE1'",
    ]);
  });

  test("a second applyBackend does not queue a second deferral", () => {
    // whenRendered leaves its delegate on a table WITHOUT DOM (a collapsed
    // tab, a closed popup) until that table renders. Two passes over such a
    // table piled up two deferrals and both fired - and re-applied - on the
    // eventual render.
    const env = load({ deferRender: true });
    const ext = makeExt(env);
    const col = makeColumn("NAME");
    const b0 = makeBinding({
      filters: [{ sPath: "NAME", sOperator: "EQ", oValue1: "Bob" }],
    });
    const table = makeTable(b0, [col]);
    env.setTable(table);

    ext.readBackend();
    ext.applyBackend();
    ext.applyBackend();
    expect(env.pendingRenders).toHaveLength(1);

    // the rebuild lands, then the table finally renders: the one pending
    // deferral applies what the latest readBackend recorded, once
    const b1 = makeBinding({ filters: [] });
    table._binding = b1;
    env.flushRenders();
    expect(b1.calls.filter).toBe(1);
    expect(col.state.filterValue).toBe("=Bob");
  });

  test("the next roundtrip defers again once the pending one has run", () => {
    // the guard must be released by the deferred callback, otherwise the
    // first render would be the last re-apply of the session
    const env = load({ deferRender: true });
    const ext = makeExt(env);
    const table = makeTable(makeBinding(), [makeColumn("NAME")]);
    env.setTable(table);

    ext.readBackend();
    ext.applyBackend();
    env.flushRenders();
    ext.applyBackend();
    expect(env.pendingRenders).toHaveLength(1);
  });
});

// The deferral flag belongs to the table INSTANCE it was registered on. A
// rebuild that replaced the table before it ever rendered (a closed popup
// rebuilt, a tab never opened) took whenRendered's delegate with the dead
// instance - and the flag alone then latched forever: no re-apply for the
// rest of the session, on every table the control resolved from then on.
test.describe("a deferral on a table that never rendered", () => {
  test("a replaced table instance gets a deferral of its own", () => {
    const env = load({ deferRender: true });
    const ext = makeExt(env);
    const col = makeColumn("NAME");
    const filters = [{ sPath: "NAME", sOperator: "EQ", oValue1: "Bob" }];
    const dead = makeTable(makeBinding({ filters }), [col]);
    env.setTable(dead);

    ext.readBackend();
    ext.applyBackend(); // deferred on `dead`, which never renders
    expect(env.pendingRenders).toHaveLength(1);

    // the rebuild produced a new table instance under the same id, with a
    // fresh unfiltered binding
    const b1 = makeBinding({ filters: [] });
    const rebuilt = makeTable(b1, [col]);
    env.setTable(rebuilt);
    ext.applyBackend();
    expect(env.pendingRenders).toHaveLength(2);

    // the new table renders: its deferral applies, once
    env.pendingRenders[1]();
    expect(b1.calls.filter).toBe(1);
    expect(col.state.filterValue).toBe("=Bob");

    // the dead table's deferral firing after all applies nothing - the
    // pending one is the newer table's
    env.pendingRenders[0]();
    expect(b1.calls.filter).toBe(1);

    // ... and the next roundtrip defers again, so the flag did not latch
    ext.applyBackend();
    expect(env.pendingRenders).toHaveLength(3);
  });

  // The next roundtrip reads the state before the response is applied. A
  // rebuilt table that has not rendered yet (a tab not opened, a closed
  // popup) still has its fresh, empty binding - read, that replaced the
  // snapshot the pending deferral was going to restore.
  test("a roundtrip before the rebuilt table rendered keeps what is to restore", () => {
    const env = load({ deferRender: true });
    const ext = makeExt(env);
    const col = makeColumn("NAME");
    const filters = [{ sPath: "NAME", sOperator: "EQ", oValue1: "Bob" }];
    env.setTable(makeTable(makeBinding({ filters }), [col]));
    ext.readBackend();

    // the rebuild: a new table with a fresh binding, not rendered
    const b1 = makeBinding({ filters: [] });
    env.setTable(makeTable(b1, [col]));
    ext.applyBackend();
    expect(env.pendingRenders).toHaveLength(1);

    // another roundtrip while it still waits
    ext.readBackend();
    ext.applyBackend();
    expect(env.pendingRenders).toHaveLength(1);

    env.flushRenders();
    expect(b1.calls.filter).toBe(1);
    expect(b1.calls.lastFilters).toEqual(filters);
    expect(col.state.filterValue).toBe("=Bob");
  });

  test("the same table instance still gets one deferral", () => {
    const env = load({ deferRender: true });
    const ext = makeExt(env);
    const table = makeTable(makeBinding(), [makeColumn("NAME")]);
    env.setTable(table);

    ext.readBackend();
    ext.applyBackend();
    ext.applyBackend();
    expect(env.pendingRenders).toHaveLength(1);
  });
});

test("many indicators restore duplicate columns with separate sort and filter paths", () => {
  const env = load();
  const ext = makeExt(env);
  const filters = Array.from({ length: 20 }, (_, i) => ({
    sPath: "F" + i, sOperator: "EQ", oValue1: String(i),
  }));
  const sorters = filters.map((_, i) => ({ sPath: "S" + i, bDescending: true }));
  const cols = Array.from({ length: 40 }, (_, i) => {
    const col = makeColumn("F" + (i % 20));
    col.getSortProperty = () => "S" + (19 - (i % 20));
    return col;
  });
  env.setTable(makeTable(makeBinding({ filters, sorters }), cols));
  ext.init();
  ext.readBackend();
  env.setTable(makeTable(makeBinding(), cols));
  ext.applyBackend();
  for (const [i, col] of cols.entries()) {
    expect(col.state.filterValue).toBe("=" + (i % 20));
    expect(col.state.sortIndex).toBe(19 - (i % 20));
    expect(col.state.sortOrder).toBe("Descending");
  }
  ext.exit();
});
