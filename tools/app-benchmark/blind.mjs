// Blind-50 v1. Only blindTasks() is part of the adapter payload.
// Keep the probes here, outside feature packs and model context.
import { expect } from "@playwright/test";

const text = (scope, value) => scope.getByText(value, { exact: true });
const button = (scope, name) => scope.getByRole("button", { name, exact: true });
const field = (page, id) => page.locator('[id$="--' + id + '-inner"]');
const dialog = page => page.locator(".sapMDialog:visible");
const rows = page => page.locator("tbody .sapMListTblRow:visible");
const search = page => page.locator(".sapMSF input");
const shown = value => page => expect(text(page, value).first()).toBeVisible();
const press = name => page => button(page, name).click();
const fill = (id, value) => page => field(page, id).fill(String(value));
const retained = (id, value) => page => expect(field(page, id)).toHaveValue(String(value));
const toast = value => page => expect(page.locator(".sapMMessageToast:visible").last()).toHaveText(value);
const select = value => async page => {
  await page.locator(".sapMSlt").click();
  await page.getByRole("option", { name: value, exact: true }).click();
  await expect(page.locator(".sapMSlt")).toContainText(value);
};
const invalid = (name, message) => async page => {
  await press(name)(page);
  await expect(dialog(page)).toContainText(message);
  await button(dialog(page), "Close").click();
  await expect(dialog(page)).toHaveCount(0);
};
const lookup = (id, ...pairs) => async page => {
  for (const [code, label] of pairs) {
    await page.locator('[id$="--' + id + '"] .sapMInputBaseIcon').click();
    await expect(text(dialog(page), label)).toBeVisible();
    await text(dialog(page), code).click();
    await expect(dialog(page)).toHaveCount(0);
    await retained(id, code)(page);
  }
};
const route = (id, value, ...labels) => async page => {
  await fill(id, value)(page);
  for (const label of labels) {
    await press(label)(page);
    await expect(button(page, label)).toHaveCount(0);
    await shown(value)(page);
    await expect(button(page, "Back")).toBeVisible();
  }
  // The same probe may grade several submissions in one process.
  for (const label of labels.toReversed()) {
    await press("Back")(page);
    await expect(button(page, label)).toBeVisible();
  }
  await retained(id, value)(page);
};
const calculate = (action, initial, ...trials) => async page => {
  await shown(initial)(page);
  for (const [values, expected] of trials) {
    for (const [id, value] of Object.entries(values)) await fill(id, value)(page);
    await press(action)(page);
    await shown(expected)(page);
  }
};

export const blind = {};
function add(id, features, prompt, steps, count = 1) {
  if (Object.hasOwn(blind, id)) throw new Error("Duplicate blind case " + id);
  const base = "zcl_b50_" + id.replaceAll("-", "_");
  const classes = Array.from({ length: count }, (_, i) => i ? base + "_" + (i + 1) : base);
  blind[id] = { features, classes, prompt, async check(page) {
    for (const step of steps) await step(page);
  } };
}

export function blindTasks() {
  return Object.entries(blind).map(([id, { prompt, classes }]) => ({
    id, classes: [...classes],
    prompt: "Build " + classes.join(", ") + " in src/<lowercase class name>.clas.abap. Use sap.m.Page. " + prompt,
  }));
}

