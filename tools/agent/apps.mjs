// The same source produces the checked-in examples and named app scaffolds.
// Keep calls short and retain each parent when adding sibling controls.
const literal = text => "`" + text + "`";
const bind = field => `client->_bind( ${field} )`;
const event = name => `client->_event( ${literal(name)} )`;
const byKey = name => `client->_event( val = ${literal(name)} arg = \`\${ID}\` )`;
const builder = "z2ui5_cl_ui5_view_builder=>factory( )";
const methods = names => names.map(name => `    METHODS ${name}.`).join("\n");

function tag(parent, type, attributes) {
  const [ns, local] = type.split(":");
  const element = local ? `n = ${literal(local)} ns = ${literal(ns)}` : literal(type);
  const calls = Object.entries(attributes).map(([name, value]) => `a( n = ${literal(name)} v = ${value} )`);
  return [`${parent}->tag( ${element} ).`, ...calls.map(call => `${parent}->${call}.`)].join("\n");
}

const button = (label, action, parent = "page") => tag(parent, "Button", { text: literal(label), press: action });
const input = (field, label) => [
  tag("page", "Label", { text: literal(label), labelFor: literal(field) }),
  tag("page", "Input", { id: literal(field), value: bind(field) }),
].join("\n");
const indent = (s, n) => s.split("\n").map(line => line && " ".repeat(n) + line).join("\n");

function app(name, { title, fields, state = "", init, events = {}, body, helpers = {}, namespaces = {} }) {
  if (body.some(line => line.includes("ns = `core`"))) namespaces.core = "sap.ui.core";
  const branches = Object.entries(events).map(([key, code]) => `  WHEN ${literal(key)}.\n${indent(code, 4)}`);
  const actions = branches.length ? { on_event: `CASE client->get_event( ).\n${branches.join("\n")}\nENDCASE.` } : {};
  const view = [
    `DATA(root) = ${builder}.`,
    "DATA(view) = root->ele( n = `View` ns = `mvc` ).",
    "view->a( n = `xmlns` v = `sap.m` ).",
    "view->a( n = `xmlns:mvc` v = `sap.ui.core.mvc` ).",
    ...Object.entries(namespaces).map(([key, uri]) => `view->a( n = \`xmlns:${key}\` v = ${literal(uri)} ).`),
    "view->a( n = `displayBlock` v = `true` ).",
    "view->a( n = `height` v = `100%` ).",
    "DATA(page) = view->ele( `Page` ).",
    `page->a( n = \`title\` v = ${literal(title)} ).`,
    ...body,
    "client->view_display( root->stringify( ) ).",
  ].join("\n");
  const definitions = { view_display: view, ...actions, ...helpers };
  const dispatch = [
    ...(init ? ["IF client->check_on_init( ).", indent(init, 2), "  view_display( )."] : []),
    (init ? "ELSEIF" : "IF") + " client->check_on_navigated( ).", "  view_display( ).",
    ...(branches.length ? ["ELSEIF client->check_on_event( ).", "  on_event( )."] : []),
    "ENDIF.",
  ].join("\n");
  return `CLASS ${name} DEFINITION PUBLIC FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
${indent(fields, 4)}

  PROTECTED SECTION.
    DATA client TYPE REF TO z2ui5_if_client.
${state ? indent(state, 4) + "\n" : ""}${methods(Object.keys(definitions))}
ENDCLASS.


CLASS ${name} IMPLEMENTATION.

  METHOD z2ui5_if_app~main.
    me->client = client.
${indent(dispatch, 4)}
  ENDMETHOD.

${Object.entries(definitions).map(([method, code]) => `  METHOD ${method}.\n${indent(code, 4)}\n  ENDMETHOD.`).join("\n\n")}

ENDCLASS.
`;
}

function dialog(title, controls) {
  return [
    `DATA(root) = ${builder}.`,
    "DATA(fragment) = root->ele( n = `FragmentDefinition` ns = `core` ).",
    "fragment->a( n = `xmlns` v = `sap.m` ).",
    "fragment->a( n = `xmlns:core` v = `sap.ui.core` ).",
    "DATA(dialog) = fragment->ele( `Dialog` ).",
    `dialog->a( n = \`title\` v = ${literal(title)} ).`,
    ...controls,
    "DATA(footer) = dialog->ele( `endButton` ).",
    button("Close", "client->follow_up_action( val = client->cs_event-popup_close )", "footer"),
    "client->popup_display( root->stringify( ) ).",
  ].join("\n");
}

