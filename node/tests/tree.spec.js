// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { specContext, contextStub, classEnv } = require("./loadLibModule");

// cc/Tree.js: keeps a sap.m.Tree's expand/collapse state across roundtrips.
// A rebuilt binding starts fully collapsed, so the companion snapshots the
// tree state before every roundtrip and restores it after the next render.
//
// The state lives in state.treeStates of the companion's component context
// (Context.of), keyed by the companion's slot plus tree_id, and that is
// where every rule this spec pins comes from:
//
//  - keyed by slot and tree_id, so a main-view tree and a tree in a popup
//    keep independent snapshots even when they share the local id;
//  - a snapshot carries its binding path and is restored only onto a
//    binding of the same path (another screen reusing the id);
//  - a snapshot is only overwritten when the binding is actually resolvable,
//    so a momentarily missing binding cannot wipe a still-valid one;
//  - a restore happens once per (snapshot, binding) pair, because
//    onAfterRendering also runs for a theme or density change and a restore
//    on one of those would collapse the user's own expansions back to the
//    last roundtrip;
//  - setTreeState only seeds an INITIAL state, so refresh(true) is what
//    actually applies it;
//  - resolution goes through ViewSlots.byIdOfOwner, not resolveById, so a
//    same-id tree in another open slot is never picked up;
//  - and every entry point logs rather than throws (AGENTS.md rule 10),
//    including a companion in no component at all (`context: false`,
//    Context.of answers null), which has nowhere to keep a snapshot.
function load({
  trees = {},
  treeStates = {},
  context = true,
  slotOf = () => "MAIN",
} = {}) {
  const errors = [];
  const callbacks = {};
  const lookups = [];
  const ctx = specContext({ treeStates });
  const Context = context
    ? contextStub(ctx)
    : { ...contextStub(ctx), of: () => null };

  const Lib = {
    logError: (m, e) => errors.push([m, e]),
    renderInvisibleSpan: () => {},
    registerCallback: (name, fn) => {
      (callbacks[name] ??= []).push(fn);
    },
    unregisterCallback: (name, fn) => {
      const list = callbacks[name] ?? [];
      const at = list.indexOf(fn);
      if (at !== -1) list.splice(at, 1);
    },
    hookCallback(owner, name, method) {
      const bound = owner[method].bind(owner);
      this.registerCallback(name, bound);
      return () => this.unregisterCallback(name, bound);
    },
  };
  const { module: TreeDef } = loadModule("cc/Tree.js", {
    deps: {
      "z2ui5/core/Env": classEnv,
      "sap/ui/core/Control": { extend: (_name, def) => def },
      "z2ui5/core/Lib": Lib,
      // the stub carries the controls' helpers too (cc/lib)
      "z2ui5/cc/lib": Lib,
      "z2ui5/core/ViewSlots": {
        // the slot the companion sits in; undefined falls back to MAIN
        containingSlotKey: (_ctx, owner) => slotOf(owner),
        byIdOfOwner: (owner, id) => {
          lookups.push([owner, id]);
          return trees[id] ?? null;
        },
      },
      "z2ui5/core/Context": Context,
    },
  });

  function instance(tree_id) {
    const inst = Object.create(TreeDef);
    inst._props = { tree_id };
    inst.getProperty = (k) => inst._props[k];
    inst.setProperty = (k, v) => (inst._props[k] = v);
    return inst;
  }

  // ctx.state.treeStates IS the seeded object (specContext assigns it), so
  // the spec reads the snapshots off the one the control writes
  return { instance, errors, callbacks, treeStates: ctx.state.treeStates, lookups };
}

// A tree binding recording what was done to it, and the sap.m.Tree that
// exposes it under the "items" aggregation.
function makeBinding(state = null, path = "/TREE") {
  const calls = [];
  return {
    calls,
    getPath: () => path,
    getCurrentTreeState: () => ({ of: state }),
    setTreeState: (s) => calls.push(["setTreeState", s]),
    refresh: (force) => calls.push(["refresh", force]),
  };
}

// a stored entry as setBackend writes it
function entry(treeState, path = "/TREE") {
  return { treeState, path };
}

function makeTree(binding) {
  return { getBinding: (name) => (name === "items" ? binding : null) };
}

test("init registers the onBeforeRoundtrip hook, exit removes it", () => {
  const { instance, callbacks } = load();
  const inst = instance("tree1");

  inst.init();
  expect(callbacks.onBeforeRoundtrip).toHaveLength(1);

  inst.exit();
  expect(callbacks.onBeforeRoundtrip).toHaveLength(0);
});

test("exit removes only this instance's hook", () => {
  const { instance, callbacks } = load();
  const a = instance("t1");
  const b = instance("t2");

  a.init();
  b.init();
  a.exit();

  expect(callbacks.onBeforeRoundtrip).toHaveLength(1);
});