// Intake and validation
add("dock-pass", "form", "Gate pass. Inputs truck and bay are both mandatory. Issue shows error dialog Missing entry with Close if either is blank. Keep both inputs. Success toast: <truck> at <bay>.", [
  fill("truck", "HX-8"), invalid("Issue", "Missing entry"), retained("truck", "HX-8"),
  fill("truck", ""), fill("bay", "R4"), invalid("Issue", "Missing entry"), retained("bay", "R4"),
  fill("truck", "QQ7"), press("Issue"), toast("QQ7 at R4"),
]);
add("press-badge", "form", "Press accreditation. Input reporter, dropdown desk (Photo, Radio, Print). Print badge toasts the selected desk, colon and space, then reporter. Require reporter or show dialog Who? with Close. Preserve the desk.", [
  select("Radio"), invalid("Print badge", "Who?"), page => expect(page.locator(".sapMSlt")).toContainText("Radio"),
  fill("reporter", "Inez"), press("Print badge"), toast("Radio: Inez"),
]);
add("lab-alert", "form", "Result notification. Input inbox must contain @. Optional input sample. Notify shows error dialog Check inbox with Close on failure. Otherwise toast Sent to <inbox>, even without sample.", [
  fill("inbox", "no-domain"), invalid("Notify", "Check inbox"), fill("inbox", "a@b.io"), press("Notify"), toast("Sent to a@b.io"),
]);
add("parcel-slip", "form", "Parcel label. Inputs street, town and zip. Button Label toasts <zip> <town> / <street>. Keep the inputs so a second label can reuse the address.", [
  fill("street", "Oak 6"), fill("town", "Bonn"), fill("zip", "01234"), press("Label"), toast("01234 Bonn / Oak 6"),
  retained("street", "Oak 6"), fill("town", "Linz"), press("Label"), toast("01234 Linz / Oak 6"),
]);
add("room-request", "form", "Room request. Input host, DatePicker day, checkbox projector. Request requires host and day, otherwise dialog Incomplete with Close. On success toast Booked for <host>. Retain the checked projector on errors.", [
  page => checkbox(page).click(), fill("host", "Tariq"), invalid("Request", "Incomplete"),
  page => expect(checkbox(page)).toBeChecked(),
  page => page.locator('[id$="--day"] .sapMInputBaseIcon').click(),
  page => page.locator(".sapUiCalItem:visible:not(.sapUiCalItemOtherMonth):not([aria-disabled='true'])").first().click(),
  press("Request"), toast("Booked for Tariq"),
]);
add("return-label", "form", "Returns. Input order, dropdown cause (Damage, Size, Delay), checkbox sealed. Authorize toasts R-<order>-<cause>. Allow changing the reason without resetting order.", [
  fill("order", "482"), select("Delay"), press("Authorize"), toast("R-482-Delay"),
  select("Size"), retained("order", "482"), press("Authorize"), toast("R-482-Size"),
  page => expect(checkbox(page)).toBeVisible(),
]);

// Value help, overwrite and multi-screen return paths
add("cost-centre", "value-help", "Input centre with value help. Show 0010 Logistics, 0030 Research, 0040 Sales. Selecting a code closes the dialog and replaces the previous entry, keeping leading zeros.", [
  fill("centre", "old"), lookup("centre", ["0030", "Research"], ["0010", "Logistics"], ["0040", "Sales"]),
]);
add("specimen", "value-help", "Input vial. Offer specimen codes in a value-help dialog: P1 Plasma, S2 Serum, P3 Plasma. Duplicate labels must not confuse selection. Return just the chosen code.", [
  lookup("vial", ["S2", "Serum"]), async page => {
    await page.locator('[id$="--vial"] .sapMInputBaseIcon').click();
    await expect(text(dialog(page), "Plasma")).toHaveCount(2);
    await text(dialog(page), "P3").click();
    await retained("vial", "P3")(page);
  },
]);
add("fare-zone", "value-help", "Transit zone field zone. Value help lists A Central, A1 Inner ring, A10 Outer ring, B Rural. Choosing a code returns exactly that code, not a prefix match.", [
  lookup("zone", ["A10", "Outer ring"], ["A", "Central"], ["A1", "Inner ring"], ["B", "Rural"]),
]);
add("proof-copy", "table,navigation", "Print proof in two apps. Enter input headline then Proof opens app two with the exact headline. Back retains it. Allow revision and reopening.", [
  route("headline", "North & West", "Proof"), route("headline", "Edition 2", "Proof"),
], 2);
add("service-chain", "table,navigation", "Four separate apps. Input asset then Diagnose, Quote, Dispatch in that order. Display the asset on each later page and let Back unwind one level at a time without losing the input.", [
  route("asset", "P-0007", "Diagnose", "Quote", "Dispatch"),
], 4);
add("loan-file", "table,navigation", "Three app loan review. Input file, then Credit check, then Sign off. Both later apps display file. Back retraces the path. Switching files on the first screen must update both later screens.", [
  route("file", "Case 22", "Credit check", "Sign off"), route("file", "Case 35", "Credit check", "Sign off"),
], 3);

