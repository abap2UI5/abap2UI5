// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { specContext, loadLib } = require("./loadLibModule");

// The pure halves of core/actions/Shortcuts.js, driven directly: the
// registry's dispatch through the keydown listener is pinned by
// frontendAction.spec.js, but the two functions every registration and
// every keystroke go through - normalizeShortcut (the spelling an app
// writes) and shortcutFromEvent (the spelling a keydown produces) - had no
// spec of their own, and the one rule that matters is that both produce
// the SAME string for the same combination. Also here: the scope
// precedence (control scope over slot scope over the unscoped entry, the
// innermost open slot first), which the composed spec only touches.

// A minimal document that records the keydown listener and can press a key.
function docStub() {
  const listeners = [];
  return {
    document: {
      addEventListener: (type, fn) => {
        if (type === "keydown") listeners.push(fn);
      },
      removeEventListener: (type, fn) => {
        const i = listeners.indexOf(fn);
        if (i >= 0) listeners.splice(i, 1);
      },
    },
    press: (key, mods = {}) => {
      let prevented = false;
      const oEvent = {
        key,
        ctrlKey: false,
        shiftKey: false,
        altKey: false,
        metaKey: false,
        ...mods,
        preventDefault: () => (prevented = true),
      };
      for (const fn of listeners) fn(oEvent);
      return prevented;
    },
  };
}

// `views` are the open slots (a key present means the slot is showing),
// `controls` the resolvable control ids with their open/visible state.
function load({ views = {}, controls = {}, slotControllers = {} } = {}) {
  const doc = docStub();
  const errors = [];
  const fired = [];
  const ctx = specContext();
  const oController = { ctx, eB: (args) => fired.push(args) };
  const { module: Shortcuts } = loadModule("core/actions/Shortcuts.js", {
    sandbox: { document: doc.document },
    deps: {
      "z2ui5/core/Lib": {
        logError: (m) => errors.push(m),
        isControllerAlive: () => true,
      },
      "z2ui5/core/ViewSlots": {
        getView: (_ctx, key) => views[key] || null,
        getController: (_ctx, key) => slotControllers[key],
        resolveById: (_ctx, id) => controls[id] || null,
      },
    },
  });
  const register = (combo, event, scope) =>
    Shortcuts.handlers.KEYBOARD_SHORTCUT(
      oController,
      ["KEYBOARD_SHORTCUT", combo, event, scope].filter((a) => a !== undefined),
    );
  return { Shortcuts, register, press: doc.press, fired, errors, views, ctx };
}

test.describe("normalizeShortcut (the spelling an app writes)", () => {
  const cases = [
    ["Ctrl+Shift+S", "ctrl+shift+s"],
    // any order and casing of the modifiers, spaces around the +
    ["shift + CTRL + s", "ctrl+shift+s"],
    ["S+Ctrl", "ctrl+s"],
    // the aliases apps and UI5 use
    ["Control+Return", "ctrl+enter"],
    ["Cmd+K", "meta+k"],
    ["Command+K", "meta+k"],
    ["Option+Space", "alt+ "],
    ["Esc", "escape"],
    ["Del", "delete"],
    ["Ins", "insert"],
    // a bare key
    ["F2", "f2"],
    // the LAST key wins when several are named
    ["Ctrl+A+B", "ctrl+b"],
    // modifiers only name no key
    ["Ctrl+Shift", ""],
    ["Ctrl+", ""],
    ["", ""],
    [undefined, ""],
    [null, ""],
  ];
  for (const [combo, expected] of cases) {
    test(`${JSON.stringify(combo)} -> ${JSON.stringify(expected)}`, () => {
      const { Shortcuts } = load();
      expect(Shortcuts.normalizeShortcut(combo)).toBe(expected);
    });
  }

  // The + key itself: the separator is the key, so split( ) yields two empty
  // tokens at the end. That trailing PAIR is the key; a single trailing
  // empty ("Ctrl+", above) still names none.
  test("the + key is spelled with a trailing pair of separators", () => {
    const { Shortcuts } = load();
    expect(Shortcuts.normalizeShortcut("Ctrl++")).toBe("ctrl++");
    expect(Shortcuts.normalizeShortcut("Ctrl + +")).toBe("ctrl++");
    expect(Shortcuts.normalizeShortcut("Shift+Ctrl++")).toBe("ctrl+shift++");
    expect(Shortcuts.normalizeShortcut("+")).toBe("+");
  });

  // UI5's own spelling (ShortcutHelper maps plus to "+")
  test("Plus is the + key, as UI5 spells it", () => {
    const { Shortcuts } = load();
    expect(Shortcuts.normalizeShortcut("Ctrl+Plus")).toBe("ctrl++");
    expect(Shortcuts.normalizeShortcut("ctrl+plus")).toBe("ctrl++");
  });

  test("a prototype name is not looked up on the alias table", () => {
    const { Shortcuts } = load();
    // `constructor` off the wire must not resolve to Object.prototype's
    expect(Shortcuts.normalizeShortcut("Ctrl+constructor")).toBe(
      "ctrl+constructor",
    );
  });
});

