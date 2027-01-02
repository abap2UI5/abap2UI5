import { app, tag, button, literal, bind, event, byKey, dialog } from "./apps.mjs";

const own = Object.hasOwn;
const object = x => x !== null && typeof x === "object" && !Array.isArray(x);
const text = x => typeof x === "string" && x.length <= 90 && x.trim() && !/[`{}\p{Cc}\p{Zl}\p{Zp}]/u.test(x);
const id = x => typeof x === "string" && /^[A-Za-z][A-Za-z0-9_]{0,23}$/.test(x);
const integer = x => Number.isInteger(x) && Math.abs(x) <= 1000000;
const list = (a, fn) => Array.isArray(a) && a.length > 0 && a.length <= 100 && a.every(fn);
export class ContractError extends Error {
  constructor(field, hint) {
    super("Invalid or missing " + field);
    this.issue = { field, hint };
  }
}
function need(ok, key) {
  if (!ok) throw new ContractError(key);
}
function keys(o, allowed) {
  const names = allowed.split(" ");
  for (const k of Object.keys(o)) {
    if (!names.includes(k)) throw new ContractError(k, "Allowed keys: " + names.join(", "));
  }
}
const input = (key, field) => tag("page", "Input", { id: literal(key), value: bind(field) });
const display = field => tag("page", "Text", { text: bind(field) });
const say = expr => "client->message_toast_display( " + expr + " ).";
const join = a => a.join("\n");

function template(s, fields) {
  need(typeof s === "string" && s.length <= 90, "toast");
  const parts = s.split(/(\{\w+\})/).filter(Boolean);
  need(parts.length > 0, "toast");
  return parts.map(part => {
    if (fields.has(part)) return fields.get(part);
    need(text(part) || /^ +$/.test(part), "toast placeholder " + part);
    return literal(part);
  }).join(" && ");
}

function form(o) {
  keys(o, "classes kind title fields button toast required email error");
  need(object(o.fields) && list(Object.keys(o.fields), id), "fields");
  need(text(o.button), "button");
  const fields = [], body = [], values = new Map(), checks = [];
  for (const [key, type] of Object.entries(o.fields)) {
    const field = "field" + fields.length;
    values.set("{" + key + "}", field);
    fields.push("DATA " + field + " TYPE " + (type === "checkbox" ? "abap_bool" : "string") + ".");
    const attrs = { id: literal(key) };
    if (type === "checkbox") {
      body.push(tag("page", "CheckBox", { ...attrs, text: literal(key), selected: bind(field) }));
      continue;
    }
    body.push(tag("page", "Label", { text: literal(key), labelFor: attrs.id }));
    if (list(type, text)) {
      const handle = "options" + fields.length;
      body.push("DATA(" + handle + ") = page->ele( `Select` ).",
        handle + "->a( n = `id` v = " + attrs.id + " ).",
        handle + "->a( n = `selectedKey` v = " + bind(field) + " ).",
        "DATA(items" + fields.length + ") = " + handle + "->ele( `items` ).",
        ...type.map(v => tag("items" + fields.length, "core:Item", { key: literal(v), text: literal(v) })));
    } else {
      need(["input", "date"].includes(type), "fields." + key);
      body.push(tag("page", type === "date" ? "DatePicker" : "Input", { ...attrs, value: bind(field) }));
    }
  }
  if (own(o, "required")) {
    need(Array.isArray(o.required), "required");
    for (const key of o.required) {
      need(id(key) && own(o.fields, key), "required field");
      checks.push("condense( " + values.get("{" + key + "}") + " ) IS INITIAL");
    }
  }
  if (own(o, "email")) {
    need(id(o.email) && own(o.fields, o.email) && o.fields[o.email] === "input", "email");
    checks.push(values.get("{" + o.email + "}") + " NS `@`");
  }
  need(!own(o, "error") || text(o.error), "error");
  const save = [];
  if (checks.length) save.push("IF " + checks.join("\n OR ") + ".",
    "  client->message_box_display( text = " + literal(o.error ?? "Check input") + " type = `error` actions = VALUE #( ( `Close` ) ) ).",
    "  RETURN.", "ENDIF.");
  save.push(say(template(o.toast, values)));
  return { fields: join(fields), body: [...body, button(o.button, event("SAVE"))],
    namespaces: Object.values(o.fields).some(Array.isArray) ? { core: "sap.ui.core" } : {},
    events: { SAVE: join(save) } };
}

function numbers(o) {
  const fields = ["DATA caption TYPE string."], body = [], init = [], events = {};
  const sum = o.kind === "sum";
  const balance = o.kind === "balance";
  const prefix = o.prefix ?? "";
  need(prefix === "" || text(prefix), "prefix");
  const update = "caption = " + literal(prefix) + " && |{ result }|.";
  if (sum) {
    keys(o, "classes kind title terms button prefix");
    need(object(o.terms) && list(Object.keys(o.terms), id) && text(o.button), "terms or button");
    const calc = ["DATA result TYPE p LENGTH 16."];
    for (const [key, term] of Object.entries(o.terms)) {
      need(Array.isArray(term) && term.length === 2 && term.every(integer), "terms." + key);
      const field = "term" + fields.length;
      fields.push("DATA " + field + " TYPE i.");
      init.push(field + " = " + term[0] + ".");
      body.push(input(key, field));
      calc.push("result = result + " + field + " * " + term[1] + ".");
    }
    init.push("calculate( ).");
    events.APPLY = "calculate( ).";
    body.push(button(o.button, event("APPLY")), display("caption"));
    return { fields: join(fields), body, init: join(init), events, helpers: { calculate: join([...calc, update]) } };
  }
  keys(o, "classes kind title initial reset prefix " + (balance ? "id subtract error" : "increment"));
  need(integer(o.initial) && text(o.reset), "initial or reset");
  init.push("result = " + o.initial + ".", update);
  if (balance) {
    need(o.initial > 0 && id(o.id) && text(o.subtract) && text(o.error), "balance");
    fields.push("DATA amount TYPE string.");
    body.push(input(o.id, "amount"), button(o.subtract, event("TAKE")));
    events.TAKE = join(["IF amount IS INITIAL OR amount CN `0123456789` OR strlen( amount ) > 9.",
      "  " + say(literal(o.error)), "  RETURN.", "ENDIF.",
      "DATA(requested) = CONV i( amount ).", "IF requested <= 0 OR requested > result.",
      "  " + say(literal(o.error)), "  RETURN.", "ENDIF.", "result = result - requested.", update]);
  } else {
    need(text(o.increment), "increment");
    body.push(button(o.increment, event("ADD")));
    events.ADD = "result = result + 1.\n" + update;
  }
  body.push(button(o.reset, event("RESET")), display("caption"));
  events.RESET = "result = " + (balance ? o.initial : 0) + ".\n" + update;
  return { fields: join(fields), state: "DATA result TYPE i.", body, init: join(init), events };
}

function lookup(o) {
  keys(o, "classes kind title id options");
  need(id(o.id) && list(o.options, p => Array.isArray(p) && p.length === 2 && p.every(text)), "lookup");
  need(new Set(o.options.map(p => p[0])).size === o.options.length, "duplicate code");
  const controls = ["DATA(items) = dialog->ele( `List` )->ele( `items` )."];
  const pick = ["CASE client->get_event_arg( )."];
  for (const [i, [code, label]] of o.options.entries()) {
    const row = "line" + i;
    controls.push("DATA(" + row + ") = items->ele( `CustomListItem` )->ele( `HBox` ).",
      tag(row, "Link", { text: literal(code), press: "client->_event( val = `PICK` arg = " + literal(String(i)) + " )" }),
      tag(row, "Text", { text: literal(label), class: "`sapUiSmallMarginBegin`" }));
    pick.push("  WHEN " + literal(String(i)) + ".", "    choice = " + literal(code) + ".");
  }
  pick.push("  WHEN OTHERS.", "    RETURN.", "ENDCASE.", "client->popup_destroy( ).");
  return { fields: "DATA choice TYPE string.", body: [tag("page", "Label", { text: literal(o.title ?? o.id), labelFor: literal(o.id) }),
    tag("page", "Input", { id: literal(o.id), value: bind("choice"), showValueHelp: "`true`", valueHelpRequest: event("HELP") })],
    events: { HELP: dialog("Choose", controls), PICK: join(pick) } };
}

const back = button("Back", "client->_event_nav_app_leave( )");
function navigation(o, files) {
  keys(o, "classes kind title id next");
  need(id(o.id) && list(o.next, text) && o.next.length + 1 === o.classes.length, "id or next");
  for (const [i, name] of o.classes.entries()) {
    const body = [i ? display("reference") : input(o.id, "reference")];
    const events = {};
    if (o.next[i]) {
      body.push(button(o.next[i], event("OPEN")));
      events.OPEN = join(["DATA(child) = NEW " + o.classes[i + 1] + "( ).", "child->reference = reference.", "client->nav_app_call( child )."]);
    }
    if (i) body.push(back);
    files[name] = app(name, { title: o.next[i - 1] ?? o.title ?? "Home", fields: "DATA reference TYPE string.", body, events });
  }
}

function table(o, files) {
  keys(o, "classes kind title columns rows visible search sort pick delete undo edit quantity toast toggle details link");
  need(list(o.columns, text), "columns");
  const col = i => Number.isInteger(i) && i >= 0 && i < o.columns.length;
  const visible = o.visible ?? o.columns.map((_, i) => i);
  need(list(visible, col) && new Set(visible).size === visible.length, "visible");
  for (const k of ["search", "sort", "pick", "quantity", "link"]) if (own(o, k)) need(col(o[k]), k);
  for (const k of ["delete", "details"]) if (own(o, k)) need(text(o[k]), k);
  need(!own(o, "edit") || id(o.edit), "edit");
  need(!own(o, "undo") || (typeof o.undo === "boolean" && (!o.undo || o.delete)), "undo");
  need(!own(o, "link") || (visible.includes(o.link) && !o.details), "link");
  need(o.classes.length === 1 || (o.classes.length === 2 && own(o, "link")), "detail class");
  // the quantity column is an integer in the generated class: no link on
  // it, and no search or pick, which compare and concatenate text
  need(!own(o, "quantity") || (visible.includes(o.quantity) && o.link !== o.quantity &&
    o.search !== o.quantity && o.pick !== o.quantity && !o.edit), "quantity");
  need(own(o, "quantity") === own(o, "toast"), "quantity and toast");
  if (own(o, "toggle")) {
    need(Array.isArray(o.toggle) && o.toggle.length === 5 && col(o.toggle[0]) &&
      o.toggle.slice(1).every(text) && o.toggle[1] !== o.toggle[2] && o.toggle[0] !== o.quantity && !o.edit, "toggle");
  }
  need(list(o.rows, row => Array.isArray(row) && row.length === o.columns.length &&
    row.every((v, i) => i === o.quantity ? integer(v) : text(v) || integer(v))), "rows");
  const fields = ["TYPES: BEGIN OF ty_row,", "         id TYPE string,"];
  const state = ["DATA catalog LIKE rows."], body = [], init = [], events = {}, helpers = {};
  const f = i => "c" + i;
  for (const i of o.columns.keys()) fields.push("         " + f(i) + " TYPE " + (i === o.quantity ? "i" : "string") + ",");
  if (own(o, "pick")) fields.push("         marked TYPE abap_bool,");
  // A column of integers is text in the class and would sort 10 before 9.
  // Column 0 of an editable table can take any text, so it stays text.
  const ranked = own(o, "sort") && o.sort !== o.quantity && !(o.edit && o.sort === 0) &&
    o.rows.every(row => integer(row[o.sort]));
  if (ranked) fields.push("         rank TYPE i,");
  fields.push("       END OF ty_row.", "DATA rows TYPE STANDARD TABLE OF ty_row WITH EMPTY KEY.");
  for (const [i, row] of o.rows.entries()) {
    init.push("APPEND VALUE #( id = " + literal(String(i + 1)),
      ...row.map((v, j) => "                " + f(j) + " = " + (j === o.quantity ? v : literal(String(v)))),
      ...(ranked ? ["                rank = " + row[o.sort]] : []), "              ) TO catalog.");
  }
  init.push("refresh( ).");
  const refresh = ["rows = catalog."];
  const cells = visible.map(i => [o.columns[i], tag("cells", i === o.link ? "Link" : i === o.quantity ? "Input" : "Text", {
    [i === o.quantity ? "value" : "text"]: literal("{C" + i + "}"), ...(i === o.link ? { press: byKey("SHOW") } : {}),
  })]);
  if (own(o, "search")) {
    fields.push("DATA query TYPE string.");
    body.push(tag("page", "SearchField", { value: bind("query"), search: event("SEARCH") }));
    events.SEARCH = "refresh( ).";
    refresh.push("IF query IS NOT INITIAL.", "  DELETE rows WHERE " + f(o.search) + " NS query.", "ENDIF.");
  }
  if (own(o, "sort")) {
    state.push("DATA sorted TYPE abap_bool.");
    body.push(button("Sort", event("SORT")));
    events.SORT = "sorted = abap_true.\nrefresh( ).";
    refresh.push("IF sorted = abap_true.", "  SORT rows STABLE BY " + (ranked ? "rank" : f(o.sort)) + ".", "ENDIF.");
  }
  const sync = [];
  if (own(o, "pick")) {
    sync.push("stored->marked = shown-marked.");
    cells.push(["Selected", tag("cells", "CheckBox", { selected: "`{MARKED}`" })]);
    body.push(button("Pick", event("PICK")));
    events.PICK = join(["DATA summary TYPE string.", "LOOP AT rows INTO DATA(item) WHERE marked = abap_true.",
      "  IF summary IS NOT INITIAL.", "    summary = summary && `,`.", "  ENDIF.",
      "  summary = summary && item-" + f(o.pick) + ".", "ENDLOOP.", say("summary")]);
  }
  if (own(o, "quantity")) {
    const q = f(o.quantity);
    sync.push("stored->" + q + " = shown-" + q + ".");
    body.push(button("Clear", event("CLEAR")), button("Save", event("SAVE")));
    events.CLEAR = join(["LOOP AT catalog REFERENCE INTO DATA(entry).", "  CLEAR entry->" + q + ".", "ENDLOOP.", "refresh( )."]);
    events.SAVE = join(["DATA total TYPE i.", "LOOP AT catalog INTO DATA(record).", "  total = total + record-" + q + ".", "ENDLOOP.",
      say(template(o.toast, new Map([["{total}", "|{ total }|"]])))]);
  }
  if (o.details || own(o, "link")) {
    if (o.details) cells.push([o.details, button(o.details, byKey("SHOW"), "cells")]);
    const show = ["DATA(chosen) = VALUE ty_row( rows[ id = client->get_event_arg( ) ] OPTIONAL ).",
      "IF chosen-id IS INITIAL.", "  RETURN.", "ENDIF."];
    const cols = [...o.columns.keys()];
    if (o.classes[1]) {
      const detail = o.classes[1];
      files[detail] = app(detail, { title: "Details", fields: join(cols.map(i => "DATA " + f(i) + " TYPE string.")),
        body: [...cols.map(i => display(f(i))), back] });
      show.push("DATA(child) = NEW " + detail + "( ).", ...cols.map(i => "child->" + f(i) + " = chosen-" + f(i) + "."), "client->nav_app_call( child ).");
    } else {
      show.push(dialog(o.details ?? "Details", cols.flatMap(i => ["dialog->tag( `Text` ).", "dialog->a( n = `text` t = |{ chosen-" + f(i) + " }| )."])));
    }
    events.SHOW = join(show);
  }
  if (o.edit) {
    fields.push("DATA buffer TYPE string.");
    state.push("DATA editing TYPE string.", "DATA serial TYPE i.");
    init.push("serial = lines( catalog ).");
    body.push(input(o.edit, "buffer"), ...["Save", "Cancel", "Add"].map(k => button(k, event(k.toUpperCase()))));
    cells.push(["Edit", button("Edit", byKey("EDIT"), "cells")]);
    events.EDIT = "editing = client->get_event_arg( ).\nbuffer = VALUE #( rows[ id = editing ]-c0 OPTIONAL ).";
    events.CANCEL = "CLEAR: buffer, editing.";
    events.SAVE = join(["LOOP AT catalog REFERENCE INTO DATA(target) WHERE id = editing.", "  target->c0 = buffer.", "ENDLOOP.", events.CANCEL, "refresh( )."]);
    events.ADD = join(["serial = serial + 1.", "APPEND VALUE #( id = |{ serial }| c0 = buffer ) TO catalog.", events.CANCEL, "refresh( )."]);
  }
  if (o.delete) {
    state.push("DATA pending TYPE string.");
    cells.push(["Delete", button("Delete", byKey("ASK"), "cells")]);
    events.ASK = join(["pending = client->get_event_arg( ).", "IF line_exists( rows[ id = pending ] ).",
      "  client->message_box_display( text = " + literal(o.delete) + " type = `confirm`",
      "                               actions = VALUE #( ( `Yes` ) ( `No` ) ) onclose = `ANSWER` ).", "ENDIF."]);
    events.ANSWER = join(["IF to_upper( client->get_event_arg( ) ) = `YES` AND pending IS NOT INITIAL.",
      "  READ TABLE catalog INTO DATA(old) WITH KEY id = pending.", "  IF sy-subrc = 0.", "    DATA(position) = sy-tabix.",
      ...(o.undo ? ["    removed = old.", "    saved_index = position."] : []),
      "    DELETE catalog INDEX position.", ...(o.edit ? ["    IF editing = pending.", "      CLEAR: buffer, editing.", "    ENDIF."] : []),
      "    refresh( ).", "  ENDIF.", "ENDIF.", "CLEAR pending."]);
    if (o.undo) {
      state.push("DATA removed TYPE ty_row.", "DATA saved_index TYPE i.");
      body.push(button("Undo", event("UNDO")));
      events.UNDO = join(["IF saved_index > 0.", "  INSERT removed INTO catalog INDEX saved_index.",
        "  CLEAR: removed, saved_index.", "  refresh( ).", "ENDIF."]);
    }
  }
  if (o.toggle) {
    const [i, a, b, label, prefix] = o.toggle;
    need(o.rows.every(r => [a, b].includes(r[i])), "toggle states");
    fields.push("DATA caption TYPE string.");
    body.push(display("caption"));
    cells.push([label, button(label, byKey("TOGGLE"), "cells")]);
    events.TOGGLE = join(["DATA(key) = client->get_event_arg( ).", "LOOP AT catalog REFERENCE INTO DATA(changed) WHERE id = key.",
      "  IF changed->" + f(i) + " = " + literal(a) + ".", "    changed->" + f(i) + " = " + literal(b) + ".",
      "  ELSE.", "    changed->" + f(i) + " = " + literal(a) + ".", "  ENDIF.", "ENDLOOP.", "refresh( )."]);
    refresh.push("DATA remaining TYPE i.", "LOOP AT catalog INTO DATA(rec) WHERE " + f(i) + " = " + literal(a) + ".",
      "  remaining = remaining + 1.", "ENDLOOP.", "caption = " + literal(prefix) + " && |{ remaining }|.");
  }
  if (sync.length) {
    helpers.sync_rows = join(["LOOP AT rows INTO DATA(shown).", "  LOOP AT catalog REFERENCE INTO DATA(stored) WHERE id = shown-id.",
      ...sync.map(s => "    " + s), "  ENDLOOP.", "ENDLOOP."]);
    for (const key of Object.keys(events)) events[key] = "sync_rows( ).\n" + events[key];
  }
  helpers.refresh = join(refresh);
  body.push("DATA(grid) = page->ele( `Table` ).", "grid->a( n = `items` v = client->_bind( rows ) ).",
    "DATA(columns) = grid->ele( `columns` ).",
    ...cells.map(([label]) => "columns->ele( `Column` )->tag( `Text` )->a( n = `text` v = " + literal(label) + " )."),
    "DATA(cells) = grid->ele( `items` )->ele( `ColumnListItem` )->ele( `cells` ).", ...cells.map(c => c[1]));
  return { fields: join(fields), body, events, helpers, init: join(init), state: join(state) };
}

export function compile(o) {
  need(object(o) && list(o.classes, x => typeof x === "string" && /^[zy][a-z0-9_]{1,29}$/.test(x)) &&
    new Set(o.classes).size === o.classes.length, "classes");
  need(!own(o, "title") || text(o.title), "title");
  const files = {};
  if (o.kind === "navigate") navigation(o, files);
  else {
    need(o.kind === "table" || o.classes.length === 1, "classes");
    const kinds = { form, lookup, table, balance: numbers, sum: numbers, counter: numbers };
    need(typeof o.kind === "string" && own(kinds, o.kind), "kind");
    const spec = kinds[o.kind](o, files);
    files[o.classes[0]] = app(o.classes[0], { title: o.title ?? "App", ...spec });
  }
  for (const source of Object.values(files)) need(source.split("\n").every(s => s.length <= 255), "line length (shorten labels)");
  return Object.fromEntries(o.classes.map(k => [k, files[k]]));
}
