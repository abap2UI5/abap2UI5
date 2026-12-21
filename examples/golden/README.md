# Generated abap2UI5 examples

Each directory holds a complete starter. Use its directory name as
`--features` to generate your own class and abapGit metadata. The entry
point is the class without a generated detail companion. For
`master-detail`, start `zcl_demo_master_detail`.

```sh
node tools/agent.mjs scaffold --class zcl_orders --features table-crud --out ../orders/src
```

See [the starter guide](../../docs/agents/first-pass.md) for all combinations
and how to validate an app. Regenerate these files with `npm run agent:generate`
and check the rendered flows with `npm run agent:golden`.
