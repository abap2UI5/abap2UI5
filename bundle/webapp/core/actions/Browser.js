sap.ui.define(
  [
    "sap/m/MessageBox",
    "sap/m/library",
    "sap/ui/util/Storage",
    "z2ui5/core/Router",
    "z2ui5/core/Lib",
    "z2ui5/core/ViewSlots",
  ],
  (MessageBox, mobileLibrary, Storage, Router, Lib, ViewSlots) => {
    "use strict";

    // ------------------------------------------------------------------
    // Actions against the BROWSER rather than a UI5 control: history and
    // URL, clipboard, downloads, storage, page title/favicon, logout,
    // audio. Everything URL-shaped is validated here - these are the
    // handlers that can navigate away or hand data out of the app.
    // ------------------------------------------------------------------

    const _URLHelper = mobileLibrary.URLHelper;

    // ------------------------------------------------------------------
    // Individual event handlers - one per entry in the dispatch table at
    // the bottom. Uniform signature (oController, args) so the dispatch
    // stays trivial; handlers that don't need the controller ignore it.
    // ------------------------------------------------------------------

    // The text to copy is the app's - but an argument that parses as JSON
    // reaches the frontend as an object (the backend embeds such
    // arguments, srv_event get_event_client_ajson), and writeText( ) of an
    // object put "[object Object]" on the clipboard: an app's "copy as
    // JSON" button copied that. Written back as JSON text it is the data
    // the app sent. An EMPTY text arrives as no argument at all (the
    // backend drops a trailing empty t_arg entry), and writeText( undefined )
    // put the literal "undefined" on the clipboard - null and undefined copy
    // the empty string.
    function evClipboardCopy(oController, args) {
      const value = args[1];
      let text = value;
      if (value === null || value === undefined) text = "";
      else if (typeof value === "object") text = JSON.stringify(value);
      Lib.copyToClipboard(text);
    }

    // A data: URL carrying active HTML combined with an attacker-chosen
    // .html/.hta filename is a known drive-by vector; block executable data:
    // MIME types outright (real downloads are octet-stream, images, pdf, ...).
    const ACTIVE_DATA_MIME =
      /^data:\s*(text\/html|application\/xhtml|text\/xml|image\/svg)/i;

    // ... and the same for the FILENAME: the saved file's extension, not the
    // data: MIME type, decides how the operating system opens it, so
    // `data:application/octet-stream;base64,<html>` saved as x.html or x.hta
    // passed the MIME guard above and was the very vector it names. The
    // extensions a browser (or mshta, for .hta) opens as active
    // content; checked after the sanitizer, on the name the file gets.
    // Trailing dots count as nothing: Firefox's filename sanitizer and the
    // Windows file system both strip them, so "invoice.html." was saved as
    // invoice.html past a pattern that wanted the extension at the very end.
    const ACTIVE_FILE_EXTENSION =
      /\.(html?|shtml|xht(ml)?|svgz?|hta|mht(ml)?)[\s.]*$/i;

    // Path separators and control characters a download filename must not
    // carry, so it cannot escape the download directory or mislead.
    // eslint-disable-next-line no-control-regex -- control chars are matched on purpose here
    const UNSAFE_FILENAME_CHARS = /[\\/:*?"<>|\x00-\x1f]/g;

    function evDownloadB64File(oController, args) {
      if (!Lib.isSafeDownloadURL(args[1])) {
        Lib.logError("DOWNLOAD_B64_FILE: blocked unsafe URL");
        return;
      }
      // The active-MIME guard is tested on the URL as the BROWSER reads it,
      // not on the raw argument: the URL parser drops leading whitespace and
      // every tab or newline, and the data: URL processor strips the
      // whitespace before the MIME type - " data:text/html,...",
      // "da\tta:text/html,..." and "data: text/html,..." all passed a test
      // on the raw string and were downloaded as the HTML file this guard
      // exists to refuse. isSafeDownloadURL has just proven that it parses.
      const href = new URL(args[1], window.location.origin).href;
      if (ACTIVE_DATA_MIME.test(href)) {
        Lib.logError("DOWNLOAD_B64_FILE: blocked active data: MIME type");
        return;
      }
      // Fall back to an empty download attribute when the backend omits the
      // filename, so the anchor never carries the literal "undefined".
      const filename = String(args[2] || "").replace(
        UNSAFE_FILENAME_CHARS,
        "_",
      );
      if (ACTIVE_FILE_EXTENSION.test(filename)) {
        Lib.logError("DOWNLOAD_B64_FILE: blocked active file extension");
        return;
      }
      const a = document.createElement("a");
      a.href = args[1];
      a.download = filename;
      // A browser ignores `download` on a cross-origin http(s) URL and
      // NAVIGATES to it - in this tab, which made the action the top-level
      // redirect to any host that LOCATION_RELOAD and OPEN_NEW_TAB refuse
      // (same origin only), and ended the app. A cross-origin target gets a
      // tab of its own instead, severed like OPEN_NEW_TAB's: a response the
      // server sends as an attachment is still just downloaded.
      const parsed = new URL(href);
      if (
        (parsed.protocol === "http:" || parsed.protocol === "https:") &&
        parsed.origin !== window.location.origin
      ) {
        a.target = "_blank";
        a.rel = "noopener noreferrer";
      }
      // Firefox only triggers a programmatic download click when the anchor
      // is part of the document, so attach it briefly and remove it again.
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
    }

    // The STORE_DATA payload is the whole { TYPE, PREFIX, KEY, VALUE }
    // structure. A wire rendered into the VIEW hands it over already
    // resolved: `press="...eF(['STORE_DATA', ${/S_STORAGE}])"` is an
    // expression binding, and UI5 evaluates it when the view is built. A
    // follow-up action queued from a HANDLER cannot be resolved that way -
    // ACTIONS is pure data and nothing in the response path resolves a
    // binding in it - so the very same `${/S_STORAGE}` arrived here as the
    // literal STRING, every field destructured to undefined, and the write
    // was a silent no-op: it took the `VALUE == null` branch and removed
    // the key `undefined`. Found on the samples-controls Shopping Cart demo
    // (demo_004), whose cart never survived a restart because its write
    // lives in a handler, not on a press. So a STRING payload is read as
    // what it can only be here: the MODEL PATH of the structure. URLHELPER
    // takes its params structure the same way and had the same hole: from a
    // handler, an empty mailto: opened and a bound REDIRECT was refused.
    function boundPayload(oController, raw, action) {
      if (raw == null || typeof raw !== "string") return raw;
      // `${/S_STORAGE}`, `{/S_STORAGE}` (what _bind( ) renders) and a bare
      // `/S_STORAGE` all name the same path
      const path = Lib.modelPathOf(raw);
      if (!path) {
        Lib.logError(
          `${action}: '${raw}' is neither a payload nor a model path`,
        );
        return undefined;
      }
      // the TRACKED framework model of the slot the responding app filled
      // (ViewSlots.responseModel), exactly as SET_SIZE_LIMIT resolves it: in
      // switch mode the default slot holds the OData model and the app's
      // bound structure lives in the JSON model under http>
      const oModel = ViewSlots.responseModel(oController?.ctx, oController);
      const value = oModel?.getProperty(path);
      if (value == null) {
        Lib.logError(`${action}: nothing bound at the model path '${path}'`);
      }
      return value;
    }

    function evStoreData(oController, args) {
      const payload = boundPayload(oController, args[1], "STORE_DATA");
      // No payload means nothing to write - and nothing to REMOVE either:
      // boundPayload has already logged why a string could not be
      // resolved, and falling through here used to destructure {} and
      // call remove(undefined) under the app's prefix after that error.
      if (payload == null) {
        if (args[1] == null) {
          Lib.logError(
            "STORE_DATA: no payload - pass the storage structure or its model path",
          );
        }
        return;
      }
      const { TYPE, PREFIX, VALUE, KEY } = payload;
      try {
        // the ONE type resolution both sides share (Lib.resolveStorageType):
        // the read control (cc/Storage.js) takes the type the same way
        const storageType = Lib.resolveStorageType(
          Storage,
          TYPE,
          "STORE_DATA",
          "writing to",
        );
        const oStorage = new Storage(storageType, PREFIX);
        // UI5's Storage throws nothing: a full quota, or a browser that
        // blocks the site data, only shows in the `false` it returns
        const bDone =
          VALUE === "" || VALUE == null
            ? oStorage.remove(KEY)
            : oStorage.put(KEY, VALUE);
        if (bDone === false) {
          Lib.logError(
            `STORE_DATA: the browser storage refused key '${KEY}' - quota exceeded or storage blocked`,
          );
        }
      } catch (e) {
        Lib.logError(
          `STORE_DATA: storage operation failed for key '${KEY}'`,
          e,
        );
      }
    }

    // HASH_BACK: one step back in the browser history - the app-side
    // spelling of window.history.go(-1), which is how a UI5 router app's
    // back button leaves a full-screen page. With the app-owned hash
    // routing (cs_event-hash_attach_changed) the resulting hash change
    // round-trips like a browser Back, so the app lands exactly where the
    // history says - no composed back target, no extra history entry. The
    // optional second argument is a FALLBACK hash for the cold deep link
    // (the UI5 onNavBack pattern); Router.navBack owns the whole decision,
    // since only the router is allowed to touch the hash.
    function evHashBack(oController, args) {
      Router.navBack(oController?.ctx, args ? args[1] : undefined);
    }

    function evLocationReload(oController, args) {
      if (Lib.isValidRedirectURL(args[1])) {
        window.location.href = args[1];
      } else {
        MessageBox.error(
          "Invalid redirect URL. Only relative URLs to the same domain are allowed.",
        );
      }
    }

    // SYSTEM_LOGOUT: prefer the launchpad logout when running inside the
    // FLP; otherwise terminate a possible stateful BSP session first and
    // then navigate to the logout URL.
    //
    // The fatal-error overlay (core/ErrorView.js, handleLogout) has a
    // logout of its own and does NOT call this one, on purpose: the
    // overlay is dependency-free so it still works when the UI5 core is
    // broken, and it skips the BSP terminate and the URL validation
    // below - it only ever navigates to the launchpad logout or the fixed
    // ICF logoff URL. This handler is the app-facing logout (cs_event-
    // system_logout) and the complete one; a stateful BSP context the
    // overlay's logout leaves alive expires with the session timeout.
    function evSystemLogout(oController, args) {
      // one reading of "no URL given" for both branches: an empty second
      // argument (a legacy eF('SYSTEM_LOGOUT','') snippet) fell back to the
      // ICF logoff URL here but counted as "URL given" for the launchpad
      // branch below, which was arity-based
      const explicitUrl = args[1];
      const logoutUrl = explicitUrl || "/sap/public/bc/icf/logoff";
      try {
        const container = oController?.ctx?.state.oLaunchpad?.Container;
        // No explicit logout URL was passed: inside the launchpad, prefer
        // its own logout over the BSP/ICF redirect below.
        if (container?.logout && !explicitUrl) {
          container.logout();
          return;
        }
      } catch (e) {
        Lib.logError("SYSTEM_LOGOUT: ushell logout failed", e);
      }
      logoutViaBspTerminate(logoutUrl);
    }

    // When abap2UI5 is hosted as a BSP application,
    // /sap/public/bc/icf/logoff alone does not terminate the stateful
    // BSP context (sap-contextid stays bound to /sap/bc/bsp/sap/<app>/).
    // Hit the BSP path with ?sap-sessioncmd=logoff first so the BSP
    // runtime calls server->session->terminate( ), then go to the ICF
    // logoff to also drop the SSO2 ticket. Outside a BSP path this goes
    // straight to the logout URL.
    function logoutViaBspTerminate(logoutUrl) {
      const path = window.location.pathname;
      if (!path.startsWith("/sap/bc/bsp/")) {
        redirectToLogout(logoutUrl);
        return;
      }

      // location.pathname never contains a query string, so "?" always starts
      // the sap-sessioncmd parameter
      const bspKill = `${path}?sap-sessioncmd=logoff`;
      let done = false;
      let frame;
      const finish = () => {
        if (done) return;
        done = true;
        // Remove the hidden BSP-kill iframe. On a successful logout the page
        // navigates away and unload cleans up anyway; but if redirectToLogout
        // blocks an invalid URL (MessageBox, no navigation) the iframe would
        // otherwise leak - and accumulate over repeated logout attempts.
        if (frame) {
          try {
            frame.remove();
          } catch {
            /* already detached */
          }
          frame = null;
        }
        redirectToLogout(logoutUrl);
      };
      try {
        frame = document.createElement("iframe");
        frame.style.display = "none";
        frame.src = bspKill;
        frame.addEventListener("load", finish);
        document.body.appendChild(frame);
      } catch (e) {
        Lib.logError("SYSTEM_LOGOUT: BSP terminate iframe failed", e);
        finish();
        return;
      }
      // Safety net: never wait longer than 1.5s for the BSP terminate.
      setTimeout(finish, 1500);
    }

    function redirectToLogout(logoutUrl) {
      if (Lib.isValidRedirectURL(logoutUrl)) {
        window.location.href = logoutUrl;
      } else {
        MessageBox.error(
          "Invalid logout URL. Only relative URLs to the same domain are allowed.",
        );
      }
    }

    function evOpenNewTab(oController, args) {
      if (!Lib.isValidRedirectURL(args[1])) {
        MessageBox.error(
          "Invalid URL. Only relative URLs to the same domain are allowed.",
        );
        return;
      }
      // "noopener" severs the new tab from this window at the browser
      // level - window.opener is null over there and the call returns null
      // here, so there is no handle left to clear afterwards (clearing
      // `opener` on the returned window, what this did before, only worked
      // when the browser handed one back). "noreferrer" keeps this page's
      // URL, the draft id in its hash included, out of the Referer the new
      // tab sends. The same shape as the devtools' ADT link
      // (devtools/AbapSource.js).
      window.open(args[1], "_blank", "noopener,noreferrer");
    }

    function evUrlHelper(oController, args) {
      // a STRING here is the model path of the bound params structure (a
      // call queued from a handler, see boundPayload) - or a value that is
      // none, logged there and not run: read as an object, every field of a
      // string is undefined
      const params =
        typeof args[2] === "string"
          ? boundPayload(oController, args[2], "URLHELPER")
          : (args[2] ?? {});
      if (params == null) return;
      // A CR/LF in a recipient, a subject, a number or a URL is refused up
      // front: none of them has a line, and a mail client that decodes one
      // could read it as a header of its own. The two message texts are
      // the exception - a multi-line mail or SMS is the normal case, and
      // their line breaks go out percent-encoded as %0D%0A (RFC 2368), so
      // they never end a header: refusing them refused every mail with a
      // second paragraph.
      const MESSAGE_TEXT = { BODY: true, TEXT: true };
      const hasCrLf = ([key, v]) =>
        !MESSAGE_TEXT[key] && typeof v === "string" && /[\r\n]/.test(v);
      if (Object.entries(params).some(hasCrLf)) {
        Lib.logError("URLHELPER: blocked CR/LF in parameters");
        return;
      }
      // A message text as a URL query value: every line break as CRLF, the
      // way RFC 2368 asks and URLHelper's own mail body does it
      const encodeMessage = (text) =>
        encodeURIComponent(
          String(text)
            .split(/\r\n|\r|\n/)
            .join("\r\n"),
        );
      // A plain literal INSIDE this function on purpose, like the three
      // tables in core/actions/ControlCall.js: the abap2UI5 linter mirrors
      // this set and finds it by the exact source text `actions = {` within
      // `function evUrlHelper` in the embedded carrier (its
      // scripts/check-upstream.mjs, parseUrlHelperActions). Hoisting it to
      // module level - built once instead of four closures per call - made
      // that lookup miss, and the mirror check degraded to "SKIPPED, not
      // verified": a cross-repository check that stops checking without
      // failing. Same effect, marker intact. Prototype-less, because the
      // name comes off the wire and a plain object answers for every name
      // Object.prototype carries.
      const actions = {
        REDIRECT: () => {
          if (!Lib.isSafeRedirectProtocol(params.URL)) {
            MessageBox.error(
              "Invalid redirect URL. Only http/https protocols are allowed.",
            );
            return;
          }
          // a new window opened by URLHelper.redirect keeps window.opener
          // on 1.71 - 1.83 (it calls window.open( url, "_blank" ) bare),
          // and this is the one redirect that may leave the origin: the
          // foreign page could navigate THIS tab (reverse tabnabbing). Opened
          // the way OPEN_NEW_TAB opens, on every release
          if (params.NEW_WINDOW) {
            window.open(params.URL, "_blank", "noopener,noreferrer");
            return;
          }
          _URLHelper.redirect(params.URL, false);
        },
        // What a current triggerEmail does, spelled out: on 1.71 it
        // takes no NEW_WINDOW and always opened the mail in this window
        TRIGGER_EMAIL: () =>
          _URLHelper.redirect(
            _URLHelper.normalizeEmail(
              params.EMAIL,
              params.SUBJECT,
              params.BODY,
              params.CC,
              params.BCC,
            ),
            Boolean(params.NEW_WINDOW),
          ),
        // triggerSms takes the number alone on every release - TEXT and
        // NEW_WINDOW were dropped without a word. The text goes into the
        // URI's body (RFC 5724), the number is URLHelper's own sanitizing
        TRIGGER_SMS: () => {
          let url = _URLHelper.normalizeSms(params.TEL);
          if (typeof params.TEXT === "string" && params.TEXT !== "") {
            url += `?body=${encodeMessage(params.TEXT)}`;
          }
          _URLHelper.redirect(url, Boolean(params.NEW_WINDOW));
        },
        TRIGGER_TEL: () => _URLHelper.triggerTel(params.TEL),
      };
      Object.setPrototypeOf(actions, null);
      try {
        const fn = actions[args[1]];
        if (fn) fn();
      } catch (e) {
        Lib.logError(`URLHELPER: '${args[1]}' failed`, e);
      }
    }

    // The document title and the favicon are the PAGE's: a component that
    // does not own it (state.ownsPage false - embedded, Component.init)
    // leaves both to its host, whose page they name. Asked of the calling
    // controller's context; a caller without one (no component around it)
    // is on a page of its own.
    function ownsPage(oController) {
      return oController?.ctx?.state?.ownsPage !== false;
    }

    // The title of the screen: the document title, and inside the launchpad
    // the shell title as well - there the user reads the shell header, and
    // an app no longer branches between SET_TITLE and SET_TITLE_LAUNCHPAD
    // (z2ui5_if_client=>cs_event-set_title). Both are the page's, so an
    // embedded component that does not own the page (a section of a Fiori
    // elements app inside the launchpad) changes neither; the launchpad's
    // own BSP hands the page over (app_source, ownsPage).
    function evSetTitle(oController, args) {
      if (!ownsPage(oController)) return;
      const title = Lib.toText(args[1]);
      Lib.setShellTitle(oController?.ctx, title, "SET_TITLE");
      try {
        document.title = title;
      } catch (e) {
        Lib.logError("SET_TITLE: setting document.title failed", e);
      }
    }

    function evSetFavicon(oController, args) {
      if (!ownsPage(oController)) return;
      const href = Lib.toText(args[1]);
      // the one URL-consuming action that had no validator - no current
      // browser executes javascript: in a <link rel=icon>, but consistency
      // is what keeps the NEXT copy-paste of this shape safe
      if (!Lib.isSafeDownloadURL(href)) {
        Lib.logError(`SET_FAVICON: refused unsafe URL "${href}"`);
        return;
      }
      try {
        // Reuse the icon link the page already has instead of appending a
        // second one - which of two competing <link rel="icon"> elements the
        // browser honours is up to it, and an app that switches its icon
        // would otherwise leave one behind per change. `~=` matches one entry
        // of the whitespace-separated rel list, so a page declaring the
        // legacy rel="shortcut icon" is found too.
        const existing = /** @type {HTMLLinkElement | null} */ (
          document.head.querySelector('link[rel~="icon"]')
        );
        if (existing) {
          existing.href = href;
          return;
        }
        const link = document.createElement("link");
        link.rel = "icon";
        link.href = href;
        document.head.appendChild(link);
      } catch (e) {
        Lib.logError("SET_FAVICON: setting the favicon failed", e);
      }
    }

    // The content density of the page: the class on <body> that UI5 sizes
    // every control by, popups included (they render into the static area
    // under <body>). The GET page starts compact; an app for touch devices
    // asks for cozy (z2ui5_if_client=>cs_event-set_content_density). Two
    // values, named by the app - nothing is derived from the device here.
    // Page-wide like the title, so an embedded component that does not own
    // the page changes nothing. A class on a container inside a compact
    // body does not help: the compact rules match through it, which is why
    // the switch is on <body> and nowhere else.
    const DENSITY_CLASSES = {
      compact: "sapUiSizeCompact",
      cozy: "sapUiSizeCozy",
    };
    function evSetContentDensity(oController, args) {
      if (!ownsPage(oController)) return;
      const density = Lib.toText(args[1]).trim().toLowerCase();
      if (!Object.prototype.hasOwnProperty.call(DENSITY_CLASSES, density)) {
        Lib.logError(
          `SET_CONTENT_DENSITY: unknown density "${Lib.toText(args[1])}" - compact or cozy`,
        );
        return;
      }
      try {
        const classes = document.body.classList;
        for (const [name, cls] of Object.entries(DENSITY_CLASSES)) {
          if (name === density) classes.add(cls);
          else classes.remove(cls);
        }
      } catch (e) {
        Lib.logError("SET_CONTENT_DENSITY: setting the class failed", e);
      }
    }

    function evPlayAudio(oController, args) {
      // Only http(s)/data:/blob: sources are meaningful for Audio; validating
      // the protocol keeps this consistent with the other URL-consuming
      // actions and blocks odd schemes early.
      if (!Lib.isSafeDownloadURL(args[1])) {
        Lib.logError("PLAY_AUDIO: blocked unsafe audio URL");
        return;
      }
      try {
        const playing = new Audio(args[1]).play();
        // play() returns a Promise; a rejection (e.g. blocked by the
        // browser's autoplay policy) is not caught by the surrounding
        // try/catch and would surface as an unhandled rejection.
        if (playing?.catch) {
          playing.catch((e) =>
            Lib.logError(`PLAY_AUDIO: failed for '${args[1]}'`, e),
          );
        }
      } catch (e) {
        Lib.logError(`PLAY_AUDIO: failed for '${args[1]}'`, e);
      }
    }

    // The events this module owns in the eF dispatch (see
    // core/FrontendAction.js, which merges the domain modules' handler maps).
    const handlers = {
      CLIPBOARD_COPY: evClipboardCopy,
      DOWNLOAD_B64_FILE: evDownloadB64File,
      STORE_DATA: evStoreData,
      HASH_BACK: evHashBack,
      LOCATION_RELOAD: evLocationReload,
      SYSTEM_LOGOUT: evSystemLogout,
      OPEN_NEW_TAB: evOpenNewTab,
      URLHELPER: evUrlHelper,
      SET_TITLE: evSetTitle,
      SET_FAVICON: evSetFavicon,
      SET_CONTENT_DENSITY: evSetContentDensity,
      PLAY_AUDIO: evPlayAudio,
    };

    return { handlers };
  },
);