test.describe("shortcutFromEvent (the spelling a keydown produces)", () => {
  const event = (key, mods = {}) => ({
    key,
    ctrlKey: false,
    shiftKey: false,
    altKey: false,
    metaKey: false,
    ...mods,
  });

  test("the modifiers come out in the registry's order, the key lower-cased", () => {
    const { Shortcuts } = load();
    expect(
      Shortcuts.shortcutFromEvent(
        event("S", { metaKey: true, ctrlKey: true, shiftKey: true }),
      ),
    ).toBe("ctrl+shift+meta+s");
    expect(Shortcuts.shortcutFromEvent(event("Enter", { altKey: true }))).toBe(
      "alt+enter",
    );
  });

  test("a bare modifier press is no shortcut", () => {
    const { Shortcuts } = load();
    for (const key of ["Control", "Shift", "Alt", "Meta", ""]) {
      expect(Shortcuts.shortcutFromEvent(event(key, { ctrlKey: true }))).toBe(
        "",
      );
    }
    expect(Shortcuts.shortcutFromEvent({})).toBe("");
  });

  // the one rule that matters: registration and keydown agree
  test("agrees with normalizeShortcut for every spelling", () => {
    const { Shortcuts } = load();
    const pairs = [
      ["Ctrl+Shift+S", event("s", { ctrlKey: true, shiftKey: true })],
      ["Cmd+Return", event("Enter", { metaKey: true })],
      ["Esc", event("Escape")],
      ["Ctrl++", event("+", { ctrlKey: true })],
      ["+", event("+")],
      ["Alt+Space", event(" ", { altKey: true })],
    ];
    for (const [combo, oEvent] of pairs) {
      expect(Shortcuts.shortcutFromEvent(oEvent)).toBe(
        Shortcuts.normalizeShortcut(combo),
      );
    }
  });
});

