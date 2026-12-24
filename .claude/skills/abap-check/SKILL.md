---
name: abap-check
description: The catalogue of ABAP problems a green CI does not catch - abapGit round-trip and import failures (BOM, line endings, trailing whitespace, EOF newline, 255-character lines, metadata sidecars for CLAS and for DDLS/BDEF/TABL), activation errors abaplint does not model (class_constructor visibility, LOCAL FRIENDS, generic types on older releases, reserved table field names, RAP and CDS), extended-check (SLIN/ATC) traps, downport and transpiler traps, and runtime breakage that only shows on a real system. Use before finishing any change under src/, after editing a .clas.xml or any other metadata sidecar, when a pull into a system produced unexpected diffs, an import error or an activation error - and add the case here whenever a new one is found.
---

# What a green CI does not prove

> **Scope.** This skill is about ABAP that has to survive a real SAP system —
> it applies to framework code and to app code alike, and most of it applies to
> any repository shipped through abapGit. The *other* skill, `build-an-app`,
> is about writing an app **with** abap2UI5: the app class, the lifecycle, the
> view builder, binding, events. They compose — build with `build-an-app`,
> check with this one before you finish. The commands quoted below are this
> repository's; the rules behind them are not.

`npm run verify` proves the code parses, lints and runs under the transpiler.
Everything in this file is a way for that to be true while a real SAP system
still refuses the change — because the files come back different, because the
object does not even import, because the class pool does not activate, because
the extended check fires, or because the runtime behaves differently there than
under the transpiler.

**This is a growing catalogue.** Every entry is a defect that actually reached
`main` and was found by hand afterwards — several of them by a user, after a
pull. When you hit a new one, add it (see the last section) — the point is that
nobody has to discover it twice.

**Every numbered section below carries a `Gate:` line**, the same idea as the
`Linter:` lines in `ui5-check` — but the answer here is rarely "a linter rule".
Most of this is decided by a script in *this* repository, which means a
consumer running nothing but `npx @abap2ui5/linter` is **not** covered by it. The
line says which of the three it is, because that is the difference between a
defect that cannot reach `main` and one that cannot reach `main` *here*:

| | |
|---|---|
| **linter** | an `abap2ui5lint` rule — travels to every repository that runs it |
| **this repo** | a script under `.github/scripts/` — covers this tree only |
| **abaplint** | a rule in `abaplint.jsonc` — covers repositories that enable it |
| **open** | nothing decides it; the entry is a thing you have to know |

Run first, in this order:

```
npm run check           # abaplint (fast inner loop)
npm run check:abapgit   # the abapGit round trip - covers src/00 and src/99 too
npm run check:atc       # the extended-check traps a script can decide
npm run verify          # before any PR; includes all of the above
```

## Why the tooling here is blind to most of this

Four separate holes, worth knowing precisely:

- **abaplint parses ABAP, it does not model abapGit's file format.** The
  sidecar is only read for the few facts its rules name. Verified against
  abaplint 2.120.24 with 73 rules active and `check_syntax` live: a `.clas.xml`
  with the BOM stripped, the terminating newline removed, CRLF line endings
  throughout **and** a raw apostrophe in `<DESCRIPT>` — four defects at once —
  produces **zero** findings. One of the four has since been closed upstream:
  `xml_bom` (2.120.32) flags a sidecar without the BOM and quick-fixes it in.
  The other three still produce nothing — re-measured on 2.120.33 with the
  three remaining defects in one sidecar, using `xml_bom` itself as the second
  control probe.
- **abaplint's `global.files` is not all of `src/`.** It covers `src/00`
  (with `noIssues`), `src/01` and `src/02` — `src/99` is never read at all.
- **The transpiler ignores visibility.** Every ABAP member becomes a plain JS
  property, so `npm run unit` stays green on a class pool a real system rejects
  with a syntax error.
- **Every check here runs against one release.** abaplint's default target is
  v750 and the transpiler is a JS runtime. Neither is 7.02, neither is a 7.40
  or low-SP 7.50 system, and neither is ABAP Cloud — and a good half of this
  catalogue is code that is valid on one of those and rejected by another.

### Measuring one of these against abaplint — read this first

Every "abaplint does not catch X" claim in this file was measured, and the
measurement has one trap that makes every result meaningless:

> **An abaplint config with no `rules` block runs NO rules.** Not the defaults —
> none. A run over a deliberately broken file then prints
> `0 issue(s) found, 3 file(s) analyzed`, which looks exactly like a confirmed
> gap and is nothing of the kind.

Three of four claims measured this way in one sitting came back "gap", and one
of them was wrong: `local_testclass_consistency` covers `<WITH_UNIT_TESTS>` in
**both** directions and says so in plain words. It had simply not been switched
on.

So: **enable the rules explicitly, and run a control probe first.** Break
something abaplint certainly catches — an undefined variable is the cheapest —
and only trust a zero once you have seen a one:

```jsonc
{ "global": { "files": "/src/**/*.*" },
  "syntax": { "version": "v750", "errorNamespace": "^(Z|Y)" },
  "rules": { "check_syntax": true, /* …and the rule you are testing… */ } }
```

Two more things that silently void a result: an `errorNamespace` that does not
match your test class's name, and a `syntax.version` too old for the syntax you
wrote (`DATA(x) = …` on `v702` is a parser error that masks everything after
it).

**Verified gaps as of abaplint 2.120.24** — measured this way, control probe
passed, nothing abap2UI5-specific about any of them, and therefore candidates
to push upstream rather than to reimplement here. The BOM half of the third row
is the one that *was* pushed upstream: it is `xml_bom` since 2.120.32, and the
row records what is left.

