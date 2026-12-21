<p align="center"><a href="https://www.abap2ui5.org" target="_blank"><img src="https://github.com/abap2UI5/abap2UI5/assets/102328295/52ac0bb6-a219-4e9d-9e4f-62698dab3063" width="200" alt="abap2UI5"></a></p>

<p align="center">
  <strong>Build UI5 Apps Purely in ABAP – no JavaScript, OData, or RAP needed.</strong>
</p>

<p align="center">
  One ABAP class is one UI5 app: written as quickly as a selection screen with an ALV, running in the browser, the Fiori launchpad and SAP Build Work Zone. From NetWeaver 7.02 to ABAP Cloud.
</p>

<p align="center">
  <a href="https://github.com/abap2UI5/abap2UI5/releases"><img src="https://img.shields.io/github/v/release/abap2UI5/abap2UI5?filter=!*-*&color=blue" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/github/license/abap2UI5/abap2UI5?color=blue" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/ABAP-NW%207.02%20%E2%86%92%20Cloud-blue" alt="ABAP NW 7.02 to ABAP Cloud">
</p>

<p align="center">
  <a href="https://abap2ui5.github.io/docs/">Documentation</a> •
  <a href="https://abap2ui5.github.io/browser-playground/">Playground</a> •
  <a href="https://abap2ui5.github.io/samples-site/">Samples</a>
</p>

[![The class below in the playground: the ABAP in the editor on the left, the running app on the right with the input field, the button and the toast "Hello ABAP!"](docs/readme/playground.webp)][example]

## One class, one app

The class in the picture, in full:

```abap
CLASS zcl_my_app DEFINITION PUBLIC.
  PUBLIC SECTION.
    INTERFACES z2ui5_if_app.
    DATA name TYPE string.
ENDCLASS.

CLASS zcl_my_app IMPLEMENTATION.
  METHOD z2ui5_if_app~main.

    IF client->check_on_navigated( ).

      DATA(view) = z2ui5_cl_ui5_view_builder=>factory(
          )->ele( n = `View` ns = `mvc`
              )->a( n = `xmlns`     v = `sap.m`
              )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`

              )->ele( `Shell`
                  )->ele( `Page`
                      )->a( n = `title` v = `My first app`
                      )->a( n = `class` v = `sapUiContentPadding`

                      )->tag( `Input`
                          )->a( n = `value` v = client->_bind( name )
                      )->tag( `Button`
                          )->a( n = `text`  v = `Say hello`
                          )->a( n = `press` v = client->_event( `SAY_HELLO` ) ).

      client->view_display( view->stringify( ) ).

    ELSEIF client->check_on_event( `SAY_HELLO` ).

      client->message_toast_display( |Hello { name }!| ).

    ENDIF.

  ENDMETHOD.
ENDCLASS.
```

That is the whole app, and [it runs in the playground][example] as it stands – in
your browser, nothing installed. No JavaScript and no data transfer was written
for any of it:

- the **view** is a UI5 XML view, built in ABAP – any control of the UI5 library
- `_bind( name )` ties the input to the attribute: what the user types is in `name` on the next roundtrip
- `_event( )` sends the button press back to `main`, and `check_on_event( )` catches it

## Quickstart

1. **Pull** this repository with [abapGit](https://abapgit.org) into a package of your choice:

   | Your system | What to pull |
   | --- | --- |
   | ABAP 7.50 or newer, on-premise or private cloud | the newest [release](https://github.com/abap2UI5/abap2UI5/releases) tag `X.Y.Z` – or the branch `main` for a first look |
   | NetWeaver 7.02 to 7.4x | the same release with the suffix `-702`, `X.Y.Z-702` – or the branch `702` |
   | BTP ABAP environment, S/4HANA Public Cloud | the same release with the suffix `-cloud`, `X.Y.Z-cloud`, with abapGit for Eclipse – or the branch `cloud` |

   Every release comes as these three tags with the same version – the same code, built for three kinds of system. Pull the one that fits yours.

2. **Activate** the ICF node the pull brought: transaction `SICF`, `default_host` → `sap` → `bc` → `z2ui5`, *Activate Service*.
3. **Open** `https://<host>:<port>/sap/bc/z2ui5`. The startup page takes a class name, and `…/sap/bc/z2ui5?app_start=zcl_my_app` starts your app directly.