test.describe("scope precedence", () => {
  test("a slot-scoped shortcut runs on that slot's controller", () => {
    // registered by a follow-up action, i.e. on the MAIN controller - but
    // eB ships the model of the controller it runs on, so a POPUP Ctrl+S
    // has to run on the POPUP controller to send the dialog's edits
    const popupFired = [];
    const popup = { eB: (args) => popupFired.push(args) };
    const views = { POPUP: {} };
    const { register, press, fired } = load({
      views,
      slotControllers: { POPUP: popup },
    });
    register("Ctrl+S", "SAVE_POPUP", "POPUP");
    register("Ctrl+S", "SAVE");

    press("s", { ctrlKey: true });
    expect(popupFired).toEqual([["SAVE_POPUP"]]);
    expect(fired).toEqual([]);

    // the dialog closed: the unscoped entry runs where it was registered
    delete views.POPUP;
    press("s", { ctrlKey: true });
    expect(fired).toEqual([["SAVE"]]);
  });

  test("a control scope wins over a slot scope while its control is open", () => {
    const controls = { myPopover: { isOpen: () => true } };
    const views = { POPOVER: {} };
    const { register, press, fired } = load({ controls, views });
    register("Ctrl+S", "SAVE");
    register("Ctrl+S", "SAVE_SLOT", "POPOVER");
    register("Ctrl+S", "SAVE_CONTROL", "myPopover");

    expect(press("s", { ctrlKey: true })).toBe(true);
    expect(fired).toEqual([["SAVE_CONTROL"]]);

    // the control closes: the slot scope is next
    controls.myPopover.isOpen = () => false;
    press("s", { ctrlKey: true });
    expect(fired).toEqual([["SAVE_CONTROL"], ["SAVE_SLOT"]]);

    // the slot closes: the unscoped entry
    delete views.POPOVER;
    press("s", { ctrlKey: true });
    expect(fired).toEqual([["SAVE_CONTROL"], ["SAVE_SLOT"], ["SAVE"]]);
  });

  test("a key of an input method composition is no command", () => {
    const { register, press, fired } = load();
    register("Enter", "GO");
    expect(press("Enter", { isComposing: true })).toBe(false);
    expect(fired).toEqual([]);
    press("Enter");
    expect(fired).toEqual([["GO"]]);
  });

  test("the innermost open slot wins over an outer one", () => {
    const views = { MAIN: {}, POPUP: {}, POPOVER: {} };
    const { register, press, fired } = load({ views });
    register("F2", "EDIT_MAIN", "MAIN");
    register("F2", "EDIT_POPUP", "POPUP");
    register("F2", "EDIT_POPOVER", "POPOVER");

    press("F2");
    delete views.POPOVER;
    press("F2");
    delete views.POPUP;
    press("F2");
    expect(fired).toEqual([["EDIT_POPOVER"], ["EDIT_POPUP"], ["EDIT_MAIN"]]);
  });

  test("a popover or dialog closed in the browser stops shadowing the page", () => {
    // a click outside the popover / Escape on the dialog closes it without
    // a roundtrip - the fragment root stays in its slot until the backend
    // closes it, and its shortcut used to keep winning over the page's
    let popoverOpen = true;
    let popupOpen = true;
    const views = {
      MAIN: {},
      POPUP: { isOpen: () => popupOpen },
      POPOVER: { isOpen: () => popoverOpen },
    };
    const { register, press, fired } = load({ views });
    register("F2", "EDIT_MAIN", "MAIN");
    register("F2", "EDIT_POPUP", "POPUP");
    register("F2", "EDIT_POPOVER", "POPOVER");

    press("F2");
    popoverOpen = false;
    press("F2");
    popupOpen = false;
    press("F2");
    // opened again (control_by_id open on the kept fragment)
    popoverOpen = true;
    press("F2");
    expect(fired).toEqual([
      ["EDIT_POPOVER"],
      ["EDIT_POPUP"],
      ["EDIT_MAIN"],
      ["EDIT_POPOVER"],
    ]);
  });

  test("a control scope counts as open by visibility when it cannot open", () => {
    const controls = { panel: { getVisible: () => false } };
    const { register, press, fired } = load({ controls });
    register("F2", "EDIT");
    register("F2", "EDIT_PANEL", "panel");

    press("F2");
    controls.panel.getVisible = () => true;
    press("F2");
    expect(fired).toEqual([["EDIT"], ["EDIT_PANEL"]]);
  });

  test("a slot scope is matched case-insensitively, a control id keeps its case", () => {
    const controls = { MyPanel: { isOpen: () => true } };
    const views = { POPUP: {} };
    const { register, press, fired } = load({ controls, views });
    register("F2", "EDIT_POPUP", "popup");
    press("F2");
    register("F2", "EDIT_PANEL", "MyPanel");
    press("F2");
    expect(fired).toEqual([["EDIT_POPUP"], ["EDIT_PANEL"]]);
  });

  test("a combo with no eligible scope open fires nothing and cancels no default", () => {
    const { register, press, fired } = load();
    register("F2", "EDIT_POPUP", "POPUP");
    expect(press("F2")).toBe(false);
    expect(fired).toEqual([]);
  });
});

