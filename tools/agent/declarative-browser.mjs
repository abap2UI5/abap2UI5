import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { expect } from "@playwright/test";
import { exercise, launch, withBuild } from "../app-benchmark/grade.mjs";
import { checkContract } from "./contract.mjs";
import { writeClasses } from "./cli.mjs";

const field = (page, id) => page.locator('[id$="--' + id + '-inner"]');
const click = (page, name) => page.getByText(name, { exact: true }).click();
const shown = (page, name) => expect(page.getByText(name, { exact: true })).toBeVisible();
const toast = page => page.locator(".sapMMessageToast:visible").last();
const tests = [
  [{ kind: "form", fields: { guest: "input", consent: "checkbox", day: "date", plan: ["Basic", "Plus"] },
    button: "Join", required: ["guest"], toast: "Welcome {guest}" }, async page => {
    await click(page, "Join");
    await click(page, "Close");
    await field(page, "guest").fill("Kim");
    await click(page, "Join");
    await expect(toast(page)).toHaveText("Welcome Kim");
  }],
  [{ kind: "sum", terms: { boxes: [3, 7], singles: [1, 1] }, prefix: "Units ", button: "Update" }, async page => {
    await shown(page, "Units 22");
    await field(page, "boxes").fill("0");
    await click(page, "Update");
    await shown(page, "Units 1");
  }],
  [{ kind: "lookup", id: "unit", options: [["KG", "Kilogram"], ["M", "Metre"]] }, async page => {
    await page.locator('[id$="--unit"] .sapMInputBaseIcon').click();
    await click(page, "KG");
    await expect(field(page, "unit")).toHaveValue("KG");
  }],
  [{ kind: "balance", id: "amount", initial: 4, prefix: "Slots ", subtract: "Book", reset: "Free", error: "Unavailable" }, async page => {
    await field(page, "amount").fill("0");
    await click(page, "Book");
    await expect(toast(page)).toHaveText("Unavailable");
    await field(page, "amount").fill("3");
    await click(page, "Book");
    await shown(page, "Slots 1");
  }],
  [{ kind: "counter", initial: 4, increment: "Up", reset: "Restart" }, async page => {
    await click(page, "Up");
    await shown(page, "5");
    await click(page, "Restart");
    await shown(page, "0");
  }],
  [{ kind: "navigate", id: "code", next: ["Inspect", "History"] }, async page => {
    await field(page, "code").fill("ABC");
    await click(page, "Inspect");
    // Both child pages show ABC and Back. Only the middle page has a History button.
    const history = page.getByRole("button", { name: "History", exact: true });
    await history.click();
    await expect(history).toBeHidden();
    await shown(page, "ABC");
    await page.getByRole("button", { name: "Back" }).click();
    await expect(history).toBeVisible();
    await page.getByRole("button", { name: "Back" }).click();
    await expect(field(page, "code")).toHaveValue("ABC");
  }],
  [{ kind: "table", columns: ["SKU", "Units"], rows: [["0010", "007"], ["0004", "3"]], quantity: 1,
    toast: "Packed {total}" }, async page => {
    await shown(page, "0010");
    await shown(page, "0004");
    const inputs = page.locator("tbody .sapMListTblRow:visible input");
    await expect(inputs.first()).toHaveValue("7");
    await inputs.last().fill("5");
    await click(page, "Save");
    await expect(toast(page)).toHaveText("Packed 12");
  }, true],
  [{ kind: "table", columns: ["Label", "Count"], rows: [["Ink", 2], ["Pad", 3]], quantity: 1,
    toast: "Units {total}", details: "Inspect" }, async page => {
    const rows = page.locator("tbody .sapMListTblRow:visible");
    await rows.last().locator("input").fill("5");
    await rows.last().getByRole("button", { name: "Inspect" }).click();
    await expect(page.locator(".sapMDialog:visible")).toContainText("5");
    await click(page, "Close");
    await click(page, "Save");
    await expect(toast(page)).toHaveText("Units 7");
  }],
  [{ kind: "table", columns: ["Label"], rows: [["Pear"], ["Plum"], ["Fig"]], search: 0,
    pick: 0, sort: 0, delete: "Remove?", undo: true }, async page => {
    const rows = page.locator("tbody .sapMListTblRow:visible");
    const search = page.locator(".sapMSF input");
    await search.fill("P");
    await search.press("Enter");
    await expect(rows).toHaveCount(2);
    await rows.last().getByRole("checkbox").click();
    await rows.last().getByRole("button", { name: "Delete" }).click();
    await click(page, "Yes");
    await expect(rows).toHaveCount(1);
    await click(page, "Undo");
    await expect(rows.last()).toContainText("Plum");
    await expect(rows.last().getByRole("checkbox")).toBeChecked();
  }],
];
const dir = fs.mkdtempSync(path.join(os.tmpdir(), "declarative-"));
try {
  const cases = tests.map(([spec, check, repair = false], i) => {
    const classes = ["zcl_draft_" + i, ...(spec.next ?? []).map((_, n) => "zcl_level_" + i + "_" + n)];
    const { files } = writeClasses(checkContract({ ...spec, classes }, { repair }).files, dir);
    return { classes, check, files: files.filter(file => file.endsWith(".abap")) };
  });
  const result = await withBuild(cases.flatMap(c => c.files), async output => {
    const browser = await launch();
    try {
      for (const c of cases) {
        const r = {};
        await exercise(browser, c, output, r, c.check);
        console.log(c.classes[0], r.passed ? "PASS" : r.reason);
        if (!r.passed) process.exitCode = 1;
      }
    } finally { await browser.close(); }
  });
  assert.ok(result.compiled, result.reason);
  assert.equal(result.lint.errors, 0, JSON.stringify(result.lint.findings));
} finally { fs.rmSync(dir, { recursive: true, force: true }); }
