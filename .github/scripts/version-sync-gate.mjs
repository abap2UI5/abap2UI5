// Gate: the version in package.json and the one in the ABAP interface agree.
//
// There are two, and only one of them ships. `z2ui5_if_app=>version` is what
// .abapgit.xml declares as VERSION_CONSTANT, so it is the number abapGit shows
// in a system and the number the delivered frontend carries. package.json's is what the toolchain and the npm side read.
//
// Nothing kept them in step. They are edited by hand, in different files, at
// different moments of a release - and a mismatch is invisible until someone
// compares a system against a tag and finds the frontend stamped with a
// version the repository never released.

import { fileURLToPath } from "url";
import { readFileSync } from "fs";
import { join } from "path";

const ROOT = fileURLToPath(new URL("../../", import.meta.url));

const INTERFACE = "src/02/z2ui5_if_app.intf.abap";

const pkg = JSON.parse(readFileSync(join(ROOT, "package.json"), "utf8")).version;

const abap = readFileSync(join(ROOT, INTERFACE), "utf8");
const match = abap.match(/CONSTANTS\s+version\s+TYPE\s+string\s+VALUE\s+`([^`]+)`/i);

if (!match) {
  console.log(`version-sync: no \`version\` constant found in ${INTERFACE}`);
  console.log("");
  console.log("That constant is what .abapgit.xml declares as VERSION_CONSTANT - if it was");
  console.log("renamed or moved, this gate has to learn the new place.");
  process.exit(1);
}

// ...and the descriptor has to name that constant, or abapGit shows no version
// at all: the entry was dropped for a test in 2026-11 ("revert after the
// test"), never put back, and 1.151.0 to 1.153.0 shipped without it while this
// file and the repository map went on saying it was there. build-rename.yaml
// rewrites the interface name in it for a renamed installation.
const DESCRIPTOR = ".abapgit.xml";
const CONSTANT = "Z2UI5_IF_APP=>VERSION";
const declared = readFileSync(join(ROOT, DESCRIPTOR), "utf8")
  .match(/<VERSION_CONSTANT>([^<]*)<\/VERSION_CONSTANT>/)?.[1]
  ?.replace(/&gt;/g, ">");

if (declared !== CONSTANT) {
  console.log(`version-sync: ${DESCRIPTOR} declares ${declared ? `VERSION_CONSTANT ${declared}` : "no VERSION_CONSTANT"}`);
  console.log("");
  console.log(`abapGit shows the version of a repository from <VERSION_CONSTANT>${CONSTANT.replace(/>/g, "&gt;")}</VERSION_CONSTANT>`);
  console.log(`in ${DESCRIPTOR} - without the entry an installation cannot tell which release it has.`);
  process.exit(1);
}

if (match[1] !== pkg) {
  console.log("The two version numbers disagree:");
  console.log("");
  console.log(`  package.json                 ${pkg}`);
  console.log(`  ${INTERFACE}   ${match[1]}`);
  console.log("");
  console.log("The ABAP constant is the one that ships: abapGit reads it as VERSION_CONSTANT");
  console.log("and the delivered frontend carries it. Set both.");
  process.exit(1);
}

console.log(`version-sync: package.json and ${INTERFACE} both say ${pkg}, ${DESCRIPTOR} names the constant - OK`);