test("the + key round-trips from the registration to the keydown", () => {
  const { register, press, fired, errors } = load();
  register("Ctrl++", "ZOOM_IN");
  expect(errors).toEqual([]);
  expect(press("+", { ctrlKey: true })).toBe(true);
  expect(press("+")).toBe(false);
  expect(fired).toEqual([["ZOOM_IN"]]);
});

test("Ctrl+Plus fires on the + key", () => {
  const { register, press, fired, errors } = load();
  register("Ctrl+Plus", "ZOOM_IN");
  expect(errors).toEqual([]);
  expect(press("+", { ctrlKey: true })).toBe(true);
  expect(fired).toEqual([["ZOOM_IN"]]);
});

// UI5's ShortcutHelper rule: an arrow key in a text field is the field's -
// the caret, the suggestion list - and a registered ArrowDown took both
test("an arrow key inside a text field is left to the field", () => {
  const { register, press, fired } = load();
  register("ArrowDown", "NEXT");
  expect(press("ArrowDown", { target: { tagName: "INPUT" } })).toBe(false);
  expect(press("ArrowDown", { target: { tagName: "TEXTAREA" } })).toBe(false);
  expect(fired).toEqual([]);
  expect(press("ArrowDown", { target: { tagName: "DIV" } })).toBe(true);
  expect(fired).toEqual([["NEXT"]]);
});

// A character the layout produces only with Shift ("+" and "?" on a US
// keyboard) arrives with shiftKey set; the combo without shift is the
// fallback, so "Ctrl++" and "?" fire there too - while a letter's case stays
// the Shift ("Ctrl+Shift+S" is not "Ctrl+S") and an explicit Shift+ entry
// for a shifted character still wins.
// A global shortcut runs on the MAIN controller whatever app registered it,
// and MAIN is the caller's while a popup app answers: the event names the
// app that registered it, and View1.eB holds that against the app answering
// (ViewSlots.foreignApp) - the caller's Ctrl+S does not go into the popup
// app's draft, the popup app's own does.
test.describe("a shortcut names the app that registered it", () => {
  test("the app answering at the registration rides with the event", () => {
    const { register, press, fired, ctx } = load();
    ctx.state.oResponse = { APP: "ZCL_POP" };
    register("Ctrl+S", "SAVE");
    press("s", { ctrlKey: true });
    expect(fired).toEqual([["SAVE", { app: "ZCL_POP" }]]);
  });

  test("before any response named an app the event is the bare name", () => {
    const { register, press, fired } = load();
    register("Ctrl+S", "SAVE");
    press("s", { ctrlKey: true });
    expect(fired).toEqual([["SAVE"]]);
  });

  test("a slot-scoped one keeps it on the slot's own controller", () => {
    const popupFired = [];
    const { register, press, ctx } = load({
      views: { POPUP: {} },
      slotControllers: { POPUP: { eB: (a) => popupFired.push(a) } },
    });
    ctx.state.oResponse = { APP: "ZCL_POP" };
    register("Ctrl+S", "SAVE", "POPUP");
    press("s", { ctrlKey: true });
    expect(popupFired).toEqual([["SAVE", { app: "ZCL_POP" }]]);
  });
});

