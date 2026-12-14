---
target: abaplint
title: 'Report INTERFACES ... PARTIALLY IMPLEMENTED (an option to forbid it)'
summary: 'a test double with PARTIALLY IMPLEMENTED compiles against any version of the interface - and the 702 downport turns it into empty methods for the interface it resolves at that moment, so a double downported against a pinned older release carries a method the current interface no longer has; no rule can forbid the addition, forbidden_statement and forbidden_identifier see neither'
priority: medium
state: done
done: 2026-12-04
filed: https://github.com/abaplint/abaplint/pull/4931
first_seen: 2026-11-30
checked_upstream: 2026-12-14
upstream: abaplint/abaplint
evidence:
  - 'abap2UI5-addons/ui-toolkit, 2026-11-30: the client double of a popup test used PARTIALLY IMPLEMENTED to compile against the abap2UI5 release it is pinned to (1.151.0) and against main, where z2ui5_if_client~_event_client was removed; the generated branch 702 got an empty _event_client from the pinned release and did not compile against the current core (found by a build of abap2UI5/distributions). Implementing the interface in full does not end it while the pin stays: the 702 gate runs abaplint --fix, and implement_methods writes the method of the pinned interface back in - the generated code follows the pin either way, the addition only hid that the source no longer matched it'
  - 'abaplint 2.120.125: the downport rule removes the addition and implement_methods quick-fixes the missing methods (rules/downport partiallyImplemented); forbidden_statement takes whole statements, forbidden_identifier only identifier tokens - PARTIALLY and IMPLEMENTED are keywords. Upstream: #819 (open) asks the opposite, to allow unimplemented methods in test classes; #215, #588 (closed) are parser support'
  - 'checked 2026-12-14 against abaplint main bc7814cf3: forbidden_addition (#4931, merged 2026-12-04, released in 2.120.132) forbids a configured addition of a statement; its badExample is {"statement": "InterfaceDef", "addition": "PARTIALLY IMPLEMENTED"}. No configuration of the ecosystem enables it yet'
---

# Report `INTERFACES ... PARTIALLY IMPLEMENTED`

```abap
CLASS ltcl_client DEFINITION FINAL FOR TESTING.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_client PARTIALLY IMPLEMENTED.
ENDCLASS.
```

The addition makes a test double independent of the interface it implements:
a method added, renamed or removed upstream changes nothing here. That is
the reason it is used, and the reason some code bases want it gone - the
double then never notices that the interface moved.

Downported to 7.02 the independence ends at the moment of the downport:
`downport` removes the addition and `implement_methods` writes an empty method
for every method of the interface **as the dependencies resolve it then**. A
repository checked against a pinned older release of the interface gets
methods the current one no longer has, and the generated 7.02 code does not
compile against the current release - while the 7.50 source, the one that is
reviewed, compiles against both. The same holds for a source that implements
the interface in full whenever the downport runs with `--fix`:
`implement_methods` adds what the pinned interface has. What the addition
changes is that the 7.50 check never reports the mismatch.

There is no way to forbid it today: `forbidden_statement` takes statement
types (`InterfaceDef` would forbid every INTERFACES), `forbidden_identifier`
matches identifier tokens only.

## Proposal

An option, for example on `implement_methods`:

```json
"implement_methods": { "allowPartiallyImplemented": false }
```

reporting every `INTERFACES ... PARTIALLY IMPLEMENTED` ("implement the
interface in full"), with a quick fix that removes the addition and adds the
missing methods - the fix the downport already applies. Default `true`, as
today.

**Not reported** with the option off (the default): anything. With it on:
nothing but the addition - `ABSTRACT METHODS`, `FINAL METHODS` and
`ALL METHODS ABSTRACT` stay allowed.
