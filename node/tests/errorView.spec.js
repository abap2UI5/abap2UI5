// @ts-check
const { test, expect } = require("@playwright/test");
const { loadModule } = require("./loadModule");
const { specContext, bindContext } = require("./loadLibModule");

// Tests the real bundle/webapp/core/ErrorView.js (loaded via a stubbed
// sap.ui.define). Focus: the friendly UI5 error dialog shown first, its
// Details / Restart actions, that Escape does NOT dismiss it, and the
// fallback to the raw-DOM overlay when UI5 cannot render the dialog. The raw
// overlay itself is exercised in the browser by
// node/tests/e2e/error-view.spec.js.

function load({ ui5 = true } = {}) {
  // A standard install registers a details provider (the in-app developer
  // tools), so the default here does too - the Details button and the
  // button order the tests below assert on are the normal case. The
  // "no Details button" test clears it explicitly.
  // the overlay works on the component's context (core/Context.js): the
  // state carries the details providers and the last error, ctx.errorView
  // the dialog record; the module functions are bound to this one context
  const ctx = specContext({ onErrorDetails: [() => {}], lastError: null });
  const state = ctx.state;
  const reloads = [];
  const created = { dialogs: [] };
  // Records the text passed to the async clipboard fallback so the Copy
  // button test can assert what would be copied.
  const clipboardWrites = [];
  // Minimal DOM so the raw-overlay fallback path does not throw when it runs.
  const el = () => ({
    id: "",
    style: {},
    setAttribute() {},
    appendChild() {},
    addEventListener() {},
    querySelector: () => null,
    querySelectorAll: () => [],
    focus() {},
    remove() {},
    get contentDocument() {
      return { body: { appendChild() {} }, createElement: () => el() };
    },
  });
  // the raw overlay standing on the page, when a spec puts one there
  const page = { overlay: null };
  const document = {
    getElementById: (id) =>
      id === "z2ui5ServerErrorContainer" ? page.overlay : null,
    createElement: () => el(),
    body: { appendChild() {} },
    // the raw overlay's focus containment listens on the document
    addEventListener() {},
    removeEventListener() {},
  };
  const { module, sandbox } = loadModule("core/ErrorView.js", {
    deps: {},
    sandbox: {
      document,
      window: { location: { reload: () => reloads.push(true) } },
      // The stubbed DOM has no execCommand, so copyToClipboard falls back to
      // the async clipboard API - capture what it would write.
      navigator: {
        clipboard: {
          writeText: (v) => {
            clipboardWrites.push(v);
            return Promise.resolve();
          },
        },
      },
      // The Copy button restores its label on a timer; keep it a no-op so the
      // "Copied" feedback state stays observable in the test.
      setTimeout: () => 0,
    },
  });

  // A control constructor stub: returns a plain object carrying the settings
  // so tests can inspect the built dialog / buttons and trigger their presses.
  const makeCtor = (kind) =>
    function (settings) {
      // `parsedText`: what came in through the settings object, which a
      // real control reads as binding syntax
      const inst = {
        kind,
        settings: { ...settings },
        parsedText: settings?.text,
        destroyed: false,
      };
      inst.open = () => (inst.open_called = true);
      inst.close = () => {
        inst.open_called = false;
        if (inst.settings.afterClose) inst.settings.afterClose();
      };
      inst.destroy = () => (inst.destroyed = true);
      inst.focus = () => {};
      // The dialog and its message/hint texts are styled through style
      // classes; record them so the tests can assert what got which.
      inst.classes = [];
      inst.addStyleClass = (c) => {
        inst.classes.push(c);
        return inst;
      };
      // The Copy button flips its label via setText; mirror it into settings so
      // tests can observe the "Copied" feedback.
      inst.setText = (t) => (inst.settings.text = t);
      // The message Text keeps its line breaks via setRenderWhitespace; mirror
      // it the same way so the dialog test can assert it was set.
      inst.setRenderWhitespace = (v) => (inst.settings.renderWhitespace = v);
      if (kind === "Dialog") created.dialogs.push(inst);
      return inst;
    };

  // ui5 === true    -> the controls are already loaded: the synchronous
  //                    (string) require resolves them, so the friendly dialog
  //                    renders on the first try.
  // ui5 === "async" -> the controls are NOT loaded yet: the synchronous require
  //                    returns undefined (friendly dialog skipped), but the
  //                    asynchronous (array) require loads them and the retry
  //                    renders the dialog. This models the first fatal error of
  //                    a session, e.g. a popover fragment that fails to render
  //                    before any Dialog was used.
  // ui5 === false   -> the controls can never be loaded (broken core): both the
  //                    sync require and the async errback fail, so the raw-DOM
  //                    overlay is the only display.
  const haveModules = ui5 !== false;
  const asyncOnly = ui5 === "async";
  const modules = haveModules
    ? {
        "sap/m/Dialog": makeCtor("Dialog"),
        "sap/m/Button": makeCtor("Button"),
        "sap/m/Text": makeCtor("Text"),
        // only the dialog without the details asks for it
        "sap/ui/core/Icon": makeCtor("Icon"),
      }
    : {};
  // Augment the loader-provided sap.ui (which already carries define) with a
  // require that resolves the lazily-required controls to the stubs above. It
  // emulates the two sap.ui.require signatures: the synchronous string form
  // (returns the module or undefined) and the asynchronous array form (invokes
  // the callback with the resolved modules, or the errback when unavailable).
  // Loaded synchronously from the start only when the controls are already
  // present (ui5 === true). In asyncOnly mode the sync require sees them as
  // not-yet-loaded until the async (array) require pulls them in - after which
  // the sync require resolves them, exactly like the real UI5 loader.
  let loaded = haveModules && !asyncOnly;
  sandbox.sap.ui.require = (name, callback, errback) => {
    if (Array.isArray(name)) {
      if (haveModules) {
        loaded = true;
        callback?.(...name.map((n) => modules[n]));
      } else {
        errback?.(new Error("module not loaded"));
      }
      return undefined;
    }
    return loaded ? modules[name] : undefined;
  };
  const ErrorView = bindContext(module, ctx, [
    "show",
    "restart",
    "reset",
    "reopenErrorDialog",
    "closeErrorDialog",
    "handleLogout",
  ]);
  return { ErrorView, ctx, state, reloads, created, clipboardWrites, page };
}

