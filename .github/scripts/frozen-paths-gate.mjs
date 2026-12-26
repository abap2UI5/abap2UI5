/*
 * Guard for the frozen legacy package src/99 (see AGENTS.md, "Layered Design").
 *
 * The production code of src/99 is frozen: it ships solely so existing
 * downstream installations keep compiling on upgrade, and none of it may
 * change here. The *.testclasses.abap files and the abapGit .clas.xml
 * sidecars are exempt - they run in CI and must follow the core internals
 * they assert on.
 *
 * Three things are allowed to make an object leave the package, and all
 * follow from what the freeze is for - an installation that upgrades from
 * the last release must keep compiling:
 *
 *   relocation   the same object still ships from another package under
 *                src/. abapGit installs the repository, not the folder, so
 *                nothing downstream notices.
 *   never shipped  the object is absent from the latest release tag, so it
 *                has never reached an installation in the first place.
 *   moved out    the object ships from another REPOSITORY now, named in
 *                MOVED_OUT below with that repository. An installation that
 *                still uses it installs that repository next to abap2UI5 and
 *                keeps compiling. Each entry is a maintainer decision, file by
 *                file - not a pattern that lets the next deletion through.
 *
 * The same reasoning lets an object move the OTHER way, INTO the package: it
 * shipped from another package before and ships from src/99 now, so no
 * installation loses anything, and whatever the change did to it was done
 * while it was not yet frozen. That is how an object retires - z2ui5_if_types
 * went this way once the public API stopped naming its types.
 *
 * Anything edited in place is refused either way.
 *
 * Used by `npm run check:frozen` and by the check_gates workflow, so
 * the local run and CI decide the same way. Base and head default to
 * origin/main...HEAD and are overridden by BASE_SHA / HEAD_SHA.
 */
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

// the pathspecs below are relative to where git runs: from a subfolder they
// matched nothing, and nothing changed is what this gate calls intact
const ROOT = fileURLToPath(new URL("../../", import.meta.url));

const git = (...args) =>
  execFileSync("git", args, { cwd: ROOT, encoding: "utf8" })
    .split("\n")
    .map((l) => l.trim())
    .filter(Boolean);

const EXEMPT = [
  ":(exclude)src/99/*.testclasses.abap",
  ":(exclude)src/99/*.clas.xml",
  // A popup exemption - src/99/02/z2ui5_cl_pop_*.clas.abap - was open from
  // 2026-09-22 to 2026-09-25 while the popup apps were ported off
  // z2ui5_cl_xml_view, and came out with the last ported class: an
  // exemption for one migration, not a hole in the freeze. The decision and
  // its closing are recorded in AGENTS.md, "Layered Design".
  //
  // The two src/99/01 exemptions of 2026-10-12 (the dynamic WHERE builders)
  // went with the package: src/99/01 moved to abap2UI5/abap2UI5-ext.
];

// src/99/01 - the legacy utilities - moved to abap2UI5/abap2UI5-ext
// (maintainer decision 2026-11-02; layout-management, the one addon still
// calling them, declares that repository). The production files and the
// package descriptor - the package itself leaves; test classes and sidecars
// are exempt anyway.
const UTILITIES = [
  "z2ui5_cl_util.clas.abap",
  "z2ui5_cl_util_db.clas.abap",
  "z2ui5_cl_util_ext.clas.abap",
  "z2ui5_cl_util_http.clas.abap",
  "z2ui5_cl_util_log.clas.abap",
  "z2ui5_cl_util_msg.clas.abap",
  "z2ui5_cl_util_range.clas.abap",
  "z2ui5_cl_util_xml.clas.abap",
  "z2ui5_cx_util_error.clas.abap",
  "z2ui5_t_91.tabl.xml",
  "package.devc.xml",
].map((f) => [`src/99/01/${f}`, "abap2UI5/abap2UI5-ext"]);

