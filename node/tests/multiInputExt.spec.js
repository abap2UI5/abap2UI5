// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { loadLib, classEnv } = require("./loadLibModule");

// cc/MultiInputExt.js: invisible companion of a sap.m.MultiInput that
// mirrors token updates into bindable properties (via the real
// CcLib.applyTokenUpdate) and installs the validator MultiInput.addValidator
// takes - free text always, and a picked suggestion ROW once TokenKeyCell /
// TokenTextCells are set.
// Under test: the register/claim lifecycle, both token update directions,
// both validator branches, and the "log, never throw" guard around the
// attach calls.
function load({ input } = {}) {
  const { Lib, state } = loadLib();
  const errors = [];
  Lib.logError = (m) => errors.push(m);

  // the settings object of a real Token parses a string as binding syntax,
  // the setters do not - `parsed` records which way a value came in
  class Token {
    constructor(settings) {
      this.key = settings?.key;
      this.text = settings?.text;
      this.parsed = settings !== undefined;
    }
    setKey(key) {
      this.key = key;
    }
    setText(text) {
      this.text = text;
    }
  }

  const { module: MultiInputExtDef } = loadModule("cc/MultiInputExt.js", {
    deps: {
      "z2ui5/core/Env": classEnv,
      "sap/ui/core/Control": { extend: (_name, def) => def },
      "sap/m/Token": Token,
      "z2ui5/core/Lib": Lib,
      "z2ui5/core/ViewSlots": { byIdOfOwner: () => input ?? null },
    },
  });

  function makeInstance() {
    const inst = Object.create(MultiInputExtDef);
    inst._props = {
      MultiInputId: "multi",
      MultiInputName: "",
      addedTokens: null,
      removedTokens: null,
      checkInit: false,
      TokenKeyCell: -1,
      TokenTextCells: "",
    };
    inst.getProperty = (k) => inst._props[k];
    inst.setProperty = (k, v) => (inst._props[k] = v);
    inst.changes = 0;
    inst.fireChange = () => inst.changes++;
    return inst;
  }

  return { makeInstance, errors, state, Token };
}

// A MultiInput stub recording the attached handler and validators.
function inputStub() {
  return {
    handlers: [],
    validators: [],
    attachTokenUpdate(fn) {
      this.handlers.push(fn);
    },
    addValidator(fn) {
      this.validators.push(fn);
    },
  };
}

const token = (key, text) => ({ getKey: () => key, getText: () => text });

const tokenUpdateEvent = (type, tokens) => ({
  getParameter: (name) => {
    if (name === "type") return type;
    if (name === (type === "removed" ? "removedTokens" : "addedTokens")) {
      return tokens;
    }
    return null;
  },
});

test("init registers the onAfterRendering hook, exit removes it", () => {
  const { makeInstance, state } = load();
  const inst = makeInstance();

  inst.init();
  expect(state.onAfterRendering).toHaveLength(1);

  inst.exit();
  expect(state.onAfterRendering).toHaveLength(0);
});

test("setControl attaches handler + validator exactly once", () => {
  const target = inputStub();
  const { makeInstance } = load({ input: target });
  const inst = makeInstance();
  inst.init();

  inst.setControl();
  inst.setControl();

  expect(inst._props.checkInit).toBe(true);
  expect(target.handlers).toHaveLength(1);
  expect(target.validators).toHaveLength(1);
});

test("the validator turns free text into a Token with key = text", () => {
  const target = inputStub();
  const { makeInstance, Token } = load({ input: target });
  const inst = makeInstance();
  inst.setControl();

  const created = target.validators[0]({ text: "blue" });

  expect(created).toBeInstanceOf(Token);
  expect(created.key).toBe("blue");
  expect(created.text).toBe("blue");
});

// Free text went into the Token SETTINGS object, where a string is binding
// syntax: on a release that hands args.text over raw (1.71, 1.96, 1.114.10)
// a typed "{a}" became a binding to /a. Releases that escape it first
// (1.108.30, 1.117 on) are the other half. The setters take the text as the
// user typed it on both.
test("typed braces and backslashes become the token text on every release", () => {
  const cases = [
    // [what the user typed, args.text as the release hands it over]
    ["Pump {X}", "Pump {X}"], // raw (1.71)
    ["Pump {X}", "Pump \\{X\\}"], // escaped (1.117 on)
    ["a\\b", "a\\b"], // raw backslash
    ["a\\b", "a\\\\b"], // escaped backslash
  ];
  for (const [typed, given] of cases) {
    const target = { ...inputStub(), getValue: () => ` ${typed} ` };
    const { makeInstance } = load({ input: target });
    const inst = makeInstance();
    inst.setControl();
    const created = target.validators[0]({ text: given });
    expect(created.parsed).toBe(false);
    expect(created.key).toBe(typed);
    expect(created.text).toBe(typed);
  }
});