| Case | Why it matters |
|---|---|
| `CLASS-METHODS class_constructor.` in a PRIVATE SECTION | ABAP requires the static constructor in the public section; the class pool does not activate. `constructor_visibility_public` sees only the instance constructor |
| a test class calling a PRIVATE member without `CLASS <global> DEFINITION LOCAL FRIENDS <ltcl>.` | same activation failure; it has reached users twice (`cadfb7ae`, #2146) |
| the `.clas.xml` byte format — line endings, terminating newline, `&apos;` (the BOM is `xml_bom` since 2.120.32, and on here) | abapGit re-serializes it differently on every pull, for everyone |
| `meth( )->*` under `syntax.version` v750 | dereferencing a call result is not accepted at 7.50; the system refuses the class — reached a user via a test class of `z2ui5_cl_ui5_srv_model` (#2722, section 2) |
| `INTO CORRESPONDING FIELDS OF TABLE @DATA(…)` under `syntax.version` v750 | 7.55 syntax; every older system refuses the class — reached a user via `abap2UI5/samples` app 348 (section 2) |
| a `VALUE` header default plus a per-row assignment of the same component | *"The component … was specified more than once"* — the system refuses the class; reached a user via `abap2UI5/samples-controls` app 241 (section 2) |
| a closing string literal followed straight by a name character — ``` `x`y ``` (`parser_error` since 2.120.52, and on here) | *"There must be a space or equivalent character … after …"* — the statement does not parse, so the class does not activate; reached a user via `abap2UI5/samples-controls` apps 136 and 588 (section 2) |

---

## 1. abapGit round trip — the file must come back byte-identical

Gated by `npm run check:abapgit`
(`.github/scripts/abapgit-format-gate.mjs`), over all of `src/`.

**Gate: this repo**, for the whole family — BOM, EOF newline, line endings,
tabs, `&apos;`, file names, sidecar pairing, `<CLSNAME>`, `<LANGU>`. Three of
them reach further: the 255-character line is **linter —
`source-line-too-long`** (an error on every app class it checks),
`<WITH_UNIT_TESTS>` plus `<CLSNAME>` are **abaplint —
`local_testclass_consistency`, `xml_consistency`** (measured, both directions),
and the BOM on an object's sidecar is **abaplint — `xml_bom`**, new in
2.120.32 and on here in `abaplint.jsonc`, in the three target configs and in
the autofix config, where its quick fix inserts the BOM rather than reporting
it. Trailing whitespace is **abaplint — `whitespace_end`**, per repository and
not everywhere; see below. Everything else in the table is this repository's
script and nothing else — and a consumer repository that has not turned
`xml_bom` on can still ship a BOM-less sidecar with a green CI. The EOF
newline is **abaplint — `final_newline`** too (abaplint/abaplint#4412), on in
`abaplint.jsonc` since the 2.120.75 pin, next to `check:abapgit`.

abapGit writes every file one specific way. Write it another way and it
differs from what the system serializes back — permanently, on every pull, for
everyone.

| Rule | What abapGit does | Where it bit us |
|---|---|---|
| `bom` | `.xml` starts with the UTF-8 BOM `EF BB BF`; `.abap` never does | `8e272492`, `54bce5b6` — both titled "fix abapgit diffs", both a `.clas.xml` written without the BOM. Again in `abap2UI5/samples` `bc1f3d2` across 15 sidecars at once. The first half is **abaplint — `xml_bom`** now (one XML per object, `getXMLFile( )`, with a quick fix); the second half — a `.abap` file that carries a BOM — has no rule anywhere and stays this script's |
| `eof` | exactly one terminating `\n`, no blank line after it | `c7185c38` — `z2ui5_if_action.intf.xml` ended with `\ No newline at end of file` |
| `crlf` | LF only, everywhere | `.gitattributes` used to normalize this and was deleted in `b62ea07`; the gate is what enforces it now |
| `tab` | no tabs — the ABAP editor expands them, so the pulled source is not this file | — |
| `apos` | XML goes through the ABAP iXML renderer, which escapes the apostrophe as `&apos;` | `abap2UI5/samples` `702813e` "fix abapgit" — nine `.clas.xml` carried a raw `'` in `<DESCRIPT>` and came back changed on the next pull |
| `filename` | lower case; abapGit derives the object name from it | — |
| `sidecar` | every `*.clas.abap` / `*.intf.abap` has its `.xml`, and every `.xml` has its source. Metadata without source creates an empty object; source without metadata is not imported at all. The class-pool includes (`.testclasses`, `.locals_def`, `.locals_imp`, `.macros`) have no sidecar of their own | — |
| `package` | every folder under `src/` has a `package.devc.xml` — it *is* the package | — |
| `clsname` | `<CLSNAME>` equals the file name, upper-cased | — |
| `langu` | `<LANGU>` equals `<MASTER_LANGUAGE>` from `.abapgit.xml` (`E`). An object created while logged on in another language serializes with that language and diffs against every other developer | — |
| `unit-tests` | `<WITH_UNIT_TESTS>X</WITH_UNIT_TESTS>` exactly when a `.testclasses.abap` exists. **Also owned by abaplint's `local_testclass_consistency`, in both directions** — so in a repository that enables that rule this one is belt and braces, not the only gate | `d5eaaa79` "fix unit test metadata" — `z2ui5_cl_util_range` had the test include and not the flag |

### The size limits — where the *import* fails, not the diff

Both of these are ABAP limits, both were hit by generated code, and both fail
in the same nasty way: abapGit reports the error for that object and **carries
on**, so what stays behind in the system is an empty class stub. The tree looks
imported; the app is gone.

- **255 characters per source line.** Longer and the import dies with
  *"Literals across more than one line are not allowed"*.
  `abap2UI5/samples#669` (`8c8a04e`): a merged reorganization carried such
  lines, and it left `z2ui5_cl_demo_app_038` and `_378` as empty stubs and
  reverted a catalog class to an older state. Split long literals into `&&`
  chunks. Gated by `check:abapgit` (`linelen`), and by abaplint's `line_length`
  (length 255) everywhere but the mirrors `src/00/01` and `src/00/02`.
  For scale: the longest line in `src/` today is 253.

  **Also gated outside this repository now**, which is what the samples case
  argues for: the abap2UI5 linter reports it as **`source-line-too-long`** (an
  error) on every app class it checks, so a consumer repo that runs nothing but
  `npx @abap2ui5/linter` is covered too. Note what that does *not* replace — the
  linter reads app classes and views, not `.clas.xml` sidecars or `src/00` and
  `src/99`, so `check:abapgit` remains this repository's gate for the rest of
  the round-trip family.
- **Maximum statement length.** A single `result = VALUE #( … )` with a few
  hundred rows exceeds it. **Gate: none, and a character count is not one** —
  written against the linter on 2026-08-30, measured, and deleted. A view
  builder CHAIN is one statement by construction, so on the samples-controls
  corpus the median over-limit statement was 23,000 characters and the longest
  253,000, across 156 ports that all import fine. Length does not discriminate;
  do not re-propose the rule without a threshold somebody has measured. `abap2UI5/samples-controls#38` (`ee28671`): the
  246-row catalog constructor of the overview app could not be imported at
  all. Split it — the second statement appends with `VALUE #( BASE result )`.
  No script decides this one; it is a character count over a whole statement
  and the threshold is not documented as a fixed number.

  **One shape of it is gated: the `&&` chain.** A statement that joins more
  than 90 operands with `&&` is a `check:abapgit` finding (`operands`) — 82
  are measured to import on 7.02, 311 and up are refused by the class
  scanner (#2947, #3074, both generated text classes). Close the chain and
  continue with `result = result && …`. The rule counts operands, not
  characters, so a view builder chain is not touched by it.

  The same PR carries the second lesson: the file was **generated**, the split
  was first made by hand, and the next `npm run overview` would have restored
  the over-length statement. **Fix the generator, then regenerate** — see
  section 6.

### Object types other than CLAS and INTF

**The metadata node name is the serializer's, and it is not guessable.** Each
abapGit serializer reads exactly one node, named after the internal structure
it fills. Write a plausible-looking node instead and it is silently *ignored* —
the object arrives with empty metadata and the import fails with a message that
usually points somewhere else:

- `abap2UI5/samples-stack` `92cb8a4` — the `.ddls.xml` files carried
  `<DD02BQ><STRUCOBJN>`; the DDLS serializer reads `<DDLS>` with `DDLNAME`,
  `DDLANGUAGE`, `DDTEXT` and `SOURCE_TYPE` (`W` for a CDS view entity). With
  the wrong node the name and description stayed empty and the import failed
  with *"Entity name and name of DDL source are not identical"* and
  *"Object description is missing"*.
- `abap2UI5/samples-stack` `0a0aba6` — the `.bdef.xml` files carried `<MAIN>`;
  the BDEF serializer reads `<BDEF>` (the `METADATA` substructure of
  `CL_BLUE_SOURCE_OBJECT_DATA=>TY_OBJECT_DATA`). Same silent-ignore, and
  because the behavior definitions share their names with the CDS entities the
  error *looked* like a DDLS problem. The follow-up *"Error updating where-used
  list for CLAS …"* was downstream: classes using EML cannot compile while the
  BDEF is missing.

**Rule: never hand-author a metadata sidecar for an object type you have not
exported from a real system.** Create the object once, let abapGit serialize
it, and commit that. This is the same rule as "never hand-edit a `.clas.xml`"
below, one step earlier.

**The same rule, one field at a time: a TABL field's `INTTYPE`.**
`abap2UI5-addons/admin-cockpit` wrote its table sidecars by hand and gave
every `INT4` field `<INTTYPE>I</INTTYPE>`. The tables activated, but a
user's pull (2026-10-06) listed every table with an `INT4` field as changed:
the system serializes `INT4` as `<INTTYPE>X</INTTYPE>`. That was 27 fields in
4 tables, fixed in abap2UI5-addons/admin-cockpit#6. Real exports agree:
`abap-cloud-gui/tools/report2ui5/test/ddic/spfli.tabl.xml` has `X` as well.
The pairs confirmed so far are `CHAR` → `C` (with `INTLEN` = 2 × `LENG`),
`INT4` → `X`, `DEC` → `P`, `STRG` → `g`. Copy a field from an exported table
of the same type rather than spelling it out. **Gate: abaplint —
`xml_consistency`**, from 2.120.73 on (pinned here since 2026-10-10):
abaplint/abaplint#4390 (merged 2026-10-09) makes it compare `INTTYPE` with
`DATATYPE` for the confirmed pairs. Measured with that change, it finds
exactly the 27 fields on the pre-fix cockpit and nothing in 114 exported
tables.

### Two round-trip rules no gate can decide

- **Never hand-edit a `.clas.xml` / `.intf.xml` to tidy it.** It is a
  serialization, not a config file. Element order, indentation and which
  optional elements are present all come from the serializer; "cleaning it up"
  creates exactly the diff this section exists to prevent. If a sidecar looks
  wrong, fix the object in a system and commit what abapGit writes.
- **`<DESCRIPTIONS>` follows the components.** A class whose methods and
  attributes carry short texts in the system serializes them as `<SEOCOMPOTX>`
  entries. `b088c8a` ("fix xml") had to add 2 272 lines of them to
  `z2ui5_cl_xml_view.clas.xml` in one go, because the block had been missing
  while the class kept growing. Add a component to a class whose sidecar has a
  `DESCRIPTIONS` block and the block is now incomplete; delete one and its
  entry is stale. The gate cannot know which components have a description in
  the system — you have to look.

### Trailing whitespace — owned by a rule that is not in every repository

The ABAP editor strips a trailing blank when it saves, so a line that ends in
one comes back different on the next pull — the same defect as the rest of
this section, and the one most likely to be *written* here, because reflowing
a chain or a string template leaves blanks behind that no diff view shows.

It is not in the abapGit gate: in **this** repository abaplint's
`whitespace_end` already owns it for `src/01` and `src/02`, and the historical
blanks in mirrored `src/00` and frozen `src/99` are not ours to fix.

**That rule is per repository, and it is not everywhere.** `abap2UI5/samples`
had no `whitespace_end` in its `abaplint.jsonc` at all: the port of the corpus
to `z2ui5_cl_ui5_view_builder` (`#752`) left a trailing blank on seven lines in
seven app classes, all four CI workflows stayed green, and a maintainer had to
find and push them by hand — `b7edbc6` "fix abaplint diffs". The rule is
enabled there now, so that specific hole is closed.

So, before you finish in **any** repository: if its abaplint config does not
list `whitespace_end`, the check is yours.

```
grep -rnP '[ \t]+$' --include='*.abap' --include='*.xml' src/ && echo "trailing whitespace"
```

(`grep -E '[ \t]+$'` does **not** work — in a POSIX bracket expression `\t` is
a backslash and a `t`, so it matches every line ending in `t`, which is why a
scan can come back full of hits and still have found nothing. Use `-P`.) Strip
what it finds with `sed -i 's/[[:space:]]\+$//'` and add `whitespace_end` to that
repository's abaplint config in the same pull request once the tree is clean.
That is what turns one fix into the last one.

### A BSP page loses the blanks at the end of its lines

The same loss one object type further, and this one changes what the code
DOES. A BSP page (the `<bsp>.wapa.<page>` files of an addon's own controls, or
the frontend of `src/03/02`) is stored on the system as lines of 255
characters, and abapGit writes them back space-padded to 255
(`tools/bsp/lib/page.mjs`). A blank at the end of a source line is therefore
indistinguishable from the padding, and the system serves the page without
it. Harmless between two statements; not inside a JavaScript template
literal or a multi-line string, where the blank before the line break is part
of the value - and is gone on the system. Found in abap2UI5-addons/test
(pull request 1, 2026-11): a template literal of a custom control changed on
the way in. abap2UI5/mcp-server's dev backend serves WAPA files the same way
since then (`bspBody`), so the local run shows what the system will.

Before a page goes into a BSP:

```
grep -rnP ' +$' app/webapp && echo "a blank at the end of a line - gone on the system"
```

**Linter:** not this file's - `@abap2ui5/bsp check` (`tools/bsp/lib/check.mjs`)
is the place for a rule that refuses a page line ending in a blank; today it
checks line length and parse only.

### Two diffs on every pull that no rule sees (2026-12-09)

Two pulls of the same day showed a diff that came back on every pull,
both with the content of the file right:

- **The indentation of one XML line.** abap-util/abap-pdf#12:
  `       </VSEOCLASS>` (seven blanks) in two `.clas.xml`, where abapGit
  writes three. `xml_consistency` parses the XML and compares content, so it
  is silent; abapGit compares bytes.
- **A shorttext synchronized that says something else than `<DESCRIPT>`.**
  abap2UI5-addons/app-basis-tools#40: a rename rewrote the `<DESCRIPT>` of
  every class, one class kept the old text in
  `"! <p class="shorttext synchronized">` on its first line. Activation
  writes that shorttext into the description, so the system always ends up
  with the old text and abapGit shows the XML as changed. A scan of seven
  repositories found one more (abap2UI5-addons/ui-toolkit#63). Change both,
  or neither.

Measured against abaplint 2.120.139 with every rule on: no finding for
either. `check:abapgit` decides neither here either - abap2UI5 writes no
shorttext synchronized and its sidecars are generated. The second is covered
by `xml_consistency` from the abaplint release after v2.120.143 on
(abaplint/abaplint#5061, merged 2026-12-11). The first is the rule
`xml_indentation` from the abaplint release after v2.120.145 on
(abaplint/abaplint#5107, merged 2026-12-13).

## 2. Activation — compiles here, syntax error there

**Gate: this repo**, and it is the section with the widest hole. The private
`class_constructor` is `check:abapgit` — and, since 2026-08-30, `abap2ui5lint`'s
`class-constructor-visibility` as well, which is what carries it to a consumer
whose only gate is `npx @abap2ui5/linter`. `LOCAL FRIENDS` is abaplint's
`check_syntax` for methods, attributes, constants and class-data (measured
on 2.120.125, 2026-11-29) and for `TYPES` (2.120.139, measured 2026-12-14),
and `ALIASES` - including `CALL METHOD` - since 2.120.148 (abaplint/abaplint#5126,
#5163). The script `check_visibility` that decided what abaplint did not was
narrowed step by step and removed on 2026-12-18; it needed the test class and
the main class read together, which the linter does not do. Against 2.120.24 neither was an abaplint finding, which is
why both went on the upstream shortlist rather than into the linter. Generic types on older releases are **abaplint —
`downport`, `fully_type_itabs`, `cloud_types`** where a repository enables
them; the app-template core does, the sample repositories do not yet.

Measured again 2026-09-19 on abaplint **2.120.52** (`check_syntax` on, an
isolated class per shape): both class-pool traps are upstream findings now —
a `CLASS-METHODS class_constructor.` in a `PRIVATE SECTION` is *"CLASS_CONSTRUCTOR
must be declared in the public section"*, and a test class calling a
PROTECTED method of the global class without `LOCAL FRIENDS` is *"Method … is
protected and cannot be accessed"*. So the upstream shortlist entry above is
closed for methods and attributes, and since 2.120.139 for a private or
protected `TYPES` too (abaplint/abaplint#4990); a private or protected `ALIASES` follows from
abaplint/abaplint#5126 (2.120.147) and, written as `CALL METHOD ref->name`,
from #5163 (2.120.148, this repository's pin since 2026-12-18; measured at
v750 and v702 with friends, subclasses and test classes). The two
visibility scripts had nothing left to decide and were removed. What is still nobody's upstream is in the `**Backlog:**`
lines below — each names an item under `backlog/items/`, written to be filed
against abaplint, since a rule about ABAP as a language belongs there and not
in the abap2UI5 linter (which keeps the abap2UI5-specific checks).

### The class pool

| Trap | Rule |
|---|---|
| **`class_constructor` must be in the PUBLIC SECTION** | ABAP requires it; the class pool does not activate otherwise. abaplint's `constructor_visibility_public` only looks at the instance `constructor` — verified: a `CLASS-METHODS class_constructor.` in a `PRIVATE SECTION` produces no finding. This is why `z2ui5_cl_ui5_srv_message` fills `ct_box_type` lazily in `box_resolve( )` instead of in a static constructor (#2547) — see the comment on the attribute. Gated by `check:abapgit`, and by `abap2ui5lint`'s `class-constructor-visibility` |
| **`CREATE DATA … TYPE HANDLE` takes a data object, not a method call** | `CREATE DATA lr TYPE HANDLE cl_abap_structdescr=>create( lt_comp ).` is "No method can be specified in the current position" on a system - the operand has to be a variable holding the descriptor. abaplint parses the call as an expression and the transpiler runs it, so a test class shipped this way through every gate and a user's system reported it (2026-09-02, `ltcl_app_shapes` in `z2ui5_cl_ui5_srv_model`). Gated by abaplint — `parser_error`, from 2.120.65 on (abaplint/abaplint#4356): the operand is a plain data object in the `CREATE DATA` grammar. `check:atc` (`handle_call`, a `TYPE HANDLE` operand with a `(` in it) decided it until 2026-11-29 and is gone - measured on 2.120.125 against `abaplint.jsonc` and `abap_service.jsonc` |
| **`->*` needs a data reference variable in front of it** | `result = row_ref( iv_name )->*.` is a syntax error on 7.50 - the dereferencing operator takes a reference variable, not the result of a functional method call or a constructor expression; hoist the reference into its own variable and dereference that. abaplint parses the chain at `syntax.version` v750 and the transpiler runs it, so the line was green through every gate here and a user on SAP_ABA 750 SP33 reported it (#2722, `ltcl_00_base~row` in `z2ui5_cl_ui5_srv_model` - the same test class `handle_call` came from). Measured on a 7.58 system (2026-10-03): `get_ref( )->*` and `CAST ty( … )->*` are fine there, `NEW ty( … )->*` is a syntax error even there. Gated by abaplint, from 2.120.66 on (abaplint/abaplint#4361): a `->*` directly after a method call is a `parser_error` below v756, and from 2.120.68 on (abaplint/abaplint#4371) `check_syntax` reports `NEW ty( … )->*` in every release. `check:atc` (`deref_call`, a `)` directly in front of a `->*`) decided it until 2026-11-29 and is gone - measured on 2.120.125: a call, `REF #( … )->*` and `NEW ty( … )->*` are all reported at v750, `CAST ty( … )->*` is not (fine on the 7.58 above) |
| **`setup( )` / `teardown( )` cannot be called directly** | *The special method "TEARDOWN" cannot be called directly.* Two test classes in abap2UI5-addons/abap-cloud-gui had `setup( )` call `teardown( )` to clear their table rows first. A 7.58 SYNTAX_CHECK refused both (2026-10-04, fixed in abap2UI5-addons/abap-cloud-gui#9). The same holds for `class_setup` / `class_teardown`. Put the shared code into a method of its own and call that from both. Upstream from abaplint 2.120.68 on (abaplint/abaplint#4372): `check_syntax` reports the call in a `FOR TESTING` class, with or without `me->`, through the class name and as `CALL METHOD` |
| **`super->` calls only the method it stands in** | *SUPER-> can only be used to call the previous implementation of the same method.* `z2ui5_cl_rap_worklist->load_data` called `super->get_where_clause( )` to get the WHERE without its own redefinition of that method (2026-10-04, 7.58, fixed in abap2UI5-addons/rap-ext#19). Give the superclass a second, non-redefined method that returns the base value, and call that instead. Upstream from abaplint 2.120.68 on (abaplint/abaplint#4368): `check_syntax` reports it, also in a method that is no redefinition, while an alias of the same method stays allowed |
| **A test class touching PRIVATE/PROTECTED members needs `CLASS <global> DEFINITION LOCAL FRIENDS <ltcl>.`** | Same failure mode, and it reaches users: `ltcl_rtti` got to `main` without it and had to be repaired (`cadfb7ae`), and #2146 is a user reporting a shipped test class that calls the PROTECTED `request_json_to_abap`. The transpiler makes every member a plain JS property, so `npm run unit` is green on a class pool the system rejects. Gated by abaplint — `check_syntax` (methods, attributes, constants, class-data; measured on 2.120.125 - and `TYPES` since 2.120.139, measured 2026-12-14) and `ALIASES` since 2.120.148 (#5126, #5163); the script `check_visibility` was removed on 2026-12-18 |
| **A PRIVATE/PROTECTED member is out of reach for every OTHER class** | *Field "MV_SESSION_STICKY" is unknown* — four times on a user's system (2026-09-23): the attribute sat in the PRIVATE SECTION of `z2ui5_cl_ui5_handler` while `z2ui5_cl_ui5_http_handler` wrote it, `z2ui5_cl_ui5_action` read it and the action's test class set it. abaplint's `check_syntax` did not check attribute visibility then and the transpiler makes every member a JS property, so `npm run check`, `npm run unit` and every gate were green; the old `check_visibility` script only compared a test class with its OWN class under test. Make the member PUBLIC (`READ-ONLY` where only the owner writes it) — `LOCAL FRIENDS` is no fix here, it only reaches local classes of the owner's own pool. Gated by abaplint, from 2.120.67 on (abaplint/abaplint#4362): `check_syntax` reports a PRIVATE/PROTECTED method, attribute or constant of another class, friends and subclasses honoured (measured on 2.120.125). `TYPES` it reports since 2.120.139 (measured 2026-12-14). `ALIASES` it reports since 2.120.148 (abaplint/abaplint#5126, #5163), also in `CALL METHOD`; the script `check:members` that kept them was removed on 2026-12-18 |
| **A local type of the class pool types only the PRIVATE SECTION** | The types, classes and interfaces of `<class>.clas.locals_def.abap` (CCDEF) are read before the global class, but only its PRIVATE SECTION may use them - a PUBLIC or PROTECTED attribute, parameter or type built on one is a syntax error on the system. abaplint 2.120.75 resolves the type and reports nothing (measured 2026-10-24, v750 and ABAP Cloud), and the transpiled unit run is green. abap-cloud-gui's report2cloud met it with the globals of a report typed with its local classes - it makes them private attributes (`planLocalTypes( )`). Move the type into the public section of the global class, or the component into its PRIVATE SECTION. Upstream from abaplint 2.120.108 on (abaplint/abaplint#4572): `check_syntax` reports a type, class or interface of the class pool's locals in the PUBLIC or PROTECTED SECTION |



### Generic types on older releases — the recurring one

This class of defect has now bitten three times, twice reported by users after
a pull, and it is the single most likely thing to break a system that is not on
the newest release. abaplint's default target accepts all of it; at `syntax.version`
v750 or v702, `check_syntax` reports the first shape (below v756), and from
2.120.72 on (abaplint/abaplint#4403, pinned here) the other two as well.

- **A generic `REF TO data` cannot be dereferenced inline.** `lr_ref->*` in an
  expression, and `ASSIGN COMPONENT … OF STRUCTURE mr_data->*`, both fail with
  *"A generic reference cannot be dereferenced (->) in the current statement"*.
  Reported on SAP_ABA 750 SP22 (#1922) and before that on another low release
  (#1856) — fixed in `a16e2465` (#1923) and `75bf5515` (#1857). **Assign it to
  a field symbol first**, then work on the field symbol:
  ```abap
  ASSIGN lr_ref->* TO FIELD-SYMBOL(<val>).
  ASSIGN COMPONENT lv_name OF STRUCTURE <val> TO FIELD-SYMBOL(<comp>).
  ```
  abaplint reported this only as a source. From 2.120.67 on
  (abaplint/abaplint#4364) `check_syntax` also reports it as a target
  below v756: `CLEAR lr->*`, `IMPORTING ev = lr->*`, `lr->* = …`.
- **The dynamic component selector needs a reference variable, not `TYPE any`.**
  `ASSIGN val->(lv_name) TO …` where `val` is `TYPE any` is rejected on NW 7.52
  and 7.02 with *"VAL is not a reference variable"* (#2409). Cast once —
  `DATA(lx) = CAST cx_root( val ).` — and address `lx->(lv_name)`.
  `check_syntax` reports it below v756 from 2.120.72 on.
- **`CORRESPONDING #( <generic> )` is not available.** Same commit
  (`a16e2465`): use `CLEAR` + `MOVE-CORRESPONDING`. `check_syntax` reports
  a generic target below v756 from 2.120.72 on. abaplint's
  `prefer_corresponding` rule had to be switched off for the low-release config
  because it recommends the construct that does not compile there.

### VALUE constructor — a header default plus a per-row value is a syntax error

- **A component assigned before the first line spec cannot be assigned again
  inside a line.** `VALUE #( selectable = abap_true ( … ) ( … selectable =
  abap_false ) )` is refused by the system's syntax check with *"The component
  "SELECTABLE" was specified more than once."* — the header assignment is a
  default for ALL following lines, not an overridable one. Found by a user
  running Code Inspector variant SYNTAX_CHECK over a pulled
  `abap2UI5/samples-controls` main (2026-08-17): `z2ui5_cl_smpc_app_241`'s
  `model_init` carried it. Write the value per row instead — or close the
  header's scope with a second group, since the default only binds to the
  lines *after* it. abaplint 2.120.24 accepts the construct without a finding
  (`check_syntax` on, control probe fired) — its VALUE grammar does not model
  the one-assignment rule. **Gate: `abap2ui5lint`** —
  `value-header-default-reassigned` (2026-08-30), which follows the
  `source-line-too-long` precedent: for a consumer whose only gate is
  `npx @abap2ui5/linter`, a class that does not activate is the most severe thing
  this tool can find. Measured again 2026-09-19 on abaplint **2.120.52**:
  `check_syntax` reports the row's second assignment as *"Duplicate field
  assignment"*, so on that pin the construct no longer reaches `main` through
  abaplint either, and the linter rule is a duplicate for such repositories.

### A literal that ends where the next token begins

- **A closing string literal needs a separator after it.**
  ``arg = `${$parameters>/expanded}`s_ctrl = VALUE #( … )`` is refused by the
  system's syntax check with *"There must be a space or equivalent character
  (":", ",", ".") after `${$parameters>/expanded}`"*, and — because the
  statement never parses — a second error on the same method, *"The statement
  "ENDMETHOD" is missing."* Found by a user running Code Inspector variant
  SYNTAX_CHECK over a pulled `abap2UI5/samples-controls` main (2026-09-13),
  same route as the `VALUE` header case above: two `_event( )` wires,
  `z2ui5_cl_smpc_app_136`'s `toggle` and `z2ui5_cl_smpc_app_588`'s
  `beforeNavigate`, had lost the blank between the `arg` literal and `s_ctrl`.
  **abaplint 2.120.38 accepts it** — control probe fired, config in the
  measurement recipe above: its lexer ends a literal at the closing delimiter
  and starts the next token right there, where the kernel wants a separator.
  The same hole covered `'x'`, `` `x` `` and `|x|` alike. Nothing here was
  abap2UI5-specific, so it went upstream rather than being reimplemented:
  abaplint/abaplint#4289 (2026-09-14), closed in the lexer by #4292. **Gate:
  `parser_error` since 2.120.52** — measured on that version, all three
  delimiter forms are reported where 2.120.38 found zero issues in the same
  isolated project, and app 136's pre-fix line fires again the moment it is put
  back. Every abaplint config in these repositories runs `parser_error: true`,
  so the stopgap `pattern-lint` rule `literal-no-separator` (2026-09-13 to
  2026-09-16) came back out. It never had anything to exempt: the one suffix
  form ABAP has after a literal, the text symbol `'text'(001)`, opens a
  parenthesis, not a name character — and upstream is equally silent on a
  doubled delimiter, a comment, an escaped `\|` inside a template, a literal
  followed by a symbol, and a template spanning lines. One correction to the
  issue's own exclusion list: ``` `x`&&`y` ``` IS reported, rightly — ABAP wants
  blanks around `&&` just as it does around `=`.

### A LOOP over a secondary key wants a WHERE the key can optimize

- **`USING KEY <secondary> WHERE a = 1 OR b = 2` is a syntax error.** A LOOP
  that names a secondary key reads through it, so the key components have to
  be compared with `=` and joined to the rest by AND; an OR at the top of the
  condition leaves nothing every row must meet. Found in review of
  abaplint/transpiler#1929 (2026-09-30): the PR's unit test carried exactly
  this LOOP, passed every check the transpiler runs, and the maintainer's
  real system refused it, twice. Measured on a system (2026-10-01):
  `a = 1 AND ( b = 2 OR b = 0 )` runs. A dynamic key name, `USING KEY (name)`,
  runs with the OR and loops every matching row, which is what the test now
  uses. A dynamic `WHERE (cond)` with the OR is a runtime error that no
  `CATCH cx_root` catches. **abaplint 2.120.64 accepts the static form**
  (`check_syntax` on, control `USING KEY nokey` fired): its LOOP syntax
  resolves the key and checks `IS INITIAL` before 7.40 SP02, and does not read
  how the condition combines the key components. Not abap2UI5-specific, so it
  went upstream: abaplint/abaplint#4353 (merged 2026-10-02) reports a
  top-level OR under a statically named secondary key in `check_syntax`, from
  the release after 2.120.64 on. An OR in parentheses, a dynamic key name and
  `primary_key` stay unreported there, as measured.

### A function call in front of IS INITIAL

- **`IF condense( lv ) IS INITIAL.` is a syntax error, also on 7.58:**
  *"Unexpected operator "IS"."* abap2UI5#2767 first met it on 7.02/7.31
  through the downport, which made it look like an old-release limit. A 7.58
  system refuses it just as well (measured 2026-10-03), and a Code Inspector
  SYNTAX_CHECK found it in two more classes on that system (2026-10-04).
  abaplint accepted it at every syntax version; from 2.120.71 on
  (abaplint/abaplint#4378) `check_syntax` reports a built-in function with a
  character-like result before `IS INITIAL`. Compare instead:
  `IF condense( lv ) = ``.`, `IF lines( lt ) = 0.`. A **functional method
  call** in the same position is fine: `IF upd_mode_text( ) IS NOT INITIAL`
  and `IF session_command_text( lv_cmd ) IS NOT INITIAL` in
  abap2UI5-addons/sapgui went through the same run without a finding, so
  the restriction is about built-in functions. Constructor and table
  expressions there are not measured yet. More sites from the same run,
  since fixed: two in sapgui (abap2UI5-addons/sapgui#8) and one in rap-ext
  (abap2UI5-addons/rap-ext#19).

### A table expression as the target of INSERT ... INTO TABLE

- **`INSERT x INTO TABLE itab[ 1 ]-comp.` is a syntax error on a current
  release, not only through the downport.** abap2UI5/samples-controls#311
  wrote it in three sample classes, assuming only 7.02 objected; after a
  pull into an 8.16 system all three failed: *"ITAB[ is not a field name."*
  with a literal index, *"Invalid syntax for an association."* with a
  computed one (`itab[ index + 1 ]-comp`). abap2UI5/samples-controls#312
  went back to `ASSIGN itab[ i ] TO <row>.` then
  `INSERT ... INTO TABLE <row>-comp.` - with a declared field symbol and an
  `UNASSIGN` before each `ASSIGN` inside a loop, since a failed `ASSIGN`
  keeps the previous row. abaplint reports the same target for `APPEND`
  (*"APPEND, table expression not allowed in target"*), and for `INSERT`
  since abaplint/abaplint#4971; `COLLECT`, `SORT`, `DELETE ... WHERE` and `MODIFY TABLE` on
  `itab[ ]-comp` are accepted too and not measured on a system yet. A
  writable expression stays fine: `itab[ 1 ]-comp = ...`,
  `CLEAR itab[ 1 ]-comp`.

### Release-gated ABAP SQL — the syntax version switch does not gate it

- **`INTO CORRESPONDING FIELDS OF TABLE @DATA(…)` is 7.55 syntax.** Below that
  release the system refuses the class with *"Inline data declarations cannot
  be used together with INTO CORRESPONDING additions"*, plus one follow-up
  *"Field … is unknown"* for every later read of the never-declared table —
  three errors whose cause is the first one. Found by a user pulling
  `abap2UI5/samples` main (2026-08-17): `z2ui5_cl_smp_app_348` carried it in
  both of its SELECTs; fixed by declaring the tables with
  `DATA … TYPE STANDARD TABLE OF … WITH EMPTY KEY` and selecting
  `INTO CORRESPONDING FIELDS OF TABLE @lt_…` (samples `0d082a3`). abaplint
  stays green because its SELECT grammar puts no version gate on the inline
  declaration — measured on 2.120.24 with `check_syntax` and `downport` on at
  `syntax.version` v750: zero findings, control probe fired. Plain
  `INTO TABLE @DATA(…)` is fine from 7.40 on; it is only the combination with
  `CORRESPONDING` that is late. **Gate: `abap2ui5lint`** —
  `into-corresponding-inline-decl` (2026-08-30). Upstream from abaplint
  2.120.65 on (abaplint/abaplint#4354): `check_syntax` reports the inline
  declaration below 7.55. The linter keeps its rule for projects that pin an
  older abaplint.

### RAP and CDS (`abap2UI5/samples-stack`)

The RAP objects activate, or do not, for reasons abaplint has no model of at
all — it cannot even parse some of the syntax (section 6).

- **A behavior pool needs `FOR BEHAVIOR OF`.** Without it the class is an
  ordinary `ABSTRACT FINAL` class that happens to contain a subclass of
  `cl_abap_behavior_handler`; it activates cleanly, RAP finds no handler, and
  **every** EML statement dumps on the first thing it asks for —
  `CX_RAP_HANDLER_NOT_IMPLEMENTED, Method: GLOBAL_AUTHORIZATION`, wrapped in
  `CX_SADL_DUMP_APPL_MODEL_ERROR`. The authorization check runs before every
  operation, which is why create, delete and data generation all failed
  identically while the apps themselves ran. `de43a84`.
- **`@Semantics.currencyCode: true` is DDIC-CDS only.** In a view entity it
  fails activation with *"Annotation Semantics.currencyCode is not allowed in
  view entities"*. A `CUKY` field derives the marker by itself, and the
  `@Semantics.amount.currencyCode` references are what establish the currency
  reference. `f07cba4`.
- **A draft table mirrors the CDS element names, not the persistent table's
  field names.** The BDEF `mapping` applies to the persistent table only, so
  the draft table is checked against the entity directly and every snake_case
  field is an error, starting with *"must have a key field 'TRAVELUUID' in
  position 2"*. `af1a928`. The draft-admin include additionally needs
  `<GROUPNAME>%ADMIN</GROUPNAME>` (`7459f39`).

### A table field must not be an SQL reserved word

`abap2UI5-addons/admin-cockpit` shipped three tables with a key field `DAY`,
one of them with `HOUR` as well. A user's pull (2026-10-06) refused all
three: *"DAY is a reserved word (choose another field name)"*, the same for
`HOUR`, then *"Table Z2UI5_T_CK_AGG could not be activated"*, and the same for
`Z2UI5_T_CK_LOG` and `Z2UI5_T_CK_USR`. Every class that reads them failed
with them. The dictionary checks each field name against the DDIC table
`TRESE` (the reserved words of every supported database). abaplint was green:
its `xml_consistency` has a short list of *confirmed* names only (`ZONE`,
`HANDLER`, `SECTION`, `PARAMETER`, abaplint/abaplint#4331). `TRESE` also holds
names a system allows as fields (`TEXT`, `LENGTH`), so the list cannot simply
be `TRESE`. The fix renamed the columns to `UTC_DAY` and `UTC_HOUR`.

- **Prefix a field that names a date part, a unit or an SQL keyword** —
  `UTC_DAY`, not `DAY`. A prefixed name is never in `TRESE`.
- **Rename the internal types that mirror the columns, too.** A `SELECT …
  INTO CORRESPONDING FIELDS` into a structure that still says `day` stays
  green in abaplint and in the transpiler and leaves the component empty.
  An alias (`utc_day AS day`) would put the reserved word back into the SQL.

**Gate: abaplint — `xml_consistency`**, once `DAY` and `HOUR` are in its list
(abaplint/abaplint#4388, open). Every
other reserved word stays **open** until a system confirms it. Add it to that
list when one does.

### A database work area must be as long as the table line

`z2ui5_cl_cockpit_setup` (abap2UI5-addons/admin-cockpit) wrote its settings
table from a local type:

```abap
TYPES: BEGIN OF ty_s_row,
         name  TYPE c LENGTH 30,
         value TYPE c LENGTH 255,
       END OF ty_s_row.
DATA(ls_row) = VALUE ty_s_row( name = name value = value ).
MODIFY z2ui5_t_ck_set FROM @ls_row.    " MANDT, NAME, VALUE
```

A user's pull (2026-10-06) did not activate the class: *"The work area
"LS_ROW" is not long enough."*, twice. `INSERT`, `UPDATE` and `MODIFY dbtab
FROM wa` take the work area as the table line. It must be at least as long,
**client field included**, even though the client is filled in
automatically. A structure with only the non-client columns is too short.
Type the row as the table (`VALUE z2ui5_t_ck_set( … )`), fixed in
abap2UI5-addons/admin-cockpit#6. abaplint 2.120.64 with `check_syntax` on
is green on the broken class, and so is the transpiled unit run.

This one took abap2UI5 down with it. The class was a dependency of the
cockpit's roundtrip monitor, so every abap2UI5 request dumped with
*"Syntax error in program Z2UI5_CL_COCKPIT_SETUP"* (section 5).

**Gate: abaplint — `check_syntax`**, from 2.120.73 on (pinned here since
2026-10-10): abaplint/abaplint#4389 (merged 2026-10-09) makes it report *"The
work area ... is not long enough for table ..."*.
Measured with that change on the pre-fix cockpit, it finds exactly the two
statements the system named, and nothing in abap2UI5.

### A parameter called `default` is read as an addition

`abap2UI5-addons/admin-cockpit` shipped this private method in
`z2ui5_cl_cockpit_setup`:

```abap
CLASS-METHODS to_int
  IMPORTING
    val           TYPE clike
    default       TYPE i
  RETURNING
    VALUE(result) TYPE i.
```

A user's pull (2026-10-06) did not activate the class: *"Unable to interpret
"RETURNING". Possible causes of error include incorrect spellings or comma
errors."*, then *"Compilation was canceled"*. The system reads `default` as
the `DEFAULT` addition of `val`, takes `TYPE` as its value, and then finds
nothing it can make of `i` and `RETURNING`. abaplint parses the same
declaration as two parameters. Measured on 2.120.70 with every default rule
on and `check_syntax` live: no finding, while an undefined variable in the
same class fired. The parameter is called `fallback` now.

It bit again two days later. `abap2UI5-addons/abap-agent-runtime` shipped
three such parameters - `z2ui5_cl_agent_settings=>check_llm`,
`z2ui5_cl_agent_session->rows_of`, `z2ui5_cl_agent_llm_claude=>setting` -
and a user's pull (2026-10-08) refused 11 classes: the three themselves
(*"Unable to interpret "DEFAULT""*, *"… "RETURNING""*, *"… "OPTIONAL""* - the
token after the swallowed `TYPE`), and every class that uses
`z2ui5_cl_agent_settings`, with the same error at the same line of *its*
public section. One misnamed parameter in a central class reads as a broken
addon. The parameters are called `default_value` now.

- **Do not name a parameter like an addition of the parameter list.**
  `default` and `optional` after a parameter without `OPTIONAL` or `DEFAULT`,
  `preferred`, `exporting`, `changing`, `returning`, `raising` and
  `exceptions` depending on the section - measured on 758 SP03 for
  abaplint/abaplint#4391, whose description has the full table. `!default`
  is accepted everywhere, but a different name is the fix that no reader
  trips over. A structure component may carry these names: a
  `BEGIN OF … END OF` has no such additions.

**Gate: abaplint — `check_syntax`**, from 2.120.74 on (abaplint/abaplint#4391,
pinned here since 2026-10-11): it reports the cases of that table, *"Parameter
"default" is read as the DEFAULT addition of the parameter before it, rename it
or escape it as !default"*. Measured with that change, it finds exactly
the cockpit's `to_int` and nothing in abap2UI5, the addons or open-abap-core;
on the agent runtime before its fix exactly the three parameters the system
named, and nothing after it (`bool( … row … OPTIONAL default … )` of
`z2ui5_cl_agent_snapshot` stands after `OPTIONAL` and is accepted, by the
system and by the rule).

### Two activation errors from a user's pull (2026-11-24)

Both from one pull of the addons into an S/4HANA system, both green in
abaplint 2.120.113 with `check_syntax` on - measured in an isolated,
otherwise syntax-clean class (a file with any other syntax error makes the
typed rules skip it, which hid the second shape on the first try).

- **A by-reference IMPORTING parameter takes only a compatible actual.**
  `z2ui5_cl_popup_calculator=>factory( i_value TYPE decfloat34 OPTIONAL )`
  called with a `TYPE p LENGTH 15 DECIMALS 2` from sample 22: *"The type
  "P(15.2)" of "ME->AMOUNT" is not compatible with the type "DECFLOAT34" of
  "I_VALUE""* (abap2UI5-addons/popups `b2c33c3`). There is no conversion as
  for an assignment. Type the formal generically (`numeric`, `clike`) when
  callers pass different types, or pass it `VALUE( )` - `slow_parameter_passing`
  then asks for the generic type instead, which is the better fix anyway.
  An expression or a literal as the actual is fine; the kernel creates a
  temporary of the formal's type for those.
  The same pull, a second shape: the view builder's `a( v TYPE string )`
  given a NUMC field, `->a( n = `maxLength` v = dfies->leng )` in
  table-maintenance's `z2ui5_cl_tm_pop` - *"The type "N(6)" of "DFIES->LENG"
  is not compatible with the type "STRING" of "V""*, three times (`3751aca`).
  Pass a string: `v = |{ CONV i( dfies->leng ) }|` (the `CONV i` also drops
  the leading zeros of the NUMC). `check_syntax` reports both shapes from
  abaplint/abaplint#4793 on (merged 2026-11-30, after 2.120.126): a data
  object passed to a by-reference IMPORTING parameter of a complete,
  incompatible elementary type.
- **Literals joined with `&` are one literal, and a literal holds 255
  characters.** A `CONSTANTS c_view TYPE string VALUE` of eleven short
  backquoted parts joined with `&` in the test classes of
  `z2ui5_cl_layo_xml_tree`: *"The text literal ... is longer than 255
  characters"*, then *"The statement ENDCLASS is missing"* and *"Compilation
  was canceled"* (abap2UI5-addons/layout-management `5b1c8b7`). Every part
  is short and every line passes; the system checks the joined literal. `&&`
  has no limit but is not allowed in a `CONSTANTS ... VALUE` - build the text
  in a method with `&&`. `check_syntax` reports the joined length from
  abaplint/abaplint#4823 on (merged 2026-11-27, not yet in a release).

The first of the two is `check_syntax` since abaplint/abaplint#4793 (merged
2026-11-30, in 2.120.127): *"The type "p LENGTH 8 DECIMALS 2" of "iv_y" is not
compatible with the type "f" of "y", passed by reference"* - measured the same
day on the shape of the next section. A repository on an older abaplint still
lets it through.

### Seven activation errors from one pull of abap-util (2026-11-30)

One pull of abap-util, business-api and pdf-forms into a system, all green in
CI (abaplint at v750, v702 and ABAP Cloud, the transpiled unit tests). Each
shape was measured afterwards against abaplint **2.120.127** with every rule on
(`abaplint --default`) and a control finding firing; only the first is caught
there. Fixed in abap-util/technical-api#147, #148, abap-util/business-api#22 and
abap2UI5-addons/pdf-forms#15, #16.

- **A by-reference formal `TYPE f` given a `p`.** `text_draw( y = element-y )`,
  `y TYPE f`, `element-y TYPE p LENGTH 8 DECIMALS 2` - *not compatible*. Pass
  `CONV f( element-y )`. `check_syntax` reports it from 2.120.127 on (above).
- **`PARAMETER-TABLE` / `EXCEPTION-TABLE` take a variable.**
  `CALL METHOD (cls)=>(meth) PARAMETER-TABLE VALUE abap_parmbind_tab( ... )` and
  `CALL FUNCTION fm ... EXCEPTION-TABLE VALUE abap_func_excpbind_tab( ... )` -
  *"." or "EXCEPTION-TABLE ..." expected after "VALUE"*. Build the table in a
  variable first. Six sites in two repositories. abaplint's `check_syntax`
  reports it from abaplint/abaplint#4960 on.
- **A component named `space` in a `CONSTANTS` structure.** *"," expected after
  "STRING"*, *Compilation was canceled* - and the same two errors for every
  class that uses the constant, reported at the line of the declaring class.
  Five classes failed for one component name. Renamed (`spacer`); the value
  stayed, so nothing stored changed. abaplint's `check_syntax` reports it
  from abaplint/abaplint#4959 on.
- **`NUMBER = USER` on a field symbol `TYPE any`** - *Format directive "NUMBER"
  cannot be applied to the embedded expression*. The option is checked
  against the static type; type the field symbol `TYPE p` (or `numeric`).
  abaplint reports it from abaplint/abaplint#4979 on.
- **`TABLES` takes a standard table** - also in a dynamic `CALL FUNCTION lv_fm`,
  whose module the check does not need: *"<ROWS>" is not a "STANDARD TABLE"*
  for a field symbol `TYPE ANY TABLE`. Assign a second one `TYPE STANDARD TABLE`.
  abaplint reports it from abaplint/abaplint#4974 on.
- **`d` is not a `csequence`** - `cl_abap_dyn_prg=>quote( iv_date )`: *The type
  "D" ... is not compatible with the type "CSEQUENCE"*. `csequence` is `c` and
  `string`; pass `CONV string( )`. abaplint reports `d`, `t`, `n` and flat
  structures into `csequence` from abaplint/abaplint#4977 on.
- **A private type in a test class's definition** - *Access to private type
  "TY_T_FM_PARAM" is not allowed* for `METHODS interface RETURNING VALUE(result)
  TYPE zcl=>ty_private`, although `LOCAL FRIENDS` was there: after the
  definition, and the friendship counts from its statement on. Declare the
  test class `DEFINITION DEFERRED` and the friendship before its definition.
  abaplint reports the use of a private or protected `TYPES` of another class
  from abaplint/abaplint#4990 on (v2.120.139). Whether it also counts the
  friendship only from its statement on is not measured.

And three field names that only a system can check, since business-api has no
dependency with the logistics types (they are void, section 6): `RL03T-ALTME`
(the unit of a transfer order is `LTAP-ALTME`), `BAPIHUITMUNPACK-LOWER_LEVEL_EXID`
(`UNPACK_EXID`), `BAPI_MARA-GROSS_WT` (the gross weight is `BAPI_MARM-GROSS_WT`,
per unit of measure). No rule can help there; only an activation can.

### Four more from a pull of ui-toolkit the same day (2026-11-30)

A pull of abap2UI5-addons/ui-toolkit `main` into a system running abap2UI5's
`main`, green in its CI (abaplint v750 and ABAP Cloud, the 702 gate, the
abap2UI5-linter, the rename, 535 transpiled unit tests). Measured afterwards
against abaplint **2.120.127** with every rule on (`abaplint --default`), one
isolated class per shape, a control finding firing: none of the four is
caught. Fixed in abap2UI5-addons/ui-toolkit#14.

- **Strict SQL takes commas in every list - also when there is none.** The
  repository had moved its SQL from 7.02 form to strict form the day before
  by adding `@` to the host variables and keeping the lists:
  `SELECT sprsl sptxt FROM (tab) WHERE spras = @sy-langu INTO ...` - *The
  elements in the "SELECT LIST" list must be separated using commas*;
  `ORDER BY arbgb msgnr`, `GROUP BY arbgb msgnr` - *"MSGNR" is not allowed
  here*. Seven statements in four classes. abaplint refuses a list that mixes
  the forms (`SELECT a b, c`, #2871 since 2023); a list without any comma,
  `GROUP BY` and `ORDER BY` only from abaplint/abaplint#4961 on. The 702 downport writes the
  classic form again from the `@` form, so the 702 lint is blind to it too.
  Write `SELECT a, b ... GROUP BY a, b ORDER BY a, b INTO ... UP TO @n ROWS.`
- **`SELECT * INTO TABLE` needs the line of the table.** A target table of
  `INCLUDE TYPE dbtab` plus a column of the app (`selkz`) - *The types for the
  database table and work area (or internal table) are not compatible*. Write
  `INTO CORRESPONDING FIELDS OF TABLE`.
  abaplint reports it for a database table with a deep column from
  abaplint/abaplint#4983 on.
- **A deep line converts only into a compatible one.** `result = heads( )`
  with `heads( )` returning a table of a database table that has a `STRING`
  column and `result` a table of its rows plus two columns - *The result type
  of the functional method cannot be converted into the type of RESULT*. Flat
  lines would convert by fragments; a string makes the line deep, and deep
  lines must be compatible. Copy row by row with `MOVE-CORRESPONDING`.
  abaplint reports it from abaplint/abaplint#4988 on.
- **`TABLES` takes a standard table** - the entry above, again: the addon
  vendors a renamed copy of the same utility method, taken before the master
  was fixed. A fix in a vendored utility has to reach every copy (abap-util's
  `sync-check` lists them).


### A float function and a decfloat function in one expression (2026-12-01)

A pull of abap2UI5-addons/abap-cloud-gui `main` into a system, green in its
CI (abaplint v750 and ABAP Cloud, the 702 gate, the transpiled unit tests of
the class). The class that draws the pie chart did not activate:

```abap
DATA(lv_x1) = lv_cx + round( val = lc_radius * sin( lv_angle ) dec = 0 ).
" Illegal combination of mathematical functions.
```

`sin( )`, `cos( )`, `sqrt( )`, `exp( )`, `log( )` and their kin calculate with
binary floats, `round( )` and `rescale( )` are functions of decimal floats,
and an arithmetic expression takes one of each family at most. Measured
against abaplint **2.120.125** with every rule on (`abaplint --default`), one
isolated class, a control finding firing: nothing. The transpiled runtime has
no calculation type and computes it. Write the float part in a statement of
its own and round the variable:

```abap
lv_dx = lc_radius * sin( lv_angle ).            " lv_dx TYPE f
DATA(lv_x1) = lv_cx + round( val = lv_dx dec = 0 ).
```

Fixed in abap2UI5-addons/abap-cloud-gui#106. No script here can decide it -
it needs the type of the expression, which is `check_syntax`'s; abaplint
reports it from abaplint/abaplint#4980 on.

### A string template after WHEN (2026-12-07)

A pull of abap2UI5-addons/app-admin-cockpit into a 816 system, green in its
CI (abaplint v750 and ABAP Cloud, the 702 gate, 191 transpiled unit tests).
`z2ui5_cl_cockpit_jira` did not activate, three times in one method:

```abap
CASE lv_char.
  WHEN |\n|.            " String calculation not permitted here.
```

A WHEN operand is a data object. A string template is a calculation, even
one without an embedded expression, so `WHEN |\n|`, `WHEN |\r|` and
`WHEN |\t|` are refused. Measured against abaplint **2.120.125** and
**2.120.136** (the newest), `check_syntax` on, a control finding firing in the
same class: nothing. The transpiled runtime evaluates the template and
compares, so the unit tests pass too. Put the value in a variable or constant
and compare with that:

```abap
DATA(lv_lf) = cl_abap_char_utilities=>newline.
DATA(lv_cr) = substring( val = cl_abap_char_utilities=>cr_lf
                         len = 1 ).
CASE lv_char.
  WHEN lv_lf.
```

Fixed in abap2UI5-addons/app-admin-cockpit `504e419`. `check_syntax`
reports it from abaplint/abaplint#5007 on.

### A CX_NO_CHECK exception in a RAISING clause (2026-12-08)

abap2UI5-addons/ui-toolkit#57, a user's pull into 7.50 SP33 and of the
generated `702` branch into 7.40 SP7: `z2ui5_cl_utk_util_context` did not
activate.

```abap
CLASS z2ui5_cx_utk_util_error DEFINITION PUBLIC INHERITING FROM cx_no_check ...
...
    CLASS-METHODS conv_exit
      ...
      RAISING
        z2ui5_cx_utk_util_error.
" The class "Z2UI5_CX_UTK_UTIL_ERROR" was not derived from either
" "CX_STATIC_CHECK" or "CX_DYNAMIC_CHECK".
```

A CX_NO_CHECK exception propagates out of every method without being
declared, and these releases refuse to have it declared. ui-toolkit had 38 such
clauses (methods, an interface method, test methods); its abaplint v750, ABAP
Cloud and 7.02 gates and 670 transpiled unit tests were green. abaplint
2.120.125 resolves the class of a RAISING clause and checks only the order
(a subclass before its superclass); it never looks at the category, and the
transpiled runtime does not check RAISING at all. The clause came from the
abap-util master (`zabaputil_cl_util_util_context=>conv_exit`), so every
consumer that vendors it has it too.

Drop the class from the clause and name it in the ABAP Doc as prose
(`"! Raises z2ui5_cx_...: ...`) - `@raising` names a declared exception. A
test method lists nothing, or `RAISING cx_static_check` as here. This
repository is clean: `z2ui5_cx_ui5_util_error` is a CX_NO_CHECK and appears in
no RAISING clause.

abaplint/abaplint#4985 (merged 2026-12-08) reports it in `check_syntax`
below 7.55 - measured on ui-toolkit before its fix: the 38 clauses, nothing
else. Since @abaplint/cli 2.120.144 is the pin (2026-12-12) every v750 lint
reports it; it found 60 more clauses in four addons that day, and ui-toolkit
dropped its stopgap gate (`no-check-raising.mjs`, `npm run check:raising`).

### An inline declaration after IMPORTING of a functional call (2026-12-09)

A user's pull of a private downstream repository: *The inline declaration
"DATA(LV_MATNR)" is not possible in this position* and *Compilation was
canceled* - the class did not activate.

```abap
DATA(lv_unit) = material_unit( EXPORTING iv_matnr = iv_matnr
                               IMPORTING ev_matnr = DATA(lv_matnr) ).
```

`DATA( )` after IMPORTING is fine in a standalone call and refused in a
functional one - a call whose RETURNING value is assigned or used in an
expression. abaplint 2.120.139 (`check_syntax`, every rule on) and the
transpiled runtime accept it. Declare the variables before the call.
abaplint/abaplint#5032 (merged 2026-12-09, released in v2.120.141) reports it in
`check_syntax` from 7.40 SP02 on, with the system's message.

The next pull of the same day, of the implementations behind that repository,
brought two more errors and a third that was no bug of the class pulled:

- *Component "KIND" of key "PRIMARY_KEY" of table "LT_ALL" is not specified
  or is incomplete* - `READ TABLE lt_all ... WITH TABLE KEY name = ...` on
  `abap_func_parmbind_tab`, keyed by KIND and NAME. `WITH TABLE KEY` must
  name the whole key; `WITH KEY` is the partial search. abaplint 2.120.139
  reports nothing, for a declared HASHED or SORTED table either;
  abaplint/abaplint#5033 (merged 2026-12-09, released in v2.120.141) reports it in
  `check_syntax` for a key whose components the type lists.
- *The data type of the component "VENUM" of "LS_VEKP" is not compatible* -
  a local structure with `venum TYPE n LENGTH 10` as the target of `SELECT
  ... INTO CORRESPONDING FIELDS OF @ls`. Type such a structure by the table
  (`TYPE vekp-venum`). abaplint cannot know: VEKP is void without the DDIC.
- *Interface component "...~READ_SELECTED_SET" does not exist* - the method
  was in the interface on `main`, but the system pulled the dependency's
  `702` branch, which its auto-downport had not updated for two days: the
  downport left `READ TABLE ... WITH KEY name = to_upper( condense( ... ) )`
  as it was and the 702 check failed on every push. A red downport job is a
  stale branch for every consumer below 7.50 - treat it as a broken build.
  abaplint/abaplint#5035 (merged 2026-12-10, released in v2.120.141) outlines such
  a built-in from the key operand.

### A DEFINITION DEFERRED whose class was deleted (2026-12-11)

abap2UI5-addons/app-sql-console#90 deleted two empty local test classes from
the test include of a class. The local implementations still announced them -
`CLASS ltc_... DEFINITION DEFERRED.` - and named them in the `FRIENDS` list of
a local class; a consumer system on S/4HANA refused the class:

```
"CLASS LTC_CREATE_WHERE_CLAUSE DEFINITION DEFERRED" does not have a
"CLASS LTC_CREATE_WHERE_CLAUSE DEFINITION" statement
```

A class pool is one program over several includes: a test class is defined
in `.testclasses.abap` and announced, for `FRIENDS` and `LOCAL FRIENDS`, in
`.locals_imp.abap` or `.locals_def.abap`. abaplint 2.120.125 reports neither
the deferred name without its definition nor the `FRIENDS` entry - with every
default rule on, `check_syntax` included - and the test include of that class
was excluded from `check_syntax` besides. Fixed in #91. **When a local class
goes, search every include of the class for its name** - `DEFINITION
DEFERRED`, `FRIENDS`, `LOCAL FRIENDS` - not only the file it is defined in.
Gate: open - a script can decide it (a local `DEFINITION DEFERRED` with no
`CLASS <name> DEFINITION` in the includes of the same class). abaplint
reports the deferred name without its definition from abaplint/abaplint#5073
on (merged 2026-12-11, not yet in a release that day).

### Do not depend on DDIC objects that are not everywhere

A sample that selects from `VBAK` compiles here — abaplint resolves it from the
API dependency — and is a **syntax error** in every system without SD.
`abap2UI5/abap2UI5#2286`, reported against the samples repository. Shipped
sample and framework code may only touch DDIC objects that exist in a bare
system, or must fetch data dynamically.

The same holds for classes. `abap2UI5/samples-stack`'s
`z2ui5_cl_smps_llm_cloud`, the HTTP transport for ABAP Cloud, names
`cl_http_destination_provider`, `if_a4c_cp_service` and the
`cl_web_http_client_manager` family statically. Its own comment expected that
only a 7.40 system would refuse it. A Code Inspector SYNTAX_CHECK on an S/4HANA
**7.58** on-premise system (2026-10-04) refused it as well: *Type
"CL_HTTP_DESTINATION_PROVIDER" is unknown*, then *Compilation was canceled*.
The class does not activate there, even though the factory never instantiates
it on that system. abaplint is green because samples-stack resolves against the
`steampunk-2305-api` dependency, where every one of these types exists. A class
that has to exist everywhere but use an API that is only on some releases must
name that API dynamically (`CALL METHOD ('CL_…')=>(…)`, `TYPE REF TO object`,
`CATCH cx_root`). Then the class activates everywhere and fails only when it is
called on the wrong system.

## 3. Extended check (SLIN/ATC) — runs in real systems, not here

**Gate: this repo**, partially — `npm run check:atc`
(`.github/scripts/extended-check-gate.mjs`) decides the traps a script can
decide. The rest is **open** by construction: SLIN and ATC run in a system,
and no gate outside one can stand in for them.

**Backlog:** abaplint · abaplint-avoid-use-extensions, abaplint-cloud-deprecated-api, abaplint-unit-test-assertions, abaplint-cloud-dynamic-assign-path, abaplint-redundant-conversion-gaps, abaplint-replacement-object-tables, abaplint-select-from-itab-key

### The warnings of the same pull (2026-11-30)

The pull of section 2's 2026-11-30 entry also brought some thirty warnings. Three
kinds are abaplint rules that the two repositories simply had off - measured
on 2.120.127, each fires on the shape: `abapdoc_html_tag` (`<b>`, `<NAME/>`,
`ENQUEUE_<name>` in ABAP Doc - write `&lt;`), `sort_empty_key` (`SORT lt` on a
table `WITH EMPTY KEY` - `SORT lt BY table_line`) and `strict_sql` (`INTO`
before `WHERE` in a dynamic SELECT, *Possible runtime error: INTO/APPENDING
clause should be at the end*). abap2UI5 has all three on; a repository that
vendors from abap-util should too.

The rest no rule decides yet: a POSIX `regex =` in `replace( )` (*deprecated*),
a literal that is no valid date in `CONV d( )`, a WHERE operand typed unlike
the key component (*To optimize the loop ...*), `result = CONV string(
<xstring call> )` into a string target (*Redundant conversion*), and the
replacement-object tables, kept on purpose where a repository serves ECC.
Two have a rule since: `regex =` in `obsolete_statement` (abaplint/abaplint#5049)
and the date literal in `invalid_date_literal` (abaplint/abaplint#5060), both
merged 2026-12-10, released in v2.120.143.

**Backlog:** abaplint · abaplint-where-operand-type-mismatch, abaplint-redundant-conversion-gaps, abaplint-replacement-object-tables

The pull of ui-toolkit the same day (section 2) brought the same picture: of
its twelve warnings, eight are rules abaplint has and the repository did not
switch on - `wrong_abapdoc_position` (a `" abap2ui5lint-disable-next-line`
comment between an ABAP Doc block and its `DATA`, five times; a block in front
of a chained `TYPES:`), `abapdoc_html_tag` (three) and `strict_sql`. Its
`abaplint.jsonc` lists its rules one by one, so a rule that ships upstream
does not reach it by moving the pin (section 3, ABAP Doc). app-basis-tools
had the same two shapes, 24 times, found there with the same rules before a
system did. The rest are the regex and WHERE-operand items above. The
abap2UI5-linter directive goes behind the declaration on its line instead
(`abap2ui5lint-disable-line`): a directive above the declaration is a comment
between the block and it.

Fixing the findings without switching the rules on does not hold: the pull
of app-basis-tools on 2026-12-01 brought eleven warnings of the same
three kinds again (`wrong_abapdoc_position` four, `strict_sql` four - one
of them `FOR ALL ENTRIES`, three a dynamic `SELECT ... BYPASSING BUFFER`
whose comment kept `INTO` before `WHERE` for the 7.02 downport, which
`check:702` downports fine with `INTO` last - and `abapdoc_html_tag` one
line, reported twice). Its `abaplint.jsonc` had none of the three rules on;
with them on, abaplint 2.120.121 reports eight of the nine lines. The one it
misses even then:
`abapdoc_html_tag` does not check the ABAP Doc block in front of `CLASS ...
DEFINITION` (`"! ... <request>` in the class header - same tag in front of a
`METHODS` is reported; checked since abaplint/abaplint#5015, merged
2026-12-08). Fix: `&lt;request&gt;`, and switch on all three
rules in a repository's `abaplint.jsonc`, not only fix what they would have
found.

Moving `INTO` last has a follow-up of its own: `BYPASSING BUFFER` (and
`UP TO n ROWS`) then go behind `INTO`, or the system refuses the statement
(*The addition "BYPASSING BUFFER" must only be placed after the
INTO/APPENDING clause*, an error). `strict_sql` reports it from abaplint
2.120.122 on - a repository whose lock holds an older one passes the fix
above and fails on the system, as app-basis-tools did on 2026-12-01 with
2.120.121. And the 702 downport of 2.120.120 leaves `BYPASSING BUFFER`
behind `INTO`, which 7.02 does not take (fixed in 2.120.121): a unit run that
builds in an abap2UI5 release with that abaplint (1.151.0) fails with a
parser error - pin 1.152.0 or later.

The pull of abap-cloud-gui the same day brought three errors and six
warnings, and abaplint 2.120.127 with every rule on reports one of the
nine - in a probe, each shape in an isolated syntax-clean project:

- an attribute named like a method of a superclass (`DATA window` under
  `METHODS window`) - *Method "WINDOW" was already declared*, an error: the
  namespace of a class includes what it inherits. Fix: rename. abaplint
  reports it since abaplint/abaplint#4958.
- an integer literal as a row of a table with a packed line type
  (`VALUE ty_t_value( ( 35 ) )`) - *The type "I" of "35" is not compatible
  with the line type "P(16.2)"*, an error, in a test class. A row of an
  elementary line type is checked for compatibility, not convertibility.
  Fix: `( CONV ty_value( 35 ) )`. abaplint reports an integer literal row
  into a packed line with decimals from abaplint/abaplint#4975 on.
- offset/length on a STRING component in `LOOP ... WHERE`
  (`` name(1) <> `%` ``) - *Offsets or lengths cannot be specified for fields of type
  "STRING"*, an error. Fix: test it in the loop body (`` CP `%*` ``).
  abaplint reports it from abaplint/abaplint#4976 on.
- `DATA( )` at a generic `EXPORTING` formal (`assigned_url TYPE clike`) -
  *The fixed type "STRING" is used for the generic type "CLIKE"*. Fix:
  declare the variable as STRING before the call. abaplint's
  `inline_generic_source` reports it from abaplint/abaplint#5001 on.
- `"!` in front of `INTERFACES` - *No ABAP Doc comments are possible for the
  current statement*. Fix: `"`. `wrong_abapdoc_position` reports it from
  abaplint/abaplint#5000 on.
- inside a chained `TYPES:`, a plain comment between the `"!` block and
  `BEGIN OF` - *ABAP Doc comment is in the wrong position*; the rule
  reports the same in front of `DATA`, and inside a chain from
  abaplint/abaplint#5000 on. Fix: the plain comment first.

The ninth, *the type P(8,0) is used here implicitly* in a class generated by
report2UI5, `inline_packed_computation` reports - abap-cloud-gui excludes
the rule for its generated test set `src/03`, whose classes are the
converted reports copied as written. A report of the test set that has to
activate cleanly has to be clean in its source; the exclusion hides it.


Partly gated by `npm run check:atc`
(`.github/scripts/extended-check-gate.mjs`). Prose was tried first and did not
hold: `43515c97`, `0d9a7485`, `5b9e16ea` and `44642cbe` are four separate
sweeps of findings that had to be collected from a system afterwards. What a
script can decide is now a gate; the rest is below. This section IS the full
list - `AGENTS.md` ("Extended-check (SLIN/ATC) pitfalls") keeps one paragraph
and points here, so a new trap is added here and nowhere else.

**Gated:**

- **A range-table row is checked against the domain of `SIGN` and `OPTION`.**
  Any structure with the components `sign`/`option`/`low`/`high` is a
  selection structure to the syntax check, and a `VALUE` row of one without an
  option warns *Specification "OPTION" is missing in the selection structure*,
  one with a literal outside the domain — lower case included — *"eq" is not a
  permitted value for component "OPTION"*. Three of them came from a user's
  system on 2026-09-23, out of `test_token_odd_option` in
  `z2ui5_cl_ui5_util_context`, a test that feeds such rows on purpose. A test
  that needs an odd row builds it field by field and passes the odd value
  through a variable. Gated by abaplint — `range_row_values`
  (abaplint/abaplint#4415), on in `abaplint.jsonc` since the 2.120.75 pin; it
  replaced `check:atc`'s `range_row`. Only literals are judged, and a
  header default (`VALUE #( sign = `I` option = `EQ` ( low = … ) )`) counts.
  **`space` is judged like the literal `' '`** from abaplint 2.120.142 on
  (abaplint/abaplint#5054): `( sign = space option = space low = … )` warns
  *" " is not a permitted value for component "SIGN"* (and "OPTION") on a
  system - four of them on 2026-12-09 in two tests that check a row without
  sign and option is taken as I EQ - and up to 2.120.141 it passed abaplint.
  The rule refuses leaving the two out, which is what led to `space`. A blank
  row passes the blank through a local variable.
- **`LOOP AT … WHERE` over a standard table is a sequential read** and wants
  `"#EC CI_SORTSEQ` on the statement. Fifteen were annotated in the three
  sweeps above, and the gate found seven more that had accumulated since.
  **"Sequential read" is all three spellings**, not just the `LOOP AT …
  WHERE` the gate started with: `READ TABLE … WITH KEY` (not `WITH TABLE
  KEY`, which is a primary-key read) and a table expression keyed on a
  component — `line_exists( tab[ name = … ] )` — are the same finding, and
  four of them shipped unannotated while the repository's own precedent
  carried the pragma. The gate reads all three now.
  A LOOP that names a secondary key (`USING KEY … WHERE <key component> =`)
  is a keyed read and wants no pragma; the gate skips it. The one such key in
  the framework is `parent` on `z2ui5_if_ui5_types=>ty_t_attri` (2026-09) -
  its component is written before the row is inserted and never through a
  reference afterwards, which is the condition a secondary key component has
  to meet.
- **An empty `CATCH` block** wants `##NO_HANDLER` — that is how you say the
  empty handler is deliberate. `CATCH cx_root INTO DATA(x) ##NO_HANDLER.`
  14 handlers without the pragma sat in the vendored ajson test classes here
  (2026-09-19). From abaplint 2.120.73 on (abaplint/abaplint#4387, merged
  2026-10-09): `empty_structure` has the option `catch`, off by default, that
  reports an empty CATCH block without `##NO_HANDLER` or `"#EC NO_HANDLER`. A
  comment in the block does not count, as SLIN does not count it either. It
  is on in `abaplint.jsonc` (2026-10-10).
- **A table declared without a key clause has the default key** — `DATA t
  TYPE TABLE OF x.` is the same table as `… WITH DEFAULT KEY`: every
  character-like component, in declaration order, and `SORT` without `BY`,
  `COLLECT` and `DELETE ADJACENT DUPLICATES` use it unasked. abaplint's
  `avoid_use.defaultKey` reports only the spelled-out form; the implicit one is
  `fully_type_itabs`' ("Specify table type" / "Specify table key", measured
  2026-09-23 on 2.120.52 and 2.120.59), so a repository that switches that
  rule off loses it - `abap2UI5/samples-controls` app 034 shipped one and the
  corpus grew a regex for it. Write `WITH EMPTY KEY`, or the key you mean. 31
  sites in this repository (2026-09-19), all in the vendored `src/00/01` code
  (`noIssues`) and the frozen `src/99` (not linted by `abaplint.jsonc`).
- **`FIND`/`REPLACE … REGEX` is POSIX**, which is deprecated. `FIND PCRE` only
  exists on >= 7.55 and this repo targets v750/7.02. Prefer plain string logic;
  when a regex is genuinely needed, carry `##REGEX_POSIX` (the vendored AJSON
  code does the same). abaplint's `obsolete_statement` (option `regex`, on
  by default) reports it only from `syntax.version` v756 on, where PCRE
  exists - so at this repository's v750 nothing reports a POSIX regex, by
  design rather than as a gap (measured 2026-10-09 on 2.120.71).
  A system from 7.55 on still warns on every one without the pragma - the
  cockpit's pull of 2026-12-07 brought three (`REPLACE ... REGEX`,
  `FIND ... REGEX ... SUBMATCHES` and `matches( regex = )`).
- **`"!` position.** A doc comment sits directly before the one declaration it
  documents — *inside* a chained statement, not before the chain keyword — and
  **never inside a parameter list**. Document parameters with
  `"! @parameter <name> | <text>` in the method's own block. SLIN reports it as
  "ABAP Doc comment is in the wrong position"; nothing breaks, the text is
  simply never shown, which is why it kept recurring: first
  `z2ui5_if_client=>cs_nav_mode` here, then `cs_status` in
  `abap2UI5/samples-stack` (`7459f39`), then **five findings on samples-stack's
  overview app from a user's system** (2026-08-17) — two blocks before
  `CONSTANTS:`, three comments between the parameters of one method. Then a
  fourth: **"directly before" means with nothing in between, a plain `"`
  comment included** — a note to whoever edits the framework, placed between
  the block and the `METHODS` it documents, detaches it (bit us on
  `z2ui5_if_client~check_on_navigated`, 2026-09-16; put such a note ABOVE the
  block). A plain `"` comment inside a parameter list stays legal, which is
  why the `"obsolete …` note on `_bind( )`'s `path` has no `!`. That
  third recurrence turned it into a gate: decided here by `check:atc`, in
  samples-stack by its own `npm run check:abapdoc`, both by the same purely
  structural test (what statement follows the block; what the code line above
  it ends with). **abaplint now has the rule**: `wrong_abapdoc_position`,
  shipped in 2.120.51 (abaplint/abaplint#4286, 2026-09-12), written by larshp
  from the case this catalogue collected — the three recurrences, the three
  positions and the probe's 2 sites against 597 look-alikes, put on his own
  five-year-old request abaplint/abaplint#1951 as a comment. It reports the
  same three positions and carries `cs_nav_mode` as its bad example. So it is
  **the linter's** finding here now: `wrong_abapdoc_position` is on in
  `abaplint.jsonc` since the 2.120.51 pin, and `check:atc` kept exactly one
  shape the rule does not decide — a block directly before `END OF`, measured
  against that version. The plain comment between block and declaration was
  `check:atc`'s too until 2.120.75, where the rule took it over
  (abaplint/abaplint#4414). (No site of that shape has ever been found in any of
  the five checkouts, which is why it is a leftover regex and not a backlog
  item.) `abap2UI5/samples-stack` still runs its own `check:abapdoc`: its
  abaplint pin has not moved yet, and that script goes the same way when it
  does. **A rule that exists is only a gate where it is switched on**:
  `abap2UI5-addons/abap-agent-runtime` pins 2.120.64 and still shipped a
  `"!` between the parameters of `z2ui5_cl_agent_audit=>read`, reported by a
  user's syntax check (2026-10-08) - its `abaplint.jsonc` lists its rules one
  by one and `wrong_abapdoc_position` was not among them. On now, in that
  repository's standard and cloud configs; the pre-fix file fires once.
  When a repository lists its rules explicitly, a new upstream rule does not
  reach it by moving the pin.

  Two more ways to detach a block, both found by a Code Inspector
  SYNTAX_CHECK on a 7.58 system over the addons (2026-10-04):
  - **A blank line, inside the block or between the block and its
    declaration**, detaches it like a comment does. Found in
    abap-cloud-gui (`z2ui5_cl_cgui_layout`, `z2ui5_cl_cgui_report`,
    `z2ui5_if_cgui_variants`, fixed in
    abap2UI5-addons/abap-cloud-gui#9). `check:atc` asserted the opposite
    until that day and then reported the shape itself, until
    `wrong_abapdoc_position` took it over in 2.120.75
    (abaplint/abaplint#4414), on here since that pin.
  - **A `"!` line that begins with `@`** is read as a command:
    `"! @UI.presentationVariant's sortOrder …` is *"A command was expected
    after ABAP Doc symbol "@""*. Only `@parameter`, `@raising` and
    `@exception` may start a line. Break the line one word earlier, so the
    annotation sits mid-line, where it is plain text. Four sites in rap-ext,
    fixed in abap2UI5-addons/rap-ext#19. Gated by abaplint —
    `abapdoc_leading_at` (abaplint/abaplint#4421), on in `abaplint.jsonc`
    since the 2.120.75 pin.

  And one the rule does decide, where the repository has it off: four blocks
  in front of a chained `TYPES:` in rap-ext (same PR). That is
  `wrong_abapdoc_position`'s first position, and it reports exactly those
  four once switched on.

- **ABAP Doc is parsed as HTML.** A field symbol or a placeholder written as
  `<wa>`, `<row>`, `<CLASS>` inside a `"!` block is "HTML tag not supported"
  and "not closed" in a system, and the block renders wrong. Write
  `&lt;wa&gt;`. AGENTS.md carried the rule as prose, and three of them still
  shipped in `z2ui5_if_client` (#2705) until a user's system reported them
  (2026-09-02) - so it was made a gate, `check:atc` (`abapdoc_html`). Gated by
  abaplint — `abapdoc_html_tag` (abaplint/abaplint#4422, from this
  catalogue) since the 2.120.75 pin, on in `abaplint.jsonc`; the `check:atc`
  part is gone. It reports a tag-like token outside the tags ABAP Doc knows
  (`p em strong ul ol li h1-h3 br`); a comparison `a < b` is not a token and
  not a finding.

- **`PREFERRED PARAMETER` is ignored unless every IMPORTING parameter is
  optional.** The addition names the parameter a short-form call `meth( x )`
  fills; with a mandatory parameter in the list it does nothing, and the
  compiler warns against the declaration: *"Declare the parameter "VAL" as
  OPTIONAL. The addition PREFERRED PARAMETER is ignored if non-optional
  parameters are used"*. Nothing breaks — the short form goes to the single
  mandatory parameter, which is the same binding — so it is a warning that
  only a system reports, and a user's did (2026-09-05,
  `z2ui5_cl_ui5_util_context: Private Section @82`). `msg_get_internal` had
  one importing parameter and no addition until #2719 gave it a second,
  defaulted one and added `PREFERRED PARAMETER val` to keep its positional
  callers reading the same. They read the same without it, so the addition is
  gone rather than `val` made OPTIONAL — a mandatory parameter is the
  contract, and the ignored addition was the only thing wrong.

  Why nothing here saw it: abaplint **parses** the addition
  (`MethodDefImporting` accepts `PREFERRED PARAMETER <field>` as part of the
  IMPORTING clause) and no rule reads it — the token appears once in the whole
  2.120.38 bundle, in the grammar. Measured on the pre-fix file: `npx abaplint`
  green, 0 issues in 264 files. Gated by `check:atc` (`preferred_param`) until
  2026-11-29, which read the IMPORTING block of every `METHODS` statement that
  carries the addition and reported the first parameter with neither `OPTIONAL`
  nor `DEFAULT` - abaplint's `preferred_parameter_ignored` decides it now (see
  below). Two boundaries: `WITH DEFAULT KEY` is a table type and not a
  parameter default, and a chained `METHODS:` is split into its elements first,
  so the addition is read against the signature that carries it. Both were in
  the gate's self-test - and both fire in `preferred_parameter_ignored` on
  2.120.125, as do a comment between the parameters and the escaped `!val` -
  because a green run proves little on its own: the one
  declaration the rule was written for was repaired in the same change, and the
  seven uses left in `src/` are correct ones it stays silent on (measured by
  inverting the rule - it reads all seven, the escaped `!previous` form
  included, and finds every parameter optional).

  **The callers are fine either way.** Since abaplint#2843 the syntax check
  lets a call leave a mandatory preferred parameter out, and a system does the
  same: measured on S/4HANA (ADT syntax check, 2026-10-02), `with_pref( other
  = 2 )` with `val` mandatory and preferred is accepted with only the
  declaration warning, while the same signature without the addition is *"No
  value was passed to the mandatory parameter VAL"*. Upstream from abaplint
  2.120.65 on (abaplint/abaplint#4357): the rule `preferred_parameter_ignored`
  reports the declaration, and its quick fix declares the mandatory importing
  parameters `OPTIONAL`. It is a rule, so it reports only where a project
  switches it on - here it is on in `abaplint.jsonc` and, for `src/03`, which
  that config leaves out, in `abap_service.jsonc` / `abap_service_cloud.jsonc`.

**Not gated — a script cannot decide these:**

- **`DATA( )` from a packed computation.** `DATA(margin) =
  order-requireddate - order-shippeddate.` with both operands
  `p LENGTH 8 DECIMALS 0` is a syntax-check warning: *"For the result of a
  computation with type P, the type P(8,0) is used here implicitly because it
  is not possible to determine …"*. The inline declaration cannot take length
  and decimals from an arithmetic expression, so the system falls back to
  P(8,0) and says so. That P(8,0) silently drops decimals when the operands
  have any. Declare the variable with its type and assign it. A
  `COND #( … THEN packed_field … )` takes its type from the operand and is
  not this. Found by a Code Inspector SYNTAX_CHECK over a pulled
  `abap2UI5/samples-controls` (2026-10-04, `z2ui5_cl_smpc_demo_002->row_json`,
  fixed in abap2UI5/samples-controls#251). An abaplint-based probe over
  abap2UI5, samples-controls and samples-stack found no other instance.

  **Second case, with `*` and `/` (2026-10-06).** A user's pull of
  `abap2UI5-addons/admin-cockpit` reported the same warning for
  `z2ui5_cl_cockpit_stats->p95`: `DATA(lv_target) = lv_total * 95 / 100.`
  with `lv_total TYPE p LENGTH 16 DECIMALS 0`. So the length of the operand
  does not carry over either: a P(16,0) operand still gives P(8,0). Fixed by
  declaring `lv_target` with the operand's type. Gated by abaplint —
  `inline_packed_computation` (abaplint/abaplint#4413), both shapes, on in
  `abaplint.jsonc` since the 2.120.75 pin.
- **`SORT` or `DELETE ADJACENT DUPLICATES` on a table with an empty key.**
  `SORT result.` and `DELETE ADJACENT DUPLICATES FROM result.` on a
  `STANDARD TABLE OF string WITH EMPTY KEY` give the warning *""RESULT" is a
  table with an empty primary key. Check the semantics of the statement."*
  Both statements fall back to the primary key when no `BY` or `COMPARING`
  is given. With an empty key, `SORT` does nothing and `DELETE ADJACENT
  DUPLICATES` compares nothing. Write `SORT result BY table_line.` and
  `DELETE ADJACENT DUPLICATES FROM result COMPARING table_line.`, or the
  components you mean. Found by a user's pull of
  `abap2UI5-addons/admin-cockpit` (2026-10-06,
  `z2ui5_cl_cockpit_inst->get_implementers`). abaplint 2.120.70 reports
  nothing. No script here could decide it: the key is in the table's type,
  which can be a returning parameter typed in another class. Gated by
  abaplint — `sort_empty_key` (abaplint/abaplint#4419), on in
  `abaplint.jsonc` since the 2.120.75 pin. **The same empty key, a worse
  result:** `DELETE TABLE lt FROM ls.` on a table `WITH EMPTY KEY` removes
  the first row each time (`READ TABLE … FROM` reads it, `MODIFY TABLE …
  FROM` changes it) - there is no key to compare. Found at runtime with CI
  green in `abap2UI5-addons/popups` `7746a51` (2026-11). `sort_empty_key`
  reports the three from abaplint/abaplint#4817 on (option
  `tableKeyAccess`, on by default; merged 2026-11-29, after 2.120.126).
- **`DATA( )` from a generic parameter** (`DATA(lv) = val` with
  `val TYPE clike`) is "the fixed type STRING is used for the generic type
  CLIKE": the inline declaration has to pick a type, and SLIN objects to the
  pick. Declare the variable (`DATA lv TYPE string.`) and assign. Found by a
  user's system in `z2ui5_cl_ui5_util_context=>url_param_get_tab` (2026-09-02).
  Deciding it needs the parameter's type, which the statement does not carry.
  Gated by abaplint — `inline_generic_source` (abaplint/abaplint#4575), on in
  `abaplint.jsonc` from the 2.120.108 pin; its quick fix is the `CONV string( )`
  this repository already uses.
- **Re-raising a variable typed `cx_root`** (`CATCH cx_root INTO DATA(lx).
  … RAISE EXCEPTION lx.`) in a method whose signature declares no exception is
  "CX_STATIC_CHECK is not caught or declared in the RAISING clause" - the
  static type could be one. When the point is to run code on the way out and
  let the original exception travel on, use `CLEANUP` instead of
  catch-and-re-raise; it runs on the way to the outer handler and touches
  nothing (`z2ui5_cl_ui5_http_handler=>_http_post`, found by a user's system
  2026-09-02). Not gated here yet: whether the re-raise leaves the method
  depends on the enclosing TRY blocks, and the same statement inside an outer
  `CATCH cx_root` is fine (`z2ui5_cl_ui5_srv_model_in=>main_json_to_attri`).
  abaplint's `uncaught_exception` takes the static type of the variable in
  `RAISE EXCEPTION <variable>` from abaplint/abaplint#4824 (merged after
  2.120.126); other sources (`me->mx`, a method call) it does not follow.

- **`SELECT` without a `WHERE` clause** wants `"#EC CI_NOWHERE`
  (`z2ui5_cl_ui5_srv_draft=>count_entries_total`, `43515c97`). Whether the
  missing `WHERE` is correct is a judgement, not a pattern — here it is
  deliberate ( the method reports the whole table's size ), so the pragma
  records the decision instead of hiding it. `count_entries` next to it *is*
  owner-scoped and needs no pragma.
- **`CREATE OBJECT … TYPE (name)` into a generic reference, then `CAST`,** is
  flagged as insecure object creation. Declare the typed reference and create
  into it directly (`b25388ff`):
  ```abap
  DATA li_app TYPE REF TO z2ui5_if_app.
  CREATE OBJECT li_app TYPE (lv_classname).
  ```
- **No redundant conversions.** Do not wrap a value in `CONV string( … )` when
  the source already has the target type — and not in `CONV i( … )` when the
  assignment target is already `TYPE i`: the assignment converts by itself,
  and SLIN warns *"Redundant conversion for type I"*. Found by a user on a
  real system (2026-08-17): `z2ui5_cl_smpc_app_295`'s
  `slider_value = CONV i( client->get_event_arg( ) )` in
  `abap2UI5/samples-controls`. abaplint's `value_conversion` /
  `unnecessary_pragma` do not cover it (measured on 2.120.24, control probe
  fired). From the 2.120.108 pin abaplint does: `redundant_conversion`'s
  option `assignmentTarget` (abaplint/abaplint#4574), on by default, takes the
  target's type from the syntax check, so it also sees components and
  attributes. On `samples-controls` before its hand-fix it reported 16 sites,
  `redundant-conv-i` 5.

  **Now gated, and the earlier claim here was wrong.** This entry used to end
  "the type inference makes it undecidable for a text-level gate". It is
  undecidable in general and decidable for the shape SLIN actually flags, which
  is the only one that matters: the CONV is the WHOLE right-hand side of an
  assignment (`<name> = CONV i( x ).`) into a name the same file declares
  `TYPE i` — a `DATA`/`CLASS-DATA` line or a typed parameter. That is
  `abap2ui5lint`'s `redundant-conv-i` — promoted out of `samples-controls`'
  `scripts/pattern-lint.mjs` on 2026-08-30, scope boundaries and all, and
  retired there.

  Two boundaries the rule keeps, both learned by getting them wrong first:
  a CONV inside a comparison (`COND #( WHEN CONV i( x ) < 14 …`) or an
  arithmetic expression (`CONV i( x ) + 1`) is load-bearing or at least
  arguable and is NOT flagged — the first draft reported apps 350 and 353,
  which SLIN itself had left alone. And a CONV inside a string template
  (`|{ CONV i( x ) WIDTH = 2 }|`) is a real conversion.

  What the gate is worth, measured: a user's system reported nine findings
  (534, 546 ×2, 547 ×2, 548, 549, 566, 609) on 2026-08-23. The rule reproduced
  all nine **and found four more the system run had not** — 356 once, 363
  three times. A system run sees one package at a time; the gate sees the
  corpus.

  **Same finding, `CONV string( )`, in THIS repository (2026-09-03).** A user's
  system reported `z2ui5_cl_ui5_util_context->data_render_struc @16` —
  *"Redundant conversion for type STRING"* on
  `DATA(lv_name) = CONV string( lr_attri->name )`, an RTTI attribute name
  inlined through a CONV. Three more of the identical shape sat in the same
  class — `error_get_attributes`, `data_render_oref`, and
  `rtti_get_t_attri_by_any`'s `CONV string( lo_struct->absolute_name )`. All
  four are now a declared `DATA … TYPE string.` plus a plain assignment, which
  keeps the string type (the RTTI name is a CHAR field whose trailing blanks
  must not travel) without a conversion operator. That also retires the "a
  redundant `CONV string( )`" line in the BUNDLE paragraph below, where it was
  filed as a possible artefact of the fold: it was this code all along.

  **The generic-parameter form is NOT this finding and has to stay.**
  `DATA(lv_url) = CONV string( url )` with `url TYPE clike` is the prescribed
  fix for the *"fixed type STRING for the generic type CLIKE"* trap above, and
  no system run has ever reported one of the sixteen in `src`. The
  discriminator is the operand: concretely typed → the assignment converts by
  itself and the CONV is redundant; generic → the CONV has to be there, it is
  what fixes the type. Two sites in `src` still have the flagged shape and were
  left alone because no system run has named them:
  `z2ui5_cl_ui5_util_http`'s `CONV string( …cv_char_util_cr_lf(1) )` pair, a
  CHAR constant with an offset. Fix them when a run does.

  **abaplint has a rule for this and it does not reach it.**
  `redundant_conversion` reports only a CONV whose operand ALREADY has the
  target type (`text = CONV string( text )`), not one whose target does.
  Measured on 2.120.38 against the pre-fix file with the rule switched on: **0
  findings**; the control probe (`lv_probe = CONV string( lv_probe )` in that
  same method) fired immediately. The rule is on in `abaplint.jsonc` since this
  fix — as a floor, not as the gate for this finding. What would decide this
  one is `redundant-conv-i`'s shape generalized from `i` to any concrete type
  with a concretely-typed operand, and that is not written yet.

  **The shape it does reach still reached a user, because a repository had
  the rule off.** `abap2UI5-addons/admin-cockpit` shipped
  `DATA(lv_app) = CONV ty_s_error-app( is_error-app ).`, the operand already
  of the target type. A user's pull (2026-10-06) warned *"Redundant
  conversion for type APP"*. `redundant_conversion` reports exactly this line
  (measured on 2.120.64, the version the cockpit pins), but the cockpit's
  `abaplint.jsonc` did not switch the rule on. It does now. Turn the rule on
  in every repository that ships ABAP.

  **The CONV around a built-in function result** (`CONV string( to_upper( x
  ) )`) is the same system warning, *"Redundant conversion for type
  STRING"*, and `redundant_conversion` did not read it. Upstream from
  abaplint 2.120.71 on (abaplint/abaplint#4386): the rule reports a CONV
  whose operand is a built-in function with a result of the target type,
  and a CONV inside a function argument.

  **Two shapes the rule still misses, both from a user's pull
  (2026-11-24).** `DATA(lv_name) = CONV string( lr_config->n ).` in
  `z2ui5_cl_ui5_http_get->_bootstrap_attributes` (`1f85280c`): an inline
  declaration whose operand is a component reached through a reference or a
  field symbol, already `string`. And `->a( n = `growing` v = CONV #( xsdbool(
  … ) ) )` in layout-management's `xml_build_table` (`5b1c8b7`): a `CONV #( )`
  around a built-in function as the actual of a `string` formal - the builder
  has `b =` for exactly that. Measured on 2.120.113, isolated and
  syntax-clean: the rule reports `DATA(x) = CONV string( lv_string )` and
  `lv_tgt = CONV string( lr->n )` into a typed target, and neither of these
  two. Fix: assign the component directly (`DATA(lv_name) = lr_config->n.`),
  and pass a boolean with `b = xsdbool( … )`. A third shape from the same
  pull: `rtti_get_t_ddic_fixed_values( CONV #( dfies->rollname ) )` with the
  formal `TYPE clike` - *"Redundant conversion for type ROLLNAME"*
  (table-maintenance `3751aca`). For a generic formal `CONV #` takes the
  operand's own type and converts nothing; pass the operand as it is.
- **A text symbol (`'text'(001)`) is a CHARACTER literal**, so it is not
  type-compatible with a formal parameter typed `string` — the view builder's
  `v`, for one: `'...'(001) is not type-compatible with formal parameter "V"`,
  a SYNTAX_ERROR of the whole class (bit us on `abap2UI5/samples`' app 519,
  the sample whose subject is translatable texts, 2026-09-16). Read it into a
  variable and pass that; a plain assignment is a conversion and always
  allowed, and a symbol inside a string template needs nothing, an embedded
  expression being a general expression position. Gated by `check:atc`.
  Upstream from abaplint 2.120.65 on (abaplint/abaplint#4358): `check_syntax`
  reports a text symbol bound to an importing method parameter typed
  `string`, named and positional; `PERFORM … USING` and `CREATE OBJECT …
  EXPORTING` are not checked there, as not measured.

- **An Open SQL literal is a host expression: `@( … )`.** In strict Open SQL
  every value in a WHERE comparison is escaped, a literal included — bare
  `WHERE id = \`TEST_COUNT_FOREIGN\`` becomes
  `WHERE id = @( \`TEST_COUNT_FOREIGN\` )`. Fixed by a user on a real system
  (2026-08-23, abap2UI5#2657) in `z2ui5_cl_ui5_srv_draft`'s test class; the
  transpiled tests and abaplint both accepted it.

  **Do not "fix" an internal table.** `DELETE lt_param WHERE n = \`app_start\``
  is ITAB syntax, where `@( )` is neither needed nor valid, and a grep for
  `WHERE <name> = <literal>` finds ten of those in this repository for the one
  real case. The discriminator is the statement: `DELETE FROM <dbtab>` /
  `SELECT … FROM <dbtab>` / `UPDATE` / `MODIFY` against a database table.
  Measured after the fix: that one line was the only bare literal in Open SQL
  across `src`.

- **`GET REFERENCE OF … INTO x` is the old spelling; write `x = REF #( … )`.**
  Same pull request, same reason — it is deprecated in ABAP for Cloud
  Development (a syntax warning, it activates), and `check:cloud` and the
  transpiled unit run were both green with it in place. abaplint reports it
  from abaplint/abaplint#4827 on (merged 2026-11-30, after 2.120.126):
  `obsolete_statement`, option `getReference`, under `syntax.version` Cloud
  only and without a quick fix. `check:cloud` here does not run
  `obsolete_statement`; the statements left in `src/` are in the vendored
  mirrors (`src/00/01`) and the frozen package (`src/99`).

  The three in `z2ui5_cl_ui5_srv_model` (the alias re-wiring on the load,
  `attri_get_val_ref`) were rewritten in 2026-09 - and two of them came
  back from a system as **"Unexpected operator REF"** the same day. `REF #( )`
  infers the reference type from the TARGET, and the target of those two is
  a field symbol `TYPE any` after a dynamic ASSIGN, which has no type to
  infer from. Write `REF data( … )` (or the concrete `REF ty( … )`) whenever
  the left side is generic; `REF #( )` only into a typed variable or
  parameter. abaplint 2.120.38 accepts the generic form without a finding
  (`check_syntax` on, default and cloud configs). Upstream from abaplint
  2.120.65 on (abaplint/abaplint#4355): `check_syntax` reports `REF #( )`
  into a field symbol typed `any` or `data`. The last one outside the
  upstream mirrors and the frozen package -
  `conv_get_as_data_ref` in `src/00/03/z2ui5_cl_ui5_util_context.clas.abap` -
  was rewritten here (2026-09): the context class is not a read-only mirror,
  this copy leads and abap-util follows (AGENTS.md, "Utilities"), so nothing
  waits on upstream for it.

- **A RAP handler names the entity by its BDEF alias.** Where the behavior
  definition declares `alias Ticket`, an event handler's
  `FOR ENTITY EVENT ... FOR z2ui5_r_smps_tck~TicketCreated` draws "The alias
  Ticket from the behavior definition should be used instead" — twice on
  `z2ui5_cl_smps_evt_tck` (`abap2UI5/samples-stack`, found on a user's system
  2026-08-17). Write `FOR ticket~TicketCreated`. abaplint has no grammar for
  `FOR ENTITY EVENT` (section 6), so no rule can reach it.
- **A draft `Activate` wants `optimized`.** A plain `draft action Activate;`
  in a behavior definition draws "should be defined as optimized to enable
  optimized execution of determinations and validations" — samples-stack's
  ticket BO carried it while the travel BO one package over already had
  `draft action Activate optimized;` (same finding source, 2026-08-17).
  abaplint does not read BDEF sources at all.
- **ABAP Doc is parsed as HTML.** A literal `<`, `>` or `&` must be escaped as
  `&lt;`, `&gt;`, `&amp;`.
- **A condition the key cannot serve, on a sorted table.** "Possible
  sequential read on a sorted table" on `DELETE mt_json_tree WHERE path CP …`
  in the vendored AJSON (an ABAP Cloud trial system, 2026-11-10). A key access
  where there is one; `"#EC CI_SORTSEQ` where there is none - a pattern match
  on the key has none. `check:atc` cannot decide it: it would need the
  table's type, which a statement scan does not have. Gated by abaplint —
  `sequential_read_sorted` (abaplint/abaplint#4573, written from this
  repository's backlog), on in `abaplint.jsonc` from the 2.120.108 pin.
- **An object ABAP Cloud deprecated, and one it does not have.** The same run
  reported `IF_AUNIT_CONSTANTS` as deprecated (successor
  `IF_ABAP_UNIT_CONSTANT`, which 7.02 lacks - so the reference goes, it is not
  swapped), and a unit test that reached `CL_ABAP_CONV_IN_CE` dynamically
  ended in a tolerable failure, a warning on every run. Code that must run on
  both ends falls back dynamically to the Cloud class instead of failing. Not
  gated: which object is deprecated where is a list no script here holds.
  All three were fixed in the ajson mirror (`abap-util/mirror-ajson` since
  2026-11), not here - `src/00/01` is a vendored copy (rule 1).
- **A test that reaches a Standard-only class.** `test_client_create_url`
  called `z2ui5_cl_ui5_util_http=>client_create`, the `CL_HTTP_CLIENT` half,
  and an ABAP Unit run in ABAP Cloud reported the exception as an error
  (2026-11-11). A test of a Standard-only method leaves under
  `check_abap_cloud( )`. The transpiled suite cannot see it: open-abap has the
  class.
- **A literal that is no value of a d or t.** `adate = ``` in a VALUE
  constructor draws `"" is not an admissible value for type "D"` (same run).
  Where the empty string IS the test, it comes from a string variable.
  abaplint's `literal_exceeds_target` reports it, and a literal longer than
  its c or n target (abaplint/abaplint#5068, merged 2026-12-11, released in
  v2.120.143).
- **`ASSIGN (path)` with selectors in the text is the old variant in ABAP
  Cloud** - "The old variant of <dynamic-object> should not be used", six
  times on `z2ui5_cl_ui5_srv_model` (same run). **Left open on purpose:** the
  six statements are how every binding finds its value, they behave
  differently per release (#1937, comments at the sites), and a rewrite to
  `mo_app->(name)` needs a 7.02 and a cloud system to be tested on first.

- **One activation of a consumer system (S/4HANA, 2026-11-24)**
  brought a batch of SLIN warnings abaplint 2.120.116 does not report -
  measured in an isolated, syntax-clean probe with every rule on, a control
  finding firing. Each is a stock
  item:
  - *"Empty documentation is not allowed"* - `"! @parameter client |` with no
    text, a lone `"!` in front of `CLASS` or ending a block (~20 times in
    one class). Fix: write the text or drop the line; an empty
    `"!` between two text lines is fine. The new rule `abapdoc_empty`
    reports it from abaplint/abaplint#5003 on.
  - *"HTML tag <html:style> is not supported in ABAP Doc"* / *"... is not
    closed"* - `abapdoc_html_tag` reported `<layoutData>` but not a namespaced
    tag; abaplint/abaplint#5044 (merged 2026-12-10, released in v2.120.141)
    reports it. Fix: `&lt;html:style&gt;`.
  - *"... the type P(8,0) is used here implicitly"* on `DATA(x) = ( a + b ).`
    and `DATA(t) = a + VALUE #( lt[ 1 ]-quan OPTIONAL ).` -
    `inline_packed_computation` reported the bare chain only (both shapes
    are reported from abaplint/abaplint#4792 on, merged 2026-11-27, after
    2.120.122). The decimals go:
    a weight difference below 0.5 counted as none. Fix: declare the target
    with the operands' type, or `CONV ty_quan( ... )`.
  - *"Table ... contains only key fields. Entries can be inserted, but not
    modified"* - `MODIFY` of a table without non-key fields only ever inserts.
    Fix: `DELETE` + `INSERT`, or give the table a data field. The new rule
    `modify_key_only_table` reports it from abaplint/abaplint#5004 on.
  - *"The component addressed here under the name COUNT is accessed in the
    current context under a different name"* - a `REDEFINITION` of
    `zif~count` implemented as `METHOD count.` via the superclass alias;
    abaplint reported a missing implementation instead (accepted from
    abaplint/abaplint#4788 on, merged 2026-11-27, after 2.120.122). Fix:
    `METHOD zif~count.`
    The same warning for an attribute: one method that reads
    `mo_app->mv_shared` (an alias) and `mo_app->lif~mv_shared` (2026-11-25,
    a unit test of z2ui5_cl_ui5_srv_model); abaplint reports nothing. Fix:
    one spelling per method.
  - *"The fixed type STRING is used for the generic type CLIKE"* -
    `CONV #( lv_quan )` (packed) into `v1 TYPE clike`. Fix: `CONV string( )`.
    `inline_generic_source` reports it from abaplint/abaplint#5001 on.
  - *"The table MARD has a replacement object and hence should no longer be
    used"* - MARD, MCHB, MBEW, EBEW, MARC, MKPF, MSEG, MSKA, MSLB, MSKU, MKOL,
    /SAPAPO/MATMAP, 20+ sites. Fix: the NSDM_* / I_* replacements.
  - `SELECT ... FROM @itab`: *"The primary key of LT_X is ignored because it is
    generic or is the standard key"* and, for an aggregate or a join,
    *"The SELECT command is executed on the database"*. Fix: an explicit key;
    aggregate in ABAP (`REDUCE`) where the round trip is not wanted.
  - More shapes of three existing items: `'*'` into N(10) and `'98'` into
    C(1), `''` against a DATS (`WHERE dalen <> ''` - write `'00000000'` or
    `IS INITIAL`); `CONV #( 'LIT' )` into a `clike` formal and
    `CONV string( lr->n )` as an actual; `ts = get_timestampl( )` and the
    DDIC aliases TZNTSTMPS, TSEGEVTFRS, TSEGEVTTOS.

  The same run also had warnings abaplint DOES report once the rule is on -
  `strict_sql` (INTO not last), `wrong_abapdoc_position`, `try_without_catch`,
  `implement_methods` (a truly missing implementation) and most
  `redundant_conversion` shapes (57 sites, the rule was off there): for those
  the fix is to switch the rule on, not a stock item.

**Not gated: the BUNDLE.**
`check:atc` walks this repository's `src/` — that is its stated scope, and
over `src/` it holds: every `FIND`/`REPLACE … REGEX` here
carries `##REGEX_POSIX`, including the five in the vendored AJSON where the
pragma sits on the statement's CONTINUATION line (a line-based grep reports
those as missing; the gate flattens statements first, so it does not).

`abap2UI5-local` is a different artefact. `trigger_local.yaml` copies these
sources into that repository, where a script folds them into ONE class whose
"Local Implementations" hold everything. A user's system run on
`z2ui5_cl_abap2ui5_local` (2026-08-23) reported eight SLIN warnings against
that folded include — POSIX regex twice, ABAP Doc position, `<CLASS>` not
supported / not closed three times, a redundant `CONV string( )` — at character
OFFSETS (`@16232`, `@38704`), not at lines in any file here. Three of the four
kinds are the families above and are silenced in `src/` by a pragma, a
`##REGEX_POSIX`, or an escape. **They come back after the fold**, so what the
fold does to those annotations is the thing to establish; the sources on this
side are clean and no change here would move them. The fourth, the redundant
`CONV string( )`, turned out NOT to be a fold artefact — the same finding came
back on 2026-09-03 with a location in this tree (`data_render_struc @16`, the
entry above), and the four sites it named are fixed here. The `<CLASS>` pair is worth
looking at first: `<p class="shorttext synchronized">` is the standard ADT
shorttext form, and a tag scanner that splits on whitespace reads the attribute
name as a second tag — which would make it an artefact of the fold rather than
of the doc comment.

Not verified from here: `abap2UI5-local` was not attached to the session that
wrote this, so the bundler itself was not read. What IS measured is that
`src/` carries the annotations and that `check:atc` is green over it.

### The warnings of four pulls, and why the rules were off (2026-12-09)

Pulls of abap-util/technical-api, abap-util/business-api (private),
abap2UI5-addons/ui-toolkit and abap2UI5-addons/custom-controls on one day
brought some thirty warnings. Most are rules abaplint has, which the
repositories had **off** - each fires on the old source, measured with
2.120.125: `wrong_abapdoc_position` (ABAP Doc in front of a chained
`TYPES:` - move it after the colon), `abapdoc_html_tag` (`` `*_CELL_<kind>` ``
in ABAP Doc - backquotes do not protect it), `range_row_values` (a range row
without SIGN, *Specification "SIGN" is missing in the selection structure* -
the rule also asks for OPTION, the system only for SIGN), `uncaught_exception`
(a test helper calling `stringify( )` without RAISING) and
`redundant_conversion` (`lv_b3 = CONV i( lv_x+lv_i2(1) )` into an `i`
target - one the system had not even reported). abap2UI5 and
`.github/abaplint/app-rules.json` have all of them on; the repositories list
their rules one by one and do not take the shared set. They have them on now.

What no rule decides, measured against 2.120.139 with every rule on:

- **`DATA(x) = CONV f( <expression of type f> )`**, `CONV i( n / 52 )` with
  `n TYPE i`, `CONV i( lo_type->length / charsize )` - *Redundant
  conversion*. `redundant_conversion` skips inline
  declarations by design; custom-controls had the rule on and was green.
- **POSIX regex** in `match( )`, `matches( )`, `replace( )` and in `FIND
  REGEX` - *deprecated*. `obsolete_statement` reports the statement from
  syntax v756 on only and the functions never; these repositories target
  7.40/7.50. PCRE does not exist there: `##REGEX_POSIX`, as this repository
  does. abaplint/abaplint#5049 (merged 2026-12-10, released in v2.120.143) reports
  `regex =` of the built-in functions too, also from v756 on.
- **ABAP Doc in front of `CLASS ... DEFINITION DEFERRED`** in a test include -
  *No ABAP Doc comments are possible for the current statement*. abaplint#5000
  covers INTERFACES and the section keywords; abaplint/abaplint#5039 (merged
  2026-12-10, released in v2.120.141) adds DEFERRED and LOCAL FRIENDS to
  `wrong_abapdoc_position`.

One warning on `DATA(lv_take) = nmin( val1 = lv_p1 val2 = lv_p2 )` (packed
operands) arrived cut off in the log; the fix declared `lv_take` with the
quantity type. Not in the stock until somebody has the text.

Switching on what exists is the larger half: a repository that fixes the
findings and leaves the rules off gets the same warnings back from the next
change (see the 2026-11-30 entry above).

The same pull of the implementations warned four times *Possible runtime
error: INTO/APPENDING clause should be at the end of the SELECT* - dynamic
SELECTs (`FROM (lv_table)`) with INTO in front of WHERE. `strict_sql` was
on, but ran from syntax v750 only, and the repository targets 7.40 SP08;
abaplint/abaplint#5046 (merged 2026-12-10, released in v2.120.141) checks a
dynamic SELECT from v740sp08 on. Fix: INTO last, `UP TO n ROWS` behind it. *The table MARC has a replacement
object* (MARC, MARD, MCHB, MBEW) stays where a repository serves ECC.

**Backlog:** abaplint · abaplint-redundant-conversion-gaps, abaplint-config-extends

### Two an ATC run reported with priority 1 (2026-12-10)

An ATC run on an S/4HANA system over abap-util/abap-pdf and
abap2UI5-addons/custom-controls. abaplint is green on both shapes: each
statement is valid, and neither check is one it has.

- **`UNASSIGN <row>` inside `LOOP ... ASSIGNING <row>`** - the extended
  program check reports *Use of ASSIGN or UNASSIGN on field symbol forbidden*
  (the field symbol of a loop must not be assigned or unassigned inside it;
  pragma `##LOOP_ASSIGN`). It was the search loop that leaves the symbol
  unassigned when nothing matched - `IF match. EXIT. ENDIF. UNASSIGN <row>.` -
  in `zabaputil_cl_util_pdf_form=>check`. Loop over a field symbol of its
  own and assign the row that matches to the one the code goes on with. This
  is not the rule of section 5 turned around: `UNASSIGN` in front of an
  `ASSIGN` in a loop body is right for every symbol but the loop's own.
  On a system it is also the runtime error `ITAB_ILLEGAL_REG`, and the same
  idiom over `LOOP ... REFERENCE INTO` is `MOVE_TO_LOOP_REF` (section 5,
  2026-12-11). Gate: open - a script can decide it (the field symbol a `LOOP`
  names in its `ASSIGNING`, in an `ASSIGN ... TO` or `UNASSIGN` before the
  `ENDLOOP`); none does yet. abaplint/abaplint#5058 (merged 2026-12-10, released in
  v2.120.143) adds the field symbol part to `loop_target_misuse` (option
  `reassignedInLoop`); the reference of `LOOP ... REFERENCE INTO` is not in it.
- **A name that is an obsolete keyword, at the start of a statement** -
  abapOpenChecks reports *DEMAND is obsolete* for `demand = 12000.`, an
  assignment to an attribute called `demand` (a sample of custom-controls,
  twice). The check reads the first word, and the
  finding cannot be suppressed with a pragma or a pseudo-comment. Do not name
  a variable or an attribute like a statement keyword - obsolete ones
  included (`demand`, `supply`, `compute`, `refresh`, `pack`, `local`).
  Gate: open.

## 4. Downport and transpile — one source, three targets plus a JS runtime

**Gate: this repo** — `npm run verify` builds all three targets and runs the
transpiled tests. Nothing here is a linter rule and nothing here should be: the
downport is a build of this repository, not a property of somebody's app.

Every framework file is downported to 7.02 (`npm run auto_downport`) and
transpiled to JS (`npm run auto_transpile`), and is linted against
`check` (standard ABAP) and `check:cloud`. A construct can be valid ABAP and still
break one of those four.

**Backlog:** open-abap · core-seo-interface-implem-get-all

- **An empty table in the XML** (`<DATA/>`, `<DATA></DATA>`) left the rows of
  the `RESULT` target, and a table with rows appended to them. open-abap-core
  clears a table target before it reads the rows from
  open-abap/open-abap-core#1398 on (merged 2026-12-16).

- **A `REF TO data` inside a structure or a table line** came back from
  `CALL TRANSFORMATION id` without its type, so `ASSIGN ref->* TO <table>`
  failed. open-abap-core covers it from open-abap/open-abap-core#1400 on
  (merged 2026-12-16): the heap element carries the type and a generic
  `REF TO data` is created with it; types local to a program or method and a
  reference that is already bound are not covered.

- **`CALL METHOD (name)=>meth` with an absolute type name** (`\CLASS=ZCL_X`)
  did not resolve in the transpiled runtime; abaplint/transpiler#2337
  (merged 2026-12-09, in 2.15.1) resolves it.
- **`cl_abap_matcher=>create( )` and `replace_all( )`** were missing in
  open-abap-core. open-abap/open-abap-core#1345 and #1378 added them; a host
  that bundles an older core (@abap2ui5/node-runtime 1.148.0) still stops on
  `Method "create" not found`.
- **A negative half assigned to a packed field rounds towards zero** in
  @abaplint/runtime before 2.14.40 (`p = -10 + -5 / 10` with `DECIMALS 0` is
  -10, not -11). The transpiler covers it from abaplint/transpiler#2209 on
  (runtime 2.14.40); a host on an older runtime still sees it.

- **A parameter DEFAULT naming an inherited constant called `true` or `false`**
  (`IMPORTING mode TYPE i DEFAULT false`, the constant from the superclass)
  was transpiled to `$false`, a `ReferenceError` once the parameter is
  omitted; other names were fine. The transpiler covers it from
  abaplint/transpiler#2321 on.

- **`CREATE OBJECT ... EXCEPTIONS` dropped the clause in the transpiled code**:
  a classic exception raised by the constructor ended the run as
  `ClassicError` instead of setting `sy-subrc`. The transpiler covers it from
  abaplint/transpiler#2322 on.

- **`ALPHA = OUT` in a string template keeps the length of the value, on a
  system as transpiled.** `|{ `0000004711` ALPHA = OUT }|` is `4711` followed
  by six blanks. The keyword documentation (7.51, `format_options`, ALPHA):
  without `WIDTH` the result has the length of the original field, including
  trailing blanks - or of a `c`, `n`, `d` or `t` target when the expression is
  the only content of the template. A key or a message text built from it
  carries the blanks; cut them yourself. Found in abap-util's edit mask
  helper, which does (`shift_right( val = ... sub = ` ` )`); its transpiled
  test was right to fail.
- **`CALL TRANSFORMATION id` of objects that refer to each other** hung in
  open-abap-core before open-abap/open-abap-core#1383 (a cycle recursed until
  the request died, and one object held in two places came back as two).
  open-abap-core covers it from that change on; a host on an older
  open-abap-core still sees it.

- **`CALL TRANSFORMATION id ... RESULT data = itab` does not empty a table
  for an empty node in the transpiled runtime.** The asXML of an empty table
  is `<DATA></DATA>`; read back into a table that has rows, the rows stay
  (measured 2026-12-01 for a table of strings and one of structures; an
  elementary field is overwritten). Code that restores state from a document
  it wrote earlier gets the rows the object has grown since: a report of
  abap2UI5-addons/abap-cloud-gui summed "420" in its second run where the
  first said "210". `CLEAR` the target before the call - right on a system as
  well, where a node that is missing leaves the target alone.
- **`VALUE #( )` for a parameter typed `REF TO object` was not downported before abaplint 2.120.142.**
  `take( app = VALUE #( ) names = VALUE #( ( `A` ) ) )`: `abaplint --fix` at
  v702 moves the table constructor into a temporary and leaves the reference
  one where it stands, so the 7.02 gate fails with `parser_error` on the
  statement and nothing names the constructor (measured 2026-12-01, abaplint
  2.120.125; with `REF TO <class>` the same call is downported). Found in two
  unit tests of abap2UI5-addons/ui-toolkit - declare a reference variable and
  pass that. The downport writes the temporary itself from abaplint 2.120.142
  on (abaplint/abaplint#5048, measured 2026-12-11).

- **A test guarded with `IF sy-sysid = 'ABC'. RETURN.` never runs under `npm run unit`** -
  `ABC` is the fixed `sy-sysid` of `@abaplint/runtime`, so the guard is a Node skip in
  disguise, and one that `abap_transpile.json` does not list: the suite reports the
  method as run. Nine tests in `src/99` sat behind it (2026-10-12); seven pass on Node
  with the guard gone, the two that do not are in the skip list with their backlog
  item. Skip through the config, which names the reason, never through `sy-sysid`.
  The same inventory found five runtime gaps that each keep one test off Node - a
  lower-case dynamic type name in `CREATE DATA … TYPE (name)`, an `ASSIGN COMPONENT`
  name with a dash in it, `cl_abap_refdescr=>create( )` without `kind`,
  `cl_abap_tstmp=>add( )` dropping the fraction of a `timestampl`, and
  `describe_by_data_ref( )` on a reference to a reference - every one written up in
  the backlog with the fix, measured in memory against the transpiled tree. All
  five are fixed upstream and pinned here since 2026-10-13 (`@abaplint/runtime`
  2.14.5, open-abap-core `9c1271b`), and the tests they kept off Node run. Two
  in-code probes were dead: `CREATE OBJECT TYPE ('CL_ABAP_ZIP')` and
  `describe_by_name( 'DFIES' )` both succeed in open-abap-core, so the tests behind
  them run in full.

- **A `timestampl` from `GET TIME STAMP` is noisy in the runtime, and on a
  `:00` second it is not a time.** `@abaplint/runtime` fills the long stamp by
  adding the milliseconds as a JS double to a 21-digit value, and the copy of a
  short `timestamp` into a `timestampl` takes the same double (abaplint/transpiler#1962).
  The noise stays inside the second until the clock is on a whole minute with
  0 or 1 ms: then `20261014103400` arrives as `…103399.9990784`, the ISO text
  reads `10:33:99`, and `cl_abap_tstmp=>add( )` / `subtractsecs( )` die with a
  JS `RangeError: Invalid time value` that no `CATCH` sees. It cost the release
  of 1.147.0 its first backend-prebuilt run (2026-10-14, `npm run unit` at
  05:34:00 UTC in `zcl_serializer_live`'s `test_sweep_expiry`); the same tree
  was green minutes before and after. So a unit test that fails once and
  passes on the re-run, with that stack, is this and not the change under
  test. A test that needs a clock should take a literal stamp or a whole hour
  (those copy exactly) rather than `time_get_timestampl( )` on a runtime
  older than the two fixes; the production sweep on such a node runtime is
  exposed the same way, about two in sixty thousand sweeps. Both halves are
  fixed upstream: GET TIME STAMP with abaplint/transpiler#2012
  (`@abaplint/runtime` 2.14.11), the copy with #1962 (2.14.41, the lock here
  since 2026-11).

- **Never put a 7.02 built-in function inside a table-expression key.** This is
  the sharpest case in this section, because all four checks were green and a
  user's system was not. `line_exists( mt_names[ table_line = to_upper( is_node-name ) ] )`
  is valid at v750; the downport rewrites it to
  `READ TABLE mt_names WITH KEY table_line = to_upper( is_node-name )`, carrying
  the call over verbatim, and a `WITH KEY` operand is not a general expression
  position before 7.40. A built-in function is only *read* as one where a string
  expression is allowed, so 7.02/7.31 falls back to the only other reading of
  `name( … )` — a functional method call — and the class pool dies with
  `SYNTAX_ERROR`, "method TO_UPPER is unknown". That class is
  `z2ui5_cl_ui5_client`, so every app on the system was down (#2664).
  **Hoist the call into a variable on the line above**; a plain assignment IS an
  expression position at 7.02, so the variable is the whole fix. Same for a
  `WITH [TABLE] KEY` you write yourself and for an internal-table `WHERE`.
  *Not* affected: a functional **method** call in those positions (that reading
  is what 7.02 already applies), and the pre-7.02 built-ins — the same
  downported method has `READ TABLE lt_parts INDEX lines( lt_parts )` ten lines
  above the failure and the compiler accepted it.
  **The downport hoists it now.** abaplint/abaplint#4272 (2.120.46, pinned here
  at 2.120.52) lowers `line_exists( tab[ k = to_upper( x ) ] )` into
  `temp1 = to_upper( x ).` plus `READ TABLE tab WITH KEY k = temp1`, so the
  table-expression shape is safe at the version this repository builds with -
  measured on it, and `check:downport` no longer reports that shape.
  **Gate:** abaplint's `check_syntax` at v702 reports the `READ TABLE …
  WITH [TABLE] KEY` operand (abaplint/abaplint#4432, from this catalogue,
  2.120.76) and the predicate operand below (#4811) - in the 702 lint of
  `npm run downport`, which fails on them. `npm run check:downport` over
  `src/` keeps what it does not report on 2.120.125 (measured 2026-11-29):
  the key of `DELETE TABLE … WITH TABLE KEY`. **The `WHERE` of an internal
  table is no such position**: abapGit, on 7.02 for years, has `LOOP AT …
  WHERE table_line = to_upper( iv_extra )` in `zcl_abapgit_object_fugr`. It
  had been assumed from the `READ TABLE` key, never measured; the gate
  dropped it and abaplint/abaplint#4989 was closed on that evidence
  (2026-12-07).
  **A third position, same cause: the operand of a predicate expression.**
  `condense( val ) IS INITIAL` answers `Unexpected operator "IS"` on 7.02 —
  the name is only read as a function where a string expression is allowed,
  and the compiler falls back to reading it as a method call (bit us in
  `z2ui5_cl_ui5_handler=>request_parse_body`, 2026-09-16). Same fix: a
  variable on the line above. `check:downport` decided it until 2026-11-29;
  abaplint's v702 `check_syntax` reports it now ("cannot be the operand of IS
  INITIAL").
- **An object name over 25 characters breaks the namespace rename.** There is a
  fourth target, and it is easy to forget because nothing in `src/` mentions it:
  `build-rename.yaml` produces the `rename_<name>` branches for a consumer who
  needs a different namespace, by running `abaplint --rename` with
  `^z2ui5(.*)$` → `<namespace>$1`. The placeholder the PR gate renames to,
  `znamespace`, is the **worst case the workflow allows** — 10 characters, five
  more than `z2ui5` — so an object name of 27 characters becomes 32 and ABAP's
  30-character limit refuses it. abaplint up to 2.120.126 stops the whole
  rename with a bare `Error: Name not allowed` and no file name, so the message
  does not say which object it choked on; the line above it in the output does.
  From abaplint/abaplint#4810 on (merged 2026-11-29, after 2.120.126) it
  checks every new name before renaming anything and lists each one that is
  too long, with type, old and new name and the limit. Since
  abaplint/abaplint#4966 a `rename.names` entry gives one object (or a
  function module) a name of its own, so a single long name can be shortened
  by hand.
  **Every object name in `src/` must be 25 characters or less.** The rule is
  written down in `.github/abaplint/rename.jsonc`'s own header — and it is worth
  reading that file before adding an object, because the only place the budget
  appears is a comment inside the config that enforces it. Found on
  `z2ui5_if_ui5_app_serializer` / `z2ui5_cl_ui5_app_serializer` (2026-09-19,
  #2772): 27 characters each, the only two objects in the tree over the budget,
  renamed to `z2ui5_if_ui5_serializer` / `z2ui5_cl_ui5_serializer` (23). Note
  what did *not* see it — `check:naming` reads the namespace segment and not the
  length, `check:abapgit` checks that `<CLSNAME>` matches the file name and not
  how long either is, and abaplint over `src/` is green because the name is
  legal until it is renamed. **Gate: `npm run rename`**, which `abaplint.yaml`
  runs last for exactly this reason.
- **Never pass `REF #( <fs> )` of a field symbol typed `c`, `n`, `x` or `p`
  (open length) as an operand.** `bind( REF #( <tab> ) )` with `<tab> TYPE
  STANDARD TABLE` is valid at v750; up to abaplint 2.120.71 the downport
  lowered the operand-position `REF #( )` into `DATA temp17 LIKE REF TO
  <tab>.` plus `GET REFERENCE OF <tab> INTO temp17`, and a 7.02–7.4x system
  refuses the declaration - *"The field "<TAB>" specified under LIKE either
  does not have a type or has a generic type"*, the whole class pool with it.
  Found in two test classes, `z2ui5_cl_ui5_srv_bind` and
  `z2ui5_cl_ui5_srv_model` (2026-09-23), while abaplint's v702 `check_syntax`
  over the downported tree reported 0 issues on that exact line (2.120.52).
  From 2.120.72 on (abaplint/abaplint#4405) the downport writes `TYPE REF TO
  data` for a generic source, and on 2.120.125 `check_syntax` reports 54 of
  66 `LIKE` / `LIKE REF TO` / `LIKE LINE OF` shapes on a generic field
  symbol (measured 2026-11-29) - so the two test classes pass `REF #( <tab> )`
  directly again since that day. The 12 it misses are the field symbols
  typed `c`, `n`, `x`, `p` without a length, for which the downport wrote
  `LIKE REF TO`; abaplint/abaplint#4981 reports those 12 as well and makes
  the downport write `TYPE REF TO data` - released, measured on 2.120.142
  (2026-12-11, all four types reported, 2.120.125 none). Before that
  release, **assign to a typed variable first** - `lr = REF #( <c> ).` with
  `lr TYPE REF TO data`, then pass `lr`. **Gate:** `npm run downport` -
  its `abaplint --fix` run reports all 66 (`check_syntax`, read after the
  fixes); `test.yaml` runs it on every pull request. The step
  `downport-fix.mjs check-generic-like`, which read the output for the four
  types, left with the 2.120.142 pin. Generic
  *parameters* (`val TYPE any`) in the same position are not covered - no
  case yet.
- **Do not let an inline `DATA(…)` take its type from an offset/length
  expression.** `DATA(lv_field) = ls_attri->name+9.` made abaplint's
  `definitions_top` infer `TYPE name`, which is no DDIC type at v702, and
  `auto_downport` exited with an error — the whole downport pipeline, over one
  temporary variable. Inline the expression into its uses instead (`6b80329a`,
  #2268). abaplint 2.120.71 declares such a variable `TYPE c LENGTH <n>`
  (measured 2026-10-09 on a `c LENGTH 30` component `+9`: `LENGTH 21`), so
  this is history on the current pin.
- **Do not combine an inline declaration with a table-typed `VALUE`
  constructor.** `DATA(lt_in) = VALUE STANDARD TABLE OF …` is a `parser_error`
  in the `abap_cloud` config and in the standard one (then `abap_standard`,
  now `abaplint.jsonc`). Declare with `DATA`, then
  assign (`78d4731f`, #2128).
- **`NEW` builds objects, `CREATE DATA` builds data.** The downport lowers
  every `NEW` into `CREATE OBJECT`, also when the target is a data
  reference. ``mr = NEW #( `x` )`` with `mr TYPE REF TO string`, or
  ``mr = NEW string( `x` )`` with `mr TYPE REF TO data`, comes out as
  `CREATE OBJECT mr TYPE string ClassDefinitionNotFound ERROR.`, which is no
  statement at all: a `parser_error` in the downported tree. Without a value
  (`NEW #( )`, `NEW string( )`) it becomes a plain `CREATE OBJECT mr`, which
  `check_syntax` refuses there ("Target must be an object reference",
  "TYPE "string" not found"). Valid at v750, so the source is green and the
  transpiled suite never sees it, because it transpiles the downport. Found
  in a test class of `z2ui5_cl_ui5_serializer` (2026-10-09). Write
  `CREATE DATA mr.` (or `CREATE DATA mr TYPE string.`) and assign through
  `mr->*`. Measured on abaplint 2.120.68 in an isolated project (`downport`,
  `check_syntax` and `parser_error` on, v702; still so on 2.120.71,
  2026-10-09). From 2.120.72 on (abaplint/abaplint#4404, pinned here) the
  downport writes `CREATE DATA` and the value through the reference. **Gate: this repo** -
  `npm run downport` ends red, but read the next entry before trusting
  what it names.
- **After a parser error, the downport stops for the whole file, and the
  next error it names is often not a real one.** The `CREATE OBJECT … ERROR`
  above leaves the file unparseable, and every construct the downport had
  not reached yet stays as 7.40 source. abaplint then reports those at
  v702: `xsdbool( lv_x IS INITIAL )` as a `parser_error`, and
  `xsdbool( lv_x = lv_y )` - two plain names - as a method call with a named
  parameter (*Method importing parameter "LV_X" does not exist*, *method
  parameter "VAL" must be supplied*). That reads like a downport defect of
  `xsdbool` and is not one: on its own, `xsdbool( a = b )` downports to
  `boolc( a = b )` in every position measured (an assignment, a
  `RETURNING` value, a positional and a named argument, object references,
  `<>`, a parenthesized comparison). The order is not the source order
  either. The downport rewrites a statement that does not parse at v702
  before one that does, and `xsdbool( a = b )` parses as a method call. So
  a `NEW` further down the file is fixed first, and the `xsdbool`
  above it is left behind. A test assertion of `z2ui5_cl_ui5_serializer`
  was rewritten into an `IF` for that reason (2026-10-09) and put back once
  this was measured. **Fix the first `parser_error`
  in the file and run the downport again** before you change anything the
  later findings name. Measured on 2.120.68, same setup. **Gate: none** -
  the run is red either way, the trap is in reading it.
- **In a table `VALUE`, every row names every component an earlier row
  named.** The downport builds all rows in one work area and never clears it,
  so after `VALUE #( ( name = 'A' t_sub = lt_x ) ( name = 'B' ) )` row B
  carries A's `T_SUB` - on the 702 branch, and in `npm run unit`, which
  transpiles the downport output. Scalars, structures, an empty row `( )` and
  `BASE` leak the same way; inside a loop even the first row inherits the
  previous pass's last row. FOR rows and a shared prefix are fine. Found
  2026-10-03 in abap2UI5/headless-frontend, whose transpiled run showed a
  nested table in a row that had none, and pinned down with a 17-test repro:
  green transpiled from `src/`, 16 red transpiled from the downport, so the
  transpiler, open-abap and the draft roundtrip are all innocent. Every check
  is green - the source is right, and abaplint up to 2.120.68 does not report
  its own output. Fixed in the downport from abaplint 2.120.70 on
  (abaplint/abaplint#4377): a `CLEAR` plus the shared prefix at each row,
  only where the rows differ in shape. **A repository that pins an older
  abaplint has to write the omitted component out** (`t_sub = VALUE #( )`,
  `qty = 0`) in every row, or keep every row the same shape. Not gated: a
  probe counted 159 constructors across the checkouts (2026-10-03,
  abap2UI5's framework code has none, samples' app overview has one that
  puts the first tile's intro on every tile at 702), and a gate would have
  failed the sample repositories on a bug that is not theirs; samples spells
  its eight constructors out.
- **A `LET` in a `VALUE` without `FOR`, or in a `CONV`, does not survive a
  transpiler before 2.13.98** when it reads 7.40 source: the binding is never declared and
  the statement dies with `ReferenceError: s is not defined` at runtime, not
  at transpile time. `VALUE` with `FOR`, `COND` and `REDUCE` are fine. This
  tree never meets it - `npm run unit` transpiles the downport, which outlines
  the `LET` first - but a host transpiling its own 7.40 classes against
  `@abap2ui5/node-runtime` does. Outline the binding into a `DATA` there, or
  transpile with 2.13.98 or later (abaplint/transpiler#1961). The same
  release sorts `SORT itab BY (name)` by the named component
  (abaplint/transpiler#1960); before it the dynamic component was dropped,
  so the table was sorted by its primary key, or not at all with an empty
  key.
- **A method parameter typed with the generic `TYPE p` breaks the class in
  the transpiled runtime.** The transpiler has no type for it and emits
  `new abap.types.typeTodoPGenericType()` - for a CHANGING parameter, an
  optional IMPORTING one, an EXPORTING one nobody receives, and for the
  class's METHODS metadata. Calling the method dies with `TypeError: …
  is not a constructor`, and so does describing the class, which abap2UI5
  does to every app (`rtti_get_t_attri_by_oref`); `CATCH cx_root` does not
  see a JS `TypeError`. A FORM parameter `TYPE p` and a method parameter
  `TYPE numeric` are fine. Found 2026-10-03 by report2cloud, whose FORMs
  become methods; type the parameter `TYPE p LENGTH … DECIMALS …`, `LIKE`
  the actual, or `TYPE numeric`. Nothing in the four checkouts has one.
  Fixed from `@abaplint/transpiler-cli` 2.14.0 on
  (abaplint/transpiler#1971, pinned here since 2.14.2): the parameter
  becomes a `Packed`. A host on an older transpiler still needs the rewrite
  above.
- **`rescale( )` is not in the runtime before 2.14.4** - `abap.builtin.rescale
  is not a function` at runtime, the transpile is green. Fixed from
  `@abaplint/runtime` 2.14.4 on (abaplint/transpiler#1997, pinned here).
  `round( )` with `dec`, `prec` and every `mode` is in from 2.13.94 on
  (2.13.93 throws `round(), todo, handle decimals` for any `dec` other than
  0 - still the version the MCP server's Node backend installs). On an older
  runtime use `round( )` where the scale of the result does not matter.
- **`substring_after( )` / `substring_before( )` ignore `occ`, `len` and
  `case` in the runtime.** `substring_after( val = path sub = '-' occ = -1 )`
  cuts at the FIRST dash under `npm run unit`, at the last on a system.
  Found 2026-10-08 in abap2UI5-addons/admin-cockpit, whose field-path
  parsing found 1 of 3 business objects. Take the offset from
  `find( val = … sub = … occ = -1 )`, which the runtime does resolve, and cut
  with `substring( )`. Fixed in the runtime from 2.14.3 on
  (abaplint/transpiler#1985, pinned here).
- **`REPLACE ... OF ... WITH` reads its WITH text like a regex replacement in
  the runtime.** `REPLACE ALL OCCURRENCES OF '{' IN s WITH '\{'` leaves `{`
  under `npm run unit` (the backslash of `\{`, `\}`, `\$` is dropped), and
  `$&` / `$$` in the WITH text become the match / `$` - on a system the text is
  inserted as written. The built-in `replace( sub = … with = … )` keeps the
  backslash but has the same `$` patterns. Found 2026-10-08 in
  abap2UI5-addons/admin-cockpit, whose brace escaping for a UI5 attribute
  could not be tested - and a double escape broke a popup on a real system
  unnoticed. Escape for UI5 with `replace( … occ = 0 )` (abap2UI5's
  `escape_literal` does), keep `$` out of literal WITH texts. Fixed in the
  runtime from 2.14.3 on (abaplint/transpiler#1987, pinned here).
- **A `line_exists( )` in an `ELSEIF` is moved in front of the `IF` by the
  downport** - as a `READ TABLE … TRANSPORTING NO FIELDS`, which sets
  `sy-subrc`. An `IF sy-subrc <> 0.` after an earlier `READ` then tests the
  wrong READ on the 702 branch and in `npm run unit`; on 7.50 the source is
  right. Found 2026-10-08 in abap2UI5-addons/admin-cockpit
  (`z2ui5_cl_cockpit_session=>outcomes_of`, a unit test answered "unknown"
  for a draft that exists). Keep a READ's result at once
  (`DATA(lv_found) = xsdbool( sy-subrc = 0 ).`) when the chain has a
  `line_exists( )` / `line_index( )` in an `ELSEIF`. Fixed in the downport
  from abaplint 2.120.72 on (abaplint/abaplint#4401, pinned here): it saves
  and restores `sy-subrc` and `sy-tabix` around the inserted READ.
- **A time or date assigned to a number keeps its digits in the runtime.**
  `lv_secs = lv_time.` (`t` into `i`) is the seconds since midnight on a
  system, and `235930` under `npm run unit` - the same for `int8`, `p` and
  `f`, and for a `d` source (the digits instead of the day count).
  Arithmetic is right (`lv_date_to - lv_date_from`), and so is the other
  direction (`t = i`). Found 2026-10-08 in abap2UI5-addons/admin-cockpit,
  whose test across midnight answered -149490 instead of 70. Compute the
  seconds from the parts, `lv_time(2) * 3600 + lv_time+2(2) * 60 +
  lv_time+4(2)`, which is right on both. **Gate: open** - the source type of
  an assignment is a question for abaplint, not a regex. Fixed upstream: a
  `d` source counts the days since 01.01.0001 from `@abaplint/runtime`
  2.14.2 on (abaplint/transpiler#1977), a `t` source the seconds since
  midnight from 2.14.3 on (abaplint/transpiler#1976, merged 2026-10-09).
  2.14.3 is pinned here (2026-10-10), so both are right under `npm run
  unit`; the arithmetic from the parts stays the form that reads the same
  on every runtime a host may have installed.
- **A packed value with more than 15 significant digits loses its last
  digits when it is assigned to another packed field in the runtime.** A
  `timestampl` (`p LENGTH 11 DECIMALS 7`, 21 digits) set from a string is
  exact, but `lv_b = lv_a.` copies it through a JS double, so
  `20240229235959` becomes `20240229235958.9986304` and `...123000`
  becomes `...122999.9988736` - only values the double happens to hold
  exactly, a whole hour among them, survive. A system copies the digits.
  ajson's `to_timestampl` returns its result by such a copy, so its
  `to_timestamp` finds a fraction in `|{ lv_timestampl }|` and raises
  *Unexpected timestamp format*: `get_timestamp( )` answers 0, and a bound
  table with a `TIMESTAMP` column holding `23:59:59` is refused whole on its
  way back in (`to_abap`) under `npm run unit` and in the node runtime.
  Found 2026-10-08 by the date round trip of `z2ui5_cl_ui5_srv_model`'s test
  class, which uses a whole hour for that reason. Measured on
  `@abaplint/runtime` 2.13.99 and 2.14.0 (`Packed.set( )` hands another
  `Packed` to `this.set(value.get())`, and `get( )` is a `Number`). In a
  test, pick a value the double holds - a whole hour - and never conclude
  from a runtime run that such a copy is wrong on a system. **Gate: open** -
  the fix is in the runtime: from `@abaplint/runtime` 2.14.41
  (abaplint/transpiler#1962, the lock here) the copy is exact; arithmetic
  on a packed field is exact from abaplint/transpiler#2013 (merged
  2026-11-30, in the first runtime release after 2.14.41) - until the lock
  has it, the `set_value_timestampl` skip in `node/setup/abap_transpile.json`
  stays.
- **Text into a `d`, a `t` or an `n` converts differently in the runtime.**
  An empty string assigned to a `d` (`t`) is the initial date (time) under
  `npm run unit`; on a system it is eight (six) blanks - not `IS INITIAL`,
  and ajson writes it back as `    -  -  ` (recorded in
  `z2ui5_cl_ui5_srv_model_in=>delta_apply_scalar`, from a system). A text with
  something other than digits assigned to an `n` keeps it in the runtime
  (`-5` into `n LENGTH 5` is `000-5`) and drops it on a system (`00005`).
  So a test that feeds such a text and expects it to come out initial or
  clean proves nothing about a system: `whole_dates_round_trip` was green
  while a structure written as one value stored blank dates there. Convert
  on purpose instead - `srv_model` clears an empty date before `to_abap( )`
  (`json_to_abap_member`) and refuses a numeric text that is no digits
  (`delta_check_numc`), the same on both. **Gate: open** - the source of an
  assignment is runtime data.
- **Transpiler-specific rewrites from the same PR** — each of these was green
  in ABAP and wrong or unsupported under the JS runtime:
  `SHIFT … DELETING LEADING/TRAILING` → `substring( )`; `CP` used as a
  containment test → `CS`; `IS NOT INITIAL` on an internal table →
  `lines( … ) > 0`; a local class type in `CREATE DATA … TYPE` → `LIKE`.
- **An ABAP name that is a reserved JS word used to break the transpiler.** The
  importing parameter `with` of `c_replace_all` was emitted as `let with = …`,
  illegal in strict mode, and the unit job went red. The fix at the time was a
  `keywords` entry in `node/setup/abap_transpile.json` rather than a rename of
  a public parameter (`e3d8889c`, #2351), and that list grew to seven words,
  each one discovered by a red build. The transpiler escapes every reserved
  word itself since abaplint/transpiler#1840, so the list is gone — do not
  start a new one. A reserved name that still comes out raw is an upstream
  bug and belongs in the transpiler's `DEFAULT_KEYWORDS`, not in a per-project
  option here.
- **A `PARTIALLY IMPLEMENTED` interface in a test double gets no stubs from
  the transpiler.** On a system, calling an interface method the double does
  not implement raises `CX_SY_DYN_CALL_ILLEGAL_METHOD` (ABAP keyword
  documentation, INTERFACES - PARTIALLY IMPLEMENTED; an earlier version of
  this entry claimed "answers initial", which is wrong); the JS runtime
  generates nothing, so the first call to one of them is a
  `TypeError: ... is not a function` inside the method under test instead
  of that exception (abaplint/transpiler#2024 makes it the exception). Found the
  day the MCP server's `run_unit_tests` first ran app-template's starter test
  in the transpiled backend (2026-09-19): its `ltd_client` implemented the six
  lifecycle and output methods, and `view_display( )` called
  `check_app_prev_stack( )`, `_event_nav_app_leave( )`, `_bind( )` and
  `_event( )` on the way — green on a system, red in the runtime. **Implement
  every method the code under test calls**, however trivially (`_bind` may
  answer a fixed token, `_event` its name), and keep `PARTIALLY IMPLEMENTED`
  only for the ones it never reaches. abaplint cannot decide it - which calls
  a test reaches is a question of control flow - and the runtime names the
  missing method, so a failing `run_unit_tests` is the gate.
- **The 702 build did not compile on 7.02 SP13 — six shapes abaplint's v702
  profile passes** (abap2UI5/abap2UI5#2947, found by a user on ECC 6.0 EHP5,
  SAP_BASIS 702 SP13, who fixed the 1.148.0 build by hand). `ASSERT_TRUE` /
  `ASSERT_FALSE` (7.40 - `check_syntax` resolves `cl_abap_unit_assert`
  against open-abap-core, which has both); `EXPORTING`/`IMPORTING`/`CHANGING`
  in a chained call `a( )->b( CHANGING … )` (the v702 parser accepts it);
  `TYPE int8` (7.50); a built-in function as the `INSERT` operand (read as a
  method call); a line over 255 characters (the downport joins the operands
  of a multi-line `&&` inside `VALUE #( )` into one, and the 7.02 editor cuts
  it on import); and a generated statement of ~400 lines, which the 7.02
  class scanner refuses - abapGit then creates an empty class shell
  (`generate-guide-class.mjs` now closes the chain every 80 operands).
  **It came back in 1.151.0** (abap2UI5/abap2UI5#3074): only the guide
  generator was fixed, `tools/app2abap/trans2abap.js` still closed its
  chain every 400 LINES, and `z2ui5_cl_ui5f_bundle`, `_cc` and `_devtools`
  - statements of 311 to 441 operands - did not compile on 7.02. It closes
  at 80 operands now, and `check:abapgit` (`operands`) fails any statement
  in `src/` that joins more than 90 operands with `&&`, whatever wrote it.
  Measured: 82 import (the guide class), 311 and up do not.
  **Gate: this repo** — the downport rewrites `assert_true/false( x )` into
  `assert_equals( exp = abap_true/abap_false act = x )` (`assert-bool` in
  `node/setup/downport-fix.mjs`, main keeps the idiomatic call; it leaves no
  blank before a line break, so the output needs no whitespace strip - that
  step of the script is gone since 2026-11-29), and
  `check-702` in the same script fails `npm run downport` on a call that
  step left behind, read from the OUTPUT. The other four are abaplint's
  (measured 2026-11-27 with 2.120.120, the comment above `check-702` has
  the list): the downport outlines the object of the chained call and the
  function in front of `INSERT`, and `abaplint --fix` fails on `TYPE int8`
  (`check_syntax`) and on a line over 255 characters (`line_length` in
  `abap_702.jsonc`, read after the fixes). In `src/`: `TYPE p LENGTH 16
  DECIMALS 0` for a big integer, a long `&&` chain as a plain statement
  before the `VALUE #( )`. The seventh finding was a
  runtime dump on that kernel: offset/length access (`iv_name+lv_off(3)`) on
  a parameter bound to a component of a dereferenced data reference raised
  `GETWA_NOT_ASSIGNED` in `check_alias_capable`; `substring( )` does not. No
  script decides that one - read for it where a `->*` component is passed on.
- **`xsdbool`, never `boolc`** — the downport converts `xsdbool` to `boolc`
  automatically, so writing `boolc` yourself breaks in the other direction.
  **abaplint — `prefer_xsdbool`** decides it (measured on 2.120.52).
- **Not every released class is released in ABAP Cloud.**
  `CAST cl_abap_elemdescr( … )->get_ddic_field( )` is not, and
  `z2ui5_cl_pop_table` had to derive the label from `absolute_name` plus a
  context helper instead (`bc230abe`). Framework code reaches system
  functionality only through `z2ui5_cl_ui5_util_context` for exactly this reason.
- **What the downport rewrites since 2.120.99 - and where it still stops.**
  Giving 15 addons a `702` branch (2026-11-02) turned up twelve constructs
  `abaplint --fix` left unchanged, wrote wrong, or changed in meaning; all
  twelve are fixed upstream (abaplint/abaplint#4507-#4509, #4512-#4520) and
  in every `@abaplint/cli` from 2.120.99: `IS INSTANCE OF`, WHERE with
  `UP TO`, `SELECT SINGLE FROM ... FIELDS`, `MOVE-CORRESPONDING` /
  `CORRESPONDING #( )` between tables, `CORRESPONDING #( ... EXCEPT )`,
  `CLEAR itab[ ... ]-comp`, `CREATE DATA ... WITH EMPTY KEY`,
  `INSERT dbtab FROM @( VALUE #( ... ) )`, `@` on cursor statements, an
  inline READ TABLE target of a void type, a table expression behind a guard
  in an IF's `AND`/`OR` chain, and `CONV #( )` at a generic parameter. Each
  fix is scoped, and outside the scope the old form is still the safe one:
  `CASE TYPE OF` (only IF/ELSEIF/CHECK get the cast); a guarded table
  expression in `ELSEIF`, `WHILE`, `COND`/`SWITCH` (read before the
  statement, guard or not - write `VALUE #( itab[ n ] OPTIONAL )` or a
  nested IF); `EXCEPT` on tables or with `BASE`/`MAPPING`;
  `MOVE-CORRESPONDING` into a sorted or hashed table or `EXPANDING NESTED
  TABLES`; `CONV #( )` at a `c`/`n`/`x`/`p` parameter; and an inline
  declaration of a void type that is no READ TABLE target - the downport
  now reports it ("Cannot downport, ... is void") instead of staying silent.
  A repository that pins an older `@abaplint/cli` still needs the 7.02 form
  for all twelve. What a downported table expression runs when no row is
  found is the downport rule's option `tableExpressionNotFound`
  (abaplint 2.120.125; the default raises `CX_SY_ITAB_LINE_NOT_FOUND`, which
  7.02 does not have) - `.github/abaplint/abap_702.jsonc` sets
  `ASSERT 1 = 0.`, which replaced the text rewrite `syfixes` (2026-11-29). A
  repository on an older `@abaplint/cli` still rewrites the output itself.

- **`ASSIGN COMPONENT name OF STRUCTURE <tab>[ n ] TO <fs>` assigns the ROW
  under the transpiler** (found 2026-11-24, `ltcl_06_fast_json->ns_*`): the
  table expression is read into `<fs>` and the component is never taken, so a
  `CLEAR <fs>` that follows clears the whole row - green on a system, a wrong
  test on Node. Read the row first (`READ TABLE <tab> INDEX n ASSIGNING
  <row>`), then `ASSIGN COMPONENT ... OF STRUCTURE <row>`. No gate: the
  statement is valid ABAP and right on every release.

- **An interface attribute and the transpiler: four differences in one
  test class** (found 2026-11-24, `z2ui5_cl_ui5_srv_model`
  `ltcl_07_intf_attr`, when interface attributes became bindable).
  (1) The transpiled RTTI lists **no `ALIASES`** among a class's attributes
  (`cl_abap_classdescr->attributes` holds `LIF~ATTR` only), where a system
  lists the alias as an attribute of its own - so a test that expects the
  alias row is red on Node and one that expects the interface row is red on
  a system; assert what both share (one row, one path for both spellings).
  (2) `NEW lif_x=>ty_t( ... )` of a type of a LOCAL interface is downported
  to `CREATE OBJECT ... TYPE lif_x` (a check_syntax error of the downported
  tree; the downport writes `CREATE DATA` for `NEW` of a data type since
  abaplint/abaplint#4819 and #5013, merged 2026-12-08). (3) The runtime refuses `CREATE DATA ... TYPE lif_x=>ty_t`
  (`CX_SY_CREATE_DATA_ERROR`) - write `CREATE DATA ... LIKE` a typed
  attribute. (4) `xsdbool( ... ) + xsdbool( ... )` is left unparsed by the
  downport (a parser_error its lint reports in `node/downport` - read that
  line of the log, the step itself does not fail on it). No gate: all four are valid ABAP; the downport's own
  lint names (2) and (4), the unit run (1) and (3).

- **Two table expressions the 702 downport gets wrong** (found 2026-11-25,
  when READ TABLE and APPEND were forbidden across the repositories).
  (1) `REF #( itab[ ... ] OPTIONAL )` is lowered to `READ TABLE ...
  ASSIGNING` + the not-found statement (`ASSERT 1 = 0`, the
  `tableExpressionNotFound` of `abap_702.jsonc`) - the OPTIONAL is dropped, so a row that is not found
  aborts on 7.02 where the source returns an initial reference. Write
  `ASSIGN itab[ ... ] TO <fs>` and test `IS ASSIGNED` (`UNASSIGN` first in a
  loop), or `line_exists( )` before `REF #( itab[ ... ] )`. `VALUE #( itab[
  ... ] OPTIONAL )` is lowered correctly. The same gap hits a bare
  `x = line_index( itab[ ... ] )`: it becomes `READ TABLE ...` + `x = sy-tabix`
  without a `sy-subrc` check, so a missing row gives a stale index instead
  of 0 - call it only after `line_exists( )`. (2) `itab[ KEY primary_key
  COMPONENTS ... ]` comes out as `READ TABLE ... WITH KEY KEY primary_key
  ...`, which does not compile - name the components without the key name
  (they cover the unique key, the read is the same) or keep `READ TABLE ...
  WITH TABLE KEY` on a release without the fix. Reproduced with abaplint
  2.120.120. (1) is fixed upstream by abaplint/abaplint#4820 (merged
  2026-11-27, `line_index( )` is 0 when the row is not found); (2) by
  abaplint/abaplint#4822 (merged 2026-11-29, after 2.120.126): `KEY
  primary_key` becomes the free key `WITH KEY k = 1`, `KEY sec COMPONENTS`
  becomes `WITH KEY sec COMPONENTS`, and `KEY sec INDEX 1` keeps its key as
  `INDEX 1 USING KEY sec` - until the pin takes it, the downport's own lint
  catches the broken form.

- **A text literal row of `VALUE` downported to `INSERT '<literal>' INTO
  TABLE`** (found 2026-11-26). `lt_src = VALUE #( ( '<h2>Menu</h2>' ) )` for
  a table of `c LENGTH 255` came out as `INSERT '<h2>Menu</h2>' INTO TABLE
  temp2.` up to 2.120.125, and the v702 `check_syntax` refuses it on purpose
  ("Types not compatible": an insert through the table key does not convert
  the literal, `VALUE` does). Fixed in 2.120.126 (abaplint/abaplint#4816):
  the literal is assigned to the row work area, which is inserted.
  abap2UI5-addons/abap-cloud-gui still exempts its two generated samples
  `z2ui5_cl_cgui_r2c_25` / `_40` from its 7.02 gate (`noIssues` in
  `.github/abaplint/abap_702.jsonc`, since `fbed492`) - it can go once its
  lock is on 2.120.126 or later (2.120.125 on 2026-11-30).

- **Two the split of `z2ui5_cl_ui5_srv_model` ran into (2026-11-28)**, when its
  out, in and draft parts moved into classes of their own. (1) **A dynamic
  name belongs to the class that executes it.** The draft restore assigns the
  app's attributes with `ASSIGN (`MO_APP->` && path)`; moved to a class without
  an attribute `MO_APP`, every ASSIGN failed, no reference was put back, and a
  bound `REF TO data` string came out of the draft as `payl`. The bodies were
  byte-identical to the originals, abaplint and `check_syntax` were green -
  the name sits in a string. Before moving a method, grep it for `MO_APP->`,
  `ME->` and every other attribute spelled inside a literal or template; the
  new class needs that attribute under the same name. (2) **The transpiled
  runtime resolves a dynamic attribute name against PUBLIC attributes only**:
  it evaluates `this.<name>`, and a private attribute is a JS `#field`. So the
  same ASSIGN against a PRIVATE `mo_app` works on a system and fails in `npm run
  unit` - declare such an attribute `PUBLIC ... READ-ONLY`
  (`z2ui5_cl_ui5_srv_model_db=>mo_app`). Gate: the unit suite caught both
  (`ltcl_stored_rows->model_json_identical` of the serializer); a script could
  not tell which literal is a dynamic name.

- **`NEW a( NEW b( p = x ) )` breaks the 702 downport**: the downported
  `CREATE OBJECT` hands the inner constructor's parameters to the outer one
  (`constructor parameter "ATTRI" does not exist`, found 2026-11-28 in the
  serializer's tests). Create the inner object into a variable first. The
  downport's own lint reports it; `npm run check` does not.

## 5. Runtime — green here, wrong there

**Gate: mostly open.** Three entries have moved: **linter —
`live-event-roundtrip`** (a `liveChange` that drops events under fast input),
**`obsolete-binder`/`obsolete-model-update`/`obsolete-frontend-event`** (API
that is accepted and no longer evaluated) and **`non-released-api`** (naming
anything outside `src/02`).

The sharpest case of this whole file was a class that BUILDS its view with
the frozen `z2ui5_cl_xml_view`: the linter skipped it entirely — the run ended
with `no checkable app classes` and exit 0, which reads like approval while
nothing had been looked at. **`frozen-view-builder`** reports it (0.2.0), and
from 0.13.0 on that is no longer its only finding: such a class is judged by
every rule that needs no view — the `obsolete-*` and lifecycle rules included
— and **`removed-api`** reports a name the framework removed (an error) or
moved (a warning), with the release and what to write instead. No view rule
runs on it still: `page( )` and `button( )` are not reconstructed.

The rest needs a running system with real data and is written down here
precisely because no gate will catch it.

- **A table assignment that makes a unique key a duplicate is a runtime error,
  not an exception.** `<sorted_or_hashed> = <standard>` raises the
  non-handleable `ITAB_DUPLICATE_KEY` when two rows meet on a unique primary
  key (ABAP keyword documentation, "Conversion Rules for Internal Tables") -
  `CATCH cx_root` around it never runs on a system, while the transpiled
  runtime throws something catchable and the unit test passes. Found
  2026-11-30 in `z2ui5_cl_ui5_srv_model_in=>delta_apply_keyed` before it
  shipped. Fill the target row by row with `INSERT ... INTO TABLE` and test
  `sy-subrc` (4 on a duplicate) instead.

- **A syntax error is not an exception — `CATCH cx_root` does not stop it.**
  A class with a syntax error that is loaded at run time ends the request with
  the runtime error `SYNTAX_ERROR`, a short dump. No `TRY` around the call
  catches it. abap2UI5's roundtrip monitor "failed open":
  it caught everything a monitor raised and every class that could not be
  instantiated. Then a half-activated pull of abap2UI5-addons/admin-cockpit
  (2026-10-06) left `z2ui5_cl_cockpit_setup` with a syntax error (section 2,
  the database work area), and every abap2UI5 app answered *"500 Internal
  Server Error - Syntax error in program Z2UI5_CL_COCKPIT_SETUP"*. Nobody had
  opened the cockpit. The monitor was called automatically once its class
  existed. The fix is not a better `CATCH`. The framework no longer calls a
  monitor unless the installation switches it on (`check_monitor_active` in
  the user exit's `set_config_http_post`). Code that runs automatically
  inside every request has to be opted into, never just installed. A
  "never raises" promise covers exceptions, not syntax errors.
- **`cl_abap_tstmp` raised on the system and ran under the transpiler.**
  `z2ui5_cl_cockpit_setup=>now_minus_seconds` (abap2UI5-addons/admin-cockpit)
  called `cl_abap_tstmp=>subtractsecs( tstmp = now( ) secs = seconds )`,
  where `now( )` is a method returning `timestampl`. On a user's system
  (2026-10-06) the first screen after the administrator claim failed with
  *CX_PARAMETER_INVALID_TYPE - "Parameter TSTMP has invalid type"*. The
  exception was not declared, so the request ended in a 500. open-abap's
  `cl_abap_tstmp` takes the same call without complaint, so the transpiled
  unit run and every lint stayed green. Why the system refused it is not
  measured: the argument was a functional call, not a variable typed
  `timestampl`. The fix leaves the class out. It converts with `CONVERT TIME
  STAMP … INTO DATE … TIME …`, does the arithmetic on the date and time of
  day, and converts back (`ts_minus_seconds`, with a test across midnight
  and year end; abap2UI5-addons/admin-cockpit#8). Treat `cl_abap_tstmp` like
  any API whose type checks only a system runs. If you call it, pass a
  variable typed exactly `timestamp` or `timestampl`, and test on a system,
  not only under the transpiler. **Gate: open.** A rule would need the
  system's own type check of `cl_abap_tstmp`, which nobody has measured yet.
- **After `ASSIGN`, check `IS ASSIGNED` — not `sy-subrc`.** A 7.40 SP7 system
  ran every abap2UI5 app into an endless loop because `sy-subrc` was still `4`
  from an earlier `READ TABLE` when `attri_get_val_ref` tested it: the dynamic
  `ASSIGN (lv_name)` sat in a branch that had not been taken, and on that
  release a successful `ASSIGN` did not reset it either. Reported by a user
  (#1937), fixed by testing the field symbol instead (`41890d59`):
  ```abap
  IF <attri> IS NOT ASSIGNED.
  ```
  The transpiler is more forgiving about `sy-subrc` than the release range this
  repository ships to, so no test here can reproduce it.

  **But `IS ASSIGNED` is not a blind replacement.** A FAILED `ASSIGN` leaves the
  field symbol bound to whatever it pointed at before — verified in
  `@abaplint/runtime`'s `assign`, where every failure path sets `sy-subrc = 4`
  and returns without clearing the target. Inside a `LOOP`, or anywhere the
  same symbol was already assigned, `IS ASSIGNED` therefore reads TRUE for a
  failure, which is worse than the bug it replaces. `UNASSIGN <fs>.` before the
  `ASSIGN` where that can happen. Measured across the four repositories
  (2026-08-17): **42** sites take the drop-in, **17** are inside a loop and
  **2** re-assign — about one in three needs the `UNASSIGN`. The #1937 fix
  itself is a simple case: `<attri>` is declared at method start and assigned
  in two mutually exclusive branches.
  Gated by abaplint — `subrc_after_assign`, from 2.120.75 on
  (abaplint/abaplint#4417, written from this repository's backlog), on in
  `abaplint.jsonc`. It replaced the script gate this repository ran for it: on
  2.120.75 it reports the same 16 sites as the detector that gate ran (11 in
  the frozen `src/99`, 5 in the mirrors `src/00/01` and `src/00/02`), and none
  in the packages the ruleset reports on. The `UNASSIGN` half is gated inside
  a loop — `is_assigned_in_loop` (abaplint/abaplint#4442, from the same
  backlog), on in `abaplint.jsonc`, reports an `IS ASSIGNED` after a
  `READ … ASSIGNING` or `ASSIGN` in a loop with no `UNASSIGN` before it.
  Outside a loop, a symbol that was already assigned stays a review point.
- **An object name inside a string literal is not a reference — a rename sweep
  will get it wrong and nothing will notice.** `#2564` renamed `z2ui5_cl_exit`
  to `z2ui5_cl_ui5_user_exit` and carried the rename into the *interface*
  literal of `get_user_exit_class`, which became `Z2UI5_IF_USER_EXIT` — an
  interface that does not exist; the shipped one is `Z2UI5_IF_EXIT`. From that
  commit on, no user exit was found in any system: no configured UI5 bootstrap,
  no theme, no CSP override, no error. Everything stayed green, because the
  lookups behind such literals read SEOCLASS/XCO — neither exists under
  `npm run unit`, so "names nothing" and "customer implemented nothing" produce
  the same empty table. Found by a user whose config class had stopped working.
  Gated by `npm run check:dynamic`
  (`.github/scripts/dynamic-name-gate.mjs`): every `Z2UI5_*` name in a string
  literal must exist under `src/`, with names owned by other repositories listed
  in `EXTERNAL` with their reason. **After any rename, reread the string
  literals** — and when adding a dynamic lookup for something outside this
  repository, put it in `EXTERNAL` rather than silencing the gate.
  **A literal naming an object this repository DOES ship is the other half of
  the same trap.** The namespace rename (`npm run rename`, the build-rename
  workflow, `abaplint --rename`) rewrites references and leaves literals as
  they are, so in a `rename_<name>` installation `` `Z2UI5_IF_APP` `` still
  named the original interface: every app start was refused with "does not
  implement", no exit and no monitor was found. Name a shipped object through
  a typed, unbound reference instead —
  `DATA li_app TYPE REF TO z2ui5_if_app.` and
  `z2ui5_cl_ui5_util_context=>rtti_get_ref_type_name( li_app )` — which the
  rename rewrites. Gated by `npm run check:rename`
  (`.github/scripts/rename-literal-gate.mjs`, production code of
  `src/00`–`src/02`), and `npm run rename` re-runs it over the renamed tree.
- **Never "modernize" `WITH DEFAULT KEY` to `WITH EMPTY KEY` on a table passed
  to a classic function module.** The key is part of the table type; an
  incompatible one makes `CALL FUNCTION` fail at runtime, silently when it sits
  inside a `TRY … CATCH` / `EXCEPTIONS` guard. Concrete case and the reason it
  must stay: the comment above `lt_impl` in
  `z2ui5_cl_ui5_util_context=>rtti_get_classes_intf_std`, which passes the table to
  `SEO_INTERFACE_IMPLEM_GET_ALL` — with `EMPTY KEY` it returns no implementers
  and user-exit discovery breaks without an error.
- **An unevaluated EML failure poisons the whole LUW.** In RAP, a failed EML
  statement whose `FAILED` is neither evaluated nor rolled back marks the
  transaction for abortion, and *every later statement in the same request*
  aborts — the request ends in `CX_SADL_DUMP_APPL_MODEL_ERROR` and the user
  sees the SAP 500 page, far away from the statement that caused it.
  `abap2UI5/samples-stack` `f7f0a02`: a `Discard` issued for instances that had
  no draft, deliberately ignoring `FAILED`, took down the whole data
  regeneration. Read first, act only on what exists, evaluate `FAILED`, and
  `ROLLBACK ENTITIES` when it is filled.
- **RAP action derived types have `%key`, `%is_draft` and `%pky` — but no
  `%tky`.** `EXECUTE … FROM VALUE #( ( %tky = … ) )` does not compile:
  *"No component exists with the name %TKY"*. Entity derived types (`READ`,
  `DELETE`, the response structures) do have it, which is why only the
  `EXECUTE` statements were flagged and the `READ ENTITIES` in the same class
  was not. `cebe6bd`.
- **`DELETE itab INDEX sy-tabix` inside a `LOOP AT` over the SAME table
  deletes whatever row `sy-tabix` names when the statement runs.** The loop
  handles the deletion of its current row - the next pass is the row after
  it - but `sy-tabix` is the loop's index only until another statement in
  the body writes it: an inner `LOOP`, `READ TABLE`, `APPEND`, `INSERT`,
  `COLLECT`, a method that does any of these.

      LOOP AT tab INTO DATA(row).
        LOOP AT row-items INTO DATA(item) WHERE flag = abap_true.
          DELETE tab INDEX sy-tabix.     " sy-tabix is the index in row-items
          EXIT.
        ENDLOOP.
      ENDLOOP.

  Where the overwritten `sy-tabix` is positive, nothing dumps: the statement
  deletes another row and the result looks plausible and is WRONG. Where it is
  **0** - an inner `LOOP` that found nothing - index 0 is a short dump, and
  `TABLE_INVALID_INDEX` is the ABAP runtime error's own name for it. (`DO`
  sets `sy-index`, not `sy-tabix`.) When nothing in the body writes
  `sy-tabix`, the statement deletes the right row, and the next change to the
  body breaks it without a sign.

  Found by an e2e interaction driving samples-controls' app 352, whose
  `listClose` round-trip answered HTTP 500 with that error (2026-08-17).
  **Do not read that as the transpiler being stricter than a system** — it was
  checked, and it is not: `@abaplint/runtime` 2.13.59's `deleteInternal`
  raises for index 0 and sets `sy-subrc = 4` for an out-of-range one, which is
  what a real system does. The transpiled backend found this because it was
  exercised, not because it judges harder.

  A pattern search then found it **eight times** across the ecosystem: four
  ports in `abap2UI5/samples-controls` (352 twice, 354, 298, 377), three in
  `abap2UI5/samples` (`z2ui5_cl_smp_context`'s `filter_itab` and
  `itab_filter_by_val`, app 070), and one in the vendored ajson
  (`z2ui5_cl_ajson_filter_lib`, upstream — not patched here). Two of them were
  wrong twice over: in `filter_itab` the `sy-tabix` belonged to an INNER loop,
  so the index deleted was another table's.

  Build the result instead — collect what is kept and assign it back. It reads
  as what it does and has neither failure mode. `DELETE itab WHERE …` is fine
  too where the condition can be expressed there; `DELETE itab INDEX sy-tabix`
  right after a `READ TABLE` is correct and common (`z2ui5_cl_ui5_ajs`), which is
  why the shape cannot simply be banned. Gated by abaplint —
  `delete_index_in_loop` (abaplint/abaplint#4418, the read-then-delete form
  excepted), on in `abaplint.jsonc` since the 2.120.75 pin.

- **Three environments, one source.** Code must work on NW 7.02, standard ABAP
  and ABAP Cloud (`check`, `check:cloud`, `downport`). A statement
  that only exists in a newer release passes the default target and fails the
  others.
- **`bundle/webapp/` source must be 7-bit ASCII** — every frontend file is
  embedded verbatim into an ABAP class under `src/01/03/`, where abaplint's
  `7bit_ascii` rule applies. Build non-ASCII runtime strings at run time, never
  as a literal.

### A data reference the framework does not dissolve (2026-12-01)

The framework stores the data references that are PUBLIC attributes of the
app as S-RTTI before it writes the draft, because `CALL TRANSFORMATION id`
refuses a reference to data of a type without a name -
`CX_REFERENCE_NOT_SERIALIZABLE`, "The (Anonymous) data object referenced has
only got a technical type". It finds the attributes of the app. A `REF TO
data` in a line of one of its tables, in a structure, or in another object
the app holds goes into the asXML as it is, and the first request ends in
`APP_SERIALIZATION_ERROR` as soon as it points to a select-option, to a table
declared `DATA ... TYPE STANDARD TABLE OF`, or to a copy made with `CREATE
DATA ... LIKE` of one.

abap2UI5-addons/abap-cloud-gui had both forms: a copy of every field of the
selection screen in the lines of a table of the report, and the copies of a
grid's table and field catalog in the grid object. Nothing saw it until
@abap2ui5/node-runtime 1.152.0, whose open-abap-core refuses such a reference
as a system does - then 28 of the 52 runtime tests of its converter failed on
the first screen. Fixed in abap2UI5-addons/abap-cloud-gui#108: the copies are
text, asXML where an attribute gives the type back and S-RTTI where nothing
does.

- Keep generic data as a PUBLIC `REF TO data` attribute of the app, or as
  text. Never below an attribute.
- The linter's `nonpublic-data-reference` covers the attributes of the app
  class; a component of a line type and an attribute of a held object are
  `data-reference-below-app-attribute` from abap2UI5/linter#243 (merged
  2026-12-11, after v0.13.3) - narrower than the item: a PUBLIC structure and
  an object in a PUBLIC attribute are dissolved by the framework itself.
- A test that never binds a select-option, or only shows tables of named
  types, passes on every runtime. Give the draft test of an app one field of
  each kind.

### Two the transpiled suite cannot see — found by a user's unit-test run (2026-09-02)

- **A failed conversion clears its target on a system.** `<comp> = 'abc'`
  into a packed field, `'seven'` into an integer: the exception
  (`CX_SY_CONVERSION_NO_NUMBER`) is catchable, but the target is already
  initial when the handler runs - and `to_abap( )` clears its container before
  it fills it. The transpiled runtime leaves the target untouched, so "the cell
  is skipped and the old value stands" (`z2ui5_cl_ui5_srv_model_in=>delta_apply_field`)
  held in `npm run unit` and three `z2ui5_cl_ui5_client` tests failed on a
  system with the refused cells at zero. The rule: whenever a write may be
  refused and the old value is promised, copy it aside first and put it back
  in the handler - `main_json_to_attri` already did, the delta path now does.
  From runtime 2.14.3 on (abaplint/transpiler#1986, pinned here) the
  transpiled runtime clears the target too, so `npm run unit` shows it.
- **`ASSIGN dref->* TO <fs>` with a typed field symbol is a runtime error,
  not sy-subrc 4.** A sorted table assigned to a `TYPE STANDARD TABLE` field
  symbol dumps with `ASSIGN_TYPE_CONFLICT` on a system; the transpiler answers
  sy-subrc 4, and `test_skip_sorted_table` was even skipped in Node with a note
  saying the real system takes "the subrc branch". Decide the kind by RTTI
  (`cl_abap_tabledescr->table_kind`) BEFORE the ASSIGN
  (`z2ui5_cl_ui5_srv_model=>check_table_standard`); the skip entry is gone.

### A sorted-table line by field symbol is not a CHANGING parameter

`abap2UI5-addons/admin-cockpit` did not start on a user's system (2026-10-08):

```
Call of the method ADD_SUM of the class Z2UI5_CL_COCKPIT_STATS has failed;
the actual parameter for CS_SUM is write-protected
```

That is `CX_SY_DYN_CALL_ILLEGAL_TYPE`, raised on the initial rendering. Five
methods grouped rows in a `SORTED TABLE … WITH UNIQUE KEY app`, reached the
group with `READ TABLE … ASSIGNING <sum>` (or `INSERT … ASSIGNING <sum>`)
and called `add_sum( CHANGING cs_sum = <sum> )`. Through a field symbol, the
key components of a sorted or hashed line are write-protected. The whole line
is therefore no actual parameter for `CHANGING`, even when the callee writes
only non-key components. Writing `<sum>-cnt` directly is fine.

- **Fix:** read the line `INTO` a work area, call with the work area, then
  `MODIFY TABLE itab FROM wa` (`abap2UI5-addons/admin-cockpit#10`). Or pass
  only the non-key components the callee changes.
- **Why nothing caught it:** the class activated, so the system's syntax
  check accepts it. abaplint 2.120.64 reports nothing with every default
  rule on. The transpiled runtime runs the call (a test method with the same
  shape passes in `npm run unit`). Only a run on a system shows it.
- **Gate: abaplint — `changing_sorted_line`** (abaplint/abaplint#4420), on in
  `abaplint.jsonc` since the 2.120.75 pin. A script could not decide it: it
  needs the table kind behind the field symbol, a type question.

### A namespaced component name is a slash in a path

abap2UI5-addons/table-maintenance failed on the first rendering of its edit
popup on a user's S/4 system (2026-11-24, abap2UI5 1.150.0) with
`MODEL_FAST_PATH_TOKEN_LOST` - for "large" tables only. Large meant MARA and
its kind: a standard table that carries fields of an industry solution or a
customer namespace (`/CWM/XCWMAT`, `/VSO/R_TILT_IND`). The popup builds a
structure at run time with one component per field, so the component is
called `/CWM/XCWMAT`, and the client path `/MS_FIXVAL//CWM/XCWMAT` got an
empty segment. **ajson's `set( )` creates the parents segment by segment but
files the node under the path as written** (`prove_path_exists` drops empty
segments, `split_path` does not), so no parent walks to it and `stringify( )`
leaves it out - silently for a scalar, loudly for a table on the fast path.
UI5's `JSONModel` stops resolving at the empty segment too. Fixed at the
name: `z2ui5_cl_ui5_srv_bind=>get_client_name` makes the namespace a segment
of its own (`/MS_FIXVAL/CWM/XCWMAT`), and the fast path falls back to ajson
for a path it cannot place (`z2ui5_cl_ui5_srv_mdl_out=>json_fast_set`,
`json_fast_check`).

- **Why nothing caught it:** every fixture named its components like an
  ABAP programmer does. Any code that builds a path, a key or a file name
  from a DDIC field or a class name has to be tested with a `/NS/` name -
  `ltcl_06_fast_json->tm_pop_namespaced_fields` is the shape.
- **Gate: none.** Whether a name can carry a namespace is a question of
  where it comes from at run time, not of the source.
- **The second half (same day): a namespaced COLUMN of a bound table.** A
  table row carried the key `"/CWM/XCWMAT"`, and the row template's
  `{/CWM/XCWMAT}` is an ABSOLUTE path in UI5 - an empty cell, and the edit
  went nowhere, without an error anywhere (a consumer's apps over
  /SCWM/ tables). The model now writes a namespace as a level of its row,
  `"CWM":{"XCWMAT":...}` - on the fast path (`json_row_ns`) and on the
  general road, where ajson cannot address a node named `/CWM/XCWMAT`
  (`split_path` again), so the tree is rendered by `json_ns_text` instead of
  moved. Back in, `CWM` is no component: the row delta asks
  `delta_apply_ns`, a whole value `json_ns_to_abap` after `to_abap( )`.
  A template binds `{CWM/XCWMAT}` -
  `z2ui5_cl_ui5_view_builder=>component_path( )` writes it. The tests
  (`ltcl_06_fast_json->ns_*`) build the row types with
  `cl_abap_structdescr=>create( )`: no typed declaration can carry such a
  name.

### Two a clean-up pass broke in a downstream app (2026-11-25)

- **A guard before FOR ALL ENTRIES changes what the statement returns.**
  `SELECT … FOR ALL ENTRIES IN itab` over an EMPTY `itab` ignores the whole
  WHERE and reads every row. ATC and the `unsecure_fae` rule ask for
  `IF itab IS NOT INITIAL` around it - which turns "every row" into "none".
  Usually that is the fix, but code can live on the old behaviour: an input
  handler read its check customizing FAE over the app's scan fields, and the
  apps WITHOUT customized fields (they add theirs at run time) got every
  check class from the empty FAE. After the guard, scanning in them reported
  "No Syntax check Class customized". **When guarding an FAE, decide what an
  empty driver means there**: a lookup for the driver's own rows (guard),
  or "all" (an explicit `SELECT` without FAE in the `ELSE`). Gate: none.
- **An RTTI reference in the app state does not survive the draft.**
  `abap_component_tab` (and any attribute holding `cl_abap_*descr`) is
  serialized without its object references: after the next roundtrip
  `type` is initial and `cl_abap_structdescr=>create( )` raises
  `CX_SY_STRUCT_COMP_TYPE`. A rebuild "from the components" that worked in
  the first roundtrip fails in the second. Take the type from a data
  reference the draft keeps (`CREATE DATA lr LIKE <tab>` over the bound
  `REF TO data`), or rebuild the component table first. Gate: none - the
  transpiled suite keeps objects in memory between "roundtrips".

### segment( ) on an empty string dumps - the runtime returns `` (2026-12-07)

The same pull of the cockpit dumped on the first screen of its problem desk:
`CX_SY_STRG_PAR_VAL`, *Function 'SEGMENT': There is no result for INDEX = 1*,
in `z2ui5_cl_cockpit_desk->load_list` at

```abap
ls_row-ticket = segment( val   = ls_problem-ticket
                         index = 1
                         sep   = ` ` ).
```

for a reported problem that had no ticket yet. ABAP finds no segment in an
empty string, so `segment( )` raises for every index - also for index 1, and
also when the separator does not occur. Nothing static can decide it: whether
`val` can be empty is a question of the data. And a test would not have shown
it either: `segment( )` of @abaplint/runtime 2.14.41 splits with JavaScript's
`split`, which gives one empty element for an empty input, and returns `` -
the empty case passes in `npm run unit` and dumps in a system.

- `segment( )` only where `val` can not be empty, or behind an
  `IF val IS NOT INITIAL`. For "the part before the first separator" use
  `SPLIT val AT sep INTO lv_head lv_rest` - it gives an empty head for an
  empty string and all of `val` without a separator.
- Read every `segment( )` on a field of a database row or of input for this.

Fixed in abap2UI5-addons/app-admin-cockpit `504e419` (`head_of( )`). The
runtime raises `CX_SY_STRG_PAR_VAL` for an empty value since
abaplint/transpiler#2326 (merged 2026-12-08); a runtime before that release
still returns ``.

### Four the transpiled suite passed - found by a unit-test run on a system (2026-12-08)

abap2UI5#3179: `$ABAP2UI5` with all subpackages on an A4H25 system, 9 tests
red while `npm run verify` was green. abaplint could not see any of them -
every statement is valid ABAP, the defect is what it does at run time - and
`npm run unit` could not either, because in each case @abaplint/runtime
behaves differently from the kernel. The three runtime differences were
measured on @abaplint/runtime 2.15.0 with open-abap-core main (5875fae); the
system side is what A4H25 did.

- **A RETURNING value assigned straight into a target of another type is
  converted where `CATCH` does not reach.** `<comp> = io_delta->get_boolean(
  iv_path )` with `<comp> TYPE any` on a numeric field
  (`z2ui5_cl_ui5_srv_model_in`, `delta_apply_field` and `scalar_apply`) ended
  in the runtime error `CONVT_NO_NUMBER` inside a `TRY ... CATCH cx_root`, and
  took the whole test class with it. The runtime raises the catchable
  `CX_SY_CONVERSION_NO_NUMBER`. Where a conversion may fail and is caught,
  take the value into a local of the method's own type first and assign the
  local - then the system raises the catchable exception too. Gate: the
  runtime from 2.15.1 on - abaplint/transpiler#2328 (merged 2026-12-10;
  measured on A4H: also through `CONV`, `VALUE`, `RECEIVING` and a structure
  component; `meth( ) + 1` stays catchable): once that version is pinned,
  `npm run unit` dumps as the system does. No abaplint rule: it would have to flag every functional call
  into a generic target inside a conversion `CATCH`, and the type is only
  known at run time.
- **`ASSIGN (name)` with a `->` path does not look through an
  interface-typed reference into the class.** `ASSIGN ('MO_APP->MI_APP->MV_STRING')`
  with `MI_APP TYPE REF TO z2ui5_if_app` left the field symbol unassigned on
  the system (`z2ui5_cl_ui5_srv_model=>attri_get_val_ref`; tests
  INTERFACE_REF_FOLLOWED, REFRESH_FINDS_LATE_OBJ, SEARCH_REFRESHES_LATE_OBJ,
  INTERFACE_AND_OBJ_TABLE). The runtime follows the JS object and finds every
  public attribute of the dynamic class. The same hop through a `REF TO
  object` worked on the system - `attri_walk_hops` now walks the path one hop
  at a time that way when the direct `ASSIGN` fails. Gate: the runtime
  from 2.15.1 on - abaplint/transpiler#2327 (merged 2026-12-10; through an
  interface reference a dynamic name reaches only that interface's
  components; measured on A4H), once that version is pinned. abaplint does not evaluate a name built at run time.
- **The asXML of a state is not its fingerprint.** `CALL TRANSFORMATION id`
  writes internal object and data-box ids into `<asx:heap>` (`o29`, `d120`);
  after the draft was parsed back and serialized again they differed though
  nothing had changed, so `z2ui5_cl_ui5_app_cont=>db_check_unchanged`'s
  `all_xml_stringify( ) = is_loaded-data` was false and an unchanged timer
  tick got a new draft id (TICK_REPEAT_REUSES_ID, TICK_UNCHANGED_REUSES_ID,
  TICK_REUSES_DRAFT). The runtime numbers the heap from `d1`/`o1` on every
  call, so the strings are identical there. Compare after renumbering the
  heap ids in order of first appearance (`xml_norm_heap_ids`), or compare the
  data, never two serializations as strings. Gate: open.
- **A test that counts calls into global state depends on what ran before
  it.** `ltcl_test_http_response->test_post_asks_exit_once` expected one call
  to the stub exit's POST config and got two: it parked the installed monitor
  *after* injecting the stub, and with no monitor installed `get_monitor( )`
  asks the exit for the POST config itself (`check_switched_on`) - one call
  before `main( )` ran. Green in Node, where - not measured - an earlier test
  presumably left a monitor installed (`gv_installed`), so `get_monitor( )`
  returned without asking. Set every piece of global state a test counts on
  *before* the stub that counts is in place, and do not rely on what an
  earlier test left behind. Gate: open.

**Backlog:** open-abap · core-transformation-heap-ids-per-call

### A REF TO data assigned to a typed data reference (2026-12-08)

An app attribute typed `REF TO string`, `REF TO` a structure or a table type
broke on a system twice per roundtrip, while `npm run verify` was green:

- **After every save** `z2ui5_cl_ui5_srv_model_db=>main_attri_reattach` put
  the detached reference back with `<dref> = lr_detached->ref` - a MOVE from
  `REF TO data` into the typed attribute. A system ends that with the runtime
  error `OBJECTS_NOT_COMPATIBLE` ("Statement MOVE datRef1 TO datRef2 requires
  operands to be compatible"). It is a runtime error, not an exception: no
  `CATCH cx_root` around it helps.
- **On the restore from the draft** `main_attri_db_load_resolve` did the same
  with the parse result (`APP_STATE_RESTORE_ERROR ... wrong type for
  parameter RESULT`). A down-cast alone does not fix that one: S-RTTI builds
  the type from the payload as a new runtime type, structurally equal to the
  declared one but not cast-compatible with it - `CX_SY_MOVE_CAST_ERROR`,
  "not compatible, for the purposes of assignment".

On a system `LTCL_TEST->LIVE_INSTANCE_UNTOUCHED` of `z2ui5_cl_ui5_serializer`
dumped (and took the rest of its test class with it), and 15 tests of
`z2ui5_cl_ui5_srv_model` `LTCL_05_DRAFT` failed. Found by a unit-test run on
A4H and an 8.16 system; fixed in abap2UI5/abap2UI5#3176.

Why nothing here saw it:

- **The transpiled runtime does not compare reference types.** `=` between
  two data references of different static types just copies the pointer, and
  the parsed structure passes as the declared one. The tests that cover it
  exist - they only fail on a system.
- **abaplint cannot know the types.** Every one of these targets was a field
  symbol `TYPE any`, set by a dynamic `ASSIGN` to the attribute of the app.
  The static type of the reference exists only at run time, so the compiler
  of a system accepts the line as well - it is a runtime error, not a syntax
  error.

The rules:

- Into a data reference whose type you do not know statically (a field
  symbol `TYPE any` over an attribute, a component reached by name), assign
  a `REF TO data` with `?=`, never with `=`. A mismatch is then
  `CX_SY_MOVE_CAST_ERROR`, which a `CATCH` stops.
- A value parsed or created from a type handle (S-RTTI, `CREATE DATA ... TYPE
  HANDLE`) is not the declared type, however equal it looks. For a typed
  reference create a fresh object of the declared type
  (`z2ui5_cl_ui5_util_context=>rtti_create_data_by_ref_type` on the unbound
  variable) and copy the value into it; only a generic `REF TO data` takes the
  parse result as it is.
- A draft test of an app needs one attribute of each kind of reference:
  `REF TO data`, `REF TO string`, `REF TO` a structure and a table type.

Gate: open. A script could flag `<fs> = lr` where `<fs>` is a field symbol
`TYPE any` and `lr` is a `REF TO data` - a heuristic with false positives (the
target may well be generic), which is why it is a candidate, not a gate.

**Backlog:** open-abap · TODO: a MOVE between data references of incompatible static types copies the pointer where a system raises OBJECTS_NOT_COMPATIBLE

### Three the run of a second user found, and a dump that hid the rest (2026-12-10)

The unit tests of abap2UI5, abap2UI5-addons/abap-cloud-gui and
abap2UI5-addons/app-pdf-form-editor, run by a user on an S/4HANA system on
which another user had run them before: 17, 6 and 11 red and two runtime
errors, with every transpiled suite green.

- **A test that writes a row under a fixed name into a real table meets the
  row of whoever ran it first.** 17 tests of `z2ui5_cl_ui5_action` ended in
  `NO_DRAFT_ENTRY_OF_PREVIOUS_REQUEST_FOUND`: the draft table binds a row to
  the user who wrote it, and the ids of the tests are the same on every run.
  In abap-cloud-gui the table of the variants still held a private ALV layout
  and customizing parameters of the other user, so a save was refused and a
  parameter was found on the wrong level. The transpiled runtime starts every
  run with empty tables and knows one user. Put a store in memory behind the
  seam (`z2ui5_cl_ui5_srv_draft=>set_instance( )`) in `setup` and the one
  that was there back in `teardown`, or use a key that is new on every run.
  Gate: abaplint's `unit_test_side_effects` reports the database write in a
  FOR TESTING class from 2.120.151 (abaplint/abaplint#5227);
  which names end up in a table no script knows.
- **A `READ-ONLY` attribute is written by its own class only, also through
  `ASSIGN obj->(name)`.** A superclass that restores the public attributes of
  the object by name ran into `MOVE_TO_LIT_NOTALLOWED_NODATA` for a
  `READ-ONLY` attribute of a subclass - a runtime error, no exception. The
  transpiled runtime knows no write protection. Leave out what the
  description of the attribute marks with `is_read_only` - which the
  transpiled RTTI fills from open-abap/open-abap-core#1397 on (merged
  2026-12-16, with transpiler 2.15.3). Gate: open.
- **A screen number through a `TYPE n` field.** `lv_dynnr = condense( dynnr )`
  with `lv_dynnr TYPE n LENGTH 4` is the whole method a test read `1000` from
  for `100` on the system; the transpiled runtime answers `0100`. Which of the
  two steps differs was not measured - the method writes the digits out now,
  and a test of its own holds the result. Gate: open.
- **`ASSIGN lr_data->* TO <data>` without a check of the reference turns a
  failed test into a runtime error, and that ends the test class.** A test of
  the PDF form editor dereferenced the sample data another class had not been
  able to make: `GETWA_NOT_ASSIGNED`, and none of the tests behind it ran.
  `cl_abap_unit_assert=>assert_bound( )` with a message first. And the method
  that made no data swallows the reason (`CATCH cx_root. CLEAR result.`), so
  the output of the system said nothing about the cause: where a method
  answers a failure with an empty result, keep one test that runs its steps
  uncaught and names the step in the message. Gate: open.

**Backlog:** abaplint · abaplint-possibly-unbound-reference
**Backlog:** open-abap · runtime-read-only-attribute-dynamic-assign
**Backlog:** open-abap · TODO: a screen number written through a `TYPE n LENGTH 4` field from `condense( )` read `1000` on a system and `0100` transpiled - which of the two steps differs is not measured

### Five the same run found one level down, in the catalog the addons vendor (2026-12-10)

The unit tests of abap-util/technical-api and abap-util/abap-pdf on the same
system: 4 and 21 red, two of them runtime errors, every transpiled suite
green. The first of them is also the cause the entry above could not name.

- **A reference to a component of an `IMPORTING` parameter stays
  write-protected.** A helper takes a structure as `IMPORTING is_data TYPE
  any`, assigns a component and returns `REF #( <component> )`; the caller
  dereferences it and writes. On a system the write is refused - as the
  runtime error `MOVE_TO_LIT_NOTALLOWED_NODATA` when it is an assignment, as
  `CX_SY_DYN_CALL_ILLEGAL_TYPE` (*the actual parameter for VALUE is
  write-protected*) when the dereferenced field is passed on as a `CHANGING`
  parameter. It does not matter that the caller's own variable is writable:
  the protection travels with the reference. The transpiled runtime knows no
  write protection. Assign the component in the method that has the data as
  `CHANGING` or as its own variable; a helper that returns a reference is for
  reading. Gate: the rule `importing_reference_escapes` from the abaplint
  release after v2.120.145 on (abaplint/abaplint#5110, merged 2026-12-13)
  reports the reference when it leaves through a RETURNING, EXPORTING or
  CHANGING parameter, not when it is kept in an attribute.
- **A dynamic method call does not convert its actual parameters.**
  `CALL METHOD (class)=>(method) EXPORTING if_algorithm = lv_alg` with
  `lv_alg TYPE c LENGTH 10` for a parameter typed `string` is
  `CX_SY_DYN_CALL_ILLEGAL_TYPE` on a system - what the syntax check refuses
  in a static call is an exception in a dynamic one. Here a `CATCH cx_root`
  around the call turned it into the method's own error text, so every hash
  failed and nothing said why. JavaScript has no parameter types, so the
  transpiled call works. Declare the actual parameter with exactly the type
  of the formal one. A `CATCH cx_root` around a dynamic call cannot tell a
  class that is not there from a parameter of the wrong type - a test with a
  known result on a system is what tells them apart. Gate: open. The
  transpiler raises `CX_SY_DYN_CALL_ILLEGAL_TYPE` for an actual of another
  type than a fully typed formal from abaplint/transpiler#2344 on (merged
  2026-12-11).
- **`INSERT <line> INTO TABLE <keep> ASSIGNING <line>` inside
  `LOOP AT ... ASSIGNING <line>`** is the runtime error `ITAB_ILLEGAL_REG`
  (*illegal reassignment of a LOOP field symbol*) - the runtime twin of the
  extended-check finding on `ASSIGN` and `UNASSIGN` in section 3, and the
  same rule: every statement that sets a field symbol counts, also the
  `ASSIGNING` addition of `INSERT`, `APPEND`, `READ TABLE`, `MODIFY` and
  `COLLECT`. Give the copy a field symbol of its own. Gate: abaplint from
  v2.120.143 on - `loop_target_misuse` reports the field symbol
  of an enclosing `LOOP ... ASSIGNING` set again by these statements
  (abaplint/abaplint#5058, option `reassignedInLoop`, on by default).
- **A comparison converts, and a conversion inside a comparison is not
  caught.** `TRY. result = xsdbool( a = b ). CATCH cx_root.` with generic
  operands, a text `LH` against the number `100`: the text is converted to a
  number for the comparison, and the system ends in `CONVT_NO_NUMBER` - a
  runtime error, although the same conversion in an assignment raises the
  catchable `cx_sy_conversion_no_number`. The transpiled runtime answers
  false. Convert first, by an assignment inside the `TRY`, and compare the
  result; and a structure, a table or a reference against a value of another
  kind is not a comparison to try at all. Gate: open. The transpiler raises
  the runtime error too from abaplint/transpiler#2349 on (merged 2026-12-11).
- **A test that reads a class of another repository** is `CX_OO_CLIF_NOT_EXISTS`
  on every system that does not have that repository installed. The method
  under test could not run under the transpiler, so the test was on the skip
  list and no run had ever executed it. A test names only what its own
  repository ships; a test on the skip list is a test nobody has seen fail
  for the right reason. Gate: open.

**Backlog:** open-abap · runtime-importing-reference-write-protected, runtime-loop-field-symbol-reassign
**Backlog:** abaplint · abaplint-dynamic-call-literal-parameter-type

### Four a third run found, in a mock catalog and an addon (2026-12-11)

The unit tests of abap-util/business-api, abap2UI5-addons/app-sql-console and
abap-util/technical-api on an S/4HANA system: 7, 5 and 1 red, every
transpiled suite and abaplint green (abap-util/business-api#29,
abap2UI5-addons/app-sql-console#90, abap-util/technical-api#182).

- **The search loop that resets its own target** - `UNASSIGN <row>` inside
  `LOOP AT ... ASSIGNING <row>`, `CLEAR lr_row` inside
  `LOOP AT ... REFERENCE INTO lr_row`, each after `IF match. EXIT. ENDIF.` -
  is not only the extended-check finding of section 3: it is the runtime
  error `ITAB_ILLEGAL_REG` for the field symbol and `MOVE_TO_LOOP_REF`
  (*illegal assignment to "dref" in a LOOP ... REFERENCE INTO dref*) for the
  reference, 13 loops in six mock classes. The reference variable of a
  reference loop belongs to the loop just as the field symbol does. Search
  with a second one, clear the target before the loop and assign it on the
  hit: `ASSIGN <ls_hit> TO <ls_row>.` / `lr_row = lr_hit.`, then `EXIT`.
  Gate: open - the same script as the entry above, with `CLEAR`, `FREE` and
  any assignment to the variable a `LOOP ... REFERENCE INTO` names.
- **A native statement with its terminator.** ADBC
  (`cl_sql_statement->execute_query`) got the statement with a closing `;`,
  the one a console adds after `LIMIT n`. On S/4HANA it failed with *sql
  syntax error: incorrect syntax near "WITH"* at the column right after the
  semicolon - the statement ended there, so the `WITH` was appended on the
  way to the database, and after a `;` it is a second, broken statement. Every statement of the
  console failed there, not only the tests. Strip a trailing `;` (outside a
  literal) before the call; a console that shows the user a `;` keeps it in
  the editor only. No transpiled run reaches a database. Gate: open - a
  script can flag a literal that ends in `;` and goes to `execute_query` /
  `execute_update`, not a statement built at run time.
- **A test that assumes what is not installed.** Two tests held on the
  transpiled runtime and failed on a system that had more installed: one expected the S-RTTI classes of its own vendored copy in a
  serialized document, but `xml_srtti_stringify` writes the original
  project's classes (`ZCL_SRTTI_*`) where that project is installed; the
  other expected every `bds_*` method to raise "no BDS", and on an
  on-premise system `CL_BDS_DOCUMENT_SET` is there and an unknown object
  simply has no documents. The twin of *a test that reads a class of another
  repository* above: a test must not depend on the absence of an optional
  object either. Ask the code under test which branch it takes (the same
  `rtti_check_class_exists` it asks), or skip the assertion where the object
  is there. Gate: open.
- **A test class without a test method.** Two local classes with `DURATION
  SHORT RISK LEVEL HARMLESS` and a `setup`, but no method `FOR TESTING` - the
  rest of a test include copied from elsewhere - were listed as errors of the
  ABAP Unit run, with no message. The test doubles of the same include
  (`FOR TESTING`, no DURATION / RISK LEVEL) were not. The include was outside
  the transpiled run (on-premise only). Delete the class, with doubles only it
  used; a helper or double keeps `FOR TESTING` without DURATION / RISK LEVEL.
  Gate: open until the abaplint release after v2.120.143, which brings
  `checkTestMethods` for `local_testclass_consistency` (off by default,
  abaplint/abaplint#5075) - then switch it on in abaplint.jsonc.

**Backlog:** open-abap · runtime-loop-field-symbol-reassign

## 6. Blind spots — green, or red, for the wrong reason

**Gate: none, and that is the definition.** An entry lands in this section
because a check *passed* while the code was wrong, or *failed* while it was
right. A gate cannot cover it — if one could, the entry would have moved to a
numbered section above.

- **An addon is checked against the release it pins, a system may run
  `main`.** abap2UI5 removed `z2ui5_if_client~_event_client` on 2026-11-28
  (#3101), after 1.151.0. ui-toolkit pins 1.151.0, so its client test double
  implemented the method and every check was green; a system on the core's
  `main` warned on the next pull (2026-11-30): *The method
  "Z2UI5_IF_CLIENT~_EVENT_CLIENT" is not declared or inherited*. abaplint
  reports exactly that against `main` (`check_syntax`, *Method definition not
  found*) - it was never asked. The addon's weekly canary against `main` would
  have been the run to ask, and had not run yet: the repository was created
  that weekend. A test double of a core interface takes it `PARTIALLY
  IMPLEMENTED` and stubs only what the code under test calls, so it
  compiles against both - the 702 downport drops the addition and writes the
  missing stubs again (abap2UI5-addons/ui-toolkit#16). An error in a core
  interface removal reaches every addon double this way; a removal from
  `z2ui5_if_client` is worth a search of the addons' test classes.

- **Never skip a test with `IF sy-sysid = ` + backtick-`ABC`.** `ABC` is the
  system ID of the Node runtime, so the guard makes the method a silent no-op
  in `npm run unit` while it still runs in a real system — CI stays green over
  assertions nobody executes. A test that genuinely cannot run under the
  transpiler belongs in the `skip` list of `node/setup/abap_transpile.json`
  **with a note naming the missing runtime capability**; the runner then prints
  it as skipped instead of pretending it passed. (The remaining `sy-sysid`
  guards are all in the frozen `src/99` — they are history, not precedent.)
- **Generated code is not editable — fix the generator.** `src/01/03/` comes
  from `npm run app2abap` and a manual fix there is reverted by the next
  generation, with `check:app2abap` failing the PR. The same trap outside this
  repository, without a gate to catch it: in
  `abap2UI5/samples-controls#38` an over-length statement was first split by
  hand in a file produced by `scripts/generate-overview.mjs`, and the split had
  to be moved into the generator in a follow-up commit. Before editing any
  `src/` file, check whether something writes it.
- **A red linter is not always a real finding.** abaplint cannot parse RAP's
  `CLASS … DEFINITION PUBLIC FOR EVENTS OF <entity>` or `METHODS … FOR ENTITY
  EVENT`, so the class pool does not parse and *every* finding on the file —
  the structure error, the parser errors, the `check_syntax` follow-ups — is a
  consequence of that, not of the ABAP. It also cannot resolve superclasses
  that are not in the API dependency: `cl_apc_wsp_ext_stateless_base` is
  on-premise only and absent from `steampunk-2305-api`, which made the
  WebSocket handler *and its callers* report unknown references.
  `abap2UI5/samples-stack` `468af3d` sorted 25 findings into ten real ones and
  fifteen artefacts. **Never rewrite valid ABAP to satisfy a linter that cannot
  see it.** Suppress narrowly instead — per rule and per file, with the reason
  written next to the entry, and `global.noIssues` only when the error comes
  from the parser itself and no rule-level `exclude` can reach it. Scope it to
  the `.abap` files so the `.clas.xml` keeps its `object_naming` and
  `xml_consistency` coverage.
- **A red abaplint finding on valid ABAP, measured on 2.120.116 (2026-11-24,
  a downstream repository against its own system).** `check_syntax` refuses a dynamic attribute
  on `REF TO object` (`mo_app->('MV_FLAG') = abap_true.`, "Not an object
  reference") and a dereferenced generic `REF TO data` as a table operand
  (`INSERT LINES OF lt INTO TABLE mr_tab->*.`) - both fixed upstream by
  abaplint/abaplint#4704 and #4705 (merged 2026-11-25, not yet released);
  `unsecure_fae` reports every
  FOR ALL ENTRIES, guarded or not (fixed upstream by abaplint/abaplint#4706,
  merged 2026-11-24, not yet released - and the guard it accepts turns "every
  row" into "no row" for an empty driver table, which is not always what was
  meant); `suspicious_loop` calls a WHILE "unchanged"
  when its counter is advanced through an inline-declared variable (fixed
  upstream by abaplint/abaplint#4707, in 2.120.121); and a rule
  configured as an object (`"check_subrc": { "exclude": [...] }`) checks none
  of the options it does not name - from abaplint/abaplint#4917 on (2.120.149)
  `global.ruleOptionDefaults: true` keeps the
  defaults of the options left out, the default from 3.0.0. The first three
  can only be suppressed per file, which switches the whole rule off for that
  file - keep such an exclusion list short and commented, and write rule
  objects with every option of `abaplint --default`.

**Backlog:** abaplint · abaplint-unsecure-fae-guarded

## 7. The rule stock — read for it by hand until abaplint decides it

**Gate: open**, by definition: every check below is an abaplint rule idea in
`backlog/` (`backlog/ABAPLINT.md` lists them, each item carries the bad
example, the scope and the evidence). Sections 1–6 hold defects that reached
`main`; this section is the other half — shapes other linters, Clean ABAP
and the fix history of open-source ABAP code say go wrong, collected on
2026-10-11/12 and probed against abaplint 2.120.75:
no rule reports them yet. Until one ships and is switched on in
`abaplint.jsonc`, the only check is a reader. Read a change under `src/` for
them the way you read it for sections 1–5. When a rule lands, its item goes
and the line here goes with it.

The groups are by consequence, worst first. A line names the shape, then the
fix.

### Wrong results and dumps — read every change for these

- **A stale system field.** A sy-subrc test after an assignment or CLEAR,
  which do not set it; an `INDEX sy-tabix` after a nested READ or LOOP
  overwrote sy-tabix. Read the field right after the statement that sets it,
  into a variable if needed. The test right after a method call without
  EXCEPTIONS is gated by abaplint's `stale_subrc` from 2.120.109
  (abaplint/abaplint#4581), the `INDEX sy-tabix` on the loop's table after
  another statement set sy-tabix by `sy_tabix_overwritten_in_loop` from
  2.120.151 (abaplint/abaplint#5236).
- **LOOP and READ targets.** A work area read after `ENDLOOP` (it holds the
  last row); an inner READ reusing the outer target; a target typed with
  another structure than the line. An inner LOOP reusing it, `… INTO <fs>`
  where ASSIGNING was meant (abaplint/abaplint#4585) and a field symbol used
  after ENDLOOP or a failed READ (`usedAfterLoop`, abaplint/abaplint#4595) are
  gated by abaplint's `loop_target_misuse` from 2.120.112.
- **Implicit conversions.** A character field compared with a number, a d/t
  field with a formatted literal (`'2024-01-01'`); a literal or constant longer
  than its target; a character variable assigned to a shorter one (cut
  without a message - the code inspector's "Truncate in Conversion"); TIMESTAMPL
  assigned to TIMESTAMP (rounded, up to second 60); a constant offset/length on a
  string without a length check. The character variable into a shorter c or n
  target is reported by `literal_exceeds_target` with the option `variables`
  from 2.120.152 (abaplint/abaplint#5242), the TIMESTAMPL
  into a short time stamp by `timestampl_to_timestamp` from 2.120.152
  (abaplint/abaplint#5244).
- **References.** A data reference dereferenced on a path where it can be
  initial.
- **VALUE for a unique-key table** with two literal rows of the same key — a
  dump at runtime.
- **Classic EXCEPTIONS.** `CALL FUNCTION … EXCEPTIONS` without `OTHERS` (an
  unlisted exception dumps), a named exception mapped to 0, the sy-subrc of the
  EXCEPTIONS never read, a method with classic exceptions called functionally.
  The missing `OTHERS` and the functional call are gated by abaplint's
  `unhandled_classic_exception` from 2.120.111 (abaplint/abaplint#4594), the
  unread sy-subrc by `check_subrc` (`callFunction`, `callMethod`) from
  2.120.113 (abaplint/abaplint#4605). A named exception mapped to 0 is usually
  deliberate and stays a review item.
- **CATCH that cannot catch.** A CATCH of an exception nothing in the TRY can
  raise; RAISE of a cx_root-typed variable in a method without a RAISING
  clause; inside `CATCH … INTO x`, a RAISE that does not pass `previous = x`
  (section 3's cause rule, `check:cause`, covers the message form only).
- **Discarded results.** A functional call whose RETURNING value nobody reads.
- **Copy-paste.** Two WHEN blocks with identical bodies — merge the conditions,
  or one of them is the bug.
- **Shadowing.** A local with the name of an attribute or a global (`mv_x` as
  a local), a DATA declared in an IF/LOOP block and used after it.
- **SQL that reads or writes too much or too little.** DELETE FROM / UPDATE
  without WHERE; `INNER JOIN` on a text table (rows without a translation
  vanish — LEFT OUTER JOIN with the language in the ON); FOR ALL ENTRIES whose
  field list lacks the primary key (duplicates collapse); a COMMIT, a CALL
  FUNCTION … DESTINATION or a MESSAGE inside `SELECT … ENDSELECT` or an open
  cursor; SQL wildcards in CP (`%`) and ABAP wildcards in LIKE (`*`).
- **Function module calls** whose actual parameter type does not fit the
  formal one — the dump comes at runtime, not at activation. abaplint's
  `function_parameter_type` reports it for a module in the registry, from the
  release after 2.120.144 (abaplint/abaplint#5082).
- **Control levels** (`AT NEW`, `AT END OF`, `AT FIRST`/`LAST`) inside
  `LOOP … WHERE` or `FROM`/`TO` — they see the filtered rows and break wrongly.
- **RAP.** COMMIT/ROLLBACK WORK or SUBMIT in a behavior handler or saver; IN
  UPDATE TASK outside the late save phase (`save`, `save_modified`). Reported
  by abaplint's `rap_forbidden_statement` from the release after 2.120.154
  (abaplint/abaplint#5326).
- **Tests.** A test that expects an exception but has no `fail( )` after the
  call; DB writes, COMMIT, SUBMIT or RFC in a FOR TESTING class; ASSERT in
  production code (a dump, not an error). An assertion that cannot fail and an
  ASSERT in a test class are gated by abaplint's `unit_test_assertions` from
  2.120.109 (abaplint/abaplint#4583). DB writes, COMMIT, ROLLBACK, SUBMIT and RFC in
  a FOR TESTING class are reported by `unit_test_side_effects` from 2.120.151
  (abaplint/abaplint#5227).

**Backlog:** abaplint · abaplint-loop-target-misuse, abaplint-char-numeric-comparison, abaplint-string-offset-unguarded, abaplint-possibly-unbound-reference, abaplint-value-duplicate-unique-key, abaplint-caught-never-raised, abaplint-catch-handling, abaplint-unused-returning-value, abaplint-duplicate-code, abaplint-variable-scope, abaplint-sql-without-where, abaplint-inner-join-text-table, abaplint-fae-duplicate-rows, abaplint-commit-in-select-loop, abaplint-wildcard-mismatch, abaplint-control-level-restricted-loop, abaplint-unit-test-assertions, abaplint-assert-in-production

### Activation — the system refuses these, `check_syntax` does not yet

`check_syntax` reports these since 2.120.101/102 (each checked on an S/4HANA
system, 2026-11-10): a write to a key component of a sorted or hashed line
through a field symbol or REFERENCE INTO (abaplint/abaplint#4521, the
CHANGING form is section 5's); a CATCH of a subclass after the CATCH of its
superclass (#4543); `RAISE EXCEPTION … MESSAGE` for a class without
IF_T100_MESSAGE / IF_T100_DYN_MSG (#4548); an offset or length on a numeric
field, `i`, `int8`, `p`, `f`, `decfloat` - "Field type "I" does not permit
substrings to be accessed" (#4544; a length without offset that covers a
whole `p` field stays allowed); `DATA(x) = lv_date - lv_start` typed as a
number, not a date, so `x+6(2)` is caught too (#4546); and `LOOP … USING
KEY` a sorted secondary key whose WHERE does not compare the first key
component with `=` joined by AND (#4549); and `RAISE EXCEPTION` or `THROW` in a method or
function module that declares classic `EXCEPTIONS` - even for a CX_NO_CHECK
("Old exceptions and class-based exceptions cannot be used at the same
time", #4547, in 2.120.121); raise it in a method of its own, from which it
passes through. A data object passed to a by-reference IMPORTING parameter of
an incompatible complete type is reported by `check_syntax` from #4793, and
GET REFERENCE under the Cloud language version by `obsolete_statement`
(option `getReference`) from #4827 - both merged 2026-11-30, after 2.120.126.
Still open:

- An SAP API or addition the configured release does not have.

**Backlog:** abaplint · abaplint-release-api-availability

### Security

- A literal assigned to or passed as a password, secret or token.
- A dynamic WHERE, field list or table name built from input without
  `cl_abap_dyn_prg` (`escape_quotes`, `check_column_name`, …).

**Backlog:** abaplint · abaplint-hardcoded-credentials, abaplint-sql-injection-dynamic

### Style and Clean ABAP — only where the house style asks for it

These are Clean ABAP clean-ups, not defects. AGENTS.md
("Coding Style") decides which apply here; three of them it rules out:

| Check | Here |
|---|---|
| Empty PROTECTED/PRIVATE SECTION removed | **no** — AGENTS.md keeps all three sections |
| CATCH cx_root avoided | **no** — AGENTS.md catches cx_root and re-raises it with `previous` |
| OPTIONAL and boolean IMPORTING parameters avoided | **no** for the public API (`z2ui5_if_client` relies on them); fine in new private methods |
| Comments: `"` not `*`, indented like the next line, a space after `"`, no forgotten TODO/FIXME | yes |
| Guard clauses: `IF … CONTINUE` instead of CHECK in a loop; an early exit instead of a long IF at the end of a loop or method | yes |
| A method returning `abap_bool` named `is_`/`has_`/… | yes for new methods; the `check_on_*( )` names are API |
| `+=`, `to_upper( )`, `condense( )` instead of `x = x + …`, TRANSLATE, CONDENSE | yes — the downport expands `+=` for 7.02; `to_upper( )` and `condense( )` exist on 7.02 already |
| `FINAL( )` for inline declarations never changed | **not yet** — 7.57; check that the downport handles it first |
| A table expression / `VALUE #( … OPTIONAL )` instead of READ TABLE + sy-subrc | yes, where not-found is skipped; the exception differs otherwise |
| SORT … BY with ASCENDING/DESCENDING stated | optional |
| CLEAR right after DATA, a needless `me->` | yes |
| Classes of only static methods, interfaces of only constants, public methods outside an interface | judge per case |
| A public method only its own class calls (abapOpenChecks 058) | make it private, unless the class is API |
| CONTINUE as the last statement of a loop body (abapOpenChecks 062) | remove |
| Class size (methods, attributes per class), statements per WHEN | the method limits in AGENTS.md apply; the rest is a smell |
| Magic numbers, sy-uname/sy-sysid compared with a literal, `'@00@'` icon literals | name them as constants |
| MESSAGE TYPE E/A/X or WRITE in a global class; MESSAGE ID sy-msgid … TYPE sy-msgty | no dialog in classes — raise an exception |
| COLLECT; a table with the implicit default key | avoid (AGENTS.md: no default key) |
| `"#EC CI_SUBRC` where sy-subrc is checked; an OPTIONAL parameter no caller supplies; a message nothing uses | remove |

**Backlog:** abaplint · abaplint-comment-style, abaplint-guard-clauses, abaplint-method-signature-style, abaplint-class-design, abaplint-size-metrics, abaplint-modern-statements, abaplint-needless-code, abaplint-prefer-final, abaplint-sort-explicit-order, abaplint-magic-number, abaplint-hardcoded-values, abaplint-message-usage, abaplint-avoid-use-extensions, abaplint-unnecessary-ec-ci-subrc, abaplint-unused-method-parameter-global, abaplint-unused-message, abaplint-public-method-only-local

### Objects and files

- A UTF-8 BOM at the start of a `.abap` file (`check:abapgit` covers this
  repository; other repositories need the rule).
- PROG/FUGR/CLAS XML without fixed point arithmetic.
- An object whose original language is not the configured one.
- Append-structure fields without the ZZ/YY prefix.
- A transaction whose screen, or whose class, does not exist. The program is
  checked by abaplint's `tran_consistency` from 2.120.154
  (abaplint/abaplint#5319).
- A global class with logic and no test class.

**Backlog:** abaplint · abaplint-abap-file-bom, abaplint-fixed-point-arithmetic, abaplint-master-language, abaplint-append-field-prefix, abaplint-class-without-test-class

---

## When a pull does show diffs

Take the system's side. Commit the files exactly as abapGit serialized them,
then run `npm run check:abapgit` on the result — whatever it now flags is the
rule that was broken, and the fix belongs in this repository rather than in the
system.

When an **import** fails rather than diffs, read the message twice: the object
named in it is often not the broken one. A missing BDEF reports as a DDLS
problem and as a where-used-list error on unrelated classes; an over-length
line reports as a literal problem and leaves an empty class behind.

## Adding a new case

Keep the catalogue worth reading: one entry, one defect that actually happened.

1. **Put it in the right section** — 1 round trip and import, 2 activation,
   3 extended check, 4 downport/transpile, 5 runtime, 6 blind spots. A new kind
   of failure gets a new section. Section 7 is the rule stock, not cases: a
   case that bites us moves out of it into 1–6.
2. **Name the evidence** — the commit, PR, issue or file where it bit us. An
   entry without a case is a rule somebody will delete as speculation. Say when
   it was a user who found it; those are the expensive ones.
3. **Say why the tooling missed it.** If the answer is "it did not, we just
   ignored it", the entry belongs in a lint config, not here.
4. **Gate it if a script can decide it.** Byte format, metadata and source text
   go in `.github/scripts/abapgit-format-gate.mjs`; statement-level checks that
   only a real system runs go in `.github/scripts/extended-check-gate.mjs`. Keep
   the prose entry as the reasoning. Test the rule both ways — inject the
   defect, see it fire, confirm the tree is clean again.
5. **If a script cannot decide it, say so in the entry** rather than leaving the
   reader wondering why it is not gated.
