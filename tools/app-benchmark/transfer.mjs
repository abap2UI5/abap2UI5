// Additional business flows. Only the prompt and filenames reach an adapter.
// Keep these cases out of the starter library and its context selection data.
import { expect } from "@playwright/test";

const text = (page, value) => page.getByText(value, { exact: true });
const press = (where, name) => where.getByRole("button", { name }).click();
const input = (page, name) => page.locator(`[id$="--${name}-inner"]`);
const rows = page => page.locator("tbody .sapMListTblRow:visible");
const toast = page => page.locator(".sapMMessageToast:visible").last();
const popup = page => page.locator(".sapMDialog:visible");

export const transfer = {
  "order-total": {
    classes: ["zcl_trial_order"],
    prompt: "Order summary. Show two editable sap.m.Input quantities with local IDs pens and pads, initially 2 and 3. Pens cost 4 each and pads 5. Calculate recomputes a visible Text 'Total 23' (initially displayed) from both quantities. Use integers.",
    async check(page) {
      await expect(text(page, "Total 23")).toBeVisible();
      for (const [pens, pads, total] of [[3, 2, 22], [0, 7, 35]]) {
        await input(page, "pens").fill(String(pens));
        await input(page, "pads").fill(String(pads));
        await press(page, "Calculate");
        await expect(text(page, "Total " + total)).toBeVisible();
      }
    },
  },
  "customer-validation": {
    classes: ["zcl_trial_customer"],
    prompt: "Customer form with sap.m.Input IDs customer and email and Save. Reject blank names and addresses without @ with an error message box containing 'Check customer' and a Close button. Otherwise toast 'Saved <name>'. Keep both values after errors.",
    async check(page) {
      await input(page, "email").fill("kim@example.org");
      for (const [name, email] of [["", "kim@example.org"], ["Kim", "invalid"]]) {
        await input(page, "customer").fill(name);
        await input(page, "email").fill(email);
        await press(page, "Save");
        await expect(popup(page)).toContainText("Check customer");
        await press(popup(page), "Close");
        await expect(input(page, "customer")).toHaveValue(name);
        await expect(input(page, "email")).toHaveValue(email);
      }
      await input(page, "email").fill("kim@example.org");
      await press(page, "Save");
      await expect(toast(page)).toHaveText("Saved Kim");
    },
  },
  "pick-orders": {
    classes: ["zcl_trial_pick"],
    prompt: "sap.m.Table showing names Bolt, Bag, Box, Clip in that order. Each row has a CheckBox bound to its own selected flag. Filter by substring using a SearchField on Enter. Sort button orders visible names ascending. Pick toasts the checked names joined by a comma in visible order, without spaces. Empty filter restores all rows.",
    async check(page) {
      const list = rows(page);
      await expect(list).toHaveCount(4);
      const search = page.locator(".sapMSF input");
      await search.fill("B");
      await search.press("Enter");
      await expect(list).toHaveCount(3);
      await press(page, "Sort");
      await expect(list).toHaveText([/Bag/, /Bolt/, /Box/]);
      for (const index of [2, 0]) await list.nth(index).getByRole("checkbox").click();
      await press(page, "Pick");
      await expect(toast(page)).toHaveText("Bag,Box");
      await search.fill("");
      await search.press("Enter");
      await expect(list).toHaveCount(4);
    },
  },
  "nested-return": {
    classes: ["zcl_trial_home", "zcl_trial_detail", "zcl_trial_note"],
    prompt: "Three distinct apps in the listed order. Home has sap.m.Input ID reference and an Open button. Details displays the entered reference as Text and buttons Note and Back. Note opens the third app showing the same reference as Text, with Back to Details. Back on Details returns to Home with the original input preserved.",
    async check(page) {
      await input(page, "reference").fill("Q-42");
      for (const [label, target] of [["Open", "detail"], ["Note", "note"], ["Back", "detail"], ["Back", "home"]]) {
        const [response] = await Promise.all([page.waitForResponse(r => r.request().method() === "POST"), press(page, label)]);
        expect((await response.json()).S_FRONT.APP.toLowerCase()).toBe("zcl_trial_" + target);
        if (target !== "home") await expect(text(page, "Q-42")).toBeVisible();
      }
      await expect(input(page, "reference")).toHaveValue("Q-42");
    },
  },
  "undo-change": {
    classes: ["zcl_trial_labels"],
    prompt: "Editable sap.m.Table. Show two rows labelled Red and Blue. Each has Edit and Delete. Use a single sap.m.Input ID product outside the table for changes. Edit loads a name. Cancel discards input, Save commits. Add appends the input as a new row. Delete asks Yes/No, deletes only the selected row on Yes. Undo restores that row in its prior position.",
    async check(page) {
      const list = rows(page);
      await expect(list).toHaveText([/Red/, /Blue/]);
      await press(list.last(), "Edit");
      await expect(input(page, "product")).toHaveValue("Blue");
      await input(page, "product").fill("Green");
      await press(page, "Cancel");
      await expect(input(page, "product")).toHaveValue("");
      await expect(list.last()).toContainText("Blue");
      await press(list.last(), "Edit");
      await expect(input(page, "product")).toHaveValue("Blue");
      await input(page, "product").fill("Green");
      await press(page, "Save");
      await expect(list.last()).toContainText("Green");
      await input(page, "product").fill("White");
      await press(page, "Add");
      await expect(list).toHaveCount(3);
      await press(list.nth(1), "Delete");
      await press(popup(page), "Yes");
      await expect(list).toHaveText([/Red/, /White/]);
      await press(page, "Undo");
      await expect(list).toHaveText([/Red/, /Green/, /White/]);
    },
  },
  "migrate-counter": {
    classes: ["zcl_trial_counter"],
    prompt: `Migrate this legacy counter to the current builder and API. Keep Increment and Reset and a visible Text showing just the count, initially 8. No obsolete methods.
CLASS zcl_trial_counter DEFINITION PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA counter TYPE i VALUE 8.
ENDCLASS.
CLASS zcl_trial_counter IMPLEMENTATION.
  METHOD z2ui5_if_app~main.
    CASE client->get( )-event.
      WHEN 'INC'. counter = counter + 1.
      WHEN 'RESET'. counter = 0.
    ENDCASE.
    DATA(view) = z2ui5_cl_xml_view=>factory( )->page( title = 'Counter' ).
    view->text( client->_bind_edit( counter ) ).
    view->button( text = 'Increment' press = client->_event( 'INC' ) ).
    view->button( text = 'Reset' press = client->_event( 'RESET' ) ).
    client->view_display( view->stringify( ) ).
    client->view_model_update( ).
  ENDMETHOD.
ENDCLASS.`,
    async check(page) {
      await expect(text(page, "8")).toBeVisible();
      for (const [label, value] of [["Increment", "9"], ["Reset", "0"], ["Increment", "1"]]) {
        await press(page, label);
        await expect(text(page, value)).toBeVisible();
      }
    },
  },
};

export function transferTasks() {
  return Object.entries(transfer).map(([id, { classes, prompt }]) => ({
    id, classes, prompt: "Build runnable abap2UI5 classes " + classes.join(", ") +
      " in src/<lowercase class name>.clas.abap. Use sap.m.Page. " + prompt,
  }));
}
