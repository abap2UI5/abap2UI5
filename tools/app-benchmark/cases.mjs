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
      const birthday = page.locator('[id$="--birthday"]');
      await expect(birthday).toBeVisible();
      expect(await birthday.evaluate(el => globalThis.sap.ui.getCore().byId(el.id).isA("sap.m.DatePicker"))).toBe(true);
      await birthday.locator(".sapMInputBaseIcon").click();
      await page.locator(".sapUiCalItem:visible:not(.sapUiCalItemOtherMonth):not([aria-disabled='true'])").first().click();
      await expect(field(page, "birthday")).not.toHaveValue("");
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
    contract: "Use sap.m.Table and sap.m.SearchField. Use these six rows in order (name, category, price) and show each value as separate text. Pen Writing 3, Pencil Writing 1, Book Reading 12, Paper Stationery 5, Ink Writing 7, Ruler Measuring 2. Show prices as integers.",
    async check(page) {
      const rows = page.locator("tbody .sapMListTblRow:visible");
      await expect(rows).toHaveCount(6);
      const products = [["Pen", "Writing", "3"], ["Pencil", "Writing", "1"], ["Book", "Reading", "12"],
        ["Paper", "Stationery", "5"], ["Ink", "Writing", "7"], ["Ruler", "Measuring", "2"]];
      async function checkRows(query) {
        for (const [i, values] of products.filter(([name]) => name.includes(query)).entries()) {
          for (const value of values) await expect(text(rows.nth(i), value)).toBeVisible();
        }
      }
      await checkRows("");
      const search = page.locator(".sapMSF input");
      for (const [query, count] of [["Pen", 2], ["Book", 1], ["", 6]]) {
        await search.fill(query);
        await search.press("Enter");
        await expect(rows).toHaveCount(count);
        await checkRows(query);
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
    contract: "Use sap.m.Input with ID airport and showValueHelp. In the dialog use clickable airport codes BER, CDG, LHR, FCO and MAD as separate texts with a separate text beside each in the same sap.m.List or Table row. Use these exact names in order: Berlin Brandenburg, Paris Charles de Gaulle, London Heathrow, Rome Fiumicino, Madrid Barajas.",
    async check(page) {
      for (const code of ["CDG", "MAD"]) {
        await page.locator('[id$="--airport"] .sapMInputBaseIcon').click();
        const airports = { BER: "Berlin Brandenburg", CDG: "Paris Charles de Gaulle", LHR: "London Heathrow",
          FCO: "Rome Fiumicino", MAD: "Madrid Barajas" };
        for (const [item, name] of Object.entries(airports)) {
          const row = dialog(page).locator(".sapMLIB:visible").filter({ has: text(page, item) });
          await expect(text(row, name)).toBeVisible();
        }
        await text(dialog(page), code).click();
        await expect(dialog(page)).toHaveCount(0);
        await expect(field(page, "airport")).toHaveValue(code);
      }
    },
  },
  "duplicate-delete": {
    story: "Build `zcl_eval_queue`, a queue of requests with duplicate titles. Delete only the selected ID after confirmation.",
    contract: "Use a sap.m.List or Table. Start with A Read, B Write, C Write in order. Show ID and title as separate texts and a Delete button per row. Use Yes and No buttons.",
    async check(page) {
      const rows = page.locator(".sapMLIB:visible");
      const row = id => rows.filter({ has: text(page, id) });
      for (const [id, choice] of [["C", "No"], ["B", "Yes"]]) {
        await expect(rows).toHaveCount(3);
        for (const key of ["B", "C"]) await expect(text(row(key), "Write")).toBeVisible();
        await button(row(id), "Delete").click();
        await button(dialog(page), new RegExp("^" + choice + "$", "i")).click();
        await expect(dialog(page)).toHaveCount(0);
      }
      await expect(rows).toHaveCount(2);
      await expect(text(row("A"), "Read")).toBeVisible();
      await expect(text(row("C"), "Write")).toBeVisible();
    },
  },
  "nav-keep-state": {
    contract: "Use sap.m.SearchField filtering city names on Enter. Use Berlin and Bonn in Germany, Paris and Lyon in France, Rome and Bari in Italy. Make each city clickable and show city and country as separate texts. Match substrings.",
    async check(page) {
      const search = page.locator(".sapMSF input");
      const cities = ["Berlin", "Bonn", "Paris", "Lyon", "Rome", "Bari"];
      async function visible(query) {
        await expect(search).toHaveValue(query);
        for (const city of cities) await expect(text(page, city)).toHaveCount(city.includes(query) ? 1 : 0);
      }
      await visible("");
      await search.fill("B");
      await search.press("Enter");
      await visible("B");
      for (const [city, country] of [["Bari", "Italy"], ["Bonn", "Germany"]]) {
        const [response] = await Promise.all([page.waitForResponse(r => r.request().method() === "POST"), text(page, city).click()]);
        expect((await response.json()).S_FRONT.APP.toLowerCase()).toBe("zcl_eval_detail");
        await expect(text(page, country)).toBeVisible();
        await expect(text(page, city)).toBeVisible();
        await button(page, "Back").click();
        await visible("B");
      }
      await search.fill("");
      await search.press("Enter");
      await visible("");
    },
  },
  "migrate-old-table": {
    contract: "Use sap.m.Table with sap.m.Input quantities. Keep row order, labels and toast wording. Show name, location and quantity as text in the dialog.",
    async check(page) {
      const rows = page.locator("tbody .sapMListTblRow:visible");
      const quantities = rows.locator("input:visible");
      await expect(rows).toHaveCount(3);
      await expect(quantities).toHaveCount(3);
      for (const [i, value] of ["120", "80", "300"].entries()) await expect(quantities.nth(i)).toHaveValue(value);
      await quantities.nth(1).fill("42");
      await quantities.nth(1).press("Tab");
      for (const [i, values] of [[1, ["Nuts", "A-02", "42"]], [2, ["Washers", "B-07", "300"]]]) {
        await button(rows.nth(i), "Details").click();
        for (const value of values) await expect(dialog(page)).toContainText(value);
        await button(dialog(page), "Close").click();
        await expect(dialog(page)).toHaveCount(0);
      }
      await button(page, "Save").click();
      await expect(toast(page)).toHaveText("Saved - 462 pieces in stock");
      await button(page, "Clear").click();
      for (let i = 0; i < 3; i++) await expect(quantities.nth(i)).toHaveValue("0");
      await button(page, "Save").click();
      await expect(toast(page)).toHaveText("Saved - 0 pieces in stock");
    },
  },
};

export function tasks() {
  return Object.entries(cases).map(([id, { contract, story }]) => {
    const file = new URL(`../../plugin/evals/${id}/case.yaml`, import.meta.url);
    const prompt = story ?? load(readFileSync(file, "utf8")).execution.prompt.trim();
    const classes = Array.from(prompt.matchAll(/`(zcl_\w+)`/gi), m => m[1].toLowerCase());
    let source = "";
    if (id === "migrate-old-table") {
      // Read the fixture as data. Never execute the scaffold script.
      const scaffold = readFileSync(new URL("scaffold.sh", file), "utf8");
      const match = /<<'ABAP'\r?\n([\s\S]+?)\r?\nABAP\r?\n/.exec(scaffold);
      if (!match) throw new Error("Missing migration fixture");
      source = "\nOriginal class:\n" + match[1];
    }
    return { id, classes, prompt: prompt + "\nUse a sap.m.Page. Put each class in src/<lowercase class name>.clas.abap. " + contract + source };
  });
}