test("a pasted piece is unescaped only when it reads as escaped", () => {
  const target = { ...inputStub(), getValue: () => "" };
  const { makeInstance } = load({ input: target });
  const inst = makeInstance();
  inst.setControl();
  expect(target.validators[0]({ text: "x\\{1\\}" }).text).toBe("x{1}");
  expect(target.validators[0]({ text: "x{1}" }).text).toBe("x{1}");
});

test("an unresolved target leaves the claim open", () => {
  const { makeInstance } = load({ input: null });
  const inst = makeInstance();

  inst.setControl();

  expect(inst._props.checkInit).toBe(false);
});

test("a throwing attach is logged, never thrown", () => {
  const { makeInstance, errors } = load({
    input: {
      attachTokenUpdate() {
        throw new Error("not a MultiInput");
      },
    },
  });
  makeInstance().setControl();

  expect(errors.some((m) => m.includes("setControl: setup failed"))).toBe(true);
  // the line names the target, so a view with two companions tells them apart
  expect(errors.some((m) => m.includes("MultiInputId 'multi'"))).toBe(true);
});

test("added tokens are mirrored as {KEY, TEXT} and fire change", () => {
  const { makeInstance } = load();
  const inst = makeInstance();

  inst.onTokenUpdate(
    tokenUpdateEvent("added", [token("K1", "One"), token("K2", "Two")]),
  );

  expect(inst._props.addedTokens).toEqual([
    { KEY: "K1", TEXT: "One" },
    { KEY: "K2", TEXT: "Two" },
  ]);
  expect(inst._props.removedTokens).toEqual([]);
  expect(inst.changes).toBe(1);
});

test("removed tokens land in removedTokens, addedTokens is reset", () => {
  const { makeInstance } = load();
  const inst = makeInstance();

  inst.onTokenUpdate(tokenUpdateEvent("removed", [token("K1", "One")]));

  expect(inst._props.addedTokens).toEqual([]);
  expect(inst._props.removedTokens).toEqual([{ KEY: "K1", TEXT: "One" }]);
  expect(inst.changes).toBe(1);
});

// The event carries both lists in every release; picking one by `type`
// dropped the other half of an update that carried both, and read only
// addedTokens for any type but "removed".
test("both token lists are read whatever the type says", () => {
  const { makeInstance } = load();
  const inst = makeInstance();
  const lists = {
    type: "tokensChanged",
    addedTokens: [token("K2", "Two")],
    removedTokens: [token("K1", "One")],
  };

  inst.onTokenUpdate({ getParameter: (name) => lists[name] });

  expect(inst._props.addedTokens).toEqual([{ KEY: "K2", TEXT: "Two" }]);
  expect(inst._props.removedTokens).toEqual([{ KEY: "K1", TEXT: "One" }]);
});

// a suggestion row: a ColumnListItem whose cells are text controls
const suggestionRow = (...texts) => ({
  getCells: () => texts.map((t) => ({ getText: () => t })),
});

test("an unconfigured instance makes NO token from a suggestion row", () => {
  const target = inputStub();
  const { makeInstance } = load({ input: target });
  const inst = makeInstance();
  inst.setControl();

  // TokenKeyCell stays -1: the row branch is inert and MultiInput gets null
  expect(
    target.validators[0]({
      text: "x",
      suggestionObject: suggestionRow("Notebook", "HT-1000"),
    }),
  ).toBe(null);
});

// a plain suggestionItems pick: MultiInput hands the sap.ui.core.Item over
// as suggestionObject TOGETHER with the Token it built from key and text
const suggestionItem = (key, text) => ({
  getKey: () => key,
  getText: () => text,
});

test("a plain suggestionItems pick returns the Token MultiInput built", () => {
  const target = inputStub();
  const { makeInstance, Token } = load({ input: target });
  const inst = makeInstance();
  inst.setControl();

  // it used to be routed through tokenFromRow like a row and came back
  // null: no token, no change event, the pick vanished
  const built = new Token({ key: "HT-1000", text: "Notebook" });
  const created = target.validators[0]({
    text: "Note",
    suggestedToken: built,
    suggestionObject: suggestionItem("HT-1000", "Notebook"),
  });

  expect(created).toBe(built);
});

test("a plain pick without a prebuilt Token is built from the item", () => {
  const target = inputStub();
  const { makeInstance, Token } = load({ input: target });
  const inst = makeInstance();
  inst.setControl();

  const created = target.validators[0]({
    text: "Note",
    suggestionObject: suggestionItem("HT-1000", "Notebook"),
  });

  expect(created).toBeInstanceOf(Token);
  expect(created.key).toBe("HT-1000");
  expect(created.text).toBe("Notebook");
});

test("TokenKeyCell alone makes a Token keyed and titled by that cell", () => {
  const target = inputStub();
  const { makeInstance, Token } = load({ input: target });
  const inst = makeInstance();
  inst._props.TokenKeyCell = 0;
  inst.setControl();

  const created = target.validators[0]({
    text: "",
    suggestionObject: suggestionRow("Notebook Basic 15", "HT-1000"),
  });

  expect(created).toBeInstanceOf(Token);
  expect(created.key).toBe("Notebook Basic 15");
  expect(created.text).toBe("Notebook Basic 15");
});