test.describe("keys that need Shift on the layout", () => {
  test("Ctrl++ fires when + is typed with Shift (US layout)", () => {
    const { register, press, fired } = load();
    register("Ctrl++", "ZOOM_IN");
    expect(press("+", { ctrlKey: true, shiftKey: true })).toBe(true);
    expect(fired).toEqual([["ZOOM_IN"]]);
  });

  test("? fires when typed as Shift+/", () => {
    const { register, press, fired } = load();
    register("?", "HELP");
    expect(press("?", { shiftKey: true })).toBe(true);
    expect(fired).toEqual([["HELP"]]);
  });

  test("an explicit Shift+ registration for the same character wins", () => {
    const { register, press, fired } = load();
    register("?", "HELP");
    register("Shift+?", "HELP_SHIFT");
    press("?", { shiftKey: true });
    expect(fired).toEqual([["HELP_SHIFT"]]);
  });

  test("a letter keeps Shift apart: Ctrl+Shift+S does not fire Ctrl+S", () => {
    const { register, press, fired } = load();
    register("Ctrl+S", "SAVE");
    expect(press("S", { ctrlKey: true, shiftKey: true })).toBe(false);
    expect(fired).toEqual([]);
  });

  test("Shift+Space is not read as Space", () => {
    const { register, press, fired } = load();
    register("Space", "TOGGLE");
    expect(press(" ", { shiftKey: true })).toBe(false);
    expect(fired).toEqual([]);
  });

  test("the candidates: exact first, the shift-less fallback second", () => {
    const { Shortcuts } = load();
    const ev = (key, mods) => ({
      key,
      ctrlKey: false,
      shiftKey: false,
      altKey: false,
      metaKey: false,
      ...mods,
    });
    expect(
      Shortcuts.shortcutCandidates(ev("+", { ctrlKey: true, shiftKey: true })),
    ).toEqual(["ctrl+shift++", "ctrl++"]);
    expect(Shortcuts.shortcutCandidates(ev("S", { shiftKey: true }))).toEqual([
      "shift+s",
    ]);
    expect(
      Shortcuts.shortcutCandidates(ev("Enter", { shiftKey: true })),
    ).toEqual(["shift+enter"]);
    expect(Shortcuts.shortcutCandidates(ev("+", {}))).toEqual(["+"]);
    // a real KeyboardEvent carries key & co. as prototype getters, which a
    // spread would drop
    class FakeKeyEvent {
      get key() {
        return "+";
      }
      get ctrlKey() {
        return true;
      }
      get shiftKey() {
        return true;
      }
      get altKey() {
        return false;
      }
      get metaKey() {
        return false;
      }
    }
    expect(Shortcuts.shortcutCandidates(new FakeKeyEvent())).toEqual([
      "ctrl+shift++",
      "ctrl++",
    ]);
  });
});

// A text field writes its value to the model on change (blur or Enter); a
// shortcut pressed while typing came first, and the event went out without
// the edit. The focused input is committed before the dispatch.
test("the focused input is committed before the shortcut's event", () => {
  const order = [];
  const doc = docStub();
  const inputDom = {};
  doc.document.activeElement = inputDom;
  doc.document.body = {};
  const input = {
    isA: (type) => type === "sap.m.InputBase",
    onChange: () => order.push("commit"),
  };
  const ctx = specContext();
  const oController = { ctx, eB: (args) => order.push(args) };
  const { module: Shortcuts } = loadModule("core/actions/Shortcuts.js", {
    sandbox: { document: doc.document },
    deps: {
      "z2ui5/core/Lib": { logError() {}, isControllerAlive: () => true },
      "z2ui5/core/ViewSlots": { getView: () => null, resolveById: () => null },
      "z2ui5/core/ScrollFocus": {
        closestUi5Element: (dom) => (dom === inputDom ? input : null),
      },
    },
  });
  Shortcuts.handlers.KEYBOARD_SHORTCUT(oController, [
    "KEYBOARD_SHORTCUT",
    "Ctrl+S",
    "SAVE",
  ]);

  doc.press("s", { ctrlKey: true });
  expect(order).toEqual(["commit", ["SAVE"]]);
});