// Integer arithmetic with independent expected outputs
add("recycling", "hello", "Bottle returns. Editable inputs glass=2, cans=4, crates=1 worth 8, 25 and 150 cents each. Initially show Cents 266. Refund recalculates.", [
  calculate("Refund", "Cents 266", [{ glass: 0, cans: 2, crates: 3 }, "Cents 500"], [{ glass: 5, cans: 0, crates: 0 }, "Cents 40"]),
]);
add("net-shift", "hello", "Time sheet. Inputs hours=7, extra=20 and pauses=30. Net displays Minutes 410 initially. Recalculate hours times 60 plus extra minus pauses with Net.", [
  calculate("Net", "Minutes 410", [{ hours: 2, extra: 15, pauses: 35 }, "Minutes 100"], [{ hours: 1, extra: 0, pauses: 60 }, "Minutes 0"]),
]);
add("tile-area", "hello", "Tile coverage. Inputs large=1 and small=4 cover 900 and 225 square cm per tile. Cover updates the initial display Area 1800.", [
  calculate("Cover", "Area 1800", [{ large: 2, small: 1 }, "Area 2025"], [{ large: 0, small: 8 }, "Area 1800"]),
]);
add("jury-score", "hello", "Jury score. Inputs gold, silver, bronze, penalty start at zero. Score weights them by 5, 3, 1, minus 2. Show Points 0 before scoring. Allow negative totals.", [
  calculate("Score", "Points 0", [{ gold: 3, silver: 2, bronze: 4, penalty: 1 }, "Points 23"], [{ gold: 0, silver: 0, bronze: 0, penalty: 2 }, "Points -4"]),
]);
add("archive-size", "hello", "Editable storage estimate. Inputs gib=1, mib=0. One GiB equals 1024 MiB. Display MiB 1024. Convert updates the estimate without discarding either input.", [
  calculate("Convert", "MiB 1024", [{ gib: 0, mib: 33 }, "MiB 33"], [{ gib: 12, mib: 9 }, "MiB 12297"]), retained("gib", 12), retained("mib", 9),
]);
add("cash-drawer", "hello", "Count till. Editable inputs twenties=2, fives=3, ones=4 and float=50. Show Takings 9 initially. Reconcile subtracts the float from the denominations total.", [
  calculate("Reconcile", "Takings 9", [{ twenties: 5, fives: 1, ones: 0, float: 20 }, "Takings 85"], [{ float: 105 }, "Takings 0"]),
]);

// Limits, repeated events and reset semantics
add("catering", "hello", "Meals 45 initially. Serve consumes the positive integer in input portions. Reject excess with toast Shortage. Restock restores 45. Allow consuming the last portion.", [
  shown("Meals 45"), fill("portions", 29), press("Serve"), shown("Meals 16"), fill("portions", 17), press("Serve"),
  toast("Shortage"), shown("Meals 16"), fill("portions", 16), press("Serve"), shown("Meals 0"), press("Restock"), shown("Meals 45"),
]);
add("print-credit", "hello", "Print allowance. Pages 100 at start. Print deducts input pages. Non-digits, zero and overdrafts toast Invalid pages without charging. Renew resets the allowance.", [
  shown("Pages 100"), fill("pages", "2x"), press("Print"), toast("Invalid pages"), shown("Pages 100"),
  fill("pages", 40), press("Print"), shown("Pages 60"), fill("pages", 25), press("Print"), shown("Pages 35"), press("Renew"), shown("Pages 100"),
]);
add("pool-lanes", "hello", "Lanes 6. Assign subtracts a positive lane count from input lanes. Toast Full on zero or too many, retaining the balance. Reopen restores the six lanes.", [
  shown("Lanes 6"), fill("lanes", 0), press("Assign"), toast("Full"), fill("lanes", 6), press("Assign"),
  shown("Lanes 0"), fill("lanes", 1), press("Assign"), toast("Full"), shown("Lanes 0"), press("Reopen"), shown("Lanes 6"),
]);
add("odometer", "hello", "Mechanical odometer. Start at Miles 998. Each Mile adds one, including crossing 1000. New trip sets zero, not the original reading.", [
  shown("Miles 998"), press("Mile"), shown("Miles 999"), press("Mile"), shown("Miles 1000"), press("New trip"), shown("Miles 0"), press("Mile"), shown("Miles 1"),
]);
add("frost-watch", "hello", "Thaw monitor. Display Celsius -2 initially. Warm adds one degree. Calibrate always sets zero. Preserve the prefix for all readings.", [
  shown("Celsius -2"), press("Warm"), shown("Celsius -1"), press("Warm"), shown("Celsius 0"), press("Warm"), shown("Celsius 1"), press("Calibrate"), shown("Celsius 0"),
]);