function table(features, detail) {
  const has = flag => features.includes(flag);
  const fields = [`TYPES: BEGIN OF ty_row,
         id TYPE string,
         name TYPE string,
         quantity TYPE i,
${has("multiselect") ? "         selected TYPE abap_bool,\n" : ""}       END OF ty_row.
DATA rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.`];
  const state = [];
  const controls = [];
  const events = {};
  const helpers = {};
  const init = [`rows = VALUE #( ( id = \`11\` name = \`Paper\` quantity = 4 )
                ( id = \`22\` name = \`Pen\` quantity = 7 )
                ( id = \`33\` name = \`Pencil\` quantity = 2 ) ).`];
  const cells = new Map([
    ["ID", tag("cells", "Text", { text: "`{ID}`" })],
    ["Product", tag("cells", "Text", { text: "`{NAME}`" })],
    ["Quantity", tag("cells", "Text", { text: "`{QUANTITY}`" })],
  ]);
  if (has("sort")) {
    state.push("DATA sorted TYPE abap_bool.");
    controls.push(button("Sort", event("SORT")));
    events.SORT = "sorted = abap_true.\nSORT rows STABLE BY name.";
  }
  if (has("multiselect")) {
    cells.set("Selected", tag("cells", "CheckBox", { selected: "`{SELECTED}`" }));
    controls.push(button("Pick", event("PICK")));
    events.PICK = `DATA summary TYPE string.
LOOP AT rows INTO DATA(item) WHERE selected = abap_true.
  IF summary IS NOT INITIAL.
    summary = |{ summary },|.
  ENDIF.
  summary = |{ summary }{ item-name }|.
ENDLOOP.
client->message_toast_display( summary ).`;
  }
  if (has("clickable")) cells.set("Product", tag("cells", "Link", {
    text: "`{NAME}`", press: byKey(has("popup") ? "SHOW" : "OPEN"),
  }));
  if (has("search")) {
    fields.push("DATA query TYPE string.");
    controls.push(tag("page", "SearchField", { value: bind("query"), search: event("SEARCH") }));
    events.SEARCH = "refresh( ).";
  }
  if (has("edit")) {
    fields.push("DATA product TYPE string.");
    state.push("DATA editing_id TYPE string.");
    controls.push(input("product", "Product name"), button("Save", event("SAVE")), button("Cancel", event("CANCEL")));
    cells.set("Change", button("Edit", byKey("EDIT"), "cells"));
    events.EDIT = `DATA(current) = VALUE ty_row( catalog[ id = client->get_event_arg( ) ] OPTIONAL ).
IF current-id IS NOT INITIAL.
  editing_id = current-id.
  product = current-name.
ENDIF.`;
    events.CANCEL = "CLEAR: product, editing_id.";
    events.SAVE = `IF condense( product ) IS INITIAL.
  client->message_box_display( text = \`Enter a product\` type = \`error\` ).
  RETURN.
ENDIF.
LOOP AT catalog REFERENCE INTO DATA(entry) WHERE id = editing_id.
  entry->name = product.
ENDLOOP.
CLEAR: product, editing_id.
refresh( ).`;
    if (has("create")) {
      init.push("next_id = 33.");
      state.push("DATA next_id TYPE i.");
      controls.push(button("Add", event("ADD")));
      events.ADD = `IF condense( product ) IS INITIAL.
  client->message_box_display( text = \`Enter a product\` type = \`error\` ).
  RETURN.
ENDIF.
next_id = next_id + 1.
APPEND VALUE #( id = |{ next_id }| name = product quantity = 1 ) TO catalog.
CLEAR: product, editing_id.
refresh( ).`;
    }
  }
  if (has("popup")) {
    if (!has("clickable")) cells.set("Inspect", button("Details", byKey("SHOW"), "cells"));
    events.SHOW = `DATA(selected) = VALUE ty_row( rows[ id = client->get_event_arg( ) ] OPTIONAL ).
IF selected-id IS INITIAL.
  RETURN.
ENDIF.
${dialog("Details", ["dialog->tag( `Text` ).", "dialog->a( n = `text` t = selected-name )."])}`;
  }
  if (detail) {
    if (!has("clickable") || has("popup")) cells.set("Open", button("Open", byKey("OPEN"), "cells"));
    events.OPEN = `DATA(chosen) = VALUE ty_row( rows[ id = client->get_event_arg( ) ] OPTIONAL ).
IF chosen-id IS NOT INITIAL.
  DATA(child) = NEW ${detail}( ).
  child->product = chosen-name.
  client->nav_app_call( child ).
ENDIF.`;
  }
  if (has("delete")) {
    state.push("DATA pending_id TYPE string.");
    cells.set("Remove", button("Delete", byKey("ASK"), "cells"));
    events.ASK = `pending_id = client->get_event_arg( ).
IF line_exists( catalog[ id = pending_id ] ).
  client->message_box_display( text = \`Delete this product?\` type = \`confirm\`
                               actions = VALUE #( ( \`Yes\` ) ( \`No\` ) )
                               onclose = \`ANSWER\` initialfocus = \`No\` ).
ELSE.
  CLEAR pending_id.
ENDIF.`;
    const remove = has("undo") ? `READ TABLE catalog INTO removed WITH KEY id = pending_id.
  IF sy-subrc = 0.
    removed_index = sy-tabix.
    DELETE catalog INDEX removed_index.
  ENDIF.` : "DELETE catalog WHERE id = pending_id.";
    events.ANSWER = `IF to_upper( client->get_event_arg( ) ) = \`YES\` AND pending_id IS NOT INITIAL.
  ${remove}
${has("edit") ? "  IF pending_id = editing_id.\n    CLEAR: product, editing_id.\n  ENDIF.\n" : ""}  refresh( ).
ENDIF.
CLEAR pending_id.`;
  }
  if (has("edit") || has("delete") || has("search")) {
    state.push("DATA catalog LIKE rows.");
    init.push("catalog = rows.");
    helpers.refresh = has("search") ? `CLEAR rows.
LOOP AT catalog INTO DATA(row).
  IF query IS INITIAL OR row-name CS query.
    APPEND row TO rows.
  ENDIF.
ENDLOOP.` : "rows = catalog.";
  }
  if (has("undo")) {
    state.push("DATA removed TYPE ty_row.", "DATA removed_index TYPE i.");
    controls.push(button("Undo", event("UNDO")));
    events.UNDO = `IF removed_index > 0 AND NOT line_exists( catalog[ id = removed-id ] ).
  INSERT removed INTO catalog INDEX removed_index.
  CLEAR: removed, removed_index.
  refresh( ).
ENDIF.`;
  }
  if (helpers.refresh && has("sort")) helpers.refresh += "\nIF sorted = abap_true.\n  SORT rows STABLE BY name.\nENDIF.";
  if (helpers.refresh && has("multiselect")) {
    helpers.sync_selection = `LOOP AT rows INTO DATA(shown).
  LOOP AT catalog REFERENCE INTO DATA(stored) WHERE id = shown-id.
    stored->selected = shown-selected.
  ENDLOOP.
ENDLOOP.`;
    for (const key of Object.keys(events)) {
      if (events[key].includes("refresh( ).")) events[key] = "sync_selection( ).\n" + events[key];
    }
  }
  controls.push("DATA(grid) = page->ele( `Table` ).", "grid->a( n = `items` v = client->_bind( rows ) ).",
    "DATA(columns) = grid->ele( `columns` ).");
  for (const label of cells.keys()) controls.push(`columns->ele( \`Column\` )->tag( \`Text\` )->a( n = \`text\` v = ${literal(label)} ).`);
  controls.push("DATA(cells) = grid->ele( `items` )->ele( `ColumnListItem` )->ele( `cells` ).", ...cells.values());
  return { title: "Products", fields: fields.join("\n"), state: state.join("\n"), init: init.join("\n"), body: controls, events, helpers };
}

