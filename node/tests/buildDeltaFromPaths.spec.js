// @ts-check
const { test, expect } = require("@playwright/test");
const { loadLib } = require("./loadLibModule");

// Tests the real implementation shipped in bundle/webapp/core/Lib.js (loaded
// via a stubbed sap.ui.define) instead of a local copy that could drift.
const { Lib } = loadLib();
const _buildDeltaFromPaths = Lib.buildDeltaFromPaths;

// ── Test data ───────────────────────────────────────────────────────────
const SAMPLE_MODEL = {
  NAME: "Max Mustermann",
  STATUS: "ACTIVE",
  COUNT: 42,
  TABLE1: [
    { COL1: "A1", COL2: "B1", COL3: "C1" },
    { COL1: "A2", COL2: "B2", COL3: "C2" },
    { COL1: "A3", COL2: "B3", COL3: "C3" },
  ],
  TABLE2: [
    { FIELD: "X", VALUE: "100" },
    { FIELD: "Y", VALUE: "200" },
  ],
};

// ── 1. Simple properties ────────────────────────────────────────────────
test.describe("Simple property changes", () => {
  test("single scalar property", () => {
    const paths = new Set(["/NAME"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({ NAME: "Max Mustermann" });
  });

  test("multiple scalar properties", () => {
    const paths = new Set(["/NAME", "/STATUS"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      NAME: "Max Mustermann",
      STATUS: "ACTIVE",
    });
  });

  test("numeric scalar property", () => {
    const paths = new Set(["/COUNT"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({ COUNT: 42 });
  });
});

// ── 2. Table cell edits (delta) ─────────────────────────────────────────
test.describe("Table cell edits → __delta", () => {
  test("single cell edit", () => {
    const paths = new Set(["/TABLE1/0/COL1"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      TABLE1: { __delta: { 0: { COL1: "A1" } } },
    });
  });

  test("multiple cells in same row", () => {
    const paths = new Set(["/TABLE1/1/COL1", "/TABLE1/1/COL2"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      TABLE1: { __delta: { 1: { COL1: "A2", COL2: "B2" } } },
    });
  });

  test("cells in different rows", () => {
    const paths = new Set(["/TABLE1/0/COL1", "/TABLE1/2/COL3"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      TABLE1: {
        __delta: {
          0: { COL1: "A1" },
          2: { COL3: "C3" },
        },
      },
    });
  });

  test("cells in different tables", () => {
    const paths = new Set(["/TABLE1/0/COL1", "/TABLE2/1/VALUE"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      TABLE1: { __delta: { 0: { COL1: "A1" } } },
      TABLE2: { __delta: { 1: { VALUE: "200" } } },
    });
  });

  test("all cells in every row of a table", () => {
    const paths = new Set([
      "/TABLE1/0/COL1",
      "/TABLE1/0/COL2",
      "/TABLE1/0/COL3",
      "/TABLE1/1/COL1",
      "/TABLE1/1/COL2",
      "/TABLE1/1/COL3",
      "/TABLE1/2/COL1",
      "/TABLE1/2/COL2",
      "/TABLE1/2/COL3",
    ]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      TABLE1: {
        __delta: {
          0: { COL1: "A1", COL2: "B1", COL3: "C1" },
          1: { COL1: "A2", COL2: "B2", COL3: "C2" },
          2: { COL1: "A3", COL2: "B3", COL3: "C3" },
        },
      },
    });
  });
});

// ── 3. Mixed: scalars + table cells ─────────────────────────────────────
test.describe("Mixed changes (scalar + table)", () => {
  test("scalar and table cell together", () => {
    const paths = new Set(["/NAME", "/TABLE1/2/COL2"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      NAME: "Max Mustermann",
      TABLE1: { __delta: { 2: { COL2: "B3" } } },
    });
  });

  test("multiple scalars and multiple table cells", () => {
    const paths = new Set([
      "/NAME",
      "/STATUS",
      "/TABLE1/0/COL1",
      "/TABLE2/1/FIELD",
    ]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      NAME: "Max Mustermann",
      STATUS: "ACTIVE",
      TABLE1: { __delta: { 0: { COL1: "A1" } } },
      TABLE2: { __delta: { 1: { FIELD: "Y" } } },
    });
  });
});

// ── 4. Fallback: whole table / row-level paths ──────────────────────────
test.describe("Fallback paths → full value", () => {
  test("whole table path sends full array", () => {
    // e.g. model.setProperty("/TABLE1", newArray)
    const paths = new Set(["/TABLE1"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({ TABLE1: SAMPLE_MODEL.TABLE1 });
  });

  test("row-level path (2 parts) sends full array", () => {
    // e.g. model.setProperty("/TABLE1/0", newRow)
    const paths = new Set(["/TABLE1/0"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({ TABLE1: SAMPLE_MODEL.TABLE1 });
  });

  test("non-numeric index treated as simple property", () => {
    // e.g. "/TABLE1/abc" → parts = ["TABLE1","abc"], isNaN("abc") = true → else
    const paths = new Set(["/TABLE1/abc"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({ TABLE1: SAMPLE_MODEL.TABLE1 });
  });
});

// ── 5. Edge cases ───────────────────────────────────────────────────────
test.describe("Edge cases", () => {
  test("empty paths set returns empty delta", () => {
    const paths = new Set();
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({});
  });

  test("missing attribute returns undefined", () => {
    const paths = new Set(["/NONEXISTENT"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({ NONEXISTENT: undefined });
  });

  test("out-of-bounds row index returns undefined cell value", () => {
    const paths = new Set(["/TABLE1/99/COL1"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      TABLE1: { __delta: { 99: { COL1: undefined } } },
    });
  });

  test("missing column name returns undefined cell value", () => {
    const paths = new Set(["/TABLE1/0/NONEXISTENT"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      TABLE1: { __delta: { 0: { NONEXISTENT: undefined } } },
    });
  });

  test("struct member below a field ships the whole field value", () => {
    // "/TABLE1/0/COL1/deep" → COL1 carries something deeper, so the
    // whole current value at row 0 / COL1 is shipped as the leaf - that
    // always covers the deeper edit too.
    const paths = new Set(["/TABLE1/0/COL1/deep"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      TABLE1: { __delta: { 0: { COL1: "A1" } } },
    });
  });
});

// ── 5b. Tree table (nested sub-table) edits ─────────────────────────────
test.describe("Tree table nested edits → nested __delta", () => {
  const TREE_MODEL = {
    MT_TREE: [
      {
        USER: "Manager",
        ENABLED: false,
        VALIDATED: false,
        NODES: [
          { USER: "Employee 1", ENABLED: true, VALIDATED: false },
          { USER: "Employee 2", ENABLED: true, VALIDATED: false },
        ],
      },
    ],
  };

  test("checkbox on a tree child node ships a nested cell delta", () => {
    // UI5 tree table edit path: /MT_TREE/0/NODES/1/VALIDATED
    const paths = new Set(["/MT_TREE/0/NODES/1/VALIDATED"]);
    const result = _buildDeltaFromPaths(paths, TREE_MODEL);
    expect(result).toEqual({
      MT_TREE: {
        __delta: {
          0: { NODES: { __delta: { 1: { VALIDATED: false } } } },
        },
      },
    });
  });

  test("edit on a tree root node still uses a flat cell delta", () => {
    const paths = new Set(["/MT_TREE/0/VALIDATED"]);
    const result = _buildDeltaFromPaths(paths, TREE_MODEL);
    expect(result).toEqual({
      MT_TREE: { __delta: { 0: { VALIDATED: false } } },
    });
  });

  test("edits on several tree levels merge into one delta", () => {
    const paths = new Set([
      "/MT_TREE/0/ENABLED",
      "/MT_TREE/0/NODES/0/USER",
      "/MT_TREE/0/NODES/1/VALIDATED",
    ]);
    const result = _buildDeltaFromPaths(paths, TREE_MODEL);
    expect(result).toEqual({
      MT_TREE: {
        __delta: {
          0: {
            ENABLED: false,
            NODES: {
              __delta: {
                0: { USER: "Employee 1" },
                1: { VALIDATED: false },
              },
            },
          },
        },
      },
    });
  });

  test("two-level nesting ships only the innermost cell", () => {
    const DEEP_MODEL = {
      T_OUTER: [{ T_MID: [{ T_INNER: [{ VAL: "leaf" }] }] }],
    };
    const paths = new Set(["/T_OUTER/0/T_MID/0/T_INNER/0/VAL"]);
    const result = _buildDeltaFromPaths(paths, DEEP_MODEL);
    expect(result).toEqual({
      T_OUTER: {
        __delta: {
          0: {
            T_MID: {
              __delta: {
                0: { T_INNER: { __delta: { 0: { VAL: "leaf" } } } },
              },
            },
          },
        },
      },
    });
  });

  test("struct member inside a row ships the whole struct", () => {
    const STRUCT_MODEL = {
      T_TAB: [{ S_ADR: { CITY: "Berlin", ZIP: "10115" } }],
    };
    const paths = new Set(["/T_TAB/0/S_ADR/CITY"]);
    const result = _buildDeltaFromPaths(paths, STRUCT_MODEL);
    expect(result).toEqual({
      T_TAB: {
        __delta: { 0: { S_ADR: { CITY: "Berlin", ZIP: "10115" } } },
      },
    });
  });

  test("leaf edit on a subtable field wins over its nested delta", () => {
    // e.g. setProperty("/MT_TREE/0/NODES", newArray) after a cell edit:
    // the whole current sub-table replaces the queued nested delta.
    const paths = new Set([
      "/MT_TREE/0/NODES/1/VALIDATED",
      "/MT_TREE/0/NODES",
    ]);
    const result = _buildDeltaFromPaths(paths, TREE_MODEL);
    expect(result).toEqual({
      MT_TREE: { __delta: { 0: { NODES: TREE_MODEL.MT_TREE[0].NODES } } },
    });
  });

  test("nested edit after a whole subtable value keeps the whole value", () => {
    const paths = new Set([
      "/MT_TREE/0/NODES",
      "/MT_TREE/0/NODES/1/VALIDATED",
    ]);
    const result = _buildDeltaFromPaths(paths, TREE_MODEL);
    expect(result).toEqual({
      MT_TREE: { __delta: { 0: { NODES: TREE_MODEL.MT_TREE[0].NODES } } },
    });
  });
});

// ── 6. Row insert/delete scenarios ──────────────────────────────────────
test.describe("Row insert/delete scenarios", () => {
  test("cell edit after rows were added (backend roundtrip reset)", () => {
    // Simulates: backend added 2 new rows, user edits cell in new row
    const xxAfterInsert = {
      TABLE1: [
        { COL1: "A1", COL2: "B1" },
        { COL1: "A2", COL2: "B2" },
        { COL1: "A3", COL2: "B3" },
        { COL1: "NEW1", COL2: "NEW_B1" }, // inserted by backend
        { COL1: "NEW2", COL2: "NEW_B2" }, // inserted by backend
      ],
    };
    // After roundtrip, Set was reset. User now edits cell in new row 3:
    const paths = new Set(["/TABLE1/3/COL2"]);
    const result = _buildDeltaFromPaths(paths, xxAfterInsert);
    expect(result).toEqual({
      TABLE1: { __delta: { 3: { COL2: "NEW_B1" } } },
    });
  });

  test("cell edit after rows were deleted (backend roundtrip reset)", () => {
    // Simulates: backend removed row 0, indices shifted
    const xxAfterDelete = {
      TABLE1: [
        { COL1: "A2", COL2: "B2" }, // was index 1, now index 0
        { COL1: "A3", COL2: "B3" }, // was index 2, now index 1
      ],
    };
    // After roundtrip reset, user edits row 0 (previously row 1):
    const paths = new Set(["/TABLE1/0/COL1"]);
    const result = _buildDeltaFromPaths(paths, xxAfterDelete);
    expect(result).toEqual({
      TABLE1: { __delta: { 0: { COL1: "A2" } } },
    });
  });

  test("full table replacement via setProperty sends complete array", () => {
    // Simulates client-side: model.setProperty("/TABLE1", newArray)
    const xxWithNewTable = {
      TABLE1: [{ COL1: "X1" }, { COL1: "X2" }],
    };
    const paths = new Set(["/TABLE1"]);
    const result = _buildDeltaFromPaths(paths, xxWithNewTable);
    expect(result).toEqual({
      TABLE1: [{ COL1: "X1" }, { COL1: "X2" }],
    });
  });
});

// ── 7. Overwrite behavior ───────────────────────────────────────────────
test.describe("Overwrite / priority behavior", () => {
  // If both a cell path AND a full-table path exist for the same attribute,
  // the full attribute always wins regardless of Set iteration order: both
  // read the same current model data, so the full array is a superset of
  // any cell delta and can never lose changes.
  test("full-table path after cell path overwrites delta with full array", () => {
    const paths = new Set(["/TABLE1/0/COL1", "/TABLE1"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({ TABLE1: SAMPLE_MODEL.TABLE1 });
  });

  test("cell path after full-table path keeps the full array", () => {
    const paths = new Set(["/TABLE1", "/TABLE1/0/COL1"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({ TABLE1: SAMPLE_MODEL.TABLE1 });
  });

  test("full array for one table does not affect the delta of another", () => {
    const paths = new Set(["/TABLE1", "/TABLE2/1/VALUE"]);
    const result = _buildDeltaFromPaths(paths, SAMPLE_MODEL);
    expect(result).toEqual({
      TABLE1: SAMPLE_MODEL.TABLE1,
      TABLE2: { __delta: { 1: { VALUE: "200" } } },
    });
  });
});

// ── 8. A table behind a data reference ──────────────────────────────────
test.describe("Table behind a data reference (/<attr>/*) → __delta on its node", () => {
  // an attribute TYPE REF TO data bound dereferenced is the node <attr>/*
  // of the model; the backend looks for the delta there
  const REF_MODEL = {
    MR_VIEW: { "*": [{ WERKS: "1000", ZZSELKZ: false }, { WERKS: "3000", ZZSELKZ: true }] },
    MR_STRUC: { "*": { TAB: [{ F: "a" }] } },
    MR_VALUE: { "*": "x" },
  };

  test("a cell edit is a __delta under the * node", () => {
    const result = _buildDeltaFromPaths(new Set(["/MR_VIEW/*/1/ZZSELKZ"]), REF_MODEL);
    expect(result).toEqual({ MR_VIEW: { "*": { __delta: { 1: { ZZSELKZ: true } } } } });
  });

  test("two cells of two rows share the node", () => {
    const result = _buildDeltaFromPaths(new Set(["/MR_VIEW/*/1/ZZSELKZ", "/MR_VIEW/*/0/WERKS"]), REF_MODEL);
    expect(result).toEqual({ MR_VIEW: { "*": { __delta: { 1: { ZZSELKZ: true }, 0: { WERKS: "1000" } } } } });
  });

  test("the whole attribute wins in either order, and the model is not written", () => {
    const before = JSON.stringify(REF_MODEL);
    for (const order of [["/MR_VIEW", "/MR_VIEW/*/1/ZZSELKZ"], ["/MR_VIEW/*/1/ZZSELKZ", "/MR_VIEW"]]) {
      expect(_buildDeltaFromPaths(new Set(order), REF_MODEL)).toEqual({ MR_VIEW: REF_MODEL.MR_VIEW });
    }
    expect(JSON.stringify(REF_MODEL)).toBe(before);
  });

  test("a structure or a value behind a reference still ships whole", () => {
    expect(_buildDeltaFromPaths(new Set(["/MR_STRUC/*/TAB/0/F"]), REF_MODEL)).toEqual({ MR_STRUC: REF_MODEL.MR_STRUC });
    expect(_buildDeltaFromPaths(new Set(["/MR_VALUE/*"]), REF_MODEL)).toEqual({ MR_VALUE: REF_MODEL.MR_VALUE });
  });
});

test("whole tables only cover their own cells, including nested edits", () => {
  const data = {
    T: [{ A: 1, CHILD: [{ K: 2 }] }],
    TT: [{ A: false, B: 0, C: "" }],
  };
  const paths = new Set(["/T/0/A", "/T", "/TT/0/A", "/T/0/CHILD/0/K", "/TT/0/B", "/TT/0/C"]);
  const delta = _buildDeltaFromPaths(paths, data);
  expect(delta.T).toBe(data.T);
  expect(delta.TT).toEqual({ __delta: { 0: { A: false, B: 0, C: "" } } });
});
