/*
 * downport-operands — where a 7.02 built-in function may not stand.
 *
 * One caller today: `check:downport` fails this repository's own source on it
 * (.github/scripts/downport-operand-gate.mjs, #2664). It had a second - the
 * `abaplint-downport-builtin-operand` backlog probe, which measured the same
 * shape across the sibling checkouts to say how much a rule would report.
 * That rule is abaplint/abaplint#4272 now, so probe and item are gone and the
 * definition stays here, where the gate reads it.
 *
 * The reasoning - why these built-ins and not the pre-7.02 ones, why a
 * functional method call in the same position is NOT a finding - lives in the
 * gate's header, next to the rule it decides.
 */
/* The built-in functions release 7.02 introduced - the ones whose name is only
 * read as a function where a string expression is allowed, and as a method
 * call everywhere else. The numeric built-ins that predate 7.02 (`abs`,
 * `sign`, `strlen`, `lines`, `numofchar`, `charlen`) are deliberately absent:
 * see the header. */
export const BUILTINS = [
  "boolc", "boolx", "xsdbool",
  "char_off", "cmax", "cmin", "concat_lines_of", "condense",
  "contains", "contains_any_of", "contains_any_not_of",
  "count", "count_any_of", "count_any_not_of",
  "distance", "escape",
  "find", "find_any_of", "find_any_not_of", "find_end",
  "from_mixed", "insert", "match", "matches",
  "repeat", "replace", "reverse", "segment",
  "shift_left", "shift_right",
  "substring", "substring_after", "substring_before", "substring_from", "substring_to",
  "to_lower", "to_mixed", "to_upper", "translate",
];

export const CALL = new RegExp(`\\b(${BUILTINS.join("|")})\\s*\\(`, "i");

/* Comments and string literals never hold an operand position, and both are
 * full of words that would otherwise match.
 *
 * Re-exported from the statement lexer rather than written here: this file
 * carried its own loop, and that loop knew `'` and backtick and not `|`, so a
 * `"` inside a string template ended the scan and everything after it on the
 * line - the table-expression key, the WITH KEY operand, the WHERE - went
 * unchecked. The lexer is the module that already gets `|...|` right, escapes
 * and embedded `{ }` included. */
export { stripNoise } from "./abap-statements.mjs";

/* The positions, each as the slice of the statement that IS the position.
 * Takes ONE STATEMENT, flattened to a line (the gate joins the code of its
 * lines with a blank): the anchor (`WITH TABLE KEY`, `LOOP AT ... WHERE`) is
 * what names the position, and on a continuation line there is none, so a
 * line-scoped reading missed every WHERE written on a line of its own - the
 * house style.
 *
 * There were more. Two went to the downport and three to abaplint itself:
 *   - the table-expression key, `line_exists( tab[ k = to_upper( x ) ] )`,
 *     the shape of #2664: the downport hoists the call into a variable of its
 *     own since abaplint/abaplint#4272 (2.120.46).
 *   - `READ TABLE ... WITH [TABLE] KEY k = to_upper( x )` and a built-in as
 *     the operand of a predicate expression (`condense( val ) IS INITIAL`,
 *     the 2026-09-16 case): abaplint's check_syntax reports both below 7.40
 *     ("cannot be a READ TABLE key operand before 7.40", "cannot be the
 *     operand of IS INITIAL") - in the 702 lint `npm run downport` runs over
 *     its output, which fails on them. Measured on 2.120.125, 2026-11-29, a
 *     key split across lines and IS NOT INITIAL included.
 * What is left is what that check does not report on 2.120.125, measured
 * the same day: the WHERE of LOOP AT / DELETE / MODIFY on an internal table,
 * and the key of `DELETE TABLE ... WITH TABLE KEY`. */
export function positions(code) {
  const found = [];

  // 1. the key of DELETE TABLE - check_syntax reads the key of READ TABLE
  //    only
  const key = /^\s*DELETE\s+TABLE\b.*?\bWITH\s+TABLE\s+KEY\b(.*)$/i.exec(code);
  if (key) found.push({ where: "DELETE TABLE key operand", text: key[1] });

  // 2. the WHERE condition of an internal-table statement. LOOP AT / DELETE /
  //    MODIFY only - an ABAP SQL WHERE is a different position with different
  //    rules, and this gate has no evidence about it.
  //
  //    The ABAP SQL half is excluded by the ONE spelling that carries it into
  //    a WHERE: `DELETE FROM <dbtab> WHERE …`. This used to be a blanket
  //    "no FROM anywhere on the line", which excluded the two internal-table
  //    shapes that legitimately have one and left the position unchecked:
  //    `MODIFY <itab> FROM <wa> TRANSPORTING … WHERE …` - the ONLY itab MODIFY
  //    that takes a WHERE at all, so that alternative could never match - and
  //    `LOOP AT <itab> FROM <idx> WHERE …`. Open SQL MODIFY has no WHERE clause
  //    and Open SQL DELETE only reaches one through `DELETE FROM`, so the
  //    narrow exclusion loses nothing and buys back both shapes.
  const where = /^\s*(?:LOOP\s+AT|DELETE(?!\s+FROM\b)|MODIFY)\b[^"]*?\bWHERE\b(.*)$/i.exec(code);
  if (where) found.push({ where: "internal-table WHERE operand", text: where[1] });

  return found;
}