const starters = {
  calculation: () => ({
    title: "Area", fields: "DATA width TYPE i.\nDATA height TYPE i.\nDATA caption TYPE string.",
    init: "width = 2.\nheight = 4.\ncalculate( ).",
    body: [input("width", "Width"), input("height", "Height"), button("Apply", event("APPLY")),
      tag("page", "Text", { text: bind("caption") })],
    helpers: { calculate: "caption = |Area { width * height }|." },
    events: { APPLY: "calculate( )." },
  }),
  lookup: () => ({
    title: "Unit", fields: "DATA unit TYPE string.",
    body: [tag("page", "Input", { id: "`unit`", value: bind("unit"), showValueHelp: "`true`", valueHelpRequest: event("HELP") })],
    events: {
      HELP: dialog("Choose", ["DATA(items) = dialog->ele( `List` )->ele( `items` ).",
        ...[["KG", "Kilogram"], ["M", "Metre"]].flatMap(([code, label], i) => [
          "DATA(line" + i + ") = items->ele( `CustomListItem` )->ele( `HBox` ).",
          tag("line" + i, "Link", { text: literal(code), press: "client->_event( val = `PICK` arg = " + literal(code) + " )" }),
          tag("line" + i, "Text", { text: literal(label) }),
        ])]),
      PICK: `DATA(key) = client->get_event_arg( ).
IF key = \`KG\` OR key = \`M\`.
  unit = key.
  client->popup_destroy( ).
ENDIF.`,
    },
  }),
  hello: () => ({
    title: "Greeting", fields: "DATA name TYPE string.",
    body: [input("name", "Name"), button("Send", event("SEND"))],
    events: { SEND: "client->message_toast_display( |Hello { name }| )." },
  }),
  form: () => ({
    title: "Registration", fields: "DATA name TYPE string.\nDATA birthday TYPE string.\nDATA country TYPE string.\nDATA active TYPE abap_bool.",
    body: [input("name", "Name"), tag("page", "CheckBox", { text: "`Active`", selected: bind("active") }),
      tag("page", "DatePicker", { id: "`birthday`", value: bind("birthday") }),
      "DATA(options) = page->ele( `Select` ).", "options->a( n = `selectedKey` v = client->_bind( country ) ).",
      "DATA(items) = options->ele( `items` ).",
      ...["Germany", "France", "Italy"].map(label => tag("items", "core:Item", { key: literal(label), text: literal(label) })),
      button("Save", event("SAVE"))],
    events: { SAVE: `IF condense( name ) IS INITIAL.
  client->message_box_display( text = \`Enter a name\` type = \`error\` ).
ELSE.
  client->message_toast_display( \`Saved\` ).
ENDIF.` },
  }),
  "value-help": () => ({
    title: "Cities", fields: "DATA city TYPE string.",
    body: [tag("page", "Input", { id: "`city`", value: bind("city"), showValueHelp: "`true`", valueHelpRequest: event("HELP") })],
    events: {
      HELP: dialog("Choose a city", ["Berlin", "Rome"].map(city => button(city, `client->_event( val = \`PICK\` arg = ${literal(city)} )`, "dialog"))),
      PICK: `DATA(choice) = client->get_event_arg( ).
IF choice = \`Berlin\` OR choice = \`Rome\`.
  city = choice.
  client->popup_destroy( ).
ENDIF.`,
    },
  }),
  navigation: detail => ({
    title: "Home", fields: "DATA product TYPE string.",
    body: [input("product", "Product"), button("Open", event("OPEN"))],
    events: { OPEN: `DATA(child) = NEW ${detail}( ).
child->product = product.
client->nav_app_call( child ).` },
  }),
  "file-upload": () => ({
    title: "Upload", fields: "DATA content TYPE string.", namespaces: { cc: "z2ui5.cc" },
    body: [tag("page", "cc:FileUploader", { value: bind("content"), maximumFileSize: "`1`",
      checkDirectUpload: "`true`", upload: event("UPLOAD"), fileSizeExceed: event("LIMIT") })],
    events: {
      UPLOAD: `IF content IS NOT INITIAL.
  CLEAR content.
  client->message_toast_display( \`File received\` ).
ENDIF.`,
      LIMIT: "client->message_toast_display( `Maximum size is 1 MB` ).",
    },
  }),
  wizard: () => ({
    title: "Review", fields: "DATA name TYPE string.", state: "DATA review TYPE abap_bool.",
    body: [`IF review = abap_true.
  page->tag( \`Text\` ).
  page->a( n = \`text\` t = name ).
${indent(button("Previous", event("PREVIOUS")), 2)}
ELSE.
${indent(input("name", "Name"), 2)}
${indent(button("Next", event("NEXT")), 2)}
ENDIF.`],
    events: { NEXT: "review = abap_true.\nview_display( ).", PREVIOUS: "CLEAR review.\nview_display( )." },
  }),
  dashboard: () => ({
    title: "Overview", fields: "DATA total TYPE i.", init: "total = 12.",
    body: [tag("page", "ObjectNumber", { number: bind("total"), unit: "`Orders`" }), button("New order", event("ADD"))],
    events: { ADD: "total = total + 1." },
  }),
};