// Table checks use visible business values, not generated control IDs or row keys.
const at = (page, index) => rows(page).nth(index);
const list = (...values) => async page => {
  await expect(rows(page)).toHaveCount(values.length);
  for (const [i, value] of values.entries()) await expect(text(at(page, i), value)).toBeVisible();
};
const filter = value => async page => {
  await search(page).fill(value);
  await search(page).press("Enter");
};
// UI5 includes column headers in row button accessible names.
const action = (index, label) => page => at(page, index).getByRole("button", { name: label })
  .filter({ hasText: new RegExp("^" + label + "$") }).click();
// UI5 also renders a native input inside its accessible checkbox wrapper.
const checkbox = scope => scope.locator('[role="checkbox"]:visible');
const mark = index => page => checkbox(at(page, index)).click();
const marked = (index, checked) => page => expect(checkbox(at(page, index))).toBeChecked({ checked });
const cell = (index, value) => page => expect(text(at(page, index), value)).toBeVisible();
const open = (index, label) => page => text(at(page, index), label).click();
const popup = (...values) => async page => {
  for (const v of values) await expect(text(dialog(page), v).first()).toBeVisible();
  await button(dialog(page), "Close").click();
  await expect(dialog(page)).toHaveCount(0);
};
const remove = (index, question, choice = "Yes") => async page => {
  await action(index, "Delete")(page);
  await expect(dialog(page)).toContainText(question);
  await button(dialog(page), choice).click();
  await expect(dialog(page)).toHaveCount(0);
};
const quantity = (index, value) => page => at(page, index).locator("input:visible").fill(String(value));
const amount = (index, value) => page => expect(at(page, index).locator("input:visible")).toHaveValue(String(value));
const detail = (...values) => async page => {
  await expect(rows(page)).toHaveCount(0);
  for (const v of values) await shown(v)(page);
  await press("Back")(page);
  await expect(rows(page).first()).toBeVisible();
};

// Every catalog starts in the specified order. Column choices are deliberately varied.
function table(id, features, prompt, ...steps) {
  add(id, features, "Use a sap.m.Table. Start in the given order, one cell per value. " + prompt, steps);
}
table("flight-board", "table-search", "Flight, destination: Oslo Paris, K7 Oslo, A9 Boston. SearchField filters destination only by substring on Enter. Empty input restores all flights.",
  list("Oslo", "K7", "A9"), filter("Osl"), list("K7"), filter("zzz"),
  page => expect(rows(page).filter({ hasText: /Oslo|K7|A9/ })).toHaveCount(0), filter(""), list("Oslo", "K7", "A9"));
table("queue-rank", "table-search", "Ticket, priority: T3 Medium, T5 High, T1 Medium, T2 Low. Sort orders by priority alphabetically. Preserve insertion order on ties.",
  list("T3", "T5", "T1", "T2"), press("Sort"), list("T5", "T2", "T3", "T1"), cell(0, "High"), cell(3, "Medium"));
