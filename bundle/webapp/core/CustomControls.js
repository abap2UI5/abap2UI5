// The custom controls of bundle/webapp/cc/, brought in when a view asks for
// them.
//
// They are the THIRD bundle of the frontend (tools/app2abap/trans2abap.js,
// CC_DIR): about a quarter of what a page used to load on its cold start,
// for controls about one app in forty uses. The frontend bundle
// (?z2ui5-bundle) carries none of them; the backend serves them as a script
// of their own on GET <node>?z2ui5-bundle=cc
// (z2ui5_cl_ui5_http_get=>_http_get_cc) - sap.ui.require.preload( ) over
// every file of cc/, the same shape as the devtools bundle - and this
// module loads that script with a <script> element before the first view
// that needs it is built. actions/Slots awaits ensure( ) next to
// Env.loadViewLibraries( ) at each of its three builds - the MAIN view, a
// nested view, the fragment of a popup or popover - which are the only
// places of the frontend that turn XML into controls.
//
// WHAT counts as "needs it" (namesControls): a control enters a view through
// its XML, and XML can only name a class by a namespace. So the test is the
// text of the view, and it is deliberately wider than "an xmlns of z2ui5.cc":
//   - the namespace of the controls, under whatever prefix and on whatever
//     element it is declared (xmlns:z2ui5="z2ui5.cc", AGENTS.md rule 7);
//   - a module id of one (z2ui5/cc/<Name>) anywhere in the text - a
//     core:require, a template:require, JavaScript an app carries in its
//     view;
//   - the two sibling BSPs the frontend itself wires in (Component.init:
//     z2ui5_cci, the community controls, and z2ui5_ccc, the customer's own
//     artefacts), as a namespace or as a module path: code in them is not
//     ours to read, and a control there may be built on one of ours - it
//     names z2ui5/cc/<Name> as a dependency, which the loader would then
//     ask the node for.
// A false positive (a text that merely mentions the namespace) costs one
// cached request; a miss would cost the view. What the test cannot see is
// JavaScript from somewhere else again - a module in a namespace of its own
// that depends on a control. Nothing shipped does that; a view that needs
// it declares xmlns:z2ui5="z2ui5.cc".
//
// WHERE the controls come from, by deployment:
//   - the frontend came as the bundle (every deployment the backend serves:
//     its own page, the BSP and the launchpad, a host with the embed
//     control): the bundle's z2ui5/embed module carries the version of the
//     custom controls bundle it was generated with (ccBundle,
//     bundle/tail/embed.js) and the URL the frontend bundle itself was
//     loaded from (bundleUrl). The script is asked of that same node, under
//     that version: the controls are a part of THIS frontend - they call
//     its core/Lib and core/Env - so on a page that holds apps of several
//     backends they come from the backend the frontend came from, not from
//     the one the view came from, and the backend lets the browser keep
//     them for good (z2ui5_cl_ui5_http_get=>_is_bundle_versioned). Only
//     where the bundle's own URL is not known (it was not loaded by a
//     <script> element of its own) the endpoint the roundtrips go to
//     (state.url) is asked, as devtools/DevTools.js asks for its bundle;
//   - the frontend's files are served one by one (the specs that boot
//     bundle/webapp as it is, a build of the classic app): there is no such
//     module, the UI5 loader finds cc/<Name>.js where it finds everything
//     else, and nothing is done here.
//
// ONCE PER PAGE, like Env's library loads: the ui5loader is one per page,
// so controls registered for one component are there for the next, and a
// second view - or a second component - finds the load done. A load in
// flight is shared. A load that FAILED is forgotten, so the next view tries
// again, and it rejects: the build that waited for it must not go on - the
// loader would ask the node for cc/<Name>.js, get the page, and report a
// syntax error in a file nobody wrote. The rejection carries the URL and
// surfaces where every failed view build does, in the error overlay
// (View1._processAfterRendering).
//
// THE COMMUNITY CONTROLS (abap2UI5-addons/custom-controls, the namespace
// z2ui5_cci) come the same way, with two differences. They are not a text
// of this repository: the addon generates its modules into classes of its
// own, and the backend serves them on GET <node>?z2ui5-bundle=cci
// (z2ui5_cl_ui5_http_get=>_http_get_cci), so the addon needs no BSP -
// a system without BSPs can have the controls, and a page behind one
// destination reaches them where it reaches everything else. And they are
// loaded BY CONTROL, not as one bundle: two dozen controls of which a view
// uses one or two. ensure( ) reads the names of the controls off the view
// (communityControls) and asks for those it has not asked for yet, in one
// request per view - &z2ui5-name=ChartJs,Gauge. The backend answers one
// script, sap.ui.require.preload( ) over those modules and everything they
// depend on, which is the addon's knowledge and not this module's.
//
// A load of THOSE that fails does not fail the build. The addon used to be
// a BSP (z2ui5_cci, the resource root Component.init still wires in), and
// an installation that has that one has no class to answer: the node says
// 404, the script element reports an error, and the view is built as it
// always was - the UI5 loader asks the BSP. The answer is remembered for
// the page (communityOff), so such an installation pays one request per
// page load and not one per view. Where neither is installed the loader's
// own error names the module and the path it tried, as before.
//
// Rule 13 holds: the script is a file of the backend's origin, allowed by
// script-src 'self' - no inline script, no eval.
sap.ui.define([], () => {
  "use strict";

  // The URL parameter of the backend's bundles, the value that picks the
  // custom controls, and the parameter their version travels in
  // (z2ui5_cl_ui5_http_get=>c_bundle_param, c_bundle_cc,
  // c_bundle_version).
  const BUNDLE_PARAM = "z2ui5-bundle";
  const BUNDLE_CC = "cc";
  const VERSION_PARAM = "z2ui5-version";

  // ...and the value that picks the community controls, with the parameter
  // that names which of them (c_bundle_cci, c_bundle_name)
  const BUNDLE_CCI = "cci";
  const NAME_PARAM = "z2ui5-name";

  // The module the frontend bundle defines at its end (bundle/tail/embed.js)
  const EMBED_MODULE = "z2ui5/embed";

  // ...and the one the custom controls bundle defines at ITS end (CC_MARKER
  // in tools/app2abap/trans2abap.js): what tells this bundle from any other
  // answer the endpoint may give with a 200 - a logon page, a proxy's error
  // page - which a <script> element reports as loaded all the same.
  const BUNDLE_MODULE = "z2ui5/cc/bundle";

  // z2ui5.cc / z2ui5/cc, z2ui5_cci, z2ui5_ccc - see the header. The word
  // boundary keeps a longer name of somebody else's (z2ui5.ccx) out.
  const NAMES_CONTROLS = /z2ui5(?:[./]cc|_cc[ci])\b/;

  // ...and the same controls under the namespace this frontend runs under,
  // the first segment of EMBED_MODULE: "z2ui5" in the original installation,
  // a name of its own in a renamed one (tools/app2abap/ui5-namespace.js),
  // where actions/Slots has mapped the app's z2ui5.cc onto it before the
  // view reaches ensure( ) (Lib.mapAppNamespace)
  const OWN_NAMESPACE = EMBED_MODULE.split("/")[0];
  const NAMES_OWN_CONTROLS = new RegExp(`\\b${OWN_NAMESPACE}[./]cc\\b`);

  // The community controls a view names, three ways - the same three the
  // header lists for our own: an xmlns of their namespace (under whatever
  // prefix, the elements of that prefix are the controls), a module id, a
  // class name.
  const CCI_XMLNS = /\bxmlns(?::([\w.-]+))?\s*=\s*["']z2ui5_cci\.cc["']/g;
  // an element with its prefix - no expression is built from the view's text
  const CCI_ELEMENT = /<(?:([\w.-]+):)?([A-Z]\w*)[\s/>]/g;
  const CCI_MODULE = /z2ui5_cci\/cc\/(\w+)/g;
  const CCI_CLASS = /z2ui5_cci\.cc\.([A-Z]\w*)/g;
  // what all four need in the text - asked first (communityControls)
  const CCI_ANY = /z2ui5_cci/;

  // whether the controls are in (page-wide), and the load in flight
  let loaded = false;
  let loading = null;

  // the community controls asked for (page-wide): the load each name rides
  // in, settled or not - and whether this node serves them at all
  const communityLoads = new Map();
  let communityOff = false;

  function namesControls(xml) {
    const text = String(xml ?? "");
    return NAMES_CONTROLS.test(text) || NAMES_OWN_CONTROLS.test(text);
  }

  // The names of the community controls in a view, sorted - the value of
  // NAME_PARAM is the same for the same view, whatever order it names them
  // in. A name the addon does not have (an element of another namespace
  // that happens to share the prefix of an unprefixed xmlns) is the
  // backend's to skip.
  function communityControls(xml) {
    const text = String(xml ?? "");
    // every pattern below needs this text, and nearly no view has it: one
    // test instead of three passes over the XML of every view and fragment
    if (!CCI_ANY.test(text)) return [];
    const names = new Set();
    const prefixes = new Set();
    for (const [, prefix] of text.matchAll(CCI_XMLNS)) {
      prefixes.add(prefix ?? "");
    }
    if (prefixes.size) {
      for (const [, prefix, name] of text.matchAll(CCI_ELEMENT)) {
        if (prefixes.has(prefix ?? "")) names.add(name);
      }
    }
    for (const [, name] of text.matchAll(CCI_MODULE)) names.add(name);
    for (const [, name] of text.matchAll(CCI_CLASS)) names.add(name);
    return [...names].sort();
  }

  // What the frontend bundle says about itself: the version of the custom
  // controls bundle it names and the URL it was loaded from. Null when the
  // frontend did not come as a bundle. The one-id form of sap.ui.require
  // only looks: it never asks the loader for the module.
  function frontendBundle() {
    try {
      const embed = sap.ui.require(EMBED_MODULE);
      const version = embed?.ccBundle;
      if (typeof version !== "string" || !version) return null;
      const url = embed.bundleUrl;
      return { version, url: typeof url === "string" && url ? url : null };
    } catch {
      return null;
    }
  }

  // The URL the bundle is loaded from: where the frontend bundle came from,
  // else the endpoint the roundtrips go to - see the header. Its own
  // parameters are kept (sap-client, a proxy's), the bundle parameter is
  // replaced, the hash dropped. Null when neither is known.
  function bundleUrl(ctx, frontend) {
    const base = frontend.url || ctx?.state?.url;
    if (!base) return null;
    try {
      const url = new URL(base, window.location.href);
      url.hash = "";
      url.searchParams.set(BUNDLE_PARAM, BUNDLE_CC);
      url.searchParams.set(VERSION_PARAM, frontend.version);
      return url.href;
    } catch {
      return null;
    }
  }

  // The URL the community controls `names` are loaded from: the same node,
  // the same way. No version - this frontend does not know the addon's -
  // so the browser revalidates the script (a 304 once it has it).
  function communityUrl(ctx, frontend, names) {
    const base = frontend.url || ctx?.state?.url;
    if (!base) return null;
    try {
      const url = new URL(base, window.location.href);
      url.hash = "";
      url.searchParams.set(BUNDLE_PARAM, BUNDLE_CCI);
      url.searchParams.set(NAME_PARAM, names.join(","));
      url.searchParams.delete(VERSION_PARAM);
      return url.href;
    } catch {
      return null;
    }
  }

  function bundleArrived() {
    try {
      return Boolean(sap.ui.require(BUNDLE_MODULE));
    } catch {
      return false;
    }
  }

  // A script of the backend's origin, loaded with a <script> element - the
  // way the embed control loads ?z2ui5-bundle and DevTools.js its bundle.
  // Resolves once the bundle ran, rejects when it could not be fetched or
  // what came was not the bundle; the element of a failed load is removed,
  // the next try adds its own.
  //
  // A load that never settles - a proxy holding the request open, a script
  // element whose events never fire - rejects after LOAD_TIMEOUT too: the
  // view builds are one serialized chain (actions/Slots, chainBuild), and a
  // promise that never settles stalled every later build of the component,
  // a popup's and a restart's included, with nothing on screen to say so.
  // Generous on purpose: the bundle is a few hundred KB, and a slow line
  // must not turn a load that would have arrived into an error overlay.
  const LOAD_TIMEOUT = 60000;
  //
  // `arrived` is what tells the script that ran from any other 200.
  /** @returns {Promise<void>} */
  function loadScript(url, arrived) {
    return new Promise((resolve, reject) => {
      const script = document.createElement("script");
      let timer = null;
      const settle = (ok, reason) => {
        if (timer === null) return; // settled already
        clearTimeout(timer);
        timer = null;
        if (ok) {
          resolve();
          return;
        }
        script.remove();
        reject(
          new Error(
            `the custom controls this view uses could not be loaded${reason}: ${url}`,
          ),
        );
      };
      timer = setTimeout(
        () =>
          settle(false, ` (no answer within ${LOAD_TIMEOUT / 1000} seconds)`),
        LOAD_TIMEOUT,
      );
      script.src = url;
      script.async = true;
      script.onerror = () => settle(false, "");
      // the bundle's module settles in the task after the script ran
      script.onload = () => setTimeout(() => settle(arrived(), ""), 0);
      document.head.appendChild(script);
    });
  }

  // Resolves once the custom controls are registered with the loader - at
  // once for a view that names none, for a frontend whose files the loader
  // finds itself, and for every view after the first. Rejects when the
  // bundle could not be loaded (see the header).
  /** @returns {Promise<void>} */
  function ensureOwn(ctx, xml) {
    if (loaded || !namesControls(xml)) return Promise.resolve();
    const frontend = frontendBundle();
    if (!frontend) return Promise.resolve();
    // brought in by somebody else - a host, a spec - with a script of its own
    if (bundleArrived()) {
      loaded = true;
      return Promise.resolve();
    }
    if (!loading) {
      const url = bundleUrl(ctx, frontend);
      const load = url
        ? loadScript(url, bundleArrived)
        : Promise.reject(
            new Error(
              "the custom controls this view uses could not be loaded: no endpoint to load them from",
            ),
          );
      loading = load.then(
        () => {
          loaded = true;
          loading = null;
        },
        (e) => {
          loading = null;
          throw e;
        },
      );
    }
    return loading;
  }

  // Resolves once the community controls the view names were asked for and
  // the answer ran - or was refused, see the header: it never rejects. At
  // once for a view that names none, for names asked for before, and for a
  // frontend whose files the loader finds itself. Nothing tells the script
  // from another 200 here: what it registers is not asked of the loader
  // before the view is built, and a view that then misses a module fails
  // with the loader's own error.
  /** @returns {Promise<void>} */
  function ensureCommunity(ctx, xml) {
    if (communityOff) return Promise.resolve();
    const names = communityControls(xml);
    if (!names.length) return Promise.resolve();
    const frontend = frontendBundle();
    if (!frontend) return Promise.resolve();
    const missing = names.filter((name) => !communityLoads.has(name));
    if (missing.length) {
      const url = communityUrl(ctx, frontend, missing);
      const load = url
        ? loadScript(url, () => true).catch(() => {
            communityOff = true;
            for (const name of missing) communityLoads.delete(name);
          })
        : Promise.resolve();
      for (const name of missing) communityLoads.set(name, load);
    }
    return Promise.all(names.map((name) => communityLoads.get(name))).then(
      () => undefined,
    );
  }

  // Resolves once every control the view names is registered with the
  // loader - ours (rejecting when they could not be loaded) and the
  // community's (never rejecting). The two loads run side by side.
  /** @returns {Promise<void>} */
  function ensure(ctx, xml) {
    return Promise.all([ensureOwn(ctx, xml), ensureCommunity(ctx, xml)]).then(
      () => undefined,
    );
  }

  return { ensure, namesControls, communityControls };
});
