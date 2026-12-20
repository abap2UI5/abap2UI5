// Console capture of the developer tools.
//
// Brings into the app what you would otherwise have to open the browser's
// own devtools for. On a locked-down desktop, on a tablet, or in a
// customer's system where F12 is not an option, that difference is the
// difference between diagnosing a problem and not.
//
// Three sources, in increasing order of invasiveness:
//
//  1. UI5's own log (sap/base/Log). An OFFICIAL listener API - nothing is
//     patched. This is where the messages live that explain most broken
//     views: unresolved binding paths, unknown aggregations, controls that
//     could not be found, deprecated API warnings.
//
//  2. Uncaught errors and unhandled promise rejections (window listeners).
//     Also non-invasive, and the one class of failure that leaves no trace
//     anywhere else in the app.
//
//  3. console.log / info / warn / error / debug. This one DOES replace the
//     console methods. The originals are kept and always called through, so
//     the browser console keeps working exactly as before and uninstall()
//     puts them back. The one visible cost is that the browser console's
//     source link then points at this file instead of the calling line -
//     see the note on install().
//
// Like the rest of devtools/ this module is outside the framework: no
// framework module knows it exists, and devtools/DevTools.js is what
// installs it. It depends on nothing but the guarded sessionStorage access
// of devtools/Persist.js: it observes the browser and UI5 and hands the
// captured entries over as DATA. Rendering them is devtools/Log.js's job,
// which merges them with the framework's error log and the backend
// messages into one timeline (the Log tab).
//
// PAGE-WIDE, deliberately - the one part of the developer tools that is
// not per component context (core/Context.js): there is one
// window.console, one sap/base/Log and one window to listen on, and a
// console line names no component. So the capture is installed ONCE and
// counted: DevTools.install of every context calls install( ), the first
// call patches, DevTools.exit calls uninstall( ), and only the last one
// un-patches - a second context's install/exit neither double-wraps the
// console nor pulls the capture out from under the first. The error
// subscribers (addOnError) are a set for the same reason: every context's
// tools want to hear about an error-level entry, and each takes its own
// hook off again at exit.
sap.ui.define(["z2ui5/devtools/Persist"], (Persist) => {
  "use strict";

  // Ring size. Console output is far chattier than the roundtrip history,
  // so this is bigger - but every entry is a short string, which keeps the
  // whole buffer in the same order of magnitude as the error log.
  const MAX_ENTRIES = 300;

  // Per-entry cap. A single console.log of a large table would otherwise
  // put megabytes into the ring.
  const MAX_TEXT_CHARS = 2000;

  // Depth at which an argument stops being expanded.
  const MAX_DEPTH = 4;

  // Items of an array that are expanded; the rest is one marker. The depth
  // cap alone counts nesting, and scalars pass at any depth, so root, table,
  // row, column serialized a 10,000-row table IN FULL (millions of
  // characters, tens of milliseconds) on every console.log of a model
  // before the 2000-character cut - paid by every user, since the capture
  // installs unconditionally.
  const MAX_ITEMS = 20;

  // Nodes one entry may walk before the rest is one marker. This bounds the
  // WALK; the width caps above bound the OUTPUT, an array and an object
  // alike - a map-shaped object (one key per row, a lookup with thousands of
  // keys) is ONE node however wide it is, so this cap never saw it.
  const MAX_NODES = 1000;

  // sessionStorage key of the entries carried across a page reload, and
  // how many travel. Only ERROR level: an app that died and was reloaded
  // throws away exactly the evidence you need, and the errors are the
  // part of it worth the storage.
  const RELOAD_KEY = "z2ui5.devtools.console";
  const RELOAD_MAX_ENTRIES = 40;

  // Opt-in: announce an error-level entry to whoever subscribed via
  // addOnError. The developer tools turn that into "open on the Log tab"
  // (devtools/DevTools.js, the console capture has no tab of its own since
  // devtools/Log.js merged the three logs); the setting lives HERE because
  // this is where the errors are, and because the dialog and the lifecycle
  // facade both need to reach it without importing each other.
  const ALERT_KEY = "z2ui5.devtools.openOnError";

  // The console methods that are captured. Kept as a list so uninstall()
  // restores exactly what install() replaced.
  const METHODS = ["log", "info", "warn", "error", "debug"];

  // Oldest first: { ts, level, source, text }.
  let entries = [];
  let dropped = 0;

  const originals = {};
  // contexts that hold the capture installed - see the module header
  let users = 0;
  // What each of them says about the exit's check_hide_error_details
  // (state.errorDetailsHidden): the capture is page-wide and knows no
  // component, so the one that installs it hands over how to ask
  // (install( isHidden )). For a user the details are hidden from, nothing
  // is written away for the next page load - the tools that would show it
  // do not open for that user either (devtools/DevTools.js).
  const hiddenChecks = new Set();
  function detailsHidden() {
    for (const check of hiddenChecks) {
      try {
        if (check() === true) return true;
      } catch {
        // a check that throws says nothing
      }
    }
    return false;
  }
  let ui5Listener = null;
  let onWindowError = null;
  let onRejection = null;
  let onPageHide = null;

  // Notification of an error-level entry, used by devtools/DevTools.js
  // for its "open on error" option - one subscriber per context's tools.
  const onErrorEntry = new Set();

  // Re-entrancy guard: formatting an argument must never end up calling a
  // captured console method again (a getter that logs, a toJSON that
  // warns). One flag is enough - capture is synchronous.
  let capturing = false;

  // The line sap/base/Log is about to ECHO to console.* for the entry the
  // listener just handed over. Both of those are sources here (1 and 3
  // above), so every UI5 entry above the active level landed in the ring
  // TWICE - once richly from the listener, once as the flattened console
  // line - and the 300 entries were in truth 150. Log notifies its
  // listeners first and echoes immediately afterwards, in the same call, so
  // remembering that one line is enough to recognise the echo and drop it:
  // see captureConsole. The listener entry is the one worth keeping - it
  // has the component and the details as fields, which the echo joins into
  // one string.
  let pendingUi5Echo = null;

  function push(level, source, text) {
    if (entries.length >= MAX_ENTRIES) {
      entries.shift();
      dropped += 1;
    }
    let body = text;
    if (body.length > MAX_TEXT_CHARS) {
      body = `${body.slice(0, MAX_TEXT_CHARS)}... (${body.length} chars)`;
    }
    const entry = {
      ts: new Date().toISOString(),
      level,
      source,
      text: body,
    };
    entries.push(entry);
    if (level === "error" && onErrorEntry.size && isAlertOnError()) {
      for (const fn of onErrorEntry) {
        try {
          fn(entry);
        } catch {
          // a subscriber must never break the capture
        }
      }
    }
  }

  function addOnError(fn) {
    if (typeof fn === "function") onErrorEntry.add(fn);
  }

  function removeOnError(fn) {
    onErrorEntry.delete(fn);
  }

  function isAlertOnError() {
    return Persist.readFlag(ALERT_KEY);
  }

  function setAlertOnError(enabled) {
    Persist.writeFlag(ALERT_KEY, enabled);
  }

  // Carry the error-level entries into the next page load (see RELOAD_KEY).
  // Only this load's own: an entry restore( ) brought in from the load
  // before is not carried on again, or an error of the first load came back
  // on every reload after it, for good.
  function persist() {
    if (detailsHidden()) return;
    const errors = entries
      .filter((entry) => entry.level === "error" && !entry.previousLoad)
      .slice(-RELOAD_MAX_ENTRIES)
      .map((entry) => ({ ...entry, previousLoad: true }));
    Persist.saveList(RELOAD_KEY, errors);
  }

  function restore() {
    const stored = Persist.takeList(RELOAD_KEY);
    if (stored.length) entries = stored.slice(-RELOAD_MAX_ENTRIES);
  }

  // Errors are recognised by SHAPE, not with `instanceof Error`: an error
  // thrown in another realm (an iframe, a worker, a library bundled with
  // its own Error) is not an instance of this realm's Error, and losing
  // its stack is exactly the case this capture exists for.
  function isErrorLike(value) {
    if (!value || typeof value !== "object") return false;
    if (Object.prototype.toString.call(value) === "[object Error]") return true;
    return typeof value.stack === "string" && typeof value.message === "string";
  }

  // Render one console argument the way the browser console would - but as
  // a string, and without ever throwing. Errors keep their stack, which is
  // the whole point of capturing them.
  function renderArg(value) {
    if (value === undefined) return "undefined";
    if (value === null) return "null";
    const type = typeof value;
    if (type === "string") return value;
    if (type === "number" || type === "boolean" || type === "bigint") {
      return String(value);
    }
    if (type === "function") return `[function ${value.name || "anonymous"}]`;
    if (type === "symbol") return String(value);
    if (isErrorLike(value)) {
      return value.stack || `${value.name || "Error"}: ${value.message}`;
    }
    try {
      // A plain stringify covers arrays and objects; the replacer keeps a
      // circular graph (a UI5 control reaches its parent) from throwing -
      // and it is ALSO where the depth and the array caps have to live:
      // stringify walks the graph itself, so a depth parameter on this
      // function never counted anything and MAX_DEPTH was dead code while a
      // console.log(oModel.getData()) serialized a multi-MB model in full
      // before the 2000-char cut.
      //
      // The ANCESTOR CHAIN is what answers both questions - "is this a
      // cycle" and "how deep is this node" - and it has to be the chain,
      // not a flat set of everything seen: with a set, a value referenced
      // TWICE IN SIBLING BRANCHES (one lookup table two rows point at, one
      // control two entries name) was reported as "[Circular]" although
      // nothing loops, which is a wrong diagnostic in the one tool a
      // developer without F12 has. `this` is the object the key belongs to,
      // so the stack unwinds back to it before the test.
      // devtools/Format.js toJson( ) tracks the same chain for the same
      // reason - change them together.
      //
      // A long array is replaced by its first MAX_ITEMS items plus a
      // marker, and the REPLACEMENT is what stringify walks next, so its
      // children arrive with the copy as `this`: walked maps it back to the
      // original, which is what keeps the chain - and with it a
      // self-referencing long array - intact.
      const ancestors = [];
      const walked = new WeakMap();
      let nodes = 0;
      return JSON.stringify(value, function replace(key, val) {
        if (typeof val === "object" && val !== null) {
          if (++nodes > MAX_NODES) return "[...]";
          const holder = walked.get(this) || this;
          while (
            ancestors.length > 0 &&
            ancestors[ancestors.length - 1] !== holder
          ) {
            ancestors.pop();
          }
          if (ancestors.includes(val)) return "[Circular]";
          // the chain holds root..parent, so its length IS this node's
          // depth below the root
          if (ancestors.length >= MAX_DEPTH) return "[...]";
          ancestors.push(val);
          if (Array.isArray(val) && val.length > MAX_ITEMS) {
            const head = val.slice(0, MAX_ITEMS);
            head.push(`[... ${val.length - MAX_ITEMS} more]`);
            walked.set(head, val);
            return head;
          }
          // The same treatment for an OBJECT with many keys, because
          // MAX_NODES bounds the WALK and not the OUTPUT: a flat lookup is
          // one node whatever its width, so nothing stopped it, and a
          // replacer cannot drop a key - it answers a key's value. Measured
          // before this branch existed: a 3,000-key flat object rendered
          // 45,781 characters and a 3,000-entry map-shaped one 63,654, both
          // built in full on every console.log and then thrown away by the
          // 2,000-character cut, while the same data in an ARRAY rendered
          // 129 and 459. Same copy-and-remap mechanics as the array above,
          // so the ancestor chain survives it.
          const keys = Object.keys(val);
          if (keys.length > MAX_ITEMS) {
            const head = {};
            for (const k of keys.slice(0, MAX_ITEMS)) head[k] = val[k];
            head[`... ${keys.length - MAX_ITEMS} more`] = "[...]";
            walked.set(head, val);
            return head;
          }
        }
        if (isErrorLike(val)) return val.stack || String(val);
        return val;
      });
    } catch {
      try {
        return String(value);
      } catch {
        return "[unrenderable]";
      }
    }
  }

  function renderArgs(args) {
    return args.map(renderArg).join(" ");
  }

  // ------------------------------------------------------------------
  // Sources
  // ------------------------------------------------------------------

  function captureConsole(level, args) {
    if (capturing) return;
    capturing = true;
    try {
      const text = renderArgs(args);
      // Consumed either way: the echo follows its listener call directly,
      // so a line that is not it is proof the echo did not come (a level
      // whose console method is not captured, a console that dropped it).
      const echo = pendingUi5Echo;
      pendingUi5Echo = null;
      // startsWith, not equality: an Error passed as the details makes Log
      // echo `logText, "\n", oError` - three arguments, one rendered string
      // here, and the entry the listener already carries has the same text.
      if (echo && (text === echo || text.startsWith(`${echo} `))) return;
      push(level, "console", text);
    } catch {
      // capture must never break the call it is observing
    } finally {
      capturing = false;
    }
  }

  // UI5 log levels are numeric (Log.Level): 0 FATAL, 1 ERROR, 2 WARNING,
  // 3 INFO, 4 DEBUG, 5 TRACE (NONE is -1, ALL is 6 - neither is ever the
  // level of an entry). Mapped onto the console level names so one
  // rendering serves both sources. The table used to start at 1, which
  // shifted every level by one: a WARNING was recorded as an error - and
  // opened the tools through the open-on-error hook on every binding
  // warning - INFO showed as a warning and FATAL fell through to info.
  const UI5_LEVELS = {
    0: "error",
    1: "error",
    2: "warn",
    3: "info",
    4: "debug",
    5: "debug",
  };

  function captureUi5(logEntry) {
    try {
      const level = UI5_LEVELS[logEntry?.level] || "info";
      const component = logEntry?.component ? `[${logEntry.component}] ` : "";
      const details = logEntry?.details ? ` - ${logEntry.details}` : "";
      // Lib.logError mirrors its ring into sap/base/Log under the
      // component "z2ui5" so the browser console shows it; the ring itself
      // is already a source of the Log tab (devtools/Log.js), so the
      // mirror is not kept a second time - only its console echo below is
      // still recognised as one
      if (logEntry?.component !== "z2ui5") {
        push(level, "ui5", `${component}${logEntry?.message || ""}${details}`);
      }
      // Rebuilt exactly as sap/base/Log builds the line it is about to
      // print (`date time message - details component`, unchanged from 1.71
      // to today), so the next console capture recognises its own echo.
      pendingUi5Echo =
        `${logEntry?.date || ""} ${logEntry?.time || ""} ` +
        `${logEntry?.message || ""} - ${logEntry?.details || ""} ` +
        `${logEntry?.component || ""}`;
    } catch {
      // never let a malformed log entry escape
    }
  }

  // ------------------------------------------------------------------
  // Install / uninstall
  // ------------------------------------------------------------------

  function installConsole() {
    for (const name of METHODS) {
      const original = window.console?.[name];
      if (typeof original !== "function") continue;
      originals[name] = original;
      // The original is called FIRST and always, so the browser console
      // behaves exactly as it did before - this only adds a copy. The cost
      // is that the console's source link now resolves to this wrapper
      // rather than the calling line; capturing the call at all is what
      // buys the in-app log, and uninstall() restores the native methods.
      window.console[name] = function (...args) {
        try {
          original.apply(window.console, args);
        } finally {
          captureConsole(name, args);
        }
      };
    }
  }

  function uninstallConsole() {
    for (const [name, original] of Object.entries(originals)) {
      window.console[name] = original;
      delete originals[name];
    }
  }

  function installUi5Log() {
    const Log = sap.ui.require("sap/base/Log");
    if (!Log?.addLogListener) return;
    ui5Listener = { onLogEntry: captureUi5 };
    try {
      Log.addLogListener(ui5Listener);
    } catch {
      ui5Listener = null;
    }
  }

  function uninstallUi5Log() {
    if (!ui5Listener) return;
    const Log = sap.ui.require("sap/base/Log");
    try {
      Log?.removeLogListener?.(ui5Listener);
    } catch {
      // listener already gone
    }
    ui5Listener = null;
  }

  function install(isHidden) {
    if (typeof isHidden === "function") hiddenChecks.add(isHidden);
    users += 1;
    if (users > 1) return;
    restore();

    onWindowError = (event) => {
      const stack = event?.error?.stack;
      // A stack already carries the position. Appending it anyway put it at
      // the end of the LAST stack line, where it reads as part of the
      // deepest frame - only add it when there is no stack to place it in.
      if (stack) {
        push("error", "uncaught", stack);
        return;
      }
      const where = event?.filename
        ? ` (${event.filename}:${event.lineno || 0}:${event.colno || 0})`
        : "";
      push("error", "uncaught", `${event?.message || "unknown error"}${where}`);
    };
    onRejection = (event) => {
      const reason = event?.reason;
      push(
        "error",
        "rejection",
        reason?.stack || renderArg(reason) || "unhandled rejection",
      );
    };
    onPageHide = persist;
    window.addEventListener("error", onWindowError);
    window.addEventListener("unhandledrejection", onRejection);
    window.addEventListener("pagehide", onPageHide);

    installUi5Log();
    installConsole();
  }

  function uninstall(isHidden) {
    hiddenChecks.delete(isHidden);
    if (!users) return;
    users -= 1;
    if (users) return;
    uninstallConsole();
    uninstallUi5Log();
    if (onWindowError) window.removeEventListener("error", onWindowError);
    if (onRejection) {
      window.removeEventListener("unhandledrejection", onRejection);
    }
    if (onPageHide) window.removeEventListener("pagehide", onPageHide);
    onWindowError = null;
    onRejection = null;
    onPageHide = null;
    onErrorEntry.clear();
    pendingUi5Echo = null;
    entries = [];
    dropped = 0;
  }

  function getEntries() {
    return entries;
  }

  // How many entries the ring had to drop, so the log can say so rather
  // than silently looking complete.
  function getDropped() {
    return dropped;
  }

  return {
    install,
    uninstall,
    addOnError,
    removeOnError,
    isAlertOnError,
    setAlertOnError,
    getEntries,
    getDropped,
    // exposed for the unit specs
    _internals: {
      renderArg,
      MAX_ENTRIES,
      MAX_TEXT_CHARS,
      MAX_ITEMS,
      MAX_NODES,
    },
  };
});