// the field's change is wired to the backend: committing it starts a
// roundtrip, and the shortcut's event follows that one instead of landing
// in the busy guard
test("a commit that starts a roundtrip makes the shortcut's event wait for it", async () => {
  const order = [];
  const doc = docStub();
  const inputDom = {};
  doc.document.activeElement = inputDom;
  doc.document.body = {};
  const { Lib, ctx } = loadLib();
  const input = {
    isA: (type) => type === "sap.m.InputBase",
    onChange: () => {
      order.push("CHG");
      ctx.state.isBusy = true;
    },
  };
  const oController = { ctx, eB: (args) => order.push(args) };
  ctx.state.oController = oController;
  const { module: Shortcuts } = loadModule("core/actions/Shortcuts.js", {
    sandbox: { document: doc.document },
    deps: {
      "z2ui5/core/Lib": Lib,
      "z2ui5/core/ViewSlots": { getView: () => null, resolveById: () => null },
      "z2ui5/core/ScrollFocus": {
        closestUi5Element: (dom) => (dom === inputDom ? input : null),
      },
    },
  });
  Shortcuts.handlers.KEYBOARD_SHORTCUT(oController, [
    "KEYBOARD_SHORTCUT",
    "Ctrl+S",
    "SAVE",
  ]);

  doc.press("s", { ctrlKey: true });
  expect(order).toEqual(["CHG"]);

  Lib.runCallbacks(ctx.state.onRoundtripEnd);
  ctx.state.isBusy = false;
  await new Promise((resolve) => setTimeout(resolve, 0));
  expect(order).toEqual(["CHG", ["SAVE"]]);
});

// The roundtrip the shortcut waited for can be followed by another one at
// once: View1's finally sends a queued event (a render event of the view the
// response built, a queue-last keystroke, a parked app hash) BEFORE the
// macrotask the shortcut's event waits in. A plain eB( ) there met the busy
// guard and SAVE never reached the backend - it waits for that roundtrip
// too, as every other "fire once idle" does (Lib.dispatchWhenIdle). With the
// real Lib: the wait is the thing under test.
test("a second roundtrip right behind the first keeps the shortcut's event waiting", async () => {
  const order = [];
  const doc = docStub();
  const inputDom = {};
  doc.document.activeElement = inputDom;
  doc.document.body = {};
  const { Lib, ctx } = loadLib();
  const input = {
    isA: (type) => type === "sap.m.InputBase",
    onChange: () => {
      order.push("CHG");
      ctx.state.isBusy = true;
    },
  };
  const oController = {
    ctx,
    // the busy guard of View1.eB: an event that meets a roundtrip is gone
    eB: (args) => order.push(ctx.state.isBusy ? "dropped" : args),
  };
  ctx.state.oController = oController;
  const { module: Shortcuts } = loadModule("core/actions/Shortcuts.js", {
    sandbox: { document: doc.document },
    deps: {
      "z2ui5/core/Lib": Lib,
      "z2ui5/core/ViewSlots": { getView: () => null, resolveById: () => null },
      "z2ui5/core/ScrollFocus": {
        closestUi5Element: (dom) => (dom === inputDom ? input : null),
      },
    },
  });
  Shortcuts.handlers.KEYBOARD_SHORTCUT(oController, [
    "KEYBOARD_SHORTCUT",
    "Ctrl+S",
    "SAVE",
  ]);
  const tick = () => new Promise((resolve) => setTimeout(resolve, 0));

  doc.press("s", { ctrlKey: true });
  expect(order).toEqual(["CHG"]);

  // the commit's roundtrip ends, and the response's queued event starts the
  // next one before the shortcut's macrotask runs
  Lib.runCallbacks(ctx.state.onRoundtripEnd);
  ctx.state.isBusy = false;
  ctx.state.isBusy = true;
  await tick();
  expect(order).toEqual(["CHG"]);

  // that one ends with nothing behind it: now SAVE goes out
  Lib.runCallbacks(ctx.state.onRoundtripEnd);
  ctx.state.isBusy = false;
  await tick();
  expect(order).toEqual(["CHG", ["SAVE"]]);
});