table("plant-index", "table-search", "Species, bed: Sage East, Rose West, Aster East, Fern West. SearchField filters bed on Enter. Sort alphabetically by species, keeping sort active across filters.",
  list("Sage", "Rose", "Aster", "Fern"), filter("East"), list("Sage", "Aster"), press("Sort"), list("Aster", "Sage"),
  filter("West"), list("Fern", "Rose"), filter(""), list("Aster", "Fern", "Rose", "Sage"));
table("alias-book", "popup-details", "Alias, department, extension: Sky Tech 43, Sky HR 56, Elm Tech 19. Hide extension in the table. Clicking an alias opens its complete record with Close.",
  list("Tech", "HR", "Tech"), page => expect(text(rows(page), "56")).toHaveCount(0),
  open(1, "Sky"), popup("Sky", "HR", "56"), open(0, "Sky"), popup("Tech", "43"));
table("cargo-trace", "popup-details", "Box, destination, consignee: C9 Lima Ana, C2 Quito Luz, C4 Lima Sol. Sort by box. Clicking the destination opens a dialog with all values and Close.",
  press("Sort"), list("C2", "C4", "C9"), open(1, "Lima"), popup("C4", "Lima", "Sol"), open(2, "Lima"), popup("C9", "Ana"));
table("water-meter", "table,search,popup", "Meter, district, serial: M1 Bay AA7, M2 Hill BB8, M3 Hill CC9. Hide serial. Filter district via SearchField on Enter. Per-row Inspect opens full data with Close. Keep the filter.",
  filter("Hill"), list("M2", "M3"), page => expect(text(rows(page), "CC9")).toHaveCount(0), action(1, "Inspect"), popup("M3", "Hill", "CC9"),
  page => expect(search(page)).toHaveValue("Hill"), list("M2", "M3"));
table("dispatch-batch", "table-search", "Code, carrier: E2 Fox, Z1 Jet, B8 Fox. Each row has a selection checkbox. Pick toasts the carriers of checked rows in table order, comma separated without spaces. Include duplicates.",
  list("E2", "Z1", "B8"), mark(2), mark(0), press("Pick"), toast("Fox,Fox"), mark(1), press("Pick"), toast("Fox,Jet,Fox"));
table("tour-party", "table-search", "Guest, group: Uma Red, Leo Blue, Tim Red. Checkbox per guest. SearchField filters group on Enter. Preserve hidden selections. Pick toasts only visible checked guest names in row order, comma joined.",
  mark(0), mark(1), filter("Red"), list("Uma", "Tim"), marked(0, true), mark(1), press("Pick"), toast("Uma,Tim"),
  filter(""), list("Uma", "Leo", "Tim"), marked(1, true), press("Pick"), toast("Uma,Leo,Tim"));
table("kit-parts", "table-search", "Part, rack: Bolt Z, Nut A, Pin M. Select parts with checkboxes. Sort by rack. Keep selection attached to parts. Pick toasts selected part names with commas and no spaces in current order.",
  mark(0), mark(1), press("Sort"), list("Nut", "Pin", "Bolt"), marked(0, true), marked(1, false), marked(2, true), press("Pick"), toast("Nut,Bolt"));
table("archive-purge", "table,delete", "File, folder: X Cold, Y Hot, Z Cold. SearchField filters folder on Enter. Row Delete asks Purge file? with Yes/No. Removing a filtered item must leave hidden files intact.",
  filter("Cold"), list("X", "Z"), remove(1, "Purge file?", "No"), list("X", "Z"), remove(1, "Purge file?"), list("X"), filter(""), list("X", "Y"));
table("seat-release", "table,delete", "Seat, owner: D7 Kai, A1 Liv, C3 Kai. Sort by seat. Delete asks Release seat? with Yes/No. Undo restores the last removed seat into sorted order.",
  press("Sort"), list("A1", "C3", "D7"), remove(1, "Release seat?"), list("A1", "D7"), press("Undo"), list("A1", "C3", "D7"), cell(1, "Kai"));