export const examples = {
  "hello-world": "hello", "form-validation": "form", "table-search": "table,search",
  "table-edit": "table,edit", "table-crud": "table,crud", "popup-details": "table,popup",
  "value-help": "value-help", navigation: "navigation", "master-detail": "table,search,navigation",
  "file-upload": "file-upload", wizard: "wizard", dashboard: "dashboard",
  "product-list": "table,search,popup,delete",
};

export function resolveFeatures(input) {
  const features = new Set((Object.hasOwn(examples, input) ? examples[input] : input).split(",").map(f => f.trim()));
  if (features.delete("crud")) ["create", "edit", "delete"].forEach(f => features.add(f));
  if (features.has("nested")) features.add("navigation");
  if (features.has("undo")) features.add("delete");
  if (features.has("clickable") && !features.has("navigation")) features.add("popup");
  if (features.has("create")) features.add("edit");
  if (features.size === 1 && Object.hasOwn(starters, [...features][0])) return [...features];
  const tableFlags = ["table", "search", "edit", "create", "popup", "delete", "navigation", "sort", "multiselect", "undo", "clickable", "nested"];
  if ([...features].some(f => !tableFlags.includes(f))) throw new Error("Choose one starter or combine " + tableFlags.join(", "));
  features.add("table");
  return tableFlags.filter(f => features.has(f));
}

