// Independent prompts, outside the historical 16-task denominator.
import { expect } from "@playwright/test";

const button = (page, name) => page.getByRole("button", { name }).filter({ hasText: new RegExp("^" + name + "$") });
const text = (page, label) => page.getByText(label, { exact: true });
export const extension = {
  "stock-limit": {
    classes: ["zcl_trial_reserve"],
    prompt: "Build zcl_trial_reserve using sap.m.Page. Show Text 'Free 9'. Reserve subtracts the positive integer in sap.m.Input amount. Reject zero or insufficient stock with a toast 'Rejected' and leave the count unchanged. Release restores all 9. Use buttons Reserve and Release.",
    async check(page) {
      await expect(text(page, "Free 9")).toBeVisible();
      for (const [amount, left, rejected] of [[4, 5], [6, 5, true], [5, 0], [0, 0, true]]) {
        await page.locator('[id$="--amount-inner"]').fill(String(amount));
        await button(page, "Reserve").click();
        if (rejected) {
          const toast = page.locator(".sapMMessageToast:visible");
          await expect(toast).toHaveText("Rejected");
          await expect(toast).toHaveCount(0, { timeout: 8000 });
        }
        await expect(text(page, "Free " + left)).toBeVisible();
      }
      await button(page, "Release").click();
      await expect(text(page, "Free 9")).toBeVisible();
    },
  },
  "ticket-cycle": {
    classes: ["zcl_trial_desk"],
    prompt: "Build zcl_trial_desk with sap.m.Page and sap.m.Table. Two rows A7 and B8 initially show Open. Each has a Toggle button switching just that row between Open and Done. Above the table show a Text 'Pending 2' counting open rows and update it after each toggle.",
    async check(page) {
      const rows = page.locator("tbody .sapMListTblRow:visible");
      await expect(rows).toHaveCount(2);
      await expect(text(page, "Pending 2")).toBeVisible();
      await expect(rows).toHaveText([/A7.*Open/, /B8.*Open/]);
      for (const [i, pending, first, second] of [[1, 1, "Open", "Done"], [0, 0, "Done", "Done"], [1, 1, "Done", "Open"]]) {
        await button(rows.nth(i), "Toggle").click();
        await expect(text(page, "Pending " + pending)).toBeVisible();
        await expect(text(rows.first(), first)).toBeVisible();
        await expect(text(rows.last(), second)).toBeVisible();
      }
    },
  },
};
export const extensionTasks = () => Object.entries(extension).map(([id, { classes, prompt }]) =>
  ({ id, classes, prompt: prompt + " Put each class in src/<lowercase class name>.clas.abap." }));
