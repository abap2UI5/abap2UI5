import fs from "node:fs";
import { expect } from "@playwright/test";

export const recipes = JSON.parse(fs.readFileSync(new URL("../../docs/agents/business-recipes.json", import.meta.url)));
const arity = {
  fill: 2, value: 2, help: 1, click: 1, link: 1, text: 1, toast: 1, dialog: 1, closed: 0,
  rowClick: 2, row: 2, count: 1, search: 1, query: 1, check: 1, checked: 1,
};
export function validate(c) {
  const valid = (v, re) => typeof v === "string" && re.test(v);
  if (c?.version !== 1 || !Array.isArray(c.classes) || !c.classes.length ||
      !c.classes.every(x => valid(x, /^[zy]\w{1,29}$/)) || new Set(c.classes).size !== c.classes.length ||
      !Array.isArray(c.steps) || !c.steps.length) throw new Error("Expected version 1, a lowercase class manifest and steps");
  for (const step of c.steps) {
    if (!Array.isArray(step) || typeof step[0] !== "string" || !Object.hasOwn(arity, step[0]) ||
        arity[step[0]] !== step.length - 1 || !step.slice(1).every((arg, i) =>
          i === 0 && ["row", "count"].includes(step[0]) ? Number.isSafeInteger(arg) && arg >= 0 : typeof arg === "string") ||
        (["fill", "value", "help"].includes(step[0]) && !valid(step[1], /^[\w-]+$/))) {
      throw new Error("Invalid contract step " + JSON.stringify(step));
    }
  }
}

export async function play(page, contract) {
  validate(contract);
  const rows = page.locator("tbody .sapMListTblRow:visible");
  const dialog = page.locator(".sapMDialog:visible");
  const search = page.locator(".sapMSF input");
  const field = id => page.locator('[id$="--' + id + '-inner"]');
  const text = label => page.getByText(label, { exact: true });
  const row = label => rows.filter({ has: text(label) });
  // Table cells include the column header in the accessible name.
  const labelled = (where, role, label) => where.getByRole(role).filter({
    hasText: new RegExp("^" + label.replace(/[.*+?^${}()|[\]\\]/g, "\\$&") + "$"),
  });
  const click = (where, label) => labelled(where, "button", label).click();
  for (const [i, [op, a, b]] of contract.steps.entries()) {
    try {
      switch (op) {
        case "fill": await field(a).fill(b); break;
        case "value": await expect(field(a)).toHaveValue(b); break;
        case "help": await page.locator('[id$="--' + a + '"] .sapMInputBaseIcon').click(); break;
        case "click": await click(page, a); break;
        case "link": await labelled(page, "link", a).click(); break;
        case "text": await expect(text(a)).toBeVisible(); break;
        case "toast": await expect(page.locator(".sapMMessageToast:visible").last()).toHaveText(a); break;
        case "dialog": await expect(dialog).toContainText(a); break;
        case "closed": await expect(dialog).toHaveCount(0); break;
        case "rowClick": await click(row(a), b); break;
        case "row": await expect(rows.nth(a).getByText(b, { exact: true })).toBeVisible(); break;
        case "count": await expect(rows).toHaveCount(a); break;
        case "search": await search.fill(a); await search.press("Enter"); break;
        case "query": await expect(search).toHaveValue(a); break;
        case "check": await row(a).getByRole("checkbox").click(); break;
        case "checked": await expect(row(a).getByRole("checkbox")).toBeChecked(); break;
      }
    } catch (e) {
      throw new Error("Step " + (i + 1) + " " + op + " " + (a ?? "") + " failed\n" + e.message, { cause: e });
    }
  }
}