table("photo-bin", "table,delete", "Images Ivy, Lake, Moon, Pine. Delete asks Trash? with Yes/No. Only the most recent deletion can be undone. Undo twice must not resurrect the first deletion.",
  remove(1, "Trash?"), list("Ivy", "Moon", "Pine"), remove(1, "Trash?"), list("Ivy", "Pine"), press("Undo"), list("Ivy", "Moon", "Pine"),
  async page => {
    await Promise.all([page.waitForResponse(r => r.request().method() === "POST"), press("Undo")(page)]);
    await list("Ivy", "Moon", "Pine")(page);
  });
table("invite-list", "table,delete", "Guest names Mina, Ari, Wes. Each has a checkbox and Delete with Remove guest? Yes/No. Undo restores the removed guest and selection. Pick toasts selected names comma joined.",
  mark(1), remove(1, "Remove guest?"), list("Mina", "Wes"), press("Undo"), list("Mina", "Ari", "Wes"), marked(1, true), press("Pick"), toast("Ari"));
table("tag-editor", "table,crud", "Tags Audio, Audit, Text. SearchField filters tags on Enter. Row Edit loads external input tag. Save commits and reapplies the filter. Add appends. Cancel abandons edits.",
  filter("Au"), list("Audio", "Audit"), action(1, "Edit"), retained("tag", "Audit"), fill("tag", "Manual"), press("Save"),
  list("Audio"), fill("tag", "Auto"), press("Add"), list("Audio", "Auto"), filter(""), list("Audio", "Manual", "Text", "Auto"));
table("shelf-rename", "table,crud", "Shelf, branch: West L1, East L2, West L3. Rename shelf only via row Edit, external input shelf, Save and Cancel. Sort by shelf, and reorder on Save.",
  press("Sort"), list("L2", "L1", "L3"), action(2, "Edit"), retained("shelf", "West"), fill("shelf", "Annex"), press("Save"),
  list("L3", "L2", "L1"), cell(0, "Annex"), action(1, "Edit"), retained("shelf", "East"), fill("shelf", "Skip"), press("Cancel"), retained("shelf", ""), cell(1, "East"));
table("draft-steps", "table,crud", "Steps Wash, Cut. Add from external input step. Row Edit, Save and Cancel use that same field. New steps can be edited. Delete asks Drop step? with Yes/No.",
  fill("step", "Dry"), press("Add"), list("Wash", "Cut", "Dry"), action(2, "Edit"), retained("step", "Dry"), fill("step", "Pack"),
  press("Save"), list("Wash", "Cut", "Pack"), remove(0, "Drop step?"), list("Cut", "Pack"));
table("grain-weigh", "table,edit,popup", "Silo, editable kg, crop: B 10 Rye, D 20 Corn. Weigh opens current row values with Close even before Save. Save toasts Mass <sum> kg. Clear zeroes all weights.",
  list("B", "D"), amount(1, 20), quantity(1, 6), action(1, "Weigh"), popup("D", "6", "Corn"),
  press("Save"), toast("Mass 16 kg"), press("Clear"), amount(0, 0), amount(1, 0));
table("energy-log", "table-search", "Site, sector, editable units: S1 East 4, S2 West 6, S3 East 8. Filter sector with SearchField on Enter. Save toasts Grid <sum> including hidden sites. Clear includes hidden rows.",
  quantity(1, 11), filter("East"), list("S1", "S3"), quantity(0, 3), press("Save"), toast("Grid 22"),
  press("Clear"), amount(0, 0), filter(""), list("S1", "S2", "S3"), amount(1, 0), amount(2, 0));
table("flour-bins", "table,edit,popup", "Editable sacks, bin: 3 Zulu, 9 Alpha, 4 Echo. Sort by bin, carrying unsaved edits with their bin. Save toasts <sum> sacks. Clear resets quantities.",
  quantity(0, 13), press("Sort"), list("Alpha", "Echo", "Zulu"), amount(2, 13), quantity(0, 2), press("Save"), toast("19 sacks"),
  press("Clear"), amount(0, 0), amount(2, 0));
