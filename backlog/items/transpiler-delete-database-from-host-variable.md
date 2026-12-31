---
target: open-abap
title: 'transpiler: DELETE dbtab FROM @wa deletes every row of the table'
summary: '`DELETE ztab FROM @wa.` and `DELETE ztab FROM @( VALUE #( ... ) ).` are transpiled to deleteDatabase("ztab", {}) - no source and no condition, so the runtime empties the table; `DELETE ztab FROM wa.` is right'
priority: high
state: done
filed: https://github.com/abaplint/transpiler/pull/2380
done: 2026-12-29
first_seen: 2026-12-26
upstream: abaplint/transpiler
evidence:
  - 'measured 2026-12-26 with @abaplint/transpiler-cli 2.15.6: `DELETE ztab FROM @wa` and `DELETE ztab FROM @( VALUE #( id = `A` ) )` give `await abap.statements.deleteDatabase("ztab", {});`, `DELETE ztab FROM wa` in the same method gives `{from: wa}`; FROM TABLE @tab and DELETE FROM ztab WHERE ... are right'
  - 'found 2026-12-26 in a browser playground that generates an app over a database table; it writes DELETE FROM dbtab WHERE key = @... instead'
  - 'the upstream tracker was not searched (not reachable from the session that found it) - search before filing'
  - 'fixed upstream by abaplint/transpiler#2380, merged 2026-12-29; read on main 2026-12-31: delete_database.ts passes the source after FROM'
---

# `DELETE dbtab FROM @wa` empties the table

```abap
DATA wa TYPE ztab.
wa-id = 'A'.
DELETE ztab FROM @wa.
DELETE ztab FROM @( VALUE #( id = 'A' ) ).
```

**Actual:** both become

```js
await abap.statements.deleteDatabase("ztab", {});
```

which is a `DELETE` without a `WHERE`: all rows are gone and `sy-subrc` is 0.

**Expected:** what `DELETE ztab FROM wa.` gives today:

```js
await abap.statements.deleteDatabase("ztab", {from: wa});
```

## Cause

Without the `@` the statement is parsed as `DeleteInternal`, and
`packages/transpiler/src/statements/delete_internal.ts` writes the source. With
the `@` it is a `DeleteDatabase`, and `statements/delete_database.ts` reads only
the `TABLE` and `WHERE` parts.

## Proposal

In `delete_database.ts`, traverse the source after `FROM` when it is neither
`FROM TABLE` nor `DELETE FROM dbtab`, and pass it as `from`; the runtime handles
`options.from`. Also throw when the statement has a source that was not
understood, so that it never degrades to an unconditional delete.

## Must not change

`DELETE FROM dbtab.` without a condition deletes every row on a system too.
