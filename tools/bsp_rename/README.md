# bsp_rename

`rename-bsp.mjs` renames the service package of abap2UI5 - the BSP, its ICF
nodes, the node `/sap/bc/z2ui5` and its handler class (`src/03`) - so a second
copy can be installed into the **same SAP system** without object-name
collisions: `main` ships them as `Z2UI5`, a renamed variant under the name of
your choice (e.g. `ZMYUI5`).

Dependency-free Node script (Node 16+). Nothing to install.

## Renamed branches via `build-rename` (recommended)

The easiest way to get a renamed install: run the **`build-rename`** GitHub
workflow (Actions → build-rename → Run workflow) and enter the name - a
customer name (`ZMYUI5`) or a registered namespace (`/CA2UI5/`). It renames
the framework with `abaplint --rename`, then `src/03` with this script
(`.github/scripts/rename-service.mjs`), lints the result and pushes it as the
branch `rename_<name>` - one branch, the whole installation, ready to pull
with abapGit. Re-running the workflow with the same name updates the branch
to the current `main` state.

The renamed branch is self-contained: the framework, the BSP, the SICF nodes
and the ICF handler class all carry the new name, and the handler calls the
renamed `<prefix>cl_ui5_http_handler`, so it installs alongside an existing
`Z2UI5` without touching it.

Until 2026-11 the BSP came from a second repository (abap2UI5/frontend),
built by `frontend_deploy` under a branch name `standard_<name>__<backend>`.

## Usage

Run it from the **repository root** (so the default `src/03` path resolves):

```bash
node tools/bsp_rename/rename-bsp.mjs ZMYUI5            # rename, asks for confirmation
node tools/bsp_rename/rename-bsp.mjs                   # prompts for the name
node tools/bsp_rename/rename-bsp.mjs zmyui5 --dry-run  # preview only, writes nothing
node tools/bsp_rename/rename-bsp.mjs ZMYUI5 --yes      # no confirmation prompt
node tools/bsp_rename/rename-bsp.mjs /abapgit/         # rename into a registered namespace
```

| Option | Meaning |
| --- | --- |
| `--dir <paths>` | Comma-separated roots to process (default `src/03`). |
| `--backend <prefix>` | The handler calls `<prefix>cl_ui5_http_handler` — for a backend renamed with `build-rename`, see below. |
| `--with-namespace` | Also give the BSP the UI5 identity of the `--backend` (required with it), see below. |
| `--dry-run` | Show what would change, write nothing. |
| `--yes`, `-y` | Skip the confirmation prompt. |
| `-h`, `--help` | Show help. |

The new name must start with a letter, contain only letters/digits/`_`, and be
at most 11 characters: the handler class `<NEW>_CL_UI5_ICF_HANDLER` has to fit
into the 30 of an ABAP class name. A warning is printed if it does not start
with `Z`/`Y` (SAP customer namespace).

After running, review with `git status` / `git diff`, then commit.

## Namespaced names (`/NS/`)

Instead of a plain name you can rename into a **registered SAP namespace**:

| Input | BSP application | ICF handler class |
| --- | --- | --- |
| `/ABAPGIT/` | `/ABAPGIT/UI5` | `/ABAPGIT/CL_UI5_ICF_HANDLER` |
| `/ABAPGIT/V2` | `/ABAPGIT/V2` | `/ABAPGIT/V2_CL_UI5_ICF_HANDLER` |

(The abapGit file-name spelling `#abapgit#v2` is accepted as input too.)

Namespace max. 8 characters between the slashes. With a name behind it
(`/ABAPGIT/V2`), both together max. 11 characters including the slashes - the
class name limit again. What happens on top of a plain rename:

- **File names** use the abapGit `#` escaping: `#abapgit#ui5.wapa.*`,
  `#abapgit#cl_ui5_icf_handler.clas.*`.
- **SICF paths** follow the SAP convention for namespaced BSPs — the
  namespace replaces the `sap` path segment and is an ICF node of its own:
  `/sap/bc/abapgit/ui5`, `/sap/bc/bsp/abapgit/ui5`,
  `/sap/bc/ui5_ui5/abapgit/ui5`. The `<ICF_NAME>` fields carry only the leaf
  name (`UI5`), since ICF node names cannot contain slashes.
- **Namespace-level ICF nodes** (`/sap/bc/abapgit`, `/sap/bc/bsp/abapgit`,
  `/sap/bc/ui5_ui5/abapgit`) do not exist in a vanilla system and abapGit
  does not create intermediate nodes, so the script **generates** one extra
  `.sicf.xml` per parent node.
- The **SMIM** folder URL becomes `/SAP/BC/BSP/<NS>/<NAME>`.

Prerequisite: the `/NS/` namespace must exist in the target system
(transaction SE03 → Display/Change Namespaces, with a developer/changeable
license) before the abapGit pull — otherwise the objects cannot be created.
With `--with-namespace` the UI5 namespace is derived from the `--backend`,
not from the BSP name: `/CA2UI5/` becomes `nsca2ui5` (see below).