table("cart-recall", "table,delete", "Product, editable units: Pen 3, Cap 5, Pad 7. Delete asks Discard? with Yes/No. Undo restores the latest edited units. Save toasts Units: <sum>. Clear zeroes units.",
  quantity(1, 12), remove(1, "Discard?"), list("Pen", "Pad"), press("Save"), toast("Units: 10"),
  press("Undo"), list("Pen", "Cap", "Pad"), amount(1, 12), press("Save"), toast("Units: 22"));
table("bake-sheet", "table-search", "Batch, editable trays, flavor: L 4 Lime, M 4 Mint, N 2 Mint. Row checkboxes. Pick toasts checked batch IDs comma joined. Save toasts Oven <sum> for all batches regardless of selection. Clear zeroes trays.",
  quantity(0, 9), mark(1), mark(2), press("Pick"), toast("M,N"), amount(0, 9), press("Save"), toast("Oven 15"), marked(1, true));
table("tool-crate", "dashboard", "Tool, state: Drill In, Saw Out, File In. Row Lend toggles In and Out. Count all In as Ready <count>. A second click must reverse the change.",
  shown("Ready 2"), action(1, "Lend"), shown("Ready 3"), cell(1, "In"), action(1, "Lend"), shown("Ready 2"), cell(1, "Out"), cell(0, "In"));
table("light-panel", "dashboard", "State, lamp: Off North, On East, Off South. Switch toggles the chosen lamp. Show Lit <count> counting On. Sort by lamp and keep state attached.",
  shown("Lit 1"), press("Sort"), list("East", "North", "South"), action(0, "Switch"), shown("Lit 0"), cell(0, "Off"),
  action(2, "Switch"), shown("Lit 1"), cell(2, "On"));
table("ward-round", "table-search", "Bed, ward, status: 1A Oak Due, 2B Elm Due, 3C Elm Done. Row Visit toggles Due and Done. Filter ward via SearchField on Enter. Show Rounds <count> for Due across all wards.",
  shown("Rounds 2"), filter("Elm"), list("2B", "3C"), action(0, "Visit"), shown("Rounds 1"), cell(0, "Done"),
  filter(""), list("1A", "2B", "3C"), cell(0, "Due"), cell(1, "Done"));
table("audit-tray", "table,delete", "Form, state: F1 New, F2 Filed, F3 New. File toggles state. Count Filed as Filed <count>. Delete asks Erase? Yes/No. Undo restores the state and count.",
  shown("Filed 1"), action(2, "File"), shown("Filed 2"), remove(2, "Erase?"), list("F1", "F2"), shown("Filed 1"),
  press("Undo"), shown("Filed 2"), cell(2, "Filed"));
add("museum-guide", "master-detail", "Two apps. sap.m.Table of room, artwork, year: C Dawn 1912, A Dusk 1905, B Dawn 1951. Hide year. Sort by room. Click artwork to show all values separately in app two. Back keeps sorted order.", [
  press("Sort"), list("A", "B", "C"), page => expect(text(rows(page), "1951")).toHaveCount(0),
  open(1, "Dawn"), detail("B", "Dawn", "1951"), list("A", "B", "C"), open(2, "Dawn"), detail("C", "1912"),
], 2);
add("fleet-log", "master-detail", "Two apps. sap.m.Table of van, depot, editable km: V1 Port 14, V2 City 20, V3 Port 16. Filter depot via SearchField on Enter. Click van to show all current values in app two. Back preserves filter and mileage. Save toasts Fleet <sum> km including hidden vans. Clear zeroes mileage.", [
  filter("Port"), list("V1", "V3"), quantity(1, 31), open(1, "V3"), detail("V3", "Port", "31"),
  list("V1", "V3"), page => expect(search(page)).toHaveValue("Port"), amount(1, 31), press("Save"), toast("Fleet 65 km"),
], 2);
