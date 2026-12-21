import { readFileSync } from "node:fs";
import { load } from "js-yaml";
import { expect } from "@playwright/test";

// Keep the user stories in plugin/evals. Add only the data and interaction
// contract needed for repeatable browser checks across different solutions.
const text = (page, value) => page.getByText(value, { exact: true });
const button = (page, name) => page.getByRole("button", { name });
const dialog = page => page.locator(".sapMDialog:visible");
const toast = page => page.locator(".sapMMessageToast:visible").last();
const field = (page, id) => page.locator(`[id$="--${id}-inner"]`);

export const cases = {
  "hello-app": {
    contract: "Use a sap.m.Input with local ID name.",
    async check(page) {
      for (const name of ["Ada", "Sam Lee"]) {
        await field(page, "name").fill(name);
        await button(page, "Send").click();
        await expect(toast(page)).toHaveText("Hello " + name);
      }
    },
  },
  "form-save": {
    contract: "Use sap.m.Input with local ID name, CheckBox, DatePicker with ID birthday and Select. Use an error message box with a Close or OK button.",
    async check(page) {
      await page.getByRole("checkbox").click();
      await expect(page.getByRole("checkbox")).toBeChecked();
      await expect(field(page, "birthday")).toBeVisible();
      await page.locator(".sapMSlt").click();
      for (const country of ["Germany", "France", "Italy"]) {
        await expect(page.getByRole("option", { name: country })).toBeVisible();
      }
      await page.getByRole("option", { name: "Italy" }).click();
      await button(page, "Save").click();
      await expect(page.getByRole("alertdialog")).toBeVisible();
      await button(dialog(page), /^(OK|Close)$/i).click();
      await field(page, "name").fill("Ada");
      await button(page, "Save").click();
      await expect(toast(page)).toHaveText("Saved");
    },
  },
  "table-search": {
    contract: "Use sap.m.Table and sap.m.SearchField. The six product names are Pen, Pencil, Book, Paper, Ink and Ruler.",
    async check(page) {
      const rows = page.locator("tbody .sapMListTblRow:visible");
      await expect(rows).toHaveCount(6);
      for (const product of ["Pen", "Pencil", "Book", "Paper", "Ink", "Ruler"]) {
        await expect(text(page, product)).toBeVisible();
      }
      const search = page.locator(".sapMSF input");
      for (const [query, count] of [["Pen", 2], ["Book", 1], ["", 6]]) {
        await search.fill(query);
        await search.press("Enter");
        await expect(rows).toHaveCount(count);
        if (query) await expect(rows).toHaveText(Array(count).fill(new RegExp(query)));
      }
    },
  },
  "delete-confirm": {
    contract: "Start with exactly three tasks named Read, Write and Review in that order. Use Yes and No buttons.",
    async check(page) {
      const remove = button(page, "Delete");
      await expect(remove).toHaveCount(3);
      for (const choice of ["No", "Yes"]) {
        await remove.nth(1).click();
        await expect(dialog(page)).toContainText("Really delete this task?");
        await button(dialog(page), new RegExp("^" + choice + "$", "i")).click();
        await expect(dialog(page)).toHaveCount(0);
        await expect(remove).toHaveCount(choice === "No" ? 3 : 2);
        await expect(text(page, "Write")).toHaveCount(choice === "No" ? 1 : 0);
      }
      for (const task of ["Read", "Review"]) await expect(text(page, task)).toBeVisible();
    },
  },
  "row-popup": {
    contract: "Make each name clickable. Use Ada, Berlin, ada@example.org, 12345 and Ben, Paris, ben@example.org, 67890. Display details as text.",
    async check(page) {
      for (const row of [["Ben", "Paris", "ben@example.org", "67890"], ["Ada", "Berlin", "ada@example.org", "12345"]]) {
        await text(page, row[0]).click();
        for (const value of row) await expect(dialog(page)).toContainText(value);
        await button(dialog(page), "Close").click();
        await expect(dialog(page)).toHaveCount(0);
      }
    },
  },
  "two-apps": {
    contract: "Make the city names Berlin, Paris and Rome clickable. Display the selected city as text in the detail view.",
    async check(page) {
      for (const city of ["Paris", "Rome"]) {
        const [response] = await Promise.all([
          page.waitForResponse(r => r.request().method() === "POST"),
          text(page, city).click(),
        ]);
        expect((await response.json()).S_FRONT.APP.toLowerCase()).toBe("zcl_eval_nav_detail");
        await expect(button(page, "Back")).toBeVisible();
        await expect(text(page, city)).toBeVisible();
        await button(page, "Back").click();
        await expect(text(page, "Berlin")).toBeVisible();
      }
    },
  },
  "value-help": {
    contract: "Use sap.m.Input with ID airport and showValueHelp. In the dialog use clickable airport codes BER, CDG, LHR, FCO and MAD as separate texts with a name beside each.",
    async check(page) {
      for (const code of ["CDG", "MAD"]) {
        await page.locator('[id$="--airport"] .sapMInputBaseIcon').click();
        for (const item of ["BER", "CDG", "LHR", "FCO", "MAD"]) {
          await expect(text(dialog(page), item)).toBeVisible();
        }
        await text(dialog(page), code).click();
        await expect(dialog(page)).toHaveCount(0);
        await expect(field(page, "airport")).toHaveValue(code);
      }
    },
  },
};

export function tasks() {
  return Object.entries(cases).map(([id, { contract }]) => {
    const file = new URL(`../../plugin/evals/${id}/case.yaml`, import.meta.url);
    const prompt = load(readFileSync(file, "utf8")).execution.prompt.trim();
    const classes = Array.from(prompt.matchAll(/`(zcl_\w+)`/gi), m => m[1].toLowerCase());
    return { id, classes, prompt: prompt + "\nUse a sap.m.Page. Put each class in src/<lowercase class name>.clas.abap. " + contract };
  });
}