test.describe("ErrorView friendly dialog", () => {
  test("records the fatal error so a details provider can re-show it", () => {
    const { ErrorView, state } = load();
    const onRetry = () => {};
    ErrorView.show("Boom happened", "My Title", { onRetry });
    expect(state.lastError.title).toBe("My Title");
    expect(state.lastError.text).toBe("Boom happened");
    expect(state.lastError.onRetry).toBe(onRetry);
  });

  test("shows a dialog with Details + Copy + Restart and only the error text", () => {
    const { ErrorView, created } = load();
    ErrorView.show("some backend dump");
    expect(created.dialogs).toHaveLength(1);
    const dlg = created.dialogs[0].settings;
    // No "An unexpected error occurred" prefix - just the error text, and
    // nothing else: the whole error is shown, so there is no Details hint.
    expect(dlg.content).toHaveLength(1);
    expect(dlg.content[0].settings.text).toBe("some backend dump");
    // The squared-off styling is applied to the dialog and to the message.
    expect(created.dialogs[0].classes).toEqual(["z2ui5ErrorDialog"]);
    expect(dlg.content[0].classes).toEqual(["z2ui5ErrorMessage"]);
    expect(dlg.contentWidth).toBe("36rem");
    // The footer uses the `buttons` aggregation: Details / Copy / Restart.
    const [detailsButton, copyButton, restartButton] = dlg.buttons;
    expect(detailsButton.settings.text).toBe("Details");
    expect(copyButton.settings.text).toBe("Copy");
    expect(restartButton.settings.text).toBe("Restart");
    // Restart gets the initial focus; it is never emphasized, so it looks
    // the same next to a Retry
    expect(restartButton.settings.type).toBeUndefined();
    expect(dlg.initialFocus).toBe(restartButton);
    expect(created.dialogs[0].open_called).toBe(true);
  });

  test("Copy copies the full error text to the clipboard", () => {
    const { ErrorView, created, clipboardWrites } = load();
    ErrorView.show("full backend dump");
    const copyButton = created.dialogs[0].settings.buttons[1];
    expect(copyButton.settings.text).toBe("Copy");
    copyButton.settings.press();
    // execCommand is unavailable in the stubbed DOM, so it falls back to the
    // async clipboard API. The clipboard carries exactly what the Developer
    // Tools Error tab shows: the headline, a blank line, then the full
    // (untruncated) error text.
    expect(clipboardWrites).toEqual([
      "Application Error - Please Restart The App\n\nfull backend dump",
    ]);
    // The label flips to "Copied" as feedback.
    expect(copyButton.settings.text).toBe("Copied");
  });

  test("Copy keeps a caller-supplied title as the headline", () => {
    const { ErrorView, created, clipboardWrites } = load();
    ErrorView.show("dump text", "Custom Error Title");
    created.dialogs[0].settings.buttons[1].settings.press();
    expect(clipboardWrites).toEqual(["Custom Error Title\n\ndump text"]);
  });

  test("Escape does not dismiss the fatal-error popup", () => {
    const { ErrorView, created } = load();
    ErrorView.show("dump");
    const rejected = [];
    const resolved = [];
    created.dialogs[0].settings.escapeHandler({
      reject: () => rejected.push(true),
      resolve: () => resolved.push(true),
    });
    // The escape promise is rejected (dialog stays open) and never resolved.
    expect(rejected).toEqual([true]);
    expect(resolved).toEqual([]);
  });

  test("extracts just the error message from a SAP server error page", () => {
    const { ErrorView, created } = load();
    const htmlDump = [
      "<!DOCTYPE html><html><head><title>Application Server Error</title>",
      "<style>body { color: red; }</style>",
      '<script>var d = "20260719";</script></head><body>',
      '<p class="errorTextHeader"> <span >500 Internal Server Error</span> </p>',
      '<p class="detailText"> <span id="msgText">Division by zero</span></p>',
      '<p class="detailText"> <span id="msgText">Server time: <script>document.write(d);</script></span> </p>',
      '<div class="footerRight"><p class="bottomText"><span>&copy;</span> 2026 SAP SE, All rights reserved.</p></div>',
      "</body></html>",
    ].join("");
    ErrorView.show(htmlDump);
    const message = created.dialogs[0].settings.content[0].settings.text;
    // Only the header + the real message survive, joined with " - ".
    expect(message).toBe("500 Internal Server Error - Division by zero");
    // Noise is gone: page title, clock, copyright, styles, scripts, tags.
    expect(message).not.toContain("Application Server Error");
    expect(message).not.toContain("Server time");
    expect(message).not.toContain("SAP SE");
    expect(message).not.toContain("color: red");
    expect(message).not.toContain("20260719");
    expect(message).not.toContain("<");
  });

  test("shows only the messages of a framework dump, one per line", () => {
    const { ErrorView, state, created } = load();
    // The 500 body built by z2ui5_cx_ui5_util_error=>get_text_full: version
    // header, the `--- error ---` message chain, then the detail sections.
    const dump = [
      "abap2UI5 1.142.0 - unhandled exception in a POST request",
      "",
      "--- error ---",
      "Request failed in app ZCL_MY_APP, event ONPRESS",
      "Json parsing error: Not JSON @Line 1, Offset 1",
      "",
      "--- exception chain ---",
      "[1] Z2UI5_CX_UI5_UTIL_ERROR",
      "    position : CLASS=ZCL_MY_APP=====CP / line 42",
      "",
      "--- context ---",
      "    user     : SMITH",
    ].join("\n");
    ErrorView.show(dump);
    const content = created.dialogs[0].settings.content;
    // Only the two messages, each one its own Text control.
    const messages = content.filter((c) =>
      c.classes.includes("z2ui5ErrorMessage"),
    );
    expect(messages.map((c) => c.settings.text)).toEqual([
      "Request failed in app ZCL_MY_APP, event ONPRESS",
      "Json parsing error: Not JSON @Line 1, Offset 1",
    ]);
    // sap.m.Text would collapse the whitespace of a message without this.
    expect(messages[0].settings.renderWhitespace).toBe(true);
    // The rest of the dump is not lost, just one click away - the popup says so.
    const hint = content[content.length - 1];
    expect(hint.classes).toEqual(["z2ui5ErrorHint"]);
    expect(hint.settings.text).toBe(
      "Choose Details for the full technical information.",
    );
    // Everything else stays behind Details / Copy - and the Error tab keeps
    // the untruncated dump.
    const shown = messages.map((c) => c.settings.text).join("\n");
    expect(shown).not.toContain("abap2UI5");
    expect(shown).not.toContain("position");
    expect(shown).not.toContain("SMITH");
    expect(state.lastError.text).toBe(dump);
  });

  test("decodes an entity above U+FFFF as one character", () => {
    const { ErrorView, created } = load();
    // fromCharCode truncates a code point to 16 bits and yields a
    // different character; both spellings must survive as the same one.
    const grinning = String.fromCodePoint(0x1f600);
    ErrorView.show(
      '<p class="detailText">emoji &#128512; and &#x1F600; done</p>',
    );
    const message = created.dialogs[0].settings.content[0].settings.text;
    expect(message).toBe(`emoji ${grinning} and ${grinning} done`);
  });

  test("leaves a numeric entity outside the Unicode range as written", () => {
    const { ErrorView, created } = load();
    // String.fromCodePoint would throw a RangeError on it, and nothing in
    // the fatal-error overlay may throw.
    ErrorView.show('<p class="detailText">bad &#1114112; entity</p>');
    expect(created.dialogs[0].settings.content[0].settings.text).toBe(
      "bad &#1114112; entity",
    );
  });

  test("scans only the head of a huge HTML body for the preview", () => {
    const { ErrorView, state, created } = load();
    // The markup scan is quadratic on a body with unclosed tags, so it
    // runs on a bounded prefix. A pathological 40 KB dump must therefore
    // still come back with a preview - and with the head of the body,
    // not with a message hidden far behind the bound.
    const body =
      `<b>${"x".repeat(20000)}` +
      '<p class="errorTextHeader">LATE MESSAGE</p>' +
      '<p class="detailText">unclosed '.repeat(600);
    ErrorView.show(body);
    const message = created.dialogs[0].settings.content[0].settings.text;
    expect(message.length).toBeLessThanOrEqual(503);
    expect(message).not.toContain("LATE MESSAGE");
    // The whole body still travels to Details / Copy and the Error tab.
    expect(state.lastError.text).toBe(body);
  });

  test("keeps the single-line preview for a non-framework error", () => {
    const { ErrorView, created } = load();
    // No `--- error ---` section: a network failure is one line as before.
    ErrorView.show("Network error: failed to fetch");
    expect(created.dialogs[0].settings.content[0].settings.text).toBe(
      "Network error: failed to fetch",
    );
  });

  test("truncates a long preview but keeps the full text for the Error tab", () => {
    const { ErrorView, state, created } = load();
    const long = "x".repeat(2000);
    ErrorView.show(long);
    const message = created.dialogs[0].settings.content[0].settings.text;
    expect(message).toContain("...");
    expect(message.length).toBeLessThan(long.length);
    // A details provider still gets the untruncated text.
    expect(state.lastError.text).toBe(long);
  });

  // The overlay knows nothing about WHO shows the details: it runs the
  // registered onErrorDetails providers (devtools/DevTools.js is the
  // one a standard install registers) and leaves the button out entirely
  // when nothing registered.
  test("Details runs the registered details providers and closes the popup", () => {
    const { ErrorView, state, created } = load();
    const calls = [];
    state.onErrorDetails = [() => calls.push("first"), () => calls.push("second")];
    ErrorView.show("dump");
    const dialog = created.dialogs[0];
    dialog.settings.buttons[0].settings.press(); // Details
    expect(dialog.open_called).toBe(false); // dialog was closed
    expect(calls).toEqual(["first", "second"]);
  });

  test("no Details button when no provider registered", () => {
    const { ErrorView, state, created } = load();
    state.onErrorDetails = [];
    ErrorView.show("dump");
    const labels = created.dialogs[0].settings.buttons.map(
      (b) => b.settings.text,
    );
    expect(labels).not.toContain("Details");
    expect(labels).toContain("Copy");
  });

  test("a throwing provider does not take the overlay down", () => {
    const { ErrorView, state, created } = load();
    const calls = [];
    state.onErrorDetails = [
      () => {
        throw new Error("provider broke");
      },
      () => calls.push("second"),
    ];
    ErrorView.show("dump");
    created.dialogs[0].settings.buttons[0].settings.press();
    // the second provider still runs
    expect(calls).toEqual(["second"]);
  });

  test("offers Retry in the dialog when the caller passed one", () => {
    const { ErrorView, created } = load();
    const retries = [];
    // Server.readHttp offers a retry for network/timeout failures - the
    // request may never have reached the server, so the app state is intact
    // and re-sending the same body beats a full restart. The friendly dialog
    // is what users actually see, so it has to carry the action.
    ErrorView.show("Network error: failed to fetch", undefined, {
      onRetry: () => retries.push(true),
    });
    const dialog = created.dialogs[0];
    // Retry is the primary action then: last, emphasized, focused
    const [details, copy, restart, retry] = dialog.settings.buttons;
    expect([details.settings.text, copy.settings.text]).toEqual([
      "Details",
      "Copy",
    ]);
    expect(retry.settings.text).toBe("Retry");
    expect(restart.settings.text).toBe("Restart");
    expect(retry.settings.type).toBe("Emphasized");
    expect(restart.settings.type).toBeUndefined();
    expect(dialog.settings.initialFocus).toBe(retry);

    retry.settings.press();
    expect(dialog.open_called).toBe(false); // dialog closed first
    expect(retries).toEqual([true]);
  });

  // The developer tools' Error view offers the same Retry / Restart: pressed
  // there, the popup stayed behind them and its own Retry re-sent the
  // request a second time.
  test("closeErrorDialog takes the open dialog down without running an action", () => {
    const { ErrorView, created, ctx } = load();
    const retries = [];
    ErrorView.show("Network error", undefined, {
      onRetry: () => retries.push(true),
    });
    const dialog = created.dialogs[0];
    ErrorView.closeErrorDialog();
    expect(dialog.destroyed).toBe(true);
    expect(ctx.errorView.dialog).toBe(null);
    expect(retries).toEqual([]);
    // nothing up any more: a second call is a no-op
    expect(() => ErrorView.closeErrorDialog()).not.toThrow();
  });

  test("closeErrorDialog removes the raw overlay", () => {
    const { ErrorView, page } = load();
    let removed = 0;
    page.overlay = { remove: () => (removed += 1) };
    ErrorView.closeErrorDialog();
    expect(removed).toBe(1);
  });

  test("omits Retry when the caller offered none", () => {
    const { ErrorView, created } = load();
    ErrorView.show("dump");
    const labels = created.dialogs[0].settings.buttons.map(
      (b) => b.settings.text,
    );
    expect(labels).toEqual(["Details", "Copy", "Restart"]);
  });

  // check_hide_error_details of the exit (state.errorDetailsHidden, set from
  // every response by Server.readHttp): the user gets one plain sentence and
  // the ways out, nothing technical - the dump stays with the developer tools
  test("with the details hidden: a plain sentence, Retry and Restart only", () => {
    const { ErrorView, created, state } = load();
    state.errorDetailsHidden = true;
    ErrorView.show("Network error: Failed to fetch - the backend ...", undefined, {
      onRetry: () => {},
      summary: "No connection to the server. Check the network and retry.",
      icon: "sap-icon://disconnected",
    });
    const dlg = created.dialogs[0].settings;
    // a large icon of what happened, then the sentence
    const [icon, text] = dlg.content;
    expect(dlg.content).toHaveLength(2);
    expect(icon.kind).toBe("Icon");
    expect(icon.settings.src).toBe("sap-icon://disconnected");
    expect(icon.classes).toEqual(["z2ui5ErrorIcon"]);
    expect(text.settings.text).toBe(
      "No connection to the server. Check the network and retry.",
    );
    expect(dlg.icon).toBe("sap-icon://disconnected");
    expect(dlg.buttons.map((b) => b.settings.text)).toEqual([
      "Restart",
      "Retry",
    ]);
    // each way out carries its icon
    expect(dlg.buttons.map((b) => b.settings.icon)).toEqual([
      "sap-icon://restart",
      "sap-icon://refresh",
    ]);
    // the full text is still recorded for the developer tools
    expect(state.lastError.text).toMatch(/^Network error: Failed to fetch/);
  });

  test("with the details hidden and no summary: says which way out there is", () => {
    const { ErrorView, created, state } = load();
    state.errorDetailsHidden = true;
    ErrorView.show("ZCX_SECRET in ZCL_INTERNAL line 42");
    let dlg = created.dialogs[0].settings;
    expect(dlg.content[0].settings.src).toBe("sap-icon://message-error");
    expect(dlg.content[1].settings.text).toBe(
      "Something went wrong. Please restart the app.",
    );
    expect(dlg.buttons.map((b) => b.settings.text)).toEqual(["Restart"]);

    ErrorView.show("timeout", undefined, { onRetry: () => {} });
    dlg = created.dialogs[1].settings;
    expect(dlg.content[1].settings.text).toBe(
      "The last step could not be completed. Retry, or restart the app.",
    );
  });

  test("Restart reloads the page", () => {
    const { ErrorView, reloads, created } = load();
    ErrorView.show("dump");
    created.dialogs[0].settings.buttons[2].settings.press(); // Restart
    expect(reloads).toEqual([true]);
  });

  // An EMBEDDED component runs on a HOST's page: a reload took everything
  // the user had there with it. The component restarts the app in place
  // (ctx.restart, Component._restartApp) - the dialog closes, the page stays.
  test("an embedded app's Restart restarts it in place, the page stays", () => {
    const { ErrorView, ctx, reloads, created } = load();
    const restarts = [];
    ctx.restart = () => restarts.push(true);
    ErrorView.show("dump");
    const dialog = created.dialogs[0];
    dialog.open();
    dialog.settings.buttons[2].settings.press(); // Restart
    expect(restarts).toEqual([true]);
    expect(reloads).toEqual([]);
    expect(dialog.open_called).toBe(false);
    expect(dialog.destroyed).toBe(true);
  });

  // the same decision for every error surface - the developer tools' Error
  // view calls it as well
  test("restart( ) reloads only where no in-place restart is offered", () => {
    const standalone = load();
    standalone.ErrorView.restart();
    expect(standalone.reloads).toEqual([true]);

    const embedded = load();
    const restarts = [];
    embedded.ctx.restart = () => restarts.push(true);
    embedded.ErrorView.restart();
    expect(restarts).toEqual([true]);
    expect(embedded.reloads).toEqual([]);
  });

  test("reopenErrorDialog re-shows the popup with the last error", () => {
    const { ErrorView, created } = load();
    ErrorView.show("first dump", "First Title");
    expect(created.dialogs).toHaveLength(1);
    // Closing (e.g. the reopenErrorDialog flow) and reopening builds a
    // fresh dialog carrying the same title and text.
    created.dialogs[0].close();
    ErrorView.reopenErrorDialog();
    expect(created.dialogs).toHaveLength(2);
    expect(created.dialogs[1].settings.title).toBe("First Title");
    expect(created.dialogs[1].settings.content[0].settings.text).toBe(
      "first dump",
    );
  });

  test("a second fatal error does not stack two popups", () => {
    const { ErrorView, created } = load();
    ErrorView.show("first");
    ErrorView.show("second");
    // The first dialog is destroyed before the second opens.
    expect(created.dialogs[0].destroyed).toBe(true);
    expect(created.dialogs[1].destroyed).toBe(false);
    expect(created.dialogs[1].open_called).toBe(true);
  });

  test("a message of the framework dump keeps what stands in angle brackets", () => {
    const { ErrorView, created } = load();
    ErrorView.show(
      [
        "abap2UI5 1.142.0 - unhandled exception in a POST request",
        "",
        "--- error ---",
        "Field symbol <LS_ROW> is not assigned",
        "IF a < b AND c > d failed",
      ].join("\n"),
    );
    const messages = created.dialogs[0].settings.content.filter((c) =>
      c.classes.includes("z2ui5ErrorMessage"),
    );
    expect(messages.map((c) => c.settings.text)).toEqual([
      "Field symbol <LS_ROW> is not assigned",
      "IF a < b AND c > d failed",
    ]);
  });

  test("opens no dialog when the component is gone before its modules are loaded", () => {
    const { ErrorView, created, ctx } = load({ ui5: "async" });
    ctx.alive = false;
    ErrorView.show("late dump", "T");
    expect(created.dialogs).toHaveLength(0);
  });

  test("loads the dialog modules asynchronously and still shows the popup", () => {
    // ui5:"async" -> the synchronous require returns undefined (Dialog not
    // loaded yet, e.g. a popover fragment that fails to render on the first
    // roundtrip), but the async require loads the controls and the retry
    // renders the friendly popup - it must NOT drop to the raw-DOM overlay.
    const { ErrorView, created } = load({ ui5: "async" });
    ErrorView.show(
      "popover dump",
      "Unexpected Error Occurred - App Terminated",
    );
    expect(created.dialogs).toHaveLength(1);
    expect(created.dialogs[0].open_called).toBe(true);
    expect(created.dialogs[0].settings.content[0].settings.text).toBe(
      "popover dump",
    );
  });

  test("falls back to the raw overlay when UI5 cannot render a dialog", () => {
    // ui5:false -> sap.ui.require returns undefined for the controls (sync) and
    // the async errback fires -> the friendly dialog is skipped and the raw-DOM
    // overlay path runs without throwing (records lastError either way).
    const { ErrorView, state, created } = load({ ui5: false });
    expect(() => ErrorView.show("dump", "T")).not.toThrow();
    expect(created.dialogs).toHaveLength(0);
    expect(state.lastError.text).toBe("dump");
  });
});

// An error text is data: through the Text's settings object a {...} in it
// was a binding - the braces of a JSON snippet vanished, {= } was
// evaluated, an unbalanced { threw and took the dialog down to the overlay
test("the error lines reach their Text through the setter, not as binding syntax", () => {
  const { ErrorView, created } = load();
  ErrorView.show('bad value {"A":1}');
  const line = created.dialogs[0].settings.content[0];
  expect(line.settings.text).toBe('bad value {"A":1}');
  expect(line.parsedText).toBeUndefined();
});
