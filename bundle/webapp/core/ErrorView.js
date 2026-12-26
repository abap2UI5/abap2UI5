// The unified fatal-error overlay. Shown via Server.responseError whenever
// the app reaches an unrecoverable state - a failed roundtrip (network,
// HTTP != 2xx, bad JSON, backend dump) or a client-side failure (invalid
// view XML, post-render crash, missing SDK module). The only ways out are
// the explicit actions - Retry when the caller offered one, Restart /
// Refresh, Logout. Built from raw DOM so it still works when the UI5 core
// itself is in a broken state. No dependencies at all for the same
// reason; the component's context is handed in (core/Context.js), and what
// this module keeps between calls lives on `ctx.errorView`.
sap.ui.define([], () => {
  "use strict";

  // Errors longer than this are truncated before being shown to the user,
  // so a stack trace from the backend cannot blow up the error overlay.
  const ERROR_MAX_LENGTH = 50000;

  // The friendly dialog shows only a short preview of the error text (the
  // full text stays behind Details and in Copy); longer previews are cut.
  const PREVIEW_MAX_LENGTH = 500;

  // How much of the raw body the HTML scan below is allowed to look at.
  // Its regexes are lazy ([\s\S]*?) and therefore quadratic on a body whose
  // opening tag is never closed - a 50 KB ABAP dump with a hundred unclosed
  // <p> would be scanned a hundred times over, in the one code path that
  // has to stay fast because the app is already broken. Everything the
  // preview can show sits in the first few KB (a SAP error page carries its
  // header and message paragraphs at the top), and the untruncated text
  // still travels behind Details and Copy.
  const PREVIEW_SCAN_MAX = 16000;

  // The default headline of the fatal-error overlay. Also the first line of
  // what Copy puts on the clipboard, so it must match what a registered
  // details provider renders from ctx.state.lastError.
  const DEFAULT_TITLE = "Application Error - Please Restart The App";

  // The stylesheet that squares off the fatal-error dialog and lays out its
  // messages. Injected once, on demand - the overlay is the one place that
  // needs it and a fatal error must not depend on a stylesheet the app may
  // never load.
  const STYLE_ID = "z2ui5ErrorViewStyle";
  const DIALOG_CLASS = "z2ui5ErrorDialog";
  const MESSAGE_CLASS = "z2ui5ErrorMessage";
  const HINT_CLASS = "z2ui5ErrorHint";
  const ICON_CLASS = "z2ui5ErrorIcon";

  // The icons of the dialog: what happened (the caller may name a plainer
  // one as options.icon - a lost connection) and what each way out does, so
  // the dialog reads without its English. All in the 1.71 icon font
  // (AGENTS.md rule 21).
  const ICON_ERROR = "sap-icon://message-error";
  const ICON_RETRY = "sap-icon://refresh";
  const ICON_RESTART = "sap-icon://restart";

  // `ctx.errorView` (core/Context.js): the last dialog's inputs (title,
  // details, options), so reopenErrorDialog can re-show the popup after a
  // details provider hands control back (see openErrorDetails), and the
  // currently open friendly error dialog (dialog), so a second fatal error
  // or a reopen never stacks two of them.

  // A numeric entity as the character it names. fromCodePoint, not
  // fromCharCode: everything above U+FFFF (an emoji in a backend message,
  // any supplementary-plane character) needs a surrogate PAIR, and
  // fromCharCode truncates the code point to 16 bits and produces a
  // different character instead. A value outside the Unicode range is left
  // as written - fromCodePoint throws on it, and nothing in the fatal-error
  // overlay may throw.
  function fromCodePoint(raw, codePoint) {
    if (!(codePoint >= 0 && codePoint <= 0x10ffff)) return raw;
    return String.fromCodePoint(codePoint);
  }

  // The named entities backend error pages carry. Non-ASCII replacements go
  // through fromCharCode so this source file stays 7-bit ASCII (it is
  // embedded verbatim into an ABAP class).
  const NAMED_ENTITIES = {
    nbsp: " ",
    lt: "<",
    gt: ">",
    quot: '"',
    apos: "'",
    copy: String.fromCharCode(169),
  };

  // Decode the HTML entities that turn up in backend error pages: the named
  // ones above plus decimal and hex numeric references, in ONE pass over the
  // text instead of one full pass per entity kind (the preview path scans
  // up to 16 KB). &amp; is decoded in a second pass, last, so an
  // already-encoded entity (&amp;lt;) is not decoded twice.
  const ENTITY = /&(?:([a-z]+)|#(\d+)|#x([0-9a-f]+));/gi;
  function decodeEntities(s) {
    return s
      .replace(ENTITY, (raw, name, dec, hex) => {
        if (name) return NAMED_ENTITIES[name.toLowerCase()] ?? raw;
        if (dec) return fromCodePoint(raw, Number(dec));
        return fromCodePoint(raw, parseInt(hex, 16));
      })
      .replace(/&amp;/gi, "&");
  }

  const cleanText = (s) =>
    decodeEntities(s.replace(/<[^>]+>/g, " "))
      .replace(/\s+/g, " ")
      .trim();

  // Pull just the meaningful message out of a SAP application-server error
  // page: the error header (e.g. "500 Internal Server Error") and the message
  // paragraphs (e.g. "Division by zero"). Everything else - page title, footer,
  // copyright, the client-side clock <script> after "Server time:" - is noise
  // and dropped. Returns "" when the text is not such a page.
  function extractServerError(html) {
    const parts = [];
    const rx = /class="(?:errorTextHeader|detailText)"[^>]*>([\s\S]*?)<\/p>/gi;
    let m;
    while ((m = rx.exec(html))) parts.push(cleanText(m[1]));
    return parts.filter((t) => t && !/^server time:/i.test(t)).join(" - ");
  }

  // A framework 500 body is a sectioned plain-text dump built by
  // z2ui5_cx_ui5_util_error=>get_text_full: a version header line, then
  // `--- error ---` with the message chain (one message per line), then
  // `--- exception chain ---` (a block per cause with class, source position,
  // kernel id, attributes) and `--- context ---`. The popup shows only the
  // messages; the rest is one click away behind Details and in Copy, which
  // both work on the untruncated text. Returns "" when the text is not such
  // a dump - a network error, a client-side failure or an ABAP dump rendered
  // as an HTML error page all keep the single-line preview below.
  const ERROR_SECTION_HEADER = "--- error ---";

  function extractFrameworkMessages(text) {
    const lines = text.split("\n");
    const start = lines.findIndex(
      (line) => line.trim() === ERROR_SECTION_HEADER,
    );
    if (start < 0) return "";
    const messages = [];
    for (const line of lines.slice(start + 1)) {
      // the next section header ends the block
      if (line.trim().startsWith("---")) break;
      // the dump is plain text: a `<LS_ROW>` in a message is a field symbol
      const cleaned = line.replace(/\s+/g, " ").trim();
      if (cleaned) messages.push(cleaned);
    }
    return messages.join("\n");
  }

  // Turn the raw error text into a preview for the friendly dialog: the
  // framework's own messages when the body carries them, otherwise a
  // one-glance line. Backend errors may also arrive as a whole HTML page (an
  // ABAP dump rendered as a 500 error page): prefer the structured error
  // message, else fall back to stripping script/style/title and the remaining
  // tags. Rendered as plain text, so the stripped markup cannot execute.
  function buildErrorPreview(text) {
    if (!text) return "";
    let preview = extractFrameworkMessages(text);
    if (!preview) {
      preview = text.slice(0, PREVIEW_SCAN_MAX);
      if (/<[a-z][\s\S]*>/i.test(preview)) {
        preview =
          extractServerError(preview) ||
          cleanText(
            preview.replace(/<(script|style|title)[\s\S]*?<\/\1>/gi, " "),
          );
      }
      preview = preview.replace(/\s+/g, " ").trim();
    }
    return preview.length > PREVIEW_MAX_LENGTH
      ? `${preview.slice(0, PREVIEW_MAX_LENGTH)}...`
      : preview;
  }

  // Copy text to the clipboard, working both in a secure (HTTPS) context and
  // over plain HTTP - the latter is common for on-premise ABAP systems, where
  // the async navigator.clipboard API is unavailable. A hidden <textarea> plus
  // the classic execCommand("copy") works everywhere, so try it first and only
  // fall back to the async API when it did not copy. Returns nothing - copying
  // is best-effort and must never throw out of a fatal-error dialog.
  function copyToClipboard(text) {
    const value = String(text == null ? "" : text);
    let copied;
    const textarea = document.createElement("textarea");
    textarea.value = value;
    // Keep it out of view and out of the layout flow while it is selected.
    textarea.style.cssText =
      "position:fixed;top:-9999px;left:-9999px;opacity:0;";
    textarea.setAttribute("readonly", "");
    document.body.appendChild(textarea);
    try {
      textarea.focus();
      textarea.select();
      textarea.setSelectionRange(0, value.length);
      copied = document.execCommand("copy");
    } catch {
      copied = false;
    }
    textarea.remove();
    if (!copied && navigator.clipboard?.writeText) {
      navigator.clipboard.writeText(value).catch(() => {});
    }
  }

  // The dialog is deliberately square: a fatal error is not a regular popup,
  // and the sharp frame plus the red rule in front of every message sets it
  // apart from the app behind it. Colors come from the UI5 theme parameters
  // (with a literal fallback), so the overlay follows the app theme instead of
  // hard-coding one. Injected once and best-effort - a browser that refuses
  // the stylesheet still gets the fully functional, just unstyled, dialog.
  const DIALOG_STYLES = `
.${DIALOG_CLASS}.sapMDialog,
.${DIALOG_CLASS} .sapMDialogTitleGroup,
.${DIALOG_CLASS} .sapMIBar,
.${DIALOG_CLASS} .sapMDialogFooter,
.${DIALOG_CLASS} .sapMDialogScrollCont,
.${DIALOG_CLASS} .sapMBtnInner {
  border-radius: 0 !important;
}
.${MESSAGE_CLASS} {
  display: block;
  margin: 0 0 0.5rem 0;
  padding: 0.5rem 0.75rem;
  border-left: 0.1875rem solid var(--sapNegativeColor, #bb0000);
  background: var(--sapErrorBackground, #ffebeb);
  color: var(--sapTextColor, #32363a);
  line-height: 1.4;
  overflow-wrap: anywhere;
}
.${MESSAGE_CLASS}:last-of-type {
  margin-bottom: 0;
}
.${ICON_CLASS} {
  display: block;
  margin: 0.5rem 0 1rem 0;
  text-align: center;
  color: var(--sapNegativeColor, #bb0000);
}
.${HINT_CLASS} {
  display: block;
  margin-top: 0.75rem;
  color: var(--sapContent_LabelColor, #6a6d70);
  font-size: 0.8125rem;
}
`;

  function ensureDialogStyles() {
    try {
      if (document.getElementById(STYLE_ID)) return;
      const head = document.head || document.documentElement;
      if (!head) return;
      const style = document.createElement("style");
      style.id = STYLE_ID;
      style.textContent = DIALOG_STYLES;
      head.appendChild(style);
    } catch {
      // Styling is cosmetic - never let it take the error dialog down.
    }
  }

  // addStyleClass comes from sap.ui.core.Control, but the fatal-error path
  // must survive a half-broken core, so it is called defensively.
  function withClass(control, className) {
    if (control && typeof control.addStyleClass === "function") {
      control.addStyleClass(className);
    }
    return control;
  }

  function createContainer() {
    // Always start from a fresh element: reusing a previous overlay would
    // keep its keydown focus-trap listener alive and stack a duplicate on
    // every further show() call.
    document.getElementById("z2ui5ServerErrorContainer")?.remove();

    const container = document.createElement("div");
    container.id = "z2ui5ServerErrorContainer";
    // Square frame, same as the friendly dialog above - the two are the same
    // overlay to the user, one just renders without UI5.
    container.style.cssText = `
      position: fixed;
      top: 50%;
      left: 50%;
      transform: translate(-50%, -50%);
      width: 90%;
      height: 90%;
      background: white;
      border: 1px solid #bb0000;
      border-radius: 0;
      box-shadow: 0 0.5rem 1rem rgba(0,0,0,0.25);
      z-index: 9999;
      display: flex;
      flex-direction: column;
      font-family: "72", "72full", Arial, Helvetica, sans-serif;
    `;
    document.body.appendChild(container);
    return container;
  }

  // The exit's check_hide_error_details, as the last response reported it
  // (state.errorDetailsHidden, set by Server.readHttp): the user of this
  // installation is not shown anything technical - no error text, no
  // Details, no Copy - only one plain sentence and the ways out. The full
  // text is still recorded (state.lastError) for the developer tools.
  function detailsHidden(ctx) {
    return ctx?.state?.errorDetailsHidden === true;
  }

  // That one sentence. A caller that knows a plainer cause than "something
  // failed" hands it over as options.summary (Server.readHttp for a lost
  // connection); otherwise it only says which way out there is.
  function plainText(options) {
    if (options?.summary) return String(options.summary);
    return typeof options?.onRetry === "function"
      ? "The last step could not be completed. Retry, or restart the app."
      : "Something went wrong. Please restart the app.";
  }

  // Whether anything can show a detailed view of this error. The overlay
  // knows nothing about WHAT that is: `onErrorDetails` is a plain callback
  // array (core/AppState.js) that a details provider registers into - in a
  // standard install that is the in-app developer tools
  // (devtools/DevTools.js). With nothing registered the Details button
  // is left out entirely rather than being a no-op.
  function hasErrorDetails(ctx) {
    return (ctx?.state?.onErrorDetails || []).length > 0;
  }

  // Run the registered details providers. Each is isolated: a provider that
  // throws must not take the error overlay down with it - the fatal error is
  // still recorded in ctx.state.lastError either way. Deliberately not
  // via Lib.runCallbacks: this module imports nothing from core/Lib.js so it
  // still works when the core failed to load.
  function openErrorDetails(ctx) {
    for (const fn of ctx?.state?.onErrorDetails || []) {
      if (!fn) continue;
      try {
        fn();
      } catch {
        // provider failed - nothing more we can do here
      }
    }
  }

  // The Restart of every error surface - the friendly dialog, the raw
  // overlay, the developer tools' Error view. The component restarts the app
  // in place (ctx.restart, set by Component.init): it always runs on a
  // host's page, and reloading that took everything the user had there with
  // it. The page reload is what is left for a call without a context.
  function restart(ctx) {
    if (typeof ctx?.restart === "function") {
      ctx.restart();
      return;
    }
    window.location.reload();
  }

  // The friendly UI5 error dialog shown first: the extracted error text so the
  // cause is visible at a glance, with a Details action (handed to whatever
  // registered as a details provider) and a Restart action (see restart). Returns
  // true when it was shown, false when UI5 could not render it so the caller
  // falls back to the raw-DOM overlay. sap.m.Dialog/Button/Text are required
  // lazily so ErrorView never hard-depends on a renderable core.
  //
  // A plain Dialog (not sap.m.MessageBox) is used on purpose: a fatal error
  // leaves the app in a broken state, so the popup must not be dismissable
  // with Escape - MessageBox always closes on Escape and offers no way to
  // suppress it, whereas a Dialog with an escapeHandler that rejects stays
  // open until the user picks an explicit action.
  function showFriendlyDialog(ctx, title, details, options = {}) {
    try {
      const Dialog = sap.ui.require("sap/m/Dialog");
      const Button = sap.ui.require("sap/m/Button");
      const Text = sap.ui.require("sap/m/Text");
      if (!Dialog || !Button || !Text) return false;
      const store = ctx.errorView;
      store.title = title;
      store.details = details;
      store.options = options;
      // Never stack two error popups (a second fatal error or a reopen).
      if (store.dialog) {
        store.dialog.destroy();
        store.dialog = null;
      }
      ensureDialogStyles();
      // Show only the extracted error text; a short neutral fallback covers
      // the rare case where nothing could be extracted.
      const hidden = detailsHidden(ctx);
      const message = hidden
        ? plainText(options)
        : buildErrorPreview(details) || "An error occurred.";
      // A framework preview is one message per line: give each message its own
      // Text so the dialog reads as a list of messages instead of a paragraph.
      // Dialog.content stacks its controls vertically, so this needs no layout
      // control - sap.m.Text is the only content type the dialog depends on,
      // which is what keeps it renderable on a half-broken core.
      const content = message.split("\n").map((line) => {
        // through the setter, not the settings object: a string setting is
        // read as binding syntax, so an error text with braces (a JSON
        // snippet, a binding error) lost its {...} part, evaluated a {= }
        // expression, or threw on an unbalanced { - and the dialog fell back
        // to the raw overlay
        const text = new Text();
        text.setText(line);
        // A single message can still carry its own indentation (a chain entry
        // that slipped through), so keep whitespace. Set through the mutator
        // and guarded: the property arrived in UI5 1.60 and a control without
        // it must not take the whole dialog down (the catch below would drop
        // the user to the raw overlay).
        if (typeof text.setRenderWhitespace === "function") {
          text.setRenderWhitespace(true);
        }
        return withClass(text, MESSAGE_CLASS);
      });
      // Without the details the sentence is all there is, so a large icon
      // above it says what happened at a glance. sap.ui.core.Icon is asked
      // for like the three controls above and simply left out when it is
      // not loaded - the dialog must not depend on it.
      const Icon = hidden ? sap.ui.require("sap/ui/core/Icon") : undefined;
      if (Icon) {
        content.unshift(
          withClass(
            new Icon({ src: options.icon || ICON_ERROR, size: "3rem" }),
            ICON_CLASS,
          ),
        );
      }
      // Everything the popup left out - the exception chain, the source
      // positions, the system context - is behind Details and in Copy. Say so,
      // otherwise the shortened popup looks like all there is.
      if (!hidden && String(details || "").trim() !== message) {
        content.push(
          withClass(
            new Text({
              text: "Choose Details for the full technical information.",
            }),
            HINT_CLASS,
          ),
        );
      }
      // Retry, where the caller offered one, is the primary action:
      // emphasized, last in the footer, with the initial focus. It keeps the
      // app and what the user entered; Restart throws both away, and the
      // Enter a barcode scanner sends after every scan lands on whatever has
      // the focus. Restart looks the same in every dialog - never
      // emphasized - and has the focus only when it is the one way out.
      const hasRetry = typeof options.onRetry === "function";
      // The dialog closes first: the app restarts in place, and
      // the page - with this dialog - stays.
      const restartButton = new Button({
        text: "Restart",
        icon: ICON_RESTART,
        press: () => {
          dialog.close();
          restart(ctx);
        },
      });
      // Copy the full error text (not just the shown preview) to the clipboard
      // so the user can paste it into a ticket or chat. What lands on the
      // clipboard is exactly what the Developer Tools Error tab shows -
      // headline, blank line, then the whole untruncated dump - so a pasted
      // report is complete without opening Details first. Briefly flip the
      // label to "Copied" as feedback, then restore it (guarding against a
      // dialog that was closed in the meantime).
      const copyText = `${title || DEFAULT_TITLE}\n\n${details}`;
      const copyButton = new Button({
        text: "Copy",
        press: () => {
          copyToClipboard(copyText);
          copyButton.setText("Copied");
          setTimeout(() => {
            // deliberately the private flag, not Lib.isDestroyed: this module must
            // work when the core failed to load, so it imports nothing from it
            if (!copyButton.bIsDestroyed) copyButton.setText("Copy");
          }, 1500);
        },
      });
      // A failure that may never have reached the server (network blip, a
      // 502/503 of a gateway) leaves the app state intact, so the caller hands over a
      // retry that re-sends the exact same request. The raw overlay has
      // offered it all along; the friendly dialog is what users actually
      // see, so without this the retry was effectively unreachable and a
      // dropped connection forced a full restart.
      const buttons = [];
      // Only offered when a details provider registered - see hasErrorDetails.
      // Neither Details nor Copy when the exit hides the details.
      if (!hidden && hasErrorDetails(ctx)) {
        buttons.push(
          new Button({
            text: "Details",
            press: () => {
              dialog.close();
              openErrorDetails(ctx);
            },
          }),
        );
      }
      if (!hidden) buttons.push(copyButton);
      buttons.push(restartButton);
      let primaryButton = restartButton;
      if (hasRetry) {
        primaryButton = new Button({
          text: "Retry",
          icon: ICON_RETRY,
          type: "Emphasized",
          press: () => {
            dialog.close();
            options.onRetry();
          },
        });
        buttons.push(primaryButton);
      }
      // sap.m.Dialog does not allow more than one begin/end button, so use the
      // `buttons` aggregation to line up Details / Copy / Restart / Retry in
      // the footer.
      const dialog = new Dialog({
        title: title || "Application Error",
        type: "Message",
        state: "Error",
        icon: options.icon || ICON_ERROR,
        // Without a width the message dialog sizes itself to the longest
        // unbreakable run of the error text - a URL or a class name stretches
        // it across the screen. A fixed content width keeps the box the same
        // shape whatever the backend sent.
        contentWidth: "36rem",
        // Escape must not dismiss the fatal-error popup: rejecting the escape
        // promise keeps it open, so the only ways out are the explicit
        // actions built above.
        escapeHandler: (oPromise) => oPromise.reject(),
        content,
        buttons,
        initialFocus: primaryButton,
        afterClose: () => {
          if (store.dialog === dialog) store.dialog = null;
          dialog.destroy();
        },
      });
      withClass(dialog, DIALOG_CLASS);
      store.dialog = dialog;
      dialog.open();
      return true;
    } catch (e) {
      // The caller falls back to the raw-DOM overlay, which shows the
      // ORIGINAL error - the reason the UI5 dialog could not be built would
      // otherwise vanish with it. The console is the one channel this
      // module can count on (it imports no logger by design, and the UI5
      // core may be what just broke); the developer tools' console capture
      // carries the line into their Log tab.
      window.console?.error?.("ErrorView: friendly dialog failed", e);
      return false;
    }
  }

  // Forget the last dialog's inputs on a component teardown (Server.reset):
  // the details are an error dump of up to 50 000 characters that otherwise
  // stays referenced by this module for the life of the page. The open
  // dialog, if any, is left alone - its own afterClose releases it.
  function reset(ctx) {
    const store = ctx.errorView;
    store.title = "";
    store.details = "";
    store.options = {};
  }

  // Take down whatever error surface is up - the friendly dialog and the
  // raw-DOM overlay - without running any of its actions. For the other
  // ways out of a fatal error: the developer tools' Error view offers the
  // same Retry and Restart, and pressed there they left the popup standing
  // behind, whose own Retry then re-sent the request a second time.
  // Destroyed, not closed: nothing reopens this dialog (a later error or
  // reopenErrorDialog builds a new one), and a close would wait for an
  // animation the next popup does not want to race. No fixed ids, so
  // AGENTS.md rule 17 does not apply.
  function closeErrorDialog(ctx) {
    const store = ctx?.errorView;
    const dialog = store?.dialog;
    if (dialog) {
      store.dialog = null;
      try {
        dialog.destroy();
      } catch {
        // a dialog that cannot be destroyed is no reason to fail the action
      }
    }
    document.getElementById("z2ui5ServerErrorContainer")?.remove();
  }

  // Re-show the friendly error dialog with the last error's content - called
  // by a details provider when the user closes it, so they land back on the
  // error popup instead of the broken app. No-op if UI5 cannot render it.
  function reopenErrorDialog(ctx) {
    const store = ctx.errorView;
    return showFriendlyDialog(ctx, store.title, store.details, store.options);
  }

  // Logout via the launchpad if available; otherwise hit the SAP logoff URL.
  //
  // Deliberately NOT the SYSTEM_LOGOUT action of core/actions/Browser.js,
  // and less than it: that one first terminates a stateful BSP session
  // through a hidden iframe (?sap-sessioncmd=logoff) and validates the
  // target URL, and it is reached through the action dispatch, Lib and
  // MessageBox. This overlay exists for the moment the app is BROKEN - the
  // UI5 core may not be usable, a module may have failed to load - so it
  // is dependency-free by design (see the header) and does the one thing
  // that needs nothing: the launchpad's logout when there is one, the ICF
  // logoff otherwise. A stateful BSP context an overlay logout leaves
  // behind expires with the session timeout; Browser.js says the same from
  // its side.
  function handleLogout(ctx) {
    const fallback = () => {
      window.location.href = "/sap/public/bc/icf/logoff";
    };
    try {
      const launchpad = ctx?.state?.oLaunchpad;
      if (launchpad?.Container?.logout) {
        launchpad.Container.logout();
      } else {
        fallback();
      }
    } catch {
      fallback();
    }
  }

  // showFriendlyDialog only succeeds when sap.m.Dialog/Button/Text are already
  // loaded, because it resolves them with the synchronous sap.ui.require (which
  // returns undefined for a not-yet-loaded module). This kicks off the async
  // require for those three controls and retries the friendly popup once they
  // arrive, so a fatal error raised before any Dialog was used - most notably a
  // popover fragment that fails to render on the first roundtrip - still lands
  // in the friendly UI5 popup instead of the raw-DOM overlay. Returns true when
  // the async load was started (the caller must then NOT also show the raw
  // overlay); false when async loading is unavailable, so the caller falls back
  // right away. If the modules cannot be loaded (broken core) or still cannot
  // render, the errback / retry paths show the raw overlay so the error is
  // never swallowed.
  function loadFriendlyDialogAsync(ctx, title, details, options) {
    try {
      const require = sap?.ui?.require;
      if (typeof require !== "function") return false;
      require(["sap/m/Dialog", "sap/m/Button", "sap/m/Text"], () => {
        if (ctx?.alive === false) return;
        if (!showFriendlyDialog(ctx, title, details, options)) {
          showRawOverlay(ctx, title, details, options);
        }
      }, () => {
        if (ctx?.alive === false) return;
        showRawOverlay(ctx, title, details, options);
      });
      return true;
    } catch {
      return false;
    }
  }

  // `response` may be a string or an Error object; `title` overrides the
  // default header text; `options.onRetry` adds a Retry action that removes
  // the overlay and re-runs the failed request (offered by Server.readHttp
  // for a network failure or a 502/503, where the request may never have
  // reached the server and app state is still intact).
  function show(ctx, response, title, options = {}) {
    // V8 stacks start with "Error: <message>", but Firefox/SpiderMonkey
    // stacks are frame lines only - prepend the message when the stack does
    // not already carry it, so the overlay never shows a stack without the
    // actual error text.
    const stack = response?.stack ? String(response.stack) : "";
    const message = String(response);
    const full = stack
      ? stack.includes(message)
        ? stack
        : `${message}\n${stack}`
      : message;
    // Rendered via textContent, so the truncation marker is plain text (an
    // HTML comment would show up literally).
    const errorMessage =
      full.length > ERROR_MAX_LENGTH
        ? `${full.slice(0, ERROR_MAX_LENGTH)}\n\n[... truncated after ${ERROR_MAX_LENGTH} characters]`
        : full;

    // Record the fatal error so the Developer Tools Error tab can re-show it
    // (title, text and the same Retry action) after the overlay is gone.
    ctx.state.lastError = {
      title: title || DEFAULT_TITLE,
      text: errorMessage,
      onRetry: typeof options.onRetry === "function" ? options.onRetry : null,
    };

    // Prefer a friendly UI5 dialog (the error text + Details / Restart, plus
    // Retry when the caller offered one).
    if (showFriendlyDialog(ctx, title, errorMessage, options)) return;

    // Its modules were not loaded yet: load them asynchronously and retry, so
    // the error still lands in the friendly popup first (see
    // loadFriendlyDialogAsync). Only when async loading is unavailable do we
    // fall through to the raw-DOM overlay immediately.
    if (loadFriendlyDialogAsync(ctx, title, errorMessage, options)) return;

    showRawOverlay(ctx, title, errorMessage, options);
  }

  // The raw-DOM fatal overlay - the last-resort error display, built without
  // UI5 so it still works when the core cannot render the friendly dialog.
  function showRawOverlay(ctx, title, errorMessage, options = {}) {
    const errorContainer = createContainer();

    // Announce the overlay to assistive technology: without a dialog role
    // and focus move, a screen-reader user is never told the app crashed.
    errorContainer.setAttribute("role", "alertdialog");
    errorContainer.setAttribute("aria-modal", "true");
    errorContainer.setAttribute("aria-labelledby", "serverErrorTitle");

    // Header bar with title and action buttons.
    const headerDiv = document.createElement("div");
    headerDiv.style.cssText =
      "padding: 0.75rem 1rem; background: #bb0000; color: white; display: flex; justify-content: space-between; align-items: center; gap: 1rem;";

    const h3 = document.createElement("h3");
    h3.id = "serverErrorTitle";
    h3.textContent = title || DEFAULT_TITLE;
    h3.style.cssText = "margin: 0; font-size: 1rem; font-weight: bold;";
    headerDiv.appendChild(h3);

    const btnStyle =
      "padding: 0.375rem 0.875rem; background: white; color: #bb0000; border: 1px solid white; border-radius: 0; cursor: pointer; font: inherit; font-weight: bold; white-space: nowrap;";

    const actionsDiv = document.createElement("div");
    actionsDiv.style.cssText = "display: flex; gap: 8px;";

    // The order the buttons are added is also the Tab order and the order the
    // focus trap below cycles through.
    const addAction = (label, onClick) => {
      const button = document.createElement("button");
      button.type = "button";
      button.textContent = label;
      button.style.cssText = btnStyle;
      button.addEventListener("click", onClick);
      actionsDiv.appendChild(button);
    };

    if (typeof options.onRetry === "function") {
      addAction("Retry", () => {
        errorContainer.remove();
        options.onRetry();
      });
    }
    addAction("Refresh", () => {
      errorContainer.remove();
      restart(ctx);
    });
    addAction("Logout", () => handleLogout(ctx));

    headerDiv.appendChild(actionsDiv);
    errorContainer.appendChild(headerDiv);

    // Keep keyboard focus inside the overlay: Tab cycles through the action
    // buttons instead of escaping into the broken page behind it. The button
    // set is complete here (all appended above), so resolve first/last once
    // rather than re-querying the DOM on every Tab press.
    const trapButtons = actionsDiv.querySelectorAll("button");
    const firstTrap = trapButtons[0];
    const lastTrap = trapButtons[trapButtons.length - 1];
    errorContainer.addEventListener("keydown", (event) => {
      if (event.key !== "Tab") return;
      if (event.shiftKey && document.activeElement === firstTrap) {
        event.preventDefault();
        lastTrap.focus();
      } else if (!event.shiftKey && document.activeElement === lastTrap) {
        event.preventDefault();
        firstTrap.focus();
      }
    });

    // ...and keep it there when something ELSE moves it. The trap above only
    // sees the user's Tab, but the page behind the overlay keeps running and
    // may move the focus on its own: the root focusing the first input of
    // its first page (NavContainer autoFocus), a SET_FOCUS follow-up action
    // of a response still being rendered (the start app sends one on init),
    // a focus restore. That focus left the aria-modal overlay for good, so
    // Enter or Space acted on the broken page behind it - and the focus
    // assertions of node/tests/e2e/error-view.spec.js failed in WebKit and
    // Firefox whenever the start app's first rendering landed after the
    // overlay had opened. Same pattern as a modal sap.ui.core.Popup
    // (onFocusEvent): a focus landing outside goes back to the element of
    // the overlay that held it last. A focus landing in another dialog is
    // left there, so two modal traps never bounce the focus between them.
    // The listener drops itself on the first focus after the overlay is gone
    // (Retry, Refresh, a newer overlay replacing it), so no removal path
    // has to remember it.
    let lastFocused = firstTrap;
    const containFocus = (event) => {
      if (!errorContainer.isConnected) {
        document.removeEventListener("focusin", containFocus, true);
        return;
      }
      const target = event.target;
      if (errorContainer.contains(target)) {
        lastFocused = target;
        return;
      }
      if (
        target?.closest?.(
          '[role="dialog"], [role="alertdialog"], [aria-modal="true"]',
        )
      ) {
        return;
      }
      (lastFocused?.isConnected ? lastFocused : firstTrap)?.focus();
    };
    document.addEventListener("focusin", containFocus, true);

    // The error text itself lives inside a sandboxed iframe so any HTML
    // in the backend response cannot execute or affect the main page.
    const iframe = document.createElement("iframe");
    iframe.id = "errorIframe";
    iframe.style.cssText = "width: 100%; height: 100%; border: none; flex: 1;";
    iframe.setAttribute("sandbox", "allow-same-origin");
    errorContainer.appendChild(iframe);

    // textContent does not parse HTML, so the untrusted backend message
    // cannot execute wherever this <pre> ends up.
    const createPre = (ownerDocument) => {
      const pre = ownerDocument.createElement("pre");
      pre.style.cssText =
        "margin:0;padding:1rem;font-family:monospace;font-size:0.75rem;line-height:1.5;white-space:pre-wrap;overflow-wrap:anywhere;";
      pre.textContent = detailsHidden(ctx) ? plainText(options) : errorMessage;
      return pre;
    };

    const contentDocument = iframe.contentDocument;
    if (contentDocument) {
      const target = contentDocument.body || contentDocument.documentElement;
      target.appendChild(createPre(contentDocument));
    } else {
      // The sandboxed iframe document was not reachable (sandbox/timing
      // edge). Never leave the fatal overlay empty: fall back to a plain
      // <pre> in the container.
      errorContainer.appendChild(createPre(document));
    }

    // Move focus into the dialog so keyboard and screen-reader users land on
    // the primary action instead of the broken page behind the overlay.
    // firstTrap is that button - the trap above resolved the complete set.
    if (firstTrap) firstTrap.focus();
  }

  return {
    show,
    restart,
    handleLogout,
    reopenErrorDialog,
    closeErrorDialog,
    reset,
  };
});
