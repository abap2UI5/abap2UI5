---
target: abap2ui5-linter
title: 'A REF TO data the framework does not dissolve: in a line of a table or a structure of the app, or in an object the app holds'
summary: 'abap2UI5 turns the data references that are PUBLIC attributes of the app into S-RTTI before the draft is written; a REF TO data that is a component of a structure or table line of an app attribute, or an instance attribute of another class the app keeps an object of, goes into CALL TRANSFORMATION as it is and is refused when it points to data of a type without a name (a select-option, DATA ... TYPE STANDARD TABLE OF, a copy made with CREATE DATA ... LIKE): APP_SERIALIZATION_ERROR / CX_REFERENCE_NOT_SERIALIZABLE on the first roundtrip. nonpublic-data-reference looks at the attributes of the app class only'
priority: high
state: done
done: 2026-12-11
filed: https://github.com/abap2UI5/linter/pull/243
first_seen: 2026-12-01
evidence:
  - 'abap2UI5-addons/abap-cloud-gui - its report runtime kept a copy of every field of the selection screen behind a REF TO data in the lines of a table attribute, and its grid class (an object the report holds) kept copies of the table, field catalog, layout and sort as REF TO data attributes. Against @abap2ui5/node-runtime 1.152.0, whose open-abap-core refuses a reference to data of a technical type as a system does, every report with a select-option ended its first request with APP_SERIALIZATION_ERROR caused by CX_REFERENCE_NOT_SERIALIZABLE: 28 of the 52 runtime tests of its converter failed, and a grid over a table declared in a local class failed after the first fix. Fixed in abap2UI5-addons/abap-cloud-gui#108 - the copies are asXML and S-RTTI text now'
  - 'the abap2UI5-linter 0.13.0 ran over that repository''s src with every default rule and reported nothing about either place (`abap2ui5-linter: 51 files, 0 failing`, 2026-12-01, before the fix) - nonpublic-data-reference fires for a REF TO data attribute of a z2ui5_if_app class outside the PUBLIC SECTION, and neither a component of a line type nor an attribute of another class is one'
  - 'filed 2026-12-11 as abap2UI5/linter#243 - narrower than proposed: the framework dissolves REF TO data in PUBLIC structures and in objects held in PUBLIC attributes itself (diss_struc, diss_oref); npm run check green, no finding in abap2UI5, samples, samples-controls and samples-stack, an injected defect is reported'
  - 'abap2UI5/linter#243 merged 2026-12-11, after v0.13.3'
---

# A data reference below an app attribute

## What goes wrong

```abap
CLASS zcl_app DEFINITION PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    TYPES:
      BEGIN OF ty_s_kept,
        name  TYPE string,
        value TYPE REF TO data,      " (1) in a line of a table of the app
      END OF ty_s_kept.
    DATA mt_kept TYPE STANDARD TABLE OF ty_s_kept WITH EMPTY KEY.
    DATA mo_grid TYPE REF TO zcl_grid.
    DATA s_carrid TYPE RANGE OF spfli-carrid.
ENDCLASS.

CLASS zcl_grid DEFINITION PUBLIC.
  PUBLIC SECTION.
    DATA mr_outtab TYPE REF TO data. " (2) in an object the app holds
ENDCLASS.

" in the app:
CREATE DATA lr_copy LIKE s_carrid.   " a type without a name
INSERT VALUE #( name = `S_CARRID` value = lr_copy ) INTO TABLE mt_kept.
```

The framework writes the app into its draft after every roundtrip. Before it
does, it takes the data references that are PUBLIC attributes of the app out
and stores them as S-RTTI, because `CALL TRANSFORMATION id` refuses a
reference to data whose type has no name ("The (Anonymous) data object
referenced has only got a technical type"). It finds the attributes of the
app - not a reference in a line of one of its tables, not one in a structure,
and not one in another object the app points to. Those go into the asXML as
they are, and the first request ends in `APP_SERIALIZATION_ERROR`.

Whether it fails depends on what the reference points to at run time: a copy
of a table with a named type (`TYPE ty_t_row`) is written without complaint,
a copy of a select-option or of `DATA lt TYPE STANDARD TABLE OF spfli` is
refused. And the transpiled runtime refused nothing before 1.152.0, so the
unit tests of the two places above passed for as long as they existed.

## The rule

Report, in a repository that has `z2ui5_if_app` classes:

1. a `REF TO data` component of a structured type or of the line type of a
   table that is the type of an instance attribute of a `z2ui5_if_app` class
   (any visibility, any depth of nesting);
2. a `REF TO data` instance attribute of a class that is not an app, when an
   instance attribute of a `z2ui5_if_app` class is typed with a reference to
   that class (or to a superclass or interface of it) - one step is enough for
   a first cut, the chain can follow.

A warning: the reference is only a defect once it points to data of a type
without a name, which no static check sees. The message names the remedy -
keep the data as a PUBLIC `REF TO data` attribute of the app itself, or as
text (asXML where an attribute gives the type back, S-RTTI where nothing
does).

## What it must not report

- a PUBLIC `REF TO data` attribute of the app - the framework dissolves it
  (PROTECTED and PRIVATE ones are `nonpublic-data-reference`'s);
- a `REF TO data` in a local variable, a method parameter or a type that no
  instance attribute of an app uses;
- a class-data attribute (`CLASS-DATA`) - it is not part of the draft;
- a `REF TO data` attribute of a class no app holds an object of;
- a typed data reference (`REF TO ty_s_row`, `REF TO string`) - its type has a
  name.

## Notes for whoever writes it

- `nonpublic-data-reference`'s card says the failure shows "only on a system -
  the transpiled runtime and the unit tests pass". From @abap2ui5/node-runtime
  1.152.0 on the transpiled runtime refuses the reference as well; the card
  can say so.
- See also `core-deserialize-nested-data-ref`: a reference in a line of a
  table that does get written comes back without its type in the transpiled
  runtime. Two reasons, one advice - no data reference below an attribute.

**Where.** A new rule next to `nonpublic-data-reference`, on the attributes
and types of the app classes and of the classes their attributes name.
**Effort:** M.

**Source.** abap2UI5-addons/abap-cloud-gui#108 (2026-12-01).