test("TokenTextCells composes the demo kit's key(rest) shape", () => {
  const target = inputStub();
  const { makeInstance } = load({ input: target });
  const inst = makeInstance();
  inst._props.TokenKeyCell = 0;
  inst._props.TokenTextCells = "3";
  inst.setControl();

  const created = target.validators[0]({
    text: "",
    suggestionObject: suggestionRow(
      "Notebook Basic 15",
      "HT-1000",
      "Screens",
      "956 EUR",
    ),
  });

  expect(created.key).toBe("Notebook Basic 15");
  expect(created.text).toBe("Notebook Basic 15(956 EUR)");
});

test("several TokenTextCells join with a space, blanks drop out", () => {
  const target = inputStub();
  const { makeInstance } = load({ input: target });
  const inst = makeInstance();
  inst._props.TokenKeyCell = 0;
  inst._props.TokenTextCells = " 1 , 2 , 3 ";
  inst.setControl();

  const created = target.validators[0]({
    text: "",
    suggestionObject: suggestionRow("Name", "HT-1", "", "956 EUR"),
  });

  expect(created.text).toBe("Name(HT-1 956 EUR)");
});

test("an out-of-range TokenKeyCell is logged and makes no token", () => {
  const target = inputStub();
  const { makeInstance, errors } = load({ input: target });
  const inst = makeInstance();
  inst._props.TokenKeyCell = 9;
  inst.setControl();

  const created = target.validators[0]({
    text: "",
    suggestionObject: suggestionRow("Notebook", "HT-1000"),
  });

  expect(created).toBe(null);
  expect(errors.some((m) => m.includes("TokenKeyCell 9"))).toBe(true);
});

test("an out-of-range TokenTextCells entry is logged and skipped", () => {
  const target = inputStub();
  const { makeInstance, errors } = load({ input: target });
  const inst = makeInstance();
  inst._props.TokenKeyCell = 0;
  inst._props.TokenTextCells = "1,9";
  inst.setControl();

  const created = target.validators[0]({
    text: "",
    suggestionObject: suggestionRow("Name", "HT-1"),
  });

  expect(created.text).toBe("Name(HT-1)");
  expect(errors.some((m) => m.includes("TokenTextCells entry 9"))).toBe(true);
});

test("a configured instance still turns free text into a Token", () => {
  const target = inputStub();
  const { makeInstance, Token } = load({ input: target });
  const inst = makeInstance();
  inst._props.TokenKeyCell = 0;
  inst._props.TokenTextCells = "3";
  inst.setControl();

  const created = target.validators[0]({ text: "blue" });

  expect(created).toBeInstanceOf(Token);
  expect(created.key).toBe("blue");
  expect(created.text).toBe("blue");
});

// exit( ) takes the handlers back off the TARGET: a companion destroyed
// while its input survives (a nested-view rebuild that leaves the MAIN input
// in place) used to leave its token handler and validator on it for good.
test("exit() detaches the token handler and the validator from the input", () => {
  const input = {
    ...inputStub(),
    detachTokenUpdate(fn) {
      this.handlers = this.handlers.filter((f) => f !== fn);
    },
    removeValidator(fn) {
      this.validators = this.validators.filter((f) => f !== fn);
    },
  };
  const { makeInstance } = load({ input });
  const inst = makeInstance();
  inst.init();
  inst.setControl();
  expect(input.handlers).toHaveLength(1);
  expect(input.validators).toHaveLength(1);

  inst.exit();

  expect(input.handlers).toHaveLength(0);
  expect(input.validators).toHaveLength(0);
});

test("exit() before setControl, or on a target without detach, is a no-op", () => {
  const { makeInstance } = load({ input: inputStub() });
  const early = makeInstance();
  early.init();
  expect(() => early.exit()).not.toThrow();
  const inst = makeInstance();
  inst.init();
  inst.setControl();
  // the stub has no detachTokenUpdate/removeValidator
  expect(() => inst.exit()).not.toThrow();
});

// A cell's text is data, not binding syntax: through the Token's settings
// object "Pump {X}" bound to path X, "A{1" threw out of the validator and a
// backslash vanished. The token takes the text through its setters.
test("a picked row's cell text with braces and backslashes is taken as is", () => {
  const target = inputStub();
  const { makeInstance } = load({ input: target });
  const inst = makeInstance();
  inst._props.TokenKeyCell = 0;
  inst._props.TokenTextCells = "1";
  inst.setControl();

  const created = target.validators[0]({
    text: "",
    suggestionObject: suggestionRow("A{1", "Pump {X} C:\\data"),
  });

  expect(created.parsed).toBe(false);
  expect(created.key).toBe("A{1");
  expect(created.text).toBe("A{1(Pump {X} C:\\data)");
});
