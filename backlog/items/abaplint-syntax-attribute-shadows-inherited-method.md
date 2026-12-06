---
target: abaplint
title: 'check_syntax: an attribute named like an inherited method'
summary: 'DATA window in a subclass of a class with METHODS window - the system refuses "Method WINDOW was already declared" (an error, the class does not activate); abaplint reports nothing'
priority: high
state: done
done: 2026-12-06
filed: https://github.com/abaplint/abaplint/pull/4958
first_seen: 2026-12-01
upstream: abaplint/abaplint
checked_upstream: 2026-12-06
evidence:
  - 'one pull of a downstream app repository into a consumer system (2026-12-01): "Method "WINDOW" was already declared" (error, compilation canceled) in the public section of a subclass declaring DATA window TYPE abap_bool, its superclass declaring METHODS window. Fixed by renaming the attribute'
  - 'probed 2026-12-01 against abaplint 2.120.127, every rule on from `abaplint --default`, open-abap-core as dependency, syntax v757, an isolated project with control findings firing (inline_packed_computation, no_public_attributes): zcl_super with METHODS window, zcl_sub INHERITING FROM zcl_super with DATA window TYPE abap_bool - no finding'
  - 'fix ready on fork branch oblomov-dev/fork-abaplint attribute-inherited-method-name (90e0339, 2026-12-06), opened as abaplint/abaplint#4958: checkMethodsFromSuperClasses also collects non-private attributes and constants of the superclasses; 7 tests; check_syntax over abap2UI5, samples, abap2UI5-ext and open-abap-core reports nothing new. Searched upstream 2026-12-06 (already declared superclass, attribute method same name inherit): #4206 and #4530 are related (event names, private aliases), not this case'
  - 'abaplint/abaplint#4958 merged 2026-12-06: an attribute, constant or event named like an inherited method, and a method named like an inherited attribute or constant, report "<NAME> already declared in superclass"'
---

# check_syntax: an attribute named like an inherited method

```abap
CLASS zcl_super DEFINITION PUBLIC CREATE PUBLIC.
  PUBLIC SECTION.
    METHODS window.
ENDCLASS.

CLASS zcl_sub DEFINITION PUBLIC INHERITING FROM zcl_super FINAL CREATE PUBLIC.
  PUBLIC SECTION.
    DATA window TYPE abap_bool.     " system: Method "WINDOW" was already declared
ENDCLASS.
```

Attributes, methods, events and aliases of a class share one namespace, and
that namespace includes what the class inherits. A subclass cannot declare an
attribute with the name of a method of a superclass (nor the other way
round). abaplint checks a name clash inside one class and does not look up
the inheritance chain; the error only shows on activation, and it cancels the
compilation of the class.

**Proposal.** In `check_syntax`, when an attribute, method, event or alias is
declared, report it if a component of the same name is visible from a
superclass (public or protected; private components of the superclass are
not visible and do not clash). A `REDEFINITION` of the method is not a clash.

**Not reported.** `METHODS window REDEFINITION`; a name that only a private
component of a superclass carries; a component of an implemented interface
(prefixed `zif~`).

**Where.** `check_syntax`. **Effort:** S-M.

**Source.** A consumer system, one pull of a downstream app repository.