export function generate(name, input, detailClass) {
  name = name.toLowerCase();
  if (!/^[zy][a-z0-9_]{1,29}$/.test(name)) throw new Error("Expected a Z/Y class name of 2 to 30 characters");
  const flags = resolveFeatures(input);
  const detail = flags.includes("navigation") ? (detailClass ?? name + "_detail") : null;
  if (detail !== null && (!/^[zy][a-z0-9_]+$/.test(detail) || name === detail)) {
    throw new Error("Expected a distinct lowercase Z/Y detail class");
  }
  if (detail?.length > 30) throw new Error("Leave seven characters for _detail");
  const nested = flags.includes("nested") ? name + "_more" : null;
  if (nested && (nested === detail || nested.length > 30)) throw new Error("Leave space for a distinct _more class");
  const spec = flags.includes("table") ? table(flags, detail) : starters[flags[0]](detail);
  const sources = { [name]: app(name, spec) };
  if (detail) sources[detail] = app(detail, {
    title: "Details", fields: "DATA product TYPE string.",
    body: [tag("page", "Text", { text: bind("product") }),
      ...(nested ? [button("More", event("MORE"))] : []), button("Back", "client->_event_nav_app_leave( )")],
    events: nested ? { MORE: "DATA(next_app) = NEW " + nested + "( ).\nnext_app->product = product.\nclient->nav_app_call( next_app )." } : {},
  });
  if (nested) sources[nested] = app(nested, {
    title: "More", fields: "DATA product TYPE string.",
    body: [tag("page", "Text", { text: bind("product") }), button("Return", "client->_event_nav_app_leave( )")],
  });
  return sources;
}

// Shared rendering primitives for validated declarative specifications.
export { app, tag, button, literal, bind, event, byKey, dialog };
