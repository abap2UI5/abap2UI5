---
target: abaplint
title: 'A TABL field without DATATYPE ends the whole run with "Expected DATATYPE, while parsing TABL"'
summary: 'one DD03P entry with neither DATATYPE nor COMPTYPE/ROLLNAME makes Table.buildType throw: the CLI reports one generic_error instead of the findings, and Registry.parse( ) throws in an editor; an empty DATATYPE element is reported by check_ddic as an unknown type'
priority: high
state: done
filed: https://github.com/abaplint/abaplint/pull/5402
done: 2026-12-30
first_seen: 2026-12-26
checked_upstream: 2026-12-30
upstream: abaplint/abaplint
evidence:
  - 'measured 2026-12-26 with @abaplint/cli 2.120.154, a table with such a field and a report that uses it: the only output is "Error: Expected DATATYPE, while parsing TABL ZTAB at Table.buildType" (generic_error); with <DATATYPE></DATATYPE> the run goes on and check_ddic reports "unknown basic ddic type"'
  - 'a browser playground with abaplint in the editor checks the table itself before it hands it over, because the exception ends the analysis of every object'
  - 'abaplint/abaplint#5402 merged 2026-12-30: such a field is an unknown type and check_ddic reports it, the run goes on'
---

# A table field without `DATATYPE` ends the run

```xml
<DD03P>
 <FIELDNAME>ID</FIELDNAME>
 <KEYFLAG>X</KEYFLAG>
</DD03P>
```

A half-written table is normal while somebody edits it. **Actual:** an exception
from `Registry.parse( )`, and no finding for any object. **Expected:** the field
gets an unknown type and `check_ddic` reports it, as it does for an empty
`<DATATYPE></DATATYPE>`.

## Where

`packages/core/src/objects/table.ts`, `buildType( )`: the branch
`if (datatype === undefined) throw new Error(...)` returns an `UnknownType` with
the same text instead.
