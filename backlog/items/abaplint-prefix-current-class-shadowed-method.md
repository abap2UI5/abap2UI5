---
target: abaplint
title: 'prefix_is_current_class: omitMeInstanceCalls reports me->meth( ) where a parameter has the name of the method'
summary: 'in a method with an IMPORTING parameter node, `me->node( node )` is reported and the quick fix writes `node( node )` - a data object and a method of the same name on one line; a call whose method name is also a local variable or parameter should be left alone'
priority: high
state: open
first_seen: 2026-12-26
upstream: abaplint/abaplint
evidence:
  - 'measured 2026-12-26 with @abaplint/cli 2.120.154, omitMeInstanceCalls on: me->node( node ) in a method with the parameter node is reported exactly like me->node( other ) without one'
  - 'one addon repository switched the option off for a single such line'
  - 'NOT checked on a system: whether node( node ) activates there and calls the method. If it does, this is a matter of readability only - check before filing'
  - 'the upstream tracker was not searched (not reachable from the session that found it) - search before filing'
---

# `omitMeInstanceCalls` and a parameter with the name of the method

```abap
METHODS node   IMPORTING i    TYPE i.
METHODS shadow IMPORTING node TYPE i.

METHOD shadow.
  me->node( node ).     " Omit 'me->' in instance calls
ENDMETHOD.
```

**Proposal.** No finding when a local variable or a parameter of the method has
the name of the called method: `me->` is what tells the two apart for a reader.

**Not changed.** `me->node( other )` in a method without such a name is still
reported.

**Where.** `packages/core/src/rules/prefix_is_current_class.ts`, with the scope
of the method. **Effort:** S.