// The rest of the package but one object - the XML view builder,
// z2ui5_if_types and the seventeen popups - moved to the
// extension repository (maintainer decision 2026-11-17, docs/agents/
// decisions.md): first abap2UI5/frontend, which stopped being a delivery
// repository when the ICF node and the BSP came here (src/03); since
// 2026-11-25 abap2UI5-ext, which holds all of the former src/99.
const EXTENSION = "abap2UI5/abap2UI5-ext (the legacy objects)";
// z2ui5_cl_http_handler is the one object that moved nowhere: the empty
// subclass that kept the former handler name alive was deleted in the same
// decision. It is listed because it is released and gone - an ICF node or a
// handler class that named it names z2ui5_cl_ui5_http_handler now.
//
// z2ui5_if_exit followed the same day, and the package with it: the
// superseded exit name, which z2ui5_cl_ui5_user_exit looked up next to
// z2ui5_if_ui5_exit, is deleted with that second lookup. An exit class
// written against it implements z2ui5_if_ui5_exit - same methods, same
// types. src/99 does not exist any more; this gate keeps it that way (a file
// added there is "changed in place") and stays as the record of what went
// where.
const DELETED = [
  ["src/99/z2ui5_cl_http_handler.clas.abap", "nowhere - deleted, z2ui5_cl_ui5_http_handler is the name"],
  ["src/99/z2ui5_if_exit.intf.abap", "nowhere - deleted, z2ui5_if_ui5_exit is the name"],
  ["src/99/z2ui5_if_exit.intf.xml", "nowhere - deleted, z2ui5_if_ui5_exit is the name"],
  ["src/99/package.devc.xml", "nowhere - the package is empty and gone"],
];
const LEGACY = [
  "z2ui5_cl_xml_view.clas.abap",
  "z2ui5_cl_xml_view_cc.clas.abap",
  "z2ui5_if_types.intf.abap",
  "z2ui5_if_types.intf.xml",
].map((f) => [`src/99/${f}`, EXTENSION]);
const POPUPS = [
  "z2ui5_cl_pop_data.clas.abap",
  "z2ui5_cl_pop_demo_output.clas.abap",
  "z2ui5_cl_pop_error.clas.abap",
  "z2ui5_cl_pop_file_dl.clas.abap",
  "z2ui5_cl_pop_file_ul.clas.abap",
  "z2ui5_cl_pop_get_range.clas.abap",
  "z2ui5_cl_pop_get_range_m.clas.abap",
  "z2ui5_cl_pop_html.clas.abap",
  "z2ui5_cl_pop_image_editor.clas.abap",
  "z2ui5_cl_pop_input_val.clas.abap",
  "z2ui5_cl_pop_messages.clas.abap",
  "z2ui5_cl_pop_pdf.clas.abap",
  "z2ui5_cl_pop_table.clas.abap",
  "z2ui5_cl_pop_textedit.clas.abap",
  "z2ui5_cl_pop_to_confirm.clas.abap",
  "z2ui5_cl_pop_to_inform.clas.abap",
  "z2ui5_cl_pop_to_select.clas.abap",
  "package.devc.xml",
].map((f) => [`src/99/02/${f}`, EXTENSION]);

const MOVED_OUT = new Map([...UTILITIES, ...DELETED, ...LEGACY, ...POPUPS]);

const head = process.env.HEAD_SHA || "HEAD";
let base = process.env.BASE_SHA;
// a push event's before-sha can be unusable: all zeros on a branch's first
// push, or absent from a shallow/foreign clone - treat it like "not set"
// rather than letting the diff below error out
if (base) {
  if (/^0+$/.test(base)) {
    base = "";
  } else {
    try {
      execFileSync("git", ["cat-file", "-e", `${base}^{commit}`], { cwd: ROOT, stdio: "ignore" });
    } catch {
      base = "";
    }
  }
  if (!base) delete process.env.BASE_SHA;
}
if (!base) {
  try {
    execFileSync("git", ["fetch", "origin", "main", "--quiet"], { cwd: ROOT });
  } catch {
    /* offline: fall through and use whatever origin/main is on disk */
  }
  base = "origin/main";
}
// The diff and the "before" tree both start at the MERGE BASE, never at the
// base ref itself. A pull request's base.sha is the base branch's TIP, and
// diffing two-dot against it charges every change main made after the branch
// was cut to this pull request, reversed: a never-shipped object main deleted
// from src/99 came back as "added" in an older pull request, had no
// relocation source and was refused as an in-place edit of a file the change
// never touched - a red that only a rebase cleared. A push's event.before is
// the previous tip of a linear history, so its merge base with the new head
// is itself and that leg is unchanged.
const baseRef = git("merge-base", base, head)[0];
const range = [baseRef, head];