// The same keystroke while a START_TIMER tick is in flight: the tick holds
// back ONE user event (View1.eB, state.oTickQueuedEvent), and the commit's
// change took that place - the shortcut's event met the busy guard as a
// second click does and was lost. It waits for both roundtrips instead.
test("a commit the running tick holds back takes the shortcut's event along", async () => {
  const sent = [];
  const doc = docStub();
  const inputDom = {};
  doc.document.activeElement = inputDom;
  doc.document.body = {};
  const { Lib, ctx, state } = loadLib({
    state: { isBusy: true, ownsPage: true },
  });
  // View1.eB's busy guard during a tick, and what it does when idle
  const oController = {
    ctx,
    eB: (args) => {
      if (state.isBusy) {
        if (!state.oTickQueuedEvent) state.oTickQueuedEvent = { args: [args] };
        return;
      }
      state.isBusy = true;
      sent.push(args[0]);
    },
  };
  state.oController = oController;
  // a response lands: the hooks run, busy ends, the held event goes out
  const land = async () => {
    Lib.runCallbacks([...state.onRoundtripEnd]);
    state.isBusy = false;
    const held = state.oTickQueuedEvent;
    state.oTickQueuedEvent = null;
    if (held) oController.eB(...held.args);
    await new Promise((resolve) => setTimeout(resolve, 5));
  };
  const input = {
    isA: (type) => type === "sap.m.InputBase",
    onChange: () => oController.eB(["CHG"]),
  };
  const { module: Shortcuts } = loadModule("core/actions/Shortcuts.js", {
    sandbox: { document: doc.document },
    deps: {
      "z2ui5/core/Lib": Lib,
      "z2ui5/core/ViewSlots": { getView: () => null, resolveById: () => null },
      "z2ui5/core/ScrollFocus": {
        closestUi5Element: (dom) => (dom === inputDom ? input : null),
        isInComponent: () => true,
      },
    },
  });
  Shortcuts.handlers.KEYBOARD_SHORTCUT(oController, [
    "KEYBOARD_SHORTCUT",
    "Ctrl+S",
    "SAVE",
  ]);

  doc.press("s", { ctrlKey: true });
  expect(sent).toEqual([]);
  await land(); // the tick's response
  expect(sent).toEqual(["CHG"]);
  await land(); // CHG's response
  expect(sent).toEqual(["CHG", "SAVE"]);
});

// On a host's page (state.ownsPage false) the listener still sits on the
// document - the popups render outside the component - but a keystroke in
// the host's own fields is not the component's: Ctrl+S in the host's form
// fired this app's SAVE and swallowed the host's.
test.describe("a component on a host's page answers only its own keystrokes", () => {
  function loadEmbedded() {
    const doc = docStub();
    doc.document.body = { tag: "body" };
    doc.document.documentElement = { tag: "html" };
    const fired = [];
    const ctx = specContext({ ownsPage: false });
    const inside = { tag: "inside" };
    const oController = { ctx, eB: (args) => fired.push(args) };
    const { module: Shortcuts } = loadModule("core/actions/Shortcuts.js", {
      sandbox: { document: doc.document },
      deps: {
        "z2ui5/core/Lib": { logError() {}, isControllerAlive: () => true },
        "z2ui5/core/ViewSlots": { getView: () => null, resolveById: () => null },
        "z2ui5/core/ScrollFocus": {
          closestUi5Element: () => null,
          isInComponent: (_ctx, node) => node === inside,
        },
      },
    });
    Shortcuts.handlers.KEYBOARD_SHORTCUT(oController, [
      "KEYBOARD_SHORTCUT",
      "Ctrl+S",
      "SAVE",
    ]);
    return { doc, ctx, fired, inside };
  }

  test("a key pressed inside the component fires the event", () => {
    const { doc, fired, inside } = loadEmbedded();
    expect(doc.press("s", { ctrlKey: true, target: inside })).toBe(true);
    expect(fired).toEqual([["SAVE"]]);
  });

  test("a key pressed in the host's field is left to the host", () => {
    const { doc, fired } = loadEmbedded();
    expect(doc.press("s", { ctrlKey: true, target: { tag: "host" } })).toBe(false);
    expect(fired).toEqual([]);
  });

  test("with the focus nowhere it counts where the user last worked", () => {
    const { doc, ctx, fired } = loadEmbedded();
    const body = doc.document.body;
    expect(doc.press("s", { ctrlKey: true, target: body })).toBe(false);
    ctx.focus.userInside = true;
    expect(doc.press("s", { ctrlKey: true, target: body })).toBe(true);
    expect(fired).toEqual([["SAVE"]]);
  });
});