test("setBackend snapshots the tree state under the tree_id", () => {
  const l = load({ trees: { tbl: makeTree(makeBinding("expanded")) } });

  l.instance("tbl").setBackend();

  expect(Object.keys(l.treeStates)).toEqual(["MAIN/tbl"]);
  expect(l.treeStates["MAIN/tbl"]).toEqual(entry({ of: "expanded" }));
});

// Two companions on one page must not share one slot.
test("two trees keep independent snapshots", () => {
  const l = load({
    trees: { a: makeTree(makeBinding("one")), b: makeTree(makeBinding("two")) },
  });

  l.instance("a").setBackend();
  l.instance("b").setBackend();

  expect(l.treeStates["MAIN/a"].treeState.of).toBe("one");
  expect(l.treeStates["MAIN/b"].treeState.of).toBe("two");
});

// The tree_id is local to its view or fragment: a MAIN tree and a popup
// tree may both be "tree". Keyed by the id alone, the companion that ran
// last overwrote the other's snapshot and MAIN's rebuild restored the
// popup tree's expansion.
test("a MAIN tree and a popup tree with one id keep independent snapshots", () => {
  const mainBinding = makeBinding("main");
  const popupBinding = makeBinding("popup");
  const trees = {};
  const l = load({ trees, slotOf: (owner) => owner._slot });
  const main = l.instance("tree");
  main._slot = "MAIN";
  const popup = l.instance("tree");
  popup._slot = "POPUP";

  trees.tree = makeTree(mainBinding);
  main.setBackend();
  trees.tree = makeTree(popupBinding);
  popup.setBackend();

  expect(l.treeStates["MAIN/tree"].treeState.of).toBe("main");
  expect(l.treeStates["POPUP/tree"].treeState.of).toBe("popup");

  // MAIN's rebuilt companion restores MAIN's snapshot, not the popup's
  const rebuilt = makeBinding();
  trees.tree = makeTree(rebuilt);
  const fresh = l.instance("tree");
  fresh._slot = "MAIN";
  fresh.onAfterRendering();
  expect(rebuilt.calls[0]).toEqual(["setTreeState", { of: "main" }]);
});

// One app's screens reuse local ids too, and the store is only reset on an
// app switch: screen 2's "tree" bound to another path must not get screen
// 1's expansion forced onto it.
test("a snapshot of another binding path is not restored", () => {
  const binding = makeBinding(null, "/OTHER");
  const l = load({
    trees: { tbl: makeTree(binding) },
    treeStates: { "MAIN/tbl": entry({ a: 1 }, "/TREE") },
  });

  l.instance("tbl").onAfterRendering();

  expect(binding.calls).toEqual([]);
});

// byIdOfOwner and not resolveById: the companion has to resolve the tree in
// its OWN slot, or a dialog's tree and a main-view tree sharing an id would
// resolve to whichever slot answered first.
test("the tree is looked up in the companion's own slot", () => {
  const l = load({ trees: { tbl: makeTree(makeBinding()) } });
  const inst = l.instance("tbl");

  inst.setBackend();

  expect(l.lookups).toEqual([[inst, "tbl"]]);
});

test("an unresolvable binding leaves a still-valid snapshot alone", () => {
  const l = load({ trees: {}, treeStates: { "MAIN/tbl": entry({ kept: true }) } });

  l.instance("tbl").setBackend();

  expect(l.treeStates["MAIN/tbl"]).toEqual(entry({ kept: true }));
});

// A rebuild replaces the companion with its view. One that has not rendered
// (a tab not opened, a closed popup) has restored nothing yet, and its
// tree's fresh binding is collapsed - a roundtrip in between snapshotted
// that over the state the first rendering was going to restore.
test("a roundtrip before the rebuilt companion rendered keeps the snapshot", () => {
  const kept = entry({ of: "expanded" });
  const fresh = makeBinding("collapsed");
  const { instance, treeStates } = load({
    trees: { T: { getBinding: () => fresh } },
    treeStates: { "MAIN/T": kept },
  });
  const inst = instance("T");

  inst.setBackend();
  expect(treeStates["MAIN/T"]).toBe(kept);

  // the first rendering restores it ...
  inst.onAfterRendering();
  expect(fresh.calls).toEqual([
    ["setTreeState", { of: "expanded" }],
    ["refresh", true],
  ]);
  // ... and from then on the tree's own state is what a roundtrip keeps
  inst.setBackend();
  expect(treeStates["MAIN/T"]).toEqual(entry({ of: "collapsed" }));
});

test("an empty tree_id snapshots nothing", () => {
  const l = load({ treeStates: {} });

  l.instance("").setBackend();

  expect(l.treeStates).toEqual({});
});

test("a throwing binding is logged, not propagated", () => {
  const boom = new Error("gone");
  const tree = {
    getBinding: () => ({
      getCurrentTreeState: () => {
        throw boom;
      },
    }),
  };
  const l = load({ trees: { tbl: tree } });

  expect(() => l.instance("tbl").setBackend()).not.toThrow();
  expect(l.errors[0][0]).toContain("Tree.setBackend");
  // the line names the tree: a page can hold several companions
  expect(l.errors[0][0]).toContain("tree_id 'tbl'");
  expect(l.errors[0][1]).toBe(boom);
});

