const { test, expect } = require("./fixtures");

test("zcl_tst_row_actions resolves duplicate titles by ID across dialogs", async ({ page }) => {
  await page.goto("/?app_start=zcl_tst_row_actions");
  const rows = page.locator("tbody .sapMListTblRow:visible");
  const dialog = page.locator(".sapMDialog:visible");
  await expect(rows).toHaveCount(2, { timeout: 30000 });
  for (const [i, owner] of [[1, "Pat"], [0, "Kim"]]) {
    await rows.nth(i).getByText("Invoice").click();
    await expect(dialog).toContainText(owner);
    await dialog.getByRole("button", { name: "Close" }).click();
    await expect(dialog).toHaveCount(0);
  }
  for (const [i, id, answer] of [[0, "17", "No"], [1, "42", "Yes"]]) {
    await rows.nth(i).getByRole("button", { name: "Delete" }).click();
    await expect(dialog).toContainText("Delete document " + id + "?");
    await dialog.getByRole("button", { name: answer, exact: true }).click();
    await expect(dialog).toHaveCount(0);
    await expect(rows).toHaveCount(answer === "No" ? 2 : 1);
  }
  await expect(rows.first()).toContainText("17");
});