## A renamed backend (`--backend`)

The backend has a rename of its own: the
[`build-rename` workflow](https://github.com/abap2UI5/abap2UI5/actions/workflows/build-rename.yaml)
of abap2UI5 turns every `z2ui5_*` object into `<prefix>*` (`ZMYUI5` →
`zmyui5_cl_ui5_http_handler`, `/ABAP2UI5/` → `/abap2ui5/cl_ui5_http_handler`) and
pushes the result to the branch `rename_<name>`. A BSP renamed with this
script alone still calls `z2ui5_cl_ui5_http_handler`, which such a backend no
longer ships — the ICF node answers with a class-not-found dump. `--backend`
takes the same prefix the workflow took and rewrites the call:

```bash
node tools/bsp_rename/rename-bsp.mjs /abap2ui5/ --backend /abap2ui5/   # handler calls /abap2ui5/cl_ui5_http_handler
node tools/bsp_rename/rename-bsp.mjs ZMYUI5 --backend zmyui5           # handler calls zmyui5_cl_ui5_http_handler
```

Accepted: a customer name with or without its trailing `_` (max. 10
characters without it, the limit `build-rename` puts on the name) or a
namespace with both slashes (max. 10 characters, `#abap2ui5#` works too).
`z2ui5` itself is refused — leave the option out for an unrenamed backend.
On its own the option changes nothing else; the UI5 identity follows with
`--with-namespace`.

`build-rename` passes the same name for both, and `--with-namespace`: the BSP
becomes `<NAME>`, the handler calls `<prefix>cl_ui5_http_handler` of the
framework renamed in the same run, and the BSP and the frontend that framework
serves share one UI5 namespace of the installation's own.

## What it renames (the "deployment identity")

These are the objects that collide when you install a second copy into one
system:

- **BSP application** object (`Z2UI5` → `<NEW>`)
- **SICF service nodes** (3×): `/sap/bc/z2ui5`, `/sap/bc/bsp/sap/z2ui5`,
  `/sap/bc/ui5_ui5/sap/z2ui5`
- **SMIM** folder URL (`/SAP/BC/BSP/SAP/Z2UI5`)
- **ICF handler class** `Z2UI5_CL_UI5_ICF_HANDLER` → `<NEW>_CL_UI5_ICF_HANDLER`
- **manifest.json** data source `/sap/bc/z2ui5` (points at the handler above)
- **all on-disk file names** (`z2ui5.wapa.*`, `z2ui5_cl_ui5_icf_handler.*`, and the
  SICF files — both the 15-char name field and the 25-char hash. The hash is
  the first 25 hex chars of `sha1(<ICF URL>)`, so it changes with the rename;
  keeping the old hash would make abapGit re-serialize the service under a
  different file name after the pull, i.e. a permanent diff)

## What it keeps

- `z2ui5_cl_ui5_http_handler` — the backend framework class the handler calls
  (unless `--backend` names a renamed one, see above)
- the `z2ui5-xapp-state` cross-app-state key, the URL parameters of the
  node (`?z2ui5-bundle`, ...) and the BSP folder `thirdparty/z2ui5/embed/`
- without `--with-namespace`: the **UI5 identity `z2ui5`** — the component
  `z2ui5.Component`, `sap.app.id` `z2ui5`, the inbound `z2ui5-display`, the
  embed control `z2ui5.embed.Container`

## `--with-namespace`

Gives the BSP the UI5 identity of the renamed backend named with `--backend`
(required with it): the component `<ns>.Component`, `sap.app.id` `<ns>`, the
inbound `<ns>-display` with the semantic object `<ns>`, the resource roots
and the embed control `<ns>.embed.Container`. `<ns>` is derived from the
backend's name by `tools/app2abap/ui5-namespace.js`: a customer name is its
own namespace (`zmyui5_` → `zmyui5`), a registered namespace gets `ns` in
front (`/ca2ui5/` → `nsca2ui5` — a UI5 name has no slashes, and abap2UI5's own
`/z2ui5/` must not come out as the original's `z2ui5`).

It is what lets two installations of different versions run in one Fiori
launchpad session without sharing a module: each loads its own component and
its own frontend modules (`<ns>/core/*`). The backend has to be one the
rename built under the same name (`npm run rename`, the `build-rename`
workflow): it serves its frontend under that namespace
(`.github/scripts/rename-frontend.mjs`). An unrenamed backend serves the
`z2ui5` frontend, which a BSP renamed this way does not find.

The apps need no change. They keep writing `xmlns:z2ui5="z2ui5.cc"` and
`z2ui5/model/formatter` (AGENTS.md rule 7); the renamed frontend maps those
names onto its own namespace before it builds a view
(`Lib.mapAppNamespace`).