test("onAfterRendering seeds the snapshot and forces a rebuild", () => {
  const binding = makeBinding();
  const snapshot = { expanded: [1, 2] };
  const l = load({
    trees: { tbl: makeTree(binding) },
    treeStates: { "MAIN/tbl": entry(snapshot) },
  });

  l.instance("tbl").onAfterRendering();

  // setTreeState only stores an INITIAL state - the adapter has already
  // built its nodes by now, so refresh(true) is what applies it.
  expect(binding.calls).toEqual([
    ["setTreeState", snapshot],
    ["refresh", true],
  ]);
});

// A theme change, a density change or a parent invalidation all re-render
// this control. Restoring on one of those would throw away every expansion
// the user made since the last roundtrip.
test("a second rendering with the same snapshot and binding restores nothing", () => {
  const binding = makeBinding();
  const l = load({ trees: { tbl: makeTree(binding) }, treeStates: { "MAIN/tbl": entry({ a: 1 }) } });
  const inst = l.instance("tbl");

  inst.onAfterRendering();
  const after = binding.calls.length;
  inst.onAfterRendering();

  expect(binding.calls).toHaveLength(after);
});

test("a fresh snapshot restores again", () => {
  const binding = makeBinding();
  const l = load({ trees: { tbl: makeTree(binding) }, treeStates: { "MAIN/tbl": entry({ a: 1 }) } });
  const inst = l.instance("tbl");

  inst.onAfterRendering();
  // setBackend builds a NEW object every roundtrip, which is what makes a
  // roundtrip distinguishable from a re-render.
  l.treeStates["MAIN/tbl"] = entry({ a: 2 });
  inst.onAfterRendering();

  expect(binding.calls).toHaveLength(4);
  expect(binding.calls[2]).toEqual(["setTreeState", { a: 2 }]);
});

test("a rebuilt binding restores again, even with the same snapshot", () => {
  const snapshot = { a: 1 };
  const trees = { tbl: makeTree(makeBinding()) };
  const l = load({ trees, treeStates: { "MAIN/tbl": entry(snapshot) } });
  const inst = l.instance("tbl");

  inst.onAfterRendering();
  const second = makeBinding();
  trees.tbl = makeTree(second);
  inst.onAfterRendering();

  expect(second.calls).toEqual([
    ["setTreeState", snapshot],
    ["refresh", true],
  ]);
});

test("no snapshot, no binding, no tree_id: nothing happens and nothing throws", () => {
  const binding = makeBinding();

  // no snapshot for this id
  const a = load({ trees: { tbl: makeTree(binding) }, treeStates: {} });
  a.instance("tbl").onAfterRendering();
  expect(binding.calls).toEqual([]);

  // snapshot but no resolvable binding
  const b = load({ trees: {}, treeStates: { "MAIN/tbl": entry({ a: 1 }) } });
  expect(() => b.instance("tbl").onAfterRendering()).not.toThrow();
  expect(b.errors).toEqual([]);

  // no tree_id at all
  const c = load({ trees: {}, treeStates: { "MAIN/tbl": entry({ a: 1 }) } });
  expect(() => c.instance("").onAfterRendering()).not.toThrow();
});

// A companion in no component has nowhere to keep a snapshot: neither
// entry point throws, nothing is snapshotted or restored, the control keeps
// rendering, and the gap is logged ONCE per instance - onAfterRendering
// runs on every re-render, and a log line per render would flood the ring.
test("in no component: logged once, nothing preserved, rendering goes on", () => {
  const binding = makeBinding("expanded");
  const l = load({
    trees: { tbl: makeTree(binding) },
    treeStates: { "MAIN/tbl": entry({ a: 1 }) },
    context: false,
  });
  const inst = l.instance("tbl");

  expect(() => {
    inst.setBackend();
    inst.onAfterRendering();
    inst.onAfterRendering();
  }).not.toThrow();

  expect(l.treeStates).toEqual({ "MAIN/tbl": entry({ a: 1 }) });
  expect(binding.calls).toEqual([]);
  expect(l.errors).toHaveLength(1);
  expect(l.errors[0][0]).toContain("no component context");
});

test("a throwing setTreeState is logged, not propagated", () => {
  const boom = new Error("no adapter");
  const tree = {
    getBinding: () => ({
      getPath: () => "/TREE",
      setTreeState: () => {
        throw boom;
      },
    }),
  };
  const l = load({ trees: { tbl: tree }, treeStates: { "MAIN/tbl": entry({ a: 1 }) } });

  expect(() => l.instance("tbl").onAfterRendering()).not.toThrow();
  expect(l.errors[0][0]).toContain("Tree.onAfterRendering");
  expect(l.errors[0][0]).toContain("tree_id 'tbl'");
  expect(l.errors[0][1]).toBe(boom);
});
