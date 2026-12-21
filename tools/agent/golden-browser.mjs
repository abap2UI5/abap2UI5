import assert from "node:assert/strict";
import fs from "node:fs";
import { fileURLToPath } from "node:url";
import { expect } from "@playwright/test";
import { exercise, launch, withBuild } from "../app-benchmark/grade.mjs";
import { golden, snapshots } from "./golden.mjs";

const button = (where, name) => where.getByRole("button", { name });
const text = (where, value) => where.getByText(value, { exact: true });
const field = (page, id) => page.locator(`[id$="--${id}-inner"]`);
const toast = page => page.locator(".sapMMessageToast:visible").last();

async function interact(page, id) {
  const rows = page.locator("tbody .sapMListTblRow:visible");
  const popup = page.locator(".sapMDialog:visible");
  const search = page.locator(".sapMSF input");
  const edit = field(page, "product");
  switch (id) {
    case "hello-world":
      await field(page, "name").fill("Kim");
      await button(page, "Send").click();
      return expect(toast(page)).toHaveText("Hello Kim");
    case "form-validation":
      await button(page, "Save").click();
      await expect(popup).toContainText("Enter a name");
      await button(popup, "Close").click();
      await field(page, "name").fill("Jo");
      await page.getByRole("checkbox").click();
      await page.locator(".sapMSlt").click();
      await page.getByRole("option", { name: "Italy" }).click();
      await button(page, "Save").click();
      return expect(toast(page)).toHaveText("Saved");
    case "wizard":
      await field(page, "name").fill("Jo");
      await button(page, "Next").click();
      await expect(text(page, "Jo")).toBeVisible();
      await button(page, "Previous").click();
      return expect(field(page, "name")).toHaveValue("Jo");
    case "dashboard":
      await expect(text(page, "12")).toBeVisible();
      await button(page, "New order").click();
      return expect(text(page, "13")).toBeVisible();
    case "file-upload":
      await page.locator('input[type="file"]').setInputFiles({ name: "test.txt", mimeType: "text/plain", buffer: Buffer.from("abc") });
      return expect(toast(page)).toHaveText("File received");
    case "value-help":
      await page.locator('[id$="--city"] .sapMInputBaseIcon').click();
      await button(popup, "Rome").click();
      await expect(popup).toHaveCount(0);
      return expect(field(page, "city")).toHaveValue("Rome");
    case "navigation":
      await edit.fill("Folder");
      await button(page, "Open").click();
      await expect(text(page, "Folder")).toBeVisible();
      await button(page, "Back").click();
      return expect(edit).toHaveValue("Folder");
  }

  await expect(rows).toHaveCount(3);
  if (["master-detail", "table-search", "product-list"].includes(id)) {
    await search.fill("Pen");
    await search.press("Enter");
    await expect(rows).toHaveCount(2);
    if (id === "master-detail") {
      await button(rows.nth(1), "Open").click();
      await expect(text(page, "Pencil")).toBeVisible();
      await button(page, "Back").click();
      await expect(search).toHaveValue("Pen");
      return expect(rows).toHaveCount(2);
    }
    if (id === "table-search") {
      await search.fill("");
      await search.press("Enter");
      return expect(rows).toHaveCount(3);
    }
  }
  if (id === "popup-details" || id === "product-list") {
    await button(rows.last(), "Details").click();
    await expect(popup).toContainText("Pencil");
    await button(popup, "Close").click();
    await expect(popup).toHaveCount(0);
    if (id === "popup-details") return;
  } else {
    await button(rows.nth(1), "Edit").click();
    await expect(edit).toHaveValue("Pen");
    await edit.fill("Marker");
    await button(page, "Save").click();
    await expect(rows.nth(1)).toContainText("Marker");
    if (id === "table-edit") return;
    assert.equal(id, "table-crud");
    await edit.fill("Paper");
    await button(page, "Add").click();
    await expect(rows).toHaveCount(4);
  }
  const count = await rows.count();
  for (const answer of ["No", "Yes"]) {
    await button(rows.last(), "Delete").click();
    await button(popup, answer).click();
    await expect(popup).toHaveCount(0);
    await expect(rows).toHaveCount(answer === "No" ? count : count - 1);
  }
  await expect(rows.first()).toContainText(id === "table-crud" ? "11" : "22");
}

snapshots();
const files = golden.flatMap(({ dir }) => fs.readdirSync(dir).map(file => fileURLToPath(new URL(file, dir))));
const report = await withBuild(files, async output => {
  const browser = await launch();
  try {
    for (const { id, name } of golden) {
      const result = {};
      await exercise(browser, { classes: [name] }, output, result, page => interact(page, id));
      console.log(id, result.passed ? "PASS" : result.reason);
      if (!result.passed) process.exitCode = 1;
    }
  } finally {
    await browser.close();
  }
});
assert.ok(report.compiled, report.reason);
assert.equal(report.lint.files, files.length);
assert.deepEqual(report.lint.findings, []);