There is no frontend to deploy and no OData service to register. Every step with
screenshots, ABAP Cloud and what to check when the page stays empty:
[Quickstart](https://abap2ui5.github.io/docs/get_started/quickstart).

## When it fits, and when not

Most systems end up with more than one of the three, and the question is which
one for this screen:

- **abap2UI5** – the data, the rules and the decisions are already in ABAP, and the team writes ABAP. The screen has one consumer, needs controls or a layout that annotations do not offer, has a model known only at runtime, or runs on a release without RAP.
- **RAP with Fiori Elements** – the screen is a standard list report or object page, or more than one consumer needs the behavior of the business object. An abap2UI5 app calls such an object through EML like any other consumer.
- **UI5 freestyle** – the browser has to hold the state: offline, drag and drop across a board, live collaboration, or a frontend team with a release cycle of its own.

Every click is a request to the server, so abap2UI5 is not built for an app
that has to work without one. The comparisons in full:
[RAP or abap2UI5?](https://abap2ui5.github.io/docs-insights/36-rap-or-abap2ui5/) and
[UI5 freestyle or abap2UI5?](https://abap2ui5.github.io/docs-insights/37-freestyle-or-abap2ui5/)

## How it works

<p align="center">
  <a href="https://abap2ui5.github.io/docs-insights/07-one-click-one-request/"><img src="https://abap2ui5.github.io/docs-insights/07-roundtrip.svg" width="700" alt="One roundtrip in five steps: the draft is loaded, the user's changes are applied, main( ) runs, the response is built and the draft is saved under a new id"></a>
</p>

Every click is one request and one call to `main`. The framework restores the
app instance it saved after the last click (its draft), applies what the user
changed, runs your code, answers with the view and the model, and saves the
instance again – no session waits on the server in between.
[The Insights](https://abap2ui5.github.io/docs-insights/) take each step apart.

## Who runs it

Open source since 2023, and in production on the desktop and on the warehouse
floor. The companies that say so publicly are on
[Who runs it](https://abap2ui5.github.io/docs-manager/#who-runs-it) – running it yourself?
[Add your company](https://github.com/abap2UI5/abap2UI5/issues/new?template=who_runs_it.yml).

## Where to go

- **[Documentation](https://abap2ui5.github.io/docs/)** – quickstart, tutorial, cookbook, going live
- **[App starters](docs/agents/first-pass.md)** – generate a tested app, get a focused example and check the result locally
- **[App recipes and JSON API](docs/agents/agent-data.md)** – find a tested feature, look up a control or migrate an older app
- **[Samples](https://abap2ui5.github.io/samples-site/)** – hundreds of ready-to-run apps, each with its ABAP printed in full
- **[Addons & Tools](https://abap2ui5-addons.github.io/)** – what to install beside it, and the tools for your editor, pipeline and agent
- **[For managers](https://abap2ui5.github.io/docs-manager/)** – what it can build, how it compares, what it costs
- **[AI app benchmark](docs/agents/app-benchmark.md)** – compare generated apps by running their user flows in Chromium
- **[Agent walkthrough](docs/agents/first-roundtrip.md)** – follow one button click through the code and tests. Run `node tools/agent.mjs` for offline chapter and client API lookup.
- **[Developing with AI](https://abap2ui5.github.io/docs/get_started/ai)** – the agent skills, the MCP server and the lint hook for every assistant. Claude Code takes two commands, GitHub Copilot one:

  ```
  /plugin marketplace add abap2UI5/abap2UI5
  /plugin install abap2ui5@abap2ui5
  ```

  ```
  copilot plugin install abap2UI5/abap2UI5:plugin-copilot
  ```

## Get involved

- **Questions and bugs** – the Slack channel and the issues: [SUPPORT.md](SUPPORT.md)
- **Code and documentation** – [CONTRIBUTING.md](CONTRIBUTING.md)
- **Updates** – [LinkedIn](https://www.linkedin.com/company/abap2ui5)
- **Sponsoring** – [support the people building it](https://abap2ui5.github.io/docs/resources/sponsor.html)

## Credits
This project thrives thanks to its [contributors](https://github.com/abap2UI5/abap2UI5/graphs/contributors) and these outstanding open-source projects:
* Code versioning & distribution via [abapGit](https://abapgit.org/) [(contributors)](https://abapgit.org/sponsor.html)
* Static Code Checks via [abaplint](https://abaplint.org/) [(contributors)](https://github.com/abaplint/abaplint/graphs/contributors)
* Unit Testing via [open-abap](https://github.com/open-abap) [(contributors)](https://github.com/open-abap/open-abap-core/graphs/contributors)
* JSON handling through [ajson](https://github.com/sbcgua/ajson) [(sbcgua)](https://github.com/sbcgua)
* Runtime serialization using [S-RTTI](https://github.com/sandraros/S-RTTI) [(sandrarossi)](https://github.com/sandraros)
* ABAP Cloud & Standard compatibility with [Steampunkification](https://github.com/heliconialabs/steampunkification) [(contributors)](https://github.com/heliconialabs/steampunkification/graphs/contributors)
* Syntax downporting via the [downport branch](https://github.com/abap2UI5/abap2UI5/tree/702) by [abaplint](https://abaplint.org/) [(larshp)](https://github.com/larshp)
* Namespace renaming with [abaplint](https://abaplint.org/) [(larshp)](https://github.com/larshp)
* Browser testing with [Playwright](https://playwright.dev/) [(contributors)](https://github.com/microsoft/playwright/graphs/contributors)
* [Live demo](https://abap2ui5.github.io/browser-demo/) built from [browser-demo](https://github.com/abap2UI5/browser-demo) [(larshp)](https://github.com/larshp)
* Code cleanup with [ABAP Cleaner](https://github.com/SAP/abap-cleaner) [(contributors)](https://github.com/SAP/abap-cleaner/graphs/contributors)
* Documentation created with [VitePress](https://vitepress.dev/) [(contributors)](https://github.com/vuejs/vitepress/graphs/contributors)

ajson, S-RTTI and the utility classes of abap-util are part of the repository - copied in and renamed, because ABAP has no dependency management. Their notices and licences are in [LICENSES-THIRD-PARTY.txt](LICENSES-THIRD-PARTY.txt).

[example]: https://abap2ui5.github.io/browser-playground/#2jZNdb5swFIb_yhlXIC1cTNpNpUSi4ChIhESDTqqWCRxwqDVjEDa09GO_fTKQD1qmhhv88Z7zvLbP-fWicZwT7UZ7TliUtxEuSzNhWJh4j0vtqyaKukrUvu1ZQQBnFTho6fpu6G582N7deq5t7jgMQwiQrXa6JQDXD9GPpWWjAJ6_1fR7RA8dqN91rNAC5QLC-y0CISvKM3PHke90UHPHd_wD3l1vPbRGfmidQGsUrjbOCPE3x5R3CTofS0gYJVzOFskDSf5EBY84bmiGJUl1ME7C3pTeUPJowHzImLBI_dRitK8pS0k1XxxwIouq1Y9x6jNmC8KIDhzmEP-k5DEGLtQ4b5L4UjiI8SB9yhkXcbfaqLnApZl_GnCjsp4DamomRUXMnjUR3FmLgwfC2IfcI8kWZ2RS8c6FpJKRwcG6hQOthARcltfEqlITZ_d31C64JFxucZpSnk2c4CKJxJkOscvLWv6X9Y7XYFYPXo-VEO0pT_W-AI1Pabe1lAW_FifJk4yH1wxwC-rSi2uDy4oc7-bklTSES_V81n20Qp63icEY1e1R2VVpSkXJcKuDms0WfWfRQ6uPgpAXoKnOmGJNkHIiBM5IJAss5Bn5ulJnhZf-Yt--vF4SfcddDjPkO33fjjtee_v9Dw
