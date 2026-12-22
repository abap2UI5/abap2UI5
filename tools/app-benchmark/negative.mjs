import { stripVTControlCharacters } from "node:util";
// Minimal counterexamples for requirements the original browser checks missed.
// Each one must render and fail specifically at the missing field.
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { grade, launch } from "./grade.mjs";
import { blindTasks } from "./blind.mjs";
import { tasks } from "./cases.mjs";

const names = ["Pen", "Pencil", "Book", "Paper", "Ink", "Ruler"];
const rows = names.map(name => '<ColumnListItem><cells><Text text="' + name + '"/></cells></ColumnListItem>');
const broken = {
  // A static initial value must not pass a stateful blind task.
  odometer: {
    body: ['<Text text="Miles 998"/><Button text="Mile"/><Button text="New trip"/>'],
    reason: /Miles 999/,
  },
  "form-save": {
    body: ['<CheckBox/><Input id="birthday"/>'],
    reason: /Expected: true[\s\S]*Received: false/,
  },
  "table-search": {
    body: ["<Table><columns><Column/></columns><items>", ...rows, "</items></Table>"],
    reason: /Writing/,
  },
  "value-help": {
    body: ['<Input id="airport" showValueHelp="true" valueHelpRequest="', "EVENT", '"/>'],
    popup: ['<core:FragmentDefinition xmlns:core="sap.ui.core" xmlns="sap.m">',
      '<Dialog><List><CustomListItem><Link text="BER"/></CustomListItem></List></Dialog></core:FragmentDefinition>'],
    reason: /Berlin Brandenburg/,
  },
};

function source(name, { body, popup }) {
  const xml = parts => parts.map(part => part === "EVENT" ? "client->_event( `OPEN` )" : "`" + part + "`").join(" &&\n      ");
  const view = ['<mvc:View xmlns:mvc="sap.ui.core.mvc" xmlns="sap.m"><Page>', ...body, "</Page></mvc:View>"];
  return `CLASS ${name} DEFINITION PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
ENDCLASS.
CLASS ${name} IMPLEMENTATION.
  METHOD z2ui5_if_app~main.
    IF client->check_on_init( ).
      client->view_display( ${xml(view)} ).
    ${popup ? "ELSEIF client->check_on_event( ).\n      client->popup_display( " + xml(popup) + " )." : ""}
    ENDIF.
  ENDMETHOD.
ENDCLASS.
`;
}

export async function checkCounterexamples(dir) {
  const browser = await launch();
  try {
    for (const task of [...tasks(), ...blindTasks()].filter(t => Object.hasOwn(broken, t.id))) {
      const fixture = broken[task.id];
      const input = path.join(dir, task.id);
      fs.mkdirSync(path.join(input, "src"), { recursive: true });
      fs.writeFileSync(path.join(input, "src", task.classes[0] + ".clas.abap"), source(task.classes[0], fixture));
      const result = await grade(browser, task, input);
      assert.equal(result.rendered, true, result.reason);
      assert.equal(result.passed, false, task.id);
      assert.match(stripVTControlCharacters(result.reason), fixture.reason);
    }
  } finally {
    await browser.close();
  }
}