// Touched - added, modified or renamed within the package. Refused unless the
// file ARRIVED here (see below). (-d, lowercase, excludes deletions.)
const touched = git("diff", "--name-only", "--diff-filter=d", ...range, "--", "src/99", ...EXEMPT);

// Gone from src/99. Allowed only as a relocation or as a never-shipped object.
const deleted = git("diff", "--name-only", "--diff-filter=D", ...range, "--", "src/99", ...EXEMPT);

// One listing of the post-change tree; the object name IS the file name.
const tree = git("ls-tree", "-r", "--name-only", head, "--", "src");

// The tree as it was BEFORE the change, to tell an object that arrived in the
// package from one that was edited inside it.
const before = git("ls-tree", "-r", "--name-only", baseRef, "--", "src");

// The latest release tag (plain x.y.z - the -702 downport tags carry the same
// objects) and the tree it shipped. No tag reachable (a shallow clone without
// tags) means the never-shipped test simply never fires.
const release = git("tag", "--list", "--sort=-v:refname").find((t) =>
  /^[0-9]+\.[0-9]+\.[0-9]+$/.test(t),
);
const shipped = release ? git("ls-tree", "-r", "--name-only", release, "--", "src") : [];

const basename = (f) => f.slice(f.lastIndexOf("/") + 1);
const sameObject = (p, f) => basename(p) === basename(f);

/* The basename is the object name - for an OBJECT. `package.devc.xml` is not
 * one: it IS the package, and one sits in every folder under src/, so a
 * basename match finds another package's descriptor and answers "yes, it
 * still ships". That read an in-place edit of src/99/01/package.devc.xml as a
 * relocation INTO the package and a deletion of it as a relocation OUT - the
 * frozen package's own descriptor was the one file in it nothing guarded.
 *
 * So a MOVE is decided on the whole path, not on the name: the path must be
 * one that was not already in the tree before the change. Nothing changes for
 * a real relocation - z2ui5_if_types arriving from src/02 is a path that was
 * not there - and everything changes for a file that merely shares a name
 * with one that never moved. */
const has = (list, f) => list.some((p) => sameObject(p, f));
const relocatedTo = (list, f) => list.find((p) => sameObject(p, f) && !before.includes(p));
const outside99 = (list, f) =>
  list.find((p) => sameObject(p, f) && !p.startsWith("src/99/"));

// An object that shipped from another package before and sits here now moved
// IN. It was not frozen while it was changed, and it still ships - so nothing
// downstream notices, which is the whole test this gate applies.
const edited = [];
for (const f of touched) {
  // Already at this exact path before the change: not moved in, edited here.
  const from = before.includes(f) ? undefined : outside99(before, f);
  if (from) {
    console.log(`relocated into the package: ${from} -> ${f}`);
  } else {
    edited.push(f);
  }
}

const dropped = [];
for (const f of deleted) {
  const to = relocatedTo(tree, f);
  if (to) {
    console.log(`relocated, still ships: ${f} -> ${to}`);
  } else if (MOVED_OUT.has(f)) {
    console.log(`moved out, ships from ${MOVED_OUT.get(f)}: ${f}`);
  } else if (release && !has(shipped, f)) {
    console.log(`never shipped (absent from ${release}), nothing to break: ${f}`);
  } else {
    dropped.push(f);
  }
}

if (edited.length || dropped.length) {
  console.error("FAIL: src/99 production code is frozen (AGENTS.md rule 1):");
  if (edited.length) {
    console.error("  changed in place - revert:");
    edited.forEach((f) => console.error(`    ${f}`));
  }
  if (dropped.length) {
    console.error("  deleted, and the object ships nowhere else - downstream stops compiling:");
    dropped.forEach((f) => console.error(`    ${f}`));
  }
  console.error("");
  console.error("src/99 is kept only so downstream apps keep compiling.");
  console.error("Moving an object to another package is fine; dropping a released one is not.");
  console.error("Test classes and .clas.xml sidecars are exempt. See AGENTS.md, 'Layered Design'.");
  process.exit(1);
}

console.log("src/99 frozen code intact.");
