---
target: open-abap
title: 'transpiler: CALL FUNCTION with parameters fails beside @abaplint/core 2.120.150 and newer'
summary: '@abaplint/core 2.120.150 parses the parameter names of CALL FUNCTION as FunctionParameterName; @abaplint/transpiler 2.15.6 has no transpiler for it and throws "Expression FunctionParameterName not supported", and its range ^2.120.149 lets npm install the pair'
priority: high
state: done
filed: https://github.com/abaplint/transpiler/pull/2379
done: 2026-12-29
first_seen: 2026-12-26
upstream: abaplint/transpiler
evidence:
  - 'bisected 2026-12-26 with @abaplint/transpiler 2.15.6: core 2.120.149 transpiles, 2.120.150 and 2.120.154 throw "Expression FunctionParameterName not supported, intkey"'
  - 'a browser playground that uses the transpiler as a library beside a core of its own stays on core 2.120.149 because of it; @abaplint/transpiler-cli bundles its core and is not affected'
  - 'the upstream tracker was not searched (not reachable from the session that found it) - search before filing'
  - 'fixed upstream with abaplint/transpiler#2379 (2.15.7, 2026-12-29): there is a transpiler for FunctionParameterName, and the package asks for core ^2.120.156'
---

# `CALL FUNCTION ... EXPORTING` cannot be transpiled with a newer core

```abap
DATA lv TYPE i.
CALL FUNCTION 'ZFM'
  EXPORTING
    intkey = lv.
```

**Actual**, `@abaplint/transpiler` 2.15.6 with `@abaplint/core` 2.120.150 to
2.120.154: `Expression FunctionParameterName not supported, intkey`.
**Expected:** transpiled as with core 2.120.149.

Only users of the library see it: `@abaplint/transpiler-cli` bundles its core.
The dependency range `^2.120.149` allows the broken pair.

## Cause

Core 2.120.150 added the expression `FunctionParameterName` (names with dashes).
The transpiler looks the class of an expression up by its name, and there is no
`FunctionParameterNameTranspiler`; `expressions/function_exporting.ts` expects a
`ParameterName`.

## Proposal

Add `FunctionParameterNameTranspiler` with the behaviour of
`ParameterNameTranspiler`, quote the key when the name holds a dash, and raise
the core dependency to the version it is built with. A test that every
expression a core release can produce below a supported statement has a
transpiler would catch the next one.
