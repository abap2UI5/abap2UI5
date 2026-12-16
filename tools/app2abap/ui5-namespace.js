// The UI5 identity of an installation - what a renamed installation
// (npm run rename, .github/workflows/build-rename.yaml) registers its
// frontend under, so two installations of different versions can share one
// page - one Fiori launchpad session - without sharing a module.
//
// The original installation is "z2ui5": the module ids z2ui5/core/*, the
// classes z2ui5.Component, z2ui5.cc.*, the manifest id, the inbound
// z2ui5-display. A renamed one takes a name of its own (deriveUi5Namespace)
// and every text of the frontend is rewritten to it at build time
// (renameUi5Text) - the bundles and the page's script by
// tools/app2abap/trans2abap.js (generateFrontend), the BSP's pages by
// tools/bsp_rename/rename-bsp.mjs (--ui5-namespace). For "z2ui5" both are
// the identity: the original's texts stay byte for byte what they were.
//
// THE RULE the frontend source keeps for this to work: every name of the
// frontend's own UI5 identity is a quoted literal - "z2ui5/<module>",
// "z2ui5.<Class>" or "z2ui5" itself. That is what renameUi5Text rewrites,
// and nothing else: a URL parameter ("z2ui5-bundle"), a sibling BSP
// ("z2ui5_cci"), an ABAP name ("z2ui5_cl_..."), a CSS class
// ("z2ui5ErrorDialog") or a comment's prose stay as they are. What an APP
// names - the custom controls (xmlns "z2ui5.cc", "z2ui5/cc/<Name>") and the
// two modules a view requires ("z2ui5/model/formatter", ".../clipboard") -
// is the app's contract (AGENTS.md rule 7) and keeps its name in every
// installation: the frontend maps it onto its own namespace before a view is
// built (Lib.mapAppNamespace), from a regex literal this rule leaves alone.
// node/tests/ui5Namespace.spec.js proves both halves on the generated texts.
"use strict";

const ORIGINAL = "z2ui5";

// The UI5 namespace of an installation, from the name build-rename takes:
//   zmyui5     (a customer name)        -> zmyui5
//   /ca2ui5/   (a registered namespace) -> nsca2ui5
// A registered namespace cannot be a UI5 name as it is (the slashes), may
// begin with a digit, and abap2UI5's own one is /z2ui5/ - whose bare name
// is the original's. "ns" in front of it answers all three: a letter first,
// and never "z2ui5". A customer name starts with a letter already (Z or Y
// in the customer namespace).
function deriveUi5Namespace(name) {
  const value = String(name ?? "")
    .trim()
    .toLowerCase()
    .replace(/#/g, "/");
  if (value === ORIGINAL || value === `${ORIGINAL}_`) return ORIGINAL;
  const ns = /^\/([a-z0-9][a-z0-9_]{0,7})\/$/.exec(value);
  if (ns) return `ns${ns[1]}`;
  const customer = /^([a-z][a-z0-9_]{0,9}?)_?$/.exec(value);
  if (customer) return customer[1];
  throw new Error(
    `no UI5 namespace for "${name}": a customer name (zmyui5) or a registered namespace (/ca2ui5/)`,
  );
}

function assertNamespace(ns) {
  if (!/^[a-z][a-z0-9_]*$/.test(ns)) {
    throw new Error(`"${ns}" is no UI5 namespace (a-z first, then a-z, 0-9, _)`);
  }
}

// A text of the frontend - minified JavaScript, a view, a manifest, the
// page - with the original's UI5 identity replaced by `ns`:
//   "z2ui5/..." "z2ui5.X" "z2ui5"  module ids, class and view names, the
//                                  manifest id, resource roots, the
//                                  semantic object (any quote: " ' `)
//   "abap2ui5/page/..." "abap2ui5.page..."  the namespace of the page's own
//                                  view (app_source/webapp) - the same in
//                                  every BSP, so it is the installation's too
//   "z2ui5-display"                the launchpad inbound
//   window.z2ui5                   the global UI5 1.x exports a class under,
//                                  which the embed control takes off again
function renameUi5Text(text, ns) {
  if (ns === ORIGINAL) return text;
  assertNamespace(ns);
  return String(text)
    .replace(/(["'`])z2ui5(?=[/.]|\1)/g, (m, q) => `${q}${ns}`)
    .replace(/(["'`])abap2ui5(?=[/.]page\b)/g, (m, q) => `${q}${ns}`)
    .replace(/(["'`])z2ui5-display\1/g, (m, q) => `${q}${ns}-display${q}`)
    .replace(/\bwindow\.z2ui5\b/g, () => `window.${ns}`);
}

// What must not be left in a renamed text - the check of
// node/tests/ui5Namespace.spec.js and of the rename pipeline: a quoted
// module id or class name of the original. The app-facing names live in a
// regex literal (Lib.mapAppNamespace) and are not quoted.
const ORIGINAL_IDENTITY = /(["'`])(?:z2ui5(?=[/.]|\1)|z2ui5-display\1|abap2ui5[/.]page)/;

function findOriginalIdentity(text) {
  const match = ORIGINAL_IDENTITY.exec(String(text));
  if (!match) return null;
  return String(text).slice(Math.max(0, match.index - 40), match.index + 60);
}

module.exports = {
  ORIGINAL,
  deriveUi5Namespace,
  renameUi5Text,
  findOriginalIdentity,
};
