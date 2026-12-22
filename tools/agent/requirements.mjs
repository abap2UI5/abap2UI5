import { isDeepStrictEqual } from "node:util";
import { ContractError } from "./declarative.mjs";

// A prompt provides evidence for individual checks, never a proof of completeness.
function infer(spec, prompt, check) {
  const prose = prompt.split(/^\s*CLASS\s+\w+\s+DEFINITION/im)[0];
  const sentences = prose.split(/(?<=[.!?;])\s+|\n+/).filter(s =>
    !/\b(?:not|never|without(?! @)|kein\w*|nicht|ohne)\b/i.test(s));
  const requireMatch = (pattern, field, expected, actual = spec[field]) => {
    const evidence = sentences.find(s => pattern.test(s));
    if (evidence) check(field, expected, actual, evidence);
  };
  if (!/\b(?:value help|showValueHelp|Wertehilfe)\b/i.test(prose)) {
    requireMatch(/\b(?:sap\.m\.Table|Tabelle)\b/i, "kind", "table");
  }
  requireMatch(/\b(?:value help|showValueHelp|Wertehilfe)\b/i, "kind", "lookup");
  requireMatch(/\b(?:search\s?field|Suchfeld)\b/i, "search", true, Number.isInteger(spec.search));
  requireMatch(/\b(?:sort button|sortieren)\b/i, "sort", true, Number.isInteger(spec.sort));
  requireMatch(/\b(?:undo restores|rückgängig)\b/i, "undo", true);
  requireMatch(/\b(?:delete button|delete asks|Löschbestätigung)\b/i, "delete", true, Boolean(spec.delete));
  requireMatch(/\b(?:pick toasts|checked (?:rows|names)|markierte Zeilen)\b/i, "pick", true, Number.isInteger(spec.pick));
  requireMatch(/\b(?:toggle button|Umschaltknopf)\b/i, "toggle", true, Array.isArray(spec.toggle));
  requireMatch(/\b(?:check ?box|Kontrollkästchen)\b/i, "checkbox", true,
    Number.isInteger(spec.pick) || Object.values(spec.fields ?? {}).includes("checkbox"));
  requireMatch(/\b(?:date ?picker|Datumsauswahl)\b/i, "date", true, Object.values(spec.fields ?? {}).includes("date"));
  requireMatch(/\b(?:drop-down|Dropdown)\b/i, "dropdown", true, Object.values(spec.fields ?? {}).some(Array.isArray));

  if (spec.kind === "table") {
    requireMatch(/\b(?:sap\.m\.Input quantities|editable quantities|Mengen editierbar)\b/i, "quantity", true, Number.isInteger(spec.quantity));
  }
  requireMatch(/\b(?:reject|disallow) [^.]*addresses without @/i, "email", true, Boolean(spec.email));
  const links = sentences.find(s => /\b(?:clickable|anklickbar)\b/i.test(s) && !/\b(?:code[s]?|button|link)\b/i.test(s));
  if (links) {
    check("kind", "table", spec.kind, links);
    check("link", true, Number.isInteger(spec.link), links);
  }
  const labels = [];
  for (const sentence of sentences) {
    const display = sentence.match(/\b(?:Text|Anzeige)\s+["'„]([^"'“”]*?-?\d+)["'“”]/i);
    if (display && (["sum", "counter", "balance"].includes(spec.kind) || spec.toggle)) {
      let caption;
      if (spec.kind === "sum" && spec.terms) {
        const terms = Object.values(spec.terms);
        const total = terms.every(t => Array.isArray(t) && t.every(Number.isInteger))
          ? terms.reduce((sum, [n, price]) => sum + n * price, 0) : NaN;
        caption = (spec.prefix ?? "") + total;
      } else if (["counter", "balance"].includes(spec.kind)) {
        caption = (spec.prefix ?? "") + spec.initial;
      } else if (spec.kind === "table" && Array.isArray(spec.toggle) && Array.isArray(spec.rows)) {
        const [index, state, , , prefix] = spec.toggle;
        caption = prefix + spec.rows.filter(row => row?.[index] === state).length;
      }
      check("initialText", display[1], caption, display[0]);
    }
    const error = sentence.match(/error message box containing ["']([^"']+)["']/i);
    if (error) check("error", error[1], spec.error, error[0]);
    for (const m of sentence.matchAll(/\b(?:Input|DatePicker)\s+(?:with\s+)?(?:local\s+)?ID\s+([a-z]\w*)/gi)) {
      const id = m[1];
      const type = /datepicker/i.test(m[0]) ? "date" : "input";
      const field = spec.kind === "form" ? spec.fields?.[id] :
        spec.id === id || spec.edit === id || Object.hasOwn(spec.terms ?? {}, id) ? "input" : undefined;
      check("fields." + id, type, field, m[0]);
    }
    const count = sentence.match(/\b(at least|exactly|mindestens|genau) (\d+|one|two|three|four|five|six|seven|eight|nine|ten) (?:rows|Zeilen)\b/i);
    if (count) {
      const words = "zero one two three four five six seven eight nine ten".split(" ");
      const n = /^\d+$/.test(count[2]) ? Number(count[2]) : words.indexOf(count[2].toLowerCase());
      const minimum = /at least|mindestens/i.test(count[1]);
      check("rows.length", minimum ? ">= " + n : n, spec.rows?.length, count[0],
        minimum ? spec.rows?.length >= n : spec.rows?.length === n);
    }
    const toast = sentence.match(/\b(?:toast|Toastmeldung)\s+["'„]([^"'“”]+)["'“”]/i);
    if (toast) {
      const value = toast[1].replace(/<(\w+)>/g, "{$1}");
      // A placeholder in prose may be a description, not a local ID.
      const normalize = s => typeof s === "string" ? s.replace(/\{(\w+)\}/g,
        (token, id) => Object.hasOwn(spec.fields ?? {}, id) && value.includes(token) ? token : "{}") : s;
      const key = spec.kind === "balance" ? "error" : "toast";
      check(key, normalize(value), normalize(spec[key]), toast[0]);
    }
    const confirm = sentence.match(/\basks\s+["„]([^"“]+)["“]/i);
    if (confirm) check("delete", confirm[1], spec.delete, confirm[0]);
    const initial = sentence.match(/\b(?:initially|anfangs)\s+(-?\d+)\b/i);
    if (initial && spec.kind === "counter") check("initial", Number(initial[1]), spec.initial, initial[0]);
    const named = sentence.match(/(?:button|Schaltfläche)\s+["„]([^"“]+)["“]|["„]([^"“]+)["“]\s+button/i);
    if (named && ["form", "sum"].includes(spec.kind) && !/\b(?:close|cancel|back|ok)\b/i.test(named[0])) {
      check("button", named[1] ?? named[2], spec.button, named[0]);
    }
    if (spec.kind === "navigate") {
      const forward = sentence.match(/\b(?:a|an) (\w+) button\b|\bbuttons (\w+) and Back\b/i);
      const label = named?.[1] ?? named?.[2] ?? forward?.[1] ?? forward?.[2];
      if (label && !/^(?:back|zurück)$/i.test(label)) labels.push(label);
    }
  }
  if (labels.length && labels.length === spec.classes?.length - 1) check("next", labels, spec.next, labels.join(" → "));

  // Only compare a legacy template when the request explicitly preserves it.
  if (/\b(?:keep|preserve|behalte)\b[^.\n]*\btoast/i.test(prose)) {
    const templates = [...prompt.matchAll(/message_toast_display\(\s*\|([^|\n]+)\|\s*\)/gi)];
    if (templates.length === 1) {
      const expected = templates[0][1].replace(/\{\s*(\w+)\s*\}/g, "{$1}");
      check("toast", expected, spec.toast, templates[0][0]);
    }
  }
}

export function checkRequirements(spec, requirements) {
  const checks = [];
  function check(field, expected, actual, evidence, passed = isDeepStrictEqual(expected, actual)) {
    checks.push({ field, expected, actual: actual ?? null, evidence, passed });
  }
  if (typeof requirements === "string") {
    infer(spec, requirements, check);
  } else if (requirements && typeof requirements === "object" && !Array.isArray(requirements)) {
    // Object keys are a subset, arrays (including row and navigation order) are exact.
    function compare(path, expected, actual) {
      if (expected && typeof expected === "object" && !Array.isArray(expected) && Object.keys(expected).length &&
          actual && typeof actual === "object" && !Array.isArray(actual)) {
        for (const [k, value] of Object.entries(expected)) {
          compare(path ? path + "." + k : k, value, actual && Object.hasOwn(actual, k) ? actual[k] : undefined);
        }
      } else check(path, expected, actual, "explicit");
    }
    if (Object.keys(requirements).length) compare("", requirements, spec);
  }
  if (!checks.length) throw new ContractError("requirements", "No supported requirements found. Supply explicit expected JSON fields.");
  const failures = checks.filter(c => !c.passed);
  if (failures.length) {
    const error = new ContractError(failures[0].field, "Compare expected and actual values against the cited requirements.");
    error.message = "Unmet requirements";
    error.issue.failures = failures;
    throw error;
  }
  return { mode: typeof requirements === "string" ? "partial" : "explicit", checks };
}
