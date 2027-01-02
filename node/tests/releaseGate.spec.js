// @ts-check
const { test, expect } = require("@playwright/test");
const { spawnSync } = require("child_process");
const fs = require("fs");
const os = require("os");
const path = require("path");

const GATE = path.join(__dirname, "..", "..", ".github", "scripts", "release-gate.mjs");

/** The gate over a throwaway tree at 1.2.0 with this section under its heading. */
function runGate(section) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "release-gate-"));
  const write = (file, text) => {
    fs.mkdirSync(path.dirname(path.join(dir, file)), { recursive: true });
    fs.writeFileSync(path.join(dir, file), text);
  };
  try {
    // the gate reads the tree it stands in
    write(".github/scripts/release-gate.mjs", fs.readFileSync(GATE, "utf8"));
    write("package.json", JSON.stringify({ version: "1.2.0" }));
    write("src/02/z2ui5_if_app.intf.abap", "  CONSTANTS version TYPE string VALUE `1.2.0`.\n");
    write(
      "changelog.txt",
      "unreleased\n----------\n\n" +
        `2026-02-01 v1.2.0\n-----------------\n${section}\n` +
        "2026-01-01 v1.1.0\n-----------------\n+ the release before\n",
    );
    const run = spawnSync(process.execPath, [path.join(dir, ".github/scripts/release-gate.mjs")], { encoding: "utf8" });
    return { status: run.status, output: run.stdout + run.stderr };
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}

test("a release whose section has entries is ready", () => {
  expect(runGate("* something fixed\n")).toMatchObject({ status: 0 });
});

test("a release heading with no entry under it is not", () => {
  const { status, output } = runGate("");
  expect(output).toContain("no entry under it");
  expect(status).toBe(1);
});
